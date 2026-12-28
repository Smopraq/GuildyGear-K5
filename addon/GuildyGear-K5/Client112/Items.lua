setfenv(1, GuildyGear.env) -- Items, looked up from the game itself: name, quality, level, and everything the tooltip says an item gives.
-- Nothing about items ships with the addon, except how many pieces a set bonus needs (GameData.lua).
local ADDON, GG = "GuildyGear-K5", GuildyGear
GuildyGear = GG

GG.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version") or "?"

-- Name, quality and level ------------------------------------------------------------------------------------------
-- An item the client hasn't loaded yet is asked for, a few at a time, and the window is drawn again when it is there.

local SLICE = 25 -- items asked for per tenth of a second
local cache, asked, queue, loading, reported = {}, {}, {}, false, false

local function load()
  for _ = 1, SLICE do
    local id = table.remove(queue)
    if not id then break end
    GetItemInfo(id) -- asks the server when the client doesn't know it
  end
  if _len(queue) > 0 then C_Timer.After(0.1, load) else loading = false end
end

local function report() -- once for everything that came in shortly after each other
  if reported then return end
  reported = true
  C_Timer.After(0.3, function()
    reported = false
    if GG.itemsLoaded then GG.itemsLoaded() end
  end)
end

-- { name, quality, item level, equip slot, class, subclass }, with loading = true while the game doesn't know it.
function GG.item(id)
  local known = cache[id]
  if known then return known end
  local name, _, quality, level, _, _, _, _, equip, _, _, class, subclass = GetItemInfo(id)
  if name then
    known = { name, quality or 1, level or 0, equip, class, subclass }
    cache[id] = known
    return known
  end
  if not asked[id] or GetTime() - asked[id] > 30 then
    asked[id] = GetTime()
    queue[_len(queue) + 1] = id
    if not loading then loading = true; C_Timer.After(0, load) end
  end
  return { "Item " .. id, 1, 0, loading = true }
end

function GG.itemIcon(id)
  return GetItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function GG.twoHanded(id)
  local _, _, _, equip = GetItemInfoInstant(id)
  return equip == "INVTYPE_2HWEAPON"
end

-- A gear entry is { item id, enchant text, random suffix, true when the item is a guess, enchant number }.
function GG.itemLink(g, plain)
  local enchant = not plain and g[5] and g[5] > 0 and g[5] < 10000 and g[5] or ""
  return "item:" .. g[1] .. ":" .. enchant .. ":::::" .. ((g[3] or 0) ~= 0 and g[3] or "")
end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, id, success)
  if not id or not asked[id] or cache[id] then return end
  if success == false then cache[id] = { "Item " .. id, 1, 0 } end -- doesn't exist here
  report()
end)

-- What an item gives -----------------------------------------------------------------------------------------------
-- Read from its tooltip, as codes such as { "str", 17 }. Stats.lua says what the codes mean.

local N = "([+-]?%d+%.?%d*)"
local RULES = {
  { N .. " Armor", "ar" }, { N .. " Block", "bv" },
  { N .. " Attack Power", "ap" }, { "Increases melee and ranged attack power by " .. N, "ap" }, { N .. " ranged Attack Power", "rap" },
  { N .. " Attack Power in Cat, Bear, and Dire Bear forms only", "fap" },
  { "Improves your chance to get a critical strike by " .. N .. "%%", "cr" }, { "Improves your chance to hit by " .. N .. "%%", "hit" },
  { "Improves your chance to get a critical strike with spells by " .. N .. "%%", "scr" }, { "Improves your chance to hit with spells by " .. N .. "%%", "shit" },
  { "Increases damage and healing done by magical spells and effects by up to " .. N, "sp" },
  { "Increases healing done by spells and effects by up to " .. N, "heal" },
  { "Increases your spell damage by up to " .. N .. " and your healing by up to " .. N, "sd", "heal" },
  { "Decreases the magical resistances of your spell targets by " .. N, "pen" },
  { "Restores " .. N .. " mana per 5 sec", "mpf" }, { "Restores " .. N .. " health per 5 sec", "hpf" }, { "Restores " .. N .. " mana every sec", "mps" },
  { "Increased Defense " .. N, "def" }, { "Defense " .. N .. "%. Consider yourself.*", "def" },
  { "Increases your chance to dodge an attack by " .. N .. "%%", "dod" }, { "Increases your chance to parry an attack by " .. N .. "%%", "par" },
  { "Increases your chance to block attacks with a shield by " .. N .. "%%", "blo" }, { "Increases the block value of your shield by " .. N, "bv" },
  { "Increases Defense by " .. N .. ", Shadow resistance by " .. N .. " and your normal health regeneration by " .. N, "def", "rsh", "hpf" },
  { N .. " Weapon Damage", "wd" }, { N .. " All Resistances", "rall" },
  -- as random suffixes say it: "of Sorcery", "of Healing", "of Concentration", "of Regeneration", "of Eluding", "of Blocking"
  { N .. " Damage and Healing Spells", "sp" }, { N .. " Healing Spells", "heal" }, { N .. " mana every 5 sec", "mpf" }, { N .. " health every 5 sec", "hpf" },
  { N .. "%% Dodge", "dod" }, { N .. "%% Block", "blo" },
}
local RESISTANCES = { "rfi", "rna", "rfr", "rsh", "rar" }
for name, code in pairs({ Strength = "str", Agility = "agi", Stamina = "sta", Intellect = "int", Spirit = "spi", ["Fire Resistance"] = "rfi",
  ["Nature Resistance"] = "rna", ["Frost Resistance"] = "rfr", ["Shadow Resistance"] = "rsh", ["Arcane Resistance"] = "rar" }) do
  RULES[_len(RULES) + 1] = { N .. " " .. name, code }
end
for name, code in pairs({ Fire = "dfi", Nature = "dna", Frost = "dfr", Shadow = "dsh", Arcane = "dar", Holy = "dho" }) do
  RULES[_len(RULES) + 1] = { "Increases damage done by " .. name .. " spells and effects by up to " .. N, code }
  RULES[_len(RULES) + 1] = { N .. " " .. name .. " Spell Damage", code } -- "of Shadow Wrath"
end
for name, code in pairs({ Axes = "kax", ["Two%-handed Axes"] = "kta", Swords = "ksw", ["Two%-handed Swords"] = "kts", Maces = "kma", ["Two%-handed Maces"] = "ktm",
  Daggers = "kda", Bows = "kbo", Guns = "kgu", Crossbows = "kcr", ["Fist Weapons"] = "kfi", Staves = "kst" }) do
  RULES[_len(RULES) + 1] = { "Increased " .. name .. " " .. N, code }
end
for _, rule in ipairs(RULES) do rule[1] = "^" .. rule[1] .. "%.?$" end

local function plainStat(text) -- the codes of one line, or nil when it isn't a plain stat
  for _, rule in ipairs(RULES) do
    local a, b, c = string.match(text, rule[1])
    if a then
      if rule[2] == "rall" then
        local out = {}
        for i, code in ipairs(RESISTANCES) do out[i] = { code, tonumber(a) } end
        return out
      end
      if rule[2] == "mps" then return { { "mpf", tonumber(a) * 5 } } end
      local out = { { rule[2], tonumber(a) } }
      if rule[3] then out[2] = { rule[3], tonumber(b) } end
      if rule[4] then out[3] = { rule[4], tonumber(c) } end
      return out
    end
  end
end

-- lines: the tooltip's texts without the name. setId: to know which bonus is which. classes: who may wear it, when that is said.
function GG.readTooltip(lines, setId)
  local out = { codes = {}, effects = {}, weapon = {} }
  local set
  for _, line in ipairs(lines) do
    line = strtrim((string.gsub(line, "%s+", " ")))
    local name, size = string.match(line, "^(.+) %(%d+/(%d+)%)$")
    if name then
      set = { id = setId or name, name = name, size = tonumber(size), bonuses = {} }
      out.set = set
    elseif set then
      local pieces, text = string.match(line, "^%((%d+)%) Set ?: ?(.+)$")
      text = text or string.match(line, "^Set ?: ?(.+)$") -- a bonus you have yourself comes without its number
      if text then
        local at = _len(set.bonuses) + 1
        pieces = tonumber(pieces) or tonumber(string.sub(GG.SET_PIECES[setId or 0] or "", at, at)) or set.size
        set.bonuses[at] = { pieces, text, plainStat(text) or {} }
      end
    else
      local low, high = string.match(line, "^(%d+) %- (%d+) ?%a* Damage$")
      if not low then low = string.match(line, "^(%d+) ?%a* Damage$") end
      out.classes = out.classes or string.match(line, "^Classes: (.+)$")
      local speed, dps = string.match(line, "^Speed (%d+%.?%d*)$"), string.match(line, "^%((%d+%.?%d*) damage per second%)$")
      if low then out.weapon.wmin, out.weapon.wmax = tonumber(low), tonumber(high or low)
      elseif speed then out.weapon.wsp = tonumber(speed)
      elseif dps then out.weapon.dps = tonumber(dps)
      else
        local codes = plainStat((string.gsub(line, "^Equip: ", "")))
        if codes then for _, c in ipairs(codes) do out.codes[_len(out.codes) + 1] = c end
        elseif string.find(line, "^Equip: .") or string.find(line, "^Use: .") or string.find(line, "^Chance on hit: .") or string.find(line, "^%+ ?%d+ %- %d+ %a+ Damage$") then
          out.effects[_len(out.effects) + 1] = line
        end
      end
    end
  end
  return out
end

local tip
local function tooltipLines(link)
  if not tip then tip = CreateFrame("GameTooltip", "GuildyGearScan", nil, "GameTooltipTemplate") end
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip:ClearLines()
  tip:SetHyperlink(link)
  local out = {}
  for i = 2, tip:NumLines() do
    for _, side in ipairs({ "Left", "Right" }) do
      local text = _G["GuildyGearScanText" .. side .. i]
      text = text and (side == "Left" or text:IsShown()) and text:GetText()
      if text then for part in string.gmatch(text, "[^\n]+") do out[_len(out) + 1] = part end end
    end
  end
  tip:Hide()
  return out
end

-- Effect texts can come in a moment after the item itself, and how long that takes isn't known. So every tooltip is read again
-- a few times, further and further apart, each counted from its own first read; the window is drawn again when one says more.
local AGAIN = { 0.5, 1.5, 4, 10 } -- seconds after the first read
local scans, unsure, checking = {}, {}, false
local NOTHING = { codes = {}, effects = {}, weapon = {}, loading = true }

local function readItem(g)
  local lines = tooltipLines(GG.itemLink(g, true))
  local setId = select(16, GetItemInfo(g[1]))
  return table.concat(lines, "\n"), GG.readTooltip(lines, setId and setId > 0 and setId or nil)
end

local function check()
  checking = false
  local now, changed, left, read = GetTime(), false, false, 0
  for key, scan in pairs(unsure) do
    if read < 80 and now - scan.at >= AGAIN[scan.tries + 1] then -- not all in one frame when there are many
      local text, data = readItem(scan.gear)
      read, scan.tries = read + 1, scan.tries + 1
      if text ~= scan.text then scan.text, scan.data, changed = text, data, true end
    end
    if AGAIN[scan.tries + 1] then left = true else unsure[key] = nil end
  end
  if left then checking = true; C_Timer.After(0.25, check) end
  if changed then report() end
end

function GG.scan(g)
  local key = g[1] .. ":" .. (g[3] or 0)
  local scan = scans[key]
  if scan then return scan.data end
  if GG.item(g[1]).loading then return NOTHING end
  scan = { gear = g, tries = 0, at = GetTime() }
  scan.text, scan.data = readItem(g)
  scans[key], unsure[key] = scan, scan
  if not checking then checking = true; C_Timer.After(0.25, check) end
  return scan.data
end

function GG.fireOf(g)
  local n = 0
  for _, c in ipairs(GG.scan(g).codes) do if c[1] == "rfi" then n = n + c[2] end end
  return n
end

-- What an enchant does. One that isn't in Enchants.lua is read from the game, as the line it adds to the item it is on.
local learned = {}
function GG.enchantText(enchant, item)
  if enchant == 0 then return "" end
  local text = GG.ENCHANTS[enchant] or learned[enchant]
  if text then return text end
  if enchant < 10000 and not GG.item(item).loading then
    local without = {}
    for _, line in ipairs(tooltipLines("item:" .. item)) do without[line] = true end
    for _, line in ipairs(tooltipLines("item:" .. item .. ":" .. enchant)) do
      if not without[line] then learned[enchant] = line; return line end
    end
  end
  return "Enchanted"
end
