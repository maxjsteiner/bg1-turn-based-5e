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
-- Give known monsters their 5e experience value. Experimental.
BG5E.rules.useMonsterXp = true

-- ac, hp, speed (ft), attack bonus, damage dice count/size/bonus, ranged;
-- large = a Large creature in 5e (takes up 10 ft, so its centre stands further off)
local function M(srd, ac, hp, speed, hit, count, dice, bonus, extra)
    local entry = { srd = srd, ac = ac, hp = hp, speed = speed, hit = hit,
        count = count, dice = dice, bonus = bonus }
    for key, value in pairs(extra or {}) do entry[key] = value end
    return entry
end

-- BG1's ordinary creatures by their exact name (lower case), each with the
-- SRD 5.2.1 stat block that stands in for it (Max, 2026-12-09; named and
-- special enemies come later and keep the game's own numbers until then).
-- Generated from the SRD monster data: armour class, hit points, speed, the
-- first weapon attack, the number of attacks of its Multiattack. Special
-- traits (poison, paralysis, breath, spells, regeneration) are not in yet.
-- Where the SRD has no such creature the nearest one is used (see note).
BG5E.rules.monsters = {
    ["kobold"] = M("Kobold Warrior", 14, 7, 30, 4, 1, 4, 2, { damageType = "piercing" }),
    ["kobold commando"] = M("Kobold Warrior", 14, 7, 30, 4, 1, 4, 2, { ranged = true, damageType = "piercing" }),
    ["skeleton"] = M("Skeleton", 14, 13, 30, 5, 1, 6, 3, { damageType = "piercing" }),
    ["skeleton warrior"] = M("Wight", 14, 82, 30, 4, 1, 8, 2, { attacks = 2, damageType = "slashing", note = "no SRD block; Wight used" }),
    ["hobgoblin"] = M("Hobgoblin Warrior", 18, 11, 30, 3, 2, 10, 1, { damageType = "slashing" }),
    ["hobgoblin elite"] = M("Hobgoblin Captain", 17, 58, 30, 4, 2, 6, 2, { attacks = 2, damageType = "slashing" }),
    ["xvart"] = M("Goblin Minion", 12, 7, 30, 4, 1, 4, 2, { damageType = "piercing", note = "no SRD block; Goblin Minion used" }),
    ["tasloi"] = M("Goblin Warrior", 15, 10, 30, 4, 1, 6, 2, { damageType = "slashing", note = "no SRD block; Goblin Warrior used" }),
    ["gibberling"] = M("Goblin Minion", 12, 7, 30, 4, 1, 4, 2, { damageType = "piercing", note = "no SRD block; Goblin Minion used" }),
    ["diseased gibberling"] = M("Goblin Minion", 12, 7, 30, 4, 1, 4, 2, { damageType = "piercing", note = "no SRD block; Goblin Minion used" }),
    ["goblin"] = M("Goblin Warrior", 15, 10, 30, 4, 1, 6, 2, { damageType = "slashing" }),
    ["flaming fist enforcer"] = M("Warrior Veteran", 17, 65, 30, 5, 2, 6, 3, { attacks = 2, damageType = "slashing" }),
    ["flaming fist mercenary"] = M("Warrior Infantry", 13, 9, 30, 3, 1, 6, 1, { damageType = "piercing" }),
    ["flaming fist scout"] = M("Scout", 13, 16, 30, 4, 1, 8, 2, { attacks = 2, ranged = true, damageType = "piercing" }),
    ["guard"] = M("Guard", 16, 11, 30, 3, 1, 6, 1, { damageType = "piercing" }),
    ["watcher"] = M("Guard", 16, 11, 30, 3, 1, 6, 1, { damageType = "piercing" }),
    ["phoenix guard"] = M("Guard", 16, 11, 30, 3, 1, 6, 1, { damageType = "piercing" }),
    ["amnian soldier"] = M("Warrior Infantry", 13, 9, 30, 3, 1, 6, 1, { damageType = "piercing" }),
    ["ghast"] = M("Ghast", 13, 36, 30, 5, 1, 8, 3, { damageType = "piercing" }),
    ["greater ghoul"] = M("Ghast", 13, 36, 30, 5, 1, 8, 3, { damageType = "piercing", note = "no SRD block; Ghast used" }),
    ["ghoul"] = M("Ghoul", 12, 22, 30, 4, 1, 6, 2, { attacks = 2, damageType = "piercing" }),
    ["gnoll"] = M("Gnoll Warrior", 15, 27, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["gnoll slasher"] = M("Gnoll Warrior", 15, 27, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["gnoll elite"] = M("Gnoll Warrior", 15, 27, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["gnoll veteran"] = M("Gnoll Warrior", 15, 27, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["flind"] = M("Bugbear Warrior", 14, 33, 30, 4, 3, 4, 2, { damageType = "bludgeoning", note = "no SRD block; Bugbear Warrior used" }),
    ["gnoll chieftain"] = M("Bugbear Warrior", 14, 33, 30, 4, 3, 4, 2, { damageType = "bludgeoning", note = "no SRD block; Bugbear Warrior used" }),
    ["wolf"] = M("Wolf", 12, 11, 40, 4, 1, 6, 2, { damageType = "piercing" }),
    ["dread wolf"] = M("Dire Wolf", 14, 22, 50, 5, 1, 10, 3, { large = true, damageType = "piercing" }),
    ["dire wolf"] = M("Dire Wolf", 14, 22, 50, 5, 1, 10, 3, { large = true, damageType = "piercing" }),
    ["worg"] = M("Worg", 13, 26, 50, 5, 1, 8, 3, { large = true, damageType = "piercing" }),
    ["winter wolf"] = M("Winter Wolf", 13, 75, 50, 6, 2, 6, 4, { large = true, damageType = "piercing" }),
    ["vampiric wolf"] = M("Dire Wolf", 14, 22, 50, 5, 1, 10, 3, { large = true, damageType = "piercing", note = "no SRD block; Dire Wolf used" }),
    ["zombie"] = M("Zombie", 8, 15, 20, 3, 1, 8, 1, { damageType = "bludgeoning" }),
    ["huge spider"] = M("Giant Wolf Spider", 13, 11, 40, 5, 1, 4, 3, { damageType = "piercing" }),
    ["giant spider"] = M("Giant Spider", 14, 26, 30, 5, 1, 8, 3, { large = true, damageType = "piercing" }),
    ["phase spider"] = M("Phase Spider", 14, 45, 30, 5, 1, 10, 3, { attacks = 2, large = true, damageType = "piercing" }),
    ["sword spider"] = M("Phase Spider", 14, 45, 30, 5, 1, 10, 3, { attacks = 2, large = true, damageType = "piercing", note = "no SRD block; Phase Spider used" }),
    ["wraith spider"] = M("Giant Spider", 14, 26, 30, 5, 1, 8, 3, { large = true, damageType = "piercing", note = "no SRD block; Giant Spider used" }),
    ["wild dog"] = M("Jackal", 12, 3, 40, 1, 1, 4, -1, { damageType = "piercing" }),
    ["war dog"] = M("Mastiff", 12, 5, 40, 3, 1, 6, 1, { damageType = "piercing" }),
    ["blink dog"] = M("Blink Dog", 13, 22, 40, 5, 1, 4, 3, { damageType = "piercing" }),
    ["cave bear"] = M("Polar Bear", 12, 42, 40, 7, 1, 8, 5, { attacks = 2, large = true, damageType = "slashing", note = "no SRD block; Polar Bear used" }),
    ["polar bear"] = M("Polar Bear", 12, 42, 40, 7, 1, 8, 5, { attacks = 2, large = true, damageType = "slashing" }),
    ["black bear"] = M("Black Bear", 11, 19, 30, 4, 1, 6, 2, { attacks = 2, damageType = "slashing" }),
    ["brown bear"] = M("Brown Bear", 11, 22, 40, 5, 1, 8, 3, { large = true, damageType = "piercing" }),
    ["bandit"] = M("Bandit", 12, 11, 30, 3, 1, 6, 1, { damageType = "slashing" }),
    ["blacktalon elite"] = M("Tough", 12, 32, 30, 4, 1, 6, 2, { damageType = "bludgeoning" }),
    ["thug"] = M("Tough", 12, 32, 30, 4, 1, 6, 2, { damageType = "bludgeoning" }),
    ["ogrillon"] = M("Bugbear Warrior", 14, 33, 30, 4, 3, 4, 2, { damageType = "bludgeoning", note = "no SRD block; Bugbear Warrior used" }),
    ["half ogre"] = M("Ogre", 11, 68, 40, 6, 2, 8, 4, { large = true, damageType = "bludgeoning", note = "no SRD block; Ogre used" }),
    ["half-ogre"] = M("Ogre", 11, 68, 40, 6, 2, 8, 4, { large = true, damageType = "bludgeoning", note = "no SRD block; Ogre used" }),
    ["ogre"] = M("Ogre", 11, 68, 40, 6, 2, 8, 4, { large = true, damageType = "bludgeoning" }),
    ["ogre berserker"] = M("Ogre", 11, 68, 40, 6, 2, 8, 4, { large = true, damageType = "bludgeoning" }),
    ["ogre mage"] = M("Oni", 17, 119, 30, 7, 1, 12, 4, { attacks = 2, large = true, damageType = "slashing" }),
    ["ankheg"] = M("Ankheg", 14, 45, 30, 5, 2, 6, 3, { large = true, damageType = "slashing" }),
    ["rabid chicken"] = M("Rat", 10, 1, 20, 2, 1, 1, 0, { damageType = "piercing", note = "no SRD block; Rat used" }),
    ["rat"] = M("Rat", 10, 1, 20, 2, 1, 1, 0, { damageType = "piercing" }),
    ["wolfwere"] = M("Werewolf, Hybrid Form", 15, 71, 30, 5, 2, 8, 3, { attacks = 2, large = true, damageType = "piercing", note = "no SRD block; Werewolf, Hybrid Form used" }),
    ["werewolf"] = M("Werewolf, Hybrid Form", 15, 71, 30, 5, 2, 8, 3, { attacks = 2, large = true, damageType = "piercing" }),
    ["ettercap"] = M("Ettercap", 13, 44, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["carrion crawler"] = M("Grick", 14, 54, 30, 4, 2, 6, 2, { damageType = "piercing", note = "no SRD block; Grick used" }),
    ["crypt crawler"] = M("Grick", 14, 54, 30, 4, 2, 6, 2, { damageType = "piercing", note = "no SRD block; Grick used" }),
    ["mustard jelly"] = M("Ochre Jelly", 8, 52, 20, 4, 3, 6, 2, { large = true, damageType = "acid", note = "no SRD block; Ochre Jelly used" }),
    ["fission slime"] = M("Ochre Jelly", 8, 52, 20, 4, 3, 6, 2, { large = true, damageType = "acid", note = "no SRD block; Ochre Jelly used" }),
    ["ochre jelly"] = M("Ochre Jelly", 8, 52, 20, 4, 3, 6, 2, { large = true, damageType = "acid" }),
    ["green slime"] = M("Gray Ooze", 9, 22, 10, 3, 2, 8, 1, { damageType = "acid", note = "no SRD block; Gray Ooze used" }),
    ["gray ooze"] = M("Gray Ooze", 9, 22, 10, 3, 2, 8, 1, { damageType = "acid" }),
    ["baby wyvern"] = M("Giant Vulture", 10, 25, 10, 4, 2, 6, 2, { large = true, damageType = "piercing", note = "no SRD block; Giant Vulture used" }),
    ["wyvern"] = M("Wyvern", 14, 127, 30, 7, 2, 8, 4, { large = true, damageType = "piercing" }),
    ["greater wyvern"] = M("Wyvern", 14, 127, 30, 7, 2, 8, 4, { large = true, damageType = "piercing" }),
    ["doppelganger"] = M("Doppelganger", 14, 52, 30, 6, 2, 6, 4, { attacks = 2, damageType = "bludgeoning" }),
    ["greater doppelganger"] = M("Doppelganger", 14, 52, 30, 6, 2, 6, 4, { attacks = 2, damageType = "bludgeoning" }),
    ["invisible stalker"] = M("Invisible Stalker", 14, 97, 50, 7, 2, 6, 4, { attacks = 3, large = true, damageType = "force" }),
    ["lesser basilisk"] = M("Basilisk", 15, 52, 20, 5, 2, 6, 3, { damageType = "piercing" }),
    ["greater basilisk"] = M("Basilisk", 15, 52, 20, 5, 2, 6, 3, { damageType = "piercing" }),
    ["sirine"] = M("Green Hag", 17, 82, 30, 6, 1, 8, 4, { attacks = 2, damageType = "slashing", note = "no SRD block; Green Hag used" }),
    ["hamadryad"] = M("Dryad", 16, 22, 30, 6, 1, 8, 4, { damageType = "slashing" }),
    ["flesh golem"] = M("Flesh Golem", 9, 127, 30, 7, 2, 8, 4, { attacks = 2, damageType = "bludgeoning" }),
    ["doom guard"] = M("Knight", 18, 52, 30, 5, 2, 6, 3, { attacks = 2, damageType = "slashing", note = "no SRD block; Knight used" }),
    ["battle horror"] = M("Knight", 18, 52, 30, 5, 2, 6, 3, { attacks = 2, damageType = "slashing", note = "no SRD block; Knight used" }),
    ["helmed horror"] = M("Knight", 18, 52, 30, 5, 2, 6, 3, { attacks = 2, damageType = "slashing", note = "no SRD block; Knight used" }),
    ["dark moon monk"] = M("Tough", 12, 32, 30, 4, 1, 6, 2, { damageType = "bludgeoning", note = "no SRD block; Tough used" }),
    ["cult guard"] = M("Warrior Veteran", 17, 65, 30, 5, 2, 6, 3, { attacks = 2, damageType = "slashing" }),
    ["cult archer"] = M("Scout", 13, 16, 30, 4, 1, 8, 2, { attacks = 2, ranged = true, damageType = "piercing" }),
    ["cult assassin"] = M("Spy", 12, 27, 30, 4, 1, 6, 2, { damageType = "piercing" }),
    ["priestess of umberlee"] = M("Priest Acolyte", 13, 11, 30, 4, 1, 6, 2, { damageType = "bludgeoning" }),
}

function BG5E.rules.monsterFor(name)
    if not BG5E.rules.useMonsterTable or type(name) ~= "string" then return nil end
    local lower = string.gsub(string.gsub(string.lower(name), "^%s+", ""), "%s+$", "")
    return BG5E.rules.monsters[lower]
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
-- Challenge rating and experience points of the SRD stat blocks used above
-- (same source and licence as the table).
BG5E.rules.challenge = {
    ["Ankheg"] = { cr = 2, xp = 450 },
    ["Bandit"] = { cr = 0.125, xp = 25 },
    ["Basilisk"] = { cr = 3, xp = 700 },
    ["Black Bear"] = { cr = 0.5, xp = 100 },
    ["Blink Dog"] = { cr = 0.25, xp = 50 },
    ["Brown Bear"] = { cr = 1, xp = 200 },
    ["Bugbear Warrior"] = { cr = 1, xp = 200 },
    ["Dire Wolf"] = { cr = 1, xp = 200 },
    ["Doppelganger"] = { cr = 3, xp = 700 },
    ["Dryad"] = { cr = 1, xp = 200 },
    ["Ettercap"] = { cr = 2, xp = 450 },
    ["Flesh Golem"] = { cr = 5, xp = 1800 },
    ["Ghast"] = { cr = 2, xp = 450 },
    ["Ghoul"] = { cr = 1, xp = 200 },
    ["Giant Spider"] = { cr = 1, xp = 200 },
    ["Giant Vulture"] = { cr = 1, xp = 200 },
    ["Giant Wolf Spider"] = { cr = 0.25, xp = 50 },
    ["Gnoll Warrior"] = { cr = 0.5, xp = 100 },
    ["Goblin Minion"] = { cr = 0.125, xp = 25 },
    ["Goblin Warrior"] = { cr = 0.25, xp = 50 },
    ["Gray Ooze"] = { cr = 0.5, xp = 100 },
    ["Green Hag"] = { cr = 3, xp = 700 },
    ["Grick"] = { cr = 2, xp = 450 },
    ["Guard"] = { cr = 0.125, xp = 25 },
    ["Hobgoblin Captain"] = { cr = 3, xp = 700 },
    ["Hobgoblin Warrior"] = { cr = 0.5, xp = 100 },
    ["Invisible Stalker"] = { cr = 6, xp = 2300 },
    ["Jackal"] = { cr = 0, xp = 10 },
    ["Knight"] = { cr = 3, xp = 700 },
    ["Kobold Warrior"] = { cr = 0.125, xp = 25 },
    ["Mastiff"] = { cr = 0.125, xp = 25 },
    ["Ochre Jelly"] = { cr = 2, xp = 450 },
    ["Ogre"] = { cr = 2, xp = 450 },
    ["Oni"] = { cr = 7, xp = 2900 },
    ["Phase Spider"] = { cr = 3, xp = 700 },
    ["Polar Bear"] = { cr = 2, xp = 450 },
    ["Priest Acolyte"] = { cr = 0.25, xp = 50 },
    ["Rat"] = { cr = 0, xp = 10 },
    ["Scout"] = { cr = 0.5, xp = 100 },
    ["Skeleton"] = { cr = 0.25, xp = 50 },
    ["Spy"] = { cr = 1, xp = 200 },
    ["Tough"] = { cr = 0.5, xp = 100 },
    ["Warrior Infantry"] = { cr = 0.125, xp = 25 },
    ["Warrior Veteran"] = { cr = 3, xp = 700 },
    ["Werewolf, Hybrid Form"] = { cr = 3, xp = 700 },
    ["Wight"] = { cr = 3, xp = 700 },
    ["Winter Wolf"] = { cr = 3, xp = 700 },
    ["Wolf"] = { cr = 0.25, xp = 50 },
    ["Worg"] = { cr = 0.5, xp = 100 },
    ["Wyvern"] = { cr = 6, xp = 2300 },
    ["Zombie"] = { cr = 0.25, xp = 50 },
}

-- Experience: the party keeps its engine experience points, read on the 5e
-- scale as engine XP x xpFactor (0.3, chosen by Max 2026-12-08, puts the cap of 161,000 at
-- 5e level 9). A monster's reward is its 5e XP
-- divided by the same factor, so a kill is worth its 5e value on that scale.
BG5E.rules.xpFactor = 0.3
BG5E.rules.levelFromXp = true
local XP_LEVELS = { 0, 300, 900, 2700, 6500, 14000, 23000, 34000, 48000, 64000,
    85000, 100000, 120000, 140000, 165000, 195000, 225000, 265000, 305000, 355000 }
function BG5E.rules.levelForXp(xp5e)
    local level = 1
    for index, need in ipairs(XP_LEVELS) do
        if xp5e >= need then level = index end
    end
    return level
end
function BG5E.rules.xpForNextLevel(level)
    return XP_LEVELS[level + 1]
end

-- Hit dice per class (SRD 5.2.1).
local HIT_DIE = { Wizard = 6, Sorcerer = 6, Rogue = 8, Bard = 8, Cleric = 8, Druid = 8,
    Monk = 8, Fighter = 10, Paladin = 10, Ranger = 10 }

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

-- Armour class the 5e way, from what the creature wears. The installer wrote
-- BG5E.itemData (see bg5etb.tp2): for each item its category, enchantment,
-- the 2e armour class it sets and the bonus it adds.
--   body armour: 2e base 8 leather 11 + Dex, 7 studded leather 12 + Dex,
--     6 hide 12 + Dex (max 2), 5 chain mail 16, 4 splint 17, 3 or better plate 18
--   magic armour and shields add their enchantment (at most +3)
--   shield +2; rings, cloaks and the like add their bonus (at most +3 in all)
--   bracers that set an armour class count as Bracers of Defense: +2 when no
--     body armour and no shield is worn
-- Returns the armour class and a short breakdown, or nil if nothing could be read.
local WORN_SLOTS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }

-- Attunement (Max 2026-12-08: use the 5e limit of three). MY RULE for which
-- BG1 items need it, to be reviewed: every magic item worn in a slot other
-- than armour, shield and weapon that the mod gives a benefit for (rings,
-- cloaks, amulets, belts, boots, bracers, helmets with an armour class
-- bonus, a save bonus, a resistance or one of the listed extras). Weapons,
-- armour and shields never need it. A character gets the benefit of the
-- first three such items in slot order; the rest count as not attuned and
-- give nothing until another one is taken off. There is no screen for
-- choosing yet.
BG5E.rules.attunementLimit = 3
local wornExtraFor -- set further down, once the table exists
local function needsAttunement(name)
    name = string.upper(name)
    local d = type(BG5E.itemData) == "table" and BG5E.itemData[name] or nil
    if d and (d.type == 2 or d.type == 12 or d.type == 5 or d.type == 14 or d.type == 31
        or (d.type >= 15 and d.type <= 30)) then return false end
    if d and (d.bonus > 0 or d.base >= 0) then return true end
    if type(BG5E.itemFxData) == "table" and BG5E.itemFxData[name] then return true end
    if wornExtraFor and wornExtraFor(name) then return true end
    return false
end
-- Returns a set of slots whose item is over the limit, the names of the
-- attuned items and the names of those over the limit.
function BG5E.rules.attunement(sprite)
    local over, attuned, left = {}, {}, {}
    local limit = BG5E.rules.attunementLimit
    if not limit or limit <= 0 then return over, attuned, left end
    for _, slot in ipairs(WORN_SLOTS) do
        local ok, name = pcall(function() return sprite.m_equipment.m_items:get(slot).cResRef:get() end)
        if ok and type(name) == "string" and name ~= "" and needsAttunement(name) then
            if #attuned < limit then table.insert(attuned, string.upper(name))
            else
                over[slot] = true
                table.insert(left, string.upper(name))
            end
        end
    end
    return over, attuned, left
end
function BG5E.rules.armorClass(sprite, dexMod)
    if type(BG5E.itemData) ~= "table" then return nil end
    local worn, readAny = {}, false
    local over = BG5E.rules.attunement(sprite)
    for _, slot in ipairs(WORN_SLOTS) do
        local ok, name = pcall(function() return sprite.m_equipment.m_items:get(slot).cResRef:get() end)
        if ok and type(name) == "string" and name ~= "" then
            readAny = true
            local data = BG5E.itemData[string.upper(name)]
            if data and not over[slot] then table.insert(worn, { slot = slot, name = name, data = data }) end
        end
    end
    if not readAny then return nil end

    local base, dexCap, armourName, armourEnch = 10, nil, "no armour", 0
    local shield, shieldEnch, extras, bracers = 0, 0, 0, false
    for _, item in ipairs(worn) do
        local d = item.data
        local prefix = string.upper(string.sub(item.name, 1, 4))
        if d.type == 2 and prefix == "CLCK" then
            -- A robe: no armour. One that sets an armour class works like
            -- Mage Armor (a robe setting 5 in the old rules gives 15 + Dex).
            if d.base >= 0 and d.base < 10 then
                -- Capped at Mage Armor's 13, so a robe never beats real armour.
                base, dexCap, armourName = math.min(13, 10 + (10 - d.base)), nil, "robe"
            else
                armourName = "robe"
            end
        elseif d.type == 2 and prefix == "LEAT" and d.base >= 0 then
            -- Leather family is always light armour, whatever value it sets.
            local ench = math.max(0, math.min(3, d.ench))
            if d.base + ench >= 8 then
                base, dexCap, armourName, armourEnch = 11, nil, "leather", ench
            else
                base, dexCap, armourName = 12, nil, "studded leather"
                armourEnch = math.max(ench, math.min(3, 7 - d.base))
            end
        elseif d.type == 2 and d.base >= 0 then
            local ench = math.max(0, math.min(3, d.ench))
            local natural = d.base + ench -- the 2e value of the non-magical armour
            armourEnch = ench
            if natural >= 8 then base, dexCap, armourName = 11, nil, "leather"
            elseif natural == 7 then base, dexCap, armourName = 12, nil, "studded leather"
            elseif natural == 6 then base, dexCap, armourName = 12, 2, "hide"
            elseif natural == 5 then base, dexCap, armourName = 16, 0, "chain mail"
            elseif natural == 4 then base, dexCap, armourName = 17, 0, "splint"
            else base, dexCap, armourName = 18, 0, "plate" end
        elseif d.type == 12 then
            shield, shieldEnch = 2, math.max(0, math.min(3, d.ench))
        elseif d.base >= 0 then
            bracers = true
        end
        if d.type ~= 2 and d.type ~= 12 and d.bonus > 0 then extras = extras + d.bonus end
    end
    if extras > 3 then extras = 3 end
    local dex = dexMod or 0
    if dexCap and dex > dexCap then dex = dexCap end
    local bracerBonus = (bracers and armourName == "no armour" and shield == 0) and 2 or 0
    local total = base + armourEnch + dex + shield + shieldEnch + extras + bracerBonus
    local parts = { armourName .. " " .. base }
    if armourEnch > 0 then table.insert(parts, "magic +" .. armourEnch) end
    if dex ~= 0 then table.insert(parts, string.format("Dex %+d", dex)) end
    if shield > 0 then table.insert(parts, "shield +" .. (shield + shieldEnch)) end
    if bracerBonus > 0 then table.insert(parts, "bracers +2") end
    if extras > 0 then table.insert(parts, "other items +" .. extras) end
    return total, table.concat(parts, ", ")
end

-- Weapons the 5e way, by the engine's item category: damage dice and whether
-- the weapon is finesse (better of Strength and Dexterity). Categories that
-- cover several 5e weapons use the commonest one (bows = longbow, large
-- swords = longsword); a first pass. Ammunition takes its launcher's dice.
local WEAPON_5E = {
    [16] = { "dagger", 1, 4, finesse = true },
    [17] = { "mace", 1, 6 },
    [18] = { "sling", 1, 4, ranged = true },
    [19] = { "shortsword", 1, 6, finesse = true },
    [20] = { "longsword", 1, 8 },
    [21] = { "warhammer", 1, 8 },
    [22] = { "morningstar", 1, 8 },
    [23] = { "flail", 1, 8 },
    [24] = { "dart", 1, 4, finesse = true, ranged = true },
    [25] = { "battleaxe", 1, 8 },
    [26] = { "quarterstaff", 1, 6 },
    [27] = { "light crossbow", 1, 8, ranged = true },
    [15] = { "longbow", 1, 8, ranged = true },
    [29] = { "spear", 1, 6 },
    [30] = { "halberd", 1, 10 },
}
-- The weapon proficiency byte of the item (0x31) tells weapons apart that
-- share a category (read from the game's items, 2026-12-08); it wins over
-- the category where it is known.
local WEAPON_BY_PROF = {
    [89]  = { "longsword", 1, 8 },   -- bastard sword
    [90]  = { "longsword", 1, 8 },
    [91]  = { "shortsword", 1, 6, finesse = true },
    [92]  = { "battleaxe", 1, 8 },
    [93]  = { "greatsword", 2, 6 },
    [94]  = { "longsword", 1, 8 },   -- katana
    [95]  = { "scimitar", 1, 6, finesse = true }, -- scimitar, wakizashi, ninjato
    [96]  = { "dagger", 1, 4, finesse = true },
    [97]  = { "warhammer", 1, 8 },
    [98]  = { "spear", 1, 6 },
    [99]  = { "halberd", 1, 10 },
    [101] = { "mace", 1, 6 },
    [102] = { "quarterstaff", 1, 6 },
    [103] = { "light crossbow", 1, 8, ranged = true },
    [104] = { "longbow", 1, 8, ranged = true },
    [105] = { "shortbow", 1, 6, ranged = true },
    [106] = { "dart", 1, 4, finesse = true, ranged = true },
    [107] = { "sling", 1, 4, ranged = true },
    [115] = { "club", 1, 4 },
}
local HEAVY_CROSSBOW = { "heavy crossbow", 1, 10, ranged = true }
local HANDAXE = { "handaxe", 1, 6 }
local function weaponKind(name, data, thrown)
    if data.prof == 103 and name == "XBOW01" then return HEAVY_CROSSBOW end
    -- Throwing axes share the battle axe's category and proficiency.
    if data.prof == 92 and thrown then return HANDAXE end
    return WEAPON_BY_PROF[data.prof or 0] or WEAPON_5E[data.type]
end
BG5E.rules.keepLauncherBonus = false
local AMMO_TYPES = { [5] = true, [14] = true, [31] = true }
local LAUNCHER_TYPES = { [15] = true, [18] = true, [27] = true }

local function itemInSlot(sprite, slot)
    local ok, name = pcall(function() return sprite.m_equipment.m_items:get(slot).cResRef:get() end)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    name = string.upper(name)
    return name, type(BG5E.itemData) == "table" and BG5E.itemData[name] or nil
end

-- Returns nil if the item data knows nothing about the weapon in hand;
-- otherwise { name, count, dice, finesse, ranged, magic, detail }.
function BG5E.rules.weapon(sprite)
    local okS, slot = pcall(function() return sprite.m_equipment.m_selectedWeapon end)
    if not okS then return nil end
    local name, data = itemInSlot(sprite, slot)
    if not data then return nil end
    local magic = math.max(0, math.min(3, data.ench or 0))
    local thrown = false
    pcall(function()
        local eq = sprite.m_equipment
        local t = eq.m_items:get(slot):GetAbility(eq.m_selectedWeaponAbility).type
        thrown = (t == 2 or t == 4)
    end)
    local kind, source = weaponKind(name, data, thrown), name
    local hitItems = { name }
    -- A launcher's own bonus beyond its enchantment (the Composite Longbow's
    -- +1 to hit and +2 damage, BG1 values kept): not magic, added on top.
    local function ownBonus(d)
        -- Max 2026-12-09: "No, keep the 5e stats": a Composite Longbow is a
        -- plain 5e longbow, so these BG1 bonuses are off.
        if not BG5E.rules.keepLauncherBonus then return 0, 0 end
        local e = math.max(0, d.ench or 0)
        return math.max(0, (d.hit or 0) - e), math.max(0, (d.dmg or 0) - e)
    end
    local extraHit, extraDamage = 0, 0
    if LAUNCHER_TYPES[data.type] then extraHit, extraDamage = ownBonus(data) end
    if AMMO_TYPES[data.type] then
        -- The slot in use is the ammunition; the launcher is a weapon slot.
        for launcherSlot = 35, 38 do
            local launcherName, launcher = itemInSlot(sprite, launcherSlot)
            if launcher and LAUNCHER_TYPES[launcher.type] then
                kind = weaponKind(launcherName, launcher, false)
                -- 5e adds the bonuses of magic ammunition and a magic launcher.
                magic = math.min(3, magic + math.max(0, launcher.ench or 0))
                source = launcherName .. " with " .. name
                table.insert(hitItems, launcherName)
                extraHit, extraDamage = ownBonus(launcher)
                break
            end
        end
    end
    if not kind then return nil end
    return { name = kind[1], count = kind[2], dice = kind[3], finesse = kind.finesse or false,
        ranged = kind.ranged or false, magic = magic, extraHit = extraHit, extraDamage = extraDamage, hitItems = hitItems, damageType = BG5E.rules.damageType(data.dtype),
        detail = string.format("%s (%s, category %d): %dd%d, magic +%d%s%s", kind[1], source, data.type,
            kind[2], kind[3], magic, kind.finesse and ", finesse" or "",
            (extraHit ~= 0 or extraDamage ~= 0) and string.format(", own bonus %+d to hit and %+d damage", extraHit, extraDamage) or "") }
end

-- Saving throw bonuses and damage resistances from worn items (item plan,
-- step 1). The installer wrote BG5E.itemFxData: per item the five old saving
-- throw changes and a bit set of resistance bonuses.
--   Saves: what an item adds to all five old saves it adds to every 5e
--     saving throw (Ring of Protection +1 = +1 to all, the 5e ring's rule;
--     BG1 values kept, Max 2026-12-08). What it adds to only some of them
--     goes to one ability: death and polymorph = Constitution, wands and
--     breath = Dexterity, spells = Wisdom (my mapping, a guess).
--   Resistances: any bonus, however small, is full 5e resistance = half
--     damage of that type (Max 2026-12-08). Missile resistance counts
--     against piercing from ranged weapons only. Magic resistance is only
--     recorded for now (5e: advantage on saves against spells).
-- The item's name as the game shows it; the file name if it cannot be read.
function BG5E.rules.itemName(resref)
    resref = string.upper(resref or "")
    local ref = type(BG5E.itemNameRef) == "table" and BG5E.itemNameRef[resref] or nil
    if type(ref) == "number" and ref >= 0 and type(Infinity_FetchString) == "function" then
        local ok, text = pcall(Infinity_FetchString, ref)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    return resref
end
local RESIST_BITS = {
    { 1, "acid" }, { 2, "cold" }, { 4, "lightning" }, { 8, "fire" }, { 16, "force" },
    { 32, "slashing" }, { 64, "bludgeoning" }, { 128, "piercing" }, { 256, "missile" },
    { 512, "poison" }, { 1024, "magic" },
}
local SAVE_ABILITY = { "con", "dex", "con", "dex", "wis" } -- death, wands, polymorph, breath, spells
local function hasBit(value, bit) return math.floor(value / bit) % 2 == 1 end
-- Worn items whose effect on attacks, damage, hit points or speed is not a
-- save or a resistance (BG1 values kept; read from the game files).
-- Ability score items need no entry: the engine changes the score itself
-- and the sheet reads the changed score.
local WORN_EXTRA = {
    BRAC04 = { ranged = 2 },             -- The Dale's Protector: ranged attacks +2
    BRAC09 = { attack = 1 },             -- Xarrnous's Second Sword Arm
    BRAC10 = { attack = 1, damage = 2 }, -- Legacy of the Masters
    BRAC08 = { attack = -10 },           -- Elander's Gloves of Misplacement (cursed)
    BRAC11 = { attack = -5, damage = -5 }, -- Bracers of Binding (cursed)
    HELM07 = { attack = 1, maxHp = 5 },  -- Helm of Balduran
    BOOT01 = { speed = 2 },              -- The Paws of the Cheetah: double speed (5e Boots of Speed)
}
wornExtraFor = function(name) return WORN_EXTRA[name] end
function BG5E.rules.itemBonuses(sprite)
    local out = { saveAll = 0, saves = { str = 0, dex = 0, con = 0, int = 0, wis = 0, cha = 0 },
        resist = {}, items = {}, attack = 0, ranged = 0, damage = 0, maxHp = 0, speed = 1, timedSources = {} }
    if type(BG5E.itemFxData) ~= "table" then return out end
    local slots = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }
    local okS, weaponSlot = pcall(function() return sprite.m_equipment.m_selectedWeapon end)
    if okS and type(weaponSlot) == "number" and weaponSlot > 9 then table.insert(slots, weaponSlot) end
    local over, attunedNames, leftNames = BG5E.rules.attunement(sprite)
    out.attuned, out.notAttuned = attunedNames, leftNames
    for _, slot in ipairs(slots) do
        local ok, name = pcall(function() return sprite.m_equipment.m_items:get(slot).cResRef:get() end)
        if over[slot] then ok = false end
        local fx = ok and type(name) == "string" and BG5E.itemFxData[string.upper(name)] or nil
        local worn = ok and type(name) == "string" and WORN_EXTRA[string.upper(name)] or nil
        if worn then
            local parts = {}
            if worn.attack then out.attack = out.attack + worn.attack table.insert(parts, string.format("attack rolls %+d", worn.attack)) end
            if worn.ranged then out.ranged = out.ranged + worn.ranged table.insert(parts, string.format("ranged attack rolls %+d", worn.ranged)) end
            if worn.damage then out.damage = out.damage + worn.damage table.insert(parts, string.format("damage %+d", worn.damage)) end
            if worn.maxHp then out.maxHp = out.maxHp + worn.maxHp table.insert(parts, string.format("hit points %+d", worn.maxHp)) end
            if worn.speed then out.speed = out.speed * worn.speed table.insert(parts, "speed x" .. worn.speed) end
            table.insert(out.items, BG5E.rules.itemName(name) .. ": " .. table.concat(parts, ", "))
        end
        if fx then
            -- The part shared by all five old saves (the value nearest zero
            -- when they all point the same way) goes to every 5e save.
            local low, high = fx.saves[1], fx.saves[1]
            for i = 2, 5 do low, high = math.min(low, fx.saves[i]), math.max(high, fx.saves[i]) end
            local common = (low > 0 and low) or (high < 0 and high) or 0
            out.saveAll = out.saveAll + common
            local extra = {}
            for i = 1, 5 do
                local rest, key = fx.saves[i] - common, SAVE_ABILITY[i]
                if rest ~= 0 and (extra[key] == nil or math.abs(rest) > math.abs(extra[key])) then extra[key] = rest end
            end
            local parts = {}
            if common ~= 0 then table.insert(parts, string.format("all saves %+d", common)) end
            for key, value in pairs(extra) do
                out.saves[key] = out.saves[key] + value
                table.insert(parts, string.format("%s save %+d", string.upper(key), value))
            end
            for _, bit in ipairs(RESIST_BITS) do
                if hasBit(fx.res or 0, bit[1]) then
                    out.resist[bit[2]] = true
                    table.insert(parts, "resist " .. bit[2])
                end
            end
            table.insert(out.items, BG5E.rules.itemName(name) .. ": " .. table.concat(parts, ", "))
        end
    end
    -- Timed effects on the creature (potions now, spells later) are read
    -- the same way: armour class, saves, resistances, attack and damage
    -- changes, haste and slow. MY CHOICES: a set armour class counts as
    -- 20 minus the old value, at most 18; save bonuses from timed effects
    -- are capped at +5 in all; a percentage attack bonus (Potion of Heroism,
    -- Potion of Power) counts as +2; haste is the 5e Haste (AC +2, double
    -- speed, one more attack), slow the reverse (AC -2, half speed).
    local timed, five, seen = {}, { 0, 0, 0, 0, 0 }, {}
    pcall(function()
        EEex_Utility_IterateCPtrList(sprite.m_timedEffectList, function(effect)
            local id, p1, p2 = effect.m_effectId, effect.m_effectAmount, effect.m_dWFlags
            local source = string.upper(effect.m_sourceRes:get() or "")
            local used = true
            if id == 0 and p2 == 16 then
                if not out.acSet or p1 < out.acSet then out.acSet = p1 end
            elseif id == 0 and p2 == 0 then out.acBonus = (out.acBonus or 0) + p1
            elseif id >= 33 and id <= 37 then five[id - 32] = five[id - 32] + p1
            elseif id == 325 then for i = 1, 5 do five[i] = five[i] + p1 end
            elseif id == 54 and p2 == 0 then out.attack = out.attack + p1
            elseif id == 54 and p2 == 2 then if not seen.percent then seen.percent = true out.attack = out.attack + 2 end
            elseif id == 73 and p2 == 0 then out.damage = out.damage + p1
            elseif id == 16 then out.haste = true
            elseif id == 40 then out.slow = true
            else
                used = false
                for _, bit in ipairs(RESIST_BITS) do
                    local op = ({ [1] = 27, [2] = 28, [4] = 29, [8] = 30, [16] = 31, [32] = 86, [64] = 87, [128] = 88, [256] = 89, [512] = 173, [1024] = 166 })[bit[1]]
                    if (id == op or (id == 84 and bit[1] == 8) or (id == 85 and bit[1] == 2)) and p1 > 0 then
                        out.resist[bit[2]] = true
                        used = true
                    end
                end
            end
            if used and source ~= "" and not timed[source] then
                timed[source] = true
                table.insert(out.timedSources, source)
            end
        end)
    end)
    do
        local low, high = five[1], five[1]
        for i = 2, 5 do low, high = math.min(low, five[i]), math.max(high, five[i]) end
        local common = (low > 0 and low) or (high < 0 and high) or 0
        if common > 5 then common = 5 end
        out.saveAll = out.saveAll + common
        for i = 1, 5 do
            local rest = math.min(5, five[i]) - common
            if rest ~= 0 then out.saves[SAVE_ABILITY[i]] = out.saves[SAVE_ABILITY[i]] + rest end
        end
    end
    if out.haste and out.slow then out.haste, out.slow = nil, nil end
    if out.haste then out.speed = out.speed * 2 end
    if out.slow then out.speed = out.speed / 2 end
    if #out.timedSources > 0 then
        local names = {}
        for _, source in ipairs(out.timedSources) do table.insert(names, BG5E.rules.itemName(source)) end
        table.insert(out.items, "Lasting effects counted (" .. table.concat(names, ", ") .. ")"
            .. (out.haste and ": hasted" or "") .. (out.slow and ": slowed" or ""))
    end
    return out
end

-- The 5e damage type of an engine weapon damage type (item ability 0x1c).
-- Mixed types use the first one named.
local DAMAGE_TYPE = { [1] = "piercing", [2] = "bludgeoning", [3] = "slashing", [4] = "piercing",
    [5] = "bludgeoning", [6] = "piercing", [7] = "piercing", [8] = "bludgeoning" }
function BG5E.rules.damageType(code) return DAMAGE_TYPE[code or 0] or "bludgeoning" end

-- Extra damage of a weapon on a hit (item plan, step 2): the damage effects
-- the installer found on the weapon, its missile and its launcher, kept at
-- their BG1 amounts (flaming sword +1 fire, and so on). The 5e way: dice are
-- doubled on a critical hit, the target's resistance to that type halves it.
-- Effects with an old saving throw are left out for now (poison and the
-- like get their own rules later). Returns the total and a description.
local HIT_TYPE = { [0] = "bludgeoning", [1] = "acid", [2] = "cold", [4] = "lightning", [8] = "fire",
    [16] = "piercing", [32] = "poison", [64] = "force", [128] = "piercing", [256] = "slashing",
    [512] = "fire", [1024] = "cold" }
-- Cursed or odd items whose damage effect is not a plain bonus; they get
-- hand-written rules later (SW1H19 The Vampire's Revenge).
local HIT_SKIP = { SW1H19 = true }
-- Hand-written on-hit rules for the BG1 weapons whose effect is more than
-- plain extra damage (read from the game files 2026-12-08). All numbers that
-- are not in the game files are MY CHOICE, to be reviewed:
--   poison: Constitution save or poison damage at once (Dagger of Venom as
--     in the SRD: DC 15, 2d10; the others DC 13)
--   stun: Constitution save or lose turns (Stupefier 10% of hits, 1 turn;
--     Dart of Stunning up to 7 turns, new save at each of its turns)
--   Arrow of Slaying (ogre mages): Constitution save DC 17, 6d10 extra
--     piercing, half on a success (SRD Arrow of Slaying)
local ITEM_SPECIAL = {
    MISC75 = { poison = { 2, 10 }, dc = 15 },
    AROW05 = { poison = { 2, 10 }, dc = 13 },
    BOLT04 = { poison = { 2, 10 }, dc = 13 },
    DART04 = { poison = { 1, 10 }, dc = 13 },
    BLUN41 = { stun = 1, chance = 10, dc = 13 },
    DART03 = { stun = 7, dc = 13 },
    AROW03 = { slay = { "m_Class", 126 }, dice = { 6, 10 }, dc = 17 },
}
-- Weapons that are better against some creatures: the extra applies to the
-- attack roll and to the damage (BG1 values: Werebane +1, +4 against
-- lycanthropes = 3 more). Field of the creature's type, wanted value, bonus.
local VS_TYPE = {
    DAGG09 = { { "m_Race", 122, 3, "lycanthropes" } },
    HAMM04 = { { "m_General", 5, 3, "giants" } },
    SW1H03 = { { "m_Race", 122, 2, "lycanthropes" }, { "m_Race", 106, 2, "doppelgangers" } },
    SW1H18 = { { "m_Race", 122, 4, "lycanthropes" } },
    SW1H24 = { { "m_General", 4, 3, "undead" }, { "m_Class", 146, 2, "winter wolves" },
               { "m_Race", 122, 1, "lycanthropes" }, { "m_Race", 129, 1, "trolls" } },
    SW1H79 = { { "m_General", 4, 2, "undead" } },
}
local function typeIs(target, field, value)
    local ok, found = pcall(function() return target.m_typeAI[field] end)
    return ok and found == value
end
-- Returns the bonus against this target and a few words for the log.
function BG5E.rules.typeBonus(names, target)
    local best, text = 0, ""
    for _, name in ipairs(names or {}) do
        for _, rule in ipairs(VS_TYPE[name] or {}) do
            if rule[3] > best and typeIs(target, rule[1], rule[2]) then
                best, text = rule[3], string.format("%+d against %s", rule[3], rule[4])
            end
        end
    end
    return best, text
end

local function rollDice(count, sides)
    local total = 0
    for _ = 1, count do total = total + math.random(1, sides) end
    return total
end

-- Extra effects with an old saving throw keep a save: Dexterity against
-- fire, cold, lightning and acid, Constitution otherwise, DC 13 (my choice);
-- a success means no extra damage, as in BG1. Arrow of Detonation is a small
-- fireball: DC 15, half on a success (only the creature hit for now).
-- Returns the total extra damage, a description, and a table of conditions
-- for the combat code ({ stun = turns, dc = n } or nil).
BG5E.rules.itemSaveDc = 13
function BG5E.rules.onHitDamage(names, target, critical)
    local total, parts, conditions = 0, {}, nil
    if type(BG5E.itemHitData) ~= "table" then return 0, "", nil end
    local function save(ability, dc)
        if not target then return false, 0 end
        local ok, passed, roll, sum = pcall(BG5E.rules.savingThrow, target, ability, dc)
        if not ok then return false, 0 end
        return passed, sum
    end
    local function deal(amount, kind, label)
        local resisted = false
        if amount > 0 and target then amount, resisted = BG5E.rules.resistDamage(target, amount, kind, false) end
        if amount > 0 then
            total = total + amount
            table.insert(parts, string.format("%d %s%s%s", amount, kind, resisted and " (halved)" or "", label or ""))
        end
    end
    for _, name in ipairs(names or {}) do
        for _, hit in ipairs((not HIT_SKIP[name]) and BG5E.itemHitData[name] or {}) do
            local kind = HIT_TYPE[hit.dmg]
            local chance = math.min(100, hit.high - hit.low + 1)
            if kind and (chance >= 100 or math.random(1, 100) <= chance) then
                local amount = hit.fixed + rollDice(hit.count * (critical and 2 or 1), math.max(1, hit.sides))
                if hit.count == 0 or hit.sides == 0 then amount = hit.fixed end
                if hit.save == 0 then
                    deal(amount, kind)
                else
                    local elemental = kind == "fire" or kind == "cold" or kind == "lightning" or kind == "acid"
                    local dc = name == "AROW06" and 15 or BG5E.rules.itemSaveDc
                    local passed, sum = save(elemental and "dex" or "con", dc)
                    local label = string.format(" (%s save %d vs DC %d %s)", elemental and "Dex" or "Con", sum, dc,
                        passed and "made" or "failed")
                    if not passed then deal(amount, kind, label)
                    elseif name == "AROW06" then deal(math.floor(amount / 2), kind, label)
                    else table.insert(parts, "no extra " .. kind .. label) end
                end
            end
        end
        local special = ITEM_SPECIAL[name]
        if special and target then
            if special.poison then
                local passed, sum = save("con", special.dc)
                local label = string.format(" (Con save %d vs DC %d %s)", sum, special.dc, passed and "made" or "failed")
                if passed then table.insert(parts, "poison resisted" .. label)
                else deal(rollDice(special.poison[1] * (critical and 2 or 1), special.poison[2]), "poison", label) end
            end
            if special.stun and (not special.chance or math.random(1, 100) <= special.chance) then
                local passed, sum = save("con", special.dc)
                if passed then
                    table.insert(parts, string.format("stun resisted (Con save %d vs DC %d made)", sum, special.dc))
                else
                    conditions = conditions or {}
                    conditions.stun, conditions.dc = special.stun, special.dc
                    table.insert(parts, string.format("STUNNED for up to %d turn(s) (Con save %d vs DC %d failed)",
                        special.stun, sum, special.dc))
                end
            end
            if special.slay and typeIs(target, special.slay[1], special.slay[2]) then
                local passed, sum = save("con", special.dc)
                local amount = rollDice(special.dice[1], special.dice[2])
                deal(passed and math.floor(amount / 2) or amount, "piercing",
                    string.format(" (slaying; Con save %d vs DC %d %s)", sum, special.dc, passed and "made, half" or "failed"))
            end
        end
    end
    return total, table.concat(parts, " + "), conditions
end

-- The same extra damage as text for the character screen ("1 fire").
function BG5E.rules.onHitText(names)
    local parts = {}
    if type(BG5E.itemHitData) ~= "table" then return "" end
    for _, name in ipairs(names or {}) do
        for _, hit in ipairs((not HIT_SKIP[name]) and BG5E.itemHitData[name] or {}) do
            local kind = HIT_TYPE[hit.dmg]
            if kind then
                local amount = ""
                if hit.count > 0 and hit.sides > 0 then amount = hit.count .. "d" .. hit.sides end
                if hit.fixed ~= 0 then amount = amount .. (amount ~= "" and string.format("%+d", hit.fixed) or tostring(hit.fixed)) end
                local chance = math.min(100, hit.high - hit.low + 1)
                table.insert(parts, amount .. " " .. kind .. (chance < 100 and string.format(" (%d%% of hits)", chance) or "")
                    .. (hit.save ~= 0 and string.format(" (%s save DC %d %s)",
                        (kind == "fire" or kind == "cold" or kind == "lightning" or kind == "acid") and "Dexterity" or "Constitution",
                        name == "AROW06" and 15 or BG5E.rules.itemSaveDc, name == "AROW06" and "for half" or "avoids it") or ""))
            end
        end
    end
    for _, name in ipairs(names or {}) do
        local special = ITEM_SPECIAL[name]
        if special and special.poison then
            table.insert(parts, string.format("%dd%d poison (Con save DC %d)", special.poison[1], special.poison[2], special.dc))
        end
        if special and special.stun then
            table.insert(parts, string.format("stun %d turn(s)%s (Con save DC %d)", special.stun,
                special.chance and string.format(", %d%% of hits", special.chance) or "", special.dc))
        end
        if special and special.slay then
            table.insert(parts, string.format("%dd%d against its chosen creature (Con save DC %d for half)",
                special.dice[1], special.dice[2], special.dc))
        end
    end
    return table.concat(parts, " + ")
end

-- Bonuses against kinds of creatures, as sentences.
function BG5E.rules.typeText(names)
    local parts = {}
    for _, name in ipairs(names or {}) do
        for _, rule in ipairs(VS_TYPE[name] or {}) do
            table.insert(parts, string.format("+%d more to attack and damage rolls against %s", rule[3], rule[4]))
        end
    end
    return table.concat(parts, "; ")
end

-- Damage after the target's resistances from worn items: half, rounded down.
-- Returns the damage and whether a resistance applied.
function BG5E.rules.resistDamage(target, damage, damageType, ranged)
    local ok, bonuses = pcall(BG5E.rules.itemBonuses, target)
    if not ok or not bonuses then return damage, false end
    if bonuses.resist[damageType] or (ranged and damageType == "piercing" and bonuses.resist.missile) then
        return math.floor(damage / 2), true
    end
    return damage, false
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
        local level = stat(sprite, LEVEL_STATS[index], 0)
        if level <= 0 then
            -- Some creatures report no level through the stats; try the
            -- creature file's own level fields.
            for _, field in ipairs({ "m_level" .. index, "m_nLevel" .. index }) do
                local okL, value = pcall(function() return sprite.m_baseStats[field] end)
                if okL and type(value) == "number" and value > 0 then level = value break end
            end
        end
        level = math.max(1, level)
        table.insert(sheet.classes, { name = name, level = level })
        -- Character level for the proficiency bonus: the highest class level
        -- (2e multiclass levels are not added up; a placeholder until Max
        -- decides how multiclass characters convert).
        if level > sheet.level then sheet.level = level end
    end
    for _, id in ipairs(LEVEL_STATS) do table.insert(sheet.rawLevels, tostring(stat(sprite, id, "?"))) end
    -- 5e character level from experience; a multiclass character's levels are
    -- shared out evenly, the first class taking what is left over.
    sheet.engineXp = stat(sprite, 44, 0)
    sheet.xp = math.floor(sheet.engineXp * BG5E.rules.xpFactor)
    if BG5E.rules.levelFromXp and #names > 0 then
        sheet.level = BG5E.rules.levelForXp(sheet.xp)
        local each, rest = math.floor(sheet.level / #names), sheet.level % #names
        local kept = {}
        for index, class in ipairs(sheet.classes) do
            class.level = each + (index == 1 and rest or 0)
            if class.level > 0 then table.insert(kept, class) end
        end
        sheet.classes = kept
    end
    sheet.nextXp = BG5E.rules.xpForNextLevel(sheet.level)
    -- 5e hit points: the first level's hit die in full, the average for each
    -- further level, Constitution modifier per level (filled in below).
    sheet.hitDice = {}
    local hpDice, firstDone = 0, false
    for _, class in ipairs(sheet.classes) do
        local die = HIT_DIE[class.name] or 8
        for _ = 1, class.level do
            if not firstDone then hpDice, firstDone = die, true
            else hpDice = hpDice + die / 2 + 1 end
        end
        table.insert(sheet.hitDice, class.level .. "d" .. die)
    end
    sheet.hpDice = hpDice
    if #names == 0 then sheet.level = math.max(1, stat(sprite, 34, 1)) end
    local parts = {}
    for _, class in ipairs(sheet.classes) do table.insert(parts, class.name .. " " .. class.level) end
    sheet.class = #parts > 0 and table.concat(parts, " / ") or "Creature"
    local first = FIVE[names[1] or ""]
    sheet.proficiency = BG5E.rules.proficiency(sheet.level)
    for _, key in ipairs(BG5E.rules.abilityOrder) do
        local score = stat(sprite, ABILITY_STAT[key], 10)
        if score <= 0 then score = 10 end
        -- Old exceptional Strength: 18/00 is 19 in 5e terms (the Gauntlets of
        -- Ogre Power value); lower percentages stay 18.
        if key == "str" and score == 18 and stat(sprite, 37, 0) >= 100 then score = 19 end
        sheet.abilities[key] = score
        sheet.mods[key] = BG5E.rules.modifier(score)
        sheet.saves[key] = sheet.mods[key]
    end
    for _, key in ipairs(first and first.saves or {}) do
        sheet.saveProficient[key] = true
        sheet.saves[key] = sheet.saves[key] + sheet.proficiency
    end
    sheet.itemSaves, sheet.resist, sheet.itemNotes = "", {}, {}
    local okB, bonuses = pcall(BG5E.rules.itemBonuses, sprite)
    if okB and bonuses then
        for _, key in ipairs(BG5E.rules.abilityOrder) do
            sheet.saves[key] = sheet.saves[key] + bonuses.saveAll + bonuses.saves[key]
        end
        sheet.itemSaveAll = bonuses.saveAll
        sheet.attuned, sheet.notAttuned = {}, {}
        for _, name in ipairs(bonuses.attuned or {}) do table.insert(sheet.attuned, BG5E.rules.itemName(name)) end
        for _, name in ipairs(bonuses.notAttuned or {}) do table.insert(sheet.notAttuned, BG5E.rules.itemName(name)) end
        sheet.itemAttack, sheet.itemRanged, sheet.itemDamage = bonuses.attack, bonuses.ranged, bonuses.damage
        sheet.itemMaxHp, sheet.itemSpeed = bonuses.maxHp, bonuses.speed
        sheet.itemNotes = bonuses.items
        for _, bit in ipairs(RESIST_BITS) do
            if bonuses.resist[bit[2]] then table.insert(sheet.resist, bit[2]) end
        end
    end
    -- Armour class: the engine's descending value turned around (10 stays 10,
    -- plate mail's 3 becomes 17). Includes whatever the gear and Dexterity add.
    sheet.armorClass = 20 - stat(sprite, 2, 10)
    sheet.armorDetail = "engine value turned around"
    local okA, ac, detail = pcall(BG5E.rules.armorClass, sprite, sheet.mods.dex)
    if okA and ac then sheet.armorClass, sheet.armorDetail = ac, detail end
    if okB and bonuses then
        if bonuses.acSet then
            local floor = math.min(18, 20 - bonuses.acSet)
            if floor > sheet.armorClass then
                sheet.armorClass, sheet.armorDetail = floor, sheet.armorDetail .. "; a lasting effect makes it " .. floor .. " instead"
            end
        end
        local change = (bonuses.acBonus or 0) + (bonuses.haste and 2 or 0) - (bonuses.slow and 2 or 0)
        if change ~= 0 then
            sheet.armorClass = sheet.armorClass + change
            sheet.armorDetail = sheet.armorDetail .. string.format(", lasting effects %+d", change)
        end
        sheet.haste = bonuses.haste
    end
    sheet.maxHp5e = math.max(1, sheet.hpDice + sheet.level * sheet.mods.con) + (sheet.itemMaxHp or 0)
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
    if sheet.haste then sheet.attacks = sheet.attacks + 1 end
    sheet.meleeAttack = sheet.proficiency + sheet.mods.str + (sheet.itemAttack or 0)
    sheet.rangedAttack = sheet.proficiency + sheet.mods.dex + (sheet.itemAttack or 0) + (sheet.itemRanged or 0)
    -- The weapon in hand, the way an attack with it is rolled.
    local okW, weapon = pcall(BG5E.rules.weapon, sprite)
    if okW and weapon then
        local mod = sheet.mods.str
        if weapon.ranged and not weapon.finesse then mod = sheet.mods.dex
        elseif weapon.finesse then mod = math.max(sheet.mods.str, sheet.mods.dex) end
        sheet.weaponName = weapon.name
        sheet.weaponAttack = sheet.proficiency + mod + weapon.magic + (weapon.extraHit or 0) + (sheet.itemAttack or 0)
            + (weapon.ranged and (sheet.itemRanged or 0) or 0)
        local bonus = mod + weapon.magic + (weapon.extraDamage or 0) + (sheet.itemDamage or 0)
        sheet.weaponDamage = string.format("%dd%d%s %s", weapon.count, weapon.dice,
            bonus ~= 0 and string.format("%+d", bonus) or "", weapon.damageType or "")
        local okX, extra = pcall(BG5E.rules.onHitText, weapon.hitItems)
        if okX and extra ~= "" then sheet.weaponDamage = sheet.weaponDamage .. " + " .. extra end
        local okV, versus = pcall(BG5E.rules.typeText, weapon.hitItems)
        if okV and versus ~= "" then sheet.weaponVersus = versus end
        sheet.weaponMagic = weapon.magic
    end
    sheet.initiative = sheet.mods.dex
    return sheet
end

-- Gives a party member the 5e hit point maximum (Max, 2026-12-08: apply
-- them). The engine adds its own Constitution bonus on top of the stored
-- base, so the base is moved by the difference between what the engine shows
-- and what 5e wants. Field name ASSUMED; returns a note for the log.
BG5E.rules.applyHitPoints = true
function BG5E.rules.applyMaxHp(sprite)
    if not BG5E.rules.applyHitPoints then return "off" end
    local sheet = BG5E.rules.character(sprite)
    local want, shown = sheet.maxHp5e, sheet.maxHp
    if shown == want then return string.format("already %d", want) end
    -- The shown maximum only follows on the engine's next refresh; never
    -- shift the base twice for the same target in one session.
    BG5E.rules._hpApplied = BG5E.rules._hpApplied or {}
    if BG5E.rules._hpApplied[sprite.m_id] == want then return string.format("applied earlier (%d), engine shows %d", want, shown) end
    BG5E.rules._hpApplied[sprite.m_id] = want
    local tried = {}
    for _, field in ipairs({ "m_maxHitPointsBase", "m_maxHitPoints", "m_nMaxHitPoints" }) do
        local ok, base, now = pcall(function()
            local base = sprite.m_baseStats[field]
            if type(base) ~= "number" then error("no field") end
            local new = math.max(1, base + (want - shown))
            sprite.m_baseStats[field] = new
            if sprite.m_baseStats.m_hitPoints > want then sprite.m_baseStats.m_hitPoints = want end
            return base, new
        end)
        table.insert(tried, field .. "=" .. tostring(ok))
        if ok then
            return string.format("maximum shown %d, 5e %d; %s %d -> %d; hit points now %d",
                shown, want, field, base, now, sprite.m_baseStats.m_hitPoints)
        end
    end
    return "no field worked: " .. table.concat(tried, " ")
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
        string.format("%s: %s (class id %d, engine level stats %s), character level %d, proficiency bonus +%d, AC %d (%s), hit points %d/%d, initiative %+d",
            name or "?", s.class, s.classId, table.concat(s.rawLevels, "/"), s.level, s.proficiency, s.armorClass, s.armorDetail, s.hp, s.maxHp, s.initiative),
        string.format("  5e experience %d (engine %d x %s), next level at %s; 5e hit point maximum %d (%s, Con %+d per level)",
            s.xp, s.engineXp, tostring(BG5E.rules.xpFactor), tostring(s.nextXp or "-"), s.maxHp5e, table.concat(s.hitDice, " + "), s.mods.con),
        "  " .. table.concat(abilities, ", "),
        "  Saving throws (* = proficient): " .. table.concat(saves, ", ")
            .. "; resistances: " .. (#s.resist > 0 and table.concat(s.resist, ", ") or "none")
            .. "; from items: " .. (#s.itemNotes > 0 and table.concat(s.itemNotes, " | ") or "nothing"),
        string.format("  Attack: melee %+d, ranged %+d, weapon in hand %s, attacks per Attack action %d%s",
            s.meleeAttack, s.rangedAttack,
            s.weaponName and string.format("%s %+d to hit, %s", s.weaponName, s.weaponAttack, s.weaponDamage) or "unknown", s.attacks,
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


-- An item's rules text in the usual 5e wording, as lines for the item
-- description screen (Max 2026-12-09: only the new stats, worded as 5e does,
-- no account of what the mod changed). Built from the same data the combat
-- code uses. Only properties the mod actually applies are listed. Returns
-- nil for items the mod has nothing to say about.
local AMMO_NAME = { [5] = "arrow", [14] = "sling bullet", [31] = "crossbow bolt" }
local WORN_KIND = { [1] = "amulet", [3] = "belt", [4] = "boots", [6] = "bracers", [7] = "helmet",
    [10] = "ring", [32] = "cloak" }
local function joinAnd(list)
    if #list <= 1 then return list[1] or "" end
    if #list == 2 then return list[1] .. " and " .. list[2] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end
local function diceText(count, sides, fixed)
    local text = ""
    if count > 0 and sides > 0 then text = count .. "d" .. sides end
    if fixed ~= 0 then text = text ~= "" and (text .. (fixed > 0 and " + " or " - ") .. math.abs(fixed)) or tostring(fixed) end
    return text
end
local function riderLines(resref, lines)
    for _, hit in ipairs((not HIT_SKIP[resref]) and type(BG5E.itemHitData) == "table" and BG5E.itemHitData[resref] or {}) do
        local kind = HIT_TYPE[hit.dmg]
        if kind then
            local amount = diceText(hit.count, hit.sides, hit.fixed)
            local chance = math.min(100, hit.high - hit.low + 1)
            local lead = chance < 100 and string.format("On a hit (%d%% chance), ", chance) or "On a hit, "
            if hit.save == 0 then
                table.insert(lines, lead .. "the target takes an extra " .. amount .. " " .. kind .. " damage.")
            else
                local elemental = kind == "fire" or kind == "cold" or kind == "lightning" or kind == "acid"
                local dc = resref == "AROW06" and 15 or BG5E.rules.itemSaveDc
                if resref == "AROW06" then
                    table.insert(lines, string.format("%sthe target makes a DC %d Dexterity saving throw, taking an extra %s %s damage on a failed save, or half as much on a successful one.", lead, dc, amount, kind))
                else
                    table.insert(lines, string.format("%sthe target must succeed on a DC %d %s saving throw or take an extra %s %s damage.",
                        lead, dc, elemental and "Dexterity" or "Constitution", amount, kind))
                end
            end
        end
    end
    local special = ITEM_SPECIAL[resref]
    if special and special.poison then
        table.insert(lines, string.format("On a hit, the target must succeed on a DC %d Constitution saving throw or take an extra %dd%d poison damage.",
            special.dc, special.poison[1], special.poison[2]))
    end
    if special and special.stun then
        table.insert(lines, string.format("On a hit%s, the target must succeed on a DC %d Constitution saving throw or have the Stunned condition for %s. It repeats the save at the start of each of its turns, ending the effect on a success.",
            special.chance and string.format(" (%d%% chance)", special.chance) or "", special.dc,
            special.stun == 1 and "1 round" or ("up to " .. special.stun .. " rounds")))
    end
    if special and special.slay then
        table.insert(lines, string.format("If the target is an ogre mage, it makes a DC %d Constitution saving throw, taking an extra %dd%d piercing damage on a failed save, or half as much on a successful one.",
            special.dc, special.dice[1], special.dice[2]))
    end
    for _, rule in ipairs(VS_TYPE[resref] or {}) do
        table.insert(lines, string.format("You have an additional +%d bonus to attack and damage rolls made with this weapon against %s.", rule[3], rule[4]))
    end
end
function BG5E.rules.itemText(resref)
    resref = string.upper(resref or "")
    local lines = {}
    local d = type(BG5E.itemData) == "table" and BG5E.itemData[resref] or nil
    local fx = type(BG5E.itemFxData) == "table" and BG5E.itemFxData[resref] or nil
    local worn = WORN_EXTRA[resref]
    local ench = d and math.max(0, math.min(3, d.ench or 0)) or 0
    local attune = needsAttunement(resref)
    local isWeapon = false
    if d then
        local kind = weaponKind(resref, d, false)
        local prefix = string.sub(resref, 1, 4)
        if AMMO_NAME[d.type] then
            isWeapon = true
            table.insert(lines, "Ammunition (" .. AMMO_NAME[d.type] .. ")")
            if ench > 0 then
                table.insert(lines, string.format("You have a +%d bonus to attack and damage rolls made with this magic ammunition.", ench))
            end
        elseif kind and d.type ~= 2 and d.type ~= 12 then
            isWeapon = true
            local launcher = LAUNCHER_TYPES[d.type]
            local keep = launcher and BG5E.rules.keepLauncherBonus
            local hitMore = keep and math.max(0, (d.hit or 0) - ench) or 0
            local dmgMore = keep and math.max(0, (d.dmg or 0) - ench) or 0
            local properties = {}
            if launcher then table.insert(properties, "Ammunition") end
            if kind.finesse then table.insert(properties, "Finesse") end
            if kind.ranged and not launcher then table.insert(properties, "Thrown") end
            if resref == "AX1H04" or resref == "AX1H05" or resref == "AX1H18" then table.insert(properties, "Thrown (1d6)") end
            if d.twoHanded then table.insert(properties, "Two-Handed") end
            table.insert(lines, "Weapon (" .. kind[1] .. ")")
            table.insert(lines, string.format("Damage: %s %s", diceText(kind[2], kind[3], dmgMore),
                kind.ranged and "piercing" or BG5E.rules.damageType(d.dtype)))
            if #properties > 0 then table.insert(lines, "Properties: " .. table.concat(properties, ", ")) end
            if ench > 0 then
                table.insert(lines, string.format("You have a +%d bonus to attack and damage rolls made with this magic weapon.", ench))
            end
            if hitMore > 0 then
                table.insert(lines, string.format("You have a +%d bonus to attack rolls made with this weapon.", hitMore))
            end
        elseif d.type == 12 then
            table.insert(lines, "Armor (shield)")
            table.insert(lines, string.format("Armor Class: +%d", 2 + ench))
        elseif d.type == 2 and prefix == "CLCK" then
            if d.base >= 0 and d.base < 10 then
                table.insert(lines, "Wondrous item (robe)")
                table.insert(lines, string.format("While you wear this robe and no armor, your Armor Class equals %d + your Dexterity modifier.", math.min(13, 20 - d.base)))
            elseif fx then
                table.insert(lines, "Wondrous item (robe)")
            end
        elseif d.type == 2 and d.base >= 0 then
            local natural = d.base + ench
            local name, weight, ac, dex
            if prefix == "LEAT" and natural < 8 then
                name, weight, ac, dex = "studded leather armor", "light", 12 + math.max(ench, math.min(3, 7 - d.base)), " + Dex modifier"
            elseif prefix == "LEAT" or natural >= 8 then name, weight, ac, dex = "leather armor", "light", 11 + ench, " + Dex modifier"
            elseif natural == 7 then name, weight, ac, dex = "studded leather armor", "light", 12 + ench, " + Dex modifier"
            elseif natural == 6 then name, weight, ac, dex = "hide armor", "medium", 12 + ench, " + Dex modifier (max 2)"
            elseif natural == 5 then name, weight, ac, dex = "chain mail", "heavy", 16 + ench, ""
            elseif natural == 4 then name, weight, ac, dex = "splint armor", "heavy", 17 + ench, ""
            else name, weight, ac, dex = "plate armor", "heavy", 18 + ench, "" end
            table.insert(lines, string.format("Armor (%s), %s", name, weight))
            table.insert(lines, string.format("Armor Class: %d%s", ac, dex))
        elseif d.base >= 0 then
            table.insert(lines, "Wondrous item (bracers)" .. (attune and ", requires attunement" or ""))
            table.insert(lines, "While wearing these bracers, you gain a +2 bonus to Armor Class if you are wearing no armor and using no shield.")
        end
    end
    -- Worn items: one heading line, then what the wearer gains.
    if not isWeapon and #lines == 0 and (fx or worn or (d and d.bonus > 0)) then
        table.insert(lines, "Wondrous item" .. ((d and WORN_KIND[d.type]) and (" (" .. WORN_KIND[d.type] .. ")") or "")
            .. (attune and ", requires attunement" or ""))
    end
    local common, extra = 0, {}
    if fx then
        local low, high = fx.saves[1], fx.saves[1]
        for i = 2, 5 do low, high = math.min(low, fx.saves[i]), math.max(high, fx.saves[i]) end
        common = (low > 0 and low) or (high < 0 and high) or 0
        for i = 1, 5 do
            local rest, key = fx.saves[i] - common, SAVE_ABILITY[i]
            if rest ~= 0 and (extra[key] == nil or math.abs(rest) > math.abs(extra[key])) then extra[key] = rest end
        end
    end
    local acBonus = (d and d.type ~= 2 and d.type ~= 12 and d.bonus > 0) and d.bonus or 0
    local lead = isWeapon and "While holding this weapon, you" or "While wearing this item, you"
    if acBonus > 0 and common > 0 and acBonus == common then
        table.insert(lines, string.format("%s gain a +%d bonus to Armor Class and saving throws.", lead, acBonus))
    else
        if acBonus > 0 then table.insert(lines, string.format("%s gain a +%d bonus to Armor Class.", lead, acBonus)) end
        if common > 0 then table.insert(lines, string.format("%s gain a +%d bonus to saving throws.", lead, common)) end
    end
    if common < 0 then table.insert(lines, string.format("%s take a %d penalty to saving throws.", lead, common)) end
    local longName = { con = "Constitution", dex = "Dexterity", wis = "Wisdom" }
    for _, key in ipairs({ "dex", "con", "wis" }) do
        if extra[key] and extra[key] > 0 then
            table.insert(lines, string.format("%s gain a +%d bonus to %s saving throws.", lead, extra[key], longName[key]))
        elseif extra[key] then
            table.insert(lines, string.format("%s take a %d penalty to %s saving throws.", lead, extra[key], longName[key]))
        end
    end
    if fx then
        local kinds = {}
        for _, bit in ipairs(RESIST_BITS) do
            if hasBit(fx.res or 0, bit[1]) and bit[2] ~= "magic" and bit[2] ~= "missile" then table.insert(kinds, bit[2]) end
        end
        if #kinds > 0 then table.insert(lines, "You have Resistance to " .. joinAnd(kinds) .. " damage.") end
        if hasBit(fx.res or 0, 256) then table.insert(lines, "You have Resistance to piercing damage from ranged attacks.") end
    end
    if worn then
        local function bonus(value, what)
            if value > 0 then table.insert(lines, string.format("%s gain a +%d bonus to %s.", lead, value, what))
            else table.insert(lines, string.format("%s take a %d penalty to %s.", lead, value, what)) end
        end
        if worn.attack then bonus(worn.attack, "attack rolls") end
        if worn.ranged then bonus(worn.ranged, "ranged attack rolls") end
        if worn.damage then bonus(worn.damage, "weapon damage rolls") end
        if worn.maxHp then table.insert(lines, string.format("Your Hit Point maximum increases by %d.", worn.maxHp)) end
        if worn.speed then table.insert(lines, "Your Speed is doubled.") end
    end
    riderLines(resref, lines)
    if #lines == 0 then return nil end
    return lines
end
