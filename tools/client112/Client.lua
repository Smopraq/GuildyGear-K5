-- What the addon uses of the 1.14 client, made for the 1.12 client. Only that client loads this file and the ones beside it.
-- The files beside it are the addon's own, turned into Lua 5.0 by tools/port112.py; they see the game through GuildyGear.env, so nothing here
-- changes anything for the game itself or for other addons. Data.lua has what this client can't tell about items and spells.
-- A client that has it all by itself (a 1.14 one that would load this after all) keeps its own.
local G = getfenv(0)
local inside = { __index = G } -- and at the end of this file: what the addon makes global is
local env = setmetatable({}, inside)
GuildyGear = { env = env }

local floor, strlen, strsub, strfind = math.floor, string.len, string.sub, string.find

-- Lua --------------------------------------------------------------------------------------------------------------

local function len(x) -- #x
  if type(x) == "string" then return strlen(x) end
  if x[1] == nil then return 0 end
  local low, high = 1, 2
  while x[high] ~= nil do low = high; high = high * 2 end
  while high - low > 1 do
    local middle = floor((low + high) / 2)
    if x[middle] ~= nil then low = middle else high = middle end
  end
  return low
end
env._len = len
function env._mod(a, b) return a - floor(a / b) * b end

local libraries = {} -- the addon's own, because another addon's LibStub can have a LibDeflate this client can't run
env.LibStub = setmetatable({ GetLibrary = function(_, name) return libraries[name] end,
  NewLibrary = function(_, name) libraries[name] = libraries[name] or {}; return libraries[name] end }, { __call = function(_, name) return libraries[name] end })

if G.C_Timer then inside.__newindex = G; return end
env._G = env

local function copy(from) local out = {} for k, v in pairs(from) do out[k] = v end return out end
env.string, env.table, env.math = copy(string), copy(table), copy(math)
local S, T = env.string, env.table

function S.find(s, pattern, from, plain)
  if from and from > strlen(s) + 1 then return nil end
  return strfind(s, pattern, from or 1, plain)
end
function S.match(s, pattern, from)
  local at, to, a, b, c, d, e, f, g, h, i = S.find(s, pattern, from)
  if not at then return nil end
  if a == nil then return strsub(s, at, to) end
  return a, b, c, d, e, f, g, h, i
end
S.gmatch = string.gfind
function S.gsub(s, pattern, by, most)
  local list = by
  if type(by) == "table" then by = function(c) return list[c] or c end end
  if most then return string.gsub(s, pattern, by, most) end
  return string.gsub(s, pattern, by)
end
local byte = string.byte
function S.byte(s, i, j)
  i = i or 1
  if not j or j == i then return byte(s, i) end
  if j < i then return end
  if j - i == 1 then return byte(s, i), byte(s, j) end
  if j - i == 7 then return byte(s, i), byte(s, i + 1), byte(s, i + 2), byte(s, i + 3), byte(s, i + 4), byte(s, i + 5), byte(s, i + 6), byte(s, j) end
  local out = {}
  for at = i, math.min(j, strlen(s)) do out[at - i + 1] = byte(s, at) end
  return env.unpack(out)
end
S.char = string.char

-- This Lua keeps the size of a table apart, and it is wrong as soon as something is added without table.insert. So it is counted each time.
function T.insert(t, at, value)
  local n = len(t)
  if value == nil then t[n + 1] = at; return end
  for i = n, at, -1 do t[i + 1] = t[i] end
  t[at] = value
end
function T.remove(t, at)
  local n = len(t)
  if n == 0 then return nil end
  at = at or n
  local out = t[at]
  for i = at, n do t[i] = t[i + 1] end
  return out
end
function T.sort(t, before) table.setn(t, len(t)); table.sort(t, before) end
function T.concat(t, between, from, to)
  from, to = from or 1, to or len(t)
  if to < from then return "" end
  return table.concat(t, between or "", from, to)
end
function env.unpack(t, from, to)
  from, to = from or 1, to or len(t)
  if from == 1 then table.setn(t, to); return unpack(t) end
  local out = {}
  for i = from, to do out[i - from + 1] = t[i] end
  table.setn(out, to - from + 1)
  return unpack(out)
end
function env.select(n, ...)
  if n == "#" then return arg.n end
  local out = { n = arg.n - n + 1 }
  for i = n, arg.n do out[i - n + 1] = arg[i] end
  return unpack(out)
end
function env.strtrim(s) return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")) end

-- Time and events --------------------------------------------------------------------------------------------------

local driver = CreateFrame("Frame")
local timers, count, due, dueAt = {}, 0, {}, 1
local order = 0
env.C_Timer = { After = function(seconds, run)
  order, count = order + 1, count + 1
  timers[count] = { GetTime() + seconds, order, run }
end }
local after = env.C_Timer.After

local function runTimers()
  if not due[dueAt] then
    if count == 0 then return end
    due, dueAt = {}, 1
    local now, i, n = GetTime(), 1, 0
    while i <= count do
      if timers[i][1] <= now then
        n = n + 1
        due[n] = timers[i]
        timers[i] = timers[count]
        timers[count] = nil
        count = count - 1
      else i = i + 1 end
    end
    if n > 1 then T.sort(due, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end) end
  end
  while due[dueAt] do -- an error in one leaves the rest for the next frame
    dueAt = dueAt + 1
    due[dueAt - 1][3]()
  end
end

-- Events this client doesn't have, or not in the same way. The driver hears its own ones and tells the addon's frames.
local listeners = { GET_ITEM_INFO_RECEIVED = {}, GROUP_ROSTER_UPDATE = {}, PLAYER_EQUIPMENT_CHANGED = {}, INSPECT_READY = {}, BAG_UPDATE_DELAYED = {}, MODIFIER_STATE_CHANGED = {}, GUILD_ROSTER_UPDATE = {} }
local info = {} -- frame -> { native =, scripts =, parent =, kids =, level =, strata =, hosts =, focus = }
local function emit(event, a, b)
  for _, frame in ipairs(listeners[event]) do
    local run = info[frame].scripts.OnEvent
    if run then run(frame, event, a, b) end
  end
end

local on = {}
local bagsAsked, muted = false, 0
local have -- what is in the bags and worn, until something changes
function on.RAID_ROSTER_UPDATE() emit("GROUP_ROSTER_UPDATE") end
on.PARTY_MEMBERS_CHANGED = on.RAID_ROSTER_UPDATE
function on.UNIT_INVENTORY_CHANGED(unit) if unit == "player" then have = nil; emit("PLAYER_EQUIPMENT_CHANGED") end end
function on.GUILD_ROSTER_UPDATE() if GetTime() >= muted then emit("GUILD_ROSTER_UPDATE") end end

-- Groups, the guild and addon messages -----------------------------------------------------------------------------

function env.IsInRaid() return GetNumRaidMembers() > 0 end
function env.GetNumGroupMembers()
  local raid, party = GetNumRaidMembers(), GetNumPartyMembers()
  return raid > 0 and raid or party > 0 and party + 1 or 0
end
function env.UnitGUID(unit) return UnitName(unit) end -- no numbers here, and a name is enough within a guild

-- The roster only has who is online unless the guild window's box for that is ticked. It is ticked for a moment, and put back.
local function wholeRoster(run)
  local all = GetGuildRosterShowOffline()
  if not all then muted = GetTime() + 0.5; SetGuildRosterShowOffline(true) end
  run()
  if not all then SetGuildRosterShowOffline(false) end
end
local roster = {}
function env.GetNumGuildMembers()
  roster = {}
  wholeRoster(function()
    for i = 1, GetNumGuildMembers(true) or 0 do
      local name, rankName, rank, level, class, zone, note, officer, online, status = GetGuildRosterInfo(i)
      if name then table.insert(roster, { name, rankName, rank, level, class, zone, note, officer, online and true or false, status or 0, string.upper(class or "") }) end
    end
  end)
  return table.getn(roster)
end
function env.GetGuildRosterInfo(i) local r = roster[i] if r then return r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11] end end
function env.GuildRosterSetPublicNote(i, text)
  local name = roster[i] and roster[i][1]
  wholeRoster(function()
    for at = 1, GetNumGuildMembers(true) or 0 do if name and GetGuildRosterInfo(at) == name then GuildRosterSetPublicNote(at, text); return end end
  end)
end

env.C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function(prefix, text, channel) SendAddonMessage(prefix, text, channel); return true end }

-- Items and spells -------------------------------------------------------------------------------------------------
-- This client only knows items it has seen, and asking the server for others can end the connection. So they come from Data.lua.

local D -- Data.lua, loaded after this file
local SLOTS = { "HEAD", "NECK", "SHOULDER", "BODY", "CHEST", "WAIST", "LEGS", "FEET", "WRIST", "HAND", "FINGER", "TRINKET", "WEAPON", "SHIELD", "RANGED", "CLOAK", "2HWEAPON", "BAG",
  "TABARD", "ROBE", "WEAPONMAINHAND", "WEAPONOFFHAND", "HOLDABLE", "AMMO", "THROWN", "RANGEDRIGHT", "QUIVER", "RELIC" }

local function split(text)
  local out, n, from = {}, 0, 1
  while true do
    local at = strfind(text, "|", from, true)
    n = n + 1
    out[n] = strsub(text, from, (at or 0) - 1)
    if not at then return out, n end
    from = at + 1
  end
end

local read = {}
local function itemOf(id) -- { name, quality, level, slot, class, subclass, icon, set, lines = }
  if read[id] ~= nil then return read[id] end
  local text = GuildyGear.data.items[id]
  if not text then return nil end
  local f, n = split(text)
  local slot = tonumber(f[4])
  local item = { f[1], tonumber(f[2]), tonumber(f[3]), SLOTS[slot] and "INVTYPE_" .. SLOTS[slot] or "", tonumber(f[5]), tonumber(f[6]), "Interface\\Icons\\" .. f[7], tonumber(f[8]), lines = {} }
  for i = 9, n do
    local shared = strsub(f[i], 1, 1) == "#" and tonumber(strsub(f[i], 2))
    item.lines[i - 8] = shared and GuildyGear.data.lines[shared] or f[i]
  end
  read[id] = item
  return item
end

local function idOf(link) return tonumber(link) or tonumber(S.match(link or "", "item:(%d+)")) end

local asked = {}
function env.GetItemInfo(link)
  local id = idOf(link)
  local item = id and itemOf(id)
  if item then return item[1], "item:" .. id .. ":0:0:0", item[2], item[3], 0, "", "", 1, item[4], item[7], 0, item[5], item[6], 0, 0, item[8] end
  if not id then return nil end
  local name, known, quality, level, type, subtype, stack, equip, icon = GetItemInfo(id)
  if name then return name, known, quality, 0, level, type, subtype, stack, equip, icon, 0 end
  if not asked[id] then asked[id] = true; after(0.2, function() emit("GET_ITEM_INFO_RECEIVED", id, false) end) end
end
function env.GetItemInfoInstant(link)
  local id = idOf(link)
  local item = id and itemOf(id)
  if item then return id, "", "", item[4], item[7], item[5], item[6] end
end
function env.GetItemIcon(id)
  local item = itemOf(id)
  if item then return item[7] end
  local _, _, _, _, _, _, _, _, icon = GetItemInfo(id)
  return icon
end

local function spellOf(id) local text = GuildyGear.data.spells[id] if text then return split(text) end end
function env.GetSpellInfo(id) local spell = spellOf(id) if spell then return spell[1], nil, "Interface\\Icons\\" .. spell[2] end end
function env.GetSpellTexture(id) local spell = spellOf(id) return spell and "Interface\\Icons\\" .. spell[2] end

-- What you have. The bank can only be looked into while it is open, so what was in it is remembered.
local function countBag(bag, into)
  for slot = 1, GetContainerNumSlots(bag) or 0 do
    local id = idOf(GetContainerItemLink(bag, slot))
    if id then
      local _, many = GetContainerItemInfo(bag, slot)
      into[id] = (into[id] or 0) + math.max(1, math.abs(many or 1))
    end
  end
end
local function bankKey() return UnitName("player") .. "-" .. (GetRealmName() or "") end
local bankOpen = false
local function readBank()
  if not GuildyGearDB then return end
  local there = {}
  countBag(-1, there)
  for bag = 5, 10 do countBag(bag, there) end
  GuildyGearDB.bank = GuildyGearDB.bank or {}
  GuildyGearDB.bank[bankKey()] = there
end
function env.GetItemCount(id, bank)
  if not have then
    have = {}
    for bag = 0, 4 do countBag(bag, have) end
    for slot = 1, 19 do
      local worn = idOf(GetInventoryItemLink("player", slot))
      if worn then have[worn] = (have[worn] or 0) + 1 end
    end
  end
  local kept = bank and GuildyGearDB and GuildyGearDB.bank and GuildyGearDB.bank[bankKey()]
  return (have[id] or 0) + (kept and kept[id] or 0)
end
function on.BAG_UPDATE()
  have = nil
  if bagsAsked then return end
  bagsAsked = true
  after(0.3, function()
    bagsAsked = false
    if bankOpen then readBank() end
    emit("BAG_UPDATE_DELAYED")
  end)
end
function on.BANKFRAME_OPENED() bankOpen = true; on.BAG_UPDATE() end
function on.BANKFRAME_CLOSED() bankOpen = false end
on.PLAYERBANKSLOTS_CHANGED = on.BAG_UPDATE

-- Frames -----------------------------------------------------------------------------------------------------------
-- Within a layer this client doesn't keep an order, and the addon's surfaces need one. So a frame gets a few empty frames of its own
-- that lie on each other, each with four steps of the order. Which level the game gives all these is worked out in arrange().

local LAYERS, STEPS = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }, { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }
local OWN = 14 -- the place of the frame itself: that of the texts, which lie on everything else in it
local frames, crooked = {}, false
local natives = {}

local function native(frame, kind) -- the client's own functions for this kind of frame
  if not natives[kind] then
    local list = {}
    for _, name in ipairs({ "SetScript", "RegisterEvent", "CreateTexture", "CreateFontString", "SetFrameLevel", "SetFrameStrata", "GetPoint", "SetVerticalScroll", "SetScrollChild", "SetScale" }) do list[name] = frame[name] end
    natives[kind] = list
  end
  return natives[kind]
end

local function arrange()
  crooked = false
  local used, levels = {}, {}
  for _, frame in ipairs(frames) do
    local i = info[frame]
    used[i.strata] = used[i.strata] or {}
    used[i.strata][i.level * 16 + OWN] = true
    for place in pairs(i.hosts) do used[i.strata][i.level * 16 + place] = true end
  end
  for strata, list in pairs(used) do
    local sorted, n = {}, 0
    for place in pairs(list) do n = n + 1; sorted[n] = place end
    T.sort(sorted)
    levels[strata] = {}
    for at, place in ipairs(sorted) do levels[strata][place] = at end
  end
  for _, frame in ipairs(frames) do -- a frame before the ones in it, because it takes those along
    local i = info[frame]
    i.native.SetFrameLevel(frame, levels[i.strata][i.level * 16 + OWN])
    for place, host in pairs(i.hosts) do host:SetFrameLevel(levels[i.strata][i.level * 16 + place]) end
  end
end

local function setShown(self, on) if on then self:Show() else self:Hide() end end
local function setGrey(self, on) return self.greyOf(self, on and 1 or nil) end

-- This client draws no letter larger than 32 pixels on the screen: a larger text stays that small. So such a text gets the largest font that
-- is still drawn whole and is stretched to its size. The client forgets the stretching when something else about the text changes.
local ceilings, sized, probe = {}, {}, nil

local function ceiling(font, scale) -- the largest size that is drawn whole at this scale; nil when that can't be told
  local key = font .. S.format("%.3f", scale)
  if ceilings[key] then return ceilings[key] end
  if not probe then
    local frame = CreateFrame("Frame", nil, UIParent)
    probe = frame:CreateFontString(nil, "OVERLAY")
    probe:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    probe:SetHeight(40)
    probe:SetAlpha(0)
    probe.frame = frame
  end
  probe.frame:SetScale(scale / UIParent:GetEffectiveScale())
  local most, last = nil, 0
  for size = 6, 40 do
    probe:SetFont(font, size)
    if not probe:GetFont() then return nil end
    probe:SetText("HHHHHHHHHH")
    local width = probe:GetStringWidth() or 0
    if width > last + 0.01 then most, last = size, width end
  end
  probe:SetText("")
  ceilings[key] = most and most - 1 -- the last one that grew can be cut off already
  return ceilings[key]
end

local function fitText(text) -- the font and the stretching for the size it should have
  local f = text.sizing
  if not f.size then return end
  f.scale = text:GetParent():GetEffectiveScale()
  local most = ceiling(f.font, f.scale)
  if most and f.size > most then
    f.native.SetFont(text, f.font, most)
    f.native.SetTextHeight(text, f.size)
    f.high = true
  else
    if f.high then f.native.SetTextHeight(text, f.size) end
    f.native.SetFont(text, f.font, f.size)
    f.high = false
  end
end

local function sizeable(text)
  local own = { SetFont = text.SetFont, SetTextHeight = text.SetTextHeight }
  text.sizing = { native = own }
  sized[len(sized) + 1] = text
  function text:SetFont(font, size)
    self.sizing.font, self.sizing.size = font, size
    fitText(self)
  end
  for _, name in ipairs({ "SetText", "SetTextColor", "SetJustifyH", "SetWidth", "SetHeight", "SetShadowColor", "SetShadowOffset" }) do
    local run = text[name]
    text[name] = function(self, ...)
      run(self, unpack(arg))
      if self.sizing.high then own.SetTextHeight(self, self.sizing.size) end
    end
  end
end

local F = {} -- what the addon's frames do in another way than this client's
F.SetShown = setShown
function F:GetScript(event) return info[self].scripts[event] end
function F:SetScript(event, run)
  local i = info[self]
  i.scripts[event] = run
  if i.kept[event] then return end
  if not run then i.native.SetScript(self, event, nil); return end
  if event == "OnEvent" then
    i.native.SetScript(self, event, function() if i.scripts.OnEvent then i.scripts.OnEvent(self, G.event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9) end end)
  else i.native.SetScript(self, event, function() if i.scripts[event] then i.scripts[event](self, arg1, arg2, arg3) end end) end
end
function F:RegisterEvent(event)
  if listeners[event] then table.insert(listeners[event], self) else info[self].native.RegisterEvent(self, event) end
end
function F:CreateTexture(name, layer, from, sub)
  local i = info[self]
  local step = LAYERS[layer or "ARTWORK"] * 16 + (sub or 0) + 8
  local place = floor(step / 4)
  local host = place == OWN and self or i.hosts[place]
  if not host then
    host = CreateFrame("Frame", nil, self)
    host:SetAllPoints(self)
    host:SetFrameStrata(i.strata)
    i.hosts[place], crooked = host, true
  end
  local texture = i.native.CreateTexture(host, name, STEPS[step - place * 4 + 1])
  texture.SetShown, texture.greyOf, texture.SetDesaturated = setShown, texture.SetDesaturated, setGrey
  return texture
end
function F:CreateFontString(name, layer)
  local text = info[self].native.CreateFontString(self, name, layer)
  text.SetShown = setShown
  sizeable(text)
  return text
end
function F:SetScale(scale)
  info[self].native.SetScale(self, scale)
  for _, text in ipairs(sized) do if text.sizing.size and text.sizing.scale ~= text:GetParent():GetEffectiveScale() then fitText(text) end end
end
function F:GetFrameLevel() return info[self].level end
function F:SetFrameLevel(level)
  local by = level - info[self].level
  if by == 0 then return end
  local function move(frame)
    local i = info[frame]
    i.level = i.level + by
    for _, kid in ipairs(i.kids) do move(kid) end
  end
  move(self)
  crooked = true
end
function F:SetFrameStrata(strata)
  local i = info[self]
  i.strata = strata
  i.native.SetFrameStrata(self, strata)
  for _, host in pairs(i.hosts) do host:SetFrameStrata(strata) end
  for _, kid in ipairs(i.kids) do kid:SetFrameStrata(strata) end
  crooked = true
end
function F:GetPoint(n) return info[self].native.GetPoint(self, n or 1) end

local function dress(frame, kind, parent)
  local up = info[parent or 0]
  local i = { native = native(frame, kind), scripts = {}, kept = {}, kids = {}, hosts = {}, level = up and up.level + 1 or 1, strata = up and up.strata or "MEDIUM" }
  info[frame] = i
  if up then table.insert(up.kids, frame) end
  table.insert(frames, frame)
  crooked = true
  for name, run in pairs(F) do frame[name] = run end
  if kind == "EditBox" then
    for event, focus in pairs({ OnEditFocusGained = true, OnEditFocusLost = false }) do
      local event, focus = event, focus
      i.kept[event] = true
      i.native.SetScript(frame, event, function() i.focus = focus; if i.scripts[event] then i.scripts[event](frame) end end)
    end
    function frame:HasFocus() return i.focus == true end
  elseif kind == "ScrollFrame" then
    function frame:SetScrollChild(child) i.native.SetScrollChild(self, child); crooked = true end
    function frame:SetVerticalScroll(y) self:UpdateScrollChildRect(); i.native.SetVerticalScroll(self, y) end
  end
  return frame
end

-- Tooltips ---------------------------------------------------------------------------------------------------------

local WHITE, GREEN = { 1, 1, 1 }, { 0.12, 1, 0 }
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, WHITE, GREEN, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 }, { 0.9, 0.8, 0.5 } }
local PLACES = { ["Head"] = 1, ["Neck"] = 1, ["Shoulder"] = 1, ["Shirt"] = 1, ["Chest"] = 1, ["Waist"] = 1, ["Legs"] = 1, ["Feet"] = 1, ["Wrist"] = 1, ["Hands"] = 1, ["Finger"] = 1, ["Trinket"] = 1, ["Back"] = 1,
  ["One-Hand"] = 1, ["Two-Hand"] = 1, ["Main Hand"] = 1, ["Off Hand"] = 1, ["Ranged"] = 1, ["Tabard"] = 1, ["Relic"] = 1, ["Thrown"] = 1 }
local TYPES = { ["Cloth"] = 1, ["Leather"] = 1, ["Mail"] = 1, ["Plate"] = 1, ["Shield"] = 1, ["Axe"] = 1, ["Bow"] = 1, ["Gun"] = 1, ["Mace"] = 1, ["Polearm"] = 1, ["Sword"] = 1, ["Staff"] = 1, ["Fist Weapon"] = 1,
  ["Dagger"] = 1, ["Thrown"] = 1, ["Crossbow"] = 1, ["Wand"] = 1, ["Fishing Pole"] = 1, ["Libram"] = 1, ["Idol"] = 1, ["Totem"] = 1 }

-- item id, enchant and random suffix of either kind of link: "item:id:enchant:suffix:unique" here, "item:id:enchant:gem:gem:gem:gem:suffix:..." there
local function linkParts(link)
  local f, n, text = {}, 0, S.match(link or "", "item:([%-%d:]+)")
  if not text then return nil end
  for part in string.gfind(text .. ":", "([^:]*):") do n = n + 1; f[n] = tonumber(part) or 0 end
  return f[1], f[2] or 0, math.abs(n <= 4 and f[3] or f[7] or 0)
end

local function itemLines(id, enchant, suffix) -- without the name
  local item, out, n = itemOf(id), {}, 0
  if not item then return out end
  local more = suffix ~= 0 and GuildyGear.data.suffixes[suffix]
  local function addSuffix()
    local f, many = split(more)
    for i = 2, many do n = n + 1; out[n] = f[i] end
    more = nil
  end
  local extra = enchant ~= 0 and GuildyGear.ENCHANTS and GuildyGear.ENCHANTS[enchant]
  for _, line in ipairs(item.lines) do
    if line == "<Random enchantment>" and more then addSuffix()
    else
      if strfind(line, "^Durability") or strfind(line, "^Requires") or strfind(line, "^Classes") or strfind(line, "^Equip:") then
        if more then addSuffix() end
        if extra then n = n + 1; out[n] = extra; extra = nil end
      end
      n = n + 1
      out[n] = line
    end
  end
  if more then addSuffix() end
  if extra then out[n + 1] = extra end
  return out
end

-- The tooltip the addon reads an item's stats from. It is never seen, so it is only its lines.
local function reader(name)
  local tip, lines = {}, {}
  function tip:SetOwner() end
  function tip:ClearLines() for i = 1, len(lines) do rawset(env, name .. "TextLeft" .. (i + 1), nil) end lines = {} end
  function tip:Hide() end
  function tip:NumLines() return len(lines) + 1 end
  function tip:SetHyperlink(link)
    self:ClearLines()
    local id, enchant, suffix = linkParts(link)
    lines = itemLines(id, enchant, suffix)
    for i, line in ipairs(lines) do
      local text = line
      rawset(env, name .. "TextLeft" .. (i + 1), { GetText = function() return text end, IsShown = function() return true end })
    end
  end
  return tip
end

function env.CreateFrame(kind, name, parent)
  if kind == "GameTooltip" then return reader(name) end
  return dress(CreateFrame(kind, name, parent), kind, parent)
end

local byName
local function named(real) -- the item a tooltip is about by its first line, for where this client gives no link
  local text = G[real:GetName() .. "TextLeft1"]
  text = text and text:GetText()
  if not text then return nil end
  if not byName then
    byName = {}
    for id, line in pairs(GuildyGear.data.items) do
      local item = strsub(line, 1, strfind(line, "|", 1, true) - 1)
      if not byName[item] or byName[item] > id then byName[item] = id end
    end
  end
  return byName[text] and "item:" .. byName[text] .. ":0:0:0"
end

local LINKS = { -- what puts an item on a tooltip -> which item
  SetBagItem = function(bag, slot) return GetContainerItemLink(bag, slot) end,
  SetInventoryItem = function(unit, slot) return GetInventoryItemLink(unit, slot) end,
  SetHyperlink = function(link) return strfind(link, "item:") and link end,
  SetLootItem = function(slot) return GetLootSlotLink(slot) end,
  SetLootRollItem = function(id) return GetLootRollItemLink(id) end,
  SetMerchantItem = function(i) return GetMerchantItemLink(i) end,
  SetAuctionItem = function(kind, i) return GetAuctionItemLink(kind, i) end,
  SetQuestItem = function(kind, i) return GetQuestItemLink(kind, i) end,
  SetQuestLogItem = function(kind, i) return GetQuestLogItemLink(kind, i) end,
  SetTradeSkillItem = function(i, part) if part then return GetTradeSkillReagentItemLink(i, part) end return GetTradeSkillItemLink(i) end,
  SetCraftItem = function(i, part) return GetCraftReagentItemLink(i, part) end,
  SetTradePlayerItem = function(i) return GetTradePlayerItemLink(i) end,
  SetTradeTargetItem = function(i) return GetTradeTargetItemLink(i) end,
  SetAction = named, SetBuybackItem = named, SetInboxItem = named, SetSendMailItem = named, SetAuctionSellItem = named,
}

local shown -- the item on the game's own tooltip, for a shift click on it

local function tooltip(real)
  local state, tip = { icons = {} }, {}
  local owns = {} -- the client's own functions
  local function clear()
    if state.count then for i = 1, state.count do state.icons[i]:Hide() end end
    state.link, state.count = nil, 0
    if state.cleared then state.cleared(tip) end
  end
  local function linkNow() -- by name only when someone asks, because that takes some looking
    if type(state.link) == "function" then state.link = state.link() end
    return state.link
  end
  local function filled(link)
    state.link = link
    if not link or not state.filled then return end
    local before = real:NumLines()
    state.filled(tip)
    if real:NumLines() > before then real:Show() end
  end
  for name, link in pairs(LINKS) do
    local link, own = link, real[name]
    if own then
      owns[name] = own
      real[name] = function(self, ...)
        clear()
        local back = { own(self, unpack(arg)) }
        if link == named then filled(function() return named(real) end)
        else
          local ok, found = pcall(link, unpack(arg))
          filled(ok and found or nil)
        end
        return back[1], back[2], back[3]
      end
    end
  end
  for _, name in ipairs({ "SetOwner", "ClearLines" }) do
    local own, name = real[name], name
    owns[name] = own
    real[name] = function(self, ...)
      clear()
      if name == "SetOwner" then state.owner = arg[1] end
      return own(self, unpack(arg))
    end
  end

  -- What the addon does with it.
  for _, name in ipairs({ "SetOwner", "ClearLines", "Show", "Hide", "NumLines", "IsShown", "SetText" }) do
    local name = name
    tip[name] = function(_, a, b, c, d) return real[name](real, a, b, c, d) end
  end
  function tip:Show() real:Show() end
  function tip:Hide() real:Hide() end
  function tip:AddLine(text, r, g, b, wrap)
    if r then real:AddLine(text, r, g, b, wrap and 1 or nil) else real:AddLine(text) end
  end
  function tip:AddDoubleLine(left, right, ...) -- a picture at the start of a line is put there by hand
    local _, _, picture, size, rest = strfind(left, "^|T(.-):(%d+)|t%s*(.*)$")
    real:AddDoubleLine(picture and "      " .. rest or left, right, unpack(arg))
    local line = picture and G[real:GetName() .. "TextLeft" .. real:NumLines()]
    if not line then return end
    state.count = (state.count or 0) + 1
    local icon = state.icons[state.count] or real:CreateTexture(nil, "ARTWORK")
    state.icons[state.count] = icon
    icon:SetTexture(picture)
    icon:SetWidth(tonumber(size))
    icon:SetHeight(tonumber(size))
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", line, "LEFT", 0, 0)
    icon:Show()
  end
  function tip:GetOwner() return state.owner end
  function tip:GetItem()
    local link = linkNow()
    local id = idOf(link)
    if id then return (env.GetItemInfo(id)), link end
  end
  function tip:HookScript(event, run)
    if event == "OnTooltipSetItem" then state.filled = run elseif event == "OnTooltipCleared" then state.cleared = run end
  end

  local function draw(id, enchant, suffix)
    local item, lines = itemOf(id), itemLines(id, enchant, suffix)
    if not item then real:AddLine("Item " .. id, 1, 1, 1); return end
    local color, more = QUALITY[item[2]] or WHITE, suffix ~= 0 and GuildyGear.data.suffixes[suffix]
    real:AddLine(item[1] .. (more and " " .. strsub(more, 1, (strfind(more, "|", 1, true) or 0) - 1) or ""), color[1], color[2], color[3])
    local i = 1
    while lines[i] do
      local line, follow = lines[i], lines[i + 1]
      if follow and (PLACES[line] and TYPES[follow] or strfind(line, "Damage$") and strfind(follow, "^Speed ")) then
        real:AddDoubleLine(line, follow, 1, 1, 1, 1, 1, 1)
        i = i + 2
      else
        local c = (strfind(line, "^Equip:") or strfind(line, "^Use:") or strfind(line, "^Chance on hit:") or enchant ~= 0 and line == GuildyGear.ENCHANTS[enchant]) and GREEN or WHITE
        if strfind(line, "^%(%d+%) Set") or strfind(line, "^Set ?:") then c = QUALITY[0] end
        real:AddLine(line, c[1], c[2], c[3], 1)
        i = i + 1
      end
    end
  end
  function tip:SetHyperlink(link)
    local id, enchant, suffix = linkParts(link)
    if id then
      local short = "item:" .. id .. ":" .. enchant .. ":" .. suffix .. ":0"
      if GetItemInfo(id) then real:SetHyperlink(short); return end
      clear()
      owns.ClearLines(real)
      draw(id, enchant, suffix)
      filled(short)
      return
    end
    local spell = tonumber(S.match(link, "^spell:(%d+)"))
    local done = pcall(owns.SetHyperlink, real, "enchant:" .. spell) -- any spell goes this way here
    if done and real:NumLines() > 0 then return end
    local text = spellOf(spell)
    if not text then return end
    owns.ClearLines(real)
    real:AddLine(text[1], 1, 1, 1)
    for i = 3, len(text) do real:AddLine(text[i], 1, 0.82, 0, 1) end
  end
  if real == G.GameTooltip then shown = linkNow end
  return setmetatable(tip, { __index = function(_, name) error("GuildyGear: no " .. tostring(name) .. " on a tooltip here") end })
end
env.GameTooltip, env.ItemRefTooltip = tooltip(GameTooltip), tooltip(ItemRefTooltip)

-- Hooks ------------------------------------------------------------------------------------------------------------

local function hook(name, run)
  local old = G[name]
  if type(old) ~= "function" then return false end
  G[name] = function(...)
    local back = { old(unpack(arg)) }
    run(unpack(arg))
    return back[1], back[2], back[3]
  end
  return true
end

-- A shift click on an item goes through one function there, here every window has its own.
local CLICKS = { "ContainerFrameItemButton_OnClick", "PaperDollItemSlotButton_OnClick", "BankFrameItemButtonGeneric_OnClick", "LootFrameItem_OnClick", "MerchantItemButton_OnClick", "InspectPaperDollItemSlotButton_OnClick",
  "QuestItem_OnClick", "QuestRewardItem_OnClick", "QuestLogRewardItem_OnClick", "BrowseButton_OnClick" }
local BUTTONS = { TradeSkillSkillIcon = 0, TradeSkillReagent = 8, CraftReagent = 8, ["BrowseButton%dItem"] = 8, ["BidButton%dItem"] = 9, ["AuctionsButton%dItem"] = 9,
  ["TradePlayerItem%dItemButton"] = 7, ["TradeRecipientItem%dItemButton"] = 7 } -- those that do it by themselves, and how many there are
local linked, hooked = nil, {}
local function clicked() if IsShiftKeyDown() then local link = shown() if link then linked(link) end end end
local function hookClicks()
  if not linked then return end
  for _, name in ipairs(CLICKS) do if not hooked[name] then hooked[name] = hook(name, clicked) end end
  for name, many in pairs(BUTTONS) do
    for i = math.min(many, 1), many do
      local button = G[many == 0 and name or strfind(name, "%", 1, true) and string.format(name, i) or name .. i]
      if button and not hooked[button] then
        hooked[button] = true
        local old = button:GetScript("OnClick")
        button:SetScript("OnClick", function() if old then old() end clicked() end)
      end
    end
  end
end
on.ADDON_LOADED = hookClicks -- some windows load later

function env.hooksecurefunc(name, run)
  if name == "ChatEdit_InsertLink" then
    linked = run
    hook("SetItemRef", function(link) if IsShiftKeyDown() then run(link) end end)
    hookClicks()
  elseif name == "NotifyInspect" then
    hook(name, function(unit)
      run(unit)
      local who = UnitName(unit)
      after(0.5, function() emit("INSPECT_READY", who) end) -- this client doesn't say when; what it has is looked at until it stays the same
    end)
  else hook(name, run) end
end

-- ------------------------------------------------------------------------------------------------------------------

local alt = false
driver:SetScript("OnUpdate", function()
  local now = IsAltKeyDown() and true or false
  if now ~= alt then alt = now; emit("MODIFIER_STATE_CHANGED") end
  runTimers()
  if crooked then arrange() end
end)
for event in pairs(on) do driver:RegisterEvent(event) end
driver:SetScript("OnEvent", function() on[event](arg1) end)
inside.__newindex = G
