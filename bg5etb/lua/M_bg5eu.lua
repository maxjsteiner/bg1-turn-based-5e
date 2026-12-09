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
    add("Attack Bonus", string.format("melee %+d, ranged %+d", s.meleeAttack, s.rangedAttack))
    add("Attacks", s.attacks)
    if s.spellDc then
        add("Spell Save DC", s.spellDc, string.format("Spell attack %+d (%s)", s.spellAttack, ABILITY_NAMES[s.castingAbility]))
    end
    local saves = {}
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        table.insert(saves, string.format("%s %+d%s", ABILITY_NAMES[key], s.saves[key],
            s.saveProficient[key] and " (proficient)" or ""))
    end
    add("Saving Throws", "", table.concat(saves, "\n"))
    add("Resistances", #s.resist > 0 and table.concat(s.resist, ", ") or "None")
    if type(s.itemNotes) == "table" and #s.itemNotes > 0 then
        add("Magic Items", "", table.concat(s.itemNotes, "\n"))
    end
    if type(s.attuned) == "table" and (#s.attuned > 0 or #s.notAttuned > 0) then
        add("Attunement", string.format("%d of %d", #s.attuned, BG5E.rules.attunementLimit or 3),
            (#s.attuned > 0 and table.concat(s.attuned, "\n") or "")
            .. (#s.notAttuned > 0 and ("\nNot attuned:\n" .. table.concat(s.notAttuned, "\n")) or ""))
    end
    if shown and shown.proficiencies then
        pcall(function() add("Current Script", "", shown.proficiencies.currentScript) end)
    end
    return table.concat(lines, "\n\n") .. "\n\n"
end

-- The sheet of a creature, worked out at most four times a second (the
-- inventory screen asks every frame).
local sheetCache = {}
local function sheetOf(sprite)
    local clock = Infinity_GetClockTicks()
    local hit = sheetCache[sprite.m_id]
    if hit and clock - hit.at < 250 then return hit.sheet end
    local sheet = BG5E.rules.character(sprite)
    sheetCache[sprite.m_id] = { at = clock, sheet = sheet }
    return sheet
end
BG5E.ui._sheetOf = sheetOf

local function capital(text)
    return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

-- The record screen's first page: the numbers a player looks up most.
function BG5E.ui.infoText(sprite, shown)
    local s = sheetOf(sprite)
    local lines = {}
    local function add(label, value) table.insert(lines, label .. ": " .. tostring(value)) end
    add("Level", s.level)
    add("Proficiency Bonus", string.format("%+d", s.proficiency))
    add("Armor Class", s.armorClass)
    add("Initiative", string.format("%+d", s.initiative))
    if s.weaponName then
        add("Attack Bonus", string.format("%+d (%s)", s.weaponAttack, capital(s.weaponName)))
        add("Damage", s.weaponDamage)
    else
        add("Attack Bonus", string.format("%+d melee, %+d ranged", s.meleeAttack, s.rangedAttack))
    end
    add("Attacks", s.attacks)
    if s.spellDc then
        add("Spell Save DC", s.spellDc)
        add("Spell Attack Bonus", string.format("%+d", s.spellAttack))
    end
    if shown and shown.proficiencies then
        pcall(function()
            local p = shown.proficiencies
            if p.lore ~= nil and type(p.lore) ~= "table" then add("Lore", p.lore) end
            if p.reputation ~= nil and type(p.reputation) ~= "table" then add("Reputation", p.reputation) end
        end)
    end
    table.insert(lines, "")
    table.insert(lines, "Saving Throws")
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        table.insert(lines, string.format("%s: %+d", ABILITY_NAMES[key], s.saves[key]))
    end
    if #s.resist > 0 then
        table.insert(lines, "")
        add("Resistances", table.concat(s.resist, ", "))
    end
    if shown and shown.proficiencies then
        pcall(function()
            local script = shown.proficiencies.currentScript
            if type(script) == "string" and script ~= "" then
                table.insert(lines, "")
                table.insert(lines, script)
            end
        end)
    end
    return table.concat(lines, "\n") .. "\n\n"
end

-- The Class page.
function BG5E.ui.classText(sprite)
    local s = sheetOf(sprite)
    local lines = { s.class, "" }
    table.insert(lines, "Hit Dice: " .. table.concat(s.hitDice, " + "))
    local proficient = {}
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        if s.saveProficient[key] then table.insert(proficient, ABILITY_NAMES[key]) end
    end
    if #proficient > 0 then table.insert(lines, "Saving Throw Proficiencies: " .. table.concat(proficient, ", ")) end
    if s.castingAbility then table.insert(lines, "Spellcasting Ability: " .. ABILITY_NAMES[s.castingAbility]) end
    if s.attacks > 1 and not s.haste then table.insert(lines, "Extra Attack") end
    table.insert(lines, "")
    table.insert(lines, string.format("Experience: %d", s.xp or 0))
    if s.nextXp then table.insert(lines, string.format("Next Level: %d", s.nextXp)) end
    return table.concat(lines, "\n") .. "\n\n"
end

-- What the six abilities do, shown when one is clicked on the record screen.
local ABILITY_HELP = {
    Strength = "Strength measures physical might. Its modifier applies to attack and damage rolls with melee weapons and to Strength saving throws.",
    Dexterity = "Dexterity measures agility and reflexes. Its modifier applies to Armor Class, to Initiative, to attack and damage rolls with ranged and Finesse weapons, and to Dexterity saving throws.",
    Constitution = "Constitution measures health and stamina. Its modifier is added to Hit Points at every level and applies to Constitution saving throws.",
    Intelligence = "Intelligence measures reasoning and memory. It is the spellcasting ability of wizards and applies to Intelligence saving throws.",
    Wisdom = "Wisdom measures perception and intuition. It is the spellcasting ability of clerics, druids and rangers and applies to Wisdom saving throws.",
    Charisma = "Charisma measures confidence and force of personality. It is the spellcasting ability of bards, paladins and sorcerers and applies to Charisma saving throws.",
}
local abilityHelpOld = nil
local function abilityHelpTick()
    if type(attributeItems) ~= "table" or type(helpTextString) ~= "string" or helpTextString == "" then return end
    if not abilityHelpOld then
        local found = {}
        for _, row in ipairs(attributeItems) do
            local name = Infinity_FetchString(row[1].strRef)
            local help = ABILITY_HELP[name or ""]
            if help then found[Infinity_FetchString(row[2])] = { name = name, help = help } end
        end
        abilityHelpOld = found
    end
    local swap = abilityHelpOld[helpTextString]
    if not swap then return end
    local text = swap.help
    pcall(function()
        local sprite = spriteFor(currentID)
        local s = sprite and sheetOf(sprite)
        for key, name in pairs(ABILITY_NAMES) do
            if s and name == swap.name then
                text = string.format("%s %d (%+d)\n\n%s", name, s.abilities[key], s.mods[key], text)
            end
        end
    end)
    helpTextString = text
end

-- Inventory screen: its Armor Class number and breakdown are read straight
-- from the game's table for the shown character, so they are set there.
local function inventoryTick()
    if type(characters) ~= "table" or id == nil then return end
    local shown = characters[id]
    if type(shown) ~= "table" or type(shown.AC) ~= "table" then return end
    local sprite = spriteFor(id)
    if not sprite then return end
    local s = sheetOf(sprite)
    if shown.AC.current ~= s.armorClass then shown.AC.current = s.armorClass end
    local detail = "Armor Class: " .. tostring(s.armorClass)
    if shown.AC.details ~= detail then shown.AC.details = detail end
end

-- Portraits of the characters whose turn it is not are darkened while the
-- fight is fought in turns (menu BG5E_Portrait_Menu).
function BG5E_Portrait_Grey(slot)
    local grey = false
    pcall(function()
        local T = BG5E.turn
        if not (BG5E.ui.greyPortraits and T and T._state and T._state.active) then return end
        if worldScreen ~= e:GetActiveEngine() then return end
        if type(sidebarVisible) == "table" and sidebarVisible.RIGHT ~= 1 then return end
        if slot >= Infinity_GetNumCharacters() then return end
        local acting = T._state.order[T._state.index]
        local shownSprite = EEex_Sprite_GetInPortrait(slot)
        grey = not (acting and shownSprite and shownSprite.m_id == acting.id)
    end)
    return grey
end
BG5E.ui.greyPortraits = true

local wrappedUpdate, wrappedGetStat = nil, nil

local function install()
    if not BG5E.ui.enabled or not (BG5E.rules and BG5E.rules.character) then return end

    if type(updateAttrTable) == "function" and updateAttrTable ~= wrappedUpdate then
        local original = updateAttrTable
        wrappedUpdate = function(...)
            local results = { original(...) }
            if BG5E.ui.enabled and (currentTab == 9 or currentTab == 1) then
                local ok, err = pcall(function()
                    local sprite = spriteFor(currentID)
                    if sprite then
                        local shown = characters and characters[currentID]
                        if currentTab == 9 then helpTextString = BG5E.ui.combatText(sprite, shown)
                        else helpTextString = BG5E.ui.infoText(sprite, shown) end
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

    -- Plain replacements of small global helpers of ui.menu. Each falls back
    -- to the game's own function when ours cannot answer.
    BG5E.ui._wrapped = BG5E.ui._wrapped or {}
    local function replace(name, ours)
        local current = _G[name]
        if type(current) ~= "function" or BG5E.ui._wrapped[name] == current then return end
        local original = current
        BG5E.ui._wrapped[name .. "Original"] = original
        local wrapper = function(...)
            if BG5E.ui.enabled then
                local ok, value = pcall(ours, ...)
                if ok and value ~= nil then return value end
                if not ok then BG5E.ui.lastError = name .. ": " .. tostring(value) end
            end
            return original(...)
        end
        BG5E.ui._wrapped[name] = wrapper
        _G[name] = wrapper
    end
    -- Strength without the old percentile.
    replace("displaySTR", function()
        local sprite = spriteFor(currentID)
        return sprite and tostring(sheetOf(sprite).abilities.str) or nil
    end)
    replace("getNextLevelString", function()
        local sprite = spriteFor(currentID)
        local s = sprite and sheetOf(sprite)
        if not s or not s.nextXp then return nil end
        return string.format("%s %d %s", uiStrings.NEXT_LEVEL_LABEL or "Next Level in",
            math.max(0, s.nextXp - (s.xp or 0)), uiStrings.XP_LABEL or "XP")
    end)
    replace("getClassString", function()
        local sprite = spriteFor(currentID)
        return sprite and BG5E.ui.classText(sprite) or nil
    end)
    replace("getInventoryTHAC0", function()
        local sprite = spriteFor(id)
        local s = sprite and sheetOf(sprite)
        if not s then return nil end
        return string.format("%+d", s.weaponAttack or s.meleeAttack)
    end)
    replace("getInventoryTHAC0Details", function()
        local sprite = spriteFor(id)
        local s = sprite and sheetOf(sprite)
        if not s then return nil end
        if s.weaponName then
            return string.format("%s\nAttack Bonus: %+d\nAttacks: %d", capital(s.weaponName), s.weaponAttack, s.attacks)
        end
        return string.format("Attack Bonus: %+d melee, %+d ranged\nAttacks: %d", s.meleeAttack, s.rangedAttack, s.attacks)
    end)
    replace("getInventoryDamage", function()
        local sprite = spriteFor(id)
        local s = sprite and sheetOf(sprite)
        if not s or not s.weaponDamage then return nil end
        return (string.match(s.weaponDamage, "^(%S+)"))
    end)
    replace("getInventoryDamageDetails", function()
        local sprite = spriteFor(id)
        local s = sprite and sheetOf(sprite)
        if not s or not s.weaponDamage then return nil end
        return "Damage: " .. s.weaponDamage .. (s.weaponVersus and ("\n" .. s.weaponVersus) or "")
    end)
    -- The level progress bar asks for a percentage of the game's own numbers.
    replace("getPercent", function(a, b)
        local shown = characters and characters[currentID]
        if not (shown and shown.level and a == shown.level.xp and b == shown.level.nextLvlXp) then return nil end
        local sprite = spriteFor(currentID)
        local s = sprite and sheetOf(sprite)
        if not s or not s.nextXp then return nil end
        return BG5E.ui._wrapped.getPercentOriginal(s.xp or 0, s.nextXp)
    end)

    if not BG5E.ui.portraitMenu then
        BG5E.ui.portraitMenu = true
        local okL, errL = pcall(EEex_Menu_LoadFile, "BG5EPORT")
        local okP, errP = pcall(Infinity_PushMenu, "BG5E_Portrait_Menu")
        BG5E.ui.portraitNote = string.format("load %s %s; push %s %s", tostring(okL), tostring(errL), tostring(okP), tostring(errP))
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
        uiStrings.NUM_ATTACKS_LABEL = "Attacks"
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
    for _, step in ipairs({ BG5E.ui.itemTick, abilityHelpTick, inventoryTick }) do
        local okI, errI = pcall(step)
        if not okI then BG5E.ui.lastError = tostring(errI) end
    end
    local clock = Infinity_GetClockTicks()
    if clock < nextCheck then return end
    nextCheck = clock + 1000
    local ok, err = pcall(install)
    if not ok then BG5E.ui.lastError = tostring(err) end
end
