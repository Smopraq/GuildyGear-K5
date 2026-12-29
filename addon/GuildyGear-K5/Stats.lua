-- The middle of the gear page: everything a player's gear gives, stats on the left and effects on the right, for the set on screen.
-- Items are described with codes such as { "str", 17 }, read from their tooltips (GG.scan in Items.lua).
local _, GG = ...

local ATTRIBUTES, RESISTANCES = { "str", "agi", "sta", "int", "spi" }, { "rfi", "rna", "rfr", "rsh", "rar" }
local SCHOOLS = { "dfi", "dfr", "dar", "dsh", "dna", "dho" }
local SKILLS = { kax = "Axes", kta = "2H axes", ksw = "Swords", kts = "2H swords", kma = "Maces", ktm = "2H maces",
  kpo = "Polearms", kda = "Daggers", kbo = "Bows", kgu = "Guns", kcr = "Crossbows", kfi = "Fists", kst = "Staves" }

-- Enchants arrive as the armory's text, such as "Strength +9" or "Defense +7/Stamina +10". Lower case, without number.
local ENCHANTS = { ["all stats"] = ATTRIBUTES, strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
  ["all resistances"] = RESISTANCES, ["fire resistance"] = "rfi", ["nature resistance"] = "rna", ["frost resistance"] = "rfr",
  ["shadow resistance"] = "rsh", ["arcane resistance"] = "rar", ["reinforced armor"] = "ar", armor = "ar", hp = "hp", health = "hp", mana = "mana",
  ["healing spells"] = "heal", ["healing and spell damage"] = "sp", ["spell damage and healing"] = "sp", ["spell damage"] = "sp",
  ["fire damage"] = "dfi", ["frost damage"] = "dfr", ["shadow damage"] = "dsh", ["frost spell damage"] = "dfr", ["fire spell damage"] = "dfi", ["shadow spell damage"] = "dsh",
  ["attack power"] = "ap", ["ranged attack power"] = "rap", ["weapon damage"] = "wd", ["attack speed"] = "haste", ["counterweight attack speed"] = "haste",
  hit = "hit", ["spell hit"] = "shit", dodge = "dod", block = "blo", blocking = "blo", ["block value"] = "bv", defense = "def", ["mana every sec"] = "mpf", ["mana regen"] = "mpf", ["scope damage"] = "rwd" }

-- What the enchants without a plain stat do.
local ENCHANT_TEXT = {
  crusader = "Crusader: +100 Strength 15 sec, heals 75-125",
  ["fiery weapon"] = "Fiery Weapon: 40 fire damage",
  lifestealing = "Lifestealing: steals life",
  ["unholy weapon"] = "Unholy Weapon: lowers melee damage",
  demonslaying = "Demonslaying: stuns demons",
}

local function enchantCodes(text, slot)
  local out = {}
  for _, part in ipairs(GG.split(text, "/")) do
    local _, _, value = string.find(part, "%+(%d+)")
    local name = string.gsub(string.lower(part), "every 5 sec", "every sec")
    name = string.gsub(string.gsub(name, "%+%d+%%?", " "), "[()%.]", " ")
    name = string.gsub(string.gsub(string.gsub(name, "%s+", " "), "^ ", ""), " $", "")
    local code = ENCHANTS[name]
    if not (code and value) then return nil end
    if code == "hit" and slot == 18 then code = "rhit" end -- a scope only helps the ranged weapon
    if type(code) == "string" then code = { code } end
    for _, c in ipairs(code) do table.insert(out, { c, tonumber(value) }) end
  end
  return out
end

-- Everything gear gives a player. total[code]; from[code] = list of { source, value, kind }; effects = list of { item, text, gear };
-- sets = list of { name, worn, size, { { pieces, text }, ... }, { the worn pieces } }; weapons[slot] = { min, max, speed, dps };
-- gear[code] = the part of the total that is on the gear. who: see GG.addTotals.
function GG.stats(m, gear, who)
  local r = { total = {}, from = {}, effects = {}, sets = {}, weapons = {}, gear = {} }
  local armor = 0 -- on the items themselves
  local function add(code, value, source, kind)
    if value == 0 then return end
    r.total[code] = (r.total[code] or 0) + value
    r.from[code] = r.from[code] or {}
    table.insert(r.from[code], { source, value, kind })
  end
  local setWorn, setOrder, counted = {}, {}, {}
  for slot = 1, 19 do
    local g = gear[slot]
    if g then
      local name = GetItemInfo(GG.itemLink(g, true)) or GG.item(g[1])[1] -- with its suffix, "of the Monkey"
      local item = GG.scan(g)
      if item.loading and slot ~= 4 and slot ~= 19 then r.loading = true end
      for _, c in ipairs(item.codes) do
        add(c[1], c[2], name)
        if c[1] == "ar" then armor = armor + c[2] end
      end
      for _, text in ipairs(item.effects) do r.effects[#r.effects + 1] = { name, text, g } end
      if item.set then
        local id = item.set.id
        if not setWorn[id] then setWorn[id] = { 0, item.set, {} }; setOrder[#setOrder + 1] = id end
        if not counted[g[1]] then setWorn[id][1] = setWorn[id][1] + 1; counted[g[1]] = true; table.insert(setWorn[id][3], g) end
      end
      if slot >= 16 and slot <= 18 and item.weapon.wmax then r.weapons[slot] = item.weapon end
      if g[2] ~= "" then
        local codes = enchantCodes(g[2], slot)
        if codes then for _, c in ipairs(codes) do add(c[1], c[2], name .. " (enchant)") end
        else table.insert(r.effects, { name .. " (enchant)", ENCHANT_TEXT[string.lower(g[2])] or g[2], g }) end
      end
    end
  end
  for _, id in ipairs(setOrder) do
    local worn, set, lines = setWorn[id][1], setWorn[id][2], {}
    for _, bonus in ipairs(set.bonuses) do
      lines[#lines + 1] = { bonus[1], bonus[2], bonus[3] }
      if worn >= bonus[1] then
        for _, c in ipairs(bonus[3]) do add(c[1], c[2], set.name .. " (" .. bonus[1] .. " pieces)") end
      end
    end
    r.sets[#r.sets + 1] = { set.name, worn, set.size, lines, setWorn[id][3] }
  end
  for code, value in pairs(r.total) do r.gear[code] = value end

  GG.addTotals(m, gear, r, add, armor, who)
  return r
end

-- What a piece in a slot does for its set: how many of the set would be worn with it, the size, and whether that brings a bonus the gear doesn't have now.
function GG.setWith(gear, slot, g)
  local set = GG.scan(g).set
  if not set then return nil end
  local ids, before, now = {}, 0, 1
  for s = 1, 19 do
    local worn = gear[s]
    if worn and not ids[worn[1]] and worn[1] ~= g[1] then
      ids[worn[1]] = true
      local other = GG.scan(worn).set
      if other and other.id == set.id then before = before + 1; if s ~= slot then now = now + 1 end end
    end
  end
  local gain = false
  for _, bonus in ipairs(set.bonuses) do gain = gain or bonus[1] > before and bonus[1] <= now end
  return now, set.size, gain
end

-- The window part --------------------------------------------------------------------------------------------------
-- Less is more: per role three large numbers, six small ones and the resistances. What else helps the role is folded under "More",
-- what doesn't isn't shown at all. Icons instead of words; the name is in the hover, with what the number is made of.

local PAGES, WIDTH, HEIGHT = { "Gear", "Talents", "Wishlist" }, 556, 403
local SHEET, RIGHT, WIDE = 335, 316, 224 -- how high the stats are, where the enchants start (past the second column of icons) and how wide those are
local ARM, ARMS, FOLD, LINE = 35, 10, 26, 23 -- the height of a weapon and how many are in sight, the height of a bar that folds and of an enchant
local SIDES = { "Enchants", "Weapons" } -- the tabs of the card on the right
local page, side, scroll, player, view, result = "Gear", "Enchants", 0, nil, nil, nil
local moreOpen = false -- folded until it is clicked
local panel, partial, tabs, sides, large, small, resists, rest, more, marks, setRows, arms, window, inside
local draw, kit

-- { label, codes to add up, kind, label for who casts, label for who fights }: kind "%" is a percentage, "+" a bonus, "" a total.
local ROWS = {
  str = { "Strength", { "str" }, "" }, agi = { "Agility", { "agi" }, "" }, sta = { "Stamina", { "sta" }, "" },
  int = { "Intellect", { "int" }, "" }, spi = { "Spirit", { "spi" }, "" }, hp = { "Health", { "hp" }, "" }, mana = { "Mana", { "mana" }, "" },
  ar = { "Armor", { "ar" }, "" }, def = { "Defense", { "def" }, "" }, dod = { "Dodge", { "dod" }, "%" }, par = { "Parry", { "par" }, "%" },
  blo = { "Block", { "blo" }, "%" }, bv = { "Block value", { "bv" }, "" }, hpf = { "HP/5", { "hpf" }, "" },
  ap = { "AP", { "ap" }, "" }, rap = { "Ranged AP", { "rap" }, "" }, fap = { "Feral AP", { "fap" }, "" },
  cr = { "Crit", { "cr" }, "%", "Melee crit" }, hit = { "Hit", { "hit" }, "%", "Melee hit" }, rhit = { "Ranged hit", { "rhit" }, "%" },
  haste = { "Haste", { "haste" }, "%" }, wd = { "Damage", { "wd" }, "+", "Melee" }, rwd = { "Ranged", { "rwd" }, "+" },
  main = { "DPS", { "main" }, "", "Melee DPS" }, off = { "Offhand", { "off" }, "" }, shot = { "Ranged DPS", { "shot" }, "" },
  sp = { "Damage", { "sp", "sd" }, "", nil, "Spells" }, heal = { "Healing", { "sp", "heal" }, "" }, scr = { "Crit", { "scr" }, "%", nil, "Spell crit" },
  shit = { "Hit", { "shit" }, "%", nil, "Spell hit" }, pen = { "Penetration", { "pen" }, "" }, mpf = { "MP/5", { "mpf" }, "" }, reg = { "Regen", { "reg" }, "" },
  dfi = { "Fire", { "sp", "sd", "dfi" }, "" }, dfr = { "Frost", { "sp", "sd", "dfr" }, "" }, dar = { "Arcane", { "sp", "sd", "dar" }, "" },
  dsh = { "Shadow", { "sp", "sd", "dsh" }, "" }, dna = { "Nature", { "sp", "sd", "dna" }, "" }, dho = { "Holy", { "sp", "sd", "dho" }, "" },
  rfi = { "Fire", { "rfi" }, "" }, rna = { "Nature", { "rna" }, "" }, rfr = { "Frost", { "rfr" }, "" }, rsh = { "Shadow", { "rsh" }, "" }, rar = { "Arcane", { "rar" }, "" },
}
for code, name in pairs(SKILLS) do ROWS[code] = { name, { code }, "" } end

-- What the hover calls them where the short word isn't enough.
local FULL = { rfi = "Fire resist", rna = "Nature resist", rfr = "Frost resist", rsh = "Shadow resist", rar = "Arcane resist", dfi = "Fire damage", dfr = "Frost damage", dar = "Arcane damage",
  dsh = "Shadow damage", dna = "Nature damage", dho = "Holy damage", sp = "Spell damage", scr = "Spell crit", shit = "Spell hit", off = "Offhand DPS", ap = "Attack power", rap = "Ranged attack power" }
-- The game's own icon for each of them.
local ICONS = { str = "Spell_Nature_Strength", agi = "Spell_Holy_BlessingOfAgility", sta = "Spell_Nature_UnyeildingStamina", int = "Spell_Holy_MagicalSentry",
  spi = "Spell_Holy_DivineSpirit", hp = "INV_Potion_54", mana = "INV_Potion_76", ar = "INV_Chest_Plate16", def = "Ability_Warrior_DefensiveStance",
  dod = "Spell_Nature_Invisibilty", par = "Ability_Parry", blo = "Ability_Defend", bv = "INV_Shield_05", hpf = "Spell_Nature_Regeneration",
  ap = "Ability_Warrior_BattleShout", rap = "Ability_Hunter_AimedShot", fap = "Ability_Hunter_Pet_Cat", cr = "Ability_CriticalStrike", scr = "Ability_CriticalStrike",
  hit = "Ability_Marksmanship", shit = "Ability_Marksmanship", rhit = "Ability_Hunter_EagleEye", haste = "Spell_Nature_Bloodlust",
  wd = "Ability_MeleeDamage", rwd = "Ability_Hunter_SniperShot", main = "Ability_MeleeDamage", off = "Ability_DualWield", shot = "INV_Weapon_Bow_07",
  sp = "INV_Misc_Orb_05", heal = "Spell_Holy_Heal", pen = "Spell_Shadow_ManaBurn", mpf = "Spell_Holy_SealOfWisdom", reg = "Spell_Nature_ManaRegenTotem",
  dfi = "Spell_Fire_FlameBolt", dfr = "Spell_Frost_FrostBolt02", dar = "Spell_Nature_StarFall", dsh = "Spell_Shadow_ShadowBolt", dna = "Spell_Nature_Lightning", dho = "Spell_Holy_HolyBolt",
  kax = "INV_Axe_01", kta = "INV_Axe_01", ksw = "INV_Sword_27", kts = "INV_Sword_27", kma = "INV_Mace_01", ktm = "INV_Hammer_05", kpo = "INV_Spear_06",
  kda = "INV_Weapon_ShortBlade_05", kbo = "INV_Weapon_Bow_07", kgu = "INV_Weapon_Rifle_01", kcr = "INV_Weapon_Crossbow_02", kfi = "INV_Gauntlets_04", kst = "INV_Staff_08",
  rfi = "Spell_Fire_FireArmor", rna = "Spell_Nature_ResistNature", rfr = "Spell_Frost_FrostWard", rsh = "Spell_Shadow_AntiShadow", rar = "Spell_Nature_StarFall" }
local SLOT_ICONS = { "INV_Helmet_20", "INV_Misc_Rune_01", "INV_Shoulder_26", nil, "INV_Chest_Chain", "INV_Chest_Plate16", "INV_Pants_09", "INV_Boots_09", "INV_Bracer_19",
  "INV_Gauntlets_04", "INV_Misc_Orb_05", "INV_Misc_Orb_05", "INV_Misc_Gem_Pearl_04", "INV_Misc_Gem_Pearl_04", "INV_Misc_Cape_18", "INV_Sword_04", "INV_Weapon_ShortBlade_05", "INV_Weapon_Bow_07" }

-- What counts for each role (see wearer in Window.lua): the three large numbers, the six small ones, and what is under "More" when there is any of it.
-- "school" is the magic the gear is best in, "skill" that of the weapon in hand.
local ROLES = {
  heal = { "heal mpf scr", "int spi sta hp mana reg", "ar sp" },
  caster = { "school shit scr", "int spi sta hp mana reg", "pen mpf sp dfi dfr dsh dar dna dho ar" },
  dps = { "ap hit cr", "agi str sta hp ar main", "off skill haste wd dod par mana int mpf sp" },
  cat = { "ap hit cr", "agi str sta hp ar dod", "haste mana int mpf" },
  ranged = { "rap hit cr", "agi int sta hp mana shot", "skill haste rwd mpf ar dod" },
  tank = { "hp ar def", "sta dod par blo bv hit", "str agi cr ap skill main haste hpf mana int sp mpf" },
  bear = { "hp ar dod", "sta agi str def hit cr", "ap haste hpf mana int" },
}

local function trim(value, places) -- 12, 4.5
  local text = string.format("%." .. (places or 1) .. "f", value)
  return (string.gsub(string.gsub(text, "(%..-)0+$", "%1"), "%.$", ""))
end

local function sum(from, codes)
  local n = 0
  for _, c in ipairs(codes) do n = n + (from[c] or 0) end
  return n
end

local function casts() return view.who.role == "caster" or view.who.role == "heal" end
local SHOOTS = { shot = "DPS", main = "Melee DPS", ap = "Melee AP" }
local function nameOf(code) return view.who.role == "ranged" and SHOOTS[code] or casts() and ROWS[code][4] or not casts() and ROWS[code][5] or ROWS[code][1] end

local function valueText(r, code)
  local row = ROWS[code]
  local value = sum(r.total, row[2])
  local text = trim(value, row[3] == "%" and 1 or 0)
  if row[3] == "+" or not r.known then text = (value > 0 and "+" or "") .. text end
  return text .. (row[3] == "%" and "%" or ""), value
end

-- The school of magic with the highest total, which is the spell power that is shown. When several have the same it is that of the spec.
local SPEC_SCHOOL = { Frost = "dfr", Fire = "dfi", ["SM/Ruin"] = "dsh", Shadow = "dsh", Elemental = "dna" }
local function bestSchool(r)
  local best = SPEC_SCHOOL[view.who.spec or ""] or player.class == "Shaman" and (r.total.dna or 0) > 0 and "dna" or "sp"
  local most = best == "sp" and 0 or r.total[best] or 0
  for _, school in ipairs(SCHOOLS) do if (r.total[school] or 0) > most then best, most = school, r.total[school] end end
  return best
end
local function isSchool(code) return code == "sp" or ROWS[code][2][3] == code end -- "sp" is that of every school

-- The codes of the three large and the six small numbers, and of what is folded.
local function summary(r)
  local who = view.who
  local role = ROLES[who.role] or ROLES.dps
  local function codes(text)
    local out = {}
    for code in string.gmatch(text, "%S+") do out[#out + 1] = code == "school" and bestSchool(r) or code == "skill" and (r.skill or "dod") or code end
    return out
  end
  local first, second, others, seen, out = codes(role[1]), codes(role[2]), codes(role[3]), {}, {}
  if who.fire then table.insert(others, 1, first[3]); first[3] = "rfi" end -- the number such a set is for
  for _, list in ipairs({ first, second }) do for _, code in ipairs(list) do seen[code] = true end end
  local usual, best = player.level * 5, sum(r.total, ROWS.sp[2]) -- defense and weapon skills of everyone; the damage of every spell
  for _, code in ipairs(others) do
    local _, value = valueText(r, code)
    local bare = value == 0 or code == "wd" and r.total.main or code == "rwd" and r.total.shot or SKILLS[code] and value == usual and code ~= r.skill
      or code ~= "sp" and string.sub(code, 1, 1) == "d" and #code == 3 and ROWS[code][2][3] == code and value == best -- a school without anything of its own
      or (code == "int" or code == "mpf") and (r.total.mana or 0) == 0 or code == "sp" and seen[bestSchool(r)] and value == sum(r.total, ROWS[bestSchool(r)][2])
    if not seen[code] and not bare then seen[code] = true; out[#out + 1] = code end
  end
  return first, second, out
end

-- What a number is made of: the character itself, the gear in green, the talents in gold.
local GOLD, GREEN = { 0.86, 0.69, 0.25 }, { 0.38, 0.8, 0.57 }
local function showSources(owner, code, power) -- power: it is shown as the spell power
  if not result or not code then return end
  local row, text = ROWS[code], (valueText(result, code))
  local name = FULL[code] or row[1]
  if power then name = "Spell power" .. (code ~= "sp" and (result.total[code] or 0) > 0 and " (" .. row[1] .. ")" or "") end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine(name, text, 1, 1, 1, 1, 1, 1)
  local places, sign = row[3] == "%" and 2 or 1, row[3] == "%" and "%" or ""
  for _, kind in ipairs({ "base", "gear", "talent" }) do
    local c = kind == "base" and kit.soft or kind == "talent" and GOLD or GREEN
    for _, part in ipairs(row[2]) do
      for _, s in ipairs(result.from[part] or {}) do
        if (s[3] or "gear") == kind then GameTooltip:AddDoubleLine(s[1], (s[2] > 0 and "+" or "") .. trim(s[2], places) .. sign, 0.75, 0.79, 0.86, c[1], c[2], c[3]) end
      end
    end
  end
  if not result.talents or result.estimated then GameTooltip:AddDoubleLine("Talents", result.talents and "Estimated" or "Unknown", 0.75, 0.79, 0.86, 1, 0.77, 0.24) end
  GameTooltip:Show()
end

-- An icon with its number. style "large": the number and a word under the icon; "named": the number next to it with a word under that,
-- so there is no doubt what the picture stands for; or else only the number next to it.
local NAMED = { str = "Str", agi = "Agi", sta = "Sta", int = "Int", spi = "Spi", hp = "Health", mana = "Mana", ar = "Armor", reg = "Regen", main = "DPS", shot = "DPS",
  dod = "Dodge", par = "Parry", blo = "Block", bv = "Value", hit = "Hit", def = "Def", cr = "Crit", scr = "Crit", ap = "AP", off = "Offhand", haste = "Haste",
  wd = "Damage", rwd = "Ranged", pen = "Pen", mpf = "MP/5", hpf = "HP/5" }
for code in pairs(SKILLS) do NAMED[code] = "Skill" end -- the picture says of which weapon
local function statOf(parent, size, width, style)
  local stat = CreateFrame("Button", nil, parent)
  local tall = style == "large" and 78 or style == "named" and size + 8 or size + 4
  stat:SetWidth(width)
  stat:SetHeight(tall)
  stat.hover = kit.round(stat, "BACKGROUND", 0, 0, 0, width, tall, 3, { 1, 1, 1 }, 0.08)
  stat.hover:Hide()
  if style == "large" then
    stat.tile = kit.iconTile(stat, "ARTWORK", (width - size) / 2, -2, size, 1)
    stat.value = kit.label(stat, 24, 0, -size - 5, width, "CENTER")
    stat.word = kit.label(stat, 11, 0, -size - 32, width, "CENTER")
    stat.word:SetTextColor(unpack(kit.soft))
  elseif style == "named" then
    stat.tile = kit.iconTile(stat, "ARTWORK", 2, -4, size, 1)
    stat.value = kit.label(stat, 15, size + 7, 0, 45)
    stat.name = kit.label(stat, 11, size + 7, -17, 50)
    stat.name:SetTextColor(unpack(kit.soft))
  else
    stat.tile = kit.iconTile(stat, "ARTWORK", 2, -2, size, 1)
    stat.value = kit.label(stat, size > 20 and 15 or 13, size + (size > 16 and 7 or 5), size > 20 and -5 or size > 16 and -4 or -2, size > 16 and 45 or 26)
  end
  stat.tile:Color(kit.tone.hole[1], kit.tone.hole[2], kit.tone.hole[3])
  function stat:Put(x, y) stat:ClearAllPoints(); stat:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y) end
  function stat:Set(code)
    stat.code = code
    stat:SetShown(code ~= nil)
    if not code then return end
    local text, value = valueText(result, code)
    local light = value > 0 and kit.light or 0.45
    stat.tile.icon:SetTexture("Interface\\Icons\\" .. ICONS[code])
    stat.tile.icon:SetDesaturated(value <= 0)
    stat.tile.icon:SetVertexColor(light, light, light)
    stat.value:SetText(text)
    stat.value:SetTextColor(unpack(value > 0 and kit.ink or kit.off))
    if stat.name then stat.name:SetText(stat.bare and "" or NAMED[code] or nameOf(code)) end
  end
  stat:SetScript("OnEnter", function() stat.hover:Show(); showSources(stat, stat.code, stat.power) end)
  stat:SetScript("OnLeave", function() stat.hover:Hide(); GameTooltip:Hide() end)
  return stat
end

-- A bar that opens and folds what is under it: an arrow, a word and how many there are.
local function foldBar(parent, width, word, name, act)
  local button = CreateFrame("Button", name, parent)
  button:SetWidth(width)
  button:SetHeight(FOLD)
  kit.plate(button, "BACKGROUND", 0, 0, 0, width, FOLD, 3, kit.tone.card)
  button.hover = kit.round(button, "BORDER", 2, 0, 0, width, FOLD, 3, { 1, 1, 1 }, 0.08)
  button.hover:Hide()
  button.closed, button.opened = kit.glyph(button, "ARTWORK", "right", 7, -6, 14, unpack(kit.soft)), kit.glyph(button, "ARTWORK", "down", 7, -6, 14, unpack(kit.soft))
  kit.label(button, 12, 27, -5, 100):SetText(word)
  button.count = kit.label(button, 12, width - 60, -5, 50, "RIGHT")
  button.count:SetTextColor(unpack(kit.soft))
  function button:Turn(open, count)
    button.closed:SetShown(not open)
    button.opened:SetShown(open)
    button.count:SetText(count)
  end
  button:SetScript("OnEnter", function() button.hover:Show() end)
  button:SetScript("OnLeave", function() button.hover:Hide() end)
  button:SetScript("OnClick", act)
  return button
end

local function drawStats(r)
  local first, second, others = summary(r)
  local open = moreOpen and #others > 0
  -- Where everything is, from the top. Open it moves together, as much as the numbers under "More" need.
  local lines = math.ceil(#others / 3)
  local tall = lines > 4 and 24 or 30 -- with a word under each number; more than four lines only fit without
  local air = math.max(0, 120 - lines * tall)
  local top, mid, step, low, fold = 20, 137, 44, 250, SHEET - FOLD - 9
  if open then top, mid, step, low, fold = 6 + 0.1 * air, 91 + 0.25 * air, 32 + 0.1 * air, 157 + 0.6 * air, 180 + 0.8 * air end
  for i, stat in ipairs(large) do
    stat:Set(first[i])
    stat.power = casts() and isSchool(first[i])
    stat.word:SetText(first[i] == "rfi" and "Resist" or stat.power and "Spell power" or nameOf(first[i]))
    stat.value:SetTextColor(kit.vivid(unpack(kit.accent)))
    stat:Put(8 + (i - 1) * 72, -top)
  end
  for i, stat in ipairs(small) do
    stat:Set(second[i])
    stat:Put(10 + (i - 1) % 3 * 72, -mid - math.floor((i - 1) / 3) * step)
  end
  for i, code in ipairs(RESISTANCES) do
    resists[i]:Set(code)
    resists[i]:Put(8 + (i - 1) * 43.5, -low)
  end
  panel.under:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -math.floor((top + 78 + mid) / 2))
  panel.over:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -math.floor((mid + step + 32 + low) / 2))
  more:SetShown(#others > 0)
  more:Turn(open, #others)
  more:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -fold)
  local from = fold + FOLD + 5
  if lines > 1 and lines < 5 then tall = math.max(tall, math.min(36, math.floor((SHEET - 34 - from) / (lines - 1)))) end -- a little apart when there is room
  for i = 1, math.max(#others, #rest) do
    local stat = rest[i] or statOf(panel, 20, 70, "named")
    rest[i] = stat
    stat.bare = lines > 4
    stat:Set(open and others[i] or nil)
    stat:Put(10 + (i - 1) % 3 * 72, -from - math.floor((i - 1) / 3) * tall)
  end
  partial:SetText(r.known and "" or "Partial")
end

-- text cut into lines of at most limit letters
local function wrap(text, limit)
  local out = {}
  while string.len(text) > limit do
    local cut = limit + 1
    while cut > 1 and string.sub(text, cut, cut) ~= " " do cut = cut - 1 end
    if cut == 1 then cut = limit end
    out[#out + 1] = string.gsub(string.sub(text, 1, cut), " $", "")
    text = string.sub(text, cut + 1)
  end
  out[#out + 1] = text
  return table.concat(out, "\n"), #out
end

-- The game's own words, only shorter where that loses nothing.
local function short(text)
  text = string.gsub(string.gsub(text, "^Equip: ", ""), " ?%(Proc chance: [^)]*%)", "")
  text = string.gsub(text, "%((%d+) Min, (%d+) Sec Cooldown%)", "(%1m %2s)")
  text = string.gsub(text, "%((%d+) (%a)%a+ Cooldown%)", function(n, unit) return "(" .. n .. string.lower(unit) .. ")" end)
  return (string.gsub(text, "%.$", ""))
end

-- What an enchant or a set bonus gives in a word or two: "+8 Agi", "Speed", "Crusader".
local BRIEF = { str = "Str", agi = "Agi", sta = "Sta", int = "Int", spi = "Spi", hp = "Health", mana = "Mana", ar = "Armor", rfi = "Fire", rna = "Nature", rfr = "Frost", rsh = "Shadow", rar = "Arcane",
  heal = "Heal", sp = "Spell", dfi = "Fire", dfr = "Frost", dsh = "Shadow", ap = "AP", rap = "AP", wd = "Dmg", rwd = "Dmg", haste = "Haste", hit = "Hit", rhit = "Hit", shit = "Hit", dod = "Dodge",
  blo = "Block", bv = "Block", def = "Def", mpf = "MP5" }
local BRIEF_TEXT = { ["minor speed increase"] = "Speed", ["minor mount speed increase"] = "Mount", ["mithril spurs"] = "Mount", ["fiery weapon"] = "Fiery", ["unholy weapon"] = "Unholy",
  ["weapon chain - immune disarm"] = "Chain" }
local function brief(codes)
  if #codes == #ATTRIBUTES and codes[1][1] == "str" then return "+" .. codes[1][2] .. " Stats" end
  if #codes == #RESISTANCES and codes[1][1] == "rfi" then return "+" .. codes[1][2] .. " Resist" end
  local out = {}
  for _, c in ipairs(codes) do
    if not BRIEF[c[1]] then return nil end
    out[#out + 1] = (c[2] > 0 and "+" or "") .. c[2] .. (ROWS[c[1]][3] == "%" and "%" or "") .. " " .. BRIEF[c[1]]
  end
  return out[1] and table.concat(out, "  ")
end

-- The picture of what an enchant does. The game has one and the same for all of them.
local EFFECT_ICONS = { crusader = "Spell_Holy_BlessingOfStrength", lifestealing = "Spell_Shadow_LifeDrain02", ["fiery weapon"] = "Spell_Fire_Immolation",
  ["icy chill"] = "Spell_Frost_FrostNova", ["unholy weapon"] = "Spell_Shadow_CurseOfMannoroth", demonslaying = "Spell_Holy_Excorcism", ["threat +2%"] = "Ability_Physical_Taunt",
  ["minor mount speed increase"] = "Ability_Mount_RidingHorse", ["herbalism +5"] = "Trade_Herbalism", ["mining +5"] = "Trade_Mining",
  subtlety = "Ability_Vanish", ["increased stealth"] = "Ability_Stealth" }
function GG.enchantIcon(text)
  local codes = enchantCodes(text)
  local name = codes and (#codes == #ATTRIBUTES and "Spell_Holy_GreaterBlessingofKings" or #codes == #RESISTANCES and "Spell_Magic_MageArmor" or ICONS[codes[1][1]])
  name = name or EFFECT_ICONS[string.lower(text)]
  return name and "Interface\\Icons\\" .. name
end

function GG.shortEnchant(text, slot)
  local codes = enchantCodes(text, slot)
  if codes then return brief(codes) or text end
  if BRIEF_TEXT[string.lower(text)] then return BRIEF_TEXT[string.lower(text)] end
  local name, value = string.match(text, "^(.-) ?(%+%d+%%?)$")
  return value and value .. " " .. name or text
end

-- Every set worn with at least two pieces as { set, name, bonuses, height }: only the bonuses that are active, the tooltip has the rest.
local function listOf(r)
  local out = {}
  for _, set in ipairs(r.sets) do
    local bonuses, count = {}, 0
    for _, bonus in ipairs(set[4]) do
      if set[2] >= bonus[1] then
        local text, n = wrap(bonus[3] and brief(bonus[3]) or short(bonus[2]), 33)
        bonuses[#bonuses + 1] = { bonus[1], text, count, n }
        count = count + n
      end
    end
    if set[2] > 1 or count > 0 then out[#out + 1] = { set = set, name = set[1], bonuses = bonuses, height = 54 + (count > 0 and count * 16 + 4 or 0) } end
  end
  return out
end

-- The enchants: a picture of the slot and the short text, or a red "Missing". The hover has the whole text and lights up the item.
-- Everything counts that can have one in this game: also shields and what shoots, but no belts, jewels, wands or books.
-- A piece nobody has seen worn yet may well have one: that is "Unknown".
local MARKED = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local CAN = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }
local SCOPED = { [2] = true, [3] = true, [18] = true } -- bows, guns and crossbows
local function canEnchant(slot, g)
  local item = GG.item(g[1])
  if item.loading then return false end
  if slot == 17 then return item[4] ~= "INVTYPE_HOLDABLE" end
  if slot == 18 then return item[5] == 2 and SCOPED[item[6]] == true end
  return CAN[slot] == true
end

-- What to show, as { slot, gear, state }, and how many are missing.
local function listMarks()
  local out, missing = {}, 0
  for _, slot in ipairs(MARKED) do
    local g = view.gear[slot]
    local state = g and (g[2] ~= "" and "has" or canEnchant(slot, g) and (g[4] and "unknown" or "missing"))
    if state then out[#out + 1] = { slot = slot, gear = g, state = state } end
    if state == "missing" then missing = missing + 1 end
  end
  return out, missing
end

local function markRow(index)
  local row = marks[index]
  if row then return row end
  row = CreateFrame("Button", nil, sides.Enchants)
  row:SetWidth(112)
  row:SetHeight(LINE - 1)
  row.red = kit.round(row, "BACKGROUND", 0, 0, 0, 112, LINE - 1, 3, { 0.31, 0.155, 0.175 })
  row.lit = kit.round(row, "BACKGROUND", 1, 0, 0, 112, LINE - 1, 3, { 1, 1, 1 }, 0.1)
  row.lit:Hide()
  row.tile = kit.iconTile(row, "ARTWORK", 3, -2, 18, 1)
  row.tile:Color(kit.tone.hole[1], kit.tone.hole[2], kit.tone.hole[3])
  row.text = kit.label(row, 13, 27, -3, 85)
  row:SetScript("OnEnter", function()
    row.lit:Show()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(kit.names[row.slot], 1, 1, 1)
    if row.state == "has" then GameTooltip:AddLine(ENCHANT_TEXT[string.lower(row.gear[2])] or row.gear[2], kit.hexColor(kit.hue.green))
    else GameTooltip:AddLine("No enchant", kit.hexColor(kit.hue.red)) end
    GameTooltip:Show()
    kit.lightSlots({ [row.gear[1]] = true })
  end)
  row:SetScript("OnLeave", function() row.lit:Hide(); GameTooltip:Hide(); kit.lightSlots() end)
  marks[index] = row
  return row
end

-- First the enchants there are, two to a line, a long one on a line of its own. Then, under the one word "Missing", the slots without one, by name.
-- What nobody has seen worn is one line with how many; its hover names them. room: how high all of it may be. Returns how high it is.
local HEAD = 22
local function drawMarks(list, room)
  local groups, plan, lines, heads, column = { has = {}, missing = {}, unknown = {} }, {}, 0, 0, 0
  for _, e in ipairs(list) do table.insert(groups[e.state], e) end
  local function lay(group, named)
    for _, e in ipairs(group) do
      e.text = named and kit.names[e.slot] or GG.shortEnchant(e.gear[2], e.slot)
      e.long = #e.text > 13
      if e.long and column == 1 then column, lines = 0, lines + 1 end
      plan[#plan + 1] = { e = e, column = column, line = lines, heads = heads }
      if column == 1 or e.long then column, lines = 0, lines + 1 else column = 1 end
    end
    column, lines = 0, lines + column
  end
  lay(groups.has)
  local missing = #groups.missing > 0 and { line = lines, heads = heads } or nil
  if missing then heads = heads + 1; lay(groups.missing, true) end
  local unknown = #groups.unknown > 0 and { line = lines, heads = heads } or nil
  if unknown then heads = heads + 1 end
  local step = math.max(LINE, math.min(LINE + 5, math.floor((room - heads * HEAD) / math.max(1, lines))))
  local function down(at) return 42 + at.line * step + at.heads * HEAD end
  for i = 1, math.max(#plan, #marks) do
    local row, p = markRow(i), plan[i]
    row:SetShown(p ~= nil)
    if p then
      local e = p.e
      local wide = e.long and 226 or 112
      row.slot, row.gear, row.state = e.slot, e.gear, e.state
      row.text:SetText(e.text)
      row.text:SetWidth(wide - 27)
      row:SetWidth(wide)
      row.lit:Resize(wide)
      row.red:SetShown(e.state == "missing")
      local shield = e.slot == 17 and GG.item(e.gear[1])[4] == "INVTYPE_SHIELD"
      row.tile.icon:SetTexture("Interface\\Icons\\" .. (shield and "INV_Shield_06" or SLOT_ICONS[e.slot]))
      row.tile.icon:SetVertexColor(kit.light, kit.light, kit.light)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT + p.column * 114, -down(p))
    end
  end
  sides.missing:SetShown(missing ~= nil)
  if missing then sides.missing:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT, -down(missing)) end
  sides.unknown:SetShown(unknown ~= nil)
  if unknown then
    sides.unknown:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT, -down(unknown))
    sides.unknown.count:SetText(#groups.unknown)
    sides.unknown.slots = groups.unknown
  end
  return lines * step + heads * HEAD
end

-- The weapons, worn ones first with a line in the class colour, then the best for this set.
local function armRow(index)
  local row = arms[index]
  if row then return row end
  row = CreateFrame("Button", nil, sides.Weapons)
  row:SetWidth(WIDE)
  row:SetHeight(ARM - 1)
  row:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT, -42 - (index - 1) * ARM)
  row.hover = kit.round(row, "BACKGROUND", 2, 0, 0, WIDE, ARM - 1, 3, { 1, 1, 1 }, 0.1)
  row.hover:Hide()
  row.worn = kit.round(row, "BACKGROUND", 3, 0, 0, WIDE, ARM - 1, 3, { 1, 1, 1 }, 0)
  row.mark = kit.box(row, "ARTWORK", 0, -4, 2, 26, 1, 1, 1)
  row.tile = kit.iconTile(row, "ARTWORK", 5, -4, 26, 2)
  row.title = kit.label(row, 12, 38, -1, WIDE - 40)
  row.dps = kit.label(row, 13, 38, -17, 40)
  row.note = kit.label(row, 11, 84, -17, 90)
  row.note:SetTextColor(unpack(kit.soft))
  row.kind = kit.label(row, 11, WIDE - 57, -17, 53, "RIGHT")
  row.kind:SetTextColor(unpack(kit.soft))
  row:SetScript("OnEnter", function()
    row.hover:Show()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(GG.itemLink(row.gear))
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
  row:SetScript("OnClick", function() if not row.isWorn then GameTooltip:Hide(); kit.swap(row.slot, row.gear) end end)
  GG.wishable(row, function() return row.gear[1] end)
  arms[index] = row
  return row
end

-- What a weapon does for spells: the first of these it has, as a number and a word.
local function magic(g)
  local has = {}
  for _, c in ipairs(GG.scan(g).codes) do has[c[1]] = (has[c[1]] or 0) + c[2] end
  for _, code in ipairs({ view.who.role == "heal" and "heal" or bestSchool(result), "mpf", "scr", "shit", "int", "spi", "sta" }) do
    local value = sum(has, ROWS[code][2])
    if value > 0 then return "+" .. trim(value) .. (ROWS[code][3] == "%" and "%" or ""), ROWS[code][1] end
  end
end

local function drawArms(list)
  scroll = math.max(0, math.min(math.floor(scroll), #list - ARMS))
  sides.Weapons.bar:Place(scroll, ARMS, #list, ARMS * ARM - 1)
  for i = 1, ARMS do
    local row, w = armRow(i), list[i + scroll]
    row:SetShown(w ~= nil)
    if w then
      row.gear, row.slot, row.isWorn = w.gear, w.slot, w.worn
      row.mark:SetShown(w.worn == true)
      row.mark:SetVertexColor(kit.accent[1], kit.accent[2], kit.accent[3], 1)
      row.worn:SetVertexColor(kit.accent[1], kit.accent[2], kit.accent[3], w.worn and 0.12 or 0)
      local item, damage = GG.item(w.gear[1]), GG.scan(w.gear).weapon
      local hex = kit.quality[item[2]] or "ffffff"
      row.tile.icon:SetTexture(GG.itemIcon(w.gear[1]))
      row.tile.icon:SetVertexColor(kit.light, kit.light, kit.light)
      row.tile:Color(kit.hexColor(hex))
      row.title:SetText(kit.color(hex, item[1]))
      local number, note = damage.dps and string.format("%.1f", damage.dps), damage.wmax and string.format("%d-%d   %.2f", damage.wmin or 0, damage.wmax, damage.wsp or 0)
      if casts() then number, note = magic(w.gear) end
      row.dps:SetText(number or "")
      row.note:SetText(note or "")
      row.kind:SetText(w.kind or "")
    end
  end
end

-- A set: its name and how many pieces are worn, the pieces themselves with a hole for each that is missing, and what they give.
local function setRow(index)
  local row = setRows[index]
  if row then return row end
  row = CreateFrame("Button", nil, inside)
  row:SetWidth(230)
  row.lit = kit.round(row, "BACKGROUND", 0, -6, 2, 232, 40, 3, { 1, 1, 1 }, 0.1)
  row.lit:Hide()
  row.line = kit.box(row, "BORDER", 2, 6, 218, 1, 1, 1, 1, 0.09)
  row.title = kit.label(row, 12, 2, 0, 180)
  row.count = kit.label(row, 12, 178, 0, 40, "RIGHT")
  row.pieces, row.bonuses = {}, {}
  for i = 1, 9 do
    local piece = CreateFrame("Button", nil, row)
    piece:SetWidth(22)
    piece:SetHeight(22)
    piece:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + (i - 1) * 24, -19)
    piece.hole = kit.round(piece, "BORDER", 0, 0, 0, 22, 22, 3, kit.tone.hole)
    piece.tile = kit.iconTile(piece, "ARTWORK", 1, -1, 20, 1)
    piece:SetScript("OnEnter", function()
      if not piece.gear then return end
      GameTooltip:SetOwner(piece, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(GG.itemLink(piece.gear))
      GameTooltip:Show()
      kit.lightSlots({ [piece.gear[1]] = true })
    end)
    piece:SetScript("OnLeave", function() GameTooltip:Hide(); kit.lightSlots() end)
    GG.wishable(piece, function() return piece.gear and piece.gear[1] end)
    row.pieces[i] = piece
  end
  row:SetScript("OnEnter", function()
    row.lit:Show()
    kit.lightSlots(row.ids)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(GG.itemLink(row.gear))
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() row.lit:Hide(); kit.lightSlots(); GameTooltip:Hide() end)
  setRows[index] = row
  return row
end

local function drawSet(row, e)
  local set, best = e.set, 0
  row.gear, row.ids = set[5][1], {}
  for _, g in ipairs(set[5]) do row.ids[g[1]] = true; best = math.max(best, GG.item(g[1])[2]) end
  row.title:SetText(kit.color(kit.quality[best] or "ffffff", e.name))
  row.count:SetText(set[2] .. "/" .. set[3])
  for i, piece in ipairs(row.pieces) do
    local g = set[5][i]
    piece.gear = g
    piece:SetShown(i <= math.max(set[2], set[3]))
    piece.tile:SetShown(g ~= nil)
    if g then
      piece.tile.icon:SetTexture(GG.itemIcon(g[1]))
      piece.tile:Color(kit.hexColor(kit.quality[GG.item(g[1])[2]] or "ffffff"))
    end
  end
  for i = 1, math.max(#e.bonuses, #row.bonuses) do
    local line, bonus = row.bonuses[i], e.bonuses[i]
    if not line then -- the number of pieces it takes, in a small green box, and the bonus
      line = { box = CreateFrame("Frame", nil, row) }
      line.box:SetWidth(232)
      line.box:SetHeight(16)
      kit.round(line.box, "BORDER", 0, 2, 0, 18, 15, 2, { 0.06, 0.36, 0.21 })
      line.number = kit.label(line.box, 11, 2, 0, 18, "CENTER")
      line.text = kit.label(line.box, 11, 26, 0, 206)
      line.text:SetJustifyV("TOP")
      line.text:SetTextColor(kit.hexColor(kit.hue.green))
      row.bonuses[i] = line
    end
    line.box:SetShown(bonus ~= nil)
    if bonus then
      line.box:ClearAllPoints()
      line.box:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -46 - bonus[3] * 16)
      line.number:SetText(bonus[1])
      line.text:SetHeight(bonus[4] * 16)
      line.text:SetText(bonus[2])
    end
  end
end

-- The sets, under the enchants. What doesn't fit scrolls, never with half a line at the top or the bottom.
local breaks, drawn = {}, 0 -- how far down each line starts, and the first one on screen
local function breakAt(y, after) -- the last one that is at most y down, or the first that is at least that
  local at = after and breaks[#breaks] or 0
  for _, b in ipairs(breaks) do if after and b >= y then return b elseif not after and b <= y then at = b end end
  return at
end

local function drawSets(sets, need, from)
  breaks = { 0 }
  local y = 0
  for i, e in ipairs(sets) do
    local row = setRow(i)
    drawSet(row, e)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", inside, "TOPLEFT", 6, -6 - y)
    row:SetHeight(e.height - 6)
    row.lit:Resize(232, e.height - 6)
    row.line:SetShown(i > 1)
    row:Show()
    for _, bonus in ipairs(e.bonuses) do
      for n = 1, bonus[4] do breaks[#breaks + 1] = y + 52 + (bonus[3] + n - 1) * 16 end
    end
    y = y + e.height
    breaks[#breaks + 1] = y
  end
  for i = #sets + 1, #setRows do setRows[i]:Hide() end
  local room = HEIGHT - 6 - from
  scroll = math.max(0, math.min(scroll, need - room))
  drawn = 0
  if scroll > 0 then drawn = breakAt(scroll, scroll >= need - room) end
  window:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT - 6, -from)
  window:SetHeight(math.max(1, need > room and breakAt(drawn + room) - drawn or room))
  inside:SetHeight(math.max(1, need))
  window:SetVerticalScroll(drawn)
  sides.Enchants.bar:SetPoint("TOPLEFT", panel, "TOPLEFT", WIDTH - 9, -from - 6)
  sides.Enchants.bar:Place(scroll, room, need, room - 8)
end

-- The card on the right: the enchants with the sets under them, or the weapons.
local function drawRight(r)
  local list, missing = listMarks()
  for _, name in ipairs(SIDES) do
    sides[name]:SetShown(name == side)
    sides[name].tab:Choose(name == side, kit.accent[1], kit.accent[2], kit.accent[3])
  end
  sides.Enchants.tab:Count(missing)
  local weapons, any = view.weapons or {}, false
  sides.Weapons.tab.text:SetText("Weapons" .. (#weapons > 0 and kit.color(kit.hue.soft, "  " .. #weapons) or ""))
  if side == "Weapons" then
    drawArms(weapons)
    any = #weapons > 0
  else
    local sets, need = listOf(r), 0
    for _, e in ipairs(sets) do need = need + e.height end
    local from = 42 + drawMarks(list, HEIGHT - 42 - 14 - need)
    sides.split:SetShown(#list > 0 and #sets > 0)
    sides.split:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT + 2, -from - 4)
    drawSets(sets, need, #list > 0 and from + 6 or 38)
    any = #list + #sets > 0
  end
  panel.none:SetText(any and "" or "None")
end

-- An icon under the mouse lights up its set and its enchant. id is nil when the mouse leaves it.
function GG.lightEffect(id)
  for _, row in ipairs(marks or {}) do row.lit:SetShown(id ~= nil and row.gear ~= nil and row.gear[1] == id) end
  for _, row in ipairs(setRows or {}) do row.lit:SetShown(id ~= nil and row.ids ~= nil and row.ids[id] == true) end
end

draw = function()
  for i, name in ipairs(PAGES) do
    tabs[i]:Choose(name == page, kit.accent[1], kit.accent[2], kit.accent[3])
    tabs[i]:SetShown(player ~= nil)
  end
  tabs.groove:SetShown(player ~= nil)
  kit.showGear(player ~= nil and page == "Gear")
  GG.showTalents(page == "Talents" and player or nil, view and view.who)
  GG.showWishes(page == "Wishlist" and player or nil)
  if page ~= "Gear" or not player then panel:Hide(); partial:SetText(""); result = nil; return end
  result = GG.stats(player, view.gear, view.who)
  drawStats(result)
  drawRight(result)
  panel:Show()
end

local function build()
  kit = GG.kit
  tabs, sides, large, small, resists, rest, marks, setRows, arms = {}, {}, {}, {}, {}, {}, {}, {}, {}
  panel = CreateFrame("Frame", "GuildyGearStatsPanel", kit.stage)
  panel:SetPoint("TOPLEFT", kit.stage, "TOPLEFT", 330, -182)
  panel:SetWidth(WIDTH)
  panel:SetHeight(HEIGHT)
  panel:SetFrameLevel(kit.stage:GetFrameLevel() + 10)
  panel:EnableMouse(true)
  kit.onWheel(panel, function(delta)
    if side == "Weapons" then scroll = scroll - 2 * delta
    else scroll = delta > 0 and math.min(drawn - 40 * delta, breakAt(drawn - 1)) or math.max(drawn - 40 * delta, breakAt(drawn + 1, true)) end -- a line at least
    draw()
  end)
  kit.sheet(panel, "BACKGROUND", -8, 0, 0, 232, SHEET, 4, kit.tone.sheet) -- the stats
  kit.sheet(panel, "BACKGROUND", -8, 37, -SHEET - 8, 158, 60, 4, kit.tone.sheet) -- the weapons, a column on its side
  kit.sheet(panel, "BACKGROUND", -8, RIGHT - 8, 0, WIDTH - RIGHT + 8, HEIGHT, 4, kit.tone.sheet) -- enchants and sets, or the weapons they own
  tabs.groove = kit.round(kit.stage, "BACKGROUND", 0, 707, -146, 179, 28, 4, kit.tone.hole)
  local x = 710
  for i, name in ipairs(PAGES) do
    local title = name
    local tab, wide = CreateFrame("Button", "GuildyGearPage" .. name, kit.stage), ({ 46, 59, 64 })[i]
    tab:SetWidth(wide)
    tab:SetHeight(22)
    tab:SetPoint("TOPLEFT", kit.stage, "TOPLEFT", x, -149)
    x = x + wide + 2
    tab.text = kit.label(tab, 12, 0, -3, wide, "CENTER")
    tab.text:SetText(name)
    kit.choice(tab, wide, 22)
    tab:SetScript("OnClick", function() page = title; scroll = 0; kit.redraw() end)
    tabs[i] = tab
  end
  for i = 1, 3 do large[i] = statOf(panel, 32, 72, "large") end
  for i = 1, 6 do small[i] = statOf(panel, 24, 70, "named") end
  for i = 1, #RESISTANCES do resists[i] = statOf(panel, 16, 43) end
  panel.under, panel.over = kit.box(panel, "BORDER", 10, 0, 212, 1, 1, 1, 1, 0.08), kit.box(panel, "BORDER", 10, 0, 212, 1, 1, 1, 1, 0.08)
  more = foldBar(panel, 216, "More", "GuildyGearMore", function() moreOpen = not moreOpen; draw() end)
  kit.round(panel, "BACKGROUND", -2, RIGHT - 1, -7, 234, 28, 4, kit.tone.hole)
  for i, name in ipairs(SIDES) do
    local title, half = name, 113
    local part = CreateFrame("Frame", nil, panel) -- what the tab shows
    part:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    part:SetWidth(WIDTH)
    part:SetHeight(HEIGHT)
    part.bar = kit.scrollbar(part, WIDTH - 9, -42, function(first) scroll = first; draw() end)
    local tab = CreateFrame("Button", "GuildyGear" .. name, panel)
    tab:SetWidth(half)
    tab:SetHeight(22)
    tab:SetPoint("TOPLEFT", panel, "TOPLEFT", RIGHT + 2 + (i - 1) * (half + 2), -10)
    tab.text = kit.label(tab, 12, 0, -3, half, "CENTER")
    tab.text:SetText(name)
    tab.badge = CreateFrame("Frame", nil, tab)
    tab.badge:SetWidth(18)
    tab.badge:SetHeight(16)
    kit.round(tab.badge, "ARTWORK", 0, 0, 0, 18, 16, 2, { 0.68, 0.27, 0.25 })
    tab.number = kit.label(tab.badge, 11, 0, -1, 18, "CENTER")
    function tab:Count(n) -- how many are missing, next to the word
      tab.badge:SetShown(n > 0)
      tab.badge:SetPoint("TOPLEFT", tab, "TOPLEFT", (half - 22 + math.ceil(tab.text:GetStringWidth())) / 2 + 4, -3)
      tab.number:SetText(n)
      tab.text:SetWidth(n > 0 and half - 22 or half)
    end
    kit.choice(tab, half, 22)
    tab:SetScript("OnClick", function() side = title; scroll = 0; draw() end)
    part.tab = tab
    sides[name] = part
  end
  sides.split = kit.box(sides.Enchants, "BORDER", 0, 0, 220, 1, 1, 1, 1, 0.08)
  local function word(text, hue, name) -- a word with a thin line after it, for what is under it
    local head = CreateFrame("Button", name, sides.Enchants)
    head:SetWidth(226)
    head:SetHeight(HEAD)
    local r, g, b = kit.hexColor(kit.hue[hue])
    head.text = kit.label(head, 11, 3, -5, 120)
    head.text:SetText(text)
    head.text:SetTextColor(r, g, b)
    local from = 9 + math.ceil(head.text:GetStringWidth())
    head.line = kit.box(head, "BORDER", from, -13, (name and 200 or 224) - from, 1, r, g, b, 0.3)
    head.count = kit.label(head, 11, 196, -5, 28, "RIGHT")
    head.count:SetTextColor(r, g, b)
    return head
  end
  sides.missing, sides.unknown = word("Missing", "red"), word("Unknown", "soft", "GuildyGearUnknown")
  sides.unknown:SetScript("OnEnter", function()
    GameTooltip:SetOwner(sides.unknown, "ANCHOR_RIGHT")
    GameTooltip:SetText("Never seen worn", 1, 1, 1)
    local ids = {}
    for _, e in ipairs(sides.unknown.slots or {}) do ids[e.gear[1]] = true; GameTooltip:AddLine(kit.names[e.slot], kit.hexColor(kit.hue.soft)) end
    GameTooltip:Show()
    kit.lightSlots(ids)
  end)
  sides.unknown:SetScript("OnLeave", function() GameTooltip:Hide(); kit.lightSlots() end)
  -- The sets lie in a window that shows a part of them when there is much.
  window = CreateFrame("ScrollFrame", "GuildyGearEffects", sides.Enchants)
  window:SetWidth(238)
  window:SetHeight(HEIGHT)
  inside = CreateFrame("Frame", nil, window)
  inside:SetWidth(238)
  inside:SetHeight(HEIGHT)
  window:SetScrollChild(inside)
  panel.none = kit.label(panel, 12, RIGHT + 4, -44, 218)
  panel.none:SetTextColor(unpack(kit.soft))
  partial = kit.label(kit.stage, 11, 638, -153, 62, "RIGHT")
  partial:SetTextColor(kit.hexColor(kit.hue.amber))
end

function GG.onTalents() return page == "Talents" end

local RESIST_WORDS = { rfi = "Fire resistance", rna = "Nature resistance", rfr = "Frost resistance", rsh = "Shadow resistance", rar = "Arcane resistance" }
table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel then return end
  add(tabs[1], "Gear and stats")
  add(tabs[2], "Talent trees")
  add(tabs[3], "Wanted items")
  add(partial, "Gear stats only", nil, "RIGHT")
  if not panel:IsVisible() then return end
  add(panel, "Main spec stats", nil, { 4, -select(5, large[1]:GetPoint()) - 2, 224, 82 })
  local top, bottom = -select(5, small[1]:GetPoint()), -select(5, small[4]:GetPoint())
  add(panel, "Other spec stats", nil, { 4, top - 2, 224, bottom - top + 36 })
  for i, code in ipairs(RESISTANCES) do add(resists[i], RESIST_WORDS[code]) end
  add(more, "Less used stats")
  for _, stat in ipairs(rest) do add(stat, "Less used stat") end
  add(sides.Enchants.tab, "Enchants and sets")
  if sides.Enchants.tab.badge:IsShown() then add(sides.Enchants.tab.badge, "Missing enchants") end
  add(sides.Weapons.tab, "All known weapons")
  if side == "Weapons" then
    for _, row in ipairs(arms) do
      add(row, row.isWorn and "In this set" or "Swap it in")
      if row:IsVisible() and GG.scan(row.gear).weapon.dps and not casts() then
        add(row.dps, "DPS", nil, "LEFT")
        add(row.note, "Damage, speed", nil, "LEFT")
      end
      add(row.kind, "Weapon type", nil, "RIGHT")
    end
    return
  end
  for _, row in ipairs(marks) do add(row, row.state == "missing" and "No enchant" or row.slot and kit.names[row.slot] .. " enchant") end
  add(sides.unknown, "Never seen worn")
  for _, row in ipairs(setRows) do
    add(row.count, "Pieces worn", nil, "RIGHT", window)
    for _, piece in ipairs(row.pieces) do add(piece, piece.gear and "Worn piece" or "Missing piece", nil, nil, window) end
    for _, line in ipairs(row.bonuses) do add(line.box, "Active bonus", nil, nil, window) end
  end
end)

-- Called by Window.lua whenever it has drawn a player's gear; m is nil when nobody is selected.
function GG.showPages(m, shown)
  if not GG.kit then return end
  if not panel then build() end
  if m ~= player then scroll = 0 end
  player, view = m, shown
  draw()
end

-- The spec that gear fits best, by the names Window.lua knows. nil while the game is still loading the items. --------

local RANK_GEAR = { "^Blood Guard's", "^Legionnaire's", "^Champion's", "^Warlord's", "^General's", "^High Warlord's", "^Knight%-Lieutenant's", "^Knight%-Captain's",
  "^Lieutenant Commander's", "^Marshal's", "^Field Marshal's", "^Grand Marshal's" }

function GG.inferSpec(m, gear)
  local r = GG.stats(m, gear)
  if r.loading then return nil end
  local function s(code) return r.gear[code] or 0 end
  if s("rfi") >= 100 then return "Fire res" end
  local rank, insignia = 0, false
  for _, g in pairs(gear) do
    local name = GG.item(g[1])[1]
    for _, pattern in ipairs(RANK_GEAR) do if string.find(name, pattern) then rank = rank + 1; break end end
    insignia = insignia or string.find(name, "^Insignia of the ") ~= nil
  end
  if rank >= 7 or (rank >= 4 and insignia) then return "PvP" end
  local main, off = gear[16] and GG.item(gear[16][1]), gear[17] and GG.item(gear[17][1])
  local two, shield = main and main[4] == "INVTYPE_2HWEAPON", off and off[4] == "INVTYPE_SHIELD"
  local power = s("str") + s("agi") + s("ap") / 2
  local melee = power + 14 * (s("cr") + s("hit"))
  local school = math.max(s("dfi"), s("dfr"), s("dar"), s("dsh"), s("dna"), s("dho"))
  local spell, heal = s("sp") + s("sd") + school, s("sp") + s("heal")
  local caster = s("int") + s("spi") + spell + heal + 3 * s("mpf")
  local casts = spell > heal * 1.2
  local class = m.class
  if class == "Warrior" then
    if (shield and s("def") + 7 * (s("dod") + s("par")) >= 20) or s("def") >= 40 then return "Protection" end
    return two and "Arms" or "Fury"
  elseif class == "Druid" then
    if melee > caster then return s("sta") + 1.5 * s("def") + 10 * s("dod") > 1.3 * power and "Bear" or "Cat" end
    return casts and spell >= 60 and "Balance" or "Restoration"
  elseif class == "Shaman" then
    if melee > caster then return "Enhancement" end
    return casts and spell >= 60 and "Elemental" or "Restoration"
  elseif class == "Paladin" then
    if s("def") >= 30 then return "Protection" end
    return melee > caster and "Retribution" or "Holy"
  elseif class == "Priest" then
    return casts and spell >= 80 and "Shadow" or "Holy"
  elseif class == "Mage" then return s("dfi") > s("dfr") and "Fire" or "Frost"
  elseif class == "Rogue" then return main and main[5] == 2 and main[6] == 15 and "Daggers" or "Combat"
  elseif class == "Hunter" then return "Marksmanship"
  elseif class == "Warlock" then return "SM/Ruin" end
end
