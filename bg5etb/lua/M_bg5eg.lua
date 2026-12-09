-- Turn-Based 5e: markers on the ground.
--
--   * a white ring around the acting party member showing how far it can
--     still move this turn (Max, 2026-12-08);
--   * a shaded, coloured ellipse for a spell's area, the colour following the
--     spell's school (Max, 2026-12-08). For now it is shown on request with
--     BG5E.ground.showArea(); wiring it to spell targeting comes later.
--
-- The engine has no ground-drawing call for mods, so both are UI elements
-- (override BG5EGRND.menu, image BG5ERNG.bam) that are moved every frame to
-- where the map point is on screen (EEex_Menu_TranslateXYFromGame). They are
-- drawn above the map and the creatures, not under them.

BG5E = BG5E or {}
BG5E.ground = BG5E.ground or {}
local G = BG5E.ground
G.enabled = true
G.ringOpacity = 200   -- 0 to 255
G.areaOpacity = 90

local PX_PER_FOOT_X, PX_PER_FOOT_Y = 16, 12
local ring = { on = false }
local area = { on = false, frame = 1, untilTick = 0 }
local menuReady = false
G._ring, G._area = ring, area

-- Engine school ids (spell header "primary type") -> image frame.
G.schoolFrame = { [1] = 1, [2] = 2, [3] = 3, [4] = 4, [5] = 5, [6] = 6, [7] = 7, [8] = 8 }
G.schoolName = { "abjuration", "conjuration", "divination", "enchantment",
    "illusion", "evocation", "necromancy", "transmutation" }

-- Shows a spell area: map point, radius in feet, school id 1 to 8, seconds.
function G.showArea(x, y, radiusFeet, school, seconds)
    area.x, area.y, area.feet = x, y, radiusFeet
    area.frame = G.schoolFrame[school] or 6
    area.untilTick = Infinity_GetClockTicks() + (seconds or 4) * 1000
    area.on = true
end

function G.hideArea() area.on = false end

-- Places one element over the ellipse of the given radius around a map point.
local function place(name, record, x, y, feet)
    local left, top = EEex_Menu_TranslateXYFromGame(x - feet * PX_PER_FOOT_X, y - feet * PX_PER_FOOT_Y)
    local right, bottom = EEex_Menu_TranslateXYFromGame(x + feet * PX_PER_FOOT_X, y + feet * PX_PER_FOOT_Y)
    local w, h = right - left, bottom - top
    if w < 2 or h < 2 then return false end
    Infinity_SetArea(name, left, top, w, h)
    record.sx, record.sy, record.sw, record.sh = left, top, w, h
    return true
end

function BG5E_Ground_RingOn() return ring.on end
function BG5E_Ground_AreaOn() return area.on end
function BG5E_Ground_AreaFrame() return area.frame end
function BG5E_Ground_RingOpacity() return G.ringOpacity end
function BG5E_Ground_AreaOpacity() return G.areaOpacity end

-- Called every frame from the turn tick.
function BG5E_Ground_Tick()
    if not G.enabled then
        ring.on, area.on = false, false
        return
    end
    if not menuReady then
        menuReady = true
        local okL, errL = pcall(EEex_Menu_LoadFile, "BG5EGRND")
        local okP, errP = pcall(Infinity_PushMenu, "BG5E_Ground_Menu")
        G.menuNote = string.format("load %s %s; push %s %s", tostring(okL), tostring(errL), tostring(okP), tostring(errP))
    end
    local inWorld = false
    pcall(function() inWorld = (worldScreen == e:GetActiveEngine()) end)

    -- Movement ring: the acting party member's remaining movement.
    local showRing = false
    local T = BG5E.turn
    if inWorld and T and T._state and T._state.active and not T._state.outOfMovement then
        local sprite = T._spriteAt(T._state.index)
        if sprite and T._sideOf(sprite) == "party" then
            local left = (T._state.speedFeet or T.speedFeet) - (T._state.movedFeet or 0)
            if left > 0.5 then
                local ok, placed = pcall(place, "BG5E_Ground_Ring", ring, sprite.m_pos.x, sprite.m_pos.y, left)
                if not ok then G.lastError = tostring(placed) end
                showRing = ok and placed
                ring.feet = left
            end
        end
    end
    ring.on = showRing

    -- Spell area.
    if area.on then
        if not inWorld or Infinity_GetClockTicks() >= area.untilTick then
            area.on = false
        else
            local ok, placed = pcall(place, "BG5E_Ground_Area", area, area.x, area.y, area.feet)
            if not ok then G.lastError = tostring(placed) end
            if not ok or not placed then area.on = false end
        end
    end
end
