-- Turn-Based 5e: Phase 1 turn-loop experiment (v0.0.23).
--
-- Builds an initiative order from the creatures near the selected character and
-- hands the engine's Time Stop from one creature to the next, so only one
-- creature can act at a time.
--
--   BG5E.turn.start()   roll initiative for everyone nearby and begin round 1
--   BG5E.turn.next()    end the current turn (Space or End does the same)
--   BG5E.turn.stop()    end turn-based mode and unfreeze everyone
--   BG5E.turn.order()   print the initiative order again
--   BG5E.turn.status()  print whose turn it is and movement left
--
-- Rules in this build:
--   * A player's turn never ends on a timer. Space ends it.
--   * Each turn has a movement budget (BG5E.turn.speedFeet, default 30).
--   * Hostile creatures are told to attack the nearest enemy, and their turn
--     ends by itself after BG5E.turn.enemySeconds. Space ends it early.
--   * Neutral bystanders are skipped.
--
-- Two ways of freezing the creatures that are not acting:
--   BG5E.turn.freezeMode = "hold"      (default) pins them in place and cancels
--                                      their actions. Time keeps flowing, so
--                                      arrows and spells fly normally.
--   BG5E.turn.freezeMode = "timestop"  the earlier method. Projectiles hang.
-- Set it before BG5E.turn.start().
--
-- Durations count in rounds (BG5E.turn.roundDurations, default true): while
-- the mode is on, the timers of spell and potion effects on everyone in the
-- fight stand still, and each creature's effects lose one round (6 seconds)
-- when that creature's own turn ends. BG5E.turn.effects() lists the timed
-- effects on the selected character with the rounds they have left.
--
-- The mode ends any pause. Optional: BG5E.turn.autoPause = true pauses the
-- game while the acting party member has no orders.
--
-- Still experimental: every weapon hit is logged so we can see whether the
-- engine rolls to hit normally while others are frozen.

BG5E = BG5E or {}
BG5E.turn = BG5E.turn or {}

-- 5e walking speed is 30 ft; Max asked (2026-12-08) to start with half of it.
BG5E.turn.baseSpeedFeet = 30
BG5E.turn.speedFactor = 0.5
BG5E.turn.speedFeet = BG5E.turn.baseSpeedFeet * BG5E.turn.speedFactor
BG5E.turn.enemySeconds = 8
BG5E.turn.logHits = true
BG5E.turn.freezeMode = "hold"
BG5E.turn.autoPause = false
BG5E.turn.roundDurations = true
BG5E.turn.pauseHeld = true -- also suspend held creatures (opcode 165)
BG5E.turn.lingerMs = 1000 -- keep running this long after an order finishes

local TAG = "BG5ETRN"
local autoArmed, autoCheckAt = true, 0 -- automatic start, see autoStartTick
local livingHostiles -- defined with the automatic start
local VISION_TAG = "BG5EVIS"
local OUR_TAGS = { [TAG] = true, [VISION_TAG] = true }
local TURN_SECONDS = 600 -- long enough that a turn never times out by itself
local RANGE = 448        -- roughly one screen
local PX_PER_FOOT_X = 16 -- engine convention: 16 pixels across is one foot
local PX_PER_FOOT_Y = 12 -- and 12 pixels up or down, because of the camera angle

local state = {
    active = false, order = {}, index = 0, round = 0,
    lastX = nil, lastY = nil, movedFeet = 0, outOfMovement = false,
    enemyDeadline = nil, mode = "hold", ids = {},
}

-- Actions that walk somewhere: MoveToObject, MoveToPoint, MoveToPointNoRecticle,
-- MoveToPointNoInterrupt, MoveToObjectNoInterrupt.
local MOVE_ACTIONS = { [22] = true, [23] = true, [90] = true, [207] = true, [208] = true }

local TICKS_PER_ROUND = 90 -- the engine runs 15 ticks a second; a round is 6 s
local TIMED_ABSOLUTE = 0x1000 -- applied effect that expires at a set game time

local function gameTime()
    return EngineGlobals.g_pBaldurChitin.m_pObjectGame.m_worldTime.m_gameTime
end

-- Moves the expiry time of every timed effect on the creature by `ticks`.
-- Our own helper effects are left alone.
local function shiftDurations(sprite, ticks)
    EEex_Utility_IterateCPtrList(sprite.m_timedEffectList, function(effect)
        if effect.m_durationType == TIMED_ABSOLUTE and not OUR_TAGS[string.upper(effect.m_sourceRes:get())] then
            effect.m_duration = effect.m_duration + ticks
        end
    end)
end

-- Empties the creature's whole action queue and ends what it is doing.
-- For a quarter of a second every action the creature starts is turned into
-- NoAction (see the started-action listener), which drains the queue.
-- (The script action ClearActions also swallowed orders given afterwards.)
local DRAIN_MS = 250
local draining, pendingOrders = {}, {}
local function clearAllActions(sprite)
    pcall(function()
        draining[sprite.m_id] = Infinity_GetClockTicks() + DRAIN_MS
        if sprite.m_curAction.m_actionID ~= 0 then sprite.m_curAction.m_actionID = 0 end
    end)
end

local function isDraining(sprite)
    local untilTick = draining[sprite.m_id]
    if not untilTick then return false end
    if Infinity_GetClockTicks() < untilTick then return true end
    draining[sprite.m_id] = nil
    return false
end

-- Queues a script order; if the creature's queue is being drained, the order
-- waits until that is over.
local function giveOrder(sprite, text)
    if isDraining(sprite) then
        table.insert(pendingOrders, { id = sprite.m_id, text = text, at = draining[sprite.m_id] + 30 })
    else
        pcall(EEex_Action_QueueResponseStringOnAIBase, text, sprite)
    end
end

local function flushOrders()
    if #pendingOrders == 0 then return end
    local clock, keep = Infinity_GetClockTicks(), {}
    for _, item in ipairs(pendingOrders) do
        if clock >= item.at then
            local sprite = EEex_GameObject_Get(item.id)
            if sprite and EEex_GameObject_IsSprite(sprite) then
                draining[item.id] = nil
                pcall(EEex_Action_QueueResponseStringOnAIBase, item.text, sprite)
            end
        else
            table.insert(keep, item)
        end
    end
    pendingOrders = keep
end

-- Turns whatever the creature is doing into NoAction, which finishes at once.
local function cancelCurrentAction(sprite, onlyMoves)
    pcall(function()
        local action = sprite.m_curAction
        local id = action.m_actionID
        if id ~= 0 and (not onlyMoves or MOVE_ACTIONS[id]) then
            action.m_actionID = 0
        end
    end)
end

local function say(message)
    Infinity_DisplayString("[BG5e] " .. tostring(message))
end

local function guarded(label, fn)
    if not (BG5E.hasEEex and BG5E.hasEEex()) then
        say(label .. ": EEex is not active. Start the game with InfinityLoader.exe.")
        return
    end
    local ok, err = pcall(fn)
    if not ok then
        say(label .. " FAILED: " .. tostring(err))
    end
end

local function nameOf(sprite)
    local ok, name = pcall(EEex_Sprite_GetName, sprite)
    if ok and name and name ~= "" then return name end
    return "creature " .. EEex_ToHex(sprite.m_id)
end

local function isDead(sprite)
    return EEex_BAnd(sprite.m_baseStats.m_generalState, 0xFC0) ~= 0
end

-- Allegiance, from the engine's EA value: 2..30 is the party's side,
-- 200..255 is hostile, anything between is a bystander.
local function sideOf(sprite)
    local ok, ea = pcall(function() return sprite.m_typeAI.m_EnemyAlly end)
    if not ok or type(ea) ~= "number" then return "unknown", -1 end
    if ea <= 30 then return "party", ea end
    if ea >= 200 then return "hostile", ea end
    return "neutral", ea
end

local function dexModifier(sprite)
    local ok, dex = pcall(EEex_Sprite_GetStat, sprite, 40)
    if not ok or type(dex) ~= "number" or dex <= 0 then return 0 end
    return math.floor((dex - 10) / 2)
end

local function applyTimeStop(sprite, seconds)
    EEex_GameObject_ApplyEffect(sprite, {
        ["effectID"]     = 231,
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = seconds,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = TAG,
    })
end

-- Pins the creature in place by setting its movement rate to zero for one
-- second. The tick renews it while the creature is held, so it wears off by
-- itself within a second once the creature is free to act (removing a long
-- effect proved unreliable: freed enemies stayed rooted).
local function applyRooted(sprite)
    EEex_GameObject_ApplyEffect(sprite, {
        ["effectID"]     = 126,      -- movement rate modifier
        ["effectAmount"] = 0,
        ["dwFlags"]      = 1,        -- set to the given value
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = 1,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = TAG,
    })
end

-- Sight range (experiment, Max 2026-12-08). The engine default is 14 and the
-- fog of war is said to reveal up to 23. Opcode 262, mode 1 = set the value.
BG5E.turn.visionRange = 23 -- nil or 0 leaves sight alone
local function applyVision(sprite)
    local range = BG5E.turn.visionRange
    if not range or range <= 0 then return end
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 262,
        ["effectAmount"] = range,
        ["dwFlags"]      = 1,
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = 120,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = VISION_TAG,
    })
end

local function visionAll()
    for _, entry in ipairs(state.order or {}) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) then applyVision(sprite) end
    end
end

-- Suspends the creature for one second (opcode 165, Pause Target): its scripts
-- and actions stop, so it stands idle instead of straining against the root.
-- Renewed by the tick like the root.
local function applyPaused(sprite)
    EEex_GameObject_ApplyEffect(sprite, {
        ["effectID"]     = 165,
        ["effectAmount"] = 1,
        ["dwFlags"]      = 1,
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = 1,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = TAG,
    })
end

BG5E.turn.stopLeadFeet = 4
BG5E.turn.rootActor = false -- root the acting creature when its movement is spent
local SEQ_READY = 7 -- standing idle

-- Puts the creature's animation back to standing. The direct engine call
-- failed silently in 0.0.16, so its error is kept for the self-test and the
-- Set Animation Sequence effect (opcode 138) is applied as well.
local function standIdle(sprite)
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 138,
        ["dwFlags"]      = SEQ_READY,
        ["targetType"]   = 1,
        ["durationType"] = 1,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
    })
end

local function removeOurEffects(sprite)
    EEex_GameObject_ApplyEffect(sprite, {
        ["effectID"]     = 321,
        ["targetType"]   = 1,
        ["durationType"] = 1,
        ["res"]          = TAG,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
    })
end

local function spriteAt(index)
    local entry = state.order[index]
    if not entry then return nil end
    local sprite = EEex_GameObject_Get(entry.id)
    if not sprite or not EEex_GameObject_IsSprite(sprite) or isDead(sprite) then
        return nil
    end
    return sprite
end

local function printOrder()
    say(string.format("Round %d initiative:", state.round))
    for i, entry in ipairs(state.order) do
        local marker = (i == state.index) and " <- acting" or ""
        say(string.format("  %2d  %s (%s)%s", entry.roll, entry.name, entry.side, marker))
    end
end

-- Hold mode: pin every listed creature except the acting one and cancel what
-- it is doing. The action listener below keeps cancelling whatever it tries.
local function holdOthers(actingId)
    for _, entry in ipairs(state.order) do
        if entry.id == actingId then
            entry.held = false
        else
            state.lastPulse = 0 -- renew the roots on the next tick
            local other = EEex_GameObject_Get(entry.id)
            if other and EEex_GameObject_IsSprite(other) and not isDead(other) then
                if not entry.held then clearAllActions(other) end
                entry.held = true
                cancelCurrentAction(other, false)
                if not entry.down then standIdle(other) end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Our own attack resolution (BG5E.turn.ownCombat, default true).
--
-- The engine no longer decides hits. When the acting creature attacks, the
-- mod rolls d20 + attack bonus against the target's Armor Class, 5e style,
-- applies the damage itself and plays the attack animation. One attack per
-- turn for now. Numbers are first-pass placeholders derived from the game's
-- own stats: AC = 20 - the game's AC; attack bonus = proficiency (from level)
-- + Strength or Dexterity modifier; damage = the weapon's own dice + modifier.
-- ---------------------------------------------------------------------------

BG5E.turn.ownCombat = true
BG5E.turn._log = {}

local ATTACK_ACTIONS = { [3] = true, [94] = true, [98] = true, [105] = true, [134] = true }
local MELEE_REACH_FEET = 5.5 -- 5 ft reach plus a little slack
local reachFeet -- defined below, once the monster table lookup exists
local SEQ_SHOOT = 8
local SEQ_MELEE = 0 -- the generic attack sequence; works for monsters too

local function pathText(sprite)
    local ok, text = pcall(function()
        return string.format("m_nPath %s, m_currPath %s", tostring(sprite.m_nPath), tostring(sprite.m_currPath))
    end)
    return ok and text or ("path fields unreadable: " .. tostring(text))
end

local function note(text)
    say(text)
    table.insert(BG5E.turn._log, text)
end
-- For the test log only; the player does not see it.
local function diag(text)
    table.insert(BG5E.turn._log, text)
end

local function statOf(sprite, id, default)
    local ok, value = pcall(EEex_Sprite_GetStat, sprite, id)
    if ok and type(value) == "number" then return value end
    return default
end

local function abilityModifier(score)
    if not score or score <= 0 then score = 10 end
    return math.floor((score - 10) / 2)
end

local function feetBetween(a, b)
    local dx = (a.m_pos.x - b.m_pos.x) / PX_PER_FOOT_X
    local dy = (a.m_pos.y - b.m_pos.y) / PX_PER_FOOT_Y
    return math.sqrt(dx * dx + dy * dy)
end

-- Reads the equipped weapon. Falls back to a plain 1d6 melee weapon when the
-- engine structures cannot be read.
local function weaponOf(sprite)
    local weapon = { ranged = false, dice = 6, count = 1, bonus = 0, known = false }
    pcall(function()
        local equipment = sprite.m_equipment
        local item = equipment.m_items:get(equipment.m_selectedWeapon)
        local ability = item:GetAbility(equipment.m_selectedWeaponAbility)
        weapon.ranged = ability.type == 2 or ability.type == 4
        if ability.damageDice > 0 and ability.damageDiceCount > 0 then
            weapon.dice, weapon.count = ability.damageDice, ability.damageDiceCount
        end
        weapon.bonus = ability.damageDiceBonus
        weapon.range = ability.range
        weapon.known = true
        weapon.info = string.format("slot %d ability %d type %d range %d dice %dd%d%+d",
            equipment.m_selectedWeapon, equipment.m_selectedWeaponAbility, ability.type,
            ability.range, ability.damageDiceCount, ability.damageDice, ability.damageDiceBonus)
    end)
    return weapon
end

local function playSequence(sprite, sequence)
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 138,
        ["dwFlags"]      = sequence,
        ["targetType"]   = 1,
        ["durationType"] = 1,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
    })
end

-- The 5e stat block for a creature, if the rules table knows it. Party members
-- always use their own character numbers.
-- ---------------------------------------------------------------------------
-- 0 hit points (Max's choice, 2026-12-08): the 5e rule. A party member who
-- would drop to 0 falls unconscious instead (the engine keeps it at 1 hit
-- point, standing in for 0), rolls a death saving throw on each of its turns,
-- and gets up when healed. Three failures: dead. Three successes: stable.
-- ---------------------------------------------------------------------------
BG5E.turn.deathSaves = true
local SEQ_NOTE_DOWN = "down"

local function entryOf(sprite)
    for _, entry in ipairs(state.order or {}) do
        if entry.id == sprite.m_id then return entry end
    end
    return nil
end

-- Unconscious (opcode 39, Sleep). One long effect under its own tag, renewed
-- only shortly before it runs out: every new Sleep makes the engine print
-- "Unconscious" again, so two-second pulses flooded the message window.
local KO_TAG = "BG5EKO"
local KO_SECONDS = 600
local function applyUnconscious(sprite)
    local entry = entryOf(sprite)
    local clock = Infinity_GetClockTicks()
    if entry and entry.koUntil and clock < entry.koUntil then return end
    if entry then entry.koUntil = clock + (KO_SECONDS - 5) * 1000 end
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 39,
        ["dwFlags"]      = 0,
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = KO_SECONDS,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = KO_TAG,
    })
end

local function removeUnconscious(sprite, entry)
    if entry then entry.koUntil = nil end
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 321,
        ["targetType"]   = 1,
        ["durationType"] = 1,
        ["res"]          = KO_TAG,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
    })
end

local function knockDown(sprite, why)
    local entry = entryOf(sprite)
    if not entry or entry.down then return end
    entry.down, entry.saves, entry.fails, entry.stable = true, 0, 0, false
    pcall(function() sprite.m_baseStats.m_hitPoints = 1 end)
    clearAllActions(sprite)
    applyUnconscious(sprite)
    state.lastPulse = 0
    note(string.format("DOWN: %s drops to 0 hit points and falls unconscious%s.",
        nameOf(sprite), why and (" (" .. why .. ")") or ""))
end

local function getUp(sprite, entry, why)
    entry.down, entry.stable = false, false
    removeUnconscious(sprite, entry)
    note(string.format("UP: %s is conscious again (%s).", nameOf(sprite), why))
end

local function addDeathFailures(sprite, entry, count, why)
    entry.fails = (entry.fails or 0) + count
    entry.stable = false
    note(string.format("DEATH SAVE: %s takes %d failure%s (%s): %d of 3.",
        nameOf(sprite), count, count == 1 and "" or "s", why, math.min(entry.fails, 3)))
    if entry.fails >= 3 then
        entry.down, entry.dead = false, true
        note(string.format("DEAD: %s has died.", nameOf(sprite)))
        -- The kill follows once the last hit point floor pulse has run out.
        entry.killAt = Infinity_GetClockTicks() + 2300
    end
end

local function killNow(sprite)
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 13, -- kill target
        ["dwFlags"]      = 4,  -- normal death
        ["targetType"]   = 2,
        ["durationType"] = 1,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
    })
end

-- Hit point floor of 1 for two seconds (opcode 208), renewed by the pulse, so
-- that damage dealt by the engine itself (spells, traps) cannot kill a party
-- member outright during turn mode; it knocks the character down instead.
local function applyHpFloor(sprite)
    pcall(EEex_GameObject_ApplyEffect, sprite, {
        ["effectID"]     = 208,
        ["effectAmount"] = 1,
        ["targetType"]   = 1,
        ["durationType"] = 0,
        ["duration"]     = 2,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = TAG,
    })
end

-- The death saving throw at the start of a downed creature's turn.
local function deathSave(sprite, entry)
    if entry.stable then
        note(string.format("%s is unconscious but stable.", nameOf(sprite)))
        return
    end
    local roll = math.random(1, 20)
    if BG5E.turn._forceSave then roll, BG5E.turn._forceSave = BG5E.turn._forceSave, nil end
    if roll == 20 then
        pcall(function() sprite.m_baseStats.m_hitPoints = 1 end)
        getUp(sprite, entry, "natural 20 on the death save, back at 1 hit point")
    elseif roll == 1 then
        addDeathFailures(sprite, entry, 2, "natural 1 on the death save")
    elseif roll >= 10 then
        entry.saves = (entry.saves or 0) + 1
        note(string.format("DEATH SAVE: %s rolls %d: success %d of 3.", nameOf(sprite), roll, entry.saves))
        if entry.saves >= 3 then
            entry.stable = true
            note(string.format("%s is stable.", nameOf(sprite)))
        end
    else
        addDeathFailures(sprite, entry, 1, "rolled " .. roll .. " on the death save")
    end
end

-- Runs with the pulse for every party member in the fight: keeps the hit
-- point floor up, knocks down whoever the engine's own damage brought to the
-- floor, brings back whoever was healed, and carries out a pending death.
local function healthTick()
    if not BG5E.turn.deathSaves then return end
    local clock = Infinity_GetClockTicks()
    for _, entry in ipairs(state.order or {}) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) and sideOf(sprite) == "party" and not isDead(sprite) then
            if entry.dead then
                -- Repeated with every pulse until the creature is really dead:
                -- a hit point floor still running would block the first try.
                if entry.killAt and clock >= entry.killAt then
                    entry.killTries = (entry.killTries or 0) + 1
                    if entry.killTries > 5 then
                        -- The creature cannot die (a hit point floor from the
                        -- game or another mod, as plot characters have): it
                        -- stays unconscious and stable instead.
                        entry.dead, entry.killAt = false, nil
                        entry.down, entry.stable, entry.fails = true, true, 0
                        note(string.format("%s cannot die (protected by the game); unconscious and stable instead.", nameOf(sprite)))
                    end
                    if entry.killTries >= 3 then
                        -- Something else keeps this creature alive (a floor
                        -- or protection not of our making): force it.
                        pcall(function() sprite.m_baseStats.m_hitPoints = 0 end)
                        pcall(EEex_GameObject_ApplyEffect, sprite, {
                            ["effectID"] = 12, ["effectAmount"] = 1, ["dwFlags"] = 0,
                            ["targetType"] = 2, ["durationType"] = 1,
                            ["sourceID"] = sprite.m_id, ["sourceTarget"] = sprite.m_id,
                        })
                    end
                    killNow(sprite)
                end
            else
                applyHpFloor(sprite)
                local ok, hp = pcall(function() return sprite.m_baseStats.m_hitPoints end)
                if ok then
                    if entry.down and hp > 1 then
                        getUp(sprite, entry, "healed to " .. hp .. " hit points")
                    elseif not entry.down and entry.lastHp and entry.lastHp > 1 and hp <= 1 then
                        knockDown(sprite, "damage from the engine")
                    end
                    entry.lastHp = hp
                end
            end
        end
    end
end

local convertedHp = {}
local function monsterOf(sprite)
    if not (BG5E.rules and BG5E.rules.monsterFor) then return nil end
    if sideOf(sprite) == "party" then return nil end
    local ok, entry = pcall(BG5E.rules.monsterFor, nameOf(sprite))
    return ok and entry or nil
end

-- Melee reach the BG1 way (Max, 2026-12-08: "Set reach to the same as
-- BG1"): the weapon's own range (1 for most, 2 for spears, staves and
-- halberds; 16 px each) plus room for the two bodies (4 px per point of
-- personal space, 3 for a human-sized creature) plus a little slack.
-- Two human-sized creatures with a sword: 52 px, about 3 ft, centre to
-- centre. The body part of the formula is a GUESS fitted to one observation
-- (the engine's own wolf attacks happened at 34 to 40 px); the personal
-- space field name is assumed too, with 3 as the fallback.
local function personalSpace(sprite)
    local ok, value = pcall(function() return sprite.m_animation.m_animation.m_personalSpace end)
    if ok and type(value) == "number" and value >= 1 and value <= 15 then return value end
    return 3
end
BG5E.turn.reachSlackPx = 12
reachFeet = function(a, b)
    local range = 1
    local ok, weapon = pcall(weaponOf, a)
    if ok and weapon and not weapon.ranged and type(weapon.range) == "number" then
        range = math.max(1, math.min(3, weapon.range))
    end
    local px = range * 16 + (personalSpace(a) + personalSpace(b)) * 4 + BG5E.turn.reachSlackPx
    return px / PX_PER_FOOT_X
end
BG5E.turn._reachFeet = reachFeet
BG5E.turn._personalSpace = personalSpace

-- Known monsters: lower current hit points to the 5e value, once per creature.
local function convertMonster(entry, sprite)
    local block = monsterOf(sprite)
    if not block then return end
    entry.block = block.srd
    local reward = BG5E.rules.challenge and BG5E.rules.challenge[block.srd]
    if reward and BG5E.rules.useMonsterXp and not entry.xpSet then
        -- The engine hands out the creature's experience value on death;
        -- make it the 5e value on the party's scale. Field name ASSUMED.
        entry.xpSet = true
        local want = math.floor(reward.xp / BG5E.rules.xpFactor + 0.5)
        local before, tried = statOf(sprite, 43, -1), {}
        for _, field in ipairs({ "m_xpValue", "m_XPValue", "m_nXPValue", "m_xp" }) do
            local okF = pcall(function()
                local old = sprite.m_baseStats[field]
                if type(old) ~= "number" then error("no field") end
                sprite.m_baseStats[field] = want
            end)
            table.insert(tried, field .. "=" .. tostring(okF))
            if okF then break end
        end
        local okA, after = pcall(function() return sprite.m_baseStats.m_xpValue end)
        table.insert(BG5E.turn._log, string.format("XP: %s is CR %s, 5e XP %d, engine reward wanted %d; engine value before %s, field now %s; fields %s",
            entry.name, tostring(reward.cr), reward.xp, want, tostring(before), tostring(okA and after), table.concat(tried, " ")))
    end
    if BG5E.rules.useMonsterHp and not convertedHp[entry.id] then
        convertedHp[entry.id] = true
        pcall(function()
            local hp = sprite.m_baseStats.m_hitPoints
            -- The stat block's hit points, whether that is fewer or more than
            -- the game gave it (Max, 2026-12-09: enemies get their 5e numbers).
            if hp ~= block.hp and hp > 0 then
                if hp < block.hp then
                    pcall(function()
                        local base = sprite.m_baseStats.m_maxHitPointsBase
                        if base < block.hp then sprite.m_baseStats.m_maxHitPointsBase = block.hp end
                    end)
                end
                sprite.m_baseStats.m_hitPoints = block.hp
            end
            table.insert(BG5E.turn._log, string.format("RULES: %s uses the %s stat block (AC %d, +%d, %dd%d%+d, speed %d ft); hit points %d -> %d%s",
                entry.name, block.srd, block.ac, block.hit, block.count, block.dice, block.bonus,
                block.speed, hp, sprite.m_baseStats.m_hitPoints, block.note and (" (" .. block.note .. ")") or ""))
        end)
    end
end

local function speedOf(sprite)
    local monster = monsterOf(sprite)
    local speed = ((monster and monster.speed) or BG5E.turn.baseSpeedFeet) * BG5E.turn.speedFactor
    if not monster and BG5E.rules and BG5E.rules.itemBonuses then
        local ok, bonuses = pcall(BG5E.rules.itemBonuses, sprite)
        if ok and bonuses then speed = speed * (bonuses.speed or 1) end
    end
    return speed
end

-- One attack, resolved by us.
local function resolveAttack(attacker, target)
    local weapon = weaponOf(attacker)
    local level = math.max(1, statOf(attacker, 34, 1))
    local proficiency = 2 + math.floor((math.min(level, 20) - 1) / 4)
    local attackerSheet = nil
    if sideOf(attacker) == "party" and BG5E.rules and BG5E.rules.character then
        local okS, sheet = pcall(BG5E.rules.character, attacker)
        if okS and sheet then proficiency, attackerSheet = sheet.proficiency, sheet end
    end
    local abilityMod = abilityModifier(statOf(attacker, weapon.ranged and 40 or 36, 10))
    local magic = 0
    if sideOf(attacker) == "party" and BG5E.rules and BG5E.rules.weapon then
        -- Party weapons the 5e way: dice by weapon kind, finesse, and a magic
        -- weapon's bonus on both the attack roll and the damage.
        local okW, five = pcall(BG5E.rules.weapon, attacker)
        if okW and five then
            weapon.count, weapon.dice = five.count, five.dice
            if five.ranged then weapon.ranged = true end
            local str, dex = abilityModifier(statOf(attacker, 36, 10)), abilityModifier(statOf(attacker, 40, 10))
            -- The sheet's Strength counts 18/00 as 19.
            if attackerSheet then str, dex = attackerSheet.mods.str, attackerSheet.mods.dex end
            if five.ranged and not five.finesse then abilityMod = dex
            elseif five.finesse then abilityMod = math.max(str, dex)
            else abilityMod = weapon.ranged and dex or str end
            magic = five.magic
            weapon.bonus = magic + (five.extraDamage or 0) + (attackerSheet and attackerSheet.itemDamage or 0)
            magic = magic + (five.extraHit or 0) -- counted with the weapon's bonus to hit
            weapon.damageType = five.damageType
            weapon.hitItems = five.hitItems
            weapon.info = (weapon.info or "") .. "; 5e: " .. five.detail
        elseif not okW then
            weapon.info = (weapon.info or "") .. "; 5e weapon lookup failed: " .. tostring(five)
        end
    end
    local attackBonus = proficiency + abilityMod + magic
    if attackerSheet then
        -- Bracers and helmets that help (or hinder) attacks.
        attackBonus = attackBonus + (attackerSheet.itemAttack or 0) + (weapon.ranged and (attackerSheet.itemRanged or 0) or 0)
    end
    if sideOf(attacker) ~= "party" then
        -- A monster the rules table does not know: use whichever is better,
        -- the 5e-style bonus or its own THAC0 translated (THAC0 20 = +2), so
        -- creatures without ability scores stay sensible. Party members never
        -- use THAC0.
        attackBonus = math.max(attackBonus, 22 - statOf(attacker, 7, 20))
    end
    local armorClass = 20 - statOf(target, 2, 10)
    if sideOf(target) == "party" and BG5E.rules and BG5E.rules.character then
        local okT, sheet = pcall(BG5E.rules.character, target)
        if okT and sheet then armorClass = sheet.armorClass end
    end
    if not weapon.ranged then
        table.insert(BG5E.turn._log, string.format("REACH: %s to %s: %.0f px apart (%.1f ft), reach %.1f ft; personal space %d and %d, weapon range %s",
            nameOf(attacker), nameOf(target), feetBetween(attacker, target) * PX_PER_FOOT_X, feetBetween(attacker, target),
            reachFeet(attacker, target), personalSpace(attacker), personalSpace(target), tostring(weapon.range)))
    end
    local source = ""
    local attackerBlock, targetBlock = monsterOf(attacker), monsterOf(target)
    if attackerBlock then
        -- The stat block's bonus and damage already include the ability modifier.
        attackBonus, abilityMod = attackerBlock.hit, 0
        weapon.count, weapon.dice, weapon.bonus = attackerBlock.count, attackerBlock.dice, attackerBlock.bonus
        if attackerBlock.ranged ~= nil then weapon.ranged = attackerBlock.ranged end
        if attackerBlock.damageType then weapon.damageType = attackerBlock.damageType end
        source = " [" .. attackerBlock.srd .. "]"
    end
    if targetBlock then armorClass = targetBlock.ac end

    playSequence(attacker, weapon.ranged and SEQ_SHOOT or SEQ_MELEE)
    state.idleAt = Infinity_GetClockTicks() + 900
    state.idleId = attacker.m_id
    state.sampleAt = Infinity_GetClockTicks() + 250

    -- Weapons that are better against this kind of creature.
    local typeBonus, typeText = 0, ""
    if weapon.hitItems and BG5E.rules and BG5E.rules.typeBonus then
        local okT, bonus, text = pcall(BG5E.rules.typeBonus, weapon.hitItems, target)
        if okT and bonus > 0 then
            typeBonus, typeText = bonus, text
            attackBonus = attackBonus + bonus
            weapon.info = (weapon.info or "") .. "; " .. text
        end
    end
    local roll = math.random(1, 20)
    if BG5E.turn._forceRoll then
        roll = BG5E.turn._forceRoll
        BG5E.turn._forceRoll = nil
    end
    table.insert(BG5E.turn._log, string.format("%s weapon: %s", nameOf(attacker),
        weapon.info or "could not be read, using 1d6 melee"))
    local total = roll + attackBonus
    local header = string.format("%s%s attacks %s (%s): d20 %d + %d = %d vs AC %d",
        nameOf(attacker), source, nameOf(target), weapon.ranged and "ranged" or "melee",
        roll, attackBonus, total, armorClass)

    if roll == 1 or (roll ~= 20 and total < armorClass) then
        note(header .. ": miss")
        return false
    end

    local targetEntry = entryOf(target)
    if targetEntry and targetEntry.down then
        -- A hit on an unconscious creature is a failed death save; from
        -- within 5 ft it is a critical hit and counts as two.
        local close = feetBetween(attacker, target) <= reachFeet(attacker, target)
        note(header .. ": hit on an unconscious creature")
        addDeathFailures(target, targetEntry, close and 2 or 1, close and "hit from within 5 ft" or "hit while down")
        return true
    end

    local diceCount = weapon.count * (roll == 20 and 2 or 1)
    local damage = weapon.bonus + abilityMod + typeBonus
    for _ = 1, diceCount do damage = damage + math.random(1, weapon.dice) end
    if damage < 1 then damage = 1 end
    -- Resistance from the target's worn items halves the damage.
    local resisted = false
    if BG5E.rules and BG5E.rules.resistDamage then
        local okR, after, did = pcall(BG5E.rules.resistDamage, target, damage, weapon.damageType or "bludgeoning", weapon.ranged)
        if okR and did then damage, resisted = after, true end
    end
    -- Extra damage of the weapon itself (fire, cold and so on).
    local extraNote = ""
    if weapon.hitItems and BG5E.rules and BG5E.rules.onHitDamage then
        local okX, extra, text, conditions = pcall(BG5E.rules.onHitDamage, weapon.hitItems, target, roll == 20)
        if okX then
            damage = damage + extra
            if text ~= "" then extraNote = ", plus " .. text end
            if conditions and conditions.stun and targetEntry then
                targetEntry.stun, targetEntry.stunDc = conditions.stun, conditions.dc
            end
        else
            extraNote = ", extra effects failed: " .. tostring(extra)
        end
        if typeText ~= "" then extraNote = ", " .. typeText .. extraNote end
    end

    local rolledDamage = damage -- what the hit dealt, before the 1 hit point kept for an unconscious character
    local dropped = false
    if BG5E.turn.deathSaves and sideOf(target) == "party" and targetEntry then
        local okNow, hpNow = pcall(function() return target.m_baseStats.m_hitPoints end)
        if okNow and damage >= hpNow then
            local okMax, hpMax = pcall(EEex_Sprite_GetStat, target, 1)
            if okMax and type(hpMax) == "number" and hpMax > 0 and damage - hpNow >= hpMax then
                -- Massive damage: the leftover equals the hit point maximum.
                note(header .. string.format(": hit for %d, massive damage", damage))
                addDeathFailures(target, targetEntry, 3, "massive damage")
                return true
            end
            dropped = true
            damage = math.max(hpNow - 1, 0)
        end
    end
    if damage > 0 then EEex_GameObject_ApplyEffect(target, {
        ["effectID"]     = 12, -- damage
        ["effectAmount"] = damage,
        -- The damage type in the high word, so the game's own line names it
        -- (piercing 16, slashing 256, bludgeoning 0).
        ["dwFlags"]      = (({ piercing = 16, slashing = 256, acid = 1, cold = 2, lightning = 4, fire = 8, poison = 32, force = 64 })[weapon.damageType or ""] or 0) * 65536,
        ["targetType"]   = 2,
        ["durationType"] = 1,
        ["sourceID"]     = attacker.m_id,
        ["sourceTarget"] = target.m_id,
    }) end
    if dropped then knockDown(target, "hit by " .. nameOf(attacker)) end
    local okHp, hpBefore = pcall(function() return target.m_baseStats.m_hitPoints end)
    note(string.format("%s: %s for %d (%dd%d%+d%s); target now has %s hit points", header, roll == 20 and "CRITICAL HIT" or "hit",
        rolledDamage, diceCount, weapon.dice, weapon.bonus + abilityMod + typeBonus,
        (resisted and (", halved by resistance to " .. (weapon.damageType or "bludgeoning")) or "") .. extraNote, tostring(okHp and hpBefore)))
    return true
end

-- The acting creature wants to attack `target`: do it now if in reach,
-- otherwise remember it and resolve when the creature gets there.
-- Returns "done", "pending" or "refused".
local function wantAttack(attacker, target)
    if (state.attacksLeft or 0) <= 0 then
        if not state.saidSpent then
            state.saidSpent = true
            note(nameOf(attacker) .. " has already attacked this turn.")
        end
        return "refused"
    end
    local weapon = weaponOf(attacker)
    if weapon.ranged or feetBetween(attacker, target) <= reachFeet(attacker, target) then
        state.attacksLeft = state.attacksLeft - 1
        state.pendingTargetId = nil
        resolveAttack(attacker, target)
        return "done"
    end
    state.pendingTargetId = target.m_id
    return "pending"
end

local function nearestOfSide(sprite, side)
    local best, bestFeet = nil, nil
    for _, entry in ipairs(state.order) do
        local other = EEex_GameObject_Get(entry.id)
        if other and EEex_GameObject_IsSprite(other) and not isDead(other)
            and other.m_id ~= sprite.m_id and sideOf(other) == side then
            local feet = feetBetween(sprite, other)
            if entry.down then feet = feet + 1000 end -- standing targets first
            if not bestFeet or feet < bestFeet then best, bestFeet = other, feet end
        end
    end
    return best, bestFeet
end

-- Our own enemy turn: walk to the nearest party member and attack once.
-- After an enemy's attack: attack again if its stat block has Multiattack
-- left, otherwise end the turn once the swing has played out.
local function afterEnemyAttack(result)
    local clock = Infinity_GetClockTicks()
    if result == "done" and (state.attacksLeft or 0) > 0 then
        state.enemyStartAt = clock + 1000
    else
        state.endAt = clock + 1300
    end
end

-- Ends a walk under way: a new move order to the spot the creature stands on
-- is the only thing found to make the engine drop its path (0.0.29).
local function stopWalk(sprite)
    state.stopPass = sprite.m_id
    giveOrder(sprite, string.format("MoveToPoint([%d.%d])", sprite.m_pos.x, sprite.m_pos.y))
end

-- Where an attacker should walk to hit `target`: a spot just inside reach,
-- on the attacker's side of the target (the target's own spot is taken, and
-- the engine does not walk into it). `turn` swings the spot round the
-- target by that many degrees, to try another side when the first is taken.
local function approachOrder(sprite, target, turn)
    local dx = (sprite.m_pos.x - target.m_pos.x) / PX_PER_FOOT_X
    local dy = (sprite.m_pos.y - target.m_pos.y) / PX_PER_FOOT_Y
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 0.01 then dx, dy, length = 1, 0, 1 end
    local angle = math.rad(turn or 0)
    local ux, uy = dx / length, dy / length
    ux, uy = ux * math.cos(angle) - uy * math.sin(angle), ux * math.sin(angle) + uy * math.cos(angle)
    local feet = math.max(1.5, reachFeet(sprite, target) - 1)
    giveOrder(sprite, string.format("MoveToPoint([%d.%d])",
        math.floor(target.m_pos.x + ux * feet * PX_PER_FOOT_X + 0.5),
        math.floor(target.m_pos.y + uy * feet * PX_PER_FOOT_Y + 0.5)))
end

local function startEnemyTurn(sprite)
    local target = nearestOfSide(sprite, "party")
    if not target then
        state.endAt = Infinity_GetClockTicks() + 300
        return
    end
    local result = wantAttack(sprite, target)
    if result == "pending" then
        state.stallTries = 0
        approachOrder(sprite, target, 0)
    else
        afterEnemyAttack(result)
    end
end

-- Called every frame for the acting creature while own combat is on.
local function combatTick(sprite)
    local clock = Infinity_GetClockTicks()
    if state.sampleAt and clock >= state.sampleAt then
        state.sampleAt = nil
        local swinger = EEex_GameObject_Get(state.idleId)
        if swinger and EEex_GameObject_IsSprite(swinger) then
            local ok, seq = pcall(function() return swinger.m_nSequence end)
            table.insert(BG5E.turn._log, string.format("%s animation 0.25 s after the attack: sequence %s",
                nameOf(swinger), tostring(ok and seq)))
        end
    end
    if state.idleAt and clock >= state.idleAt then
        local swinger = EEex_GameObject_Get(state.idleId)
        if swinger and EEex_GameObject_IsSprite(swinger) and not isDead(swinger) then standIdle(swinger) end
        state.idleAt = nil
    end
    if state.pendingTargetId then
        local target = EEex_GameObject_Get(state.pendingTargetId)
        if not target or not EEex_GameObject_IsSprite(target) or isDead(target) then
            state.pendingTargetId = nil
        elseif feetBetween(sprite, target) <= reachFeet(sprite, target) then
            cancelCurrentAction(sprite, false)
            stopWalk(sprite)
            local result = wantAttack(sprite, target)
            if sideOf(sprite) == "hostile" then afterEnemyAttack(result) end
        elseif state.outOfMovement then
            note(string.format("%s cannot reach %s this turn (%.0f ft away).",
                nameOf(sprite), nameOf(target), feetBetween(sprite, target)))
            state.pendingTargetId = nil
            if sideOf(sprite) == "hostile" then state.endAt = clock + 500 end
        end
        -- A hostile creature that stands still for a second while it still
        -- wants to attack is blocked (by other creatures, usually): it gives
        -- up the turn instead of waiting out the time limit.
        if state.pendingTargetId and sideOf(sprite) == "hostile" then
            local x, y = sprite.m_pos.x, sprite.m_pos.y
            if state.stallX ~= x or state.stallY ~= y or state.stallId ~= sprite.m_id then
                state.stallX, state.stallY, state.stallId, state.stallAt = x, y, sprite.m_id, clock
            elseif clock - state.stallAt > 1000 and (state.stallTries or 0) < 2 and not state.outOfMovement then
                -- Try the spot on another side of the target first.
                state.stallAt = clock
                state.stallTries = (state.stallTries or 0) + 1
                approachOrder(sprite, target, state.stallTries == 1 and 60 or -60)
            elseif clock - state.stallAt > 1000 then
                state.stallAt = clock
                note(string.format("%s is blocked and cannot reach %s this turn (%.0f ft away, reach %.1f ft).",
                    nameOf(sprite), nameOf(target), feetBetween(sprite, target), reachFeet(sprite, target)))
                cancelCurrentAction(sprite, false)
                stopWalk(sprite)
                state.pendingTargetId = nil
                state.endAt = clock + 500
            end
        end
    end
end

-- The view jumps to the creature whose turn begins (script action
-- MoveViewObject, id 50, queued once the drain is over; not run "instantly",
-- which EEex only allows for actions listed in INSTANT.IDS).
BG5E.turn.followCamera = true
local function centreView(sprite)
    if not BG5E.turn.followCamera then return end
    local ok, err = pcall(giveOrder, sprite, "MoveViewObject(Myself,INSTANT)")
    state.viewNote = ok and "ordered" or ("failed: " .. tostring(err))
end

-- Party chatter off in turn mode (Max, 2026-12-09): no banter between
-- companions, and the timers behind the idle, tired and mood remarks are
-- held back. The field names come from the engine bindings; which of them
-- exist on a creature and which one drives which remark is NOT known yet,
-- so each is tried on its own and the outcome is kept for the test log.
BG5E.turn.quiet = true
local QUIET_FIELDS = { "m_nBoredTime", "m_boredCount", "m_bored", "m_bHappinessChanged", "m_interactionCounter", "m_talkingCounter" }
BG5E.turn.quietSeen = {}
local function quietParty()
    if not BG5E.turn.quiet then return end
    for _, entry in ipairs(state.order) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) and sideOf(sprite) == "party" then
            for _, field in ipairs(QUIET_FIELDS) do
                local ok, value = pcall(function() return sprite[field] end)
                if ok and type(value) == "number" then
                    if value ~= 0 then
                        BG5E.turn.quietSeen[field] = "number, was " .. tostring(value)
                        pcall(function() sprite[field] = 0 end)
                    elseif not BG5E.turn.quietSeen[field] then
                        BG5E.turn.quietSeen[field] = "number, 0"
                    end
                elseif ok and type(value) == "boolean" then
                    if value then
                        BG5E.turn.quietSeen[field] = "boolean, was true"
                        pcall(function() sprite[field] = false end)
                    elseif not BG5E.turn.quietSeen[field] then
                        BG5E.turn.quietSeen[field] = "boolean, false"
                    end
                elseif not BG5E.turn.quietSeen[field] then
                    BG5E.turn.quietSeen[field] = ok and type(value) or "no such field"
                end
            end
        end
    end
end
local function banterBlock(on)
    if not BG5E.turn.quiet then return end
    for _, entry in ipairs(state.order) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) and sideOf(sprite) == "party" then
            pcall(EEex_Action_QueueResponseStringOnAIBase, on and "BanterBlockFlag(TRUE)" or "BanterBlockFlag(FALSE)", sprite)
            return
        end
    end
end

-- Selection (Max, 2026-12-09): on a party member's turn that character
-- alone is selected, so orders and the action bar belong to it. The
-- selection from before the fight comes back when turn mode ends.
BG5E.turn.selectActing = true
local function selectedIds()
    local ids = {}
    local ok = pcall(function()
        for _, id in ipairs(EEex_Sprite_GetAllSelectedIDs()) do table.insert(ids, id) end
    end)
    if not ok or #ids == 0 then
        local okS, one = pcall(EEex_Sprite_GetSelected)
        if okS and one then ids = { one.m_id } end
        return ids, false
    end
    return ids, true
end
local function selectOnly(ids)
    local ok, err = pcall(function()
        local engine = EngineGlobals.g_pBaldurChitin.m_pObjectGame
        engine:UnselectAll()
        for _, id in ipairs(ids) do engine:SelectCharacter(id, false) end
        engine:SelectToolbar()
    end)
    if not ok then BG5E.turn.selectError = tostring(err) end
    return ok
end
local function selectActing(sprite, onlyIfSure)
    if not BG5E.turn.selectActing or sideOf(sprite) ~= "party" then return end
    local now, exact = selectedIds()
    -- Without the full list we cannot tell a changed selection from an
    -- unchanged one; then the selection is only set at the start of a turn.
    if onlyIfSure and not exact then return end
    if exact and #now == 1 and now[1] == sprite.m_id then return end
    if not state.selectionBefore then state.selectionBefore = now end
    if selectOnly({ sprite.m_id }) then state.selectedFor = sprite.m_id end
end
BG5E.turn._selectedIds = selectedIds

local function beginTurn(sprite, previous)
    if state.mode == "timestop" then
        if previous then removeOurEffects(previous) end
        applyTimeStop(sprite, TURN_SECONDS)
    else
        removeOurEffects(sprite)
        holdOthers(sprite.m_id)
    end

    state.lastX, state.lastY = sprite.m_pos.x, sprite.m_pos.y
    state.movedFeet = 0
    state.speedFeet = speedOf(sprite)
    state.outOfMovement = false
    state.stop, state.rootFallback, state.stopPass, state.stopPassSeen = nil, nil, nil, nil
    state.enemyDeadline = nil
    state.lastBusy = 0 -- a party turn starts paused, waiting for an order
    state.attacksLeft = 1
    do
        local block = monsterOf(sprite)
        if block and block.attacks then state.attacksLeft = block.attacks end
        if not block and sideOf(sprite) == "party" and BG5E.rules and BG5E.rules.character then
            -- Extra Attack for the martial classes from level 5.
            local okS, sheet = pcall(BG5E.rules.character, sprite)
            if okS and sheet then state.attacksLeft = sheet.attacks end
        end
    end
    state.pendingTargetId = nil
    state.endAt = nil
    state.enemyStartAt = nil
    state.saidSpent = false
    state.saidAuto = false
    -- Drop whatever the creature was doing or had queued before its turn began.
    clearAllActions(sprite)
    pcall(function()
        if sprite.m_nSequence == 10 then standIdle(sprite) end
    end)

    centreView(sprite)
    selectActing(sprite)

    local ownEntry = entryOf(sprite)
    if ownEntry and ownEntry.down then
        say(string.format("Turn: %s is unconscious.", nameOf(sprite)))
        deathSave(sprite, ownEntry)
        state.endAt = Infinity_GetClockTicks() + 2000
        return
    end

    if ownEntry and (ownEntry.stun or 0) > 0 then
        -- Stunned (5e): the turn is lost. A new saving throw at each of its
        -- turns ends the stun early; it ends anyway when its turns run out.
        ownEntry.stun = ownEntry.stun - 1
        local passed, total = false, 0
        if BG5E.rules and BG5E.rules.savingThrow then
            local okS, ok2, _, sum = pcall(BG5E.rules.savingThrow, sprite, "con", ownEntry.stunDc or 13)
            if okS then passed, total = ok2, sum end
        end
        if passed or ownEntry.stun <= 0 then
            ownEntry.stun = nil
            note(string.format("Turn: %s is stunned and loses this turn; the stun ends now%s.", nameOf(sprite),
                passed and string.format(" (Con save %d)", total) or ""))
        else
            note(string.format("Turn: %s is stunned and loses this turn (Con save %d failed, %d more).",
                nameOf(sprite), total, ownEntry.stun))
        end
        state.endAt = Infinity_GetClockTicks() + 1500
        return
    end

    local side, ea = sideOf(sprite)
    if side == "hostile" then
        state.enemyDeadline = Infinity_GetClockTicks() + BG5E.turn.enemySeconds * 1000
        if BG5E.turn.ownCombat and state.mode == "hold" then
            -- Start a moment later, so the last pause pulse has worn off and
            -- the creature can animate.
            state.enemyStartAt = Infinity_GetClockTicks() + 1100
        else
            local ok, err = pcall(EEex_Action_QueueResponseStringOnAIBase,
                "AttackOneRound(NearestEnemyOf(Myself))", sprite)
            if not ok then say("Could not order the enemy to attack: " .. tostring(err)) end
        end
        say(string.format("Turn: %s (enemy).", nameOf(sprite)))
    else
        say(string.format("Turn: %s. %d ft of movement. Space ends the turn.",
            nameOf(sprite), state.speedFeet))
    end
end

-- Moves to the next living, non-neutral creature and gives it the Time Stop.
local function advance()
    local previous = spriteAt(state.index)
    if previous and BG5E.turn.roundDurations then
        -- End of this creature's turn: its effects lose one round.
        local ok, err = pcall(shiftDurations, previous, -TICKS_PER_ROUND)
        if not ok then say("duration tick failed: " .. tostring(err)) end
    end
    if BG5E.turn.autoStart and livingHostiles() == 0 then
        say("No enemies left. Turn-based mode ends.")
        BG5E.turn.stop()
        return
    end
    for _ = 1, #state.order do
        state.index = state.index + 1
        if state.index > #state.order then
            state.index = 1
            state.round = state.round + 1
            say("--- Round " .. state.round .. " ---")
        end
        local sprite = spriteAt(state.index)
        if sprite and sideOf(sprite) ~= "neutral" then
            beginTurn(sprite, previous)
            return
        end
    end
    say("Nobody left who can act. Ending turn-based mode.")
    BG5E.turn.stop()
end

function BG5E.turn.start(anchorSprite)
    guarded("turn.start", function()
        local anchor = anchorSprite or EEex_Sprite_GetSelected()
        if not anchor then
            say("Select exactly one character first.")
            return
        end

        local seen, order = {}, {}
        local function add(sprite)
            if seen[sprite.m_id] or isDead(sprite) then return end
            seen[sprite.m_id] = true
            table.insert(order, {
                id   = sprite.m_id,
                name = nameOf(sprite),
                side = sideOf(sprite),
                roll = math.random(1, 20) + dexModifier(sprite),
            })
        end

        add(anchor)
        -- The whole party takes part, wherever its members stand.
        for i = 0, 5 do
            local okM, member = pcall(EEex_Sprite_GetInPortrait, i)
            if okM and member then add(member) end
        end
        for _, other in ipairs(EEex_Sprite_GetAllOfTypeStringInRange(anchor, "[ANYONE]", RANGE, false, false)) do
            -- Bystanders (neutral allegiance) take no turns.
            if EEex_GameObject_IsSprite(other) and sideOf(other) ~= "neutral" then add(other) end
        end

        table.sort(order, function(a, b) return a.roll > b.roll end)

        if not state.tickSeen then
            -- The tick menu was not running yet; load and show it now.
            pcall(EEex_Menu_LoadFile, "BG5ETICK")
            pcall(Infinity_PushMenu, "BG5E_Tick_Menu")
            say("Tick was not running; started it now.")
        end

        state.mode = (BG5E.turn.freezeMode == "timestop") and "timestop" or "hold"
        state.ids = {}
        for _, entry in ipairs(order) do state.ids[entry.id] = true end
        state.lastGameTime = gameTime()
        state.order = order
        for _, entry in ipairs(order) do
            local sprite = EEex_GameObject_Get(entry.id)
            if sprite then convertMonster(entry, sprite) end
            if sprite and entry.side == "party" and BG5E.rules and BG5E.rules.applyMaxHp then
                local okH, noteH = pcall(BG5E.rules.applyMaxHp, sprite)
                table.insert(BG5E.turn._log, string.format("HP: %s: %s", entry.name, tostring(noteH)))
            end
        end
        local okV, before = pcall(EEex_Sprite_GetStat, anchor, 147)
        state.visionBefore = okV and before or "?"
        visionAll()
        state.lastVision = Infinity_GetClockTicks()
        -- Party AI off while turn mode is on, so characters only follow orders.
        state.partyAiWasOn = nil
        pcall(function()
            state.partyAiWasOn = game:GetPartyAI() and true or false
            if state.partyAiWasOn then
                game:ToggleAI()
                aiButtonToggle = 0
            end
        end)
        state.active = true
        state.order = order
        state.banterAt = Infinity_GetClockTicks() + 400
        state.index = 0
        state.round = 1
        say(string.format("Turn-based mode on (%s): %d creatures.", state.mode, #order))
        advance()
        printOrder()
    end)
end

function BG5E.turn.next()
    guarded("turn.next", function()
        if not state.active then
            say("Turn-based mode is off. Use BG5E.turn.start() first.")
            return
        end
        advance()
    end)
end

function BG5E.turn.order()
    guarded("turn.order", function()
        if not state.active then say("Turn-based mode is off.") return end
        printOrder()
    end)
end

function BG5E.turn.status()
    guarded("turn.status", function()
        if not state.active then say("Turn-based mode is off.") return end
        local sprite = spriteAt(state.index)
        say(string.format("Round %d, acting: %s, moved %.0f of %d ft.", state.round,
            sprite and nameOf(sprite) or "nobody", state.movedFeet, state.speedFeet or BG5E.turn.speedFeet))
    end)
end

function BG5E.turn.effects()
    guarded("turn.effects", function()
        local sprite = EEex_Sprite_GetSelected()
        if not sprite then say("Select exactly one character first.") return end
        local now, count = gameTime(), 0
        EEex_Utility_IterateCPtrList(sprite.m_timedEffectList, function(effect)
            if effect.m_durationType == TIMED_ABSOLUTE and not OUR_TAGS[string.upper(effect.m_sourceRes:get())] then
                count = count + 1
                say(string.format("  effect %d from %s: %.1f rounds left", effect.m_effectId,
                    effect.m_sourceRes:get(), (effect.m_duration - now) / TICKS_PER_ROUND))
            end
        end)
        say(string.format("%s has %d timed effects.", nameOf(sprite), count))
    end)
end

function BG5E.turn.stop()
    guarded("turn.stop", function()
        local current = spriteAt(state.index)
        state.active = false
        state.enemyDeadline = nil
        for _, entry in ipairs(state.order) do
            local sprite = EEex_GameObject_Get(entry.id)
            if sprite and EEex_GameObject_IsSprite(sprite) then
                removeOurEffects(sprite)
                if entry.koUntil then removeUnconscious(sprite, entry) end
            end
            entry.held = false
        end
        if current and state.mode == "timestop" then
            -- A one-second Time Stop replaces the long one, in case removing the
            -- effect alone does not end the engine's freeze.
            applyTimeStop(current, 1)
        end
        pcall(function()
            if state.partyAiWasOn and not game:GetPartyAI() then
                game:ToggleAI()
                aiButtonToggle = 1
            end
            state.partyAiWasOn = nil
        end)
        banterBlock(false)
        if state.selectionBefore then
            if #state.selectionBefore > 0 then selectOnly(state.selectionBefore) end
            state.selectionBefore, state.selectedFor = nil, nil
        end
        autoArmed = false
        for _, entry in ipairs(state.order) do entry.down = false end
        say("Turn-based mode off.")
    end)
end

-- Automatic start (Max, 2026-12-08): turn mode begins by itself as soon as a
-- party member sights a hostile creature. After the mode ends it re-arms once
-- no hostile is in sight, so stopping by hand does not restart it at once.
BG5E.turn.clickToAttack = true
BG5E.turn.autoStart = true
BG5E.turn.sightPixels = 448 -- the engine's default sight radius

local function sightedHostile()
    for i = 0, 5 do
        local okM, member = pcall(EEex_Sprite_GetInPortrait, i)
        if okM and member and not isDead(member) then
            local okL, list = pcall(EEex_Sprite_GetAllOfTypeStringInRange, member, "[ANYONE]",
                BG5E.turn.sightPixels, true, false)
            if okL and list then
                for _, other in ipairs(list) do
                    if EEex_GameObject_IsSprite(other) and not isDead(other) and sideOf(other) == "hostile" then
                        return member, other
                    end
                end
            end
        end
    end
    return nil
end
BG5E.turn._sighted = sightedHostile

local function autoStartTick()
    if not BG5E.turn.autoStart or state.active then return end
    local clock = Infinity_GetClockTicks()
    if clock < autoCheckAt then return end
    autoCheckAt = clock + 500
    if worldScreen ~= e:GetActiveEngine() then return end
    local member, hostile = sightedHostile()
    if not member then
        autoArmed = true
        return
    end
    if not autoArmed then return end
    autoArmed = false
    if BG5E_AUTORUN then
        -- Test runs start the mode themselves; only record the sighting.
        if not state.autoNoted then
            state.autoNoted = true
            table.insert(BG5E.turn._log, string.format("AUTOSTART would begin here: %s sights %s at %.0f ft",
                nameOf(member), nameOf(hostile), feetBetween(member, hostile)))
        end
        return
    end
    say(string.format("%s sights %s. Turn-based mode begins.", nameOf(member), nameOf(hostile)))
    BG5E.turn.start(member)
end

-- Hostiles that come into a party member's sight during the fight join the
-- end of the turn order with their own initiative roll.
local joinCheckAt = 0
local function joinTick()
    local clock = Infinity_GetClockTicks()
    if clock < joinCheckAt then return end
    joinCheckAt = clock + 1000
    for _, entry in ipairs(state.order) do
        if entry.side == "party" then
            local member = EEex_GameObject_Get(entry.id)
            if member and EEex_GameObject_IsSprite(member) and not isDead(member) then
                local okL, list = pcall(EEex_Sprite_GetAllOfTypeStringInRange, member, "[ANYONE]",
                    BG5E.turn.sightPixels, true, false)
                for _, other in ipairs(okL and list or {}) do
                    if EEex_GameObject_IsSprite(other) and not state.ids[other.m_id]
                        and not isDead(other) and sideOf(other) == "hostile" then
                        local new = {
                            id   = other.m_id,
                            name = nameOf(other),
                            side = "hostile",
                            roll = math.random(1, 20) + dexModifier(other),
                            held = true,
                        }
                        state.ids[other.m_id] = true
                        table.insert(state.order, new)
                        clearAllActions(other)
                        convertMonster(new, other)
                        applyVision(other)
                        state.lastPulse = 0
                        note(string.format("JOINS: %s comes into %s's sight and joins the fight (initiative %d).",
                            new.name, entry.name, new.roll))
                    end
                end
            end
        end
    end
end

livingHostiles = function()
    local count = 0
    for _, entry in ipairs(state.order or {}) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) and not isDead(sprite) and sideOf(sprite) == "hostile" then
            count = count + 1
        end
    end
    return count
end

-- Runs every frame from BG5ETICK.menu. Tracks how far the acting creature has
-- walked, stops it when its movement is spent, and ends enemy turns on time.
function BG5E_Turn_Tick()
    state.tickSeen = true
    pcall(flushOrders)
    if BG5E_UI_Tick then pcall(BG5E_UI_Tick) end
    if BG5E_Ground_Tick then pcall(BG5E_Ground_Tick) end
    if BG5E_Auto_Tick then pcall(BG5E_Auto_Tick) end
    if BG5E_SelfTest_Tick then pcall(BG5E_SelfTest_Tick) end
    pcall(autoStartTick)
    if not state.active then return false end
    local ok, err = pcall(function()
        local sprite = spriteAt(state.index)
        if not sprite then
            advance() -- the acting creature died or left
            return
        end

        -- Round durations: hand back whatever game time passed since the last
        -- frame, so effect timers stand still between turn ends.
        if BG5E.turn.roundDurations then
            local now = gameTime()
            local delta = now - (state.lastGameTime or now)
            state.lastGameTime = now
            if delta > 0 and delta < 1000 then
                for _, entry in ipairs(state.order) do
                    local other = EEex_GameObject_Get(entry.id)
                    if other and EEex_GameObject_IsSprite(other) then
                        shiftDurations(other, delta)
                    end
                end
            end
        end

        -- Pause management. Time runs only while the acting creature has
        -- something to do (plus a short linger so arrows can land).
        if worldScreen == e:GetActiveEngine() then
            -- Keep the acting party member the only one selected.
            if sideOf(sprite) == "party" and not state.endAt then selectActing(sprite, true) end
            local wantPaused = false
            if state.mode == "hold" and BG5E.turn.autoPause and sideOf(sprite) == "party" then
                local now = Infinity_GetClockTicks()
                local busy = sprite.m_curAction.m_actionID ~= 0
                    or sprite.m_queuedActions.m_nCount > 0
                if busy then state.lastBusy = now end
                wantPaused = (now - state.lastBusy) > BG5E.turn.lingerMs
            end
            local paused = worldScreen:CheckIfPaused() and true or false
            if paused ~= wantPaused then
                EEex_GameState_TogglePause(false)
            end
        end

        local x, y = sprite.m_pos.x, sprite.m_pos.y
        local dx = (x - state.lastX) / PX_PER_FOOT_X
        local dy = (y - state.lastY) / PX_PER_FOOT_Y
        state.lastX, state.lastY = x, y
        state.movedFeet = state.movedFeet + math.sqrt(dx * dx + dy * dy)

        -- The stop order takes about 0.3 s to bite, so give it slightly early.
        if state.movedFeet >= (state.speedFeet or BG5E.turn.speedFeet) - BG5E.turn.stopLeadFeet and not state.outOfMovement then
            state.outOfMovement = true
            state.lastPulse = 0
            clearAllActions(sprite)
            say(nameOf(sprite) .. " is out of movement.")
            -- Setting the action id to 0 does not stop a walk under way, and
            -- neither do ClearActions or the path fields (0.0.26 to 0.0.28).
            -- Try replacing the walk with a new order to the spot it stands on.
            state.stop = { stage = 1, at = Infinity_GetClockTicks() + 700, x = x, y = y }
            state.stopPass = sprite.m_id
            giveOrder(sprite, string.format("MoveToPoint([%d.%d])", x, y))
            diag(string.format("STOP try 1 MoveToPoint to own position %d,%d; %s", x, y, pathText(sprite)))
        end
        if state.stop and state.outOfMovement and Infinity_GetClockTicks() >= state.stop.at then
            local stop = state.stop
            local moved = math.abs(x - stop.x) + math.abs(y - stop.y)
            local recent = math.abs(x - (stop.px or x)) + math.abs(y - (stop.py or y))
            if stop.settling then
                if recent <= 2 then
                    diag(string.format("STOP try %d worked: %d px after the order, standing still now; sequence %s; pass action id %s; %s",
                        stop.stage, moved, tostring(sprite.m_nSequence), tostring(state.stopPassSeen), pathText(sprite)))
                    pcall(standIdle, sprite)
                    state.stop, state.stopPass = nil, nil
                elseif stop.stage == 1 then
                    diag(string.format("STOP try 1 failed (%d px in the last 0.3 s; pass action id %s). Try 2 JumpToPoint to own position.",
                        recent, tostring(state.stopPassSeen)))
                    state.stopPassSeen = nil
                    state.stopPass = sprite.m_id
                    giveOrder(sprite, string.format("JumpToPoint([%d.%d])", x, y))
                    state.stop = { stage = 2, at = Infinity_GetClockTicks() + 500, x = x, y = y }
                else
                    diag(string.format("STOP try 2 failed (%d px in the last 0.3 s; pass action id %s). Falling back to the root.",
                        recent, tostring(state.stopPassSeen)))
                    state.rootFallback = true
                    state.lastPulse = 0
                    state.stop, state.stopPass = nil, nil
                end
            else
                -- Measure over a further 0.3 s whether it still moves.
                stop.settling, stop.px, stop.py = true, x, y
                stop.at = Infinity_GetClockTicks() + 300
            end
        end
        -- Renew the one-second roots: on everyone who is held, and on the
        -- acting creature once its movement is spent.
        if Infinity_GetClockTicks() - (state.lastVision or 0) > 60000 then
            state.lastVision = Infinity_GetClockTicks()
            visionAll()
        end
        local clock = Infinity_GetClockTicks()
        if state.banterAt and clock >= state.banterAt then
            state.banterAt = nil
            banterBlock(true)
        end
        if clock - (state.lastPulse or 0) > 600 then
            state.lastPulse = clock
            quietParty()
            if state.outOfMovement then
                -- No root on the acting creature: a rooted, unpaused creature
                -- keeps the walking pose. Its move actions are cancelled instead.
                if BG5E.turn.rootActor or state.rootFallback then applyRooted(sprite) end
                standIdle(sprite)
            end
            if state.mode == "hold" then
                for _, entry in ipairs(state.order) do
                    if entry.held then
                        local other = EEex_GameObject_Get(entry.id)
                        if other and EEex_GameObject_IsSprite(other) and not isDead(other) then
                            if entry.down then
                                applyUnconscious(other) -- lying down, not frozen upright
                            else
                                applyRooted(other)
                                if BG5E.turn.pauseHeld then applyPaused(other) end
                            end
                        end
                    elseif entry.down then
                        local own = EEex_GameObject_Get(entry.id)
                        if own and EEex_GameObject_IsSprite(own) and not isDead(own) then applyUnconscious(own) end
                    end
                end
                healthTick()
            end
        end

        if state.outOfMovement then
            -- Stop the walk itself, so the creature does not march in place.
            if not state.stop then cancelCurrentAction(sprite, true) end
            -- and put the walking animation back to standing.
            local okSeq, seq = pcall(function() return sprite.m_nSequence end)
            local clockNow = Infinity_GetClockTicks()
            if okSeq and seq == 10 and clockNow - (state.lastIdleFix or 0) > 400 then
                state.lastIdleFix = clockNow
                standIdle(sprite)
            end
        end

        if state.enemyStartAt and Infinity_GetClockTicks() >= state.enemyStartAt then
            state.enemyStartAt = nil
            local okEnemy, errEnemy = pcall(startEnemyTurn, sprite)
            if not okEnemy then say("Enemy turn failed: " .. tostring(errEnemy)) end
        end
        do
            local okJ, errJ = pcall(joinTick)
            if not okJ and not state.joinErr then
                state.joinErr = true
                note("JOIN check failed: " .. tostring(errJ))
            end
        end
        if BG5E.turn.ownCombat and state.mode == "hold" then combatTick(sprite) end

        if state.endAt and Infinity_GetClockTicks() >= state.endAt then
            state.endAt = nil
            advance()
        elseif state.enemyDeadline and Infinity_GetClockTicks() >= state.enemyDeadline then
            advance()
        end
    end)
    if not ok then
        state.active = false
        say("tick FAILED, turn-based mode switched off: " .. tostring(err))
    end
    return false
end

-- Space or End ends the current turn while turn-based mode is on. Returning
-- true consumes the key, so Space does not also pause the game.
if EEex_Key_AddPressedListener then
    EEex_Key_AddPressedListener(function(key)
        if not state.active then return end
        if worldScreen ~= e:GetActiveEngine() then return end
        if Infinity_TextEditHasFocus() ~= 0 then return end
        local okSpace, spaceKey = pcall(EEex_Key_GetFromName, "Space")
        local okEnd, endKey = pcall(EEex_Key_GetFromName, "End")
        if (okSpace and key == spaceKey) or (okEnd and key == endKey) then
            BG5E.turn.next()
            return true
        end
    end)
end

-- Cancels actions as they start: everything for held creatures, and walking
-- for the acting creature once its movement is spent.
if EEex_Action_AddSpriteStartedActionListener then
    EEex_Action_AddSpriteStartedActionListener(function(sprite, action)
        if action.m_actionID == 49 or action.m_actionID == 50 then
            state.viewSeen = (state.viewSeen or 0) + 1 -- our own view moves
            return
        end
        if isDraining(sprite) then
            action.m_actionID = 0
            return
        end
        if action.m_actionID == 300 then return end -- our own banter switch
        if not state.active then return end
        local id = action.m_actionID
        if id == 0 then return end
        if BG5E.turn.quiet and id == 168 then
            action.m_actionID = 0 -- no banter between companions during a fight
            return
        end
        local acting = state.order[state.index]
        if state.stopPass == sprite.m_id then
            -- The order that is meant to replace a walk under way.
            state.stopPass, state.stopPassSeen = nil, id
            return
        end
        if acting and sprite.m_id == acting.id then
            -- On an enemy's turn only the walk we ordered is allowed; its own
            -- script must not act.
            if BG5E.turn.ownCombat and state.mode == "hold" and sideOf(sprite) == "hostile" and id ~= 23 then
                action.m_actionID = 0
                return
            end
            if BG5E.turn.ownCombat and state.mode == "hold" and ATTACK_ACTIONS[id]
                and BG5E.turn.clickToAttack and sideOf(sprite) == "party" and id ~= 3 then
                -- Max, 2026-12-08: a party member attacks only on the player's
                -- click. A click gives the plain Attack action (id 3, assumed);
                -- scripts and automatic follow-ups use the other attack ids.
                action.m_actionID = 0
                if not state.saidAuto then
                    state.saidAuto = true
                    note(string.format("%s: automatic attack ignored (action id %d). Click an enemy to attack.",
                        nameOf(sprite), id))
                end
                return
            end
            if BG5E.turn.ownCombat and state.mode == "hold" and ATTACK_ACTIONS[id] then
                -- Our own resolution replaces the engine's attack.
                local target = EEex_GameObject_Get(action.m_acteeID.m_Instance)
                if target and EEex_GameObject_IsSprite(target) and not isDead(target) then
                    local result = wantAttack(sprite, target)
                    if result == "pending" and not state.outOfMovement then
                        action.m_actionID = 22 -- MoveToObject: walk up to the target
                    else
                        action.m_actionID = 0
                    end
                else
                    note(nameOf(sprite) .. ": attack order without a living target; ignored.")
                    action.m_actionID = 0
                end
                return
            end
            if state.outOfMovement and MOVE_ACTIONS[id] then action.m_actionID = 0 end
            return
        end
        if state.mode == "hold" and state.ids[sprite.m_id] then
            action.m_actionID = 0
            state.cancels = (state.cancels or 0) + 1
            standIdle(sprite)
        end
    end)
end

-- Log every weapon hit while turn-based mode is on. Returning nothing lets the
-- hit through unchanged.
if EEex_Sprite_AddBlockWeaponHitListener then
    EEex_Sprite_AddBlockWeaponHitListener(function(context)
        if state.active then state.hits = (state.hits or 0) + 1 end
        if state.active and BG5E.turn.logHits then
            say(string.format("engine weapon hit%s: %s -> %s",
                (BG5E.turn.ownCombat and state.mode == "hold") and " BLOCKED" or "",
                nameOf(context.attackingSprite), nameOf(context.targetSprite)))
        end
        -- With our own combat on, the engine's hits never land.
        if state.active and BG5E.turn.ownCombat and state.mode == "hold" then return true end
    end)
end

-- Load and show the invisible menu that drives BG5E_Turn_Tick.
if EEex_Menu_AddMainFileLoadedListener then
    EEex_Menu_AddMainFileLoadedListener(function()
        EEex_Menu_LoadFile("BG5ETICK")
    end)
    local function pushTickMenu()
        Infinity_PushMenu("BG5E_Tick_Menu")
    end
    EEex_GameState_AddInitializedListener(pushTickMenu)
    EEex_Menu_AddAfterMainFileReloadedListener(pushTickMenu)
end

-- Internals shared with the self-test (M_bg5ets.lua).
BG5E.turn._state = state
BG5E.turn._cancel = cancelCurrentAction
BG5E.turn._knock = knockDown
BG5E.turn._fail = function(sprite, count, why) addDeathFailures(sprite, entryOf(sprite), count, why) end
BG5E.turn._isDead = isDead
BG5E.turn._kill = killNow
BG5E.turn._clear = clearAllActions
BG5E.turn._order = giveOrder
BG5E.turn._sideOf = sideOf
BG5E.turn._nameOf = nameOf
BG5E.turn._spriteAt = spriteAt
BG5E.turn._gameTime = gameTime
