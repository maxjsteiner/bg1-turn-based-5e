-- Turn-Based 5e: automated self-test (v0.0.23).
--
--   BG5E.selftest()   run in a loaded game with one party member selected and
--                     hostile creatures nearby. Takes about a minute. Do not
--                     touch the game while it runs.
--
-- It starts turn-based mode, gives the orders itself, measures what happens
-- and writes the results to bg5etb-selftest.log in the game folder (and to the
-- message window).

BG5E = BG5E or {}

local T = BG5E.turn -- looked up again when the test starts, in case this file loaded first
local lines = {}
local steps, stepIndex = nil, 0 -- the running test (no coroutines in this engine)
local ctx = {}
local wakeAt = 0
local TEST_TAG = "BG5ETST"

local function out(text)
    text = tostring(text)
    table.insert(lines, text)
    pcall(Infinity_DisplayString, "[BG5e test] " .. text)
end

local savedCount, warned = 0, false

-- Writes the log to a file if the engine has io; otherwise (and also) stores
-- each line in Baldur.lua under the section "BG5E Test".
local function save()
    local ok, err = pcall(function()
        local file = assert(io.open("bg5etb-selftest.log", "w"))
        file:write(table.concat(lines, "\n"), "\n")
        file:close()
    end)
    if not ok and not warned then
        warned = true
        pcall(Infinity_DisplayString, "[BG5e test] no log file (" .. tostring(err) .. "); using Baldur.lua instead")
    end
    pcall(function()
        for i = savedCount + 1, #lines do
            Infinity_SetINIValue("BG5E Test", string.format("line%03d", i), lines[i])
        end
        savedCount = #lines
        Infinity_SetINIValue("BG5E Test", "count", #lines)
    end)
end

local function try(label, fn)
    local ok, result = pcall(fn)
    if not ok then out(label .. ": ERROR " .. tostring(result)) return nil end
    return result
end

local function acting()
    local state = T._state
    return T._spriteAt(state.index)
end

local function hp(sprite)
    local ok, value = pcall(function() return sprite.m_baseStats.m_hitPoints end)
    return ok and value or -1
end

local function actionId(sprite)
    local ok, value = pcall(function() return sprite.m_curAction.m_actionID end)
    return ok and value or -1
end

local function sequence(sprite)
    local ok, value = pcall(function() return sprite.m_nSequence end)
    return ok and value or -1
end

local function paused()
    local ok, value = pcall(function() return worldScreen:CheckIfPaused() and true or false end)
    if not ok then return "unknown" end
    return value
end

local function everyone()
    local list = {}
    for _, entry in ipairs(T._state.order) do
        local sprite = EEex_GameObject_Get(entry.id)
        if sprite and EEex_GameObject_IsSprite(sprite) then
            table.insert(list, { entry = entry, sprite = sprite })
        end
    end
    return list
end

local function partyHp()
    local total = 0
    for _, item in ipairs(everyone()) do
        if T._sideOf(item.sprite) == "party" then total = total + hp(item.sprite) end
    end
    return total
end

local function hostileHp()
    local total = 0
    for _, item in ipairs(everyone()) do
        if T._sideOf(item.sprite) == "hostile" then total = total + hp(item.sprite) end
    end
    return total
end

local function testEffectTicksLeft(sprite)
    local left = nil
    EEex_Utility_IterateCPtrList(sprite.m_timedEffectList, function(effect)
        if effect.m_sourceRes:get() == TEST_TAG then
            left = effect.m_duration - T._gameTime()
            return true
        end
    end)
    return left
end

local function nearestSideDistance(sprite, side)
    local best = nil
    for _, item in ipairs(everyone()) do
        if T._sideOf(item.sprite) == side and item.sprite.m_id ~= sprite.m_id then
            local dx, dy = item.sprite.m_pos.x - sprite.m_pos.x, item.sprite.m_pos.y - sprite.m_pos.y
            local d = math.sqrt(dx * dx + dy * dy)
            if not best or d < best then best = d end
        end
    end
    return best or -1
end

local function effectList(sprite)
    local parts = {}
    pcall(function()
        EEex_Utility_IterateCPtrList(sprite.m_timedEffectList, function(effect)
            table.insert(parts, string.format("%d/%s/%d", effect.m_effectId,
                effect.m_sourceRes:get(), effect.m_duration - T._gameTime()))
        end)
    end)
    return table.concat(parts, " ")
end

local function nearestPartyDistance(sprite)
    return nearestSideDistance(sprite, "party")
end

-- Watching one hostile turn: which actions it runs and whether anyone is hurt.
local function watchBegin(sprite)
    ctx.w = {
        sprite = sprite, name = T._nameOf(sprite), seen = {}, before = partyHp(),
        hits0 = T._state.hits or 0, x0 = sprite.m_pos.x, y0 = sprite.m_pos.y,
        index0 = T._state.index, started = Infinity_GetClockTicks(),
        seqs = {}, dist0 = nearestPartyDistance(sprite),
    }
end

-- Returns true when the watched turn is over (and logs it).
local function watchPoll()
    local w, state = ctx.w, T._state
    if state.active and state.index == w.index0 and Infinity_GetClockTicks() - w.started < 9000 then
        w.seen[actionId(w.sprite)] = true
        w.seqs[sequence(w.sprite)] = true
        if not w.effectsLogged and Infinity_GetClockTicks() - w.started > 2500 then
            w.effectsLogged = true
            out(string.format("ENEMY TURN %s: 2.5 s in, timed effects (opcode/source/ticks left): %s",
                w.name, effectList(w.sprite)))
        end
        return false
    end
    local ids = {}
    for id in pairs(w.seen) do table.insert(ids, tostring(id)) end
    table.sort(ids)
    local seqs = {}
    for id in pairs(w.seqs) do table.insert(seqs, tostring(id)) end
    table.sort(seqs)
    out(string.format("ENEMY TURN %s: animation sequences {%s}; distance to nearest party member %d -> %d px",
        w.name, table.concat(seqs, ","), w.dist0, nearestPartyDistance(w.sprite)))
    out(string.format("ENEMY TURN %s: action ids seen {%s}; moved %d px; party HP %d -> %d; weapon hits %d; turn ended by itself after %.1f s: %s",
        w.name, table.concat(ids, ","),
        math.abs(w.sprite.m_pos.x - w.x0) + math.abs(w.sprite.m_pos.y - w.y0),
        w.before, partyHp(), (state.hits or 0) - w.hits0,
        (Infinity_GetClockTicks() - w.started) / 1000, tostring(state.index ~= w.index0)))
    ctx.w = nil
    return true
end

-- Each step returns: delay in ms before the next step, and true to run the
-- same step again. Returning "abort" ends the test.
local SCRIPT = {
    function()
        out("Self-test, mod version " .. tostring(BG5E.version) .. ", freeze mode " .. tostring(T.freezeMode))
        T.logHits = true
        T.start(ctx.anchor)
        return 500
    end,
    function()
        local state = T._state
        if not state.active then out("ABORT: turn mode did not start.") return "abort" end
        out("Tick running: " .. tostring(state.tickSeen) .. "; party AI was on before: " .. tostring(state.partyAiWasOn))
        for _, entry in ipairs(state.order) do
            out(string.format("  order: %s (%s) roll %d", entry.name, entry.side, entry.roll))
        end
        local seen = {}
        for _, entry in ipairs(state.order) do
            local sprite = EEex_GameObject_Get(entry.id)
            local ok, value = pcall(EEex_Sprite_GetStat, sprite, 147)
            table.insert(seen, entry.name .. "=" .. tostring(ok and value or "?"))
        end
        try("item data", function()
            local count = 0
            for _ in pairs(BG5E.itemData or {}) do count = count + 1 end
            local function show(name)
                local d = BG5E.itemData and BG5E.itemData[name]
                return name .. "=" .. (d and string.format("type %d ench %d base %d bonus %d", d.type, d.ench, d.base, d.bonus) or "missing")
            end
            local fxCount = 0
            for _ in pairs(BG5E.itemFxData or {}) do fxCount = fxCount + 1 end
            local function showFx(name)
                local f = BG5E.itemFxData and BG5E.itemFxData[name]
                return name .. "=" .. (f and string.format("saves %d/%d/%d/%d/%d res %d", f.saves[1], f.saves[2], f.saves[3], f.saves[4], f.saves[5], f.res) or "none")
            end
            out(string.format("ITEMFX: %d items change saves or resistances while worn; %s; %s; %s; %s; %s", fxCount,
                showFx("RING06"), showFx("CLCK01"), showFx("RING02"), showFx("PLAT06"), showFx("HELM03")))
            local hitCount = 0
            for _ in pairs(BG5E.itemHitData or {}) do hitCount = hitCount + 1 end
            local function showHit(name)
                local list = BG5E.itemHitData and BG5E.itemHitData[name]
                if not list then return name .. "=none" end
                local parts = {}
                for _, h in ipairs(list) do
                    table.insert(parts, string.format("type %d %d+%dd%d chance %d-%d save %d", h.dmg, h.fixed, h.count, h.sides, h.low, h.high, h.save))
                end
                return name .. "=" .. table.concat(parts, " & ")
            end
            out(string.format("ITEMHIT: %d weapons and missiles deal extra damage on a hit; %s; %s; %s; %s; %s", hitCount,
                showHit("SW1H24"), showHit("SW1H06"), showHit("AROW08"), showHit("AROW04"), showHit("DAGG04")))
            out(string.format("ITEMS: %d items with armour, weapon or magic data; %s; %s; %s; %s; %s; %s", count,
                show("LEAT01"), show("CHAN01"), show("PLAT01"), show("PLAT04"), show("SHLD04"), show("RING06")))
        end)
        try("on-hit rules", function()
            -- Dry run of the on-hit rules against the acting creature
            -- (nothing is applied): saves, poison, stun, creature types.
            local who = acting()
            local total, text, conditions = BG5E.rules.onHitDamage({ "AROW08", "MISC75", "DART03", "BULL08", "SW1H24" }, who, false)
            out(string.format("ONHIT dry run on %s: total %d; %s; stun %s", BG5E.turn._nameOf(who), total, text,
                tostring(conditions and conditions.stun)))
            local t = who.m_typeAI
            out(string.format("ONHIT type of %s: general %s race %s class %s; Burning Earth bonus %s; sheet text: %s",
                BG5E.turn._nameOf(who), tostring(t.m_General), tostring(t.m_Race), tostring(t.m_Class),
                tostring((BG5E.rules.typeBonus({ "SW1H24" }, who))), BG5E.rules.onHitText({ "MISC75", "SW1H24" })))
        end)
        try("lasting effects", function()
            -- A Potion of Defense (armour class set to 0), a +2 to all five
            -- old saves, fire resistance and haste, as timed effects on the
            -- acting creature; read back in the walk step and removed there.
            local who = acting()
            local before = BG5E.rules.character(who)
            ctx.lastingId, ctx.lastingAc, ctx.lastingSave, ctx.lastingAttacks = who.m_id, before.armorClass, before.saves.str, before.attacks
            local function apply(id, amount, flags)
                EEex_GameObject_ApplyEffect(who, { ["effectID"] = id, ["effectAmount"] = amount, ["dwFlags"] = flags,
                    ["targetType"] = 1, ["durationType"] = 0, ["duration"] = 120,
                    ["sourceID"] = who.m_id, ["sourceTarget"] = who.m_id, ["m_sourceRes"] = "BG5ELST" })
            end
            apply(0, 0, 16)
            for id = 33, 37 do apply(id, 2, 0) end
            apply(30, 50, 0)
            apply(16, 0, 0)
            local after = BG5E.rules.character(who)
            out(string.format("LASTING applied to %s: AC %d -> %d (%s); STR save %+d -> %+d; attacks %d -> %d; resist {%s}; notes: %s",
                BG5E.turn._nameOf(who), before.armorClass, after.armorClass, after.armorDetail, before.saves.str, after.saves.str,
                before.attacks, after.attacks, table.concat(after.resist, ","), table.concat(after.itemNotes, " | ")))
        end)
        try("item description", function()
            -- Dry run of the item description hook on a made-up shown item.
            local saved = itemDesc
            local shown = {}
            for _, name in ipairs({ "BOW01", "BOW05", "RING06", "SW1H24", "CHAN01", "AROW08", "HELM04", "MISC75", "BRAC10", "POTN08" }) do
                itemDesc = { item = { res = name, description = "A fine old thing, well made.\n\nSTATISTICS:\n\nTHAC0: +1\nDamage: +2\nWeight: 10", identified = 1 }, mode = 0 }
                BG5E.ui.itemTick()
                table.insert(shown, name .. " => " .. string.gsub(itemDesc.item.description, "\n", " / "))
            end
            itemDesc = { item = { res = "SW1H24", description = "(old text)", identified = 0 }, mode = 0 }
            BG5E.ui.itemTick()
            table.insert(shown, "unidentified SW1H24 => " .. itemDesc.item.description)
            itemDesc = saved
            for _, text in ipairs(shown) do out("ITEMTEXT " .. text) end
            out(string.format("ITEMTEXT ui tick is a %s; live itemDesc is a %s; texts added so far %s",
                type(BG5E_UI_Tick), type(itemDesc), tostring(BG5E.ui.itemTexts)))
        end)
        try("character screen", function()
            out(string.format("UI: wrappers installed %s time(s); updateAttrTable is a %s, getStat is a %s, uiStrings.THAC0_LABEL = %s; last error: %s",
                tostring(BG5E.ui.installs), type(updateAttrTable), type(getStat),
                tostring(uiStrings and uiStrings.THAC0_LABEL), tostring(BG5E.ui.lastError)))
            local who = acting()
            local text = string.gsub(BG5E.ui.combatText(who, nil), "\n", " | ")
            out("UI combat page for " .. T._nameOf(who) .. ": " .. text)
            out("UI first page for " .. T._nameOf(who) .. ": " .. string.gsub(BG5E.ui.infoText(who, nil), "\n", " | "))
            out("UI class page: " .. string.gsub(BG5E.ui.classText(who), "\n", " | "))
            local wrapped = {}
            for _, name in ipairs({ "displaySTR", "getNextLevelString", "getClassString", "getInventoryTHAC0",
                "getInventoryTHAC0Details", "getInventoryDamage", "getInventoryDamageDetails", "getPercent" }) do
                table.insert(wrapped, name .. "=" .. tostring(BG5E.ui._wrapped and BG5E.ui._wrapped[name] ~= nil and _G[name] == BG5E.ui._wrapped[name]))
            end
            out("UI replaced helpers: " .. table.concat(wrapped, ", "))
            local savedId, savedCurrent = id, currentID
            id, currentID = who.m_id, who.m_id
            local parts = {}
            for _, name in ipairs({ "displaySTR", "getNextLevelString", "getInventoryTHAC0", "getInventoryDamage" }) do
                local okC, value = pcall(_G[name])
                table.insert(parts, name .. " -> " .. tostring(value))
            end
            id, currentID = savedId, savedCurrent
            out("UI helper values for " .. T._nameOf(who) .. ": " .. string.gsub(table.concat(parts, "; "), "\n", " | "))
            local ids, exact = T._selectedIds()
            out(string.format("SELECT acting %s id %s; selected now: %s (full list available: %s); error: %s",
                T._nameOf(who), tostring(who.m_id), table.concat(ids, ","), tostring(exact), tostring(T.selectError)))
            local quiet = {}
            for field, seen in pairs(T.quietSeen or {}) do table.insert(quiet, field .. " = " .. seen) end
            out("QUIET fields on party members: " .. table.concat(quiet, "; "))
            local grey = {}
            for slot = 0, 5 do table.insert(grey, tostring(BG5E_Portrait_Grey(slot))) end
            out("PORTRAITS menu " .. tostring(BG5E.ui.portraitNote) .. "; greyed slots 0-5: " .. table.concat(grey, " "))
        end)
        try("sheets", function()
            for _, entry in ipairs(state.order) do
                local sprite = EEex_GameObject_Get(entry.id)
                if sprite and T._sideOf(sprite) == "party" then
                    for _, line in ipairs(BG5E.rules.describe(sprite, entry.name)) do out("SHEET " .. line) end
                    -- Probe: which item sits in each equipment slot, and under
                    -- which field name the item's resource name can be read.
                    local gear, how = {}, "?"
                    for slot = 0, 38 do
                        local okI, item = pcall(function() return sprite.m_equipment.m_items:get(slot) end)
                        if okI and item then
                            local name = nil
                            for _, field in ipairs({ "cResRef", "m_resRef", "m_cResRef", "resref" }) do
                                local okF, value = pcall(function() return item[field]:get() end)
                                if okF and type(value) == "string" and value ~= "" then name, how = value, field break end
                            end
                            if not name then
                                local okP, value = pcall(function() return item.pRes.resref:get() end)
                                if okP and type(value) == "string" then name, how = value, "pRes.resref" end
                            end
                            table.insert(gear, slot .. "=" .. tostring(name))
                        end
                    end
                    out(string.format("GEAR %s (field %s): %s", entry.name, how, table.concat(gear, " ")))
                end
            end
        end)
        out(string.format("VISION: setting %s; first creature's sight stat (147) before: %s; now: {%s}",
            tostring(T.visionRange), tostring(state.visionBefore), table.concat(seen, ", ")))
        ctx.guard = 0
        return 0
    end,
    -- Hostile turns before the first party turn play out, and are watched.
    function()
        local state = T._state
        if ctx.w then
            if watchPoll() then ctx.guard = ctx.guard + 1 return 300, true end
            return 100, true
        end
        local sprite = acting()
        if not state.active or not sprite then out("ABORT: no party member got a turn.") return "abort" end
        if T._sideOf(sprite) ~= "party" then
            if ctx.guard >= 12 then out("ABORT: no party member got a turn.") return "abort" end
            watchBegin(sprite)
            return 100, true
        end
        ctx.me = sprite
        ctx.myName = T._nameOf(sprite)
        out(string.format("PARTY TURN: %s at %d,%d; moved so far %.0f ft",
            ctx.myName, sprite.m_pos.x, sprite.m_pos.y, T._state.movedFeet))
        -- 1. Pauses should end by themselves.
        try("pause test", function()
            if paused() == false then EEex_GameState_TogglePause(false) end
        end)
        return 1000
    end,
    function()
        out("TEST pause ends by itself: paused one second after pausing = " .. tostring(paused()) .. " (want false)")
        -- 2. Everyone else stays put while it is not their turn.
        ctx.spots = {}
        for _, item in ipairs(everyone()) do
            if item.sprite.m_id ~= ctx.me.m_id then
                ctx.spots[item.sprite.m_id] = { x = item.sprite.m_pos.x, y = item.sprite.m_pos.y }
            end
        end
        ctx.hits0, ctx.partyBefore = T._state.hits or 0, partyHp()
        ctx.cancels0 = T._state.cancels or 0
        return 4000
    end,
    function()
        local worst, mover, busy = 0, "nobody", {}
        local seqList = {}
        for _, item in ipairs(everyone()) do
            if ctx.spots[item.sprite.m_id] then
                table.insert(seqList, item.entry.name .. "=" .. sequence(item.sprite))
            end
        end
        out(string.format("Held creatures after 4 s: animation sequences {%s} (7 = standing, 10 = walking); actions cancelled in that time: %d (0 means their scripts are truly suspended)",
            table.concat(seqList, ", "), (T._state.cancels or 0) - ctx.cancels0))
        for _, item in ipairs(everyone()) do
            local spot = ctx.spots[item.sprite.m_id]
            if spot then
                local moved = math.abs(item.sprite.m_pos.x - spot.x) + math.abs(item.sprite.m_pos.y - spot.y)
                if moved > worst then worst, mover = moved, item.entry.name end
                local id = actionId(item.sprite)
                if id ~= 0 then table.insert(busy, item.entry.name .. "=" .. id) end
            end
        end
        out(string.format("TEST others stay put (4 s): largest move %d px by %s (want 0); still running actions: {%s}; party HP %d -> %d; hits %d",
            worst, mover, table.concat(busy, ", "), ctx.partyBefore, partyHp(), (T._state.hits or 0) - ctx.hits0))
        -- 3. Durations stand still during a turn.
        local me = ctx.me
        try("apply test effect", function()
            EEex_GameObject_ApplyEffect(me, {
                ["effectID"] = 0, ["effectAmount"] = 0, ["dwFlags"] = 0, -- AC bonus of +0: harmless
                ["targetType"] = 1, ["durationType"] = 0, ["duration"] = 60,
                ["sourceID"] = me.m_id, ["sourceTarget"] = me.m_id, ["m_sourceRes"] = TEST_TAG,
            })
        end)
        return 500
    end,
    function()
        ctx.left0 = try("read effect", function() return testEffectTicksLeft(ctx.me) end)
        ctx.time0 = T._gameTime()
        return 3000
    end,
    function()
        local left1 = try("read effect", function() return testEffectTicksLeft(ctx.me) end)
        out(string.format("TEST durations stand still: 60 s test effect had %s ticks left, 3 s later %s (want the same); game time advanced %d ticks",
            tostring(ctx.left0), tostring(left1), T._gameTime() - ctx.time0))
        -- 4. Attack the nearest enemy and see whether it connects.
        local me = ctx.me
        ctx.hostile0, ctx.hits0 = hostileHp(), T._state.hits or 0
        ctx.ax, ctx.ay = me.m_pos.x, me.m_pos.y
        ctx.attackIds = {}
        ctx.attackEnd = Infinity_GetClockTicks() + 4000
        T._forceRoll = 20 -- make this one attack a certain (critical) hit, to prove the damage step
        try("order attack", function()
            EEex_Action_QueueResponseStringOnAIBase("Attack(NearestEnemyOf(Myself))", me)
        end)
        return 100
    end,
    function()
        local me, state = ctx.me, T._state
        ctx.attackIds[actionId(me)] = true
        if not ctx.attackEffects and ctx.attackEnd - Infinity_GetClockTicks() < 2500 then
            ctx.attackEffects = true
            out(string.format("Attacker 1.5 s into the attack: timed effects (opcode/source/ticks left): %s; distance to nearest hostile %d px; sequence %d",
                effectList(me), nearestSideDistance(me, "hostile"), sequence(me)))
        end
        if Infinity_GetClockTicks() < ctx.attackEnd then return 100, true end
        local ids = {}
        for id in pairs(ctx.attackIds) do table.insert(ids, tostring(id)) end
        table.sort(ids)
        out(string.format("TEST attack (forced natural 20), 4 s: action ids {%s}; walked %d px toward target; engine hits (blocked when own combat is on) %d; total enemy HP %d -> %d; out of movement: %s",
            table.concat(ids, ","), math.abs(me.m_pos.x - ctx.ax) + math.abs(me.m_pos.y - ctx.ay),
            (state.hits or 0) - ctx.hits0, ctx.hostile0, hostileHp(), tostring(state.outOfMovement)))
        -- 5. Walk west until the movement budget is spent.
        T._clear(me)
        return 300
    end,
    function()
        local me, state = ctx.me, T._state
        out(string.format("Movement used before the walk test: %.0f of %d ft", state.movedFeet, state.speedFeet or T.speedFeet))
        -- Walk back toward where the party came from (known to be walkable).
        local tx, ty = me.m_pos.x + 1200, me.m_pos.y
        if ctx.walkTo then tx, ty = ctx.walkTo.x, ctx.walkTo.y end
        out(string.format("Walk order: from %d,%d to %d,%d", me.m_pos.x, me.m_pos.y, tx, ty))
        try("spell data", function()
            local count = 0
            for _ in pairs(BG5E.spellData or {}) do count = count + 1 end
            local function show(name)
                local d = BG5E.spellData and BG5E.spellData[name]
                return name .. "=" .. (d and string.format("school %d target %d range %d radius %d flags %d cone %d",
                    d.school, d.target, d.range, d.radius, d.aflags, d.cone) or "missing")
            end
            out(string.format("SPELLS: %d spells; %s; %s; %s; %s; %s", count, show("SPWI304"), show("SPWI205"),
                show("SPWI112"), show("SPPR101"), show("SPWI116")))
            local okM, mx, my = pcall(BG5E.ground._mouseOnMap)
            local p = BG5E.ground.probe
            out(string.format("PREVIEW probe: targeting state %s, icon field %s, icon %s, spell %s, error %s; mouse on map %s,%s (acting creature at %d,%d)",
                tostring(p.state), tostring(p.iconField), tostring(p.icon), tostring(p.spell), tostring(p.error),
                tostring(mx), tostring(my), me.m_pos.x, me.m_pos.y))
        end)
        try("lasting effects 2", function()
            local who = ctx.lastingId and EEex_GameObject_Get(ctx.lastingId)
            if not who then return end
            local now = BG5E.rules.character(who)
            out(string.format("LASTING later on %s: AC %d (was %d before; want higher), STR save %+d (was %+d; want 2 more), attacks %d (was %d; want 1 more), resist {%s}",
                BG5E.turn._nameOf(who), now.armorClass, ctx.lastingAc, now.saves.str, ctx.lastingSave, now.attacks, ctx.lastingAttacks,
                table.concat(now.resist, ",")))
            EEex_GameObject_ApplyEffect(who, { ["effectID"] = 321, ["targetType"] = 1, ["durationType"] = 1,
                ["sourceID"] = who.m_id, ["sourceTarget"] = who.m_id, ["res"] = "BG5ELST" })
            local after = BG5E.rules.character(who)
            out(string.format("LASTING removed from %s: AC %d (want %d), STR save %+d (want %+d), attacks %d (want %d)",
                BG5E.turn._nameOf(who), after.armorClass, ctx.lastingAc, after.saves.str, ctx.lastingSave, after.attacks, ctx.lastingAttacks))
        end)
        try("who is around", function()
            -- Everyone within 1500 px, to see who is left out of the fight and why.
            local st = BG5E.turn._state
            out(string.format("VIEW: camera order %s, view actions seen %s",
                tostring(st.viewNote), tostring(st.viewSeen)))
            local list = EEex_Sprite_GetAllOfTypeStringInRange(me, "[ANYONE]", 1500, false, false)
            local parts = {}
            for _, other in ipairs(list or {}) do
                if EEex_GameObject_IsSprite(other) then
                    local side, ea = BG5E.turn._sideOf(other)
                    local dx, dy = other.m_pos.x - me.m_pos.x, other.m_pos.y - me.m_pos.y
                    table.insert(parts, string.format("%s %s EA%s %dpx%s%s",
                        BG5E.turn._nameOf(other), tostring(side), tostring(ea),
                        math.floor(math.sqrt(dx * dx + dy * dy)),
                        (st.ids and st.ids[other.m_id]) and " IN" or " out",
                        BG5E.turn._isDead(other) and " dead" or ""))
                end
            end
            for i = 1, #parts, 6 do
                out("AROUND: " .. table.concat(parts, "; ", i, math.min(i + 5, #parts)))
            end
        end)
        try("ground markers", function()
            local g, ring = BG5E.ground, BG5E.ground._ring
            -- A spell area for show: evocation, 20 ft radius, on the walker.
            g.showArea(me.m_pos.x, me.m_pos.y, 20, 6, 6)
            out(string.format("GROUND: menu %s; ring on=%s, %.0f ft left, on screen at %s,%s size %sx%s; last error %s",
                tostring(g.menuNote), tostring(ring.on), ring.feet or -1, tostring(ring.sx), tostring(ring.sy),
                tostring(ring.sw), tostring(ring.sh), tostring(g.lastError)))
        end)
        try("order move", function()
            T._order(me, string.format("MoveToPoint([%d.%d])", tx, ty))
        end)
        return 7000
    end,
    function()
        local me = ctx.me
        ctx.px, ctx.py, ctx.seq1, ctx.id1 = me.m_pos.x, me.m_pos.y, sequence(me), actionId(me)
        return 1500
    end,
    function()
        local me, state = ctx.me, T._state
        try("ground markers 2", function()
            local g, ring, area = BG5E.ground, BG5E.ground._ring, BG5E.ground._area
            out(string.format("GROUND after the walk: ring on=%s (want false, movement spent); spell area on=%s frame %s on screen at %s,%s size %sx%s; last error %s",
                tostring(ring.on), tostring(area.on), tostring(area.frame), tostring(area.sx), tostring(area.sy),
                tostring(area.sw), tostring(area.sh), tostring(g.lastError)))
        end)
        out(string.format("TEST movement limit: moved %.0f ft (limit %d); out of movement: %s; drift in the last 1.5 s: %d px (want 0); action id %d then %d (want 0); animation sequence %d then %d",
            state.movedFeet, state.speedFeet or T.speedFeet, tostring(state.outOfMovement),
            math.abs(me.m_pos.x - ctx.px) + math.abs(me.m_pos.y - ctx.py),
            ctx.id1, actionId(me), ctx.seq1, sequence(me)))
        -- 6b. Knock one waiting party member to 0 hit points, so the turns
        -- that follow show its death saving throw (forced to a failure).
        try("knock down", function()
            for _, entry in ipairs(T._state.order) do
                local sprite = EEex_GameObject_Get(entry.id)
                if sprite and entry.id ~= ctx.me.m_id and T._sideOf(sprite) == "party" then
                    ctx.downId = entry.id
                    T._forceSave = 7
                    T._knock(sprite, "self-test")
                    break
                end
            end
        end)
        -- 6. End the turn: the test effect should lose exactly one round.
        ctx.before = try("read effect", function() return testEffectTicksLeft(me) end)
        T.next()
        return 300
    end,
    function()
        local after = try("read effect", function() return testEffectTicksLeft(ctx.me) end)
        out(string.format("TEST round tick at end of turn: %s -> %s ticks (want a drop of 90)", tostring(ctx.before), tostring(after)))
        ctx.turns = 0
        return 0
    end,
    -- 7. Watch the turns that follow, up to one full round.
    function()
        local state = T._state
        if ctx.w then
            if watchPoll() then return 300, true end
            return 100, true
        end
        local sprite = acting()
        if ctx.downSince and not ctx.downReported and sprite and sprite.m_id ~= ctx.downId then
            ctx.downReported = true
            out(string.format("TEST downed turn: ended by itself after %.1f s (want about 1.2)",
                (Infinity_GetClockTicks() - ctx.downSince) / 1000))
        end
        if not state.active or not sprite or sprite.m_id == ctx.me.m_id or ctx.turns >= #state.order then
            return 0
        end
        ctx.turns = ctx.turns + 1
        if T._sideOf(sprite) == "hostile" then
            watchBegin(sprite)
            return 100, true
        end
        if ctx.downId and sprite.m_id == ctx.downId then
            -- A downed character's turn must end by itself.
            if not ctx.downSince then
                ctx.downSince = Infinity_GetClockTicks()
                ctx.turns = ctx.turns - 1
                return 100, true
            end
            local took = Infinity_GetClockTicks() - ctx.downSince
            if took < 4000 then
                ctx.turns = ctx.turns - 1
                return 100, true
            end
            out("TEST downed turn: did NOT end by itself within 4 s; the test ends it")
            T.next()
            return 300, true
        end
        out("PARTY TURN skipped by the test: " .. T._nameOf(sprite))
        T.next()
        return 300, true
    end,
    function()
        local final = try("read effect", function() return testEffectTicksLeft(ctx.me) end)
        out("Test effect after the others' turns: " .. tostring(final) .. " ticks (want unchanged since the end of " .. tostring(ctx.myName) .. "'s turn)")
        try("downed creature", function()
            if ctx.downId then
                local sprite = EEex_GameObject_Get(ctx.downId)
                for _, entry in ipairs(T._state.order) do
                    if entry.id == ctx.downId then
                        out(string.format("TEST 0 hit points: %s down=%s, successes %s, failures %s, hit points %s, animation sequence %s",
                            entry.name, tostring(entry.down), tostring(entry.saves), tostring(entry.fails),
                            tostring(sprite.m_baseStats.m_hitPoints), tostring(sprite.m_nSequence)))
                    end
                end
            end
        end)
        -- 8. Healing brings the downed character back.
        try("heal", function()
            if ctx.downId then
                EEex_GameObject_Get(ctx.downId).m_baseStats.m_hitPoints = 6
            end
        end)
        return 1500
    end,
    function()
        try("revive", function()
            local sprite = EEex_GameObject_Get(ctx.downId)
            for _, entry in ipairs(T._state.order) do
                if entry.id == ctx.downId then
                    out(string.format("TEST revive after healing to 6: down=%s (want false), hit points %s, animation sequence now %s",
                        tostring(entry.down), tostring(sprite.m_baseStats.m_hitPoints), tostring(sprite.m_nSequence)))
                end
            end
            -- 9. Damage from the engine itself (not our attack rolls) must
            -- knock down, not kill: 500 points straight from opcode 12.
            ctx.hpBeforeEngine = sprite.m_baseStats.m_hitPoints
            EEex_GameObject_ApplyEffect(sprite, {
                ["effectID"] = 12, ["effectAmount"] = 500, ["dwFlags"] = 0,
                ["targetType"] = 2, ["durationType"] = 1,
                ["sourceID"] = sprite.m_id, ["sourceTarget"] = sprite.m_id,
            })
        end)
        return 1500
    end,
    function()
        try("engine damage", function()
            local sprite = EEex_GameObject_Get(ctx.downId)
            for _, entry in ipairs(T._state.order) do
                if entry.id == ctx.downId then
                    out(string.format("TEST engine damage of 500: dead=%s (want false), down=%s (want true), hit points %s -> %s (want 1)",
                        tostring(T._isDead(sprite)), tostring(entry.down), tostring(ctx.hpBeforeEngine),
                        tostring(sprite.m_baseStats.m_hitPoints)))
                end
            end
            -- 10. Three failed death saves: dead.
            T._fail(sprite, 3, "self-test")
        end)
        return 6000
    end,
    function()
        try("death", function()
            local sprite = EEex_GameObject_Get(ctx.downId)
            local tries = "?"
            for _, entry in ipairs(T._state.order) do
                if entry.id == ctx.downId then tries = tostring(entry.killTries) end
            end
            out(string.format("TEST three failures: dead=%s (want true); kill attempts %s; hit points %s",
                tostring(sprite == nil or T._isDead(sprite)), tries,
                tostring(sprite and sprite.m_baseStats.m_hitPoints)))
            if sprite and not T._isDead(sprite) then
                out("Still alive. General state " .. tostring(sprite.m_baseStats.m_generalState)
                    .. "; timed effects (opcode/source/ticks left): " .. tostring(effectList(sprite)))
                pcall(function()
                    local all = {}
                    EEex_Utility_IterateCPtrList(sprite.m_equipedEffectList, function(effect)
                        table.insert(all, effect.m_effectId .. "/" .. effect.m_sourceRes:get())
                    end)
                    out("Equipped effects (opcode/source): " .. table.concat(all, " "))
                end)
            end
            -- 11. With every hostile dead the mode must end at the next turn change.
            local killed = 0
            for _, entry in ipairs(T._state.order) do
                local other = EEex_GameObject_Get(entry.id)
                if other and T._sideOf(other) == "hostile" and not T._isDead(other) then
                    T._kill(other)
                    killed = killed + 1
                end
            end
            ctx.killed = killed
        end)
        return 1500
    end,
    function()
        try("auto end", function()
            T.next()
            out(string.format("TEST automatic end: killed %s hostiles; turn mode active after the next turn change: %s (want false)",
                tostring(ctx.killed), tostring(T._state.active)))
        end)
        return 300
    end,
    function()
        if T._state.active then T.stop() end
        out("Self-test finished.")
        return "abort"
    end,
}

function BG5E.selftest(anchorSprite, keepLog, walkTo)
    T = BG5E.turn
    if steps then
        Infinity_DisplayString("[BG5e test] already running")
        return
    end
    if not (T and T._state) then
        Infinity_DisplayString("[BG5e test] turn module not loaded")
        return
    end
    if not keepLog then lines, savedCount = {}, 0 end
    warned, ctx = false, { anchor = anchorSprite, walkTo = walkTo }
    steps, stepIndex, wakeAt = SCRIPT, 1, 0
    if not T._state.tickSeen then
        pcall(EEex_Menu_LoadFile, "BG5ETICK")
        pcall(Infinity_PushMenu, "BG5E_Tick_Menu")
    end
    Infinity_DisplayString("[BG5e test] started; hands off for about a minute")
end

-- Driven every frame from the turn tick.
function BG5E_SelfTest_Tick()
    if not steps then return end
    -- Copy the combat messages into the test log.
    local log = T and T._log
    if log and #log > 0 then
        for _, text in ipairs(log) do out("COMBAT: " .. text) end
        T._log = {}
    end
    if Infinity_GetClockTicks() < wakeAt then return end
    local ok, delay, again = pcall(steps[stepIndex])
    if not ok then
        out("SELF-TEST CRASHED in step " .. stepIndex .. ": " .. tostring(delay))
        steps = nil
        pcall(T.stop)
        save()
        return
    end
    if delay == "abort" then
        steps = nil
        save()
        return
    end
    if not again then stepIndex = stepIndex + 1 end
    if stepIndex > #steps then steps = nil end
    wakeAt = Infinity_GetClockTicks() + (tonumber(delay) or 0)
    if delay ~= 100 then save() end -- keep the log current, but not on every poll
end

-- ---------------------------------------------------------------------------
-- Autopilot for unattended test runs.
--
-- Active only when the global BG5E_AUTORUN is true. The launch script sets it
-- by placing a one-line file M_bg5eau.lua in override for the duration of the
-- run. The autopilot then: presses Continue at the main menu, waits for the
-- save to load, walks the party to the nearest hostile creature, runs the
-- self-test and quits the game. Progress goes to the same log.
-- ---------------------------------------------------------------------------

local auto = { stage = "menu", since = nil, started = nil }

local function now() return Infinity_GetClockTicks() end

local function setStage(name)
    auto.stage, auto.since = name, now()
    out("AUTO stage: " .. name)
    pcall(Infinity_SetINIValue, "BG5E Test", "stage", name)
    save()
end

local function quitGame(reason)
    out("AUTO quitting: " .. tostring(reason))
    pcall(Infinity_SetINIValue, "BG5E Test", "done", 1)
    save()
    auto.stage = "quit"
    auto.since = now()
end

local function partyMembers()
    local list = {}
    for i = 0, 5 do
        local ok, sprite = pcall(EEex_Sprite_GetInPortrait, i)
        if ok and sprite then table.insert(list, sprite) end
    end
    return list
end

local function distance(a, b)
    local dx, dy = a.m_pos.x - b.m_pos.x, a.m_pos.y - b.m_pos.y
    return math.sqrt(dx * dx + dy * dy)
end

local function nearestHostile(leader)
    local best, bestDistance = nil, nil
    local ok, found = pcall(EEex_Sprite_GetAllOfTypeStringInRange, leader, "[ANYONE]", 4000, false, false)
    if not ok or not found then return nil end
    for _, other in ipairs(found) do
        if EEex_GameObject_IsSprite(other) and BG5E.turn._sideOf(other) == "hostile"
            and EEex_BAnd(other.m_baseStats.m_generalState, 0xFC0) == 0 then
            local d = distance(leader, other)
            if not bestDistance or d < bestDistance then best, bestDistance = other, d end
        end
    end
    return best, bestDistance
end

function BG5E_Auto_Tick()
    if not BG5E_AUTORUN or auto.stage == "off" then return end
    auto.since = auto.since or now()
    local stage, waited = auto.stage, now() - auto.since

    if auto.started and stage ~= "quit" and now() - auto.started > 300000 then
        quitGame("overall time limit of 5 minutes reached in stage " .. stage)
        return
    end

    if stage == "menu" then
        -- canContinue is set by the main menu when it opens.
        if canContinue == nil then auto.since = now() return end
        if waited < 2000 then return end
        lines, savedCount = {}, 0
        pcall(Infinity_SetINIValue, "BG5E Test", "done", 0)
        out("AUTO run, mod version " .. tostring(BG5E.version))
        auto.started = now()
        if not canContinue then quitGame("the main menu has no game to continue") return end
        setStage("loading")
        startEngine:OnContinueGame()

    elseif stage == "loading" then
        local inWorld = worldScreen == e:GetActiveEngine() and #partyMembers() > 0
        if not inWorld then
            auto.since = now()
            return
        end
        if waited < 4000 then return end -- loaded and stable for four seconds
        setStage("approach")

    elseif stage == "approach" then
        local party = partyMembers()
        local leader = party[1]
        if not leader then quitGame("no party member found") return end
        auto.home = auto.home or { x = leader.m_pos.x, y = leader.m_pos.y }
        if worldScreen:CheckIfPaused() then EEex_GameState_TogglePause(false) end
        -- Keep walking to the hostile we picked first; search again only if
        -- it has died or vanished.
        local target, d = nil, nil
        if auto.targetId then
            local sprite = EEex_GameObject_Get(auto.targetId)
            if sprite and EEex_GameObject_IsSprite(sprite)
                and EEex_BAnd(sprite.m_baseStats.m_generalState, 0xFC0) == 0 then
                target, d = sprite, distance(leader, sprite)
            end
        end
        if not target then
            target, d = nearestHostile(leader)
            if target then
                auto.targetId, auto.lastOrder = target.m_id, nil
                out(string.format("AUTO target: %s at %d px; party of %d walking there",
                    BG5E.turn._nameOf(target), d, #party))
            end
        end
        if not target then
            if waited > 40000 then quitGame("no living hostile creature found within 40 s") end
            return
        end
        -- Give the walk order once; give it again only to a member who has
        -- stopped short (checked every three seconds). No clearing in between.
        if not auto.lastOrder or now() - auto.lastOrder > 3000 then
            local first = not auto.lastOrder
            auto.lastOrder = now()
            for _, member in ipairs(party) do
                local idle = false
                pcall(function()
                    idle = member.m_curAction.m_actionID == 0 and member.m_queuedActions.m_nCount == 0
                end)
                if first or idle then
                    BG5E.turn._order(member,
                        string.format("MoveToPoint([%d.%d])", target.m_pos.x, target.m_pos.y))
                end
            end
        end
        if d < 400 or waited > 60000 then
            for _, member in ipairs(party) do BG5E.turn._clear(member) end
            out(string.format("AUTO arrived: target now at %d px after %.1f s", d, waited / 1000))
            auto.leader = leader
            setStage("settle")
        end

    elseif stage == "settle" then
        -- Let the cleared queues drain before the test gives its own orders.
        -- and wait until nobody in the party is still walking (8 s at most).
        if waited < 600 then return end
        local sum = 0
        for _, member in ipairs(partyMembers()) do sum = sum + member.m_pos.x * 7 + member.m_pos.y end
        if sum ~= auto.settleSum then
            auto.settleSum, auto.settleAt = sum, now()
        end
        if now() - auto.settleAt < 700 and waited < 8000 then return end
        out(string.format("AUTO settled after %.1f s", waited / 1000))
        setStage("test")
        BG5E.selftest(auto.leader, true, auto.home)

    elseif stage == "test" then
        if steps then return end -- self-test still running
        if waited < 1500 then return end
        quitGame("run complete")

    elseif stage == "quit" then
        if waited < 1500 then return end
        auto.stage = "off"
        Infinity_ShutdownGame()
    end
end
