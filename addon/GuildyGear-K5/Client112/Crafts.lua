setfenv(1, GuildyGear.env) -- Who can make which rare craft. Players with the addon tell it themselves: their recipes are read when they open a profession's window.
-- For the others it can be ticked by hand; what a player's own addon says counts over that. Sync.lua shares both, CraftPage.lua shows them.
local _, GG = "GuildyGear-K5", GuildyGear

GG.CRAFT_PROFS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring" }
-- The recipe everyone with the profession starts with. When the game says you know it, it can be asked about the rare ones too,
-- without the window.
local FIRST = { Alchemy = 2330, Blacksmithing = 2660, Enchanting = 7418, Engineering = 3918, Leatherworking = 2152, Tailoring = 2963 }
local MOST = 65 -- crafts in a record, so it fits in a message

local groups, bySpell, byName, byItem = {}, {}, {}, {}
for prof, text in pairs(GG.CRAFTS) do
  groups[prof] = {}
  for _, part in ipairs(GG.split(text, ";")) do
    local title, list = string.match(part, "^(.-):(.*)$")
    local group = { title = title }
    for spell, item, enchant, later, needs in string.gmatch(list, "(%d+)%.?(%d*)=?(%d*)(~?)/([%d%*,]*)") do
      local craft = { spell = tonumber(spell), item = tonumber(item), enchant = tonumber(enchant), prof = prof, later = later ~= "", needs = {} }
      for id, many in string.gmatch(needs, "(%d+)%*(%d+)") do craft.needs[_len(craft.needs) + 1] = { tonumber(id), tonumber(many) } end
      group[_len(group) + 1] = craft
      bySpell[craft.spell] = craft
      if craft.item then byItem[craft.item] = byItem[craft.item] == nil and craft or false end -- false: more than one makes it
    end
    groups[prof][_len(groups[prof]) + 1] = group
  end
end

function GG.craftGroups(prof) return groups[prof] end
function GG.craft(spell) return bySpell[spell] end

local function plain(name) return string.lower((string.gsub(name, "%s+", " "))) end -- the game has two spaces in a few
function GG.craftName(craft) return (string.gsub(GetSpellInfo(craft.spell) or "", "%s+", " ")) end
function GG.craftIcon(craft) return craft.item and GG.itemIcon(craft.item) or craft.enchant and GG.enchantIcon(GG.ENCHANTS[craft.enchant] or "") or GetSpellTexture(craft.spell) or "Interface\\Icons\\INV_Misc_QuestionMark" end
function GG.craftLink(craft) return craft.item and "item:" .. craft.item or "spell:" .. craft.spell end

-- What is known ----------------------------------------------------------------------------------------------------
-- db.crafts[name][profession] = { own = { time, crafts }, hand = { time, crafts, who ticked them } }. The crafts are the numbers of their
-- spells in base 36, three characters each.

local function readIds(text)
  local out = {}
  for id in string.gmatch(text or "", "...") do out[tonumber(id, 36) or 0] = true end
  return out
end

local function writeIds(set)
  local out = {}
  for id in pairs(set) do out[_len(out) + 1] = string.sub("00" .. GG.to36(id), -3) end
  table.sort(out)
  return table.concat(out, "", 1, math.min(_len(out), MOST))
end

function GG.craftRecords() -- everything there is, also for Sync.lua
  local db = GG.db()
  db.crafts = db.crafts or {}
  return db.crafts
end

-- What someone can make: a set of spells, "own" or "hand", and the record. Nil when nothing is known.
function GG.craftsOf(name, prof)
  local rec = (GG.craftRecords()[name] or {})[prof]
  if not rec then return nil end
  local kind = rec.own and "own" or "hand"
  local m = GG.member(name)
  if m and m.prof[1] and (m.profAt or 0) > rec[kind][1] then -- they may have dropped it since
    local has = false
    for _, p in ipairs(m.prof) do has = has or p[1] == prof end
    if not has then return nil end
  end
  return readIds(rec[kind][2]), kind, rec[kind]
end

-- Who can make each craft: spell -> { { name =, m =, class =, online =, hand = } }, those who are online first.
function GG.crafters(prof)
  local out = {}
  for name, profs in pairs(GG.craftRecords()) do
    local there = GG.onRoster(name)
    if there and profs[prof] then
      local set, kind = GG.craftsOf(name, prof)
      for spell in pairs(set or {}) do
        out[spell] = out[spell] or {}
        table.insert(out[spell], { name = name, m = GG.member(name), class = there.class, online = there.online and true or false, hand = kind == "hand" })
      end
    end
  end
  for _, list in pairs(out) do
    table.sort(list, function(a, b)
      if a.online ~= b.online then return a.online end
      return a.name < b.name
    end)
  end
  return out
end

-- The names of all rare crafts of a player, for the search box.
function GG.craftWords(name)
  local out = {}
  for prof in pairs(GG.craftRecords()[name] or {}) do
    for spell in pairs(GG.craftsOf(name, prof) or {}) do if bySpell[spell] then out[_len(out) + 1] = GG.craftName(bySpell[spell]) end end
  end
  return table.concat(out, "\n")
end

-- Files a record: { name =, prof =, t =, ids = text, by = who ticked it, or nil from their own game }. True when it is newer than what there was.
function GG.fileCrafts(rec)
  if not groups[rec.prof] or not rec.t or rec.t > GG.now() + 600 or _mod( _len(rec.ids), 3) ~= 0 or _len(rec.ids) > MOST * 3 or string.find(rec.ids, "[^0-9a-z]") then return false end
  local all, kind = GG.craftRecords(), rec.by and "hand" or "own"
  local old = ((all[rec.name] or {})[rec.prof] or {})[kind]
  if old and old[1] >= rec.t then return false end
  all[rec.name] = all[rec.name] or {}
  all[rec.name][rec.prof] = all[rec.name][rec.prof] or {}
  all[rec.name][rec.prof][kind] = { rec.t, rec.ids, rec.by }
  local m = GG.member(rec.name)
  if m then m.search = nil end -- the words for the search box
  if GG.craftsChanged then GG.craftsChanged() end
  return true
end

-- By hand ----------------------------------------------------------------------------------------------------------

function GG.tickCraft(name, craft)
  local set, kind, rec = GG.craftsOf(name, craft.prof)
  if kind == "own" then return end
  set = set or {}
  set[craft.spell] = not set[craft.spell] or nil
  if GG.fileCrafts({ name = name, prof = craft.prof, t = math.max(GG.now(), (rec and rec[1] or 0) + 1), ids = writeIds(set), by = GG.me }) and GG.shareCrafts then
    GG.shareCrafts(name, craft.prof, "hand")
  end
end

-- Your own ---------------------------------------------------------------------------------------------------------

local function mine(prof) return ((GG.craftRecords()[GG.me] or {})[prof] or {}).own end

-- What was found is added to what was known: a filter in the window hides recipes, but nobody forgets one.
local function record(prof, found)
  local old = mine(prof)
  local set = readIds(old and old[2])
  for spell in pairs(found) do set[spell] = true end
  local ids = writeIds(set)
  if old and old[2] == ids then return end
  if GG.fileCrafts({ name = GG.me, prof = prof, t = math.max(GG.now(), (old and old[1] or 0) + 1), ids = ids }) and GG.shareCrafts then GG.shareCrafts(GG.me, prof, "own") end
end

local function names()
  if not next(byName) then for _, craft in pairs(bySpell) do byName[plain(GG.craftName(craft))] = craft end end
  return byName
end

-- The profession's window that is open. Enchanting has a window of its own kind.
local function readWindow(prof, count, info, link)
  if not groups[prof or ""] or count < 1 then return end
  local found, any = {}, false
  for i = 1, count do
    local name, kind = info(i)
    if name and kind ~= "header" then
      any = true
      local craft = names()[plain(name)]
      if not craft then
        local item = tonumber(string.match(link(i) or "", "item:(%d+)"))
        craft = item and byItem[item]
      end
      if craft and craft.prof == prof then found[craft.spell] = true end
    end
  end
  if any then record(prof, found) end
end

local function readTradeSkill()
  readWindow((GetTradeSkillLine()), GetNumTradeSkills(), GetTradeSkillInfo, GetTradeSkillItemLink)
end

local function readCraft()
  readWindow((GetCraftDisplaySkillLine()), GetNumCrafts(), function(i) local name, _, kind = GetCraftInfo(i); return name, kind end, GetCraftItemLink)
end

local function ownProfs() -- the main ones, as far as the skill window shows them
  local out, n = {}, 0
  for i = 1, GetNumSkillLines() do
    local name, header = GetSkillLineInfo(i)
    if not header then for _, known in ipairs(GG.PROFS) do if name == known then out[name] = true; n = n + 1 end end end
  end
  return out, n
end

local function readSpells()
  local have, count = ownProfs()
  for _, prof in ipairs(GG.CRAFT_PROFS) do
    if have[prof] and IsPlayerSpell and IsPlayerSpell(FIRST[prof]) then
      local found = {}
      for _, group in ipairs(groups[prof]) do for _, craft in ipairs(group) do if IsPlayerSpell(craft.spell) then found[craft.spell] = true end end end
      record(prof, found)
    end
    local old = mine(prof)
    if not have[prof] and count == 2 and old and old[2] ~= "" then -- two others, so this one was dropped
      if GG.fileCrafts({ name = GG.me, prof = prof, t = math.max(GG.now(), old[1] + 1), ids = "" }) and GG.shareCrafts then GG.shareCrafts(GG.me, prof, "own") end
    end
  end
  return have
end

function GG.startCrafts() -- once the guild's roster is known
  C_Timer.After(12, function()
    local have, open = readSpells(), {}
    for _, prof in ipairs(GG.CRAFT_PROFS) do if have[prof] and not mine(prof) then open[_len(open) + 1] = prof end end
    if _len(open) > 0 then GG.say("Open " .. table.concat(open, " and ") .. " once to share your rare crafts") end
  end)
end

local waiting = {}
local function soon(key, seconds, run) -- the events come in bursts
  if waiting[key] then return end
  waiting[key] = true
  C_Timer.After(seconds, function() waiting[key] = nil; if GG.started then run() end end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "SKILL_LINES_CHANGED" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
  if event == "SKILL_LINES_CHANGED" then soon("spells", 5, readSpells)
  elseif string.find(event, "^TRADE") then soon("trade", 0.3, readTradeSkill)
  else soon("craft", 0.3, readCraft) end
end)
