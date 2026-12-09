-- Turn-Based 5e: character screen.
--
-- The record screen's "Combat Stats" page is one string (helpTextString)
-- built by the global function updateAttrTable() in ui.menu, and the
-- inventory screen's THAC0 and AC numbers pass through the global getStat().
-- Both are wrapped here so the screens show 5e numbers: attack bonus instead
-- of THAC0, ascending armour class, proficiency bonus, six saving throws.
--
-- ui.menu defines those globals when it loads, so the wrappers are put in
-- place from the mod's tick and checked again every second (a UI reload
-- would otherwise undo them).

BG5E = BG5E or {}
BG5E.ui = BG5E.ui or {}
BG5E.ui.enabled = true

local ABILITY_NAMES = { str = "Strength", dex = "Dexterity", con = "Constitution",
    int = "Intelligence", wis = "Wisdom", cha = "Charisma" }

-- The creature a screen is showing. `shownId` is the screen's own id
-- (currentID on the record screen, id on the inventory screen); if it is not
-- an object id, fall back to the selected character.
local function spriteFor(shownId)
    local sprite = nil
    if type(shownId) == "number" then
        pcall(function()
            local object = EEex_GameObject_Get(shownId)
            if object and EEex_GameObject_IsSprite(object) then sprite = object end
        end)
    end
    if sprite then
        BG5E.ui.lastSource = "screen id is an object id"
        return sprite
    end
    local ok, selected = pcall(EEex_Sprite_GetSelected)
    if ok and selected then
        BG5E.ui.lastSource = "selected character (screen id " .. tostring(shownId) .. " is not an object id)"
        return selected
    end
    return nil
end

-- The Combat Stats page for one creature. `shown` is the engine's own table
-- for the viewed character (may be nil in tests); hit points, damage,
-- resistances and the script line are taken from it unchanged.
function BG5E.ui.combatText(sprite, shown)
    local s = BG5E.rules.character(sprite)
    local lines = {}
    local function add(label, value, detail)
        table.insert(lines, label .. ": " .. tostring(value) .. "^-" .. (detail and detail ~= "" and ("\n" .. detail) or ""))
    end
    add("Class", s.class)
    add("Level", s.level, string.format("Experience %d%s", s.xp or 0,
        s.nextXp and (", next level at " .. tostring(s.nextXp)) or ""))
    add("Hit Points", s.hp .. "/" .. s.maxHp, s.hitDice and ("Hit dice " .. table.concat(s.hitDice, " + ")
        .. string.format(", Constitution %+d per level", s.mods.con)) or nil)
    add("Armor Class", s.armorClass, s.armorDetail)
    add("Proficiency Bonus", string.format("%+d", s.proficiency))
    add("Initiative", string.format("%+d", s.initiative))
    if s.weaponName then
        local name = string.upper(string.sub(s.weaponName, 1, 1)) .. string.sub(s.weaponName, 2)
        add("Weapon in Hand", name, string.format("Attack %+d\nDamage %s", s.weaponAttack, s.weaponDamage)
            .. (s.weaponVersus and ("\n" .. s.weaponVersus) or ""))
    end
    add("Attack Bonus", string.format("melee %+d, ranged %+d", s.meleeAttack, s.rangedAttack),
        "Proficiency plus Strength (melee) or Dexterity (ranged), before the weapon's own bonus")
    add("Attacks per Attack action", s.attacks)
    if s.spellDc then
        add("Spell Save DC", s.spellDc, string.format("Spell attack %+d (%s)", s.spellAttack, ABILITY_NAMES[s.castingAbility]))
    end
    local saves = {}
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        table.insert(saves, string.format("%s %+d%s", ABILITY_NAMES[key], s.saves[key],
            s.saveProficient[key] and " (proficient)" or ""))
    end
    if type(s.itemNotes) == "table" and #s.itemNotes > 0 then
        table.insert(saves, "(item bonuses included, see From Worn Items)")
    end
    add("Saving Throws", "", table.concat(saves, "\n"))
    add("Resistances", #s.resist > 0 and table.concat(s.resist, ", ") or "none",
        #s.resist > 0 and "Half damage of these types" or nil)
    if type(s.itemNotes) == "table" and #s.itemNotes > 0 then
        add("From Worn Items", "", table.concat(s.itemNotes, "\n"))
    end
    if type(s.attuned) == "table" and (#s.attuned > 0 or #s.notAttuned > 0) then
        add("Attunement", string.format("%d of %d", #s.attuned, BG5E.rules.attunementLimit or 3),
            (#s.attuned > 0 and table.concat(s.attuned, "\n") or "")
            .. (#s.notAttuned > 0 and ("\nNOT attuned, no effect until another item is taken off:\n" .. table.concat(s.notAttuned, "\n")) or ""))
    end
    if shown and shown.proficiencies then
        pcall(function() add("Current Script", "", shown.proficiencies.currentScript) end)
    end
    return table.concat(lines, "\n\n") .. "\n\n"
end

local wrappedUpdate, wrappedGetStat = nil, nil

local function install()
    if not BG5E.ui.enabled or not (BG5E.rules and BG5E.rules.character) then return end

    if type(updateAttrTable) == "function" and updateAttrTable ~= wrappedUpdate then
        local original = updateAttrTable
        wrappedUpdate = function(...)
            local results = { original(...) }
            if BG5E.ui.enabled and currentTab == 9 then
                local ok, err = pcall(function()
                    local sprite = spriteFor(currentID)
                    if sprite then
                        helpTextString = BG5E.ui.combatText(sprite, characters and characters[currentID])
                    end
                end)
                if not ok then BG5E.ui.lastError = tostring(err) end
            end
            return (unpack or table.unpack)(results)
        end
        updateAttrTable = wrappedUpdate
        BG5E.ui.installs = (BG5E.ui.installs or 0) + 1
    end

    if type(getStat) == "function" and getStat ~= wrappedGetStat then
        local original = getStat
        wrappedGetStat = function(old, newName, coeff, ...)
            if BG5E.ui.enabled and (newName == "THAC0" or newName == "AC") then
                local ok, value = pcall(function()
                    local sprite = spriteFor(id)
                    if not sprite then return nil end
                    local s = BG5E.rules.character(sprite)
                    if newName == "AC" then return s.armorClass end
                    if s.weaponAttack then return string.format("%+d", s.weaponAttack) end
                    return string.format("%+d / %+d", s.meleeAttack, s.rangedAttack)
                end)
                if ok and value ~= nil then return value end
            end
            return original(old, newName, coeff, ...)
        end
        getStat = wrappedGetStat
    end

    -- The item description screen is opened through this one function; add
    -- our text right away too, in case the tick does not run while the
    -- screen is up.
    if type(showItemDescription) == "function" and showItemDescription ~= BG5E.ui._wrappedShow then
        local original = showItemDescription
        BG5E.ui._wrappedShow = function(item, mode, ...)
            if type(item) == "table" and type(itemDesc) == "table" then
                local shownBefore = itemDesc.item
                itemDesc.item = item
                pcall(BG5E.ui.itemTick)
                itemDesc.item = shownBefore
            end
            return original(item, mode, ...)
        end
        showItemDescription = BG5E.ui._wrappedShow
    end

    -- Labels. THAC0 no longer exists.
    if type(uiStrings) == "table" then
        uiStrings.THAC0_LABEL = "Attack Bonus"
        uiStrings.MAIN_HAND_THAC0 = "Attack Bonus"
        uiStrings.OFF_HAND_THAC0 = "Off-hand Attack Bonus"
        uiStrings.NUM_ATTACKS_LABEL = "Attacks per Attack action"
    end
end

-- Item description screen: every screen shows the global itemDesc.item
-- (ui.menu, menu ITEM_DESCRIPTION, text lua "itemDesc.item.description").
-- While an item the mod has rules for is shown, its description becomes:
-- the 5e stat lines, then the game's own flavour text (Max 2026-12-09). The
-- game's old "STATISTICS:" part is dropped except for the weight. Done on
-- the shown table itself, each frame, so it also covers the places that
-- assign itemDesc.item directly.
BG5E.ui.itemText = true
function BG5E.ui.rewriteDescription(resref, old)
    local lines = BG5E.rules and BG5E.rules.itemText and BG5E.rules.itemText(resref)
    if not lines then return nil end
    local flavour, stats = old, ""
    local at = string.find(old, "STATISTICS:", 1, true)
    if at then flavour, stats = string.sub(old, 1, at - 1), string.sub(old, at) end
    flavour = string.gsub(string.gsub(flavour, "^%s+", ""), "%s+$", "")
    local weight = string.match(stats, "Weight:%s*[%d%.]+")
    if weight then table.insert(lines, weight) end
    return table.concat(lines, "\n") .. (flavour ~= "" and ("\n\n" .. flavour) or "")
end
function BG5E.ui.itemTick()
    if not BG5E.ui.itemText or type(itemDesc) ~= "table" then return end
    local item = itemDesc.item
    if type(item) ~= "table" or type(item.description) ~= "string" or type(item.res) ~= "string" then return end
    if item.description == item._bg5eText then return end
    -- An unidentified item keeps its secrets.
    if item.identified == 0 or item.identified == false then return end
    local text = BG5E.ui.rewriteDescription(item.res, item.description)
    if not text then
        item._bg5eText = item.description
        return
    end
    item.description, item._bg5eText = text, text
    BG5E.ui.itemTexts = (BG5E.ui.itemTexts or 0) + 1
end

local nextCheck = 0
function BG5E_UI_Tick()
    do
        local okI, errI = pcall(BG5E.ui.itemTick)
        if not okI then BG5E.ui.lastError = tostring(errI) end
    end
    local clock = Infinity_GetClockTicks()
    if clock < nextCheck then return end
    nextCheck = clock + 1000
    local ok, err = pcall(install)
    if not ok then BG5E.ui.lastError = tostring(err) end
end
