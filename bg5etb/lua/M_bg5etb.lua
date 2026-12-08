-- Turn-Based 5e for Baldur's Gate: Enhanced Edition
-- Phase 0 skeleton. UNTESTED against a real install.
--
-- Loaded automatically by the game because the file name starts with "M_".
-- To check that it loaded, open the in-game debug console and run:
--     BG5E.hello()

BG5E = BG5E or {}
BG5E.version = "0.0.1"

-- True when EEex has loaded before this file. EEex's own bootstrap file sorts
-- earlier in the override folder, so it should already be present here.
function BG5E.hasEEex()
    return EEex_Active ~= nil or EEex ~= nil
end

function BG5E.log(message)
    Infinity_DisplayString("[BG5e] " .. tostring(message))
end

function BG5E.hello()
    BG5E.log("Turn-Based 5e " .. BG5E.version .. " loaded.")
    if BG5E.hasEEex() then
        BG5E.log("EEex detected.")
    else
        BG5E.log("EEex NOT detected. The turn engine cannot run without it.")
    end
end
