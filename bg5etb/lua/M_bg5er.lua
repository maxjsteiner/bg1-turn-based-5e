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
