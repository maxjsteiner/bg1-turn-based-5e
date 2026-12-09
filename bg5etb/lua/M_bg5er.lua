-- Turn-Based 5e: rules data.
--
-- Monster numbers follow the System Reference Document 5.2.1 (2024 rules),
-- (c) Wizards of the Coast LLC, licensed under CC-BY-4.0:
-- https://creativecommons.org/licenses/by/4.0/legalcode
-- Numbers checked on 2026-12-08 against the 2024 SRD monster data of the
-- 5e-bits/5e-database project (AC, hit points, walking speed, first melee
-- attack). `attacks` is the number of attacks from Multiattack.
--
-- Entries are matched against the creature's in-game name (lower case,
-- plain substring). `srd` names the SRD stat block an entry stands for;
-- creatures with no SRD equivalent say so in `note`.

BG5E = BG5E or {}
BG5E.rules = BG5E.rules or {}

-- Replace engine numbers by the table for creatures it knows.
BG5E.rules.useMonsterTable = true
-- Lower a known monster's current hit points to the 5e value when a fight
-- starts (never raises them). Experimental.
BG5E.rules.useMonsterHp = true

-- ac, hp, speed (ft), attack bonus, damage dice count/size/bonus, ranged
local function M(srd, ac, hp, speed, hit, count, dice, bonus, extra)
    local entry = { srd = srd, ac = ac, hp = hp, speed = speed, hit = hit,
        count = count, dice = dice, bonus = bonus }
    for key, value in pairs(extra or {}) do entry[key] = value end
    return entry
end

-- Order matters: the first pattern found in the name wins.
BG5E.rules.monsters = {
    { "dread wolf",    M("Dire Wolf",        14, 22, 50, 5, 1, 10, 3) },
    { "dire wolf",     M("Dire Wolf",        14, 22, 50, 5, 1, 10, 3) },
    { "worg",          M("Worg",             13, 26, 50, 5, 1,  8, 3) },
    { "winter wolf",   M("Winter Wolf",      13, 75, 50, 6, 2,  6, 4) },
    { "vampiric wolf", M("Dire Wolf",        14, 22, 50, 5, 1, 10, 3, { note = "no SRD block; Dire Wolf used" }) },
    { "wolf",          M("Wolf",             12, 11, 40, 4, 1,  6, 2) },
    { "war dog",       M("Mastiff",          12,  5, 40, 3, 1,  6, 1) },
    { "wild dog",      M("Jackal",           12,  3, 40, 1, 1,  4, -1) },
    { "kobold commando", M("Kobold Warrior", 14,  7, 30, 4, 1,  4, 2, { ranged = true }) },
    { "kobold",        M("Kobold Warrior",   14,  7, 30, 4, 1,  4, 2) },
    { "hobgoblin elite", M("Hobgoblin Captain", 17, 58, 30, 4, 2, 6, 2, { attacks = 2 }) },
    { "hobgoblin",     M("Hobgoblin Warrior", 18, 11, 30, 3, 2, 10, 1) },
    { "goblin",        M("Goblin Warrior",   15, 10, 30, 4, 1,  6, 2) },
    { "xvart",         M("Goblin Minion",    12,  7, 30, 4, 1,  4, 2, { note = "no SRD block; Goblin Minion used" }) },
    { "tasloi",        M("Goblin Warrior",   15, 10, 30, 4, 1,  6, 2, { note = "no SRD block; Goblin Warrior used" }) },
    { "gibberling",    M("Goblin Minion",    12,  7, 30, 4, 1,  4, 2, { note = "no SRD block; Goblin Minion used" }) },
    { "gnoll",         M("Gnoll Warrior",    15, 27, 30, 4, 1,  6, 2) },
    { "half-ogre",     M("Ogre",             11, 68, 40, 6, 2,  8, 4, { note = "no SRD block; Ogre used" }) },
    { "ogrillon",      M("Bugbear Warrior",  14, 33, 30, 4, 2,  8, 2, { note = "no SRD block; Bugbear Warrior used" }) },
    { "ogre mage",     M("Oni",              17, 119, 30, 7, 1, 12, 4, { attacks = 2 }) },
    { "ogre",          M("Ogre",             11, 68, 40, 6, 2,  8, 4) },
    { "bandit",        M("Bandit",           12, 11, 30, 3, 1,  6, 1) },
    { "skeleton",      M("Skeleton",         14, 13, 30, 5, 1,  6, 3) },
    { "zombie",        M("Zombie",            8, 15, 20, 3, 1,  8, 1) },
    { "ghoul",         M("Ghoul",            12, 22, 30, 4, 1,  6, 2, { attacks = 2 }) },
    { "ghast",         M("Ghast",            13, 36, 30, 5, 1,  8, 3) },
    { "giant spider",  M("Giant Spider",     14, 26, 30, 5, 1,  8, 3) },
    { "huge spider",   M("Giant Wolf Spider", 13, 11, 40, 5, 1, 4, 3) },
    { "black bear",    M("Black Bear",       11, 19, 30, 4, 1,  6, 2, { attacks = 2 }) },
    { "brown bear",    M("Brown Bear",       11, 22, 40, 5, 1,  8, 3, { attacks = 2 }) },
    { "cave bear",     M("Polar Bear",       12, 42, 40, 7, 1,  8, 5, { attacks = 2 }) },
    { "bear",          M("Brown Bear",       11, 22, 40, 5, 1,  8, 3, { attacks = 2 }) },
}

function BG5E.rules.monsterFor(name)
    if not BG5E.rules.useMonsterTable or type(name) ~= "string" then return nil end
    local lower = string.lower(name)
    for _, row in ipairs(BG5E.rules.monsters) do
        if string.find(lower, row[1], 1, true) then return row[2] end
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- Character numbers, 5e style (no THAC0, no descending armour class).
-- Engine stat ids: 1 max HP, 2 armour class (descending), 34 level,
-- 36 Str, 38 Int, 39 Wis, 40 Dex, 41 Con, 42 Cha.
-- ---------------------------------------------------------------------------

local ABILITY_STAT = { str = 36, int = 38, wis = 39, dex = 40, con = 41, cha = 42 }
BG5E.rules.abilityOrder = { "str", "dex", "con", "int", "wis", "cha" }

-- Engine class id -> 5e class name, saving throw proficiencies, and whether
-- the class gains Extra Attack at level 5. Multiclass ids use their first
-- class for now.
-- 5e class: name, saving throw proficiencies, Extra Attack at level 5,
-- spellcasting ability.
local FIVE = {
    Wizard   = { saves = { "int", "wis" }, casting = "int" },
    Fighter  = { saves = { "str", "con" }, extra = true },
    Cleric   = { saves = { "wis", "cha" }, casting = "wis" },
    Rogue    = { saves = { "dex", "int" } },
    Bard     = { saves = { "dex", "cha" }, casting = "cha" },
    Paladin  = { saves = { "wis", "cha" }, extra = true, casting = "cha" },
    Druid    = { saves = { "int", "wis" }, casting = "wis" },
    Ranger   = { saves = { "str", "dex" }, extra = true, casting = "wis" },
    Sorcerer = { saves = { "con", "cha" }, casting = "cha" },
    Monk     = { saves = { "str", "dex" }, extra = true },
}

-- Engine class id -> 5e classes, in the order of the engine's level stats
-- (34, 68, 69). A multiclass character keeps all its classes; saving throw
-- proficiencies come from the first, as in 5e multiclassing.
local CLASSES = {
    [1]  = { "Wizard" },   [2]  = { "Fighter" }, [3]  = { "Cleric" },
    [4]  = { "Rogue" },    [5]  = { "Bard" },    [6]  = { "Paladin" },
    [7]  = { "Fighter", "Wizard" },
    [8]  = { "Fighter", "Cleric" },
    [9]  = { "Fighter", "Rogue" },
    [10] = { "Fighter", "Wizard", "Rogue" },
    [11] = { "Druid" },    [12] = { "Ranger" },
    [13] = { "Wizard", "Rogue" },
    [14] = { "Cleric", "Wizard" },
    [15] = { "Cleric", "Rogue" },
    [16] = { "Fighter", "Druid" },
    [17] = { "Fighter", "Wizard", "Cleric" },
    [18] = { "Cleric", "Ranger" },
    [19] = { "Sorcerer" }, [20] = { "Monk" },
    [21] = { "Druid" }, -- shaman
}
local LEVEL_STATS = { 34, 68, 69 }

function BG5E.rules.modifier(score)
    if type(score) ~= "number" or score <= 0 then score = 10 end
    return math.floor((score - 10) / 2)
end

function BG5E.rules.proficiency(level)
    level = math.max(1, math.min(20, level or 1))
    return 2 + math.floor((level - 1) / 4)
end

local function stat(sprite, id, default)
    local ok, value = pcall(EEex_Sprite_GetStat, sprite, id)
    if ok and type(value) == "number" then return value end
    return default
end

-- Everything the combat code and the character screen need for one creature.
function BG5E.rules.character(sprite)
    local sheet = { abilities = {}, mods = {}, saves = {}, saveProficient = {} }
    local okC, classId = pcall(function() return sprite.m_typeAI.m_Class end)
    local names = CLASSES[okC and classId or 0] or {}
    sheet.classId = okC and classId or -1
    sheet.classes, sheet.rawLevels = {}, {}
    sheet.level = 1
    for index, name in ipairs(names) do
        local level = math.max(1, stat(sprite, LEVEL_STATS[index], 1))
        table.insert(sheet.classes, { name = name, level = level })
        -- Character level for the proficiency bonus: the highest class level
        -- (2e multiclass levels are not added up; a placeholder until Max
        -- decides how multiclass characters convert).
        if level > sheet.level then sheet.level = level end
    end
    for _, id in ipairs(LEVEL_STATS) do table.insert(sheet.rawLevels, tostring(stat(sprite, id, "?"))) end
    if #names == 0 then sheet.level = math.max(1, stat(sprite, 34, 1)) end
    local parts = {}
    for _, class in ipairs(sheet.classes) do table.insert(parts, class.name .. " " .. class.level) end
    sheet.class = #parts > 0 and table.concat(parts, " / ") or "Creature"
    local first = FIVE[names[1] or ""]
    sheet.proficiency = BG5E.rules.proficiency(sheet.level)
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        local score = stat(sprite, ABILITY_STAT[key], 10)
        if score <= 0 then score = 10 end
        sheet.abilities[key] = score
        sheet.mods[key] = BG5E.rules.modifier(score)
        sheet.saves[key] = sheet.mods[key]
    end
    for _, key in ipairs(first and first.saves or {}) do
        sheet.saveProficient[key] = true
        sheet.saves[key] = sheet.saves[key] + sheet.proficiency
    end
    -- Armour class: the engine's descending value turned around (10 stays 10,
    -- plate mail's 3 becomes 17). Includes whatever the gear and Dexterity add.
    sheet.armorClass = 20 - stat(sprite, 2, 10)
    sheet.maxHp = stat(sprite, 1, 0)
    local okH, hp = pcall(function() return sprite.m_baseStats.m_hitPoints end)
    sheet.hp = okH and hp or 0
    sheet.attacks = 1
    for _, class in ipairs(sheet.classes) do
        local five = FIVE[class.name]
        if five.extra and class.level >= 5 then
            local attacks = 2
            if class.name == "Fighter" and class.level >= 11 then attacks = 3 end
            if class.name == "Fighter" and class.level >= 20 then attacks = 4 end
            if attacks > sheet.attacks then sheet.attacks = attacks end
        end
        if five.casting and not sheet.castingAbility then
            sheet.castingAbility = five.casting
            sheet.spellDc = 8 + sheet.proficiency + sheet.mods[five.casting]
            sheet.spellAttack = sheet.proficiency + sheet.mods[five.casting]
        end
    end
    sheet.meleeAttack = sheet.proficiency + sheet.mods.str
    sheet.rangedAttack = sheet.proficiency + sheet.mods.dex
    sheet.initiative = sheet.mods.dex
    return sheet
end

-- One line per fact, for the message window and the test log.
function BG5E.rules.describe(sprite, name)
    local s = BG5E.rules.character(sprite)
    local abilities, saves = {}, {}
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        table.insert(abilities, string.format("%s %d (%+d)", string.upper(key), s.abilities[key], s.mods[key]))
        table.insert(saves, string.format("%s %+d%s", string.upper(key), s.saves[key], s.saveProficient[key] and "*" or ""))
    end
    return {
        string.format("%s: %s (class id %d, engine level stats %s), character level %d, proficiency bonus +%d, AC %d, hit points %d/%d, initiative %+d",
            name or "?", s.class, s.classId, table.concat(s.rawLevels, "/"), s.level, s.proficiency, s.armorClass, s.hp, s.maxHp, s.initiative),
        "  " .. table.concat(abilities, ", "),
        "  Saving throws (* = proficient): " .. table.concat(saves, ", "),
        string.format("  Attack: melee %+d, ranged %+d, attacks per Attack action %d%s",
            s.meleeAttack, s.rangedAttack, s.attacks,
            s.spellDc and string.format("; spell save DC %d, spell attack %+d (%s)", s.spellDc, s.spellAttack, string.upper(s.castingAbility)) or ""),
    }
end

-- A saving throw: returns success, the d20 roll and the total.
function BG5E.rules.savingThrow(sprite, ability, dc)
    local s = BG5E.rules.character(sprite)
    local roll = math.random(1, 20)
    local total = roll + (s.saves[ability] or 0)
    return total >= dc, roll, total
end

-- Console command: BG5E.sheet() shows the 5e numbers of the selected character.
function BG5E.sheet()
    local sprite = EEex_Sprite_GetSelected and EEex_Sprite_GetSelected()
    if not sprite then
        Infinity_DisplayString("[BG5e] Select one character first.")
        return
    end
    local okN, name = pcall(EEex_Sprite_GetName, sprite)
    for _, line in ipairs(BG5E.rules.describe(sprite, okN and name or "?")) do
        Infinity_DisplayString("[BG5e] " .. line)
    end
end
