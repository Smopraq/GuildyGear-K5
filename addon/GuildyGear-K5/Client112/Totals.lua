setfenv(1, GuildyGear.env) -- What a character has besides gear: base values, race, talents and druid forms. GG.stats in Stats.lua adds these to what the gear gives.
-- Talents are only known of players who share them (see Talents.lua). What a talent does comes from the game's own spell data.
local _, GG = "GuildyGear-K5", GuildyGear

local RACES = { Human = 1, Orc = 2, Dwarf = 3, ["Night Elf"] = 4, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8 }
local CLASSES = { Warrior = 1, Paladin = 2, Hunter = 3, Rogue = 4, Priest = 5, Shaman = 7, Mage = 8, Warlock = 9, Druid = 11 }
local RACE_RESISTANCE = { Dwarf = "rfr", ["Night Elf"] = "rna", Undead = "rsh", Tauren = "rna", Gnome = "rar" }
local RACE_SKILL = { Human = { ksw = 5, kts = 5, kma = 5, ktm = 5 }, Orc = { kax = 5, kta = 5 }, Troll = { kbo = 5 }, Dwarf = { kgu = 5 } }
local ATTRIBUTES = { "str", "agi", "sta", "int", "spi" }

-- At level 60: chance to crit without agility, agility for 1% more, the same for dodge, then for spell crit and intellect,
-- and what part of spirit comes back as mana every 2 seconds, plus how much always does.
local CHANCES = {
  Warrior = { 0, 20, 0, 20 }, Rogue = { 0, 29, 0, 14.5 }, Hunter = { 0, 53, 0, 26.5, 3.6, 60, 0.2, 15 },
  Paladin = { 0.7, 20, 0.7, 19.767, 3.5, 54, 0.2, 15 }, Shaman = { 1.7, 20, 1.7, 19.697, 2.3, 59.5, 0.2, 17 }, Druid = { 0.9, 20, 0.9, 20, 1.8, 60, 0.2, 15 },
  Priest = { 3, 20, 3, 20, 0.8, 59.2, 0.25, 12.5 }, Mage = { 3.2, 20, 3.2, 19.444, 0.2, 59.5, 0.25, 12.5 }, Warlock = { 2, 20, 2, 20, 1.7, 60.6, 0.2, 15 },
}
local PARRY = { Warrior = true, Paladin = true, Rogue = true, Hunter = true } -- shamans learn it with a talent
local DEFENSE = 0.04 -- dodge, parry and block for every point of defense above the usual five a level

-- The game's numbers for weapon types -> the skill.
local SKILL = { [0] = "kax", "kta", "kbo", "kgu", "kma", "ktm", "kpo", "ksw", "kts", [10] = "kst", [13] = "kfi", [15] = "kda", [18] = "kcr" }

-- First spell of a talent -> what it does: { code, for each point (or a list with the total for each number of points), what it takes }.
-- A code with % is a share of that total, "item%" of the armor on items, "form" attack power per level in forms, "cast" the part of the
-- mana from spirit that keeps coming while casting. What it takes: a role or spec (see wearer in Window.lua), a weapon skill or a shield.
local TALENTS = {
  -- Warrior
  [16462] = { { "par", 1 } }, [12320] = { { "cr", 1 } }, [12298] = { { "blo", 1, "shield" } }, [12297] = { { "def", 2 } }, [12299] = { { "item%", 2 } },
  [12700] = { { "cr", 1, "kax kta" } }, [12165] = { { "cr", 1, "kpo" } },
  -- Paladin
  [20262] = { { "str%", 2 } }, [20257] = { { "int%", 2 } }, [20189] = { { "hit", 1 } }, [20143] = { { "item%", 2 } }, [20096] = { { "def", 2 } },
  [20148] = { { "bv%", 10, "shield" } }, [20060] = { { "par", 1 } }, [20117] = { { "cr", 1 } }, [5923] = { { "scr", 1 } },
  -- Hunter; crit is that of shots
  [19295] = { { "par", 1 } }, [19426] = { { "cr", 1 } }, [19255] = { { "hp%", 2 } }, [19290] = { { "hit", 1 } }, [19370] = { { "cr", 1 } }, [19168] = { { "agi%", 3 } },
  -- Rogue
  [14138] = { { "cr", 1 } }, [13712] = { { "dod", 1 } }, [13713] = { { "par", 1 } }, [13705] = { { "hit", 1 } }, [30902] = { { "ap%", 2 } },
  [13706] = { { "cr", 1, "kda" } }, [13707] = { { "cr", 1, "kfi" } }, [30919] = { { "skill", { 3, 5 }, "ksw kfi kda" } },
  -- Priest
  [14521] = { { "cast", 5 } }, [18551] = { { "mana%", 2 } }, [18544] = { { "scr", 1, "caster" } }, [14889] = { { "scr", 1, "heal" } }, [14901] = { { "spirit", 5 } },
  [15260] = { { "shit", 2, "Shadow" } },
  -- Shaman
  [17485] = { { "mana%", 1 } }, [16253] = { { "blo", 1, "shield" }, { "bv%", 5, "shield" } }, [16255] = { { "cr", 1 } }, [16254] = { { "dod", 1 } }, [16252] = { { "item%", 2 } },
  [16268] = { { "parry", 1 } }, [16180] = { { "hit", 1 }, { "shit", 1 } }, [16041] = { { "scr", { 1, 2, 3, 4, 6 }, "Elemental" } }, [16194] = { { "scr", 1 } },
  -- Mage
  [29441] = { { "resist", 2 } }, [18462] = { { "cast", 5 } }, [11232] = { { "mana%", 2 } }, [15058] = { { "scr", 1 } }, [28574] = { { "intellect", 50 } },
  [11115] = { { "scr", 2, "Fire" } }, [29438] = { { "shit", 2 } },
  -- Warlock
  [18697] = { { "sta%", 3 }, { "spi%", -1 } }, [18130] = { { "scr", 1 } },
  -- Druid
  [16929] = { { "item%", 2 } }, [17003] = { { "int%", 4 }, { "sta%", 4, "bear" }, { "str%", 4, "cat" } }, [16942] = { { "cr", 2, "cat bear" } },
  [16972] = { { "form", 0.5, "cat bear" } }, [17007] = { { "cr", 3, "cat bear" } }, [17106] = { { "cast", 5 } }, [17002] = { { "dod", 2, "cat" } },
}
GG.TALENT_STATS = TALENTS

-- What the forms add at level 60: attack power, health and armor as a share of what is on the items.
local FORMS = { cat = { "Cat Form", 120, 0, 0 }, bear = { "Dire Bear Form", 180, 1240, 3.6 } }

-- Strength, agility, stamina, intellect and spirit without gear. In GameData.lua only the steps per level are kept.
local function baseStats(race, class, level)
  local text = GG.BASE[race * 100 + class]
  if not text or level < 1 or level > 60 then return nil end
  local first, steps = string.match(text, "^([^;]+);(.*)$")
  local out = {}
  for value in string.gmatch(first, "%d+") do out[_len(out) + 1] = tonumber(value) end
  for l = 2, level do
    for i = 1, 5 do out[i] = out[i] + string.byte(steps, (l - 2) * 5 + i) - 107 end
  end
  return out
end

local function baseLife(class, level) -- health and mana
  local text = GG.LIFE[class]
  local health, mana = string.match(text and GG.split(text, ";")[level] or "", "^(%d+) (%d+)$")
  if health then return { tonumber(health), tonumber(mana) } end
end

-- The skill of the weapon in a slot, such as "ksw", or nil.
function GG.weaponSkill(g)
  local item = g and GG.item(g[1])
  return item and item[5] == 2 and SKILL[item[6]] or nil
end

-- What the player's talents do for this gear in this role, as { code -> { { talent, value }, ... } }; nil when their talents aren't known.
-- The second value is true when a popular build stands in for them, which is a choice in the options.
local function talentStats(m, who, skill, shield)
  local points = m.talents and GG.readTalents(m.class, m.talents.text)
  local estimated = not points and GG.settings.estimates == true
  if estimated then points = GG.estimatedTalents(m, who) end
  if not points then return nil end
  local out = {}
  for i, tree in ipairs(GG.treesOf(m.class)) do
    for j, talent in ipairs(tree) do
      local count = points[i][j]
      for _, does in ipairs(count > 0 and TALENTS[talent[4][1]] or {}) do
        local fits = not does[3]
        for need in string.gmatch(does[3] or "", "%S+") do fits = fits or need == who.role or need == who.spec or need == skill or need == "shield" and shield end
        if fits then
          out[does[1]] = out[does[1]] or {}
          table.insert(out[does[1]], { GetSpellInfo(talent[4][count] or talent[4][_len(talent[4])]) or "Talent", type(does[2]) == "table" and does[2][count] or does[2] * count })
        end
      end
    end
  end
  return out, estimated
end

-- Adds it all to r, the outcome of GG.stats. add(code, value, source, kind) with kind "base" or "talent"; armor is what the items themselves have.
-- who is the outcome of wearer in Window.lua; without it druids are in no form.
function GG.addTotals(m, gear, r, add, armor, who)
  who = who or {}
  local class, race, level = CLASSES[m.class], RACES[m.race], m.level
  local base = class and race and baseStats(race, class, level)
  local life = class and baseLife(class, level)
  r.known = base and life and true or false
  if not r.known then return end
  local t, first = r.total, "Level " .. level .. " " .. m.race .. " " .. m.class
  local shield = gear[17] and GG.item(gear[17][1])[4] == "INVTYPE_SHIELD"
  local skill = GG.weaponSkill(gear[m.class == "Hunter" and 18 or 16])
  local form = m.class == "Druid" and level == 60 and FORMS[who.role or ""]
  local talents, estimated = talentStats(m, who, skill, shield)
  r.talents, r.estimated = talents ~= nil, estimated

  local function gain(code, as) -- the talents that add to a stat
    for _, source in ipairs(talents and talents[code] or {}) do add(as or code, source[2], source[1], "talent") end
  end
  local function share(code) -- those that raise it by a part of what it is now
    for _, source in ipairs(talents and talents[code .. "%"] or {}) do
      add(code, math.floor(t[code] * (1 + source[2] / 100) + 1e-6) - t[code], source[1], "talent")
    end
  end

  for i, code in ipairs(ATTRIBUTES) do add(code, base[i], first, "base") end
  if m.race == "Human" then add("spi", math.floor(t.spi * 0.05), "Human racial", "base") end
  if m.race == "Gnome" then add("int", math.floor(t.int * 0.05), "Gnome racial", "base") end
  for _, code in ipairs(ATTRIBUTES) do share(code) end

  -- The armory shows these two classes with slightly different numbers at the highest levels than the table has.
  if m.class == "Priest" and level >= 56 or m.class == "Mage" and level == 60 then life = { life[1] + 10, life[2] - 60 } end
  add("hp", life[1], first, "base")
  add("hp", math.min(t.sta, 20) + math.max(t.sta - 20, 0) * 10, "Stamina", "base")
  if form then add("hp", form[3], form[1], "base") end
  if m.race == "Tauren" then add("hp", math.floor(t.hp * 0.05), "Tauren racial", "base") end
  share("hp")
  if life[2] > 0 then
    add("mana", life[2], first, "base")
    add("mana", math.min(t.int, 20) + math.max(t.int - 20, 0) * 15, "Intellect", "base")
    share("mana")
  end

  add("ar", t.agi * 2, "Agility", "base")
  for _, source in ipairs(talents and talents["item%"] or {}) do
    local more = math.floor(armor * source[2] / 100 + 1e-6)
    add("ar", more, source[1], "talent")
    armor = armor + more
  end
  if form then add("ar", math.floor(armor * form[4]), form[1], "base") end
  for _, source in ipairs(talents and talents.intellect or {}) do add("ar", math.floor(t.int * source[2] / 100), source[1], "talent") end

  local c, str, agi = m.class, t.str, t.agi
  local melee, ranged
  if c == "Warrior" or c == "Paladin" then melee = level * 3 + str * 2 - 20
  elseif c == "Rogue" or c == "Hunter" then melee = level * 2 + str + agi - 20
  elseif c == "Shaman" then melee = level * 2 + str * 2 - 20
  elseif c == "Druid" then melee = str * 2 - 20 + (who.role == "cat" and form and agi or 0)
  else melee = str - 10 end
  if c == "Hunter" then ranged = level * 2 + agi * 2 - 10
  elseif c == "Warrior" or c == "Rogue" then ranged = level + agi - 10 end
  r.ranged = ranged and true or false
  -- "ap" on gear counts for melee and ranged, "rap" only for ranged and "fap" only in forms.
  local both = r.gear.ap or 0
  add("ap", melee, "Base stats", "base")
  if form then
    add("ap", form[2], form[1], "base")
    add("ap", r.gear.fap or 0, "Feral AP")
    for _, source in ipairs(talents and talents.form or {}) do add("ap", source[2] * level, source[1], "talent") end
  end
  share("ap")
  if ranged then add("rap", ranged, "Base stats", "base"); add("rap", both, "Gear AP") end

  if RACE_RESISTANCE[m.race] then add(RACE_RESISTANCE[m.race], 10, m.race .. " racial", "base") end
  for _, code in ipairs({ "rfi", "rna", "rfr", "rsh", "rar" }) do gain("resist", code) end

  -- Chances. How much agility or intellect a percent takes is only known here for level 60.
  gain("hit")
  gain("shit")
  if c == "Hunter" then add("hit", r.gear.rhit or 0, "Scope") end
  add("def", level * 5, first, "base")
  gain("def")
  local guard = (t.def - level * 5) * DEFENSE
  local parry = PARRY[c] or talents and talents.parry
  gain("cr")
  gain("scr")
  gain("dod")
  if m.race == "Night Elf" then add("dod", 1, "Night Elf racial", "base") end
  if parry then
    add("par", 5, first, "base")
    gain("par")
    add("par", guard, "Defense")
  end
  if shield then
    add("blo", 5, first, "base")
    gain("blo")
    add("blo", guard, "Defense")
    add("bv", math.floor(str / 20), "Strength", "base")
    share("bv")
  end
  add("dod", guard, "Defense")
  local k = CHANCES[c]
  r.chances = level == 60 -- whether these are totals
  if r.chances then
    add("cr", k[1], first, "base")
    add("cr", agi / k[2], "Agility", "base")
    add("dod", k[3], first, "base")
    add("dod", agi / k[4], "Agility", "base")
    if k[5] then
      add("scr", k[5], first, "base")
      add("scr", t.int / k[6], "Intellect", "base")
      -- Mana every 5 seconds: what spirit gives stops while casting, unless a talent lets a part of it through.
      local spirit = (t.spi * k[7] + k[8]) * 2.5
      for _, source in ipairs(talents and talents.cast or {}) do add("mpf", spirit * source[2] / 100, source[1], "talent") end
      add("reg", spirit, "Spirit", "base")
      add("reg", r.gear.mpf or 0, "Gear MP/5")
    end
  end
  for _, source in ipairs(talents and talents.spirit or {}) do add("sp", math.floor(t.spi * source[2] / 100), source[1], "talent") end

  -- Skill with the weapons in hand, and what they do to someone without armor when nothing but time counts: damage a second.
  for _, slot in ipairs({ 16, 17, 18 }) do
    local code = GG.weaponSkill(gear[slot])
    if code and not (form and slot < 18) and (t[code] or 0) < level * 5 then
      add(code, level * 5, first, "base")
      add(code, (RACE_SKILL[m.race] or {})[code] or 0, m.race .. " racial", "base")
      if string.find("ksw kfi kda", code, 1, true) then gain("skill", code) end
    end
    local weapon = r.weapons[slot]
    if weapon and weapon.dps and not form and (slot < 18 or ranged) then
      local name, own = ({ "main", "off", "shot" })[slot - 15], slot == 17 and 0.5 or 1
      add(name, weapon.dps * own, "Weapon", slot == 17 and "base" or nil)
      add(name, (slot == 18 and t.rap or t.ap) / 14 * own, slot == 18 and "Ranged AP" or "AP", "base")
      local extra = slot == 18 and t.rwd or t.wd
      if extra and weapon.wsp then add(name, extra / weapon.wsp * own, "Damage") end
    end
  end
  r.skill = not form and skill or nil
end
