setfenv(1, GuildyGear.env) local L = {} -- The GuildyGear window: the list of players on the left, the gear and sets of the selected one on the right.
L._, L.GG = "GuildyGear-K5", GuildyGear
L.GG.explain = {} -- what the explainer says about each part of the window, see Help.lua

L.SLOTS = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist",
  "Hands", "Ring", "Ring", "Trinket", "Trinket", "Back", "Mainhand", "Offhand", "Ranged", "Tabard" }
-- Class and item colours: the game's own, a little softer, and lighter where those are hard to read on dark.
L.QUALITY = { [0] = "919aab", "d2d7e0", "4bcf3a", "5a9fe0", "b985e0", "e0913c", "d6c281" }
L.CLASS = { Druid = "e88a3a", Hunter = "abd473", Mage = "66bfe0", Paladin = "e592b6", Priest = "d2d7e0",
  Rogue = "e3d75f", Shaman = "609fe0", Warlock = "ab9ddb", Warrior = "d0a67c" }
-- The names of the empty slots' pictures in the game.
L.EMPTY = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Finger", "Finger", "Trinket", "Trinket", "Chest", "MainHand", "SecondaryHand", "Ranged", "Tabard" }
L.LEFT, L.RIGHT, L.WEAPONS = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
L.ROWS, L.ROW_HEIGHT, L.CHIPS, L.CHOICES = 20, 21, 7, 11
-- The window, and in it the columns of icons: where they start, how high they are, and from one icon to the next.
L.LIST = 148 -- how wide the list of players is: a class and a name, and on top five sorts side by side
L.WIDE, L.HIGH, L.TOP, L.TALL, L.STEP = 678 + L.LIST, 600, 182, 403, 49
-- { key, name of its button, its word in the bar (none: the picture of a class), what the mouse-over says where the word isn't the whole of it }
L.SORTS = { { "rank", "Rank", "Rank" }, { "name", "Name", "A-Z", "Name" }, { "class", "Class", nil, "Class" }, { "prof", "Prof", "Prof", "Profession" },
  { "level", "Level", "iLvl", "Item level" } }
L.FONT, L.GAME_FONT, L.FLAT = "Interface\\AddOns\\GuildyGear-K5\\Media\\Text.ttf", "Fonts\\ARIALN.TTF", "Interface\\Buttons\\WHITE8X8"
L.ACCENT = { 0.25, 0.62, 1 } -- follows the class of the selected player, see theme()

-- What the sets are called per class: { role for the Stats page, talent tree whose picture is the backdrop, icon }.
L.SPECS = {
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
L.ANY = { ["Fire res"] = { "fire", nil, "Spell_Fire_FireArmor" }, PvP = { nil, nil, "INV_BannerPVP_01" } } -- with the usual spec's backdrop

L.TITLES = { ["Fire res"] = "Resist", ["Main tank"] = "Tank", ["As worn"] = "Worn" } -- on screen; the names themselves are in saved and shared data
function L.titleOf(name) return L.TITLES[name] or name end

-- Where each class is in the game's picture of all class icons.
L.CLASS_ICON = { Warrior = { 0, 0 }, Mage = { 0.25, 0 }, Rogue = { 0.496, 0 }, Druid = { 0.742, 0 }, Hunter = { 0, 0.25 }, Shaman = { 0.25, 0.25 }, Priest = { 0.496, 0.25 },
  Warlock = { 0.742, 0.25 }, Paladin = { 0, 0.5 } }

-- How light each level is, from low to high.
-- The game's own Contrast setting makes dark darker and light lighter, so the darkest isn't black here and the lightest isn't white.
L.TONE = { hole = { 0.088, 0.1, 0.132 }, ground = { 0.095, 0.107, 0.14 }, sheet = { 0.145, 0.16, 0.203 }, card = { 0.2, 0.22, 0.272 } }

-- Text is small, so it is semibold and light, but not white: that glares on dark.
-- SOFT is for what goes with something else, OFF for what is switched off or doesn't fit. Colours in a text: HUE.
L.LIGHT = 0.85 -- of the item pictures
L.INK, L.SOFT, L.OFF = { 0.83, 0.85, 0.885 }, { 0.68, 0.72, 0.79 }, { 0.5, 0.54, 0.62 }
L.HUE = { soft = "adb8c9", off = "808a9e", blue = "6badde", amber = "dcab45", green = "62cc91", fire = "de9355", red = "de7d70", gold = "ffd640" }

L.shown, L.lines, L.offset, L.selected = {}, {}, 0, nil -- the players in the list, and its lines: { m = player } or { head = "Rank 5" }
L.raidOnly = false
L.sortBy, L.sortDown = "rank", false
L.otherSort = { "group", false } -- the sort of the raid list while everyone is shown, and the other way around
L.setIndex = 1 -- which of the selected player's views is shown, see views()
L.swaps = {} -- slot -> gear entry put there by clicking, false for an emptied slot
L.pickSlot, L.pickOffset, L.unfolded = nil, 0, false -- the slot the list of other pieces is open for, and whether it shows those that make no sense too
L.finding, L.people = false, {} -- true while the search box is in use for items; everyone who can be in the list
L.ui = {} -- the window and its parts, filled by build()

function L.color(hex, text) return "|cff" .. (hex or "ffffff") .. text .. "|r" end
L.itemInfo, L.itemIcon, L.itemLink = L.GG.item, L.GG.itemIcon, L.GG.itemLink

L.PROF_ICON = { Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving", Engineering = "Trade_Engineering",
  Herbalism = "Trade_Herbalism", Leatherworking = "INV_Misc_ArmorKit_17", Mining = "Trade_Mining", Skinning = "INV_Misc_Pelt_Wolf_01", Tailoring = "Trade_Tailoring",
  Cooking = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice", Fishing = "Trade_Fishing" }
function L.profIcon(name) return "Interface\\Icons\\" .. L.PROF_ICON[name] end

function L.professions(m)
  local out = {}
  for _, p in ipairs(m.prof) do out[_len(out) + 1] = p[1] .. " " .. p[2] end
  return out[1] and table.concat(out, ", ") or ""
end

-- What can be shown for a player: the known sets, then the gear exactly as the armory last had it.
function L.views(m)
  local out = {}
  for _, s in ipairs(m.sets or {}) do out[_len(out) + 1] = s end
  if not (out[1] and out[1].worn) then -- the first set can be exactly that already
    out[_len(out) + 1] = { name = "As worn", seen = m.readAt, gear = m.gear, armory = true }
  end
  return out
end

function L.averageLevel(gear)
  local sum, n = 0, 0
  for slot, g in pairs(gear) do
    local level = L.itemInfo(g[1])[3]
    if slot ~= 4 and slot ~= 19 and level > 0 then sum = sum + level; n = n + 1 end
  end
  return n > 0 and sum / n or 0
end

-- Gear that was seen in the game has no name yet: it gets the spec it fits best.
function L.nameSets(m)
  for i, set in ipairs(m.sets or {}) do
    if set.unnamed then
      local name = L.GG.inferSpec and L.GG.inferSpec(m, set.gear)
      set.name = name or "Worn " .. L.GG.day(set.seen)
      if name then
        set.unnamed = nil
        for j = _len(m.sets), 1, -1 do
          local other = m.sets[j]
          if j ~= i and other.name == name then
            if other.seen then set.name = name .. " 2" else table.remove(m.sets, j) end -- a guess gives way
          end
        end
        return L.nameSets(m) -- the list may have become shorter
      end
    end
  end
end

-- The spec of a view: role, talent tree and icon. Sets that aren't a spec take the tree of the player's first set that is.
function L.specOf(m, view)
  local own = L.SPECS[m.class] or {}
  local function find(name) return own[name] or own[(string.gsub(name or "", " 2$", ""))] end
  local spec, usual = find(view.name) or L.ANY[view.name] or {}, nil
  for _, v in ipairs(L.views(m)) do usual = usual or find(v.name) end
  return spec[1], spec[2] or (usual and usual[2]), spec[3] or (usual and usual[3])
end

function L.twoHanded(g) return g and L.GG.twoHanded(g[1]) end

-- The gear of a view with the swapped pieces in it.
function L.withSwaps(view)
  local gear = {}
  for slot, g in pairs(view.gear) do gear[slot] = g end
  for slot, g in pairs(L.swaps) do if g then gear[slot] = g else gear[slot] = nil end end
  return gear
end

L.PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- Every piece the player could put in a slot instead: from their known sets and from the other items they own.
function L.choices(m, slot, gear)
  local out, have = {}, {}
  local now, other = gear[slot], gear[L.PAIR[slot] or (slot == 16 and 17) or (slot == 17 and 16) or 0]
  if now then have[now[1]] = true end
  if other then have[other[1]] = true end -- already worn in the other hand or finger
  local function add(g)
    if g and not have[g[1]] then have[g[1]] = true; out[_len(out) + 1] = g end
  end
  for _, view in ipairs(L.views(m)) do
    add(view.gear[slot])
    if L.PAIR[slot] then add(view.gear[L.PAIR[slot]]) end
  end
  for _, g in ipairs(m.spares[slot] or m.spares[L.PAIR[slot] or 0] or {}) do add(g) end
  return out
end

-- Who the pieces are judged for: the spec of the set on screen, or for PvP, resistance and "as worn" the player's usual one.
L.USUAL = { Warrior = "Fury", Paladin = "Holy", Druid = "Restoration", Shaman = "Restoration", Priest = "Holy", Mage = "Frost", Rogue = "Combat", Hunter = "Marksmanship", Warlock = "SM/Ruin" }
function L.wearer(m, view)
  local own, fire = L.SPECS[m.class] or {}, view.name == "Fire res"
  local name = string.gsub(view.name or "", " 2$", "")
  if not own[name] then
    local usual
    for _, v in ipairs(L.views(m)) do
      local other = string.gsub(v.name or "", " 2$", "")
      if own[other] and not (fire and m.class == "Warrior" and own[other][1] ~= "tank") then usual = usual or other end -- warriors tank in it
    end
    usual = usual or fire and m.class == "Warrior" and "Protection" or L.GG.inferSpec and L.GG.inferSpec(m, view.gear)
    name = own[usual or ""] and usual or L.USUAL[m.class]
  end
  local role = own[name] and own[name][1] or "dps"
  if m.class == "Druid" then role = role == "tank" and "bear" or role == "dps" and "cat" or role
  elseif m.class == "Hunter" then role = "ranged" end
  return { class = m.class, role = role, spec = name, fire = fire, pvp = view.name == "PvP" }
end

-- The pieces for a slot, what makes sense in this set first, and per piece the word for why it doesn't.
function L.sortedChoices(m, view, slot, gear)
  return L.GG.sortFit(L.wearer(m, view), slot, L.choices(m, slot, gear), gear[slot])
end

-- Puts a piece in a slot. A two-handed weapon empties the off hand, and an off hand needs a one-handed weapon.
function L.swap(m, view, slot, g)
  L.swaps[slot] = g
  local gear = L.withSwaps(view)
  if slot == 16 and L.twoHanded(g) then L.swaps[17] = false
  elseif slot == 16 and L.swaps[17] == false then L.swaps[17] = nil -- a one-handed weapon again
  elseif slot == 17 and L.twoHanded(gear[16]) then
    L.swaps[16] = false
    gear[16] = nil
    for _, c in ipairs((L.sortedChoices(m, view, 16, gear))) do
      if not L.twoHanded(c) then L.swaps[16] = c; break end
    end
  end
end

-- The weapons a player owns (for a hunter those that shoot): what is worn, then what else would do in this set, best first,
-- as { gear, slot, kind, worn }. Those who cast also hold books and wands.
L.HANDS = { INVTYPE_WEAPONMAINHAND = "Main", INVTYPE_WEAPONOFFHAND = "Off", INVTYPE_2HWEAPON = "2H", INVTYPE_HOLDABLE = "Off", INVTYPE_SHIELD = "Shield", INVTYPE_RANGEDRIGHT = "Wand" }
function L.ownedWeapons(m, view, gear)
  local who = L.wearer(m, view)
  local out, at, from, to, casts = {}, {}, who.role == "ranged" and 18 or 16, 17, who.role == "caster" or who.role == "heal"
  if who.role == "ranged" or casts then to = 18 end
  local function counts(item) return item[5] == 2 or casts and (item[4] == "INVTYPE_HOLDABLE" or item[4] == "INVTYPE_SHIELD") end
  local function kind(g)
    local item = L.itemInfo(g[1])
    return (casts or item[4] ~= "INVTYPE_RANGEDRIGHT") and L.HANDS[item[4] or ""] or nil
  end
  for slot = from, to do
    local list, why = L.sortedChoices(m, view, slot, gear)
    for _, g in ipairs(list) do
      local item = L.itemInfo(g[1])
      if not why[g] and not at[g[1]] and (counts(item) or item.loading) then
        at[g[1]] = (L.GG.fit(who, casts and slot or from, g)) -- as if it were in the main hand, to compare them all
        out[_len(out) + 1] = { gear = g, slot = slot, kind = kind(g) }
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
    if g and counts(L.itemInfo(g[1])) then table.insert(out, 1, { gear = g, slot = slot, kind = kind(g), worn = true }) end
  end
  return out
end

-- The ids of everything a player was seen wearing, owns or looted.
function L.owned(m)
  if m.owned then return m.owned end
  local ids = {}
  for _, view in ipairs(L.views(m)) do for _, g in pairs(view.gear) do ids[g[1]] = true end end
  for _, list in pairs(m.spares) do for _, g in ipairs(list) do ids[g[1]] = true end end
  for _, id in ipairs(m.looted) do ids[id] = true end
  m.owned = ids
  return ids
end

L.GG.owned, L.GG.classColors = L.owned, L.CLASS -- for Find.lua and Wishlist.lua, also before the window was ever open

-- Everything about a member the search box looks at: a text, and the ids of all their items.
function L.searchable(m)
  if m.search then return m.search, m.ids end
  local t, ids = { m.name, m.rank or "", m.class, L.professions(m) }, {}
  for _, view in ipairs(L.views(m)) do
    t[_len(t) + 1] = view.name or ""
    for _, g in pairs(view.gear) do if g[2] ~= "" then t[_len(t) + 1] = g[2] end end
  end
  for id in pairs(L.owned(m)) do ids[id] = true end
  for _, w in ipairs(L.GG.wishesOf(m.name)) do ids[w.id] = true end
  t[_len(t) + 1] = L.GG.craftWords(m.name)
  m.search, m.ids = string.lower(table.concat(t, "\n")), ids
  return m.search, m.ids
end

-- Everyone in the current raid (or party), as { name, class, raid group }. Empty when you are alone.
function L.groupMembers()
  local out = {}
  local function add(name, class, group)
    if name then out[_len(out) + 1] = { L.GG.short(name), L.GG.className(class) or "", group or 1 } end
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

L.makers = nil -- while a recipe is open: name -> who can make it, and only they are in the list
function L.applyFilter(text)
  text = string.lower(text or "")
  local source, inGroup = L.GG.members(), nil
  if L.raidOnly then
    source, inGroup = {}, {}
    for i, g in ipairs(L.groupMembers()) do
      -- Raid members nobody has seen the gear of still show, greyed out.
      local m = L.GG.member(g[1]) or { name = g[1], class = g[2], missing = true, search = string.lower(g[1] .. "\n" .. g[2]), ids = {},
        rankNumber = 99, prof = {}, second = {}, profKey = "", profKey2 = "", average = 0 }
      inGroup[m] = { g[3], i }
      source[_len(source) + 1] = m
    end
  end
  L.people = source
  if L.makers then
    source = {}
    for name, w in pairs(L.makers) do
      local m = w.m or { name = name, class = w.class and string.gsub(string.lower(w.class), "^%l", string.upper) or nil, missing = true, search = string.lower(name), ids = {}, rank = "", rankNumber = 99, prof = {}, second = {}, profKey = "", profKey2 = "", average = 0 }
      if not inGroup or inGroup[m] then source[_len(source) + 1] = m end
    end
  end
  L.shown = {}
  local named, matches = {}, {} -- named: whose name has the text in it; they come before the people with a matching item or profession
  local function itemMatches(id)
    if matches[id] == nil then
      local item = L.itemInfo(id)
      matches[id] = not item.loading and string.find(string.lower(item[1]), text, 1, true) ~= nil
    end
    return matches[id]
  end
  for _, m in ipairs(source) do
    local words, ids = L.searchable(m)
    local hit = text == "" or string.find(words, text, 1, true)
    if not hit then for id in pairs(ids) do if itemMatches(id) then hit = true; break end end end
    if hit then
      L.shown[_len(L.shown) + 1] = m
      named[m] = text ~= "" and string.find(string.lower(m.name), text, 1, true) and true or false
    end
    if not m.missing then m.average = L.averageLevel(L.views(m)[1].gear) end
  end
  table.sort(L.shown, function(a, b)
    if named[a] ~= named[b] then return named[a] end
    if L.makers and L.makers[a.name].online ~= L.makers[b.name].online then return L.makers[a.name].online end
    local x, y
    if L.sortBy == "name" then x, y = a.name, b.name
    elseif L.sortBy == "class" then x, y = a.class, b.class
    elseif L.sortBy == "prof" then -- a second click sorts on the other profession
      if L.sortDown then x, y = a.profKey2, b.profKey2 else x, y = a.profKey, b.profKey end
      if (x == "" or y == "") and x ~= y then return y == "" end -- no professions: always last
    elseif L.sortBy == "level" then x, y = b.average, a.average
    elseif inGroup then
      x, y = inGroup[a][1], inGroup[b][1]
      if x == y then return inGroup[a][2] < inGroup[b][2] end -- as they stand in the raid
    else x, y = a.rankNumber, b.rankNumber end
    if x == y then return a.name < b.name end
    if L.sortDown and L.sortBy ~= "prof" then return x > y end
    return x < y
  end)
  -- What a group of players has in common is said once, above them. A row itself is only the class and the name.
  L.lines = {}
  local last
  for _, m in ipairs(L.shown) do
    m.group = inGroup and inGroup[m][1]
    local head = text == "" and (L.sortBy == "rank" and m.rank or L.sortBy == "class" and m.class or L.sortBy == "group" and "Group " .. m.group) or nil
    if L.makers then head = L.makers[m.name].online and "Online" or "Offline" end
    if head and head ~= last then L.lines[_len(L.lines) + 1] = { head = head } end
    last = head
    L.lines[_len(L.lines) + 1] = { m = m }
  end
end

-- A colour as text on a dark card: as strong as it gets, with only as much white as it takes to read it.
function L.vivid(r, g, b)
  local top = math.max(r, g, b, 0.01)
  r, g, b = r / top * 0.88, g / top * 0.88, b / top * 0.88
  while 0.2126 * r ^ 2.2 + 0.7152 * g ^ 2.2 + 0.0722 * b ^ 2.2 < 0.4 do r, g, b = r + (0.9 - r) * 0.06, g + (0.9 - g) * 0.06, b + (0.9 - b) * 0.06 end
  return r, g, b
end

function L.hexColor(hex)
  return tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255, tonumber(string.sub(hex, 5, 6), 16) / 255
end

-- Colours the window for a player's class. ACCENT stays the same table, because Stats.lua reads it too.
function L.theme(m)
  local r, g, b = 0.25, 0.62, 1
  if m and L.CLASS[m.class or ""] then r, g, b = L.hexColor(L.CLASS[m.class]) end
  if m and m.class == "Shaman" then r, g, b = 0.16, 0.52, 1 -- the class blue is too dark to read
  elseif m and m.class == "Priest" then r, g, b = 0.6, 0.63, 0.71 end -- light text has to stand out
  L.ACCENT[1], L.ACCENT[2], L.ACCENT[3] = r, g, b
  local base, part = L.TONE.sheet, m and 0.09 or 0
  L.ui.head:SetVertexColor(base[1] + r * part, base[2] + g * part, base[3] + b * part)
  L.ui.portrait:Color(r, g, b, 0)
  for i = 1, L.ROWS do L.ui.list[i].surface:SetVertexColor(r * 0.34 + 0.1, g * 0.34 + 0.1, b * 0.34 + 0.1, 1) end
end

-- The talent tree picture behind the gear and the icon next to the name.
function L.showSpec(tree, icon)
  for side, texture in pairs(L.ui.art) do
    texture:SetShown(tree ~= nil)
    if tree then texture:SetTexture("Interface\\TalentFrame\\" .. tree .. "-" .. side) end
  end
  if icon then L.ui.icon:SetTexture("Interface\\Icons\\" .. icon) end
  L.ui.portrait:SetShown(icon ~= nil)
end

function L.refreshList()
  local total = _len(L.lines)
  if L.offset > total - L.ROWS then L.offset = total - L.ROWS end
  if L.offset < 0 then L.offset = 0 end
  for i = 1, L.ROWS do
    local row, line = L.ui.list[i], L.lines[i + L.offset]
    local m = line and line.m
    row:SetShown(line ~= nil)
    row:Head(line and line.head and (L.makers and line.head == "Online" and L.color(L.HUE.green, "Online") or line.head))
    row.guess:SetShown(L.makers ~= nil and m ~= nil and L.makers[m.name].hand)
    row.fill:SetShown(m ~= nil and m == L.selected)
    row:SetFrameLevel(L.ui.wheel:GetFrameLevel() + (m and m == L.selected and 3 or 1)) -- above its neighbours
    if m then
      local hex = L.CLASS[m.class or ""] or "ffffff"
      if m.missing or L.makers and not L.makers[m.name].online then hex = L.makers and L.HUE.soft or L.HUE.off end
      row.class:Class(m.class)
      row.text:SetText(m == L.selected and m.name or L.color(hex, m.name))
    end
    row:Right(not L.makers and m or nil)
  end
  L.ui.bar:Place(L.offset, L.ROWS, total, L.ROWS * L.ROW_HEIGHT)
  if _len(L.shown) > 0 then L.ui.empty:SetText("")
  elseif L.raidOnly and _len(L.groupMembers()) == 0 then L.ui.empty:SetText("Empty")
  elseif _len(L.GG.members()) == 0 then L.ui.empty:SetText(L.GG.db() and "Empty" or "Guildless")
  else L.ui.empty:SetText("None") end
  L.ui.count:SetText(_len(L.shown) .. (L.raidOnly and " players" or ("/" .. _len(L.GG.members()))))

  local rank, name = L.raidOnly and "Group" or "Rank", L.sortBy == "name" and L.sortDown and "Z-A" or "A-Z"
  if L.ui.sorts.rank.text:GetText() ~= rank then
    L.ui.sorts.rank.text:SetText(rank)
    L.ui.placeSorts() -- another word, another width
  end
  L.ui.sorts.name.text:SetText(name)
  for key, button in pairs(L.ui.sorts) do
    local on = key == L.sortBy or key == "rank" and L.sortBy == "group"
    button:Choose(on, L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])
    button.up:SetShown(on and L.sortDown)
    button.down:SetShown(on and not L.sortDown)
  end

  L.ui.switch:Choose(L.raidOnly, L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])
  if L.raidOnly then L.ui.switch.sign:SetVertexColor(L.vivid(L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])) else L.ui.switch.sign:SetVertexColor(0.6, 0.64, 0.74) end
end

L.refreshGear = nil

function L.choose(m)
  L.selected, L.setIndex, L.swaps, L.pickSlot, L.finding = m, 1, {}, nil, false
  if L.GG.toggleOptions then L.GG.toggleOptions(false) end
  L.GG.toggleCrafts(false)
  L.GG.hideTicks()
end

-- The list of other pieces for pickSlot, drawn over the column the slot is not in. What makes no sense in this set is folded away under one row.
function L.refreshPicker(m, view, gear)
  local picker = L.ui.picker
  if not m or not L.pickSlot then picker:Hide(); return end
  local pieces, why = L.sortedChoices(m, view, L.pickSlot, gear) -- why[piece] = the word for what makes no sense about it
  local list, others = {}, 0
  if L.swaps[L.pickSlot] ~= nil then list[1] = { gear = view.gear[L.pickSlot] or nil, undo = true } end
  for _, g in ipairs(pieces) do
    if why[g] then others = others + 1 else list[_len(list) + 1] = { gear = g } end
  end
  if others > 0 then
    list[_len(list) + 1] = { fold = true }
    if L.unfolded then for _, g in ipairs(pieces) do if why[g] then list[_len(list) + 1] = { gear = g, wrong = why[g] } end end end
  end
  local total = _len(list)
  if total == 0 then L.pickSlot = nil; picker:Hide(); return end
  local many = math.min(total, L.CHOICES)
  L.pickOffset = math.max(0, math.min(L.pickOffset, total - many))
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", L.ui.stage, "TOPLEFT", L.ui.gear[L.pickSlot].right and 258 or 330, -L.TOP) -- beside its column; over the weapons
  picker.title:SetText(L.SLOTS[L.pickSlot] .. L.color(L.HUE.soft, "   Owned"))
  picker.count:SetText(_len(pieces))
  for i, row in ipairs(picker.rows) do
    local e = i <= many and list[i + L.pickOffset] or nil
    row:SetShown(e ~= nil)
    row.fold, row.undo = e and e.fold, e and e.undo
    row.gear, row.link = e and e.gear, e and e.gear and L.itemLink(e.gear) or nil
    row.tile:SetShown(e ~= nil and not e.fold)
    row.line:SetShown(e ~= nil and e.fold == true and i > 1)
    row.closed:SetShown(e ~= nil and e.fold == true and not L.unfolded)
    row.open:SetShown(e ~= nil and e.fold == true and L.unfolded)
    row.note:SetText("")
    row.level:SetText("")
    if e and e.fold then
      row.text:SetText(L.color(L.HUE.soft, "Others"))
      row.level:SetText(L.color(L.HUE.soft, others))
    elseif e and e.gear then
      local g, wrong = e.gear, e.wrong
      local item = L.itemInfo(g[1])
      local hex, light = wrong and L.HUE.off or L.QUALITY[item[2]] or "ffffff", wrong and 0.6 or L.LIGHT
      row.icon:SetTexture(L.itemIcon(g[1]))
      row.icon:SetDesaturated(wrong ~= nil)
      row.icon:SetVertexColor(light, light, light)
      row.text:SetText(L.color(hex, item[1]))
      if wrong then row.tile:Color(0.3, 0.33, 0.4) else row.tile:Color(L.hexColor(hex)) end
      if item[3] > 0 then row.level:SetText(wrong and L.color(L.HUE.off, item[3]) or item[3]) end
      local fire = L.GG.fireOf(g)
      local note = fire > 0 and L.color(L.HUE.fire, fire .. " FR") or ""
      local worn, size, gain = L.GG.setWith(gear, L.pickSlot, g)
      if worn and worn > 1 and (gain or note == "") then note = L.color(gain and L.HUE.green or L.HUE.soft, worn .. "/" .. size) end -- of its set, green when it brings a bonus
      row.note:SetText(e.undo and L.color(L.HUE.blue, "back") or wrong and L.color(L.HUE.off, wrong) or note)
    elseif e then -- the slot was empty in this set
      row.icon:SetDesaturated(false)
      row.icon:SetTexture(L.FLAT)
      row.icon:SetVertexColor(0.1, 0.11, 0.13)
      row.text:SetText(L.color(L.HUE.off, "Empty"))
      row.note:SetText(L.color(L.HUE.blue, "back"))
    end
  end
  picker:SetHeight(30 + 27 * many) -- as high as it needs
  picker.sheet:Resize(306, 30 + 27 * many)
  picker.bar:Place(L.pickOffset, many, total, 27 * many - 2)
  picker:Show()
end

L.SPEC_SETS = { ["Main tank"] = true, ["Fire res"] = true, PvP = true, Armory = true, ["As worn"] = true }

-- The spec to name when the real talents aren't known: that of the set on screen, or else of the player's first set that has one.
function L.specName(m, view)
  local own = L.SPECS[m.class] or {}
  for _, v in ipairs({ view, unpack(L.views(m)) }) do
    local name = string.gsub(v.name or "", " 2$", "")
    if own[name] and not L.SPEC_SETS[name] then return name end
  end
end

function L.seenText(m, view)
  if view.armory or not view.by then return (view.armory and "Armory " or "Worn ") .. (view.seen and view.seen > 0 and L.GG.when(view.seen) or "") end
  return (view.by == m.name and "Synced " or "Inspected ") .. L.GG.when(view.seen)
end

-- How likely it is that they still wear this: 100% when it was just seen, a tenth less with every day after that. An estimate has a ceiling:
-- 70% as long as a player's own talents aren't known, 50% for a set nobody saw them wear.
function L.accuracyOf(m, view)
  local seen, why = view.seen and view.seen > 0 and view.seen or nil, {}
  local part = seen and 100 * 0.9 ^ (math.max(0, L.GG.now() - seen) / 86400) or 50
  if not seen then why[1] = "Never seen worn" end
  if not L.GG.readTalents(m.class, m.talents and m.talents.text) then part = math.min(part, 70); why[_len(why) + 1] = "Talents estimated" end
  return math.floor(part + 0.5), seen and L.seenText(m, view) or nil, why
end

L.refreshGear = function()
  local m = L.selected
  if not m or m.missing then
    L.ui.title:SetText(m and L.color(L.HUE.soft, m.name) or _len(L.GG.members()) > 0 and "Select" or "Empty")
    L.ui.sub:SetText(m and "Unseen" or "")
    L.ui.build:SetText("")
    L.ui.average:SetText("")
    L.ui.averageLabel:SetText("")
    L.ui.source:SetText("")
    L.ui.accuracy:Hide()
    L.ui.skills:Set(m)
    L.showSpec()
    for i = 1, L.CHIPS do L.ui.chips[i]:Hide() end
    L.ui.groove:Hide()
    for i = 1, 19 do L.ui.gear[i]:Hide() end
    L.refreshPicker()
    if L.GG.showPages then L.GG.showPages() end
    return
  end
  L.ui.sub:SetText(m.level .. " " .. m.race .. " " .. m.class .. "   " .. m.rank)
  L.nameSets(m)
  local all = L.views(m)
  local view = all[L.setIndex] or all[1]
  local gear = L.withSwaps(view)
  local swapped = next(L.swaps) ~= nil
  local role, tree, icon = L.specOf(m, view)
  L.showSpec(tree, icon)
  L.ui.title:SetText(L.color(L.CLASS[m.class], m.name) .. (view.armory and "" or L.color(L.HUE.soft, "  " .. L.titleOf(view.name))))
  local builds, at -- on the Talents page of a player whose own aren't known the row has popular builds instead of sets
  if L.GG.onTalents and L.GG.onTalents() then builds, at = L.GG.estimates(m, L.wearer(m, view)) end
  local x = 265
  for i = 1, L.CHIPS do
    local chip, v, b = L.ui.chips[i], not builds and all[i] or nil, builds and builds[i] or nil
    chip.view, chip.build = v, b
    chip:SetShown(v ~= nil or b ~= nil)
    if v or b then
      -- With a green line: really seen worn. Without: put together from what they own.
      chip.text:SetText(b and b[1] or L.titleOf(v.name))
      chip.worn:SetShown(v ~= nil and v.seen ~= nil)
      x = chip:Place(x, b ~= nil and b[3])
      chip:Choose(v == view or b ~= nil and i == at, L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])
    end
  end
  L.ui.groove:SetShown(_len(all) > 0)
  L.ui.groove:Resize(x - 261)
  if swapped then L.ui.source:SetText(L.color(L.HUE.blue, "Swapped"))
  else
    local part, worn, why = L.accuracyOf(m, view)
    local hex = part >= 80 and L.HUE.green or part >= 50 and L.HUE.amber or L.HUE.red
    L.ui.source:SetText("Accuracy " .. L.color(hex, part .. "%"))
    L.ui.accuracy.part, L.ui.accuracy.hex, L.ui.accuracy.worn, L.ui.accuracy.why = part, hex, worn, why
    L.ui.accuracy:SetWidth(math.ceil(L.ui.source:GetStringWidth()) + 4)
  end
  L.ui.accuracy:SetShown(not swapped)
  L.ui.skills:Set(m)
  local build, real = L.GG.buildText(m, L.specName(m, view), view.name)
  L.ui.build:SetText(L.color(real and L.HUE.green or L.HUE.soft, build))
  L.ui.build:SetPoint("TOPLEFT", L.ui.stage, "TOPLEFT", 358 + math.ceil(L.ui.sub:GetStringWidth()) + 10, -82)
  L.ui.average:SetText(string.format("%.1f", L.averageLevel(gear)))
  local stats = L.GG.stats(m, gear)
  local fire = stats.gear.rfi or 0
  L.ui.averageLabel:SetText((fire > 0 and L.color(L.HUE.fire, fire .. " FR") .. "   " or "") .. "iLvl")
  for i = 1, 19 do
    local row, g = L.ui.gear[i], gear[i]
    row.more = i ~= 4 and i ~= 19 and _len(L.choices(m, i, gear)) or 0
    row.choices = row.more > 0 or L.swaps[i] ~= nil
    row.lit:SetVertexColor(1, 1, 1, i == L.pickSlot and 0.25 or 0)
    local item = g and L.itemInfo(g[1])
    row.item, row.link, row.state = g and g[1], nil, nil
    if item then
      local hex = L.QUALITY[item[2]] or "ffffff"
      row.icon:SetTexture(L.itemIcon(g[1]))
      row.icon:SetVertexColor(L.LIGHT, L.LIGHT, L.LIGHT)
      local red, green, blue = L.hexColor(hex)
      row.tile:Color(red, green, blue, 0)
      local level = item[3] and item[3] > 0 and i ~= 4 and i ~= 19 and item[3]
      row.level:SetText(level or "")
      row.badge:SetShown(level and true or false)
      row.enchanted:SetShown(g[2] ~= "")
      if L.swaps[i] then row.state = { "Swapped", 0.25, 0.63, 1 } elseif g[4] and view.seen then row.state = { "Estimated", 0.91, 0.69, 0.29 } end
      row.link = L.itemLink(g)
    else
      row.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. L.EMPTY[i])
      row.icon:SetVertexColor(0.55, 0.55, 0.6)
      row.tile:Color(0.26, 0.285, 0.36, 0)
      row.level:SetText("")
      row.badge:Hide()
      row.enchanted:Hide()
    end
    if row.state then row.guess:SetVertexColor(row.state[2], row.state[3], row.state[4], 1) end
    row.guess:SetShown(row.state ~= nil)
    row.wished:SetShown(row.item ~= nil and L.GG.wanted(row.item))
    row:Show()
  end
  L.refreshPicker(m, view, gear)
  if L.GG.showPages then
    L.GG.showPages(m, { name = view.name, who = L.wearer(m, view), seen = view.seen, worn = view.worn and not swapped, armory = view.armory, swapped = swapped, gear = gear,
      weapons = L.ownedWeapons(m, view, gear) })
  end
end

function L.refreshStatus()
  local text = L.GG.syncStatus and L.GG.syncStatus() or ""
  if text ~= "" then text = L.color(L.HUE.blue, text) .. "   " end
  local stamp, app = L.GG.db() and L.GG.db().armory.stamp or 0, L.GG.appStatus
  if app and app.error and app.error ~= "" then text = text .. L.color(L.HUE.red, app.error) .. "   " end
  L.ui.updated:SetText(text .. (stamp > 0 and "Armory " .. L.GG.when(stamp) or ""))
end

function L.refresh()
  if not L.ui.ready then return end -- window still being built
  L.refreshStatus()
  L.theme(L.selected)
  L.refreshList()
  L.refreshGear()
  if L.GG.showFind then
    local text = L.ui.search:GetText() or ""
    local asked = L.finding and string.len(text) >= 3
    for _, m in ipairs(L.GG.members()) do if string.lower(m.name) == string.lower(text) then asked = false end end
    if asked then L.GG.toggleCrafts(false) end
    L.GG.showFind(asked and text or nil, L.people)
  end
end

function L.rect(parent, layer, r, g, b, a, sub)
  local t = parent:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(L.FLAT)
  t:SetVertexColor(r, g, b, a or 1)
  return t
end

function L.box(parent, layer, x, y, width, height, r, g, b, a, sub) -- sub: its place in the layer
  local t = L.rect(parent, layer, r, g, b, a, sub)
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

function L.bundle(list) -- several textures that behave as one
  local b = { list = list }
  function b:SetVertexColor(a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_) for _, t in ipairs(list) do t:SetVertexColor(a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_) end end
  function b:SetShown(on) for _, t in ipairs(list) do t:SetShown(on) end end
  function b:Show() b:SetShown(true) end
  function b:Hide() b:SetShown(false) end
  return b
end

-- A picture whose corners keep their size, whatever the box: corner in pixels, part of the picture that is corner.
function L.sliced(parent, layer, sub, picture, x, y, width, height, corner, part, r, g, b, a)
  corner = math.min(corner, width / 2, height / 2)
  local xs, ys, uv = { 0, corner, width - corner, width }, { 0, corner, height - corner, height }, { 0, part, 1 - part, 1 }
  local list, columns = {}, {}
  for i = 1, 3 do
    for j = 1, 3 do
      local t = L.box(parent, layer, x + xs[i], y - ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j], r, g, b, a or 1, sub)
      t:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\" .. picture)
      t:SetTexCoord(uv[i], uv[i + 1], uv[j], uv[j + 1])
      list[_len(list) + 1] = t
      columns[_len(columns) + 1] = i
    end
  end
  local out = L.bundle(list)
  function out:Resize(wide, tall) -- another size
    tall = tall or height
    for n, t in ipairs(list) do
      local i, j = columns[n], _mod( (n - 1), 3) + 1
      if i == 2 then t:SetWidth(wide - 2 * corner) end
      if j == 2 then t:SetHeight(tall - 2 * corner) end
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", parent, "TOPLEFT", i == 3 and x + wide - corner or x + xs[i], j == 3 and y - tall + corner or y - ys[j])
    end
  end
  return out
end

function L.round(parent, layer, sub, x, y, width, height, radius, c, a)
  return L.sliced(parent, layer, sub, "Round", x, y, width, height, radius, 0.25, c[1], c[2], c[3], a or 1)
end

function L.shadow(parent, layer, sub, x, y, width, height, spread, down, a)
  return L.sliced(parent, layer, sub, "Soft", x - spread + down / 2, y + spread - down, width + 2 * spread, height + 2 * spread, spread * 1.5, 0.375, 0.012, 0.016, 0.035, a)
end

-- A raised surface: two shadows, the surface and its edge, on sub to sub + 3 of the layer. Returns the surface, and all of it as one.
function L.sheet(parent, layer, sub, x, y, width, height, radius, c, high)
  local wide = L.shadow(parent, layer, sub, x, y, width, height, high and 26 or 16, high and 12 or 7, high and 0.75 or 0.6)
  local tight = L.shadow(parent, layer, sub + 1, x, y, width, height, high and 6 or 4, high and 3 or 2, 0.6)
  local fill = L.round(parent, layer, sub + 2, x, y, width, height, radius, c)
  local edge = L.sliced(parent, layer, sub + 3, "Edge", x, y, width, height, 8, 0.25, 1, 1, 1, 0.75)
  local list = {}
  for _, part in ipairs({ wide, tight, fill, edge }) do for _, t in ipairs(part.list) do list[_len(list) + 1] = t end end
  local all = L.bundle(list)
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
function L.plate(parent, layer, sub, x, y, width, height, radius, c)
  local fill = L.round(parent, layer, sub, x, y, width, height, radius, c)
  L.sliced(parent, layer, sub + 1, "Edge", x, y, width, height, 8, 0.25, 1, 1, 1, 0.55)
  return fill
end

-- An icon in its card: a small shadow, a glow for the few large ones, a rim in a colour and the picture with round corners. tile(r, g, b, glow) colours it.
function L.iconTile(parent, layer, x, y, size, rim)
  local function layered(sub, picture, grow, dx, dy, r, g, b, a)
    local t = L.box(parent, layer, x - grow + dx, y + grow - dy, size + 2 * grow, size + 2 * grow, r, g, b, a, sub)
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
L.GLYPHS = { "users", "eye", "globe", "timer", "activity", "crown", "calendar", "back", "gear", "close", "search", "swords", "again", "shield", "clock", "data", "right", "down", "letters", "wand", "hammer", "bars", "check", "star" }
function L.glyph(parent, layer, name, x, y, size, r, g, b)
  local t = L.box(parent, layer, x, y, size, size, r or 0.84, g or 0.86, b or 0.9)
  t:SetTexture("Interface\\AddOns\\GuildyGear-K5\\Media\\Glyphs")
  for i, n in ipairs(L.GLYPHS) do
    if n == name then
      local column, row = _mod( (i - 1), 8), math.floor((i - 1) / 8)
      t:SetTexCoord(column / 8, (column + 1) / 8, row / 4, (row + 1) / 4)
    end
  end
  return t
end

-- Ctrl and the mouse wheel make the window larger or smaller, from half its size to what fits on the screen. Its middle stays where it is,
-- unless that would push an edge off the screen. The size is kept.
function L.fitting(zoom)
  local most = math.min(2, UIParent:GetWidth() / L.WIDE, UIParent:GetHeight() / L.HIGH)
  return math.max(10, math.min(math.floor(zoom * 20 + 0.5), math.floor(most * 20))) / 20
end

function L.setZoom(zoom)
  local frame, old = L.ui.frame, L.ui.zoom
  zoom = L.fitting(zoom)
  local x, y = frame:GetCenter() -- in the window's own size
  frame:SetScale(zoom)
  if x then
    local width, height, w, h = UIParent:GetWidth(), UIParent:GetHeight(), L.WIDE / 2 * zoom, L.HIGH / 2 * zoom
    x, y = math.max(w, math.min(width - w, x * old)), math.max(h, math.min(height - h, y * old))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / zoom, y / zoom)
  end
  L.ui.zoom, GuildyGearDB.zoom = zoom, zoom
  L.ui.percent:SetText(math.floor(zoom * 100 + 0.5) .. "%")
  L.ui.percent:Show()
  L.ui.updated:Hide()
  local turn = (L.ui.turns or 0) + 1
  L.ui.turns = turn
  C_Timer.After(1.5, function() if L.ui.turns == turn then L.ui.percent:Hide(); L.ui.updated:Show() end end)
end

-- What the wheel does over a frame when Ctrl is up: act(delta).
function L.onWheel(frame, act)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    if IsControlKeyDown() then L.setZoom(L.ui.zoom + delta * 0.05) elseif act then act(delta) end
  end)
end

-- A scrollbar: bar:Place(first, visible, total, height) puts it right, and dragging or clicking it calls moved(first).
function L.scrollbar(parent, x, y, moved)
  local bar = CreateFrame("Button", nil, parent)
  bar:SetWidth(8)
  bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  bar.track, bar.thumb = L.box(bar, "ARTWORK", 2, 0, 4, 10, 1, 1, 1, 0.07), L.box(bar, "OVERLAY", 2, 0, 4, 10, 0.55, 0.61, 0.73)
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

function L.classTile(parent, layer, x, y, size, rim) -- tile:Class(name) shows the class
  local tile = L.iconTile(parent, layer, x, y, size, rim)
  tile.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  function tile:Class(class)
    local at = L.CLASS_ICON[class or ""]
    tile:SetShown(at ~= nil)
    if not at then return end
    tile.icon:SetTexCoord(at[1] + 0.02, at[1] + 0.226, at[2] + 0.02, at[2] + 0.23)
    local r, g, b = L.hexColor(L.CLASS[class])
    tile:Color(r, g, b, 0)
  end
  return tile
end

function L.rule(parent, x, y, width)
  L.box(parent, "ARTWORK", x, y, width, 1, 1, 1, 1, 0.1)
end

-- A row of choices: a dark groove with the chosen one lying in it as a raised button.
function L.choice(button, width, height)
  local fill, all = L.sheet(button, "BACKGROUND", 0, 0, 0, width, height, 3, L.TONE.card)
  function button:Resize(w)
    button:SetWidth(w)
    all:Resize(w, height)
  end
  function button:Choose(on, r, g, b)
    all:SetShown(on)
    if on then fill:SetVertexColor(r * 0.36 + 0.09, g * 0.36 + 0.09, b * 0.36 + 0.09, 1) end
    if button.text then button.text:SetTextColor(unpack(on and L.INK or L.SOFT)) end
  end
end

function L.setFont(t, size) -- the game's own when the addon's isn't there
  t:SetFont(L.FONT, size)
  if not t:GetFont() then t:SetFont(L.GAME_FONT, size) end
end

function L.label(parent, size, x, y, width, justify)
  local t = parent:CreateFontString(nil, "OVERLAY")
  size = size < 11 and 12 or size < 13 and 13 or size < 15 and 14 or size
  L.setFont(t, size)
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  t:SetWidth(width)
  t:SetHeight(size + 3)
  t:SetJustifyH(justify or "LEFT")
  t:SetTextColor(unpack(L.INK))
  t:SetShadowColor(0, 0, 0, 1)
  t:SetShadowOffset(1, -1)
  return t
end

function L.tip(frame, text) -- one word at the mouse, for what is only a picture
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:SetText(text, 1, 1, 1)
  GameTooltip:Show()
end

function L.skillLine(name, text) -- the picture, the name, and at the right what there is to say of it
  GameTooltip:AddDoubleLine("|T" .. L.profIcon(name) .. ":14|t " .. name, text, L.SOFT[1], L.SOFT[2], L.SOFT[3], 1, 1, 1)
end

function L.skillsTip(frame, m) -- all tradeskills of a player
  if not (m.prof[1] or m.second[1]) then return end
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine(m.name, " ", 1, 1, 1, 1, 1, 1)
  for _, list in ipairs({ m.prof, m.second }) do for _, p in ipairs(list) do L.skillLine(p[1], p[2]) end end
  GameTooltip:Show()
end

function L.guildSkillsTip(frame) -- of everyone who can be in the list: how many have a tradeskill, and the highest
  local many, top = {}, {}
  for _, m in ipairs(L.people) do
    for _, list in ipairs({ m.prof, m.second }) do for _, p in ipairs(list) do many[p[1]], top[p[1]] = (many[p[1]] or 0) + 1, math.max(top[p[1]] or 0, p[2]) end end
  end
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:AddDoubleLine("Profession", "Players   Top", 1, 1, 1, L.SOFT[1], L.SOFT[2], L.SOFT[3])
  for _, list in ipairs({ L.GG.PROFS, L.GG.SECOND }) do for _, name in ipairs(list) do if many[name] then L.skillLine(name, many[name] .. "      " .. top[name]) end end end
  GameTooltip:Show()
end

-- A slot is only its icon: the level in the corner, green top right when it is enchanted, amber (a guess) or blue (swapped) top left.
-- The rest is in the tooltip.
function L.gearIcon(slot, x, y, size)
  local row = CreateFrame("Button", nil, L.ui.stage)
  row:SetWidth(size)
  row:SetHeight(size)
  row:SetPoint("TOPLEFT", L.ui.stage, "TOPLEFT", x, y)
  row.tile = L.iconTile(row, "ARTWORK", 0, 0, size, size > 30 and 2 or 1)
  row.icon = row.tile.icon
  row.badge = L.round(row, "ARTWORK", 4, size - 20, -size + 15, 20, 15, 2, L.TONE.hole, 0.9)
  row.level = L.label(row, 11, size - 20, -size + 15, 20, "CENTER")
  row.enchanted = L.round(row, "ARTWORK", 4, size - 9, -1, 8, 8, 1, { 0.33, 0.78, 0.52 })
  row.guess = L.round(row, "ARTWORK", 4, 1, -1, 8, 8, 1, { 1, 1, 1 })
  row.wished = L.bundle({ L.glyph(row, "OVERLAY", "star", 2, -size + 14, 12, 1, 0.84, 0.25) }) -- on your wishlist
  table.insert(row.wished.list, 1, L.round(row, "ARTWORK", 4, 0, -size + 16, 16, 16, 2, L.TONE.hole, 0.9))
  row.lit = L.round(row, "ARTWORK", 5, 0, 0, size, size, 3, { 1, 1, 1 }, 0)
  row:SetScript("OnClick", function()
    if L.pickSlot == slot or not row.choices then L.pickSlot = nil else L.pickSlot, L.pickOffset, L.unfolded = slot, 0, false end
    L.refreshGear()
  end)
  row:SetScript("OnEnter", function()
    row.lit:SetVertexColor(1, 1, 1, 0.18)
    GameTooltip:SetOwner(row, row.column and "ANCHOR_LEFT" or "ANCHOR_RIGHT") -- away from the enchants, where the item's effect lights up
    if row.link then GameTooltip:SetHyperlink(row.link) else GameTooltip:SetText(L.SLOTS[slot], 1, 1, 1) end
    if row.state then GameTooltip:AddLine(row.state[1], row.state[2], row.state[3], row.state[4]) end
    if (row.more or 0) > 0 then -- counts what makes sense in this set
      local all, more = L.views(L.selected), 0
      local view = all[L.setIndex] or all[1]
      local list, why = L.sortedChoices(L.selected, view, slot, L.withSwaps(view))
      for _, g in ipairs(list) do if not why[g] then more = more + 1 end end
      if more > 0 then GameTooltip:AddLine("+" .. more .. " owned", L.vivid(L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])) end
    end
    GameTooltip:Show()
    if L.GG.lightEffect then L.GG.lightEffect(row.item) end
  end)
  row:SetScript("OnLeave", function()
    row.lit:SetVertexColor(1, 1, 1, slot == L.pickSlot and 0.25 or 0)
    GameTooltip:Hide()
    if L.GG.lightEffect then L.GG.lightEffect() end
  end)
  L.GG.wishable(row, function() return row.item end)
  L.ui.gear[slot] = row
end

function L.buildPicker()
  local picker = CreateFrame("Frame", nil, L.ui.stage)
  picker:SetFrameStrata("DIALOG") -- above the cards
  picker:SetWidth(306)
  picker:SetHeight(332)
  picker:EnableMouse(true)
  L.onWheel(picker, function(delta)
    L.pickOffset = L.pickOffset - 2 * delta
    L.refreshGear()
  end)
  picker.sheet = select(2, L.sheet(picker, "BACKGROUND", 0, 0, 0, 306, 332, 4, L.TONE.card, true))
  picker.title = L.label(picker, 13, 8, -5, 210)
  picker.count = L.label(picker, 11, 197, -6, 95, "RIGHT")
  picker.count:SetTextColor(unpack(L.SOFT))
  picker.rows = {}
  for i = 1, L.CHOICES do
    local row = CreateFrame("Button", nil, picker)
    row:SetWidth(292)
    row:SetHeight(26)
    row:SetPoint("TOPLEFT", picker, "TOPLEFT", 4, -24 - (i - 1) * 27)
    row.fill = L.round(row, "BORDER", 0, 0, 0, 292, 26, 3, { 1, 1, 1 }, 0)
    row.tile = L.iconTile(row, "ARTWORK", 3, -2, 22, 1)
    row.icon = row.tile.icon
    row.line = L.box(row, "ARTWORK", 4, 1, 284, 1, 1, 1, 1, 0.22)
    row.closed, row.open = L.glyph(row, "ARTWORK", "right", 6, -5, 16), L.glyph(row, "ARTWORK", "down", 6, -5, 16)
    row.text = L.label(row, 13, 32, -5, 178)
    row.note = L.label(row, 11, 206, -5, 50, "RIGHT")
    row.level = L.label(row, 13, 260, -5, 28, "RIGHT")
    row.level:SetTextColor(unpack(L.INK))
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
      local all = L.views(L.selected)
      if row.fold then L.unfolded = not L.unfolded; L.refreshGear(); return end
      if row.undo then
        L.swaps[L.pickSlot] = nil
        if L.pickSlot == 16 and L.swaps[17] == false or L.pickSlot == 17 then -- the weapon that was put away comes back too
          L.swaps[16], L.swaps[17] = nil, nil
        end
      else L.swap(L.selected, all[L.setIndex] or all[1], L.pickSlot, row.gear) end
      L.pickSlot = nil
      GameTooltip:Hide()
      L.refreshGear()
    end)
    L.GG.wishable(row, function() return row.gear and row.gear[1] end)
    picker.rows[i] = row
  end
  picker.bar = L.scrollbar(picker, 297, -25, function(first) L.pickOffset = first; L.refreshGear() end)
  picker:Hide()
  L.ui.picker = picker
end

function L.listRow(index)
  local row = CreateFrame("Button", nil, L.ui.wheel)
  row:SetWidth(L.LIST)
  row:SetHeight(L.ROW_HEIGHT)
  row:SetPoint("TOPLEFT", L.ui.wheel, "TOPLEFT", 0, -(index - 1) * L.ROW_HEIGHT)
  row.hover = L.round(row, "BACKGROUND", 4, -5, 0, L.LIST + 5, L.ROW_HEIGHT, 3, { 1, 1, 1 }, 0.08)
  row.hover:Hide()
  row.surface, row.fill = L.sheet(row, "BACKGROUND", 0, -5, 1, L.LIST + 5, L.ROW_HEIGHT + 2, 3, L.TONE.card, false)
  row.class = L.classTile(row, "ARTWORK", 1, -4, 15, 1)
  row.text = L.label(row, 13, 24, -3, L.LIST - 26)
  row.head, row.line = L.label(row, 11, 2, -4, L.LIST - 6), L.box(row, "BORDER", 0, -12, 10, 1, 1, 1, 1, 0.1)
  row.head:SetTextColor(unpack(L.SOFT))
  row.level = L.label(row, 11, L.LIST - 31, -4, 30, "RIGHT")
  row.level:SetTextColor(unpack(L.SOFT))
  row.guess = L.label(row, 13, L.LIST - 16, -3, 14, "CENTER") -- nobody but someone's tick says that they can make it
  row.guess:SetText("?")
  row.guess:SetTextColor(L.hexColor(L.HUE.amber))
  row.guess:Hide()
  row.profs = { L.iconTile(row, "ARTWORK", L.LIST - 30, -4, 14, 1), L.iconTile(row, "ARTWORK", L.LIST - 14, -4, 14, 1) }
  function row:Right(m) -- what the list is sorted on, at the end of the row: the professions, that of the sort first, or the item level
    local prof = m and L.sortBy == "prof" and m.prof or {}
    for i, tile in ipairs(row.profs) do
      local p = prof[i - 2 + _len(prof)]
      if L.sortDown and _len(prof) == 2 then p = prof[3 - i] end
      tile:SetShown(p ~= nil)
      tile.prof = p and p[1]
      if p then tile.icon:SetTexture(L.profIcon(p[1])); tile:Color(0.42, 0.46, 0.55) end
    end
    local level = m and L.sortBy == "level" and m.average > 0 and m.average or nil
    row.level:SetText(level and string.format("%.1f", level) or "")
    row.text:SetWidth(L.LIST - ((prof[1] or level) and 56 or 26))
  end
  function row:Head(text) -- a line that says what the players under it have in common
    row.head:SetText(text or "")
    row.line:SetShown(text ~= nil)
    if not text then return end
    local from = 10 + math.ceil(row.head:GetStringWidth())
    row.line:SetPoint("TOPLEFT", row, "TOPLEFT", from, -13)
    row.line:SetWidth(math.max(1, L.LIST - 4 - from))
    row.class:SetShown(false)
    row.text:SetText("")
  end
  row:SetScript("OnEnter", function()
    local m = (L.lines[index + L.offset] or {}).m
    row.hover:SetShown(m ~= nil)
    if m and L.makers then if L.makers[m.name].hand then L.tip(row, "Unconfirmed") end
    elseif m and m.missing then L.tip(row, "No data") -- someone in the raid of whom nothing is known
    elseif m and L.sortBy == "prof" then L.skillsTip(row, m) end
  end)
  row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
  local function profAt() -- the profession whose icon the mouse is on
    local x = GetCursorPosition() / row:GetEffectiveScale() - row:GetLeft()
    local tile = row.profs[x >= L.LIST - 15 and 2 or x >= L.LIST - 32 and 1 or 0]
    return tile and tile.prof
  end
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(_, button)
    local line = L.lines[index + L.offset]
    if button == "RightButton" then -- on a profession: which rare crafts they have
      local prof = line and line.m and profAt()
      if prof then L.GG.showTicks(line.m.name, prof, 132 + index * L.ROW_HEIGHT) end
      return
    end
    if line and line.m then L.choose(line.m); L.ui.search:ClearFocus(); L.refresh() end
  end)
  L.ui.list[index] = row
end

function L.chip(index)
  local button = CreateFrame("Button", nil, L.ui.stage)
  button:SetWidth(62)
  button:SetHeight(22)
  local hover = L.round(button, "BORDER", 0, 0, 0, 62, 22, 3, { 1, 1, 1 }, 0.08)
  hover:Hide()
  function button:Place(x, pvp) -- as wide as its word; returns where the next one goes
    button.text:SetWidth(200) -- or the game measures what fits in the width it has now
    local sign = pvp and 16 or 0
    local width = math.max(50, math.ceil(button.text:GetStringWidth()) + 16 + sign)
    button:SetPoint("TOPLEFT", L.ui.stage, "TOPLEFT", x, -149)
    button:Resize(width)
    hover:Resize(width)
    button.text:SetWidth(width - sign)
    button.text:SetPoint("TOPLEFT", button, "TOPLEFT", sign, -3)
    button.pvp:SetShown(pvp == true)
    button.worn:SetPoint("TOPLEFT", button, "TOPLEFT", width / 2 - 9, -18)
    return x + width + 2
  end
  button.worn = L.box(button, "ARTWORK", 22, -18, 18, 2, 0.31, 0.72, 0.5)
  button.pvp = L.glyph(button, "ARTWORK", "swords", 7, -5, 12)
  button.text = L.label(button, 11, 0, -3, 62, "CENTER")
  L.choice(button, 62, 22)
  button:SetScript("OnEnter", function()
    hover:Show()
    local v, b = button.view, button.build
    if not v and not b then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if b then
      GameTooltip:SetText(b[1], 1, 1, 1)
      GameTooltip:AddDoubleLine(b[3] and "PvP" or "Raid", table.concat(select(2, L.GG.readBuild(L.selected.class, b[4])), "/"), 0.75, 0.79, 0.86, 0.91, 0.69, 0.29)
      GameTooltip:Show()
      return
    end
    GameTooltip:SetText(v.name, 1, 1, 1)
    if not v.seen then GameTooltip:AddLine("Estimated", 0.91, 0.69, 0.29)
    else GameTooltip:AddLine(L.seenText(L.selected, v), 0.31, 0.82, 0.54) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
  button:SetScript("OnClick", function()
    if button.build then L.GG.chooseBuild(index); return end
    L.setIndex, L.swaps, L.pickSlot = index, {}, nil
    L.refreshGear()
  end)
  L.ui.chips[index] = button
end

function L.buildHeader()
  local frame = L.ui.frame
  L.ui.guild = L.label(frame, 16, 24, -15, 400)
  local close = CreateFrame("Button", nil, frame)
  close:SetWidth(40)
  close:SetHeight(38)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -4)
  local fill = L.round(close, "ARTWORK", 0, 6, -6, 28, 26, 3, { 0.8, 0.22, 0.22 })
  fill:Hide()
  L.glyph(close, "OVERLAY", "close", 13, -12, 14)
  close:SetScript("OnEnter", function() fill:Show() end)
  close:SetScript("OnLeave", function() fill:Hide() end)
  close:SetScript("OnClick", function() frame:Hide() end)
  local options = CreateFrame("Button", "GuildyGearOptionsButton", frame)
  options:SetWidth(84)
  options:SetHeight(38)
  options:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -48, -4)
  local shade = L.round(options, "ARTWORK", 0, 2, -6, 80, 26, 3, { 1, 1, 1 }, 0.1)
  shade:Hide()
  L.glyph(options, "OVERLAY", "gear", 10, -12, 14)
  L.label(options, 13, 30, -11, 50):SetText("Options")
  options:SetScript("OnEnter", function() shade:Show() end)
  options:SetScript("OnLeave", function() shade:Hide() end)
  options:SetScript("OnClick", function() L.GG.toggleOptions() end)
end

-- In the header: the professions of the player, as the way to the page of what the guild can make. It opens at the first of theirs that is on it.
function L.buildSkills()
  local button = CreateFrame("Button", "GuildyGearSkills", L.ui.stage)
  button:SetPoint("TOPLEFT", L.ui.stage, "TOPLEFT", 357, -105)
  button:SetHeight(24)
  local _, slab = L.sheet(button, "BACKGROUND", 0, 0, 0, 100, 24, 3, L.TONE.card)
  local hover = L.round(button, "BORDER", 0, 0, 0, 100, 24, 3, { 1, 1, 1 }, 0.1)
  hover:Hide()
  local word = L.label(button, 13, 9, -4, 100)
  word:SetText("Professions")
  local start = 9 + math.ceil(word:GetStringWidth()) + 12
  word:SetWidth(start - 9)
  local parts = {}
  for i = 1, 2 do
    local part = CreateFrame("Frame", nil, button)
    part:SetWidth(160)
    part:SetHeight(24)
    part.text = L.label(part, 12, 20, -4, 140)
    part.icon = L.iconTile(part, "ARTWORK", 0, -5, 14, 1)
    part.icon:Color(0.42, 0.46, 0.55)
    parts[i] = part
    parts[i].text:SetTextColor(L.hexColor(L.HUE.blue))
  end
  function button:Set(m) -- m: the player in the header, if any
    button.m = m and not m.missing and m or nil
    local x = start
    for i, part in ipairs(parts) do
      local p = button.m and m.prof[i]
      part:SetShown(p ~= nil)
      if p then
        part.icon.icon:SetTexture(L.profIcon(p[1]))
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
  button:SetScript("OnEnter", function(self) hover:Show(); if self.m then L.skillsTip(self, self.m) end end)
  button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
  button:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    if L.ui.search:GetText() ~= "" then L.ui.search:SetText("") end
    L.ui.search:ClearFocus()
    local first
    for _, p in ipairs(self.m and self.m.prof or {}) do if not first and L.GG.craftGroups(p[1]) then first = p[1] end end
    L.GG.toggleCrafts(true, first)
  end)
  button:Set()
  L.ui.skills = button
end

function L.buildSearch()
  local search = CreateFrame("EditBox", "GuildyGearSearch", L.ui.frame)
  search:SetWidth(L.LIST - 62)
  search:SetHeight(24)
  search:SetPoint("TOPLEFT", L.ui.frame, "TOPLEFT", 23, -58)
  L.setFont(search, 14)
  search:SetTextColor(unpack(L.INK))
  search:SetTextInsets(25, 4, 0, 0)
  L.glyph(search, "ARTWORK", "search", 7, -6, 12, 0.62, 0.65, 0.7)
  search:SetAutoFocus(false)
  local edge = L.round(search, "BACKGROUND", 0, -1, 1, L.LIST - 60, 26, 4, { 0.21, 0.23, 0.295 })
  L.round(search, "BORDER", 0, 0, 0, L.LIST - 62, 24, 3, L.TONE.hole)
  local hint = L.label(search, 13, 25, -4, L.LIST - 89)
  hint:SetTextColor(unpack(L.SOFT))
  hint:SetText("Search")
  local function showHint(focused)
    if focused or (search:GetText() or "") ~= "" then hint:Hide() else hint:Show() end
  end
  search:SetScript("OnTextChanged", function()
    if (search:GetText() or "") ~= "" then hint:Hide() end
    L.offset, L.finding, L.pickSlot = 0, true, nil
    L.applyFilter(search:GetText())
    L.refresh()
  end)
  search:SetScript("OnEditFocusGained", function() edge:SetVertexColor(L.ACCENT[1], L.ACCENT[2], L.ACCENT[3])
    showHint(true)
    if not L.finding and L.ui.ready then L.finding, L.pickSlot = true, nil; L.refresh() end -- back to the items that were found
  end)
  search:SetScript("OnEditFocusLost", function() edge:SetVertexColor(0.21, 0.23, 0.295); showHint(false) end)
  search:SetScript("OnEscapePressed", function() search:ClearFocus() end)
  search:SetScript("OnEnterPressed", function() -- opens the first player in the list if the name matches
    search:ClearFocus()
    local text, first = string.lower(search:GetText() or ""), L.shown[1]
    if text ~= "" and first and not first.missing and string.find(string.lower(first.name), text, 1, true) then L.choose(first); L.refresh() end
  end)
  L.ui.search, L.ui.showHint = search, showHint
end

function L.saveView()
  GuildyGearDB = GuildyGearDB or {}
  local db, all, raid = GuildyGearDB, { L.sortBy, L.sortDown }, L.otherSort
  if L.raidOnly then all, raid = raid, all end
  db.raidOnly, db.sortBy, db.sortDown, db.raidSortBy, db.raidSortDown = L.raidOnly, all[1], all[2], raid[1], raid[2]
end

-- The groove and the knob of a switch. button:Turn(on, colour) moves it.
function L.toggle(button)
  local track = L.round(button, "BACKGROUND", 0, 0, -1, 30, 16, 3, L.TONE.hole)
  local knobs = {}
  for i, x in ipairs({ 2, 16 }) do
    knobs[i] = L.round(button, "BORDER", 0, x, -3, 12, 12, 2, { 0.85, 0.87, 0.9 })
  end
  function button:Turn(on, c)
    if on then track:SetVertexColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8) else track:SetVertexColor(L.TONE.hole[1], L.TONE.hole[2], L.TONE.hole[3]) end
    knobs[1]:SetShown(not on)
    knobs[2]:SetShown(on)
  end
end

function L.buildSwitch() -- next to the search box: only who is in the raid
  local switch = CreateFrame("Button", "GuildyGearRaidSwitch", L.ui.frame)
  switch:SetWidth(56)
  switch:SetHeight(24)
  switch:SetPoint("TOPLEFT", L.ui.frame, "TOPLEFT", L.LIST - 33, -58)
  L.round(switch, "BACKGROUND", -1, 0, 0, 56, 24, 3, L.TONE.hole)
  local hover = L.round(switch, "BORDER", 0, 0, 0, 56, 24, 3, { 1, 1, 1 }, 0.08)
  hover:Hide()
  switch.sign = L.glyph(switch, "ARTWORK", "users", 6, -5, 14)
  switch.text = L.label(switch, 13, 24, -4, 30)
  switch.text:SetText("Raid")
  L.choice(switch, 56, 24)
  switch:SetScript("OnEnter", function() hover:Show() end)
  switch:SetScript("OnLeave", function() hover:Hide() end)
  switch:SetScript("OnClick", function()
    L.raidOnly = not L.raidOnly
    L.sortBy, L.sortDown, L.otherSort = L.otherSort[1], L.otherSort[2], { L.sortBy, L.sortDown }
    L.saveView()
    L.offset = 0
    L.applyFilter(L.ui.search:GetText())
    L.refresh()
  end)
  L.ui.switch = switch
end

-- What the list is sorted on: a sunken bar with a word for each, as far as words fit (a class is its picture, as in the list).
-- The chosen one is raised, with an arrow under it that turns on a second click.
function L.buildSorts()
  L.ui.sorts = {}
  L.round(L.ui.frame, "BACKGROUND", 0, 23, -90, L.LIST, 34, 4, L.TONE.hole)
  for i, sort in ipairs(L.SORTS) do local sort = sort
    local key = sort[1]
    local button = CreateFrame("Button", "GuildyGearSort" .. sort[2], L.ui.frame)
    button:SetWidth(26)
    button:SetHeight(30)
    local hover = L.round(button, "BORDER", 0, 0, 0, 26, 30, 3, { 1, 1, 1 }, 0.08)
    hover:Hide()
    local tile
    if sort[3] then
      button.text = L.label(button, 11, 0, -2, 26, "CENTER")
      button.text:SetText(sort[3])
    else
      tile = CreateFrame("Frame", nil, button)
      tile:SetWidth(15)
      tile:SetHeight(15)
      L.classTile(tile, "ARTWORK", 0, 0, 15, 1):Class(L.GG.className(select(2, UnitClass("player"))) or "Warrior")
      button.need = 15
    end
    button.up, button.down = L.glyph(button, "ARTWORK", "down", 9, -20, 8), L.glyph(button, "ARTWORK", "down", 9, -20, 8)
    local left, right, top, bottom = 1 / 8, 2 / 8, 2 / 4, 3 / 4 -- "down" in the picture
    button.up:SetTexCoord(left, right, bottom, top)
    L.choice(button, 26, 30)
    function button:Place(x, wide)
      button:SetPoint("TOPLEFT", L.ui.frame, "TOPLEFT", x, -92)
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
      if key == "prof" then L.guildSkillsTip(button) elseif sort[4] then L.tip(button, sort[4]) end
    end)
    button:SetScript("OnLeave", function() hover:Hide(); GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
      local key = key == "rank" and L.raidOnly and "group" or key
      if L.sortBy == key then L.sortDown = not L.sortDown else L.sortBy, L.sortDown = key, false end
      L.saveView()
      L.offset = 0
      L.applyFilter(L.ui.search:GetText())
      L.refresh()
    end)
    L.ui.sorts[key] = button
  end
  function L.ui.placeSorts() -- each as wide as its word, and what is left of the bar shared out between them
    local need = 0
    for _, sort in ipairs(L.SORTS) do
      local button = L.ui.sorts[sort[1]]
      if button.text then
        button.text:SetWidth(200) -- or the game measures what fits in the width it has now
        button.need = math.ceil(button.text:GetStringWidth())
      end
      need = need + button.need
    end
    local air, x = (L.LIST - 4 - need) / _len(L.SORTS), 25
    for _, sort in ipairs(L.SORTS) do
      local button = L.ui.sorts[sort[1]]
      local to = x + button.need + air
      button:Place(math.floor(x + 0.5), math.floor(to + 0.5) - math.floor(x + 0.5))
      x = to
    end
  end
  L.ui.placeSorts()
end

function L.buildColumns()
  L.ui.sheets = {} -- a column of icons on each side of the stats, which Stats.lua makes, with the enchants to the right of it all
  local function under(x, y, width, height)
    local _, all = L.sheet(L.ui.stage, "BACKGROUND", 0, x, y, width, height, 4, L.TONE.sheet)
    L.ui.sheets[_len(L.ui.sheets) + 1] = all
  end
  for i, x in ipairs({ 262, 570 }) do
    under(x, -L.TOP, 60, L.TALL)
    for n, slot in ipairs(i == 1 and L.LEFT or L.RIGHT) do
      L.gearIcon(slot, x + 8, -L.TOP - 8 - (n - 1) * L.STEP, 44)
      L.ui.gear[slot].column, L.ui.gear[slot].right = true, i == 2
      L.ui.gear[slot]:SetFrameLevel(L.ui.stage:GetFrameLevel() + 14) -- above the panel of Stats.lua, which reaches under it
    end
  end
  for i, slot in ipairs(L.WEAPONS) do -- on their own strip under the stats, in line with the last icons on the sides
    L.gearIcon(slot, 424 + (i - 2) * L.STEP, -L.TOP - L.TALL + 52, 44)
    L.ui.gear[slot]:SetFrameLevel(L.ui.stage:GetFrameLevel() + 14)
  end
end

-- What the other pages use of this file, next to what build() adds.
L.KIT = { profIcon = L.profIcon, owned = L.owned, box = L.box, round = L.round, sheet = L.sheet, plate = L.plate, setFont = L.setFont, vivid = L.vivid, ink = L.INK, soft = L.SOFT, off = L.OFF, hue = L.HUE, light = L.LIGHT, tone = L.TONE, accent = L.ACCENT,
  iconTile = L.iconTile, classTile = L.classTile, glyph = L.glyph, rule = L.rule, choice = L.choice, toggle = L.toggle, scrollbar = L.scrollbar, onWheel = L.onWheel, label = L.label, color = L.color, hexColor = L.hexColor,
  views = L.views, nameSets = L.nameSets, wearer = L.wearer, choices = L.sortedChoices, class = L.CLASS, quality = L.QUALITY, names = L.SLOTS }

function L.build()
  local frame = CreateFrame("Frame", "GuildyGearFrame", UIParent)
  L.ui.frame, L.ui.list, L.ui.gear, L.ui.chips = frame, {}, {}, {}
  if GuildyGearDB then
    L.raidOnly = GuildyGearDB.raidOnly and true or false
    L.sortBy, L.sortDown = GuildyGearDB.sortBy or "rank", GuildyGearDB.sortDown and true or false
    L.otherSort = { GuildyGearDB.raidSortBy or "group", GuildyGearDB.raidSortDown and true or false }
    if L.raidOnly then L.sortBy, L.sortDown, L.otherSort = L.otherSort[1], L.otherSort[2], { L.sortBy, L.sortDown } end
  end
  frame:SetWidth(L.WIDE)
  frame:SetHeight(L.HIGH)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  frame:SetFrameStrata("HIGH")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function() frame:StartMoving() end)
  frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
  L.ui.zoom = L.fitting(GuildyGearDB and GuildyGearDB.zoom or 1)
  frame:SetScale(L.ui.zoom)
  L.onWheel(frame)
  frame:Hide()
  table.insert(UISpecialFrames, "GuildyGearFrame")

  L.sheet(frame, "BACKGROUND", -8, 0, 0, L.WIDE, L.HIGH, 4, L.TONE.ground, true)
  L.sheet(frame, "BACKGROUND", -4, 14, -48, L.LIST + 18, 537, 4, L.TONE.sheet)
  -- The top left part of a talent tree's picture (300 wide in two files), faint on the ground.
  local left, right = L.box(frame, "BACKGROUND", L.LIST + 36, -44, 544, 548, 1, 1, 1, 0.22, -5), L.box(frame, "BACKGROUND", L.LIST + 580, -44, 94, 548, 1, 1, 1, 0.22, -5)
  left:SetTexCoord(0, 1, 0, 0.92)
  right:SetTexCoord(0, 0.6875, 0, 0.92)
  L.ui.art = { TopLeft = left, TopRight = right }
  L.ui.stage = CreateFrame("Frame", nil, frame)
  L.ui.stage:SetPoint("TOPLEFT", frame, "TOPLEFT", L.LIST - 222, 0) -- everything to the right of the list is laid out on this
  L.ui.stage:SetWidth(900)
  L.ui.stage:SetHeight(L.HIGH)
  L.ui.head = L.sheet(L.ui.stage, "BACKGROUND", 0, 262, -48, 624, 90, 4, L.TONE.sheet)
  L.ui.groove = L.round(L.ui.stage, "BACKGROUND", 0, 262, -146, 100, 28, 4, L.TONE.hole)
  L.buildHeader()
  L.buildSearch()
  L.buildSwitch()
  L.buildSorts()

  L.ui.wheel = CreateFrame("Frame", nil, frame)
  L.ui.wheel:SetPoint("TOPLEFT", frame, "TOPLEFT", 23, -132)
  L.ui.wheel:SetWidth(L.LIST)
  L.ui.wheel:SetHeight(L.ROWS * L.ROW_HEIGHT)
  L.onWheel(L.ui.wheel, function(delta)
    L.offset = L.offset - 3 * delta
    L.refreshList()
  end)
  L.ui.bar = L.scrollbar(L.ui.wheel, L.LIST, 0, function(first) L.offset = first; L.refreshList() end)
  L.ui.empty = L.label(L.ui.wheel, 13, 0, -8, L.LIST)
  L.ui.empty:SetTextColor(unpack(L.SOFT))
  for i = 1, L.ROWS do L.listRow(i) end
  L.ui.count = L.label(frame, 11, 23, -563, L.LIST)
  L.ui.count:SetTextColor(unpack(L.SOFT))

  L.ui.portrait = L.iconTile(L.ui.stage, "ARTWORK", 271, -57, 72, 2)
  L.ui.icon = L.ui.portrait.icon
  L.ui.title = L.label(L.ui.stage, 22, 358, -55, 380)
  L.ui.sub = L.label(L.ui.stage, 12, 358, -82, 330)
  L.ui.build = L.label(L.ui.stage, 12, 358, -82, 330) -- after the line above it
  L.ui.average = L.label(L.ui.stage, 28, 750, -55, 120, "RIGHT")
  L.ui.averageLabel = L.label(L.ui.stage, 11, 640, -92, 230, "RIGHT")
  L.ui.averageLabel:SetTextColor(unpack(L.SOFT))
  L.ui.source = L.label(L.ui.stage, 11, 640, -114, 230, "RIGHT")
  L.ui.source:SetTextColor(unpack(L.SOFT))
  L.ui.accuracy = CreateFrame("Frame", "GuildyGearAccuracy", L.ui.stage) -- over the number: when the set was seen and what is estimated
  L.ui.accuracy:SetPoint("TOPRIGHT", L.ui.stage, "TOPLEFT", 872, -112)
  L.ui.accuracy:SetWidth(100)
  L.ui.accuracy:SetHeight(18)
  L.ui.accuracy:EnableMouse(true)
  L.ui.accuracy:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Accuracy " .. L.color(self.hex, self.part .. "%"), 1, 1, 1)
    if self.worn then GameTooltip:AddLine(self.worn, unpack(L.SOFT)) end
    for _, text in ipairs(self.why) do GameTooltip:AddLine(text, L.hexColor(L.HUE.amber)) end
    GameTooltip:Show()
  end)
  L.ui.accuracy:SetScript("OnLeave", function() GameTooltip:Hide() end)
  L.ui.accuracy:Hide()
  L.buildSkills()
  for i = 1, L.CHIPS do L.chip(i) end
  L.buildColumns()
  L.ui.updated = L.label(frame, 11, L.LIST + 202, -17, 300, "RIGHT")
  L.ui.updated:SetTextColor(unpack(L.SOFT))
  L.ui.percent = L.label(frame, 11, L.LIST + 202, -17, 300, "RIGHT") -- in its place while the size changes
  L.ui.percent:Hide()
  L.buildPicker()
  L.ui.ready = true
  local covers = {}
  L.GG.kit = { frame = frame, stage = L.ui.stage, edge = L.LIST + 32, -- edge: where the pages to the right of the list start
    cover = function(name, on) covers[name] = on or nil; L.ui.stage:SetShown(next(covers) == nil) end,
    only = function(list) -- of the players only these, or everyone again
      local before = L.makers
      L.makers = list and {} or nil
      for _, w in ipairs(list or {}) do L.makers[w.name] = w end
      if not before and not L.makers then return end
      if L.makers and not before then L.ui.listAt = L.offset end
      L.offset = L.makers and 0 or L.ui.listAt or 0
      L.applyFilter(L.ui.search:GetText())
      L.refreshList()
    end,
    redraw = function() L.pickSlot = nil; L.refreshGear() end, refresh = function() L.applyFilter(L.ui.search:GetText()); L.refresh() end,
    slots = L.ui.gear,
    lightSlots = function(ids) -- the slots of these items light up
      for i = 1, 19 do
        local row = L.ui.gear[i]
        row.lit:SetVertexColor(1, 1, 1, ids and row.item and ids[row.item] and 0.3 or i == L.pickSlot and 0.25 or 0)
      end
    end,
    swap = function(slot, g)
      local all = L.views(L.selected)
      L.swap(L.selected, all[L.setIndex] or all[1], slot, g)
      L.pickSlot = nil
      L.refreshGear()
    end,
    showGear = function(on) -- the cards make way for the other pages
      for _, all in ipairs(L.ui.sheets) do all:SetShown(on) end
      if not on then for i = 1, 19 do L.ui.gear[i]:Hide() end end
    end,
    open = function(m, index) L.choose(m); L.setIndex = index or 1; L.ui.search:ClearFocus(); L.refresh() end }
  for name, part in pairs(L.KIT) do L.GG.kit[name] = part end
  L.GG.buildHelpButton(frame)
end

-- What the explainer says about the header, the list, the sets, the slots and the list of other pieces.
L.SORT_WORDS = { rank = "By guild rank", name = "By name", class = "By class", prof = "By profession", level = "By item level" }
table.insert(L.GG.explain, function(add)
  add(GuildyGearOptionsButton, "Sharing and scanner")
  if L.GG.db() and L.GG.db().armory.stamp > 0 then add(L.ui.updated, "Newest armory scan", nil, "RIGHT") end
  add(L.ui.search, "Player or item")
  add(L.ui.switch, "Your raid only")
  for key, button in pairs(L.ui.sorts) do add(button, key == "rank" and L.raidOnly and "By raid group" or L.SORT_WORDS[key]) end
  for i, row in ipairs(L.ui.list) do
    local line = L.lines[i + L.offset]
    if line and line.m then
      add(row, line.m.missing and "No data yet" or "Open player")
      for i, tile in ipairs(row.profs) do
        if L.sortBy == "prof" and tile.prof and L.GG.craftGroups(tile.prof) then add(row, "Set rare crafts", nil, { L.LIST - 47 + 16 * i, 3, 16, 16 }) end
      end
      if L.sortBy == "level" and row.level:GetText() ~= "" then add(row.level, "Average item level", nil, "RIGHT") end
    end
  end
  add(L.ui.count, L.raidOnly and "Players in raid" or "Players shown", nil, "LEFT")
  add(L.ui.skills, "Rare recipes")
  if not L.selected or L.selected.missing then return end
  add(L.ui.build, L.GG.readTalents(L.selected.class, L.selected.talents and L.selected.talents.text) and "Actual talents" or "Estimated spec",
    L.GG.readTalents(L.selected.class, L.selected.talents and L.selected.talents.text) and "actual" or "guess", "LEFT")
  add(L.ui.average, "Average item level", nil, "RIGHT")
  if string.find(L.ui.averageLabel:GetText() or "", "FR", 1, true) then
    L.ui.level = L.ui.level or L.label(L.ui.stage, 11, 0, 0, 100) -- to measure the word after it
    L.ui.level:SetText("   iLvl")
    L.ui.level:Hide()
    local wide, word = L.ui.averageLabel:GetStringWidth(), L.ui.level:GetStringWidth()
    add(L.ui.averageLabel, "Fire resist gear", nil, { 230 - wide, 0, wide - word, 16 })
  end
  if L.ui.accuracy:IsShown() then add(L.ui.accuracy, "Drops without updates") else add(L.ui.source, "You swapped items", nil, "RIGHT") end
  for _, chip in ipairs(L.ui.chips) do
    if chip.build then add(chip, "Popular build", "guess")
    elseif chip.view then add(chip, chip.view.seen and "Actual set" or "Estimated set", chip.view.seen and "actual" or "guess") end
  end
  for i = 1, 19 do
    local row = L.ui.gear[i]
    add(row, row.choices and "Item swap" or row.item and "No other items" or "Nothing known")
    if row.badge.list[1]:IsShown() then add(row, "Item level", nil, { 23, 28, 21, 16 }) end
    if row.enchanted.list[1]:IsShown() then add(row, "Enchanted", nil, { 31, 0, 13, 13 }) end
    if row.item and L.GG.wanted(row.item) then add(row, "On your wishlist", nil, { 0, 28, 16, 16 }) end
    if row.state then add(row, row.state[1] == "Swapped" and "Swapped item" or "Estimated item", row.state[1] ~= "Swapped" and "guess" or nil, { 0, 0, 13, 13 }) end
  end
  local picker = L.ui.picker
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
L.roster = CreateFrame("Frame")
L.roster:RegisterEvent("GROUP_ROSTER_UPDATE")
L.roster:SetScript("OnEvent", function()
  if not L.ui.ready or not L.raidOnly or not L.ui.frame:IsShown() then return end
  L.applyFilter(L.ui.search:GetText())
  L.refresh()
end)

L.open = nil
L.open = function(text)
  if string.lower(text or "") == "options" and L.GG.toggleOptions then
    if not (L.ui.ready and L.ui.frame:IsShown()) then L.open("") end
    L.GG.toggleOptions(true)
    return
  end
  if not L.ui.ready then L.build() end
  text = text or ""
  local target = UnitIsPlayer("target") and L.GG.member(UnitName("target"))
  if text == "" and target and not (L.ui.frame:IsShown() and L.selected == target) then text = target.name end
  if text == "" and L.ui.frame:IsShown() then L.ui.frame:Hide(); return end
  for _, m in ipairs(L.GG.members()) do
    if string.lower(m.name) == string.lower(text) then L.choose(m); text = "" end
  end
  L.ui.guild:SetText("GuildyGear-K5 " .. L.color(L.HUE.soft, L.GG.VERSION) .. "   " .. L.color(L.HUE.soft, L.GG.guildName()))
  L.ui.frame:Show()
  L.ui.search:SetText(text)
  L.ui.showHint(false)
  L.offset = 0
  L.applyFilter(text)
  L.refresh()
end

-- full: other data; otherwise only the status text changed.
function L.GG.changed(full)
  if not L.ui.ready or not L.ui.frame:IsShown() then return end
  if not full then L.refreshStatus(); return end
  if L.selected and not L.selected.missing then -- the same player and set as before, from the new data
    L.nameSets(L.selected)
    local before, m = L.views(L.selected)[L.setIndex], L.GG.member(L.selected.name)
    if m and m ~= L.selected then
      L.nameSets(m)
      L.selected, L.setIndex = m, 1
      for i, view in ipairs(L.views(m)) do if before and view.name == before.name then L.setIndex = i end end
    elseif not m then L.selected, L.setIndex = nil, 1 end
  end
  L.applyFilter(L.ui.search:GetText())
  L.refresh()
end
function L.GG.itemsLoaded() L.GG.changed(true); L.GG.drawCrafts() end

SLASH_GUILDYGEAR1 = "/gg"
SLASH_GUILDYGEAR2 = "/guildygear"
SlashCmdList["GUILDYGEAR"] = L.open

-- Professions on the tooltip of guild members you hover over.
L.watcher = CreateFrame("Frame")
L.watcher:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
L.watcher:SetScript("OnEvent", function()
  if not UnitIsPlayer("mouseover") then return end
  local m = L.GG.member(UnitName("mouseover"))
  if not m or not m.prof[1] then return end
  GameTooltip:AddLine(L.professions(m), 0.6, 0.8, 1)
  GameTooltip:Show()
end)
