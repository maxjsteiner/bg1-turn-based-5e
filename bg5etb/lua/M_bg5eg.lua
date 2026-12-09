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
    area.on, area.preview = true, false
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

-- ---------------------------------------------------------------------------
-- Spell area preview (Max, 2026-12-08): a two-click sequence. The first click
-- picks the spell; while the game then waits for a target, the spell's area
-- follows the cursor, shaded in the colour of its school. The second click
-- casts as usual.
--
-- The spell being targeted is read from the game's targeting state: m_nState
-- is not 0 while a target is being chosen, and m_iconResRef holds the icon of
-- the ability (spell name plus one letter). Both field names are assumptions
-- until seen working; G.probe records what was read.
-- ---------------------------------------------------------------------------
G.previewEnabled = true
G.unitsPerFoot = 16 -- area radius units per foot (assumed equal to map pixels)
G.probe = {}

local function targetedSpell()
    local game = EngineGlobals.g_pBaldurChitin.m_pObjectGame
    local probe = G.probe
    local okS, state = pcall(function() return game.m_nState end)
    probe.state = okS and state or ("unreadable: " .. tostring(state))
    if not okS or state == 0 then return nil end
    local icon = nil
    for _, field in ipairs({ "m_iconResRef", "m_iconRes", "m_cIconResRef" }) do
        local okI, value = pcall(function() return game[field]:get() end)
        if okI and type(value) == "string" and value ~= "" then icon, probe.iconField = value, field break end
    end
    probe.icon = icon
    if not icon or type(BG5E.spellData) ~= "table" then return nil end
    local name = string.upper(icon)
    local data = BG5E.spellData[name] or BG5E.spellData[string.sub(name, 1, -2)]
    probe.spell = data and (BG5E.spellData[name] and name or string.sub(name, 1, -2)) or nil
    return data
end

-- The map point under the mouse cursor (the inverse of EEex_Menu_TranslateXYFromGame).
local function mouseOnMap()
    local game = EEex_EngineGlobal_CBaldurChitin.m_pObjectGame
    local infinity = game.m_gameAreas:get(game.m_visibleArea).m_cInfinity
    local viewPort = infinity.rViewPort
    local mouseX, mouseY = EEex_Menu_GetMousePos()
    local uiX, uiY = EEex_Menu_ScaleXY(mouseX, mouseY)
    local screenWidth, screenHeight = Infinity_GetScreenSize()
    local x = uiX / screenWidth * viewPort.right + (infinity.nNewX - viewPort.left)
    local y = uiY / screenHeight * viewPort.bottom + (infinity.nNewY - viewPort.top)
    return math.floor(x + 0.5), math.floor(y + 0.5)
end
G._mouseOnMap = mouseOnMap

-- Records, during normal play, every change of the fields that might describe
-- "a spell is waiting for its target", so one spell picked by the player
-- tells us their real values. Kept in Baldur.lua, section 'BG5E Probe'
-- (at most 60 lines per game session).
local probeLast, probeCount = nil, 0
local function probeLog()
    if BG5E_AUTORUN or probeCount >= 60 then return end
    local game = EngineGlobals.g_pBaldurChitin.m_pObjectGame
    local function read(fn)
        local ok, value = pcall(fn)
        if ok then return tostring(value) end
        return "?"
    end
    local parts = {
        "state=" .. read(function() return game.m_nState end),
        "barState=" .. read(function() return game.m_cButtonArray.m_nState end),
        "tempCursor=" .. read(function() return game.m_tempCursor end),
        "iconIndex=" .. read(function() return game.m_iconIndex end),
        "icon=" .. read(function() return game.m_iconResRef:get() end),
    }
    local okS, sprite = pcall(EEex_Sprite_GetSelected)
    if okS and sprite then
        table.insert(parts, "useButton=" .. read(function() return sprite.m_currentUseButton.m_abilityId.m_res:get() end))
        table.insert(parts, "targetAreaSize=" .. read(function() return sprite.m_targetAreaSize end))
    end
    local text = table.concat(parts, " ")
    if text == probeLast then return end
    probeLast = text
    probeCount = probeCount + 1
    pcall(Infinity_SetINIValue, "BG5E Probe", string.format("line%03d", probeCount), text)
    pcall(Infinity_SetINIValue, "BG5E Probe", "count", probeCount)
end

local function previewTick(inWorld)
    if not G.previewEnabled or not inWorld then
        if area.preview then area.on, area.preview = false, false end
        return
    end
    pcall(probeLog)
    local ok, data = pcall(targetedSpell)
    if not ok then G.probe.error = tostring(data) data = nil end
    if data and data.radius and data.radius > 0 then
        local okM, x, y = pcall(mouseOnMap)
        if okM then
            area.x, area.y = x, y
            area.feet = data.radius / G.unitsPerFoot
            area.frame = G.schoolFrame[data.school] or 6
            area.untilTick = Infinity_GetClockTicks() + 500
            area.on, area.preview = true, true
            return
        end
        G.probe.error = tostring(x)
    end
    if area.preview then area.on, area.preview = false, false end
end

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

    previewTick(inWorld)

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
