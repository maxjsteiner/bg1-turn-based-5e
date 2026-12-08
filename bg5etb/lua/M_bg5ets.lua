-- Turn-Based 5e: automated self-test (v0.0.12).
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

-- Watching one hostile turn: which actions it runs and whether anyone is hurt.
local function watchBegin(sprite)
    ctx.w = {
        sprite = sprite, name = T._nameOf(sprite), seen = {}, before = partyHp(),
        hits0 = T._state.hits or 0, x0 = sprite.m_pos.x, y0 = sprite.m_pos.y,
        index0 = T._state.index, started = Infinity_GetClockTicks(),
    }
end

-- Returns true when the watched turn is over (and logs it).
local function watchPoll()
    local w, state = ctx.w, T._state
    if state.active and state.index == w.index0 and Infinity_GetClockTicks() - w.started < 9000 then
        w.seen[actionId(w.sprite)] = true
        return false
    end
    local ids = {}
    for id in pairs(w.seen) do table.insert(ids, tostring(id)) end
    table.sort(ids)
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
        T.start()
        return 500
    end,
    function()
        local state = T._state
        if not state.active then out("ABORT: turn mode did not start.") return "abort" end
        out("Tick running: " .. tostring(state.tickSeen))
        for _, entry in ipairs(state.order) do
            out(string.format("  order: %s (%s) roll %d", entry.name, entry.side, entry.roll))
        end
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
        out("PARTY TURN: " .. ctx.myName)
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
        return 4000
    end,
    function()
        local worst, mover, busy = 0, "nobody", {}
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
        ctx.attackEnd = Infinity_GetClockTicks() + 8000
        try("order attack", function()
            EEex_Action_QueueResponseStringOnAIBase("Attack(NearestEnemyOf(Myself))", me)
        end)
        return 100
    end,
    function()
        local me, state = ctx.me, T._state
        ctx.attackIds[actionId(me)] = true
        if Infinity_GetClockTicks() < ctx.attackEnd then return 100, true end
        local ids = {}
        for id in pairs(ctx.attackIds) do table.insert(ids, tostring(id)) end
        table.sort(ids)
        out(string.format("TEST attack for 8 s: action ids {%s}; walked %d px toward target; weapon hits logged %d; total enemy HP %d -> %d; out of movement: %s",
            table.concat(ids, ","), math.abs(me.m_pos.x - ctx.ax) + math.abs(me.m_pos.y - ctx.ay),
            (state.hits or 0) - ctx.hits0, ctx.hostile0, hostileHp(), tostring(state.outOfMovement)))
        -- 5. Walk west until the movement budget is spent.
        T._cancel(me, false)
        return 300
    end,
    function()
        local me, state = ctx.me, T._state
        out(string.format("Movement used before the walk test: %.0f of %d ft", state.movedFeet, T.speedFeet))
        try("order move", function()
            EEex_Action_QueueResponseStringOnAIBase(
                string.format("MoveToPoint([%d.%d])", math.max(50, me.m_pos.x - 1200), me.m_pos.y), me)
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
        out(string.format("TEST movement limit: moved %.0f ft (limit %d); out of movement: %s; drift in the last 1.5 s: %d px (want 0); action id %d then %d (want 0); animation sequence %d then %d",
            state.movedFeet, T.speedFeet, tostring(state.outOfMovement),
            math.abs(me.m_pos.x - ctx.px) + math.abs(me.m_pos.y - ctx.py),
            ctx.id1, actionId(me), ctx.seq1, sequence(me)))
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
        if not state.active or not sprite or sprite.m_id == ctx.me.m_id or ctx.turns >= #state.order then
            return 0
        end
        ctx.turns = ctx.turns + 1
        if T._sideOf(sprite) == "hostile" then
            watchBegin(sprite)
            return 100, true
        end
        out("PARTY TURN skipped by the test: " .. T._nameOf(sprite))
        T.next()
        return 300, true
    end,
    function()
        local final = try("read effect", function() return testEffectTicksLeft(ctx.me) end)
        out("Test effect after the others' turns: " .. tostring(final) .. " ticks (want unchanged since the end of " .. tostring(ctx.myName) .. "'s turn)")
        T.stop()
        out("Self-test finished.")
        return "abort"
    end,
}

function BG5E.selftest()
    T = BG5E.turn
    if steps then
        Infinity_DisplayString("[BG5e test] already running")
        return
    end
    if not (T and T._state) then
        Infinity_DisplayString("[BG5e test] turn module not loaded")
        return
    end
    lines, savedCount, warned, ctx = {}, 0, false, {}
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
