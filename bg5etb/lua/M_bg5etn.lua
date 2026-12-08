-- Turn-Based 5e: Phase 1 turn-loop experiment (v0).
--
-- Builds an initiative order from the creatures near the selected character and
-- hands the engine's Time Stop from one creature to the next, so only one
-- creature can act at a time. Everything is manual for now:
--
--   BG5E.turn.start()   roll initiative for everyone nearby and begin round 1
--   BG5E.turn.next()    end the current turn (also bound to Space and End)
--   BG5E.turn.stop()    end turn-based mode and unfreeze everyone
--   BG5E.turn.order()   print the initiative order again
--
-- Open questions this file is meant to answer:
--   * Does a new Time Stop from another creature take over cleanly?
--   * Does stop() really unfreeze everyone straight away?
--   * Do enemies act sensibly on their own turn, with their stock scripts?

BG5E = BG5E or {}
BG5E.turn = BG5E.turn or {}

local TAG = "BG5ETRN"
local TURN_SECONDS = 600 -- long enough that a turn never times out by itself
local RANGE = 448        -- roughly one screen

local state = { active = false, order = {}, index = 0, round = 0 }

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

-- 5e ability modifier from the creature's current Dexterity. Falls back to 0
-- if the stat cannot be read, so initiative still works.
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
        say(string.format("  %2d  %s%s", entry.roll, entry.name, marker))
    end
end

-- Moves to the next living creature and gives it the Time Stop.
local function advance()
    local previous = spriteAt(state.index)
    for _ = 1, #state.order do
        state.index = state.index + 1
        if state.index > #state.order then
            state.index = 1
            state.round = state.round + 1
            say("--- Round " .. state.round .. " ---")
        end
        local sprite = spriteAt(state.index)
        if sprite then
            if previous then removeOurEffects(previous) end
            applyTimeStop(sprite, TURN_SECONDS)
            say("Turn: " .. nameOf(sprite) .. "  (Space to end the turn)")
            return
        end
    end
    say("Nobody left who can act. Ending turn-based mode.")
    BG5E.turn.stop()
end

function BG5E.turn.start()
    guarded("turn.start", function()
        local anchor = EEex_Sprite_GetSelected()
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
                roll = math.random(1, 20) + dexModifier(sprite),
            })
        end

        add(anchor)
        for _, other in ipairs(EEex_Sprite_GetAllOfTypeStringInRange(anchor, "[ANYONE]", RANGE, false, false)) do
            if EEex_GameObject_IsSprite(other) then add(other) end
        end

        table.sort(order, function(a, b) return a.roll > b.roll end)

        state.active = true
        state.order = order
        state.index = 0
        state.round = 1
        say(string.format("Turn-based mode on: %d creatures.", #order))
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
        if not state.active then
            say("Turn-based mode is off.")
            return
        end
        printOrder()
    end)
end

function BG5E.turn.stop()
    guarded("turn.stop", function()
        local current = spriteAt(state.index)
        state.active = false
        if current then
            removeOurEffects(current)
            -- A one-second Time Stop replaces the long one, in case removing the
            -- effect alone does not end the engine's freeze.
            applyTimeStop(current, 1)
        end
        say("Turn-based mode off.")
    end)
end

-- Space ends the current turn while turn-based mode is on. A turn never ends on
-- a timer. Space is also the engine's pause key, so the pause it triggers is
-- toggled straight back; set BG5E.turn.cancelPause = false if that misbehaves.
-- The End key does the same without touching pause.
BG5E.turn.cancelPause = true

if EEex_Key_AddPressedListener then
    EEex_Key_AddPressedListener(function(key)
        if not state.active then return end
        if worldScreen ~= e:GetActiveEngine() then return end
        local okSpace, spaceKey = pcall(EEex_Key_GetFromName, "Space")
        local okEnd, endKey = pcall(EEex_Key_GetFromName, "End")
        if okSpace and key == spaceKey then
            if BG5E.turn.cancelPause then
                pcall(EEex_GameState_TogglePause, false)
            end
            BG5E.turn.next()
        elseif okEnd and key == endKey then
            BG5E.turn.next()
        end
    end)
end
