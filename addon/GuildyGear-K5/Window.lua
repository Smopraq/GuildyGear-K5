-- The GuildyGear window: the list of players on the left, the gear and sets of the selected one on the right.
local _, GG = ...
GG.explain = {} -- what the explainer says about each part of the window, see Help.lua

local SLOTS = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist",
  "Hands", "Ring", "Ring", "Trinket", "Trinket", "Back", "Mainhand", "Offhand", "Ranged", "Tabard" }
-- Class and item colours: the game's own, a little softer, and lighter where those are hard to read on dark.
local QUALITY = { [0] = "919aab", "d2d7e0", "4bcf3a", "5a9fe0", "b985e0", "e0913c", "d6c281" }
local CLASS = { Druid = "e88a3a", Hunter = "abd473", Mage = "66bfe0", Paladin = "e592b6", Priest = "d2d7e0",
  Rogue = "e3d75f", Shaman = "609fe0", Warlock = "ab9ddb", Warrior = "d0a67c" }
-- The names of the empty slots' pictures in the game.
local EMPTY = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Finger", "Finger", "Trinket", "Trinket", "Chest", "MainHand", "SecondaryHand", "Ranged", "Tabard" }
local LEFT, RIGHT, WEAPONS = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local ROWS, ROW_HEIGHT, CHIPS, CHOICES = 20, 21, 7, 11
-- The window, and in it the columns of icons: where they start, how high they are, and from one icon to the next.
local LIST = 148 -- how wide the list of players is: a class and a name, and on top five sorts side by side
local WIDE, HIGH, TOP, TALL, STEP = 678 + LIST, 600, 182, 403, 49
-- { key, name of its button, its word in the bar (none: the picture of a class), what the mouse-over says where the word isn't the whole of it }
local SORTS = { { "rank", "Rank", "Rank" }, { "name", "Name", "A-Z", "Name" }, { "class", "Class", nil, "Class" }, { "prof", "Prof", "Prof", "Profession" },
  { "level", "Level", "iLvl", "Item level" } }
local FONT, GAME_FONT, FLAT = "Interface\\AddOns\\GuildyGear-K5\\Media\\Text.ttf", "Fonts\\ARIALN.TTF", "Interface\\Buttons\\WHITE8X8"
local ACCENT = { 0.25, 0.62, 1 } -- follows the class of the selected player, see theme()

-- What the sets are called per class: { role for the Stats page, talent tree whose picture is the backdrop, icon }.
local SPECS = {
  Warrior = {
    Protection = { "tank", "WarriorProtection", "INV_Shield_06" },
    ["Fury tank"] = { "tank", "WarriorFury", "Ability_Warrior_DefensiveStance" },
    ["Main tank"] = { "tank", "WarriorProtection", "INV_Shield_06" },
    Fury = { "dps", "WarriorFury", "Ability_Warrior_InnerRage" },
    Arms = { "dps", "WarriorArms", "Ability_Warrior_SavageBlow" },
  },
  Paladin = {
    Holy = { "heal", "PaladinHoly", "Spell_Holy_HolyBolt" },
    Protection = { "tank", "PaladinProtection", "Spell_Holy_DevotionAura" },
    ["Main tank"] = { "tank", "PaladinProtection", "Spell_Holy_DevotionAura" },
    Retribution = { "dps", "PaladinCombat", "Spell_Holy_AuraOfLight" },
  },
  Druid = {
    Bear = { "tank", "DruidFeralCombat", "Ability_Racial_BearForm" },
    ["Main tank"] = { "tank", "DruidFeralCombat", "Ability_Racial_BearForm" },
    Cat = { "dps", "DruidFeralCombat", "Ability_Druid_CatForm" },
    Restoration = { "heal", "DruidRestoration", "Spell_Nature_HealingTouch" },
    Balance = { "caster", "DruidBalance", "Spell_Nature_StarFall" },
  },
  Shaman = {
    Restoration = { "heal", "ShamanRestoration", "Spell_Nature_MagicImmunity" },
    Enhancement = { "dps", "ShamanEnhancement", "Spell_Nature_LightningShield" },
    Elemental = { "caster", "ShamanElementalCombat", "Spell_Nature_Lightning" },
  },
  Priest = { Holy = { "heal", "PriestHoly", "Spell_Holy_HolyBolt" }, Shadow = { "caster", "PriestShadow", "Spell_Shadow_ShadowWordPain" } },
  Mage = { Frost = { "caster", "MageFrost", "Spell_Frost_FrostBolt02" }, Fire = { "caster", "MageFire", "Spell_Fire_FlameBolt" } },
  Rogue = { Combat = { "dps", "RogueCombat", "Ability_Rogue_SliceDice" }, Daggers = { "dps", "RogueAssassination", "Ability_BackStab" } },
  Hunter = { Marksmanship = { "dps", "HunterMarksmanship", "Ability_Marksmanship" } },
  Warlock = { ["SM/Ruin"] = { "caster", "WarlockDestruction", "Spell_Shadow_ShadowBolt" } },
}
local ANY = { ["Fire res"] = { "fire", nil, "Spell_Fire_FireArmor" }, PvP = { nil, nil, "INV_BannerPVP_01" } } -- with the usual spec's backdrop

local TITLES = { ["Fire res"] = "Resist", ["Main tank"] = "Tank", ["As worn"] = "Worn" } -- on screen; the names themselves are in saved and shared data
local function titleOf(name) return TITLES[name] or name end

-- Where each class is in the game's picture of all class icons.
local CLASS_ICON = { Warrior = { 0, 0 }, Mage = { 0.25, 0 }, Rogue = { 0.496, 0 }, Druid = { 0.742, 0 }, Hunter = { 0, 0.25 }, Shaman = { 0.25, 0.25 }, Priest = { 0.496, 0.25 },
  Warlock = { 0.742, 0.25 }, Paladin = { 0, 0.5 } }

-- How light each level is, from low to high.
-- The game's own Contrast setting makes dark darker and light lighter, so the darkest isn't black here and the lightest isn't white.
local TONE = { hole = { 0.088, 0.1, 0.132 }, ground = { 0.095, 0.107, 0.14 }, sheet = { 0.145, 0.16, 0.203 }, card = { 0.2, 0.22, 0.272 } }

-- Text is small, so it is semibold and light, but not white: that glares on dark.
-- SOFT is for what goes with something else, OFF for what is switched off or doesn't fit. Colours in a text: HUE.
local LIGHT = 0.85 -- of the item pictures
local INK, SOFT, OFF = { 0.83, 0.85, 0.885 }, { 0.68, 0.72, 0.79 }, { 0.5, 0.54, 0.62 }
local HUE = { soft = "adb8c9", off = "808a9e", blue = "6badde", amber = "dcab45", green = "62cc91", fire = "de9355", red = "de7d70", gold = "ffd640" }

local shown, lines, offset, selected = {}, {}, 0, nil -- the players in the list, and its lines: { m = player } or { head = "Rank 5" }
local raidOnly = false
local sortBy, sortDown = "rank", false
local otherSort = { "group", false } -- the sort of the raid list while everyone is shown, and the other way around
local setIndex = 1 -- which of the selected player's views is shown, see views()
local swaps = {} -- slot -> gear entry put there by clicking, false for an emptied slot
local pickSlot, pickOffset, unfolded = nil, 0, false -- the slot the list of other pieces is open for, and whether it shows those that make no sense too
local finding, people = false, {} -- true while the search box is in use for items; everyone who can be in the list
local ui = {} -- the window and its parts, filled by build()

local function color(hex, text) return "|cff" .. (hex or "ffffff") .. text .. "|r" end
local itemInfo, itemIcon, itemLink = GG.item, GG.itemIcon, GG.itemLink

local PROF_ICON = { Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving", Engineering = "Trade_Engineering",
  Herbalism = "Trade_Herbalism", Leatherworking = "INV_Misc_ArmorKit_17", Mining = "Trade_Mining", Skinning = "INV_Misc_Pelt_Wolf_01", Tailoring = "Trade_Tailoring",
  Cooking = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice", Fishing = "Trade_Fishing" }
local function profIcon(name) return "Interface\\Icons\\" .. PROF_ICON[name] end

local function professions(m)
  local out = {}
  for _, p in ipairs(m.prof) do out[#out + 1] = p[1] .. " " .. p[2] end
  return out[1] and table.concat(out, ", ") or ""
end

-- What can be shown for a player: the known sets, then the gear exactly as the armory last had it.
local function views(m)
  local out = {}
  for _, s in ipairs(m.sets or {}) do out[#out + 1] = s end
  if not (out[1] and out[1].worn) then -- the first set can be exactly that already
    out[#out + 1] = { name = "As worn", seen = m.readAt, gear = m.gear, armory = true }
  end
  return out
end

local function averageLevel(gear)
  local sum, n = 0, 0
  for slot, g in pairs(gear) do
    local level = itemInfo(g[1])[3]
    if slot ~= 4 and slot ~= 19 and level > 0 then sum = sum + level; n = n + 1 end
  end
  return n > 0 and sum / n or 0
end

-- Gear that was seen in the game has no name yet: it gets the spec it fits best.
local function nameSets(m)
  for i, set in ipairs(m.sets or {}) do
    if set.unnamed then
      local name = GG.inferSpec and GG.inferSpec(m, set.gear)
      set.name = name or "Worn " .. GG.day(set.seen)
      if name then
        set.unnamed = nil
        for j = #m.sets, 1, -1 do
          local other = m.sets[j]
          if j ~= i and other.name == name then
            if other.seen then set.name = name .. " 2" else table.remove(m.sets, j) end -- a guess gives way
          end
        end
        return nameSets(m) -- the list may have become shorter
      end
    end
  end
end

-- The spec of a view: role, talent tree and icon. Sets that aren't a spec take the tree of the player's first set that is.
local function specOf(m, view)
  local own = SPECS[m.class] or {}
  local function find(name) return own[name] or own[(string.gsub(name or "", " 2$", ""))] end
  local spec, usual = find(view.name) or ANY[view.name] or {}, nil
  for _, v in ipairs(views(m)) do usual = usual or find(v.name) end
  return spec[1], spec[2] or (usual and usual[2]), spec[3] or (usual and usual[3])
end

local function twoHanded(g) return g and GG.twoHanded(g[1]) end

-- The gear of a view with the swapped pieces in it.
local function withSwaps(view)
  local gear = {}
  for slot, g in pairs(view.gear) do gear[slot] = g end
  for slot, g in pairs(swaps) do if g then gear[slot] = g else gear[slot] = nil end end
  return gear
end

local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- Every piece the player could put in a slot instead: from their known sets and from the other items they own.
local function choices(m, slot, gear)
  local out, have = {}, {}
  local now, other = gear[slot], gear[PAIR[slot] or (slot == 16 and 17) or (slot == 17 and 16) or 0]
  if now then have[now[1]] = true end
  if other then have[other[1]] = true end -- already worn in the other hand or finger
  local function add(g)
    if g and not have[g[1]] then have[g[1]] = true; out[#out + 1] = g end
  end
  for _, view in ipairs(views(m)) do
    add(view.gear[slot])
    if PAIR[slot] then add(view.gear[PAIR[slot]]) end
  end
  for _, g in ipairs(m.spares[slot] or m.spares[PAIR[slot] or 0] or {}) do add(g) end
  return out
end

-- Who the pieces are judged for: the spec of the set on screen, or for PvP, resistance and "as worn" the player's usual one.
local USUAL = { Warrior = "Fury", Paladin = "Holy", Druid = "Restoration", Shaman = "Restoration", Priest = "Holy", Mage = "Frost", Rogue = "Combat", Hunter = "Marksmanship", Warlock = "SM/Ruin" }
local function wearer(m, view)
  local own, fire = SPECS[m.class] or {}, view.name == "Fire res"
  local name = string.gsub(view.name or "", " 2$", "")
  if not own[name] then
    local usual
    for _, v in ipairs(views(m)) do
      local other = string.gsub(v.name or "", " 2$", "")
      if own[other] and not (fire and m.class == "Warrior" and own[other][1] ~= "tank") then usual = usual or other end -- warriors tank in it
    end
    usual = usual or fire and m.class == "Warrior" and "Protection" or GG.inferSpec and GG.inferSpec(m, view.gear)
    name = own[usual or ""] and usual or USUAL[m.class]
  end
  local role = own[name] and own[name][1] or "dps"
  if m.class == "Druid" then role = role == "tank" and "bear" or role == "dps" and "cat" or role
  elseif m.class == "Hunter" then role = "ranged" end
  return { class = m.class, role = role, spec = name, fire = fire, pvp = view.name == "PvP" }
end

-- The pieces for a slot, what makes sense in this set first, and per piece the word for why it doesn't.
local function sortedChoices(m, view, slot, gear)
  return GG.sortFit(wearer(m, view), slot, choices(m, slot, gear), gear[slot])
end

-- Puts a piece in a slot. A two-handed weapon empties the off hand, and an off hand needs a one-handed weapon.
local function swap(m, view, slot, g)
  swaps[slot] = g
  local gear = withSwaps(view)
  if slot == 16 and twoHanded(g) then swaps[17] = false
  elseif slot == 16 and swaps[17] == false then swaps[17] = nil -- a one-handed weapon again
  elseif slot == 17 and twoHanded(gear[16]) then
    swaps[16] = false
    gear[16] = nil
    for _, c in ipairs((sortedChoices(m, view, 16, gear))) do
      if not twoHanded(c) then swaps[16] = c; break end
    end
  end
end

-- The weapons a player owns (for a hunter those that shoot): what is worn, then what else would do in this set, best first,
-- as { gear, slot, kind, worn }. Those who cast also hold books and wands.
local HANDS = { INVTYPE_WEAPONMAINHAND = "Main", INVTYPE_WEAPONOFFHAND = "Off", INVTYPE_2HWEAPON = "2H", INVTYPE_HOLDABLE = "Off", INVTYPE_SHIELD = "Shield", INVTYPE_RANGEDRIGHT = "Wand" }
local function ownedWeapons(m, view, gear)
  local who = wearer(m, view)
  local out, at, from, to, casts = {}, {}, who.role == "ranged" and 18 or 16, 17, who.role == "caster" or who.role == "heal"
  if who.role == "ranged" or casts then to = 18 end
  local function counts(item) return item[5] == 2 or casts and (item[4] == "INVTYPE_HOLDABLE" or item[4] == "INVTYPE_SHIELD") end
  local function kind(g)
    local item = itemInfo(g[1])
    return (casts or item[4] ~= "INVTYPE_RANGEDRIGHT") and HANDS[item[4] or ""] or nil
  end
  for slot = from, to do
    local list, why = sortedChoices(m, view, slot, gear)
    for _, g in ipairs(list) do
      local item = itemInfo(g[1])
      if not why[g] and not at[g[1]] and (counts(item) or item.loading) then
        at[g[1]] = (GG.fit(who, casts and slot or from, g)) -- as if it were in the main hand, to compare them all
        out[#out + 1] = { gear = g, slot = slot, kind = kind(g) }
      end
    end
  end
  table.sort(out, function(a, b)
    local x, y = at[a.gear[1]], at[b.gear[1]]
    if x ~= y then return x > y end
    return a.gear[1] < b.gear[1]
  end)
  for slot = to, from, -1 do
    local g = gear[slot]
    if g and counts(itemInfo(g[1])) then table.insert(out, 1, { gear = g, slot = slot, kind = kind(g), worn = true }) end
  end
  return out
end

-- The ids of everything a player was seen wearing, owns or looted.
local function owned(m)
  if m.owned then return m.owned end
  local ids = {}
  for _, view in ipairs(views(m)) do for _, g in pairs(view.gear) do ids[g[1]] = true end end
  for _, list in pairs(m.spares) do for _, g in ipairs(list) do ids[g[1]] = true end end
  for _, id in ipairs(m.looted) do ids[id] = true end
  m.owned = ids
  return ids
end

GG.owned, GG.classColors = owned, CLASS -- for Find.lua and Wishlist.lua, also before the window was ever open

-- Everything about a member the search box looks at: a text, and the ids of all their items.
local function searchable(m)
  if m.search then return m.search, m.ids end
  local t, ids = { m.name, m.rank or "", m.class, professions(m) }, {}
  for _, view in ipairs(views(m)) do
    t[#t + 1] = view.name or ""
    for _, g in pairs(view.gear) do if g[2] ~= "" then t[#t + 1] = g[2] end end
  end
  for id in pairs(owned(m)) do ids[id] = true end
  for _, w in ipairs(GG.wishesOf(m.name)) do ids[w.id] = true end
  t[#t + 1] = GG.craftWords(m.name)
  m.search, m.ids = string.lower(table.concat(t, "\n")), ids
  return m.search, m.ids
end

-- Everyone in the current raid (or party), as { name, class, raid group }. Empty when you are alone.
local function groupMembers()
  local out = {}
  local function add(name, class, group)
    if name then out[#out + 1] = { GG.short(name), GG.className(class) or "", group or 1 } end
  end
  local count = GetNumGroupMembers()
  if IsInRaid() then
    for i = 1, count do
      local name, _, group, _, _, class = GetRaidRosterInfo(i)
      add(name, class, group)
    end
  elseif count > 0 then
    add(UnitName("player"), select(2, UnitClass("player")))
    for i = 1, count - 1 do add(UnitName("party" .. i), select(2, UnitClass("party" .. i))) end
  end
  return out
end

local makers -- while a recipe is open: name -> who can make it, and only they are in the list
local function applyFilter(text)
  text = string.lower(text or "")
  local source, inGroup = GG.members(), nil
  if raidOnly then
    source, inGroup = {}, {}
    for i, g in ipairs(groupMembers()) do
      -- Raid members nobody has seen the gear of still show, greyed out.
      local m = GG.member(g[1]) or { name = g[1], class = g[2], missing = true, search = string.lower(g[1] .. "\n" .. g[2]), ids = {},
        rankNumber = 99, prof = {}, second = {}, profKey = "", profKey2 = "", average = 0 }
      inGroup[m] = { g[3], i }
      source[#source + 1] = m
    end
  end
  people = source
  if makers then
    source = {}
    for name, w in pairs(makers) do
      local m = w.m or { name = name, class = w.class and string.gsub(string.lower(w.class), "^%l", string.upper) or nil, missing = true, search = string.lower(name), ids = {}, rank = "", rankNumber = 99, prof = {}, second = {}, profKey = "", profKey2 = "", average = 0 }
      if not inGroup or inGroup[m] then source[#source + 1] = m end
    end
  end
  shown = {}
  local named, matches = {}, {} -- named: whose name has the text in it; they come before the people with a matching item or profession
  local function itemMatches(id)
    if matches[id] == nil then
      local item = itemInfo(id)
      matches[id] = not item.loading and string.find(string.lower(item[1]), text, 1, true) ~= nil
    end
    return matches[id]
  end
  for _, m in ipairs(source) do
    local words, ids = searchable(m)
    local hit = text == "" or string.find(words, text, 1, true)
    if not hit then for id in pairs(ids) do if itemMatches(id) then hit = true; break end end end
    if hit then
      shown[#shown + 1] = m
      named[m] = text ~= "" and string.find(string.lower(m.name), text, 1, true) and true or false
    end
    if not m.missing then m.average = averageLevel(views(m)[1].gear) end
  end
  table.sort(shown, function(a, b)
    if named[a] ~= named[b] then return named[a] end
    if makers and makers[a.name].online ~= makers[b.name].online then return makers[a.name].online end
    local x, y
    if sortBy == "name" then x, y = a.name, b.name
    elseif sortBy == "class" then x, y = a.class, b.class
    elseif sortBy == "prof" then -- a second click sorts on the other profession
      if sortDown then x, y = a.profKey2, b.profKey2 else x, y = a.profKey, b.profKey end
      if (x == "" or y == "") and x ~= y then return y == "" end -- no professions: always last
    elseif sortBy == "level" then x, y = b.average, a.average
    elseif inGroup then
      x, y = inGroup[a][1], inGroup[b][1]
      if x == y then return inGroup[a][2] < inGroup[b][2] end -- as they stand in the raid
    else x, y = a.rankNumber, b.rankNumber end
    if x == y then return a.name < b.name end
    if sortDown and sortBy ~= "prof" then return x > y end
    return x < y
  end)
  -- What a group of players has in common is said once, above them. A row itself is only the class and the name.
  lines = {}
  local last
  for _, m in ipairs(shown) do
    m.group = inGroup and inGroup[m][1]
    local head = text == "" and (sortBy == "rank" and m.rank or sortBy == "class" and m.class or sortBy == "group" and "Group " .. m.group) or nil
    if makers then head = makers[m.name].online and "Online" or "Offline" end
    if head and head ~= last then lines[#lines + 1] = { head = head } end
    last = head
    lines[#lines + 1] = { m = m }
  end
end

-- A colour as text on a dark card: as strong as it gets, with only as much white as it takes to read it.
local function vivid(r, g, b)
  local top = math.max(r, g, b, 0.01)
  r, g, b = r / top * 0.88, g / top * 0.88, b / top * 0.88
  while 0.2126 * r ^ 2.2 + 0.7152 * g ^ 2.2 + 0.0722 * b ^ 2.2 < 0.4 do r, g, b = r + (0.9 - r) * 0.06, g + (0.9 - g) * 0.06, b + (0.9 - b) * 0.06 end
  return r, g, b
end

local function hexColor(hex)
  return tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255, tonumber(string.sub(hex, 5, 6), 16) / 255
end

-- Colours the window for a player's class. ACCENT stays the same table, because Stats.lua reads it too.
local function theme(m)
  local r, g, b = 0.25, 0.62, 1
  if m and CLASS[m.class or ""] then r, g, b = hexColor(CLASS[m.class]) end
  if m and m.class == "Shaman" then r, g, b = 0.16, 0.52, 1 -- the class blue is too dark to read
  elseif m and m.class == "Priest" then r, g, b = 0.6, 0.63, 0.71 end -- light text has to stand out
  ACCENT[1], ACCENT[2], ACCENT[3] = r, g, b
  local base, part = TONE.sheet, m and 0.09 or 0
  ui.head:SetVertexColor(base[1] + r * part, base[2] + g * part, base[3] + b * part)
  ui.portrait:Color(r, g, b, 0)
  for i = 1, ROWS do ui.list[i].surface:SetVertexColor(r * 0.34 + 0.1, g * 0.34 + 0.1, b * 0.34 + 0.1, 1) end
end

-- The talent tree picture behind the gear and the icon next to the name.
local function showSpec(tree, icon)
  for side, texture in pairs(ui.art) do
    texture:SetShown(tree ~= nil)
    if tree then texture:SetTexture("Interface\\TalentFrame\\" .. tree .. "-" .. side) end
  end
  if icon then ui.icon:SetTexture("Interface\\Icons\\" .. icon) end
  ui.portrait:SetShown(icon ~= nil)
end

local function refreshList()
  local total = #lines
  if offset > total - ROWS then offset = total - ROWS end
  if offset < 0 then offset = 0 end
  for i = 1, ROWS do
    local row, line = ui.list[i], lines[i + offset]
    local m = line and line.m
    row:SetShown(line ~= nil)
    row:Head(line and line.head and (makers and line.head == "Online" and color(HUE.green, "Online") or line.head))
    row.guess:SetShown(makers ~= nil and m ~= nil and makers[m.name].hand)
    row.fill:SetShown(m ~= nil and m == selected)
    row:SetFrameLevel(ui.wheel:GetFrameLevel() + (m and m == selected and 3 or 1)) -- above its neighbours
    if m then
      local hex = CLASS[m.class or ""] or "ffffff"
      if m.missing or makers and not makers[m.name].online then hex = makers and HUE.soft or HUE.off end
      row.class:Class(m.class)
      row.text:SetText(m == selected and m.name or color(hex, m.name))
    end
    row:Right(not makers and m or nil)
  end
  ui.bar:Place(offset, ROWS, total, ROWS * ROW_HEIGHT)
  if #shown > 0 then ui.empty:SetText("")
  elseif raidOnly and #groupMembers() == 0 then ui.empty:SetText("Empty")
  elseif #GG.members() == 0 then ui.empty:SetText(GG.db() and "Empty" or "Guildless")
  else ui.empty:SetText("None") end
  ui.count:SetText(#shown .. (raidOnly and " players" or ("/" .. #GG.members())))

  local rank, name = raidOnly and "Group" or "Rank", sortBy == "name" and sortDown and "Z-A" or "A-Z"
  if ui.sorts.rank.text:GetText() ~= rank then
    ui.sorts.rank.text:SetText(rank)
    ui.placeSorts() -- another word, another width
  end
  ui.sorts.name.text:SetText(name)
  for key, button in pairs(ui.sorts) do
    local on = key == sortBy or key == "rank" and sortBy == "group"
    button:Choose(on, ACCENT[1], ACCENT[2], ACCENT[3])
    button.up:SetShown(on and sortDown)
    button.down:SetShown(on and not sortDown)
  end

  ui.switch:Choose(raidOnly, ACCENT[1], ACCENT[2], ACCENT[3])
  if raidOnly then ui.switch.sign:SetVertexColor(vivid(ACCENT[1], ACCENT[2], ACCENT[3])) else ui.switch.sign:SetVertexColor(0.6, 0.64, 0.74) end
end

local refreshGear

local function choose(m)
  selected, setIndex, swaps, pickSlot, finding = m, 1, {}, nil, false
  if GG.toggleOptions then GG.toggleOptions(false) end
  GG.toggleCrafts(false)
  GG.hideTicks()
end

-- The list of other pieces for pickSlot, drawn over the column the slot is not in. What makes no sense in this set is folded away under one row.
local function refreshPicker(m, view, gear)
  local picker = ui.picker
  if not m or not pickSlot then picker:Hide(); return end
  local pieces, why = sortedChoices(m, view, pickSlot, gear) -- why[piece] = the word for what makes no sense about it
  local list, others = {}, 0
  if swaps[pickSlot] ~= nil then list[1] = { gear = view.gear[pickSlot] or nil, undo = true } end
  for _, g in ipairs(pieces) do
    if why[g] then others = others + 1 else list[#list + 1] = { gear = g } end
  end
  if others > 0 then
    list[#list + 1] = { fold = true }
    if unfolded then for _, g in ipairs(pieces) do if why[g] then list[#list + 1] = { gear = g, wrong = why[g] } end end end
  end
  local total = #list
  if total == 0 then pickSlot = nil; picker:Hide(); return end
  local many = math.min(total, CHOICES)
  pickOffset = math.max(0, math.min(pickOffset, total - many))
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", ui.stage, "TOPLEFT", ui.gear[pickSlot].right and 258 or 330, -TOP) -- beside its column; over the weapons
  picker.title:SetText(SLOTS[pickSlot] .. color(HUE.soft, "   Owned"))
  picker.count:SetText(#pieces)
  for i, row in ipairs(picker.rows) do
    local e = i <= many and list[i + pickOffset] or nil
    row:SetShown(e ~= nil)
    row.fold, row.undo = e and e.fold, e and e.undo
    row.gear, row.link = e and e.gear, e and e.gear and itemLink(e.gear) or nil
    row.tile:SetShown(e ~= nil and not e.fold)
    row.line:SetShown(e ~= nil and e.fold == true and i > 1)
    row.closed:SetShown(e ~= nil and e.fold == true and not unfolded)
    row.open:SetShown(e ~= nil and e.fold == true and unfolded)
    row.note:SetText("")
    row.level:SetText("")
    if e and e.fold then
      row.text:SetText(color(HUE.soft, "Others"))
      row.level:SetText(color(HUE.soft, others))
    elseif e and e.gear then
      local g, wrong = e.gear, e.wrong
      local item = itemInfo(g[1])
      local hex, light = wrong and HUE.off or QUALITY[item[2]] or "ffffff", wrong and 0.6 or LIGHT
      row.icon:SetTexture(itemIcon(g[1]))
      row.icon:SetDesaturated(wrong ~= nil)
      row.icon:SetVertexColor(light, light, light)
      row.text:SetText(color(hex, item[1]))
      if wrong then row.tile:Color(0.3, 0.33, 0.4) else row.tile:Color(hexColor(hex)) end
      if item[3] > 0 then row.level:SetText(wrong and color(HUE.off, item[3]) or item[3]) end
      local fire = GG.fireOf(g)
      local note = fire > 0 and color(HUE.fire, fire .. " FR") or ""
      local worn, size, gain = GG.setWith(gear, pickSlot, g)
      if worn and worn > 1 and (gain or note == "") then note = color(gain and HUE.green or HUE.soft, worn .. "/" .. size) end -- of its set, green when it brings a bonus
      row.note:SetText(e.undo and color(HUE.blue, "back") or wrong and color(HUE.off, wrong) or note)
    elseif e then -- the slot was empty in this set
      row.icon:SetDesaturated(false)
      row.icon:SetTexture(FLAT)
      row.icon:SetVertexColor(0.1, 0.11, 0.13)
      row.text:SetText(color(HUE.off, "Empty"))
      row.note:SetText(color(HUE.blue, "back"))
    end
  end
  picker:SetHeight(30 + 27 * many) -- as high as it needs
  picker.sheet:Resize(306, 30 + 27 * many)
  picker.bar:Place(pickOffset, many, total, 27 * many - 2)
  picker:Show()
end

local SPEC_SETS = { ["Main tank"] = true, ["Fire res"] = true, PvP = true, Armory = true, ["As worn"] = true }

-- The spec to name when the real talents aren't known: that of the set on screen, or else of the player's first set that has one.
local function specName(m, view)
  local own = SPECS[m.class] or {}
  for _, v in ipairs({ view, unpack(views(m)) }) do
    local name = string.gsub(v.name or "", " 2$", "")
    if own[name] and not SPEC_SETS[name] then return name end
  end
end

local function seenText(m, view)
  if view.armory or not view.by then return (view.armory and "Armory " or "Worn ") .. (view.seen and view.seen > 0 and GG.when(view.seen) or "") end
  return (view.by == m.name and "Synced " or "Inspected ") .. GG.when(view.seen)
end

-- How likely it is that they still wear this: 100% when it was just seen, a tenth less with every day after that. An estimate has a ceiling:
-- 70% as long as a player's own talents aren't known, 50% for a set nobody saw them wear.
local function accuracyOf(m, view)
  local seen, why = view.seen and view.seen > 0 and view.seen or nil, {}
  local part = seen and 100 * 0.9 ^ (math.max(0, GG.now() - seen) / 86400) or 50
  if not seen then why[1] = "Never seen worn" end
  if not GG.readTalents(m.class, m.talents and m.talents.text) then part = math.min(part, 70); why[#why + 1] = "Talents estimated" end
  return math.floor(part + 0.5), seen and seenText(m, view) or nil, why
end

refreshGear = function()
  local m = selected
  if not m or m.missing then
    ui.title:SetText(m and color(HUE.soft, m.name) or #GG.members() > 0 and "Select" or "Empty")
    ui.sub:SetText(m and "Unseen" or "")
    ui.build:SetText("")
    ui.average:SetText("")
    ui.averageLabel:SetText("")
    ui.source:SetText("")
    ui.accuracy:Hide()
    ui.skills:Set(m)
    showSpec()
    for i = 1, CHIPS do ui.chips[i]:Hide() end
    ui.groove:Hide()
    for i = 1, 19 do ui.gear[i]:Hide() end
    refreshPicker()
    if GG.showPages then GG.showPages() end
    return
  end
  ui.sub:SetText(m.level .. " " .. m.race .. " " .. m.class .. "   " .. m.rank)
  nameSets(m)
  local all = views(m)
  local view = all[setIndex] or all[1]
  local gear = withSwaps(view)
  local swapped = next(swaps) ~= nil
  local role, tree, icon = specOf(m, view)
  showSpec(tree, icon)
  ui.title:SetText(color(CLASS[m.class], m.name) .. (view.armory and "" or color(HUE.soft, "  " .. titleOf(view.name))))
  local builds, at -- on the Talents page of a player whose own aren't known the row has popular builds instead of sets
  if GG.onTalents and GG.onTalents() then builds, at = GG.estimates(m, wearer(m, view)) end
  local x = 265
  for i = 1, CHIPS do
    local chip, v, b = ui.chips[i], not builds and all[i] or nil, builds and builds[i] or nil
    chip.view, chip.build = v, b
    chip:SetShown(v ~= nil or b ~= nil)
    if v or b then
      -- With a green line: really seen worn. Without: put together from what they own.
      chip.text:SetText(b and b[1] or titleOf(v.name))
      chip.worn:SetShown(v ~= nil and v.seen ~= nil)
      x = chip:Place(x, b ~= nil and b[3])
      chip:Choose(v == view or b ~= nil and i == at, ACCENT[1], ACCENT[2], ACCENT[3])
    end
  end
  ui.groove:SetShown(#all > 0)
  ui.groove:Resize(x - 261)
  if swapped then ui.source:SetText(color(HUE.blue, "Swapped"))
  else
    local part, worn, why = accuracyOf(m, view)
    local hex = part >= 80 and HUE.green or part >= 50 and HUE.amber or HUE.red
    ui.source:SetText("Accuracy " .. color(hex, part .. "%"))
    ui.accuracy.part, ui.accuracy.hex, ui.accuracy.worn, ui.accuracy.why = part, hex, worn, why
    ui.accuracy:SetWidth(math.ceil(ui.source:GetStringWidth()) + 4)
  end
  ui.accuracy:SetShown(not swapped)
  ui.skills:Set(m)
  local build, real = GG.buildText(m, specName(m, view), view.name)
  ui.build:SetText(color(real and HUE.green or HUE.soft, build))
  ui.build:SetPoint("TOPLEFT", ui.stage, "TOPLEFT", 358 + math.ceil(ui.sub:GetStringWidth()) + 10, -82)
  ui.average:SetText(string.format("%.1f", averageLevel(gear)))
  local stats = GG.stats(m, gear)
  local fire = stats.gear.rfi or 0
  ui.averageLabel:SetText((fire > 0 and color(HUE.fire, fire .. " FR") .. "   " or "") .. "iLvl")
  for i = 1, 19 do
    local row, g = ui.gear[i], gear[i]
    row.more = i ~= 4 and i ~= 19 and #choices(m, i, gear) or 0
    row.choices = row.more > 0 or swaps[i] ~= nil
    row.lit:SetVertexColor(1, 1, 1, i == pickSlot and 0.25 or 0)
    local item = g and itemInfo(g[1])
    row.item, row.link, row.state = g and g[1], nil, nil
    if item then
      local hex = QUALITY[item[2]] or "ffffff"
      row.icon:SetTexture(itemIcon(g[1]))
      row.icon:SetVertexColor(LIGHT, LIGHT, LIGHT)
      local red, green, blue = hexColor(hex)
      row.tile:Color(red, green, blue, 0)
      local level = item[3] and item[3] > 0 and i ~= 4 and i ~= 19 and item[3]
      row.level:SetText(level or "")
      row.badge:SetShown(level and true or false)
      row.enchanted:SetShown(g[2] ~= "")
      if swaps[i] then row.state = { "Swapped", 0.25, 0.63, 1 } elseif g[4] and view.seen then row.state = { "Estimated", 0.91, 0.69, 0.29 } end
      row.link = itemLink(g)
    else
      row.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. EMPTY[i])
      row.icon:SetVertexColor(0.55, 0.55, 0.6)
      row.tile:Color(0.26, 0.285, 0.36, 0)
      row.level:SetText("")
      row.badge:Hide()
      row.enchanted:Hide()
    end
    if row.state then row.guess:SetVertexColor(row.state[2], row.state[3], row.state[4], 1) end
    row.guess:SetShown(row.state ~= nil)
    row.wished:SetShown(row.item ~= nil and GG.wanted(row.item))
    row:Show()
  end
  refreshPicker(m, view, gear)
  if GG.showPages then
    GG.showPages(m, { name = view.name, who = wearer(m, view), seen = view.seen, worn = view.worn and not swapped, armory = view.armory, swapped = swapped, gear = gear,
      weapons = ownedWeapons(m, view, gear) })
  end
end

local function refreshStatus()
  local text = GG.syncStatus and GG.syncStatus() or ""
  if text ~= "" then text = color(HUE.blue, text) .. "   " end
  local stamp, app = GG.db() and GG.db().armory.stamp or 0, GG.appStatus
  if app and app.error and app.error ~= "" then text = text .. color(HUE.red, app.error) .. "   " end
  ui.updated:SetText(text .. (stamp > 0 and "Armory " .. GG.when(stamp) or ""))
end

local function refresh()
  if not ui.ready then return end -- window still being built
  refreshStatus()
  theme(selected)
  refreshList()
  refreshGear()
  if GG.showFind then
    local text = ui.search:GetText() or ""
    local asked = finding and string.len(text) >= 3
    for _, m in ipairs(GG.members()) do if string.lower(m.name) == string.lower(text) then asked = false end end
    if asked then GG.toggleCrafts(false) end
    GG.showFind(asked and text or nil, people)
  end
end

local function rect(parent, layer, r, g, b, a, sub)
  local t = parent:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(FLAT)
  t:SetVertexColor(r, g, b, a or 1)
  return t
end

local function box(parent, layer, x, y, width, height, r, g, b, a, sub) -- sub: its place in the layer
  local t = rect(parent, layer, r, g, b, a, sub)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  t:SetWidth(width)
  t:SetHeight(height)
  return t
end

-- Depth, after how dark interfaces do it (Material, Fluent, Josh Comeau's shadows):
-- one light, above and a little to the left, so every shadow falls 1 to the right for 2 down;
-- what lies higher is lighter; a shadow is two: a tight dark one and a wide faint one, in the ground's own blue, not black;
-- a thin line around everything, brightest on top; few raised things.
-- Corners after Windows 11: 4 for sheets and cards, 3 for what lies in them. An icon sits inside its card, as far from the left as from the top.
-- Between sheets there are always 8.
-- The pictures in Media are white and take any colour.

local function bundle(list) -- several textures that behave as one
  local b = { list = list }
  function b:SetVertexColor(...) for _, t in ipairs(list) do t:SetVertexColor(...) end end
  function b:SetShown(on) for _, t in ipairs(list) do t:SetShown(on) end end
  function b:Show() b:SetShown(true) end
  function b:Hide() b:SetShown(false) end
  return b
end

-- A picture whose corners keep their size, whatever the box: corner in pixels, part of the picture that is corner.
local function sliced(parent, layer, sub, picture, x, y, width, height, corner, part, r, g, b, a)
  corner = math.min(corner, width / 2, height / 2)
  local xs, ys, uv = { 0, corner, width - corner, width }, { 0, corner, height - corner, height }, { 0, part, 1 - part, 1 }
  local list, columns = {}, {}
  for i = 1, 3 do
    for j = 1, 3 do
      local t = box(parent, layer, x + xs[i], y - ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j], r, g, b, a or 1, sub)
      t:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\" .. picture)
      t:SetTexCoord(uv[i], uv[i + 1], uv[j], uv[j + 1])
      list[#list + 1] = t
      columns[#columns + 1] = i
    end
  end
  local out = bundle(list)
  function out:Resize(wide, tall) -- another size
    tall = tall or height
    for n, t in ipairs(list) do
      local i, j = columns[n], (n - 1) % 3 + 1
      if i == 2 then t:SetWidth(wide - 2 * corner) end
      if j == 2 then t:SetHeight(tall - 2 * corner) end
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", parent, "TOPLEFT", i == 3 and x + wide - corner or x + xs[i], j == 3 and y - tall + corner or y - ys[j])
    end
  end
  return out
end

local function round(parent, layer, sub, x, y, width, height, radius, c, a)
  return sliced(parent, layer, sub, "Round", x, y, width, height, radius, 0.25, c[1], c[2], c[3], a or 1)
end

local function shadow(parent, layer, sub, x, y, width, height, spread, down, a)
  return sliced(parent, layer, sub, "Soft", x - spread + down / 2, y + spread - down, width + 2 * spread, height + 2 * spread, spread * 1.5, 0.375, 0.012, 0.016, 0.035, a)
end

-- A raised surface: two shadows, the surface and its edge, on sub to sub + 3 of the layer. Returns the surface, and all of it as one.
local function sheet(parent, layer, sub, x, y, width, height, radius, c, high)
  local wide = shadow(parent, layer, sub, x, y, width, height, high and 26 or 16, high and 12 or 7, high and 0.75 or 0.6)
  local tight = shadow(parent, layer, sub + 1, x, y, width, height, high and 6 or 4, high and 3 or 2, 0.6)
  local fill = round(parent, layer, sub + 2, x, y, width, height, radius, c)
  local edge = sliced(parent, layer, sub + 3, "Edge", x, y, width, height, 8, 0.25, 1, 1, 1, 0.75)
  local list = {}
  for _, part in ipairs({ wide, tight, fill, edge }) do for _, t in ipairs(part.list) do list[#list + 1] = t end end
  local all = bundle(list)
  function all:Resize(w, h)
    local far, near = high and 52 or 32, high and 12 or 8
    wide:Resize(w + far, h + far)
    tight:Resize(w + near, h + near)
    fill:Resize(w, h)
    edge:Resize(w, h)
  end
  return fill, all
end

-- What lies flat in a sheet: the surface and its edge, without a shadow.
local function plate(parent, layer, sub, x, y, width, height, radius, c)
  local fill = round(parent, layer, sub, x, y, width, height, radius, c)
  sliced(parent, layer, sub + 1, "Edge", x, y, width, height, 8, 0.25, 1, 1, 1, 0.55)
  return fill
end

-- An icon in its card: a small shadow, a glow for the few large ones, a rim in a colour and the picture with round corners. tile(r, g, b, glow) colours it.
local function iconTile(parent, layer, x, y, size, rim)
  local function layered(sub, picture, grow, dx, dy, r, g, b, a)
    local t = box(parent, layer, x - grow + dx, y + grow - dy, size + 2 * grow, size + 2 * grow, r, g, b, a, sub)
    if picture then t:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\" .. picture) end
    return t
  end
  local tile = {}
  tile.shadow = layered(0, "Soft", size / 4, 1, 2, 0.012, 0.016, 0.035, 0.8)
  tile.glow = layered(1, "Soft", math.min(size / 2, 28), 0, 0, 1, 1, 1, 0)
  tile.rim = layered(2, "Icon", rim, 0, 0, 1, 1, 1, 1)
  tile.icon = layered(3, nil, 0, 0, 0, 1, 1, 1, 1)
  tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if parent.CreateMaskTexture then
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\Icon", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    mask:SetWidth(size)
    mask:SetHeight(size)
    tile.icon:AddMaskTexture(mask)
  end
  function tile:Color(r, g, b, glow)
    tile.rim:SetVertexColor(r, g, b, 1)
    tile.glow:SetVertexColor(r, g, b, glow or 0)
  end
  function tile:SetShown(on) for _, t in ipairs({ tile.shadow, tile.glow, tile.rim, tile.icon }) do t:SetShown(on) end end
  return tile
end

-- One of the small line pictures in Media, white in any colour.
local GLYPHS = { "users", "eye", "globe", "timer", "activity", "crown", "calendar", "back", "gear", "close", "search", "swords", "again", "shield", "clock", "data", "right", "down", "letters", "wand", "hammer", "bars", "check", "star" }
local function glyph(parent, layer, name, x, y, size, r, g, b)
  local t = box(parent, layer, x, y, size, size, r or 0.84, g or 0.86, b or 0.9)
  t:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\Glyphs")
  for i, n in ipairs(GLYPHS) do
    if n == name then
      local column, row = (i - 1) % 8, math.floor((i - 1) / 8)
      t:SetTexCoord(column / 8, (column + 1) / 8, row / 4, (row + 1) / 4)
    end
  end
  return t
end

-- Ctrl and the mouse wheel make the window larger or smaller, from half its size to what fits on the screen. Its middle stays where it is,
-- unless that would push an edge off the screen. The size is kept.
local function fitting(zoom)
  local most = math.min(2, UIParent:GetWidth() / WIDE, UIParent:GetHeight() / HIGH)
  return math.max(10, math.min(math.floor(zoom * 20 + 0.5), math.floor(most * 20))) / 20
end

local function setZoom(zoom)
  local frame, old = ui.frame, ui.zoom
  zoom = fitting(zoom)
  local x, y = frame:GetCenter() -- in the window's own size
  frame:SetScale(zoom)
  if x then
    local width, height, w, h = UIParent:GetWidth(), UIParent:GetHeight(), WIDE / 2 * zoom, HIGH / 2 * zoom
    x, y = math.max(w, math.min(width - w, x * old)), math.max(h, math.min(height - h, y * old))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / zoom, y / zoom)
  end
  ui.zoom, GuildyGearDB.zoom = zoom, zoom
  ui.percent:SetText(math.floor(zoom * 100 + 0.5) .. "%")
  ui.percent:Show()
  ui.updated:Hide()
  local turn = (ui.turns or 0) + 1
  ui.turns = turn
  C_Timer.After(1.5, function() if ui.turns == turn then ui.percent:Hide(); ui.updated:Show() end end)
end

-- What the wheel does over a frame when Ctrl is up: act(delta).
local function onWheel(frame, act)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    if IsControlKeyDown() then setZoom(ui.zoom + delta * 0.05) elseif act then act(delta) end
  end)
end

-- A scrollbar: bar:Place(first, visible, total, height) puts it right, and dragging or clicking it calls moved(first).
local function scrollbar(parent, x, y, moved)
  local bar = CreateFrame("Button", nil, parent)
  bar:SetWidth(8)
  bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  bar.track, bar.thumb = box(bar, "ARTWORK", 2, 0, 4, 10, 1, 1, 1, 0.07), box(bar, "OVERLAY", 2, 0, 4, 10, 0.55, 0.61, 0.73)
  local first, last, height, size, held = 0, 0, 1, 1, nil
  local function pull() -- to where the mouse is
    local down = bar:GetTop() - select(2, GetCursorPosition()) / bar:GetEffectiveScale()
    if not held then held = down >= first / last * (height - size) and down <= first / last * (height - size) + size and down - first / last * (height - size) or size / 2 end
    local to = math.floor(math.max(0, math.min(1, (down - held) / (height - size))) * last + 0.5)
    if to ~= first then moved(to) end
  end
  bar:SetScript("OnMouseDown", function() held = nil; pull(); bar:SetScript("OnUpdate", pull) end)
  bar:SetScript("OnMouseUp", function() bar:SetScript("OnUpdate", nil) end)
  bar:SetScript("OnHide", function() bar:SetScript("OnUpdate", nil) end)
  bar:SetScript("OnEnter", function() bar.thumb:SetVertexColor(0.86, 0.9, 0.98) end)
  bar:SetScript("OnLeave", function() bar.thumb:SetVertexColor(0.55, 0.61, 0.73) end)
  function bar:Place(at, visible, total, tall)
    bar:SetShown(total > visible)
    if total <= visible then return end
    first, last, height = at, total - visible, tall
    size = math.max(16, height * visible / total)
    bar:SetHeight(height)
    bar.track:SetHeight(height)
    bar.thumb:SetHeight(size)
    bar.thumb:ClearAllPoints()
    bar.thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -(height - size) * first / last)
  end
  return bar
end

local function classTile(parent, layer, x, y, size, rim) -- tile:Class(name) shows the class
  local tile = iconTile(parent, layer, x, y, size, rim)
  tile.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  function tile:Class(class)
    local at = CLASS_ICON[class or ""]
    tile:SetShown(at ~= nil)
    if not at then return end
    tile.icon:SetTexCoord(at[1] + 0.02, at[1] + 0.226, at[2] + 0.02, at[2] + 0.23)
    local r, g, b = hexColor(CLASS[class])
    tile:Color(r, g, b, 0)
  end
  return tile
end

local function rule(parent, x, y, width)
  box(parent, "ARTWORK", x, y, width, 1, 1, 1, 1, 0.1)
end

-- A row of choices: a dark groove with the chosen one lying in it as a raised button.
local function choice(button, width, height)
  local fill, all = sheet(button, "BACKGROUND", 0, 0, 0, width, height, 3, TONE.card)
  function button:Resize(w)
    button:SetWidth(w)
    all:Resize(w, height)
  end
  function button:Choose(on, r, g, b)
    all:SetShown(on)
    if on then fill:SetVertexColor(r * 0.36 + 0.09, g * 0.36 + 0.09, b * 0.36 + 0.09, 1) end
    if button.text then button.text:SetTextColor(unpack(on and INK or SOFT)) end
  end
end

local function setFont(t, size) -- the game's own when the addon's isn't there
  t:SetFont(FONT, size)
  if not t:GetFont() then t:SetFont(GAME_FONT, size) end
end

local function label(parent, size, x, y, width, justify)
  local t = parent:CreateFontString(nil, "OVERLAY")
  size = size < 11 and 12 or size < 13 and 13 or size < 15 and 14 or size
  setFont(t, size)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  t:SetWidth(width)
  t:SetHeight(size + 3)
  t:SetJustifyH(justify or "LEFT")
  t:SetTextColor(unpack(INK))
  t:SetShadowColor(0, 0, 0, 1)
  t:SetShadowOffset(1, -1)
  return t
end

local function tip(frame, text) -- one word at the mouse, for what is only a picture
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:SetText(text, 1, 1, 1)
  GameTooltip:Show()
end

local function skillLine(name, text) -- the picture, the name, and at the right what there is to say of it
  GameTooltip:AddDoubleLine("|T" .. profIcon(name) .. ":14|t " .. name, text, SOFT[1], SOFT[2], SOFT[3], 1, 1, 1)
end

local function skillsTip(frame, m) -- all tradeskills of a player
  if not (m.prof[1] or m.second[1]) then return end
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine(m.name, " ", 1, 1, 1, 1, 1, 1)
  for _, list in ipairs({ m.prof, m.second }) do for _, p in ipairs(list) do skillLine(p[1], p[2]) end end
  GameTooltip:Show()
end

local function guildSkillsTip(frame) -- of everyone who can be in the list: how many have a tradeskill, and the highest
  local many, top = {}, {}
  for _, m in ipairs(people) do
    for _, list in ipairs({ m.prof, m.second }) do for _, p in ipairs(list) do many[p[1]], top[p[1]] = (many[p[1]] or 0) + 1, math.max(top[p[1]] or 0, p[2]) end end
  end
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine("Profession", "Players   Top", 1, 1, 1, SOFT[1], SOFT[2], SOFT[3])
  for _, list in ipairs({ GG.PROFS, GG.SECOND }) do for _, name in ipairs(list) do if many[name] then skillLine(name, many[name] .. "      " .. top[name]) end end end
  GameTooltip:Show()
end

-- A slot is only its icon: the level in the corner, green top right when it is enchanted, amber (a guess) or blue (swapped) top left.
-- The rest is in the tooltip.
local function gearIcon(slot, x, y, size)
  local row = CreateFrame("Button", nil, ui.stage)
  row:SetWidth(size)
  row:SetHeight(size)
  row:SetPoint("TOPLEFT", ui.stage, "TOPLEFT", x, y)
  row.tile = iconTile(row, "ARTWORK", 0, 0, size, size > 30 and 2 or 1)
  row.icon = row.tile.icon
  row.badge = round(row, "ARTWORK", 4, size - 20, -size + 15, 20, 15, 2, TONE.hole, 0.9)
  row.level = label(row, 11, size - 20, -size + 15, 20, "CENTER")
  row.enchanted = round(row, "ARTWORK", 4, size - 9, -1, 8, 8, 1, { 0.33, 0.78, 0.52 })
  row.guess = round(row, "ARTWORK", 4, 1, -1, 8, 8, 1, { 1, 1, 1 })
  row.wished = bundle({ glyph(row, "OVERLAY", "star", 2, -size + 14, 12, 1, 0.84, 0.25) }) -- on your wishlist
  table.insert(row.wished.list, 1, round(row, "ARTWORK", 4, 0, -size + 16, 16, 16, 2, TONE.hole, 0.9))
  row.lit = round(row, "ARTWORK", 5, 0, 0, size, size, 3, { 1, 1, 1 }, 0)
  row:SetScript("OnClick", function()
    if pickSlot == slot or not row.choices then pickSlot = nil else pickSlot, pickOffset, unfolded = slot, 0, false end
    refreshGear()
  end)
  row:SetScript("OnEnter", function()
    row.lit:SetVertexColor(1, 1, 1, 0.18)
    GameTooltip:SetOwner(row, row.column and "ANCHOR_LEFT" or "ANCHOR_RIGHT") -- away from the enchants, where the item's effect lights up
    if row.link then GameTooltip:SetHyperlink(row.link) else GameTooltip:SetText(SLOTS[slot], 1, 1, 1) end
    if row.state then GameTooltip:AddLine(row.state[1], row.state[2], row.state[3], row.state[4]) end
    if (row.more or 0) > 0 then -- counts what makes sense in this set
      local all, more = views(selected), 0
      local view = all[setIndex] or all[1]
      local list, why = sortedChoices(selected, view, slot, withSwaps(view))
      for _, g in ipairs(list) do if not why[g] then more = more + 1 end end
      if more > 0 then GameTooltip:AddLine("+" .. more .. " owned", vivid(ACCENT[1], ACCENT[2], ACCENT[3])) end
    end
    GameTooltip:Show()
    if GG.lightEffect then GG.lightEffect(row.item) end
  end)
  row:SetScript("OnLeave", function()
    row.lit:SetVertexColor(1, 1, 1, slot == pickSlot and 0.25 or 0)
    GameTooltip:Hide()
    if GG.lightEffect then GG.lightEffect() end
  end)
  GG.wishable(row, function() return row.item end)
  ui.gear[slot] = row
end

local function buildPicker()
  local picker = CreateFrame("Frame", nil, ui.stage)
  picker:SetFrameStrata("DIALOG") -- above the cards
  picker:SetWidth(306)
  picker:SetHeight(332)
  picker:EnableMouse(true)
  onWheel(picker, function(delta)
    pickOffset = pickOffset - 2 * delta
    refreshGear()
  end)
  picker.sheet = select(2, sheet(picker, "BACKGROUND", 0, 0, 0, 306, 332, 4, TONE.card, true))
  picker.title = label(picker, 13, 8, -5, 210)
  picker.count = label(picker, 11, 197, -6, 95, "RIGHT")
  picker.count:SetTextColor(unpack(SOFT))
  picker.rows = {}
  for i = 1, CHOICES do
    local row = CreateFrame("Button", nil, picker)
    row:SetWidth(292)
    row:SetHeight(26)
    row:SetPoint("TOPLEFT", picker, "TOPLEFT", 4, -24 - (i - 1) * 27)
    row.fill = round(row, "BORDER", 0, 0, 0, 292, 26, 3, { 1, 1, 1 }, 0)
    row.tile = iconTile(row, "ARTWORK", 3, -2, 22, 1)
    row.icon = row.tile.icon
    row.line = box(row, "ARTWORK", 4, 1, 284, 1, 1, 1, 1, 0.22)
    row.closed, row.open = glyph(row, "ARTWORK", "right", 6, -5, 16), glyph(row, "ARTWORK", "down", 6, -5, 16)
    row.text = label(row, 13, 32, -5, 178)
    row.note = label(row, 11, 206, -5, 50, "RIGHT")
    row.level = label(row, 13, 260, -5, 28, "RIGHT")
    row.level:SetTextColor(unpack(INK))
    row:SetScript("OnEnter", function()
      row.fill:SetVertexColor(1, 1, 1, 0.1)
      if not row.link then return end
      GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(row.link)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
      row.fill:SetVertexColor(1, 1, 1, 0)
      GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function()
      local all = views(selected)
      if row.fold then unfolded = not unfolded; refreshGear(); return end
      if row.undo then
        swaps[pickSlot] = nil
        if pickSlot == 16 and swaps[17] == false or pickSlot == 17 then -- the weapon that was put away comes back too
          swaps[16], swaps[17] = nil, nil
        end
      else swap(selected, all[setIndex] or all[1], pickSlot, row.gear) end
      pickSlot = nil
      GameTooltip:Hide()
      refreshGear()
    end)
    GG.wishable(row, function() return row.gear and row.gear[1] end)
    picker.rows[i] = row
  end
  picker.bar = scrollbar(picker, 297, -25, function(first) pickOffset = first; refreshGear() end)
  picker:Hide()
  ui.picker = picker
end

local function listRow(index)
  local row = CreateFrame("Button", nil, ui.wheel)
  row:SetWidth(LIST)
  row:SetHeight(ROW_HEIGHT)
  row:SetPoint("TOPLEFT", ui.wheel, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
  row.hover = round(row, "BACKGROUND", 4, -5, 0, LIST + 5, ROW_HEIGHT, 3, { 1, 1, 1 }, 0.08)
  row.hover:Hide()
  row.surface, row.fill = sheet(row, "BACKGROUND", 0, -5, 1, LIST + 5, ROW_HEIGHT + 2, 3, TONE.card, false)
  row.class = classTile(row, "ARTWORK", 1, -4, 15, 1)
  row.text = label(row, 13, 24, -3, LIST - 26)
  row.head, row.line = label(row, 11, 2, -4, LIST - 6), box(row, "BORDER", 0, -12, 10, 1, 1, 1, 1, 0.1)
  row.head:SetTextColor(unpack(SOFT))
  row.level = label(row, 11, LIST - 31, -4, 30, "RIGHT")
  row.level:SetTextColor(unpack(SOFT))
  row.guess = label(row, 13, LIST - 16, -3, 14, "CENTER") -- nobody but someone's tick says that they can make it
  row.guess:SetText("?")
  row.guess:SetTextColor(hexColor(HUE.amber))
  row.guess:Hide()
  row.profs = { iconTile(row, "ARTWORK", LIST - 30, -4, 14, 1), iconTile(row, "ARTWORK", LIST - 14, -4, 14, 1) }
  function row:Right(m) -- what the list is sorted on, at the end of the row: the professions, that of the sort first, or the item level
    local prof = m and sortBy == "prof" and m.prof or {}
    for i, tile in ipairs(row.profs) do
      local p = prof[i - 2 + #prof]
      if sortDown and #prof == 2 then p = prof[3 - i] end
      tile:SetShown(p ~= nil)
      tile.prof = p and p[1]
      if p then tile.icon:SetTexture(profIcon(p[1])); tile:Color(0.42, 0.46, 0.55) end
    end
    local level = m and sortBy == "level" and m.average > 0 and m.average or nil
    row.level:SetText(level and string.format("%.1f", level) or "")
    row.text:SetWidth(LIST - ((prof[1] or level) and 56 or 26))
  end
  function row:Head(text) -- a line that says what the players under it have in common
    row.head:SetText(text or "")
    row.line:SetShown(text ~= nil)
    if not text then return end
    local from = 10 + math.ceil(row.head:GetStringWidth())
    row.line:SetPoint("TOPLEFT", row, "TOPLEFT", from, -13)
    row.line:SetWidth(math.max(1, LIST - 4 - from))
    row.class:SetShown(false)
    row.text:SetText("")
  end
  row:SetScript("OnEnter", function()
    local m = (lines[index + offset] or {}).m
    row.hover:SetShown(m ~= nil)
    if m and makers then if makers[m.name].hand then tip(row, "Unconfirmed") end
    elseif m and m.missing then tip(row, "No data") -- someone in the raid of whom nothing is known
    elseif m and sortBy == "prof" then skillsTip(row, m) end
  end)
  row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
  local function profAt() -- the profession whose icon the mouse is on
    local x = GetCursorPosition() / row:GetEffectiveScale() - row:GetLeft()
    local tile = row.profs[x >= LIST - 15 and 2 or x >= LIST - 32 and 1 or 0]
    return tile and tile.prof
  end
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(_, button)
    local line = lines[index + offset]
    if button == "RightButton" then -- on a profession: which rare crafts they have
      local prof = line and line.m and profAt()
      if prof then GG.showTicks(line.m.name, prof, 132 + index * ROW_HEIGHT) end
      return
    end
    if line and line.m then choose(line.m); ui.search:ClearFocus(); refresh() end
  end)
  ui.list[index] = row
end

local function chip(index)
  local button = CreateFrame("Button", nil, ui.stage)
  button:SetWidth(62)
  button:SetHeight(22)
  local hover = round(button, "BORDER", 0, 0, 0, 62, 22, 3, { 1, 1, 1 }, 0.08)
  hover:Hide()
  function button:Place(x, pvp) -- as wide as its word; returns where the next one goes
    button.text:SetWidth(200) -- or the game measures what fits in the width it has now
    local sign = pvp and 16 or 0
    local width = math.max(50, math.ceil(button.text:GetStringWidth()) + 16 + sign)
    button:SetPoint("TOPLEFT", ui.stage, "TOPLEFT", x, -149)
    button:Resize(width)
    hover:Resize(width)
    button.text:SetWidth(width - sign)
    button.text:SetPoint("TOPLEFT", button, "TOPLEFT", sign, -3)
    button.pvp:SetShown(pvp == true)
    button.worn:SetPoint("TOPLEFT", button, "TOPLEFT", width / 2 - 9, -18)
    return x + width + 2
  end
  button.worn = box(button, "ARTWORK", 22, -18, 18, 2, 0.31, 0.72, 0.5)
  button.pvp = glyph(button, "ARTWORK", "swords", 7, -5, 12)
  button.text = label(button, 11, 0, -3, 62, "CENTER")
  choice(button, 62, 22)
  button:SetScript("OnEnter", function()
    hover:Show()
    local v, b = button.view, button.build
    if not v and not b then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if b then
      GameTooltip:SetText(b[1], 1, 1, 1)
      GameTooltip:AddDoubleLine(b[3] and "PvP" or "Raid", table.concat(select(2, GG.readBuild(selected.class, b[4])), "/"), 0.75, 0.79, 0.86, 0.91, 0.69, 0.29)
      GameTooltip:Show()
      return
    end
    GameTooltip:SetText(v.name, 1, 1, 1)
    if not v.seen then GameTooltip:AddLine("Estimated", 0.91, 0.69, 0.29)
    else GameTooltip:AddLine(seenText(selected, v), 0.31, 0.82, 0.54) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
  button:SetScript("OnClick", function()
    if button.build then GG.chooseBuild(index); return end
    setIndex, swaps, pickSlot = index, {}, nil
    refreshGear()
  end)
  ui.chips[index] = button
end

local function buildHeader()
  local frame = ui.frame
  ui.guild = label(frame, 16, 24, -15, 400)
  local close = CreateFrame("Button", nil, frame)
  close:SetWidth(40)
  close:SetHeight(38)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -4)
  local fill = round(close, "ARTWORK", 0, 6, -6, 28, 26, 3, { 0.8, 0.22, 0.22 })
  fill:Hide()
  glyph(close, "OVERLAY", "close", 13, -12, 14)
  close:SetScript("OnEnter", function() fill:Show() end)
  close:SetScript("OnLeave", function() fill:Hide() end)
  close:SetScript("OnClick", function() frame:Hide() end)
  local options = CreateFrame("Button", "GuildyGearOptionsButton", frame)
  options:SetWidth(84)
  options:SetHeight(38)
  options:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -48, -4)
  local shade = round(options, "ARTWORK", 0, 2, -6, 80, 26, 3, { 1, 1, 1 }, 0.1)
  shade:Hide()
  glyph(options, "OVERLAY", "gear", 10, -12, 14)
  label(options, 13, 30, -11, 50):SetText("Options")
  options:SetScript("OnEnter", function() shade:Show() end)
  options:SetScript("OnLeave", function() shade:Hide() end)
  options:SetScript("OnClick", function() GG.toggleOptions() end)
end

-- In the header: the professions of the player, as the way to the page of what the guild can make. It opens at the first of theirs that is on it.
local function buildSkills()
  local button = CreateFrame("Button", "GuildyGearSkills", ui.stage)
  button:SetPoint("TOPLEFT", ui.stage, "TOPLEFT", 357, -105)
  button:SetHeight(24)
  local _, slab = sheet(button, "BACKGROUND", 0, 0, 0, 100, 24, 3, TONE.card)
  local hover = round(button, "BORDER", 0, 0, 0, 100, 24, 3, { 1, 1, 1 }, 0.1)
  hover:Hide()
  local word = label(button, 13, 9, -4, 100)
  word:SetText("Professions")
  local start = 9 + math.ceil(word:GetStringWidth()) + 12
  word:SetWidth(start - 9)
  local parts = {}
  for i = 1, 2 do
    local part = CreateFrame("Frame", nil, button)
    part:SetWidth(160)
    part:SetHeight(24)
    part.text = label(part, 12, 20, -4, 140)
    part.icon = iconTile(part, "ARTWORK", 0, -5, 14, 1)
    part.icon:Color(0.42, 0.46, 0.55)
    parts[i] = part
    parts[i].text:SetTextColor(hexColor(HUE.blue))
  end
  function button:Set(m) -- m: the player in the header, if any
    button.m = m and not m.missing and m or nil
    local x = start
    for i, part in ipairs(parts) do
      local p = button.m and m.prof[i]
      part:SetShown(p ~= nil)
      if p then
        part.icon.icon:SetTexture(profIcon(p[1]))
        part.text:SetText(p[1] .. " " .. p[2])
        part:SetPoint("TOPLEFT", button, "TOPLEFT", x, 0)
        x = x + 20 + math.ceil(part.text:GetStringWidth()) + 12
      end
    end
    x = x - 3
    button:SetWidth(x)
    slab:Resize(x, 24)
    hover:Resize(x, 24)
  end
  button:SetScript("OnEnter", function(self) hover:Show(); if self.m then skillsTip(self, self.m) end end)
  button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
  button:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if ui.search:GetText() ~= "" then ui.search:SetText("") end
    ui.search:ClearFocus()
    local first
    for _, p in ipairs(self.m and self.m.prof or {}) do if not first and GG.craftGroups(p[1]) then first = p[1] end end
    GG.toggleCrafts(true, first)
  end)
  button:Set()
  ui.skills = button
end

local function buildSearch()
  local search = CreateFrame("EditBox", "GuildyGearSearch", ui.frame)
  search:SetWidth(LIST - 62)
  search:SetHeight(24)
  search:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", 23, -58)
  setFont(search, 14)
  search:SetTextColor(unpack(INK))
  search:SetTextInsets(25, 4, 0, 0)
  glyph(search, "ARTWORK", "search", 7, -6, 12, 0.62, 0.65, 0.7)
  search:SetAutoFocus(false)
  local edge = round(search, "BACKGROUND", 0, -1, 1, LIST - 60, 26, 4, { 0.21, 0.23, 0.295 })
  round(search, "BORDER", 0, 0, 0, LIST - 62, 24, 3, TONE.hole)
  local hint = label(search, 13, 25, -4, LIST - 89)
  hint:SetTextColor(unpack(SOFT))
  hint:SetText("Search")
  local function showHint(focused)
    if focused or (search:GetText() or "") ~= "" then hint:Hide() else hint:Show() end
  end
  search:SetScript("OnTextChanged", function()
    if (search:GetText() or "") ~= "" then hint:Hide() end
    offset, finding, pickSlot = 0, true, nil
    applyFilter(search:GetText())
    refresh()
  end)
  search:SetScript("OnEditFocusGained", function() edge:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3])
    showHint(true)
    if not finding and ui.ready then finding, pickSlot = true, nil; refresh() end -- back to the items that were found
  end)
  search:SetScript("OnEditFocusLost", function() edge:SetVertexColor(0.21, 0.23, 0.295); showHint(false) end)
  search:SetScript("OnEscapePressed", function() search:ClearFocus() end)
  search:SetScript("OnEnterPressed", function() -- opens the first player in the list if the name matches
    search:ClearFocus()
    local text, first = string.lower(search:GetText() or ""), shown[1]
    if text ~= "" and first and not first.missing and string.find(string.lower(first.name), text, 1, true) then choose(first); refresh() end
  end)
  ui.search, ui.showHint = search, showHint
end

local function saveView()
  GuildyGearDB = GuildyGearDB or {}
  local db, all, raid = GuildyGearDB, { sortBy, sortDown }, otherSort
  if raidOnly then all, raid = raid, all end
  db.raidOnly, db.sortBy, db.sortDown, db.raidSortBy, db.raidSortDown = raidOnly, all[1], all[2], raid[1], raid[2]
end

-- The groove and the knob of a switch. button:Turn(on, colour) moves it.
local function toggle(button)
  local track = round(button, "BACKGROUND", 0, 0, -1, 30, 16, 3, TONE.hole)
  local knobs = {}
  for i, x in ipairs({ 2, 16 }) do
    knobs[i] = round(button, "BORDER", 0, x, -3, 12, 12, 2, { 0.85, 0.87, 0.9 })
  end
  function button:Turn(on, c)
    if on then track:SetVertexColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8) else track:SetVertexColor(TONE.hole[1], TONE.hole[2], TONE.hole[3]) end
    knobs[1]:SetShown(not on)
    knobs[2]:SetShown(on)
  end
end

local function buildSwitch() -- next to the search box: only who is in the raid
  local switch = CreateFrame("Button", "GuildyGearRaidSwitch", ui.frame)
  switch:SetWidth(56)
  switch:SetHeight(24)
  switch:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", LIST - 33, -58)
  round(switch, "BACKGROUND", -1, 0, 0, 56, 24, 3, TONE.hole)
  local hover = round(switch, "BORDER", 0, 0, 0, 56, 24, 3, { 1, 1, 1 }, 0.08)
  hover:Hide()
  switch.sign = glyph(switch, "ARTWORK", "users", 6, -5, 14)
  switch.text = label(switch, 13, 24, -4, 30)
  switch.text:SetText("Raid")
  choice(switch, 56, 24)
  switch:SetScript("OnEnter", function() hover:Show() end)
  switch:SetScript("OnLeave", function() hover:Hide() end)
  switch:SetScript("OnClick", function()
    raidOnly = not raidOnly
    sortBy, sortDown, otherSort = otherSort[1], otherSort[2], { sortBy, sortDown }
    saveView()
    offset = 0
    applyFilter(ui.search:GetText())
    refresh()
  end)
  ui.switch = switch
end

-- What the list is sorted on: a sunken bar with a word for each, as far as words fit (a class is its picture, as in the list).
-- The chosen one is raised, with an arrow under it that turns on a second click.
local function buildSorts()
  ui.sorts = {}
  round(ui.frame, "BACKGROUND", 0, 23, -90, LIST, 34, 4, TONE.hole)
  for i, sort in ipairs(SORTS) do
    local key = sort[1]
    local button = CreateFrame("Button", "GuildyGearSort" .. sort[2], ui.frame)
    button:SetWidth(26)
    button:SetHeight(30)
    local hover = round(button, "BORDER", 0, 0, 0, 26, 30, 3, { 1, 1, 1 }, 0.08)
    hover:Hide()
    local tile
    if sort[3] then
      button.text = label(button, 11, 0, -2, 26, "CENTER")
      button.text:SetText(sort[3])
    else
      tile = CreateFrame("Frame", nil, button)
      tile:SetWidth(15)
      tile:SetHeight(15)
      classTile(tile, "ARTWORK", 0, 0, 15, 1):Class(GG.className(select(2, UnitClass("player"))) or "Warrior")
      button.need = 15
    end
    button.up, button.down = glyph(button, "ARTWORK", "down", 9, -20, 8), glyph(button, "ARTWORK", "down", 9, -20, 8)
    local left, right, top, bottom = 1 / 8, 2 / 8, 2 / 4, 3 / 4 -- "down" in the picture
    button.up:SetTexCoord(left, right, bottom, top)
    choice(button, 26, 30)
    function button:Place(x, wide)
      button:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", x, -92)
      button:Resize(wide)
      hover:Resize(wide)
      if button.text then button.text:SetWidth(wide) end
      if tile then tile:SetPoint("TOPLEFT", button, "TOPLEFT", math.floor((wide - 15) / 2), -3) end
      for _, arrow in ipairs({ button.up, button.down }) do
        arrow:ClearAllPoints()
        arrow:SetPoint("TOPLEFT", button, "TOPLEFT", math.floor((wide - 8) / 2), -20)
      end
    end
    button:SetScript("OnEnter", function()
      hover:Show()
      if key == "prof" then guildSkillsTip(button) elseif sort[4] then tip(button, sort[4]) end
    end)
    button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
      local key = key == "rank" and raidOnly and "group" or key
      if sortBy == key then sortDown = not sortDown else sortBy, sortDown = key, false end
      saveView()
      offset = 0
      applyFilter(ui.search:GetText())
      refresh()
    end)
    ui.sorts[key] = button
  end
  function ui.placeSorts() -- each as wide as its word, and what is left of the bar shared out between them
    local need = 0
    for _, sort in ipairs(SORTS) do
      local button = ui.sorts[sort[1]]
      if button.text then
        button.text:SetWidth(200) -- or the game measures what fits in the width it has now
        button.need = math.ceil(button.text:GetStringWidth())
      end
      need = need + button.need
    end
    local air, x = (LIST - 4 - need) / #SORTS, 25
    for _, sort in ipairs(SORTS) do
      local button = ui.sorts[sort[1]]
      local to = x + button.need + air
      button:Place(math.floor(x + 0.5), math.floor(to + 0.5) - math.floor(x + 0.5))
      x = to
    end
  end
  ui.placeSorts()
end

local function buildColumns()
  ui.sheets = {} -- a column of icons on each side of the stats, which Stats.lua makes, with the enchants to the right of it all
  local function under(x, y, width, height)
    local _, all = sheet(ui.stage, "BACKGROUND", 0, x, y, width, height, 4, TONE.sheet)
    ui.sheets[#ui.sheets + 1] = all
  end
  for i, x in ipairs({ 262, 570 }) do
    under(x, -TOP, 60, TALL)
    for n, slot in ipairs(i == 1 and LEFT or RIGHT) do
      gearIcon(slot, x + 8, -TOP - 8 - (n - 1) * STEP, 44)
      ui.gear[slot].column, ui.gear[slot].right = true, i == 2
      ui.gear[slot]:SetFrameLevel(ui.stage:GetFrameLevel() + 14) -- above the panel of Stats.lua, which reaches under it
    end
  end
  for i, slot in ipairs(WEAPONS) do -- on their own strip under the stats, in line with the last icons on the sides
    gearIcon(slot, 424 + (i - 2) * STEP, -TOP - TALL + 52, 44)
    ui.gear[slot]:SetFrameLevel(ui.stage:GetFrameLevel() + 14)
  end
end

-- What the other pages use of this file, next to what build() adds.
local KIT = { profIcon = profIcon, owned = owned, box = box, round = round, sheet = sheet, plate = plate, setFont = setFont, vivid = vivid, ink = INK, soft = SOFT, off = OFF, hue = HUE, light = LIGHT, tone = TONE, accent = ACCENT,
  iconTile = iconTile, classTile = classTile, glyph = glyph, rule = rule, choice = choice, toggle = toggle, scrollbar = scrollbar, onWheel = onWheel, label = label, color = color, hexColor = hexColor,
  views = views, nameSets = nameSets, wearer = wearer, choices = sortedChoices, class = CLASS, quality = QUALITY, names = SLOTS }

local function build()
  local frame = CreateFrame("Frame", "GuildyGearFrame", UIParent)
  ui.frame, ui.list, ui.gear, ui.chips = frame, {}, {}, {}
  if GuildyGearDB then
    raidOnly = GuildyGearDB.raidOnly and true or false
    sortBy, sortDown = GuildyGearDB.sortBy or "rank", GuildyGearDB.sortDown and true or false
    otherSort = { GuildyGearDB.raidSortBy or "group", GuildyGearDB.raidSortDown and true or false }
    if raidOnly then sortBy, sortDown, otherSort = otherSort[1], otherSort[2], { sortBy, sortDown } end
  end
  frame:SetWidth(WIDE)
  frame:SetHeight(HIGH)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  frame:SetFrameStrata("HIGH")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function() frame:StartMoving() end)
  frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
  ui.zoom = fitting(GuildyGearDB and GuildyGearDB.zoom or 1)
  frame:SetScale(ui.zoom)
  onWheel(frame)
  frame:Hide()
  table.insert(UISpecialFrames, "GuildyGearFrame")

  sheet(frame, "BACKGROUND", -8, 0, 0, WIDE, HIGH, 4, TONE.ground, true)
  sheet(frame, "BACKGROUND", -4, 14, -48, LIST + 18, 537, 4, TONE.sheet)
  -- The top left part of a talent tree's picture (300 wide in two files), faint on the ground.
  local left, right = box(frame, "BACKGROUND", LIST + 36, -44, 544, 548, 1, 1, 1, 0.22, -5), box(frame, "BACKGROUND", LIST + 580, -44, 94, 548, 1, 1, 1, 0.22, -5)
  left:SetTexCoord(0, 1, 0, 0.92)
  right:SetTexCoord(0, 0.6875, 0, 0.92)
  ui.art = { TopLeft = left, TopRight = right }
  ui.stage = CreateFrame("Frame", nil, frame)
  ui.stage:SetPoint("TOPLEFT", frame, "TOPLEFT", LIST - 222, 0) -- everything to the right of the list is laid out on this
  ui.stage:SetWidth(900)
  ui.stage:SetHeight(HIGH)
  ui.head = sheet(ui.stage, "BACKGROUND", 0, 262, -48, 624, 90, 4, TONE.sheet)
  ui.groove = round(ui.stage, "BACKGROUND", 0, 262, -146, 100, 28, 4, TONE.hole)
  buildHeader()
  buildSearch()
  buildSwitch()
  buildSorts()

  ui.wheel = CreateFrame("Frame", nil, frame)
  ui.wheel:SetPoint("TOPLEFT", frame, "TOPLEFT", 23, -132)
  ui.wheel:SetWidth(LIST)
  ui.wheel:SetHeight(ROWS * ROW_HEIGHT)
  onWheel(ui.wheel, function(delta)
    offset = offset - 3 * delta
    refreshList()
  end)
  ui.bar = scrollbar(ui.wheel, LIST, 0, function(first) offset = first; refreshList() end)
  ui.empty = label(ui.wheel, 13, 0, -8, LIST)
  ui.empty:SetTextColor(unpack(SOFT))
  for i = 1, ROWS do listRow(i) end
  ui.count = label(frame, 11, 23, -563, LIST)
  ui.count:SetTextColor(unpack(SOFT))

  ui.portrait = iconTile(ui.stage, "ARTWORK", 271, -57, 72, 2)
  ui.icon = ui.portrait.icon
  ui.title = label(ui.stage, 22, 358, -55, 380)
  ui.sub = label(ui.stage, 12, 358, -82, 330)
  ui.build = label(ui.stage, 12, 358, -82, 330) -- after the line above it
  ui.average = label(ui.stage, 28, 750, -55, 120, "RIGHT")
  ui.averageLabel = label(ui.stage, 11, 640, -92, 230, "RIGHT")
  ui.averageLabel:SetTextColor(unpack(SOFT))
  ui.source = label(ui.stage, 11, 640, -114, 230, "RIGHT")
  ui.source:SetTextColor(unpack(SOFT))
  ui.accuracy = CreateFrame("Frame", "GuildyGearAccuracy", ui.stage) -- over the number: when the set was seen and what is estimated
  ui.accuracy:SetPoint("TOPRIGHT", ui.stage, "TOPLEFT", 872, -112)
  ui.accuracy:SetWidth(100)
  ui.accuracy:SetHeight(18)
  ui.accuracy:EnableMouse(true)
  ui.accuracy:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Accuracy " .. color(self.hex, self.part .. "%"), 1, 1, 1)
    if self.worn then GameTooltip:AddLine(self.worn, unpack(SOFT)) end
    for _, text in ipairs(self.why) do GameTooltip:AddLine(text, hexColor(HUE.amber)) end
    GameTooltip:Show()
  end)
  ui.accuracy:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ui.accuracy:Hide()
  buildSkills()
  for i = 1, CHIPS do chip(i) end
  buildColumns()
  ui.updated = label(frame, 11, LIST + 202, -17, 300, "RIGHT")
  ui.updated:SetTextColor(unpack(SOFT))
  ui.percent = label(frame, 11, LIST + 202, -17, 300, "RIGHT") -- in its place while the size changes
  ui.percent:Hide()
  buildPicker()
  ui.ready = true
  local covers = {}
  GG.kit = { frame = frame, stage = ui.stage, edge = LIST + 32, -- edge: where the pages to the right of the list start
    cover = function(name, on) covers[name] = on or nil; ui.stage:SetShown(next(covers) == nil) end,
    only = function(list) -- of the players only these, or everyone again
      local before = makers
      makers = list and {} or nil
      for _, w in ipairs(list or {}) do makers[w.name] = w end
      if not before and not makers then return end
      if makers and not before then ui.listAt = offset end
      offset = makers and 0 or ui.listAt or 0
      applyFilter(ui.search:GetText())
      refreshList()
    end,
    redraw = function() pickSlot = nil; refreshGear() end, refresh = function() applyFilter(ui.search:GetText()); refresh() end,
    slots = ui.gear,
    lightSlots = function(ids) -- the slots of these items light up
      for i = 1, 19 do
        local row = ui.gear[i]
        row.lit:SetVertexColor(1, 1, 1, ids and row.item and ids[row.item] and 0.3 or i == pickSlot and 0.25 or 0)
      end
    end,
    swap = function(slot, g)
      local all = views(selected)
      swap(selected, all[setIndex] or all[1], slot, g)
      pickSlot = nil
      refreshGear()
    end,
    showGear = function(on) -- the cards make way for the other pages
      for _, all in ipairs(ui.sheets) do all:SetShown(on) end
      if not on then for i = 1, 19 do ui.gear[i]:Hide() end end
    end,
    open = function(m, index) choose(m); setIndex = index or 1; ui.search:ClearFocus(); refresh() end }
  for name, part in pairs(KIT) do GG.kit[name] = part end
  GG.buildHelpButton(frame)
end

-- What the explainer says about the header, the list, the sets, the slots and the list of other pieces.
local SORT_WORDS = { rank = "By guild rank", name = "By name", class = "By class", prof = "By profession", level = "By item level" }
table.insert(GG.explain, function(add)
  add(GuildyGearOptionsButton, "Sharing and scanner")
  if GG.db() and GG.db().armory.stamp > 0 then add(ui.updated, "Newest armory scan", nil, "RIGHT") end
  add(ui.search, "Player or item")
  add(ui.switch, "Your raid only")
  for key, button in pairs(ui.sorts) do add(button, key == "rank" and raidOnly and "By raid group" or SORT_WORDS[key]) end
  for i, row in ipairs(ui.list) do
    local line = lines[i + offset]
    if line and line.m then
      add(row, line.m.missing and "No data yet" or "Open player")
      for i, tile in ipairs(row.profs) do
        if sortBy == "prof" and tile.prof and GG.craftGroups(tile.prof) then add(row, "Set rare crafts", nil, { LIST - 47 + 16 * i, 3, 16, 16 }) end
      end
      if sortBy == "level" and row.level:GetText() ~= "" then add(row.level, "Average item level", nil, "RIGHT") end
    end
  end
  add(ui.count, raidOnly and "Players in raid" or "Players shown", nil, "LEFT")
  add(ui.skills, "Rare recipes")
  if not selected or selected.missing then return end
  add(ui.build, GG.readTalents(selected.class, selected.talents and selected.talents.text) and "Actual talents" or "Estimated spec",
    GG.readTalents(selected.class, selected.talents and selected.talents.text) and "actual" or "guess", "LEFT")
  add(ui.average, "Average item level", nil, "RIGHT")
  if string.find(ui.averageLabel:GetText() or "", "FR", 1, true) then
    ui.level = ui.level or label(ui.stage, 11, 0, 0, 100) -- to measure the word after it
    ui.level:SetText("   iLvl")
    ui.level:Hide()
    local wide, word = ui.averageLabel:GetStringWidth(), ui.level:GetStringWidth()
    add(ui.averageLabel, "Fire resist gear", nil, { 230 - wide, 0, wide - word, 16 })
  end
  if ui.accuracy:IsShown() then add(ui.accuracy, "Drops without updates") else add(ui.source, "You swapped items", nil, "RIGHT") end
  for _, chip in ipairs(ui.chips) do
    if chip.build then add(chip, "Popular build", "guess")
    elseif chip.view then add(chip, chip.view.seen and "Actual set" or "Estimated set", chip.view.seen and "actual" or "guess") end
  end
  for i = 1, 19 do
    local row = ui.gear[i]
    add(row, row.choices and "Item swap" or row.item and "No other items" or "Nothing known")
    if row.badge.list[1]:IsShown() then add(row, "Item level", nil, { 23, 28, 21, 16 }) end
    if row.enchanted.list[1]:IsShown() then add(row, "Enchanted", nil, { 31, 0, 13, 13 }) end
    if row.item and GG.wanted(row.item) then add(row, "On your wishlist", nil, { 0, 28, 16, 16 }) end
    if row.state then add(row, row.state[1] == "Swapped" and "Swapped item" or "Estimated item", row.state[1] ~= "Swapped" and "guess" or nil, { 0, 0, 13, 13 }) end
  end
  local picker = ui.picker
  if not picker:IsVisible() then return end
  add.over(picker)
  add(picker.count, "Known items", nil, "RIGHT")
  for _, row in ipairs(picker.rows) do
    add(row, row.fold and "Wrong spec, outdated" or row.undo and "Undo swap" or "Swap it in")
    if row.gear and row.level:GetText() ~= "" then add(row.level, "Item level", nil, "RIGHT") end
    if string.find(row.note:GetText() or "", "%d/%d") then add(row.note, "Set pieces", nil, "RIGHT") end
  end
end)

-- Keep the raid list current while the window is open.
local roster = CreateFrame("Frame")
roster:RegisterEvent("GROUP_ROSTER_UPDATE")
roster:SetScript("OnEvent", function()
  if not ui.ready or not raidOnly or not ui.frame:IsShown() then return end
  applyFilter(ui.search:GetText())
  refresh()
end)

local open
open = function(text)
  if string.lower(text or "") == "options" and GG.toggleOptions then
    if not (ui.ready and ui.frame:IsShown()) then open("") end
    GG.toggleOptions(true)
    return
  end
  if not ui.ready then build() end
  text = text or ""
  local target = UnitIsPlayer("target") and GG.member(UnitName("target"))
  if text == "" and target and not (ui.frame:IsShown() and selected == target) then text = target.name end
  if text == "" and ui.frame:IsShown() then ui.frame:Hide(); return end
  for _, m in ipairs(GG.members()) do
    if string.lower(m.name) == string.lower(text) then choose(m); text = "" end
  end
  ui.guild:SetText("GuildyGear-K5 " .. color(HUE.soft, GG.VERSION) .. "   " .. color(HUE.soft, GG.guildName()))
  ui.frame:Show()
  ui.search:SetText(text)
  ui.showHint(false)
  offset = 0
  applyFilter(text)
  refresh()
end

-- full: other data; otherwise only the status text changed.
function GG.changed(full)
  if not ui.ready or not ui.frame:IsShown() then return end
  if not full then refreshStatus(); return end
  if selected and not selected.missing then -- the same player and set as before, from the new data
    nameSets(selected)
    local before, m = views(selected)[setIndex], GG.member(selected.name)
    if m and m ~= selected then
      nameSets(m)
      selected, setIndex = m, 1
      for i, view in ipairs(views(m)) do if before and view.name == before.name then setIndex = i end end
    elseif not m then selected, setIndex = nil, 1 end
  end
  applyFilter(ui.search:GetText())
  refresh()
end
function GG.itemsLoaded() GG.changed(true); GG.drawCrafts() end

SLASH_GUILDYGEAR1 = "/gg"
SLASH_GUILDYGEAR2 = "/guildygear"
SlashCmdList["GUILDYGEAR"] = open

-- Professions on the tooltip of guild members you hover over.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
watcher:SetScript("OnEvent", function()
  if not UnitIsPlayer("mouseover") then return end
  local m = GG.member(UnitName("mouseover"))
  if not m or not m.prof[1] then return end
  GameTooltip:AddLine(professions(m), 0.6, 0.8, 1)
  GameTooltip:Show()
end)
