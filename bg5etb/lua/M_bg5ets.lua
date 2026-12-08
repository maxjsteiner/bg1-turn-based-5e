-- Turn-Based 5e: automated self-test (v0.0.11).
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
local run = nil -- the running coroutine
local wakeAt = 0
local TEST_TAG = "BG5ETST"

local function out(text)
    text = tostring(text)
    table.insert(lines, text)
    pcall(Infinity_DisplayString, "[BG5e test] " .. text)
end

local function save()
    local ok, err = pcall(function()
        local file = assert(io.open("bg5etb-selftest.log", "w"))
        file:write(table.concat(lines, "\n"), "\n")
        file:close()
    end)
    if not ok then pcall(Infinity_DisplayString, "[BG5e test] could not write log: " .. tostring(err)) end
end

local function wait(ms) coroutine.yield(ms) end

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

-- Watches one hostile turn: which actions it runs and whether anyone is hurt.
local function watchHostileTurn(sprite)
    local name = T._nameOf(sprite)
    local seen, before, hits0 = {}, partyHp(), T._state.hits or 0
    local x0, y0 = sprite.m_pos.x, sprite.m_pos.y
    local index0 = T._state.index
    local started = Infinity_GetClockTicks()
    while T._state.active and T._state.index == index0
        and Infinity_GetClockTicks() - started < 9000 do
        seen[actionId(sprite)] = true
        wait(100)
    end
    local ids = {}
    for id in pairs(seen) do table.insert(ids, tostring(id)) end
    table.sort(ids)
    out(string.format("ENEMY TURN %s: action ids seen {%s}; moved %d px; party HP %d -> %d; weapon hits %d; turn ended by itself after %.1f s: %s",
        name, table.concat(ids, ","), math.abs(sprite.m_pos.x - x0) + math.abs(sprite.m_pos.y - y0),
        before, partyHp(), (T._state.hits or 0) - hits0,
        (Infinity_GetClockTicks() - started) / 1000, tostring(T._state.index ~= index0)))
end

local function script()
    out("Self-test, mod version " .. tostring(BG5E.version) .. ", freeze mode " .. tostring(T.freezeMode))
    T.logHits = true
    T.start()
    wait(500)
    local state = T._state
    if not state.active then out("ABORT: turn mode did not start.") return end
    out("Tick running: " .. tostring(state.tickSeen))
    for _, entry in ipairs(state.order) do
        out(string.format("  order: %s (%s) roll %d", entry.name, entry.side, entry.roll))
    end

    -- Let hostile turns before the first party turn play out, and watch them.
    local guard = 0
    while state.active and acting() and T._sideOf(acting()) ~= "party" and guard < 12 do
        guard = guard + 1
        watchHostileTurn(acting())
        wait(300)
    end
    if not state.active or not acting() then out("ABORT: no party member got a turn.") return end

    local me = acting()
    local myName = T._nameOf(me)
    out("PARTY TURN: " .. myName)

    -- 1. Pauses should end by themselves.
    try("pause test", function()
        if paused() == false then EEex_GameState_TogglePause(false) end
    end)
    wait(1000)
    out("TEST pause ends by itself: paused one second after pausing = " .. tostring(paused()) .. " (want false)")

    -- 2. Everyone else stays put while it is not their turn.
    local spots = {}
    for _, item in ipairs(everyone()) do
        if item.sprite.m_id ~= me.m_id then
            spots[item.sprite.m_id] = { x = item.sprite.m_pos.x, y = item.sprite.m_pos.y }
        end
    end
    local enemyHits0, partyBefore = state.hits or 0, partyHp()
    wait(4000)
    local worst, mover, busy = 0, "nobody", {}
    for _, item in ipairs(everyone()) do
        local spot = spots[item.sprite.m_id]
        if spot then
            local moved = math.abs(item.sprite.m_pos.x - spot.x) + math.abs(item.sprite.m_pos.y - spot.y)
            if moved > worst then worst, mover = moved, item.entry.name end
            local id = actionId(item.sprite)
            if id ~= 0 then table.insert(busy, item.entry.name .. "=" .. id) end
        end
    end
    out(string.format("TEST others stay put (4 s): largest move %d px by %s (want 0); still running actions: {%s}; party HP %d -> %d; hits %d",
        worst, mover, table.concat(busy, ", "), partyBefore, partyHp(), (state.hits or 0) - enemyHits0))

    -- 3. Durations stand still during a turn.
    try("apply test effect", function()
        EEex_GameObject_ApplyEffect(me, {
            ["effectID"] = 0, ["effectAmount"] = 0, ["dwFlags"] = 0, -- AC bonus of +0: harmless
            ["targetType"] = 1, ["durationType"] = 0, ["duration"] = 60,
            ["sourceID"] = me.m_id, ["sourceTarget"] = me.m_id, ["m_sourceRes"] = TEST_TAG,
        })
    end)
    wait(500)
    local left0 = try("read effect", function() return testEffectTicksLeft(me) end)
    local time0 = T._gameTime()
    wait(3000)
    local left1 = try("read effect", function() return testEffectTicksLeft(me) end)
    out(string.format("TEST durations stand still: 60 s test effect had %s ticks left, 3 s later %s (want the same); game time advanced %d ticks",
        tostring(left0), tostring(left1), T._gameTime() - time0))

    -- 4. Attack the nearest enemy and see whether it connects.
    local hostile0, hits0 = hostileHp(), state.hits or 0
    local ax, ay = me.m_pos.x, me.m_pos.y
    try("order attack", function()
        EEex_Action_QueueResponseStringOnAIBase("Attack(NearestEnemyOf(Myself))", me)
    end)
    local attackIds = {}
    for _ = 1, 80 do
        attackIds[actionId(me)] = true
        wait(100)
    end
    local ids = {}
    for id in pairs(attackIds) do table.insert(ids, tostring(id)) end
    table.sort(ids)
    out(string.format("TEST attack for 8 s: action ids {%s}; walked %d px toward target; weapon hits logged %d; total enemy HP %d -> %d; out of movement: %s",
        table.concat(ids, ","), math.abs(me.m_pos.x - ax) + math.abs(me.m_pos.y - ay),
        (state.hits or 0) - hits0, hostile0, hostileHp(), tostring(state.outOfMovement)))

    -- 5. Walk west until the movement budget is spent, then check it stands still.
    T._cancel(me, false)
    wait(300)
    out(string.format("Movement used before the walk test: %.0f of %d ft", state.movedFeet, T.speedFeet))
    try("order move", function()
        EEex_Action_QueueResponseStringOnAIBase(
            string.format("MoveToPoint([%d.%d])", math.max(50, me.m_pos.x - 1200), me.m_pos.y), me)
    end)
    wait(7000)
    local px, py, seq1, id1 = me.m_pos.x, me.m_pos.y, sequence(me), actionId(me)
    wait(1500)
    out(string.format("TEST movement limit: moved %.0f ft (limit %d); out of movement: %s; drift in the last 1.5 s: %d px (want 0); action id %d then %d (want 0); animation sequence %d then %d",
        state.movedFeet, T.speedFeet, tostring(state.outOfMovement),
        math.abs(me.m_pos.x - px) + math.abs(me.m_pos.y - py), id1, actionId(me), seq1, sequence(me)))

    -- 6. End the turn: the test effect should lose exactly one round (90 ticks).
    local before = try("read effect", function() return testEffectTicksLeft(me) end)
    T.next()
    wait(300)
    local after = try("read effect", function() return testEffectTicksLeft(me) end)
    out(string.format("TEST round tick at end of turn: %s -> %s ticks (want a drop of 90)", tostring(before), tostring(after)))

    -- 7. Watch the turns that follow, up to one full round.
    local turns = 0
    while state.active and turns < #state.order do
        local sprite = acting()
        if not sprite then break end
        if sprite.m_id == me.m_id then break end
        turns = turns + 1
        if T._sideOf(sprite) == "hostile" then
            watchHostileTurn(sprite)
        else
            out("PARTY TURN skipped by the test: " .. T._nameOf(sprite))
            T.next()
        end
        wait(300)
    end
    local final = try("read effect", function() return testEffectTicksLeft(me) end)
    out("Test effect after the others' turns: " .. tostring(final) .. " ticks (want unchanged since the end of " .. myName .. "'s turn)")

    T.stop()
    out("Self-test finished.")
end

function BG5E.selftest()
    T = BG5E.turn
    if run then
        Infinity_DisplayString("[BG5e test] already running")
        return
    end
    if not (T and T._state) then
        Infinity_DisplayString("[BG5e test] turn module not loaded")
        return
    end
    lines = {}
    run = coroutine.create(script)
    wakeAt = 0
    if not T._state.tickSeen then
        pcall(EEex_Menu_LoadFile, "BG5ETICK")
        pcall(Infinity_PushMenu, "BG5E_Tick_Menu")
    end
    Infinity_DisplayString("[BG5e test] started; hands off for about a minute")
end

-- Driven every frame from the turn tick.
function BG5E_SelfTest_Tick()
    if not run then return end
    if Infinity_GetClockTicks() < wakeAt then return end
    local ok, delay = coroutine.resume(run)
    if not ok then
        out("SELF-TEST CRASHED: " .. tostring(delay))
        run = nil
        save()
        return
    end
    if coroutine.status(run) == "dead" then
        run = nil
        save()
        return
    end
    wakeAt = Infinity_GetClockTicks() + (tonumber(delay) or 0)
    save() -- keep the file current in case the game is closed midway
end
