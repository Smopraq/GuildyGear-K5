setfenv(1, GuildyGear.env) local L = {} -- The middle of the gear page: everything a player's gear gives, stats on the left and effects on the right, for the set on screen.
-- Items are described with codes such as { "str", 17 }, read from their tooltips (GG.scan in Items.lua).
L._, L.GG = "GuildyGear-K5", GuildyGear

L.ATTRIBUTES, L.RESISTANCES = { "str", "agi", "sta", "int", "spi" }, { "rfi", "rna", "rfr", "rsh", "rar" }
L.SCHOOLS = { "dfi", "dfr", "dar", "dsh", "dna", "dho" }
L.SKILLS = { kax = "Axes", kta = "2H axes", ksw = "Swords", kts = "2H swords", kma = "Maces", ktm = "2H maces",
  kpo = "Polearms", kda = "Daggers", kbo = "Bows", kgu = "Guns", kcr = "Crossbows", kfi = "Fists", kst = "Staves" }

-- Enchants arrive as the armory's text, such as "Strength +9" or "Defense +7/Stamina +10". Lower case, without number.
L.ENCHANTS = { ["all stats"] = L.ATTRIBUTES, strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
  ["all resistances"] = L.RESISTANCES, ["fire resistance"] = "rfi", ["nature resistance"] = "rna", ["frost resistance"] = "rfr",
  ["shadow resistance"] = "rsh", ["arcane resistance"] = "rar", ["reinforced armor"] = "ar", armor = "ar", hp = "hp", health = "hp", mana = "mana",
  ["healing spells"] = "heal", ["healing and spell damage"] = "sp", ["spell damage and healing"] = "sp", ["spell damage"] = "sp",
  ["fire damage"] = "dfi", ["frost damage"] = "dfr", ["shadow damage"] = "dsh", ["frost spell damage"] = "dfr", ["fire spell damage"] = "dfi", ["shadow spell damage"] = "dsh",
  ["attack power"] = "ap", ["ranged attack power"] = "rap", ["weapon damage"] = "wd", ["attack speed"] = "haste", ["counterweight attack speed"] = "haste",
  hit = "hit", ["spell hit"] = "shit", dodge = "dod", block = "blo", blocking = "blo", ["block value"] = "bv", defense = "def", ["mana every sec"] = "mpf", ["mana regen"] = "mpf", ["scope damage"] = "rwd" }

-- What the enchants without a plain stat do.
L.ENCHANT_TEXT = {
  crusader = "Crusader: +100 Strength 15 sec, heals 75-125",
  ["fiery weapon"] = "Fiery Weapon: 40 fire damage",
  lifestealing = "Lifestealing: steals life",
  ["unholy weapon"] = "Unholy Weapon: lowers melee damage",
  demonslaying = "Demonslaying: stuns demons",
}

function L.enchantCodes(text, slot)
  local out = {}
  for _, part in ipairs(L.GG.split(text, "/")) do
    local _, _, value = string.find(part, "%+(%d+)")
    local name = string.gsub(string.lower(part), "every 5 sec", "every sec")
    name = string.gsub(string.gsub(name, "%+%d+%%?", " "), "[()%.]", " ")
    name = string.gsub(string.gsub(string.gsub(name, "%s+", " "), "^ ", ""), " $", "")
    local code = L.ENCHANTS[name]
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
function L.GG.stats(m, gear, who)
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
      local name = GetItemInfo(L.GG.itemLink(g, true)) or L.GG.item(g[1])[1] -- with its suffix, "of the Monkey"
      local item = L.GG.scan(g)
      if item.loading and slot ~= 4 and slot ~= 19 then r.loading = true end
      for _, c in ipairs(item.codes) do
        add(c[1], c[2], name)
        if c[1] == "ar" then armor = armor + c[2] end
      end
      for _, text in ipairs(item.effects) do r.effects[_len(r.effects) + 1] = { name, text, g } end
      if item.set then
        local id = item.set.id
        if not setWorn[id] then setWorn[id] = { 0, item.set, {} }; setOrder[_len(setOrder) + 1] = id end
        if not counted[g[1]] then setWorn[id][1] = setWorn[id][1] + 1; counted[g[1]] = true; table.insert(setWorn[id][3], g) end
      end
      if slot >= 16 and slot <= 18 and item.weapon.wmax then r.weapons[slot] = item.weapon end
      if g[2] ~= "" then
        local codes = L.enchantCodes(g[2], slot)
        if codes then for _, c in ipairs(codes) do add(c[1], c[2], name .. " (enchant)") end
        else table.insert(r.effects, { name .. " (enchant)", L.ENCHANT_TEXT[string.lower(g[2])] or g[2], g }) end
      end
    end
  end
  for _, id in ipairs(setOrder) do
    local worn, set, lines = setWorn[id][1], setWorn[id][2], {}
    for _, bonus in ipairs(set.bonuses) do
      lines[_len(lines) + 1] = { bonus[1], bonus[2], bonus[3] }
      if worn >= bonus[1] then
        for _, c in ipairs(bonus[3]) do add(c[1], c[2], set.name .. " (" .. bonus[1] .. " pieces)") end
      end
    end
    r.sets[_len(r.sets) + 1] = { set.name, worn, set.size, lines, setWorn[id][3] }
  end
  for code, value in pairs(r.total) do r.gear[code] = value end

  L.GG.addTotals(m, gear, r, add, armor, who)
  return r
end

-- What a piece in a slot does for its set: how many of the set would be worn with it, the size, and whether that brings a bonus the gear doesn't have now.
function L.GG.setWith(gear, slot, g)
  local set = L.GG.scan(g).set
  if not set then return nil end
  local ids, before, now = {}, 0, 1
  for s = 1, 19 do
    local worn = gear[s]
    if worn and not ids[worn[1]] and worn[1] ~= g[1] then
      ids[worn[1]] = true
      local other = L.GG.scan(worn).set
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

L.PAGES, L.WIDTH, L.HEIGHT = { "Gear", "Talents", "Wishlist" }, 556, 403
L.SHEET, L.RIGHT, L.WIDE = 335, 316, 224 -- how high the stats are, where the enchants start (past the second column of icons) and how wide those are
L.ARM, L.ARMS, L.FOLD, L.LINE = 35, 10, 26, 23 -- the height of a weapon and how many are in sight, the height of a bar that folds and of an enchant
L.SIDES = { "Enchants", "Weapons" } -- the tabs of the card on the right
L.page, L.side, L.scroll, L.player, L.view, L.result = "Gear", "Enchants", 0, nil, nil, nil
L.moreOpen = false -- folded until it is clicked
L.panel, L.partial, L.tabs, L.sides, L.large, L.small, L.resists, L.rest, L.more, L.marks, L.setRows, L.arms, L.window, L.inside = nil
L.draw, L.kit = nil

-- { label, codes to add up, kind, label for who casts, label for who fights }: kind "%" is a percentage, "+" a bonus, "" a total.
L.ROWS = {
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
for code, name in pairs(L.SKILLS) do L.ROWS[code] = { name, { code }, "" } end

-- What the hover calls them where the short word isn't enough.
L.FULL = { rfi = "Fire resist", rna = "Nature resist", rfr = "Frost resist", rsh = "Shadow resist", rar = "Arcane resist", dfi = "Fire damage", dfr = "Frost damage", dar = "Arcane damage",
  dsh = "Shadow damage", dna = "Nature damage", dho = "Holy damage", sp = "Spell damage", scr = "Spell crit", shit = "Spell hit", off = "Offhand DPS", ap = "Attack power", rap = "Ranged attack power" }
-- The game's own icon for each of them.
L.ICONS = { str = "Spell_Nature_Strength", agi = "Spell_Holy_BlessingOfAgility", sta = "Spell_Nature_UnyeildingStamina", int = "Spell_Holy_MagicalSentry",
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
L.SLOT_ICONS = { "INV_Helmet_20", "INV_Misc_Rune_01", "INV_Shoulder_26", nil, "INV_Chest_Chain", "INV_Chest_Plate16", "INV_Pants_09", "INV_Boots_09", "INV_Bracer_19",
  "INV_Gauntlets_04", "INV_Misc_Orb_05", "INV_Misc_Orb_05", "INV_Misc_Gem_Pearl_04", "INV_Misc_Gem_Pearl_04", "INV_Misc_Cape_18", "INV_Sword_04", "INV_Weapon_ShortBlade_05", "INV_Weapon_Bow_07" }

-- What counts for each role (see wearer in Window.lua): the three large numbers, the six small ones, and what is under "More" when there is any of it.
-- "school" is the magic the gear is best in, "skill" that of the weapon in hand.
L.ROLES = {
  heal = { "heal mpf scr", "int spi sta hp mana reg", "ar sp" },
  caster = { "school shit scr", "int spi sta hp mana reg", "pen mpf sp dfi dfr dsh dar dna dho ar" },
  dps = { "ap hit cr", "agi str sta hp ar main", "off skill haste wd dod par mana int mpf sp" },
  cat = { "ap hit cr", "agi str sta hp ar dod", "haste mana int mpf" },
  ranged = { "rap hit cr", "agi int sta hp mana shot", "skill haste rwd mpf ar dod" },
  tank = { "hp ar def", "sta dod par blo bv hit", "str agi cr ap skill main haste hpf mana int sp mpf" },
  bear = { "hp ar dod", "sta agi str def hit cr", "ap haste hpf mana int" },
}

function L.trim(value, places) -- 12, 4.5
  local text = string.format("%." .. (places or 1) .. "f", value)
  return (string.gsub(string.gsub(text, "(%..-)0+$", "%1"), "%.$", ""))
end

function L.sum(from, codes)
  local n = 0
  for _, c in ipairs(codes) do n = n + (from[c] or 0) end
  return n
end

function L.casts() return L.view.who.role == "caster" or L.view.who.role == "heal" end
L.SHOOTS = { shot = "DPS", main = "Melee DPS", ap = "Melee AP" }
function L.nameOf(code) return L.view.who.role == "ranged" and L.SHOOTS[code] or L.casts() and L.ROWS[code][4] or not L.casts() and L.ROWS[code][5] or L.ROWS[code][1] end

function L.valueText(r, code)
  local row = L.ROWS[code]
  local value = L.sum(r.total, row[2])
  local text = L.trim(value, row[3] == "%" and 1 or 0)
  if row[3] == "+" or not r.known then text = (value > 0 and "+" or "") .. text end
  return text .. (row[3] == "%" and "%" or ""), value
end

-- The school of magic with the highest total, which is the spell power that is shown. When several have the same it is that of the spec.
L.SPEC_SCHOOL = { Frost = "dfr", Fire = "dfi", ["SM/Ruin"] = "dsh", Shadow = "dsh", Elemental = "dna" }
function L.bestSchool(r)
  local best = L.SPEC_SCHOOL[L.view.who.spec or ""] or L.player.class == "Shaman" and (r.total.dna or 0) > 0 and "dna" or "sp"
  local most = best == "sp" and 0 or r.total[best] or 0
  for _, school in ipairs(L.SCHOOLS) do if (r.total[school] or 0) > most then best, most = school, r.total[school] end end
  return best
end
function L.isSchool(code) return code == "sp" or L.ROWS[code][2][3] == code end -- "sp" is that of every school

-- The codes of the three large and the six small numbers, and of what is folded.
function L.summary(r)
  local who = L.view.who
  local role = L.ROLES[who.role] or L.ROLES.dps
  local function codes(text)
    local out = {}
    for code in string.gmatch(text, "%S+") do out[_len(out) + 1] = code == "school" and L.bestSchool(r) or code == "skill" and (r.skill or "dod") or code end
    return out
  end
  local first, second, others, seen, out = codes(role[1]), codes(role[2]), codes(role[3]), {}, {}
  if who.fire then table.insert(others, 1, first[3]); first[3] = "rfi" end -- the number such a set is for
  for _, list in ipairs({ first, second }) do for _, code in ipairs(list) do seen[code] = true end end
  local usual, best = L.player.level * 5, L.sum(r.total, L.ROWS.sp[2]) -- defense and weapon skills of everyone; the damage of every spell
  for _, code in ipairs(others) do
    local _, value = L.valueText(r, code)
    local bare = value == 0 or code == "wd" and r.total.main or code == "rwd" and r.total.shot or L.SKILLS[code] and value == usual and code ~= r.skill
      or code ~= "sp" and string.sub(code, 1, 1) == "d" and _len(code) == 3 and L.ROWS[code][2][3] == code and value == best -- a school without anything of its own
      or (code == "int" or code == "mpf") and (r.total.mana or 0) == 0 or code == "sp" and seen[L.bestSchool(r)] and value == L.sum(r.total, L.ROWS[L.bestSchool(r)][2])
    if not seen[code] and not bare then seen[code] = true; out[_len(out) + 1] = code end
  end
  return first, second, out
end

-- What a number is made of: the character itself, the gear in green, the talents in gold.
L.GOLD, L.GREEN = { 0.86, 0.69, 0.25 }, { 0.38, 0.8, 0.57 }
function L.showSources(owner, code, power) -- power: it is shown as the spell power
  if not L.result or not code then return end
  local row, text = L.ROWS[code], (L.valueText(L.result, code))
  local name = L.FULL[code] or row[1]
  if power then name = "Spell power" .. (code ~= "sp" and (L.result.total[code] or 0) > 0 and " (" .. row[1] .. ")" or "") end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine(name, text, 1, 1, 1, 1, 1, 1)
  local places, sign = row[3] == "%" and 2 or 1, row[3] == "%" and "%" or ""
  for _, kind in ipairs({ "base", "gear", "talent" }) do
    local c = kind == "base" and L.kit.soft or kind == "talent" and L.GOLD or L.GREEN
    for _, part in ipairs(row[2]) do
      for _, s in ipairs(L.result.from[part] or {}) do
        if (s[3] or "gear") == kind then GameTooltip:AddDoubleLine(s[1], (s[2] > 0 and "+" or "") .. L.trim(s[2], places) .. sign, 0.75, 0.79, 0.86, c[1], c[2], c[3]) end
      end
    end
  end
  if not L.result.talents or L.result.estimated then GameTooltip:AddDoubleLine("Talents", L.result.talents and "Estimated" or "Unknown", 0.75, 0.79, 0.86, 1, 0.77, 0.24) end
  GameTooltip:Show()
end

-- An icon with its number. style "large": the number and a word under the icon; "named": the number next to it with a word under that,
-- so there is no doubt what the picture stands for; or else only the number next to it.
L.NAMED = { str = "Str", agi = "Agi", sta = "Sta", int = "Int", spi = "Spi", hp = "Health", mana = "Mana", ar = "Armor", reg = "Regen", main = "DPS", shot = "DPS",
  dod = "Dodge", par = "Parry", blo = "Block", bv = "Value", hit = "Hit", def = "Def", cr = "Crit", scr = "Crit", ap = "AP", off = "Offhand", haste = "Haste",
  wd = "Damage", rwd = "Ranged", pen = "Pen", mpf = "MP/5", hpf = "HP/5" }
for code in pairs(L.SKILLS) do L.NAMED[code] = "Skill" end -- the picture says of which weapon
function L.statOf(parent, size, width, style)
  local stat = CreateFrame("Button", nil, parent)
  local tall = style == "large" and 78 or style == "named" and size + 8 or size + 4
  stat:SetWidth(width)
  stat:SetHeight(tall)
  stat.hover = L.kit.round(stat, "BACKGROUND", 0, 0, 0, width, tall, 3, { 1, 1, 1 }, 0.08)
  stat.hover:Hide()
  if style == "large" then
    stat.tile = L.kit.iconTile(stat, "ARTWORK", (width - size) / 2, -2, size, 1)
    stat.value = L.kit.label(stat, 24, 0, -size - 5, width, "CENTER")
    stat.word = L.kit.label(stat, 11, 0, -size - 32, width, "CENTER")
    stat.word:SetTextColor(unpack(L.kit.soft))
  elseif style == "named" then
    stat.tile = L.kit.iconTile(stat, "ARTWORK", 2, -4, size, 1)
    stat.value = L.kit.label(stat, 15, size + 7, 0, 45)
    stat.name = L.kit.label(stat, 11, size + 7, -17, 50)
    stat.name:SetTextColor(unpack(L.kit.soft))
  else
    stat.tile = L.kit.iconTile(stat, "ARTWORK", 2, -2, size, 1)
    stat.value = L.kit.label(stat, size > 20 and 15 or 13, size + (size > 16 and 7 or 5), size > 20 and -5 or size > 16 and -4 or -2, size > 16 and 45 or 26)
  end
  stat.tile:Color(L.kit.tone.hole[1], L.kit.tone.hole[2], L.kit.tone.hole[3])
  function stat:Put(x, y) stat:ClearAllPoints(); stat:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y) end
  function stat:Set(code)
    stat.code = code
    stat:SetShown(code ~= nil)
    if not code then return end
    local text, value = L.valueText(L.result, code)
    local light = value > 0 and L.kit.light or 0.45
    stat.tile.icon:SetTexture("Interface\\Icons\\" .. L.ICONS[code])
    stat.tile.icon:SetDesaturated(value <= 0)
    stat.tile.icon:SetVertexColor(light, light, light)
    stat.value:SetText(text)
    stat.value:SetTextColor(unpack(value > 0 and L.kit.ink or L.kit.off))
    if stat.name then stat.name:SetText(stat.bare and "" or L.NAMED[code] or L.nameOf(code)) end
  end
  stat:SetScript("OnEnter", function() stat.hover:Show(); L.showSources(stat, stat.code, stat.power) end)
  stat:SetScript("OnLeave", function() stat.hover:Hide(); GameTooltip:Hide() end)
  return stat
end

-- A bar that opens and folds what is under it: an arrow, a word and how many there are.
function L.foldBar(parent, width, word, name, act)
  local button = CreateFrame("Button", name, parent)
  button:SetWidth(width)
  button:SetHeight(L.FOLD)
  L.kit.plate(button, "BACKGROUND", 0, 0, 0, width, L.FOLD, 3, L.kit.tone.card)
  button.hover = L.kit.round(button, "BORDER", 2, 0, 0, width, L.FOLD, 3, { 1, 1, 1 }, 0.08)
  button.hover:Hide()
  button.closed, button.opened = L.kit.glyph(button, "ARTWORK", "right", 7, -6, 14, unpack(L.kit.soft)), L.kit.glyph(button, "ARTWORK", "down", 7, -6, 14, unpack(L.kit.soft))
  L.kit.label(button, 12, 27, -5, 100):SetText(word)
  button.count = L.kit.label(button, 12, width - 60, -5, 50, "RIGHT")
  button.count:SetTextColor(unpack(L.kit.soft))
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

function L.drawStats(r)
  local first, second, others = L.summary(r)
  local open = L.moreOpen and _len(others) > 0
  -- Where everything is, from the top. Open it moves together, as much as the numbers under "More" need.
  local lines = math.ceil(_len(others) / 3)
  local tall = lines > 4 and 24 or 30 -- with a word under each number; more than four lines only fit without
  local air = math.max(0, 120 - lines * tall)
  local top, mid, step, low, fold = 20, 137, 44, 250, L.SHEET - L.FOLD - 9
  if open then top, mid, step, low, fold = 6 + 0.1 * air, 91 + 0.25 * air, 32 + 0.1 * air, 157 + 0.6 * air, 180 + 0.8 * air end
  for i, stat in ipairs(L.large) do
    stat:Set(first[i])
    stat.power = L.casts() and L.isSchool(first[i])
    stat.word:SetText(first[i] == "rfi" and "Resist" or stat.power and "Spell power" or L.nameOf(first[i]))
    stat.value:SetTextColor(L.kit.vivid(unpack(L.kit.accent)))
    stat:Put(8 + (i - 1) * 72, -top)
  end
  for i, stat in ipairs(L.small) do
    stat:Set(second[i])
    stat:Put(10 + _mod( (i - 1), 3) * 72, -mid - math.floor((i - 1) / 3) * step)
  end
  for i, code in ipairs(L.RESISTANCES) do
    L.resists[i]:Set(code)
    L.resists[i]:Put(8 + (i - 1) * 43.5, -low)
  end
  L.panel.under:SetPoint("TOPLEFT", L.panel, "TOPLEFT", 10, -math.floor((top + 78 + mid) / 2))
  L.panel.over:SetPoint("TOPLEFT", L.panel, "TOPLEFT", 10, -math.floor((mid + step + 32 + low) / 2))
  L.more:SetShown(_len(others) > 0)
  L.more:Turn(open, _len(others))
  L.more:SetPoint("TOPLEFT", L.panel, "TOPLEFT", 8, -fold)
  local from = fold + L.FOLD + 5
  if lines > 1 and lines < 5 then tall = math.max(tall, math.min(36, math.floor((L.SHEET - 34 - from) / (lines - 1)))) end -- a little apart when there is room
  for i = 1, math.max(_len(others), _len(L.rest)) do
    local stat = L.rest[i] or L.statOf(L.panel, 20, 70, "named")
    L.rest[i] = stat
    stat.bare = lines > 4
    stat:Set(open and others[i] or nil)
    stat:Put(10 + _mod( (i - 1), 3) * 72, -from - math.floor((i - 1) / 3) * tall)
  end
  L.partial:SetText(r.known and "" or "Partial")
end

-- text cut into lines of at most limit letters
function L.wrap(text, limit)
  local out = {}
  while string.len(text) > limit do
    local cut = limit + 1
    while cut > 1 and string.sub(text, cut, cut) ~= " " do cut = cut - 1 end
    if cut == 1 then cut = limit end
    out[_len(out) + 1] = string.gsub(string.sub(text, 1, cut), " $", "")
    text = string.sub(text, cut + 1)
  end
  out[_len(out) + 1] = text
  return table.concat(out, "\n"), _len(out)
end

-- The game's own words, only shorter where that loses nothing.
function L.short(text)
  text = string.gsub(string.gsub(text, "^Equip: ", ""), " ?%(Proc chance: [^)]*%)", "")
  text = string.gsub(text, "%((%d+) Min, (%d+) Sec Cooldown%)", "(%1m %2s)")
  text = string.gsub(text, "%((%d+) (%a)%a+ Cooldown%)", function(n, unit) return "(" .. n .. string.lower(unit) .. ")" end)
  return (string.gsub(text, "%.$", ""))
end

-- What an enchant or a set bonus gives in a word or two: "+8 Agi", "Speed", "Crusader".
L.BRIEF = { str = "Str", agi = "Agi", sta = "Sta", int = "Int", spi = "Spi", hp = "Health", mana = "Mana", ar = "Armor", rfi = "Fire", rna = "Nature", rfr = "Frost", rsh = "Shadow", rar = "Arcane",
  heal = "Heal", sp = "Spell", dfi = "Fire", dfr = "Frost", dsh = "Shadow", ap = "AP", rap = "AP", wd = "Dmg", rwd = "Dmg", haste = "Haste", hit = "Hit", rhit = "Hit", shit = "Hit", dod = "Dodge",
  blo = "Block", bv = "Block", def = "Def", mpf = "MP5" }
L.BRIEF_TEXT = { ["minor speed increase"] = "Speed", ["minor mount speed increase"] = "Mount", ["mithril spurs"] = "Mount", ["fiery weapon"] = "Fiery", ["unholy weapon"] = "Unholy",
  ["weapon chain - immune disarm"] = "Chain" }
function L.brief(codes)
  if _len(codes) == _len(L.ATTRIBUTES) and codes[1][1] == "str" then return "+" .. codes[1][2] .. " Stats" end
  if _len(codes) == _len(L.RESISTANCES) and codes[1][1] == "rfi" then return "+" .. codes[1][2] .. " Resist" end
  local out = {}
  for _, c in ipairs(codes) do
    if not L.BRIEF[c[1]] then return nil end
    out[_len(out) + 1] = (c[2] > 0 and "+" or "") .. c[2] .. (L.ROWS[c[1]][3] == "%" and "%" or "") .. " " .. L.BRIEF[c[1]]
  end
  return out[1] and table.concat(out, "  ")
end

-- The picture of what an enchant does. The game has one and the same for all of them.
L.EFFECT_ICONS = { crusader = "Spell_Holy_BlessingOfStrength", lifestealing = "Spell_Shadow_LifeDrain02", ["fiery weapon"] = "Spell_Fire_Immolation",
  ["icy chill"] = "Spell_Frost_FrostNova", ["unholy weapon"] = "Spell_Shadow_CurseOfMannoroth", demonslaying = "Spell_Holy_Excorcism", ["threat +2%"] = "Ability_Physical_Taunt",
  ["minor mount speed increase"] = "Ability_Mount_RidingHorse", ["herbalism +5"] = "Trade_Herbalism", ["mining +5"] = "Trade_Mining",
  subtlety = "Ability_Vanish", ["increased stealth"] = "Ability_Stealth" }
function L.GG.enchantIcon(text)
  local codes = L.enchantCodes(text)
  local name = codes and (_len(codes) == _len(L.ATTRIBUTES) and "Spell_Holy_GreaterBlessingofKings" or _len(codes) == _len(L.RESISTANCES) and "Spell_Magic_MageArmor" or L.ICONS[codes[1][1]])
  name = name or L.EFFECT_ICONS[string.lower(text)]
  return name and "Interface\\Icons\\" .. name
end

function L.GG.shortEnchant(text, slot)
  local codes = L.enchantCodes(text, slot)
  if codes then return L.brief(codes) or text end
  if L.BRIEF_TEXT[string.lower(text)] then return L.BRIEF_TEXT[string.lower(text)] end
  local name, value = string.match(text, "^(.-) ?(%+%d+%%?)$")
  return value and value .. " " .. name or text
end

-- Every set worn with at least two pieces as { set, name, bonuses, height }: only the bonuses that are active, the tooltip has the rest.
function L.listOf(r)
  local out = {}
  for _, set in ipairs(r.sets) do
    local bonuses, count = {}, 0
    for _, bonus in ipairs(set[4]) do
      if set[2] >= bonus[1] then
        local text, n = L.wrap(bonus[3] and L.brief(bonus[3]) or L.short(bonus[2]), 33)
        bonuses[_len(bonuses) + 1] = { bonus[1], text, count, n }
        count = count + n
      end
    end
    if set[2] > 1 or count > 0 then out[_len(out) + 1] = { set = set, name = set[1], bonuses = bonuses, height = 54 + (count > 0 and count * 16 + 4 or 0) } end
  end
  return out
end

-- The enchants: a picture of the slot and the short text, or a red "Missing". The hover has the whole text and lights up the item.
-- Everything counts that can have one in this game: also shields and what shoots, but no belts, jewels, wands or books.
-- A piece nobody has seen worn yet may well have one: that is "Unknown".
L.MARKED = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
L.CAN = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }
L.SCOPED = { [2] = true, [3] = true, [18] = true } -- bows, guns and crossbows
function L.canEnchant(slot, g)
  local item = L.GG.item(g[1])
  if item.loading then return false end
  if slot == 17 then return item[4] ~= "INVTYPE_HOLDABLE" end
  if slot == 18 then return item[5] == 2 and L.SCOPED[item[6]] == true end
  return L.CAN[slot] == true
end

-- What to show, as { slot, gear, state }, and how many are missing.
function L.listMarks()
  local out, missing = {}, 0
  for _, slot in ipairs(L.MARKED) do
    local g = L.view.gear[slot]
    local state = g and (g[2] ~= "" and "has" or L.canEnchant(slot, g) and (g[4] and "unknown" or "missing"))
    if state then out[_len(out) + 1] = { slot = slot, gear = g, state = state } end
    if state == "missing" then missing = missing + 1 end
  end
  return out, missing
end

function L.markRow(index)
  local row = L.marks[index]
  if row then return row end
  row = CreateFrame("Button", nil, L.sides.Enchants)
  row:SetWidth(112)
  row:SetHeight(L.LINE - 1)
  row.red = L.kit.round(row, "BACKGROUND", 0, 0, 0, 112, L.LINE - 1, 3, { 0.31, 0.155, 0.175 })
  row.lit = L.kit.round(row, "BACKGROUND", 1, 0, 0, 112, L.LINE - 1, 3, { 1, 1, 1 }, 0.1)
  row.lit:Hide()
  row.tile = L.kit.iconTile(row, "ARTWORK", 3, -2, 18, 1)
  row.tile:Color(L.kit.tone.hole[1], L.kit.tone.hole[2], L.kit.tone.hole[3])
  row.text = L.kit.label(row, 13, 27, -3, 85)
  row:SetScript("OnEnter", function()
    row.lit:Show()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.kit.names[row.slot], 1, 1, 1)
    if row.state == "has" then GameTooltip:AddLine(L.ENCHANT_TEXT[string.lower(row.gear[2])] or row.gear[2], L.kit.hexColor(L.kit.hue.green))
    else GameTooltip:AddLine("No enchant", L.kit.hexColor(L.kit.hue.red)) end
    GameTooltip:Show()
    L.kit.lightSlots({ [row.gear[1]] = true })
  end)
  row:SetScript("OnLeave", function() row.lit:Hide(); GameTooltip:Hide(); L.kit.lightSlots() end)
  L.marks[index] = row
  return row
end

-- First the enchants there are, two to a line, a long one on a line of its own. Then, under the one word "Missing", the slots without one, by name.
-- What nobody has seen worn is one line with how many; its hover names them. room: how high all of it may be. Returns how high it is.
L.HEAD = 22
function L.drawMarks(list, room)
  local groups, plan, lines, heads, column = { has = {}, missing = {}, unknown = {} }, {}, 0, 0, 0
  for _, e in ipairs(list) do table.insert(groups[e.state], e) end
  local function lay(group, named)
    for _, e in ipairs(group) do
      e.text = named and L.kit.names[e.slot] or L.GG.shortEnchant(e.gear[2], e.slot)
      e.long = _len(e.text) > 13
      if e.long and column == 1 then column, lines = 0, lines + 1 end
      plan[_len(plan) + 1] = { e = e, column = column, line = lines, heads = heads }
      if column == 1 or e.long then column, lines = 0, lines + 1 else column = 1 end
    end
    column, lines = 0, lines + column
  end
  lay(groups.has)
  local missing = _len(groups.missing) > 0 and { line = lines, heads = heads } or nil
  if missing then heads = heads + 1; lay(groups.missing, true) end
  local unknown = _len(groups.unknown) > 0 and { line = lines, heads = heads } or nil
  if unknown then heads = heads + 1 end
  local step = math.max(L.LINE, math.min(L.LINE + 5, math.floor((room - heads * L.HEAD) / math.max(1, lines))))
  local function down(at) return 42 + at.line * step + at.heads * L.HEAD end
  for i = 1, math.max(_len(plan), _len(L.marks)) do
    local row, p = L.markRow(i), plan[i]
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
      local shield = e.slot == 17 and L.GG.item(e.gear[1])[4] == "INVTYPE_SHIELD"
      row.tile.icon:SetTexture("Interface\\Icons\\" .. (shield and "INV_Shield_06" or L.SLOT_ICONS[e.slot]))
      row.tile.icon:SetVertexColor(L.kit.light, L.kit.light, L.kit.light)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT + p.column * 114, -down(p))
    end
  end
  L.sides.missing:SetShown(missing ~= nil)
  if missing then L.sides.missing:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT, -down(missing)) end
  L.sides.unknown:SetShown(unknown ~= nil)
  if unknown then
    L.sides.unknown:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT, -down(unknown))
    L.sides.unknown.count:SetText(_len(groups.unknown))
    L.sides.unknown.slots = groups.unknown
  end
  return lines * step + heads * L.HEAD
end

-- The weapons, worn ones first with a line in the class colour, then the best for this set.
function L.armRow(index)
  local row = L.arms[index]
  if row then return row end
  row = CreateFrame("Button", nil, L.sides.Weapons)
  row:SetWidth(L.WIDE)
  row:SetHeight(L.ARM - 1)
  row:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT, -42 - (index - 1) * L.ARM)
  row.hover = L.kit.round(row, "BACKGROUND", 2, 0, 0, L.WIDE, L.ARM - 1, 3, { 1, 1, 1 }, 0.1)
  row.hover:Hide()
  row.worn = L.kit.round(row, "BACKGROUND", 3, 0, 0, L.WIDE, L.ARM - 1, 3, { 1, 1, 1 }, 0)
  row.mark = L.kit.box(row, "ARTWORK", 0, -4, 2, 26, 1, 1, 1)
  row.tile = L.kit.iconTile(row, "ARTWORK", 5, -4, 26, 2)
  row.title = L.kit.label(row, 12, 38, -1, L.WIDE - 40)
  row.dps = L.kit.label(row, 13, 38, -17, 40)
  row.note = L.kit.label(row, 11, 84, -17, 90)
  row.note:SetTextColor(unpack(L.kit.soft))
  row.kind = L.kit.label(row, 11, L.WIDE - 57, -17, 53, "RIGHT")
  row.kind:SetTextColor(unpack(L.kit.soft))
  row:SetScript("OnEnter", function()
    row.hover:Show()
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(L.GG.itemLink(row.gear))
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
  row:SetScript("OnClick", function() if not row.isWorn then GameTooltip:Hide(); L.kit.swap(row.slot, row.gear) end end)
  L.GG.wishable(row, function() return row.gear[1] end)
  L.arms[index] = row
  return row
end

-- What a weapon does for spells: the first of these it has, as a number and a word.
function L.magic(g)
  local has = {}
  for _, c in ipairs(L.GG.scan(g).codes) do has[c[1]] = (has[c[1]] or 0) + c[2] end
  for _, code in ipairs({ L.view.who.role == "heal" and "heal" or L.bestSchool(L.result), "mpf", "scr", "shit", "int", "spi", "sta" }) do
    local value = L.sum(has, L.ROWS[code][2])
    if value > 0 then return "+" .. L.trim(value) .. (L.ROWS[code][3] == "%" and "%" or ""), L.ROWS[code][1] end
  end
end

function L.drawArms(list)
  L.scroll = math.max(0, math.min(math.floor(L.scroll), _len(list) - L.ARMS))
  L.sides.Weapons.bar:Place(L.scroll, L.ARMS, _len(list), L.ARMS * L.ARM - 1)
  for i = 1, L.ARMS do
    local row, w = L.armRow(i), list[i + L.scroll]
    row:SetShown(w ~= nil)
    if w then
      row.gear, row.slot, row.isWorn = w.gear, w.slot, w.worn
      row.mark:SetShown(w.worn == true)
      row.mark:SetVertexColor(L.kit.accent[1], L.kit.accent[2], L.kit.accent[3], 1)
      row.worn:SetVertexColor(L.kit.accent[1], L.kit.accent[2], L.kit.accent[3], w.worn and 0.12 or 0)
      local item, damage = L.GG.item(w.gear[1]), L.GG.scan(w.gear).weapon
      local hex = L.kit.quality[item[2]] or "ffffff"
      row.tile.icon:SetTexture(L.GG.itemIcon(w.gear[1]))
      row.tile.icon:SetVertexColor(L.kit.light, L.kit.light, L.kit.light)
      row.tile:Color(L.kit.hexColor(hex))
      row.title:SetText(L.kit.color(hex, item[1]))
      local number, note = damage.dps and string.format("%.1f", damage.dps), damage.wmax and string.format("%d-%d   %.2f", damage.wmin or 0, damage.wmax, damage.wsp or 0)
      if L.casts() then number, note = L.magic(w.gear) end
      row.dps:SetText(number or "")
      row.note:SetText(note or "")
      row.kind:SetText(w.kind or "")
    end
  end
end

-- A set: its name and how many pieces are worn, the pieces themselves with a hole for each that is missing, and what they give.
function L.setRow(index)
  local row = L.setRows[index]
  if row then return row end
  row = CreateFrame("Button", nil, L.inside)
  row:SetWidth(230)
  row.lit = L.kit.round(row, "BACKGROUND", 0, -6, 2, 232, 40, 3, { 1, 1, 1 }, 0.1)
  row.lit:Hide()
  row.line = L.kit.box(row, "BORDER", 2, 6, 218, 1, 1, 1, 1, 0.09)
  row.title = L.kit.label(row, 12, 2, 0, 180)
  row.count = L.kit.label(row, 12, 178, 0, 40, "RIGHT")
  row.pieces, row.bonuses = {}, {}
  for i = 1, 9 do
    local piece = CreateFrame("Button", nil, row)
    piece:SetWidth(22)
    piece:SetHeight(22)
    piece:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + (i - 1) * 24, -19)
    piece.hole = L.kit.round(piece, "BORDER", 0, 0, 0, 22, 22, 3, L.kit.tone.hole)
    piece.tile = L.kit.iconTile(piece, "ARTWORK", 1, -1, 20, 1)
    piece:SetScript("OnEnter", function()
      if not piece.gear then return end
      GameTooltip:SetOwner(piece, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(L.GG.itemLink(piece.gear))
      GameTooltip:Show()
      L.kit.lightSlots({ [piece.gear[1]] = true })
    end)
    piece:SetScript("OnLeave", function() GameTooltip:Hide(); L.kit.lightSlots() end)
    L.GG.wishable(piece, function() return piece.gear and piece.gear[1] end)
    row.pieces[i] = piece
  end
  row:SetScript("OnEnter", function()
    row.lit:Show()
    L.kit.lightSlots(row.ids)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(L.GG.itemLink(row.gear))
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() row.lit:Hide(); L.kit.lightSlots(); GameTooltip:Hide() end)
  L.setRows[index] = row
  return row
end

function L.drawSet(row, e)
  local set, best = e.set, 0
  row.gear, row.ids = set[5][1], {}
  for _, g in ipairs(set[5]) do row.ids[g[1]] = true; best = math.max(best, L.GG.item(g[1])[2]) end
  row.title:SetText(L.kit.color(L.kit.quality[best] or "ffffff", e.name))
  row.count:SetText(set[2] .. "/" .. set[3])
  for i, piece in ipairs(row.pieces) do
    local g = set[5][i]
    piece.gear = g
    piece:SetShown(i <= math.max(set[2], set[3]))
    piece.tile:SetShown(g ~= nil)
    if g then
      piece.tile.icon:SetTexture(L.GG.itemIcon(g[1]))
      piece.tile:Color(L.kit.hexColor(L.kit.quality[L.GG.item(g[1])[2]] or "ffffff"))
    end
  end
  for i = 1, math.max(_len(e.bonuses), _len(row.bonuses)) do
    local line, bonus = row.bonuses[i], e.bonuses[i]
    if not line then -- the number of pieces it takes, in a small green box, and the bonus
      line = { box = CreateFrame("Frame", nil, row) }
      line.box:SetWidth(232)
      line.box:SetHeight(16)
      L.kit.round(line.box, "BORDER", 0, 2, 0, 18, 15, 2, { 0.06, 0.36, 0.21 })
      line.number = L.kit.label(line.box, 11, 2, 0, 18, "CENTER")
      line.text = L.kit.label(line.box, 11, 26, 0, 206)
      line.text:SetJustifyV("TOP")
      line.text:SetTextColor(L.kit.hexColor(L.kit.hue.green))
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
L.breaks, L.drawn = {}, 0 -- how far down each line starts, and the first one on screen
function L.breakAt(y, after) -- the last one that is at most y down, or the first that is at least that
  local at = after and L.breaks[_len(L.breaks)] or 0
  for _, b in ipairs(L.breaks) do if after and b >= y then return b elseif not after and b <= y then at = b end end
  return at
end

function L.drawSets(sets, need, from)
  L.breaks = { 0 }
  local y = 0
  for i, e in ipairs(sets) do
    local row = L.setRow(i)
    L.drawSet(row, e)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", L.inside, "TOPLEFT", 6, -6 - y)
    row:SetHeight(e.height - 6)
    row.lit:Resize(232, e.height - 6)
    row.line:SetShown(i > 1)
    row:Show()
    for _, bonus in ipairs(e.bonuses) do
      for n = 1, bonus[4] do L.breaks[_len(L.breaks) + 1] = y + 52 + (bonus[3] + n - 1) * 16 end
    end
    y = y + e.height
    L.breaks[_len(L.breaks) + 1] = y
  end
  for i = _len(sets) + 1, _len(L.setRows) do L.setRows[i]:Hide() end
  local room = L.HEIGHT - 6 - from
  L.scroll = math.max(0, math.min(L.scroll, need - room))
  L.drawn = 0
  if L.scroll > 0 then L.drawn = L.breakAt(L.scroll, L.scroll >= need - room) end
  L.window:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT - 6, -from)
  L.window:SetHeight(math.max(1, need > room and L.breakAt(L.drawn + room) - L.drawn or room))
  L.inside:SetHeight(math.max(1, need))
  L.window:SetVerticalScroll(L.drawn)
  L.sides.Enchants.bar:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.WIDTH - 9, -from - 6)
  L.sides.Enchants.bar:Place(L.scroll, room, need, room - 8)
end

-- The card on the right: the enchants with the sets under them, or the weapons.
function L.drawRight(r)
  local list, missing = L.listMarks()
  for _, name in ipairs(L.SIDES) do
    L.sides[name]:SetShown(name == L.side)
    L.sides[name].tab:Choose(name == L.side, L.kit.accent[1], L.kit.accent[2], L.kit.accent[3])
  end
  L.sides.Enchants.tab:Count(missing)
  local weapons, any = L.view.weapons or {}, false
  L.sides.Weapons.tab.text:SetText("Weapons" .. (_len(weapons) > 0 and L.kit.color(L.kit.hue.soft, "  " .. _len(weapons)) or ""))
  if L.side == "Weapons" then
    L.drawArms(weapons)
    any = _len(weapons) > 0
  else
    local sets, need = L.listOf(r), 0
    for _, e in ipairs(sets) do need = need + e.height end
    local from = 42 + L.drawMarks(list, L.HEIGHT - 42 - 14 - need)
    L.sides.split:SetShown(_len(list) > 0 and _len(sets) > 0)
    L.sides.split:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT + 2, -from - 4)
    L.drawSets(sets, need, _len(list) > 0 and from + 6 or 38)
    any = _len(list) + _len(sets) > 0
  end
  L.panel.none:SetText(any and "" or "None")
end

-- An icon under the mouse lights up its set and its enchant. id is nil when the mouse leaves it.
function L.GG.lightEffect(id)
  for _, row in ipairs(L.marks or {}) do row.lit:SetShown(id ~= nil and row.gear ~= nil and row.gear[1] == id) end
  for _, row in ipairs(L.setRows or {}) do row.lit:SetShown(id ~= nil and row.ids ~= nil and row.ids[id] == true) end
end

L.draw = function()
  for i, name in ipairs(L.PAGES) do
    L.tabs[i]:Choose(name == L.page, L.kit.accent[1], L.kit.accent[2], L.kit.accent[3])
    L.tabs[i]:SetShown(L.player ~= nil)
  end
  L.tabs.groove:SetShown(L.player ~= nil)
  L.kit.showGear(L.player ~= nil and L.page == "Gear")
  L.GG.showTalents(L.page == "Talents" and L.player or nil, L.view and L.view.who)
  L.GG.showWishes(L.page == "Wishlist" and L.player or nil)
  if L.page ~= "Gear" or not L.player then L.panel:Hide(); L.partial:SetText(""); L.result = nil; return end
  L.result = L.GG.stats(L.player, L.view.gear, L.view.who)
  L.drawStats(L.result)
  L.drawRight(L.result)
  L.panel:Show()
end

function L.build()
  L.kit = L.GG.kit
  L.tabs, L.sides, L.large, L.small, L.resists, L.rest, L.marks, L.setRows, L.arms = {}, {}, {}, {}, {}, {}, {}, {}, {}
  L.panel = CreateFrame("Frame", "GuildyGearStatsPanel", L.kit.stage)
  L.panel:SetPoint("TOPLEFT", L.kit.stage, "TOPLEFT", 330, -182)
  L.panel:SetWidth(L.WIDTH)
  L.panel:SetHeight(L.HEIGHT)
  L.panel:SetFrameLevel(L.kit.stage:GetFrameLevel() + 10)
  L.panel:EnableMouse(true)
  L.kit.onWheel(L.panel, function(delta)
    if L.side == "Weapons" then L.scroll = L.scroll - 2 * delta
    else L.scroll = delta > 0 and math.min(L.drawn - 40 * delta, L.breakAt(L.drawn - 1)) or math.max(L.drawn - 40 * delta, L.breakAt(L.drawn + 1, true)) end -- a line at least
    L.draw()
  end)
  L.kit.sheet(L.panel, "BACKGROUND", -8, 0, 0, 232, L.SHEET, 4, L.kit.tone.sheet) -- the stats
  L.kit.sheet(L.panel, "BACKGROUND", -8, 37, -L.SHEET - 8, 158, 60, 4, L.kit.tone.sheet) -- the weapons, a column on its side
  L.kit.sheet(L.panel, "BACKGROUND", -8, L.RIGHT - 8, 0, L.WIDTH - L.RIGHT + 8, L.HEIGHT, 4, L.kit.tone.sheet) -- enchants and sets, or the weapons they own
  L.tabs.groove = L.kit.round(L.kit.stage, "BACKGROUND", 0, 707, -146, 179, 28, 4, L.kit.tone.hole)
  local x = 710
  for i, name in ipairs(L.PAGES) do
    local title = name
    local tab, wide = CreateFrame("Button", "GuildyGearPage" .. name, L.kit.stage), ({ 46, 59, 64 })[i]
    tab:SetWidth(wide)
    tab:SetHeight(22)
    tab:SetPoint("TOPLEFT", L.kit.stage, "TOPLEFT", x, -149)
    x = x + wide + 2
    tab.text = L.kit.label(tab, 12, 0, -3, wide, "CENTER")
    tab.text:SetText(name)
    L.kit.choice(tab, wide, 22)
    tab:SetScript("OnClick", function() L.page = title; L.scroll = 0; L.kit.redraw() end)
    L.tabs[i] = tab
  end
  for i = 1, 3 do L.large[i] = L.statOf(L.panel, 32, 72, "large") end
  for i = 1, 6 do L.small[i] = L.statOf(L.panel, 24, 70, "named") end
  for i = 1, _len(L.RESISTANCES) do L.resists[i] = L.statOf(L.panel, 16, 43) end
  L.panel.under, L.panel.over = L.kit.box(L.panel, "BORDER", 10, 0, 212, 1, 1, 1, 1, 0.08), L.kit.box(L.panel, "BORDER", 10, 0, 212, 1, 1, 1, 1, 0.08)
  L.more = L.foldBar(L.panel, 216, "More", "GuildyGearMore", function() L.moreOpen = not L.moreOpen; L.draw() end)
  L.kit.round(L.panel, "BACKGROUND", -2, L.RIGHT - 1, -7, 234, 28, 4, L.kit.tone.hole)
  for i, name in ipairs(L.SIDES) do
    local title, half = name, 113
    local part = CreateFrame("Frame", nil, L.panel) -- what the tab shows
    part:SetPoint("TOPLEFT", L.panel, "TOPLEFT", 0, 0)
    part:SetWidth(L.WIDTH)
    part:SetHeight(L.HEIGHT)
    part.bar = L.kit.scrollbar(part, L.WIDTH - 9, -42, function(first) L.scroll = first; L.draw() end)
    local tab = CreateFrame("Button", "GuildyGear" .. name, L.panel)
    tab:SetWidth(half)
    tab:SetHeight(22)
    tab:SetPoint("TOPLEFT", L.panel, "TOPLEFT", L.RIGHT + 2 + (i - 1) * (half + 2), -10)
    tab.text = L.kit.label(tab, 12, 0, -3, half, "CENTER")
    tab.text:SetText(name)
    tab.badge = CreateFrame("Frame", nil, tab)
    tab.badge:SetWidth(18)
    tab.badge:SetHeight(16)
    L.kit.round(tab.badge, "ARTWORK", 0, 0, 0, 18, 16, 2, { 0.68, 0.27, 0.25 })
    tab.number = L.kit.label(tab.badge, 11, 0, -1, 18, "CENTER")
    function tab:Count(n) -- how many are missing, next to the word
      tab.badge:SetShown(n > 0)
      tab.badge:SetPoint("TOPLEFT", tab, "TOPLEFT", (half - 22 + math.ceil(tab.text:GetStringWidth())) / 2 + 4, -3)
      tab.number:SetText(n)
      tab.text:SetWidth(n > 0 and half - 22 or half)
    end
    L.kit.choice(tab, half, 22)
    tab:SetScript("OnClick", function() L.side = title; L.scroll = 0; L.draw() end)
    part.tab = tab
    L.sides[name] = part
  end
  L.sides.split = L.kit.box(L.sides.Enchants, "BORDER", 0, 0, 220, 1, 1, 1, 1, 0.08)
  local function word(text, hue, name) -- a word with a thin line after it, for what is under it
    local head = CreateFrame("Button", name, L.sides.Enchants)
    head:SetWidth(226)
    head:SetHeight(L.HEAD)
    local r, g, b = L.kit.hexColor(L.kit.hue[hue])
    head.text = L.kit.label(head, 11, 3, -5, 120)
    head.text:SetText(text)
    head.text:SetTextColor(r, g, b)
    local from = 9 + math.ceil(head.text:GetStringWidth())
    head.line = L.kit.box(head, "BORDER", from, -13, (name and 200 or 224) - from, 1, r, g, b, 0.3)
    head.count = L.kit.label(head, 11, 196, -5, 28, "RIGHT")
    head.count:SetTextColor(r, g, b)
    return head
  end
  L.sides.missing, L.sides.unknown = word("Missing", "red"), word("Unknown", "soft", "GuildyGearUnknown")
  L.sides.unknown:SetScript("OnEnter", function()
    GameTooltip:SetOwner(L.sides.unknown, "ANCHOR_RIGHT")
    GameTooltip:SetText("Never seen worn", 1, 1, 1)
    local ids = {}
    for _, e in ipairs(L.sides.unknown.slots or {}) do ids[e.gear[1]] = true; GameTooltip:AddLine(L.kit.names[e.slot], L.kit.hexColor(L.kit.hue.soft)) end
    GameTooltip:Show()
    L.kit.lightSlots(ids)
  end)
  L.sides.unknown:SetScript("OnLeave", function() GameTooltip:Hide(); L.kit.lightSlots() end)
  -- The sets lie in a window that shows a part of them when there is much.
  L.window = CreateFrame("ScrollFrame", "GuildyGearEffects", L.sides.Enchants)
  L.window:SetWidth(238)
  L.window:SetHeight(L.HEIGHT)
  L.inside = CreateFrame("Frame", nil, L.window)
  L.inside:SetWidth(238)
  L.inside:SetHeight(L.HEIGHT)
  L.window:SetScrollChild(L.inside)
  L.panel.none = L.kit.label(L.panel, 12, L.RIGHT + 4, -44, 218)
  L.panel.none:SetTextColor(unpack(L.kit.soft))
  L.partial = L.kit.label(L.kit.stage, 11, 638, -153, 62, "RIGHT")
  L.partial:SetTextColor(L.kit.hexColor(L.kit.hue.amber))
end

function L.GG.onTalents() return L.page == "Talents" end

L.RESIST_WORDS = { rfi = "Fire resistance", rna = "Nature resistance", rfr = "Frost resistance", rsh = "Shadow resistance", rar = "Arcane resistance" }
table.insert(L.GG.explain, function(add) -- what the explainer says about this page
  if not L.panel then return end
  add(L.tabs[1], "Gear and stats")
  add(L.tabs[2], "Talent trees")
  add(L.tabs[3], "Wanted items")
  add(L.partial, "Gear stats only", nil, "RIGHT")
  if not L.panel:IsVisible() then return end
  add(L.panel, "Main spec stats", nil, { 4, -select(5, L.large[1]:GetPoint()) - 2, 224, 82 })
  local top, bottom = -select(5, L.small[1]:GetPoint()), -select(5, L.small[4]:GetPoint())
  add(L.panel, "Other spec stats", nil, { 4, top - 2, 224, bottom - top + 36 })
  for i, code in ipairs(L.RESISTANCES) do add(L.resists[i], L.RESIST_WORDS[code]) end
  add(L.more, "Less used stats")
  for _, stat in ipairs(L.rest) do add(stat, "Less used stat") end
  add(L.sides.Enchants.tab, "Enchants and sets")
  if L.sides.Enchants.tab.badge:IsShown() then add(L.sides.Enchants.tab.badge, "Missing enchants") end
  add(L.sides.Weapons.tab, "All known weapons")
  if L.side == "Weapons" then
    for _, row in ipairs(L.arms) do
      add(row, row.isWorn and "In this set" or "Swap it in")
      if row:IsVisible() and L.GG.scan(row.gear).weapon.dps and not L.casts() then
        add(row.dps, "DPS", nil, "LEFT")
        add(row.note, "Damage, speed", nil, "LEFT")
      end
      add(row.kind, "Weapon type", nil, "RIGHT")
    end
    return
  end
  for _, row in ipairs(L.marks) do add(row, row.state == "missing" and "No enchant" or row.slot and L.kit.names[row.slot] .. " enchant") end
  add(L.sides.unknown, "Never seen worn")
  for _, row in ipairs(L.setRows) do
    add(row.count, "Pieces worn", nil, "RIGHT", L.window)
    for _, piece in ipairs(row.pieces) do add(piece, piece.gear and "Worn piece" or "Missing piece", nil, nil, L.window) end
    for _, line in ipairs(row.bonuses) do add(line.box, "Active bonus", nil, nil, L.window) end
  end
end)

-- Called by Window.lua whenever it has drawn a player's gear; m is nil when nobody is selected.
function L.GG.showPages(m, shown)
  if not L.GG.kit then return end
  if not L.panel then L.build() end
  if m ~= L.player then L.scroll = 0 end
  L.player, L.view = m, shown
  L.draw()
end

-- The spec that gear fits best, by the names Window.lua knows. nil while the game is still loading the items. --------

L.RANK_GEAR = { "^Blood Guard's", "^Legionnaire's", "^Champion's", "^Warlord's", "^General's", "^High Warlord's", "^Knight%-Lieutenant's", "^Knight%-Captain's",
  "^Lieutenant Commander's", "^Marshal's", "^Field Marshal's", "^Grand Marshal's" }

function L.GG.inferSpec(m, gear)
  local r = L.GG.stats(m, gear)
  if r.loading then return nil end
  local function s(code) return r.gear[code] or 0 end
  if s("rfi") >= 100 then return "Fire res" end
  local rank, insignia = 0, false
  for _, g in pairs(gear) do
    local name = L.GG.item(g[1])[1]
    for _, pattern in ipairs(L.RANK_GEAR) do if string.find(name, pattern) then rank = rank + 1; break end end
    insignia = insignia or string.find(name, "^Insignia of the ") ~= nil
  end
  if rank >= 7 or (rank >= 4 and insignia) then return "PvP" end
  local main, off = gear[16] and L.GG.item(gear[16][1]), gear[17] and L.GG.item(gear[17][1])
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
