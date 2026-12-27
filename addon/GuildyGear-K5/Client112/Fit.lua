setfenv(1, GuildyGear.env) -- Which of the pieces a player owns make sense for the set on screen. Items are read from the game, so this knows no item by number.
-- A piece that doesn't fit gets one word that says what it is instead: "Healer" gear in a rogue's list, "2H" for a tank.
local _, GG = "GuildyGear-K5", GuildyGear

-- What a stat costs an item, so that very different ones can be compared: a point of strength is 1.
local COST = { str = 1, agi = 1, int = 1, spi = 1, ap = 0.5, rap = 0.4, fap = 0.4, cr = 14, hit = 10, haste = 10, wd = 2, sp = 0.86, sd = 0.86, heal = 0.45, scr = 14, shit = 8, pen = 0.8,
  dfi = 0.7, dfr = 0.7, dar = 0.7, dsh = 0.7, dna = 0.7, dho = 0.7, mpf = 2.5, hpf = 2.5, def = 1.5, dod = 12, par = 20, blo = 5, bv = 0.65,
  rfi = 0.5, rna = 0.5, rfr = 0.5, rsh = 0.5, rar = 0.5, kax = 4, kta = 4, ksw = 4, kts = 4, kma = 4, ktm = 4, kda = 4, kfi = 4, kst = 1, kbo = 4, kgu = 4, kcr = 4 }

-- What each role does with it, from 0 (nothing) to 1. Stamina helps everyone a little.
local MELEE = { str = 1, agi = 1, ap = 1, cr = 1, hit = 1, haste = 1, wd = 1, kax = 1, kta = 1, ksw = 1, kts = 1, kma = 1, ktm = 1, kda = 1, kfi = 1 }
local USE = {
  dps = MELEE,
  cat = { str = 1, agi = 1, ap = 1, fap = 1, cr = 1, hit = 1, haste = 0.5 },
  ranged = { agi = 1, ap = 1, rap = 1, cr = 1, hit = 1, haste = 0.5, str = 0.2, int = 0.4, mpf = 0.4, kbo = 1, kgu = 1, kcr = 1 },
  caster = { int = 1, spi = 0.6, sp = 1, sd = 1, scr = 1, shit = 1, pen = 1, mpf = 0.8, dfi = 0.3, dfr = 0.3, dar = 0.3, dsh = 0.3, dna = 0.3, dho = 0.3 },
  heal = { int = 1, spi = 1, sp = 1, heal = 1, scr = 1, mpf = 1 },
  tank = { str = 0.8, agi = 0.8, ap = 0.5, cr = 0.5, hit = 0.8, def = 1, dod = 1, par = 1, blo = 0.8, bv = 0.8, hpf = 0.8, rfi = 0.5, rna = 0.5, rfr = 0.5, rsh = 0.5, rar = 0.5,
    kax = 0.8, ksw = 0.8, kma = 0.8, kda = 0.8 },
  bear = { str = 0.8, agi = 1, ap = 0.6, fap = 0.8, cr = 0.5, hit = 0.6, def = 1, dod = 1, hpf = 0.8, rfi = 0.5, rna = 0.5, rfr = 0.5, rsh = 0.5, rar = 0.5 },
}
local RESISTANCE = { rfi = true, rna = true, rfr = true, rsh = true, rar = true }
local STAMINA = { tank = 1, bear = 1 } -- 0.4 for the others
local MIXED = 1.3 -- how much more of a piece may be wasted than used before it doesn't fit
local SCHOOL_NAMES = { dfi = "Fire", dfr = "Frost", dar = "Arcane", dsh = "Shadow", dna = "Nature", dho = "Holy" }
local SCHOOLS = { Frost = "dfr", Fire = "dfi", Shadow = "dsh", ["SM/Ruin"] = "dsh", Elemental = "dna", Balance = "dar" } -- the damage that suits a spec

-- What the words of an effect say about who it is for.
local WORDS = {
  { "Riding", "mount speed", "riding" }, { "Fishing", "fishing" }, { "Tool", "mining", "herbalism", "skinning", "underwater", "swim" },
  { "Healer", "healing done", "healing spell", "your heal", "healing by" }, { "Caster", "spell damage", "damage done by magical", "spells and effects", "casting", "your spells", "damaging spell", "mana", "spell" },
  { "Tank", "block", "parry", "dodge", "defense", "armor by", "threat" },
  { "Melee", "attack power", "melee", "weapon", "swing", "strength", "agility", "attack speed", "extra attack", "armor of", "on hit" }, { "Resist", "resistance" },
}
local SUITS = { dps = { Melee = true }, cat = { Melee = true }, ranged = { Melee = true }, caster = { Caster = true, Healer = true }, heal = { Healer = true, Caster = true },
  tank = { Tank = true, Melee = true, Resist = true }, bear = { Tank = true, Melee = true, Resist = true } }

local ARMOR = { Warrior = 4, Paladin = 4, Hunter = 3, Shaman = 3, Rogue = 2, Druid = 2, Priest = 1, Mage = 1, Warlock = 1 }
local ARMOR_NAMES = { "Cloth", "Leather", "Mail", "Plate" }
-- By the game's numbers for weapon types.
local WEAPONS = { Warrior = "0 1 2 3 4 5 6 7 8 10 13 15 16 18", Hunter = "0 1 2 3 6 7 8 10 13 15 16 18", Rogue = "2 3 4 7 13 15 16 18", Priest = "4 10 15 19", Shaman = "0 1 4 5 10 13 15",
  Mage = "7 10 15 19", Warlock = "7 10 15 19", Druid = "4 5 10 13 15", Paladin = "0 1 4 5 6 7 8" }
local WEAPON_NAMES = { [0] = "Axe", "Axe", "Bow", "Gun", "Mace", "Mace", "Polearm", "Sword", "Sword", nil, "Staff", nil, nil, "Fist", nil, "Dagger", "Thrown", nil, "Crossbow", "Wand", "Fishing" }
local RELICS = { [7] = "Paladin", [8] = "Druid", [9] = "Shaman" }

local function weaponOf(g)
  local item = GG.item(g[1])
  return item[5] == 2 and item[6] or nil
end

-- What the class can't use at all, in one word.
local function forbidden(class, item, scan)
  if scan.classes and not string.find(scan.classes, class, 1, true) then return "Class" end
  if item[5] == 2 then
    if item[6] ~= 14 and item[6] ~= 20 and not string.find(" " .. (WEAPONS[class] or "") .. " ", " " .. item[6] .. " ", 1, true) then return WEAPON_NAMES[item[6]] or "Class" end
  elseif item[5] == 4 then
    if item[6] == 6 then return class ~= "Warrior" and class ~= "Paladin" and class ~= "Shaman" and "Shield" or nil end
    if RELICS[item[6]] then return RELICS[item[6]] ~= class and "Class" or nil end
    if item[4] ~= "INVTYPE_CLOAK" and item[6] >= 1 and item[6] <= 4 and item[6] > (ARMOR[class] or 4) then return ARMOR_NAMES[item[6]] end
  end
end

-- What a weapon of the wrong kind is, in one word. set: the spec's name.
local function wrongWeapon(role, class, spec, slot, g)
  local kind, two = weaponOf(g), GG.twoHanded(g[1])
  if kind == 20 then return "Fishing" end
  local shield = GG.item(g[1])[4] == "INVTYPE_SHIELD"
  if class == "Warrior" or class == "Rogue" then
    if spec == "Arms" then return slot ~= 18 and not two and (shield and "Shield" or "1H") or nil end
    if two then return "2H" end
    if role == "dps" and shield then return "Shield" end
    if role == "tank" and slot == 17 and not shield and spec ~= "Fury tank" then return WEAPON_NAMES[kind] or "Offhand" end
    if class == "Rogue" and slot == 16 then
      if spec == "Daggers" and kind ~= 15 then return WEAPON_NAMES[kind] or "Offhand" end
      if spec == "Combat" and kind == 15 then return "Dagger" end
    end
  elseif class == "Paladin" and role == "tank" and two then return "2H" end
end

-- Who a piece is for by its stats: the largest group that doesn't suit the role. For someone who casts, the school of magic it is for.
local function kindOf(sums, role, suits)
  if role == "caster" or role == "heal" then
    for code, name in pairs(SCHOOL_NAMES) do if sums[code] then return name end end
  end
  local best, most = nil, 0
  for name, codes in pairs({ Healer = { "heal" }, Caster = { "sp", "sd", "scr", "shit", "pen", "dfi", "dfr", "dar", "dsh", "dna", "dho", "int", "spi", "mpf" },
    Melee = { "str", "agi", "ap", "rap", "fap", "cr", "hit", "haste", "wd", "kax", "kta", "ksw", "kts", "kma", "ktm", "kda", "kfi", "kbo", "kgu", "kcr" },
    Tank = { "def", "dod", "par", "blo", "bv", "hpf" }, Resist = { "rfi", "rna", "rfr", "rsh", "rar" } }) do
    local n = 0
    for _, code in ipairs(codes) do n = n + (sums[code] or 0) end
    if name == "Healer" and n > 0 then n = n + ((sums.int or 0) + (sums.spi or 0) + (sums.mpf or 0)) end
    if not suits[name] and (n > most or n == most and n > 0 and name < best) then best, most = name, n end
  end
  return best
end

local function effectKinds(scan)
  local out, any = {}, nil
  for _, text in ipairs(scan.effects) do
    text = string.lower(text)
    for _, group in ipairs(WORDS) do
      local found = false
      for i = 2, _len(group) do found = found or string.find(text, group[i], 1, true) ~= nil end
      if found then out[group[1]] = true; any = any or group[1]; break end
    end
  end
  return out, any
end

-- What a piece is worth in a role, and in one word why it doesn't belong there (nil when it does).
-- who: { class, role, spec, fire }. role is one of USE, fire is true for a set of fire resistance.
function GG.fit(who, slot, g)
  local item, scan = GG.item(g[1]), GG.scan(g)
  if item.loading or scan.loading then return item[3], nil end
  local use, class = USE[who.role] or USE.dps, who.class
  local on, off, sums = 0, 0, {}
  local resist -- a bit of every resistance is no resistance gear: only the highest counts in full
  for _, c in ipairs(scan.codes) do if RESISTANCE[c[1]] and c[2] > (resist and resist[2] or 0) then resist = c end end
  for _, c in ipairs(scan.codes) do
    local cost = COST[c[1]]
    if RESISTANCE[c[1]] and c ~= resist then cost = 0.1 end
    if cost and c[2] > 0 then
      local value = cost * c[2]
      local part = use[c[1]] or 0
      if c[1] == SCHOOLS[who.spec] then part = 1 end
      sums[c[1]] = (sums[c[1]] or 0) + value
      on, off = on + value * part, off + value * (1 - part)
    end
  end
  local sta, armor = 0, 0
  for _, c in ipairs(scan.codes) do
    if c[1] == "sta" then sta = sta + c[2] elseif c[1] == "ar" then armor = armor + c[2] end
  end
  local score = on + sta * (STAMINA[who.role] or 0.4) + item[3] / 10
  if who.role == "tank" then score = score + armor * 0.04 elseif who.role == "bear" then score = score + armor * 0.12 end
  local dps = scan.weapon.dps or 0
  if slot == 18 then
    if who.role == "ranged" then score = score + dps * 3 elseif who.role == "caster" then score = score + dps / 4 end
  elseif who.role == "dps" or who.role == "tank" then score = score + dps * (who.role == "dps" and 3 or 1.5) end

  local why = forbidden(class, item, scan) or (slot >= 16 and slot <= 17 and wrongWeapon(who.role, class, who.spec, slot, g)) or nil
  on = on + sta * 0.3
  if slot == 16 or slot == 17 then -- the weapon itself counts most
    if who.role == "dps" or who.role == "tank" then on = on + dps / 2 elseif who.role == "ranged" then on = on + dps / 5 end
  end
  local suits, kinds, first = SUITS[who.role] or SUITS.dps, effectKinds(scan)
  if kinds.Riding then why = why or "Riding" elseif kinds.Fishing then why = why or "Fishing" end
  if string.find(item[1], "^Insignia of the ") and not who.pvp then why = why or "PvP" end
  if not why then
    local fits = false
    for name in pairs(kinds) do fits = fits or suits[name] or false end
    if off > 0 then
      if off > on * MIXED and not (fits and on > 0) then why = kindOf(sums, who.role, suits) end
    elseif on == 0 and first and not fits then why = first
    elseif on == 0 and armor > 0 and (slot == 2 or slot >= 11 and slot <= 14) and not suits.Tank then why = "Tank" end
  end
  if not why and who.role == "tank" and item[5] == 4 and item[4] ~= "INVTYPE_CLOAK" and item[6] >= 1 and item[6] <= 2 then why = ARMOR_NAMES[item[6]] end
  return score, why
end

local OLD, WEAK = 20, 0.65 -- outgrown: so many item levels under the best piece that fits, and worth less than this part of it

-- Sorts pieces for a slot: what fits first and the best of it on top, then the rest. Returns the list and, per piece, why it doesn't fit.
function GG.sortFit(who, slot, list, worn)
  local score, why, fire = {}, {}, {}
  local anyFire, level, most = false, 0, 0
  local function best(g, value)
    level, most = math.max(level, GG.item(g[1])[3]), math.max(most, value)
  end
  for _, g in ipairs(list) do
    score[g], why[g] = GG.fit(who, slot, g)
    fire[g] = who.fire and GG.fireOf(g) or 0
    anyFire = anyFire or fire[g] > 0
  end
  if worn then
    local value, wrong = GG.fit(who, slot, worn)
    if not wrong then best(worn, value) end
    anyFire = anyFire or who.fire and GG.fireOf(worn) > 0
  end
  for _, g in ipairs(list) do
    if fire[g] > 0 and slot < 16 and not forbidden(who.class, GG.item(g[1]), GG.scan(g)) then why[g] = nil -- for the resistance any stats will do
    elseif anyFire and fire[g] == 0 and not why[g] then why[g] = "0 FR" end
    if not why[g] then best(g, score[g]) end
  end
  for _, g in ipairs(list) do
    local item, special = GG.item(g[1]), _len(GG.scan(g).effects) > 0 -- what an effect is worth doesn't show in the stats
    if not why[g] and fire[g] == 0 and not item.loading and item[3] < level - (special and 2 or 1) * OLD and (special or score[g] < most * WEAK) then why[g] = "Old" end
  end
  table.sort(list, function(a, b)
    if (why[a] == nil) ~= (why[b] == nil) then return why[a] == nil end
    if fire[a] ~= fire[b] then return fire[a] > fire[b] end
    if score[a] ~= score[b] then return score[a] > score[b] end
    return a[1] < b[1]
  end)
  return list, why
end
