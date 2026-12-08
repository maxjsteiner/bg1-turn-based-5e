-- Turn-Based 5e: Phase 1 freeze experiments.
--
-- Console commands for finding out whether the engine's Time Stop can serve as
-- the "everyone waits except the active creature" mechanism. Nothing here runs
-- on its own. Open the debug console (Ctrl+Space) and call:
--
--   BG5E.test.who()          describe the selected creature and who is nearby
--   BG5E.test.freeze(12)     selected creature acts, everyone else is frozen, 12 seconds
--   BG5E.test.freezeFor(12)  same, but the creature under the mouse cursor acts
--   BG5E.test.immune(12)     selected creature also keeps moving during a freeze
--   BG5E.test.unfreeze()     try to end our freeze effects early
--
-- Opcode numbers are from memory of the effect list and are part of what this
-- experiment confirms: 231 = Time Stop, 310 = Immunity to Time Stop,
-- 321 = Remove effects by resource.

BG5E = BG5E or {}
BG5E.test = BG5E.test or {}

local TAG = "BG5EFRZ" -- marks our effects so unfreeze() can find them

local function say(message)
    Infinity_DisplayString("[BG5e] " .. tostring(message))
end

-- Runs fn and reports an error in the message log instead of failing silently.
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

local function describe(sprite)
    return string.format("%s (id %s)", EEex_Sprite_GetName(sprite), EEex_ToHex(sprite.m_id))
end

local function selectedSprite()
    local sprite = EEex_Sprite_GetSelected()
    if not sprite then
        say("Select exactly one creature first.")
    end
    return sprite
end

local function cursorSprite()
    local object = EEex_GameObject_GetUnderCursor()
    if not object or not EEex_GameObject_IsSprite(object) then
        say("Hold the mouse cursor over a creature first.")
        return nil
    end
    return object
end

local function applyTagged(sprite, opcode, seconds)
    EEex_GameObject_ApplyEffect(sprite, {
        ["effectID"]     = opcode,
        ["targetType"]   = 1,        -- self
        ["durationType"] = 0,        -- limited, in seconds
        ["duration"]     = seconds,
        ["sourceID"]     = sprite.m_id,
        ["sourceTarget"] = sprite.m_id,
        ["m_sourceRes"]  = TAG,
    })
end

local function freezeFor(sprite, seconds)
    seconds = seconds or 12
    applyTagged(sprite, 231, seconds)
    say(string.format("Time Stop for %d s. Acting creature: %s", seconds, describe(sprite)))
end

function BG5E.test.who()
    guarded("who", function()
        local sprite = selectedSprite()
        if not sprite then return end
        say("Selected: " .. describe(sprite))
        local nearby = EEex_Sprite_GetAllOfTypeStringInRange(sprite, "[ANYONE]", 448, false, false)
        say("Creatures within range, selected one included or not: " .. tostring(#nearby))
        for i, other in ipairs(nearby) do
            if i > 12 then say("...") break end
            say("  " .. describe(other))
        end
    end)
end

function BG5E.test.freeze(seconds)
    guarded("freeze", function()
        local sprite = selectedSprite()
        if sprite then freezeFor(sprite, seconds) end
    end)
end

function BG5E.test.freezeFor(seconds)
    guarded("freezeFor", function()
        local sprite = cursorSprite()
        if sprite then freezeFor(sprite, seconds) end
    end)
end

function BG5E.test.immune(seconds)
    guarded("immune", function()
        local sprite = selectedSprite()
        if not sprite then return end
        seconds = seconds or 12
        applyTagged(sprite, 310, seconds)
        say(string.format("Immunity to Time Stop for %d s on %s", seconds, describe(sprite)))
    end)
end

function BG5E.test.unfreeze()
    guarded("unfreeze", function()
        local sprite = selectedSprite()
        if not sprite then return end
        EEex_GameObject_ApplyEffect(sprite, {
            ["effectID"]     = 321,
            ["targetType"]   = 1,
            ["durationType"] = 1, -- instant, permanent
            ["res"]          = TAG,
            ["sourceID"]     = sprite.m_id,
            ["sourceTarget"] = sprite.m_id,
        })
        say("Asked the engine to remove our effects from " .. describe(sprite))
    end)
end
