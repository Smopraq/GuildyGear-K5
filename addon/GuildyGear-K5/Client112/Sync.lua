setfenv(1, GuildyGear.env) -- Shares what is known with guildmates who have the addon, over the hidden guild addon channel.
--
-- How it goes: at login you say what you have and since when (H). Guildmates send what is newer, and ask for what you have and they
-- don't. After that only changes are sent, when they happen. Before anyone answers they wait 1 to 5 seconds, and whoever hears
-- another answer first stays quiet. Nothing is sent or handled in combat, and nothing runs while there is nothing to do.
--
-- Every message: the lowest protocol that can read it, then scrambled text: 4 characters of checksum, a letter, fields divided by ";".
--   H part;parts;protocol;version;armory stamp;light;reference minute;entries;note time;tick time     entry: name hash 4, own 3, seen 3 (minutes before), s if I can share it
--   S name;time;by;class;race;level;professions;talents;gear;secondary            one record; by is empty when it is their own game
--   G name;hashes                                                                 asks this player for these people
--   W stamp                                                                       asks for the armory data that came after stamp
--   C name;time;by;profession;crafts                                             rare crafts someone can make, see Crafts.lua; by is empty when it is from
--                                                                                 their own game, or else who ticked them
--                                                                                 With profession 0 it is their wishlist, see Wishlist.lua
--   K part;parts;entries                                                          which of those I have    entry: name hash 4, profession 1, o or h, time 6, s or -
--   Q name;entries                                                                asks this player for some of them   entry: name hash 4, profession 1, o or h
--   B id;kind;stamp;base;part;parts;data                                          a big one in parts: A armory data, R many records, C many crafts
--   M id;parts                                                                    asks again for parts that got lost, as "3,7-9"
--   N ranks;time                                                                 which ranks may write guild notes, set by the Guild Leader
--   T ranks;time                                                                 the same for whose ticks of crafts are shared
--   V version                                                                     there is a newer version
-- To stay compatible: never change what a field means. Add fields at the end and new letters freely, older versions skip them.
local _, GG = "GuildyGear-K5", GuildyGear

local PREFIX, READS = "GuildyGear", "2"
GG.PROTOCOL = 2
GG.TRUSTED_RANK = 2       -- armory data and other people's records count from the Guild Leader (0) down to this rank
GG.INTERVALS = { 5, 10, 15, 30, 60 } -- minutes between sending your own changes; the first is the standard one
local BURST, MAX, DATA = 8, 243, 205 -- messages that can go at once, after that one a second; length of a message (the most a 1.12 client can send), and of a part's data
local MANY = 8            -- more records than this go compressed
local PIECE = 12000       -- compressed this much at a time, so the game doesn't stutter
local LEVEL = 1           -- LibDeflate's fastest
local SECRET = "Dead simple, but it keeps the pranksters out"

local deflate = LibStub("LibDeflate")
local after = C_Timer.After
local running = false

local function trusted(name)
  local there = GG.onRoster(name)
  return there ~= nil and there.rank <= GG.TRUSTED_RANK
end
GG.trusted = trusted

local function relays() -- pass on everything, not just what you saw yourself
  if not trusted(GG.me) then return false end
  if GG.settings.relay ~= nil then return GG.settings.relay end
  return GG.hasApp == true
end
GG.relays = relays

local function enabled() return running and GG.settings.sync ~= false end

-- Text -------------------------------------------------------------------------------------------------------------

local function hash(text, size)
  local n = 7
  for i = 1, _len(text) do n = _mod( (n * 31 + string.byte(text, i)), size) end
  return n
end

local function fixed(n, width) return string.sub("0000" .. GG.to36(n), -width) end

local function check(sender, text) return fixed(hash(sender .. text .. SECRET, 1679616), 4) end
local function nameHash(name) return fixed(hash(name, 1679616), 4) end

-- 93 characters: everything printable except the space and "|", which the game doesn't pass on as it is.
local function toIndex(byte) return byte > 124 and byte - 34 or byte - 33 end
local function toChar(index) return string.char(index >= 91 and index + 34 or index + 33) end

local function scramble(text)
  local out, shift = {}, 41
  for i = 1, _len(text) do
    local n = toIndex(string.byte(text, i))
    out[i] = toChar(_mod((n + shift), 93))
    shift = _mod( (shift * 5 + n + 17), 93)
  end
  return table.concat(out)
end

local function unscramble(text)
  local out, shift = {}, 41
  for i = 1, _len(text) do
    local byte = string.byte(text, i)
    if byte < 33 or byte > 126 or byte == 124 then return "" end
    local n = _mod( (toIndex(byte) - shift), 93)
    out[i] = toChar(n)
    shift = _mod( (shift * 5 + n + 17), 93)
  end
  return table.concat(out)
end

-- Other characters, as in the name of an accented player, go as "`" and two hexadecimal digits.
local function escape(text) return (string.gsub(text, "[^!-_a-{}~]", function(c) return string.format("`%02x", string.byte(c)) end)) end
local function unescape(text) return (string.gsub(text, "`(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end

function GG.pack(sender, text)
  text = escape(text)
  return READS .. scramble(check(sender, text) .. text)
end

-- The text of a message, or nil when it isn't one of ours. The second value is true when it needs a newer version.
function GG.unpack(sender, message)
  local reads = string.byte(message) or 0
  if reads < 50 then return nil end
  if reads > 48 + GG.PROTOCOL then return nil, true end
  local text = unscramble(string.sub(message, 2))
  local body = string.sub(text, 5)
  if body == "" or check(sender, body) ~= string.sub(text, 1, 4) then return nil end
  return unescape(body)
end

-- Sending ----------------------------------------------------------------------------------------------------------

local queue, first, last, pumping, tokens, tokensAt, failed = {}, 1, 0, false, BURST, 0, 0
local pump

local function push(text)
  last = last + 1
  queue[last] = text
  if not pumping then pumping = true; after(0, pump) end
end

local function send(text)
  local result = C_ChatInfo.SendAddonMessage(PREFIX, GG.pack(GG.me, text), "GUILD")
  return result ~= false and (type(result) ~= "number" or result == 0)
end

pump = function()
  if first > last then queue, first, last, pumping = {}, 1, 0, false; if GG.changed then GG.changed(false) end return end
  if not enabled() then queue, first, last, pumping = {}, 1, 0, false; return end
  if UnitAffectingCombat("player") then pumping = false; return end -- goes on after the fight
  local now = GetTime()
  tokens, tokensAt = math.min(BURST, tokens + (now - tokensAt)), now
  while tokens >= 1 and first <= last do
    tokens = tokens - 1
    if not send(queue[first]) then -- too much at once, so wait a little; give up when it keeps failing
      failed = failed + 1
      if failed > 20 then queue, first, last, failed = {}, 1, 0, 0 end
      break
    end
    failed = 0
    queue[first] = nil
    first = first + 1
  end
  after(failed > 0 and math.min(60, 3 * failed) or math.max(0.2, 1 - tokens), pump)
end

local function waitThen(run, low, high) after(low + math.random() * (high - low), run) end

-- Blobs: big texts, compressed and in parts ------------------------------------------------------------------------

local sent, receiving = {}, {} -- id -> { parts }, id -> { kind, stamp, base, parts, got, count, from, tries }

local function pushPart(id, part)
  local b = sent[id]
  push(table.concat({ "B" .. id, b.kind, GG.to36(b.stamp), GG.to36(b.base), GG.to36(part), GG.to36(_len(b.parts)), b.parts[part] }, ";"))
end

local function pushBlob(kind, stamp, base, text)
  local out, at = {}, 1
  local function piece()
    out[_len(out) + 1] = deflate:EncodeForPrint(deflate:CompressDeflate(string.sub(text, at, at + PIECE - 1), { level = LEVEL }))
    at = at + PIECE
    if at <= _len(text) then after(0.05, piece); return end
    local data, id, parts = table.concat(out, ":"), nil, {}
    repeat id = fixed(math.random(0, 46655), 3) until not sent[id] and not receiving[id]
    for from = 1, _len(data), DATA do parts[_len(parts) + 1] = string.sub(data, from, from + DATA - 1) end
    sent[id] = { kind = kind, stamp = stamp, base = base, parts = parts }
    for part = 1, _len(parts) do pushPart(id, part) end
    after(_len(parts) + 600, function() sent[id] = nil end) -- long enough to send again what got lost
  end
  piece()
end

local handleBlob -- below

local function complete(id, b)
  receiving[id] = { done = true }
  after(900, function() receiving[id] = nil end)
  local pieces, out = GG.split(table.concat(b.got), ":"), {}
  local function piece()
    local raw = deflate:DecodeForPrint(pieces[_len(out) + 1])
    local text = raw and deflate:DecompressDeflate(raw)
    if not text then return end
    out[_len(out) + 1] = text
    if _len(out) < _len(pieces) then after(0.05, piece) else handleBlob(b, table.concat(out)) end
  end
  piece()
end

local function missing(b) -- "3,7-9"
  local out, from = {}, nil
  for part = 1, b.parts + 1 do
    local gone = part <= b.parts and not b.got[part]
    if gone and not from then from = part end
    if not gone and from then out[_len(out) + 1] = from == part - 1 and from or from .. "-" .. (part - 1); from = nil end
    if _len(out) > 25 then break end
  end
  return table.concat(out, ",")
end

-- Nothing came for a while: ask for the parts that got lost, a few times, less and less often.
local function watch(id, b)
  local wait = 8 * 2 ^ b.tries
  after(wait + math.random() * 4, function()
    if receiving[id] ~= b then return end
    if UnitAffectingCombat("player") or GetTime() - b.at < wait then watch(id, b); return end
    b.tries = b.tries + 1
    local there = GG.onRoster(b.from)
    if b.tries > 5 or not there then receiving[id] = nil; return end
    b.at = GetTime()
    push("M" .. id .. ";" .. missing(b))
    watch(id, b)
  end)
end

-- Records ----------------------------------------------------------------------------------------------------------

local function index(list, value) for i, v in ipairs(list) do if v == value then return i end end return 0 end

local function recordText(name, t, by, seen, gear)
  local own = by == name
  return table.concat({ name, GG.to36(t), own and "" or by, index(GG.CLASSES, seen.class), index(GG.RACES, seen.race), seen.level or 0,
    own and seen.prof or "", own and seen.tal or "", gear, own and seen.second or nil }, ";")
end

local function readRecord(text)
  local f = GG.split(text, ";")
  if _len(f) < 9 or f[1] == "" then return nil end
  local t = tonumber(f[2], 36)
  if not t then return nil end
  return { name = f[1], t = t, by = f[3] == "" and f[1] or f[3], class = GG.CLASSES[tonumber(f[4]) or 0], race = GG.RACES[tonumber(f[5]) or 0],
    level = tonumber(f[6]), prof = f[7], tal = f[8], gear = GG.writeGear(GG.readGear(f[9])), second = f[10] and GG.writeProf(GG.readProf(f[10], GG.SECOND), GG.SECOND) }
end

-- The records I may send about someone: from their own game, and what someone saw. Newer than the two given times.
local function records(name, ownSince, seenSince)
  local seen, out = GG.db().seen[name], {}
  if not seen then return out end
  local all, mine = relays(), name == GG.me
  if (mine or all) and (seen.own or 0) > ownSince + 60 then
    local outfit = GG.lastOutfit(name, name)
    local gear = outfit and outfit[3] or ""
    local text = recordText(name, seen.own, name, seen, gear)
    if _len(escape(text)) > MAX - 6 then -- very long gear: professions and talents go on their own
      out[1] = recordText(name, seen.own, name, seen, "")
      text = recordText(name, seen.own, name, { class = seen.class, race = seen.race, level = seen.level }, gear)
    end
    out[_len(out) + 1] = text
  end
  if not mine then
    local newest = seen.out[1]
    if newest and newest[2] == name then newest = nil end
    if newest and not all and newest[2] ~= GG.me then newest = GG.lastOutfit(name, GG.me) end
    if newest and newest[1] > seenSince + 60 then out[_len(out) + 1] = recordText(name, newest[1], newest[2], seen, newest[3]) end
  end
  return out
end

local function times(name) -- the newest own and seen time I have
  local seen = GG.db().seen[name]
  return seen and seen.own or 0, seen and seen.out[1] and seen.out[1][1] or 0
end

-- What others miss and I can send: name -> { own since, seen since }. Whatever someone else sends first is taken off again.
local wanted, answering, heardBlobAt = {}, false, -100

local function answer()
  answering = false
  if not enabled() or not next(wanted) then wanted = {}; return end
  if GetTime() - heardBlobAt < 4 or UnitAffectingCombat("player") then -- someone is sending a lot right now, that may be the same
    answering = true
    waitThen(answer, 4, 8)
    return
  end
  local list = {}
  for name, since in pairs(wanted) do for _, text in ipairs(records(name, since[1], since[2])) do list[_len(list) + 1] = text end end
  wanted = {}
  table.sort(list)
  if _len(list) > MANY then pushBlob("R", GG.now(), 0, table.concat(list, "\n"))
  else for _, text in ipairs(list) do push("S" .. text) end end
end

local function want(name, own, seen)
  local old = wanted[name]
  if _len(records(name, own, seen)) == 0 then return end
  wanted[name] = { math.min(own, old and old[1] or own), math.min(seen, old and old[2] or seen) }
  if not answering then answering = true; waitThen(answer, 1, 5) end
end

-- Your own changes and inspects: at once, but not more often than the interval.
local outbox, sharing, sharedAt = {}, false, nil

function GG.interval() return math.max(GG.INTERVALS[1], GG.settings.interval or 0) * 60 end

local function flush()
  sharing = false
  if not enabled() then outbox = {}; return end
  for name, since in pairs(outbox) do want(name, since[1], since[2]) end
  outbox = {}
  sharedAt = GetTime()
end

function GG.share(name)
  if not enabled() then return end
  local own, seen = times(name)
  local new = name == GG.me and { own - 61, seen } or { own, seen - 61 }
  outbox[name] = outbox[name] or new
  if sharing then return end
  sharing = true
  after(math.max(0, sharedAt and sharedAt + GG.interval() - GetTime() or 0), flush)
end

-- Who may tell what: a player about themselves, an inspector about whom they inspected, and trusted ranks about everyone.
local held = {}

local function inRange(sender, rec) -- someone who was inspected just now has to be online and in the same zone as the inspector
  if GG.now() - rec.t > 180 then return true end
  local a, b = GG.onRoster(sender), GG.onRoster(rec.name)
  return a and b and b.online ~= false and (a.zone or "") == (b.zone or "")
end

local function accept(sender, rec)
  if not rec or rec.name == GG.me or not GG.onRoster(rec.name) then return end
  if not (sender == rec.name and rec.by == sender or trusted(sender)) then
    if rec.by ~= sender then return end
    if not inRange(sender, rec) then -- the roster can be a little old, so look again when a new one has come in
      if _len(held) < 50 then held[_len(held) + 1] = { sender, rec } end
      GG.askRoster()
      return
    end
  end
  GG.file(rec)
  local since = wanted[rec.name]
  if since then
    if rec.by == rec.name then since[1] = math.max(since[1], rec.t) else since[2] = math.max(since[2], rec.t) end
    if _len(records(rec.name, since[1], since[2])) == 0 then wanted[rec.name] = nil end
  end
end

-- Armory data ------------------------------------------------------------------------------------------------------

local armoryBase, armorySending, askingArmory, armoryHeard = nil, false, false, {} -- armoryHeard: stamp -> when a part of it last came by

local function armoryText(base)
  local armory, names, out = GG.db().armory, {}, {}
  for name in pairs(armory.members) do names[_len(names) + 1] = name end
  table.sort(names)
  local enchants = {}
  for id, text in pairs(armory.enchants) do enchants[_len(enchants) + 1] = id .. "=" .. text end
  out[1], out[2], out[3] = GG.guildName(), table.concat(names, ","), table.concat(enchants, "\t")
  for _, name in ipairs(names) do
    local m = armory.members[name]
    if m[1] > base then out[_len(out) + 1] = GG.to36(m[1]) .. "=" .. m[2] end
  end
  return table.concat(out, "\n")
end

local function sendArmory()
  armorySending = false
  local base, stamp = armoryBase, GG.db().armory.stamp
  armoryBase = nil
  if not base or not enabled() or base >= stamp or GetTime() - (armoryHeard[stamp] or -100) < 30 then return end
  pushBlob("A", stamp, base, armoryText(base))
end

local function offerArmory(base)
  if not relays() or base >= GG.db().armory.stamp then return end
  armoryBase = math.min(base, armoryBase or base)
  if not armorySending then armorySending = true; waitThen(sendArmory, 5, 9) end -- time for others to ask for older ones
end

local function askArmory(stamp)
  if askingArmory then return end
  askingArmory = true
  waitThen(function()
    if not askingArmory then return end -- someone else asked already
    askingArmory = false
    local mine = GG.db().armory.stamp
    if enabled() and stamp > mine and GetTime() - (armoryHeard[stamp] or -100) > 30 then push("W" .. GG.to36(mine)) end
  end, 1, 5)
end

-- Rare crafts ------------------------------------------------------------------------------------------------------
-- A record is known by its key: name hash, place of the profession in GG.PROFS, and o (their own) or h (by hand).

local craftWants, craftAnswering, craftAsks, craftLists = {}, false, {}, {} -- key -> newer than when; sender -> key -> true; sender -> what they have

local function eachCraft(run) -- run(key, record, name, profession, kind)
  for name, profs in pairs(GG.craftRecords()) do
    if GG.onRoster(name) then
      for prof, rec in pairs(profs) do
        local start = nameHash(name) .. index(GG.PROFS, prof)
        if rec.own then run(start .. "o", rec.own, name, prof, "own") end
        if rec.hand then run(start .. "h", rec.hand, name, prof, "hand") end
      end
    end
  end
  for name, rec in pairs(GG.wishRecords()) do -- a wishlist goes along as profession 0
    if GG.onRoster(name) then run(nameHash(name) .. "0o", rec, name, nil, "own") end
  end
end

local function mayTick(name) local there = GG.onRoster(name); return there ~= nil and GG.mayTick(there.rank) end

local function mayShareCraft(name, kind, rec)
  if kind == "own" and name == GG.me then return true end
  if kind == "hand" and rec[3] == GG.me then return mayTick(GG.me) end
  return trusted(GG.me) and GG.settings.relay ~= false
end

local function craftText(name, prof, kind, rec) return table.concat({ name, GG.to36(rec[1]), kind == "hand" and rec[3] or "", index(GG.PROFS, prof), rec[2] }, ";") end

local function answerCrafts()
  craftAnswering = false
  if not enabled() then craftWants = {}; return end
  if GetTime() - heardBlobAt < 4 or UnitAffectingCombat("player") then
    craftAnswering = true
    waitThen(answerCrafts, 4, 8)
    return
  end
  local list = {}
  eachCraft(function(key, rec, name, prof, kind)
    if craftWants[key] and rec[1] > craftWants[key] and mayShareCraft(name, kind, rec) then list[_len(list) + 1] = craftText(name, prof, kind, rec) end
  end)
  craftWants = {}
  table.sort(list)
  if _len(list) > MANY then pushBlob("C", GG.now(), 0, table.concat(list, "\n")) else for _, text in ipairs(list) do push("C" .. text) end end
end

local function wantCraft(key, since)
  craftWants[key] = math.min(since, craftWants[key] or since)
  if not craftAnswering then craftAnswering = true; waitThen(answerCrafts, 1, 5) end
end

local craftOut = {}
function GG.shareCrafts(name, prof, kind) -- your own change: several ticks go as one
  local id = name .. prof .. kind
  if craftOut[id] or not enabled() then return end
  craftOut[id] = true
  after(4, function()
    craftOut[id] = nil
    local rec = ((GG.craftRecords()[name] or {})[prof] or {})[kind]
    if enabled() and rec and mayShareCraft(name, kind, rec) then push("C" .. craftText(name, prof, kind, rec)) end
  end)
end

local wishesOut = false
function GG.shareWishes() -- several items go as one
  if wishesOut or not enabled() then return end
  wishesOut = true
  after(4, function()
    wishesOut = false
    if enabled() then push("C" .. craftText(GG.me, nil, "own", GG.wishRecords()[GG.me])) end
  end)
end

local function takesCraft(sender, name, kind, by) -- a player about themselves, a picked rank about others, and trusted ranks about everyone
  if name == GG.me and kind == "own" then return false end
  return trusted(sender) or kind == "own" and sender == name or kind == "hand" and (by == nil or by == sender) and mayTick(sender)
end

local function acceptCraft(sender, f)
  local name, t, by, prof = f[1], GG.from36(f[2]), f[3] ~= "" and f[3] or nil, GG.PROFS[tonumber(f[4]) or 0]
  local wishes = f[4] == "0" and not by
  if not f[5] or not (prof or wishes) or not GG.onRoster(name) or not takesCraft(sender, name, by and "hand" or "own", by) then return end
  if wishes then GG.fileWishes(name, t, f[5]) else GG.fileCrafts({ name = name, t = t, by = by, prof = prof, ids = f[5] }) end
  local key = nameHash(name) .. f[4] .. (by and "h" or "o")
  if craftWants[key] then craftWants[key] = math.max(craftWants[key], t) end
  for _, ask in pairs(craftAsks) do if ask[key] and ask[key] <= t then ask[key] = nil end end
end

local CATALOGUE = 17 -- entries in a message

local function helloCrafts()
  local entries = {}
  eachCraft(function(key, rec, name, _, kind) entries[_len(entries) + 1] = key .. string.sub("000000" .. GG.to36(rec[1]), -6) .. (mayShareCraft(name, kind, rec) and "s" or "-") end)
  table.sort(entries)
  local parts = math.max(1, math.ceil(_len(entries) / CATALOGUE))
  for part = 1, parts do push("K" .. part .. ";" .. parts .. ";" .. table.concat(entries, "", (part - 1) * CATALOGUE + 1, math.min(_len(entries), part * CATALOGUE))) end
end

local function readCatalogue(sender, f)
  local part, parts = tonumber(f[1]), tonumber(f[2])
  if not part or not parts or part < 1 or part > parts or parts > 60 then return end
  local list = craftLists[sender]
  if not list then
    list = { has = {}, got = {}, n = 0 }
    craftLists[sender] = list
    after(math.min(parts, 15) + 2, function() -- the other parts are in by then
      craftLists[sender] = nil
      if not enabled() then return end
      local ask, any = {}, false
      local mine = {}
      eachCraft(function(key, rec, name, _, kind)
        mine[key] = rec[1]
        local has = list.has[key]
        if (name ~= sender or kind == "hand") and mayShareCraft(name, kind, rec) and rec[1] > (has and has[1] or 0) and (has or list.n >= parts) then wantCraft(key, has and has[1] or 0) end
      end)
      local names = {}
      for name in pairs(GG.rosterNames()) do names[nameHash(name)] = name end
      for key, has in pairs(list.has) do
        local name, kind = names[string.sub(key, 1, 4)], string.sub(key, 6) == "o" and "own" or "hand"
        if has[2] and name and has[1] > (mine[key] or 0) and takesCraft(sender, name, kind) then ask[key], any = has[1], true end
      end
      if not any then return end
      craftAsks[sender] = ask
      waitThen(function()
        craftAsks[sender] = nil
        if not enabled() then return end
        local out = {}
        for key in pairs(ask) do out[_len(out) + 1] = key end
        table.sort(out)
        for i = 1, _len(out), 35 do push("Q" .. sender .. ";" .. table.concat(out, "", i, math.min(_len(out), i + 34))) end
      end, 1, 5)
    end)
  end
  if not list.got[part] then list.got[part], list.n = true, list.n + 1 end
  for key, t, flag in string.gmatch(f[3] or "", "(%w%w%w%w%d[oh])(%w%w%w%w%w%w)([s%-])") do list.has[key] = { GG.from36(t), flag == "s" } end
end

handleBlob = function(b, text)
  local lines = GG.split(text, "\n")
  if b.kind == "R" then
    for _, line in ipairs(lines) do accept(b.from, readRecord(line)) end
  elseif b.kind == "C" then
    for _, line in ipairs(lines) do acceptCraft(b.from, GG.split(line, ";")) end
  elseif b.kind == "A" and trusted(b.from) and lines[1] == GG.guildName() and _len(lines) >= 3 then
    local list, enchants = {}, {}
    for id, enchant in string.gmatch(lines[3], "(%d+)=([^\t]+)") do enchants[tonumber(id)] = enchant end
    for i = 4, _len(lines) do
      local stamp, member = string.match(lines[i], "^([0-9a-z]+)=(.+)$")
      if stamp then list[string.match(member, "^[^;]*")] = { tonumber(stamp, 36), member } end
    end
    if b.stamp > GG.db().armory.stamp and not GG.fileArmory(b.stamp, list, GG.split(lines[2], ","), enchants) then
      armoryHeard[b.stamp] = nil
      askArmory(b.stamp)
    end
  end
end

-- What a rank may do (see mayRank in Live.lua): only the Guild Leader changes that. The trusted ranks pass it on when the Guild Leader isn't there.
local LETTER = { notes = "N", ticks = "T" }
local offering, sharingRanks, ranksHeard = {}, {}, { notes = 0, ticks = 0 }

local function pushRanks(what) push(LETTER[what] .. GG.db()[what].ranks .. ";" .. GG.to36(GG.db()[what].at)) end

local function offerRanks(what, at) -- at: how new what someone else has is
  local mine = GG.db()[what]
  if offering[what] or not mine or mine.at <= at or not trusted(GG.me) then return end
  offering[what], ranksHeard[what] = true, 0
  waitThen(function()
    offering[what] = false
    if enabled() and ranksHeard[what] < GG.db()[what].at then pushRanks(what) end
  end, 1, 5)
end

function GG.setRank(what, rank, on)
  if not GG.isLeader() or rank < 1 or rank > 9 then return end
  local db, ranks = GG.db(), ""
  for i = 1, 9 do if i == rank and on or i ~= rank and GG.mayRank(what, i) then ranks = ranks .. i end end
  db[what] = db[what] or { at = 0 }
  db[what].ranks, db[what].at = ranks, math.max(GG.now(), db[what].at + 1)
  if sharingRanks[what] then return end
  sharingRanks[what] = true
  after(3, function() sharingRanks[what] = false; if enabled() then pushRanks(what) end end) -- several clicks, one message
end

local function readRanks(what, sender, f)
  local at, db = GG.from36(f[2]), GG.db()
  if not trusted(sender) or not string.find(f[1], "^[1-9]*$") or at > GG.now() + 600 then return end
  ranksHeard[what] = math.max(ranksHeard[what], at)
  db[what] = db[what] or { ranks = "", at = 0 }
  if at <= db[what].at or GG.isLeader() and GG.onRoster(sender).rank ~= 0 then return end
  db[what].ranks, db[what].at = f[1], at
  if GG.drawOptions then GG.drawOptions() end
end

-- Hello ------------------------------------------------------------------------------------------------------------

local ENTRIES = 16 -- a message

local function hello(light)
  local db, now = GG.db(), GG.now()
  local all, entries = relays(), {}
  local function ago(t) return fixed(t and t > 0 and math.min(46655, math.max(0, math.floor((now - t) / 60))) or 46655, 3) end
  if not light then
    for name, seen in pairs(db.seen) do
      if GG.onRoster(name) then
        local newest = seen.out[1]
        local mine = name == GG.me or all or newest and newest[2] == GG.me
        entries[_len(entries) + 1] = nameHash(name) .. ago(seen.own) .. ago(newest and newest[1]) .. (mine and "s" or "-")
      end
    end
    table.sort(entries)
  end
  local parts = math.max(1, math.ceil(_len(entries) / ENTRIES))
  for part = 1, parts do
    push("H" .. table.concat({ part, parts, GG.PROTOCOL, GG.VERSION, GG.to36(db.armory.stamp), light and 1 or 0, GG.to36(math.floor(now / 60)),
      table.concat(entries, "", (part - 1) * ENTRIES + 1, math.min(_len(entries), part * ENTRIES)), GG.to36(db.notes and db.notes.at or 0), GG.to36(db.ticks and db.ticks.at or 0) }, ";"))
  end
end

local function isNewer(a, b)
  local x, y = GG.split(a or "", "."), GG.split(b or "", ".")
  for i = 1, math.max(_len(x), _len(y)) do
    local p, q = tonumber(x[i]) or 0, tonumber(y[i]) or 0
    if p ~= q then return p > q end
  end
  return false
end

local LATEST_DAYS = 14 -- a newer version nobody has any more is forgotten after this
local told, tellVersion = false, false
local function newer(version)
  if version and not string.find(version, "^%d+%.%d[%d.]*$") then return end
  if version and not isNewer(GuildyGearDB.latest, version) then GuildyGearDB.latest, GuildyGearDB.latestAt = version, GG.now() end
  if told then return end
  told = true
  GG.say("|cffff8c33Update needed|r" .. (version and ": " .. version .. " is out, you have " .. GG.VERSION or ""))
end

function GG.checkLatest() -- at login: still behind the newest version seen in the guild?
  local all = GuildyGearDB
  if all.latest and isNewer(all.latest, GG.VERSION) and GG.now() - (all.latestAt or 0) < LATEST_DAYS * 86400 then newer(all.latest)
  else all.latest, all.latestAt = nil, nil end
end

local hellos = {} -- sender -> what they have, until all parts are in
local asks = {}   -- sender -> name -> true

local function readHello(sender, f)
  local part, parts, stamp, light, minute = tonumber(f[1]), tonumber(f[2]), GG.from36(f[5]), f[6] == "1", GG.from36(f[7])
  if not part or not parts or parts > 60 then return end
  if part == 1 then
    if isNewer(f[4], GG.VERSION) then newer(f[4])
    elseif isNewer(GG.VERSION, f[4]) and not tellVersion then
      tellVersion = true
      waitThen(function() if tellVersion then tellVersion = false; if enabled() then push("V" .. GG.VERSION) end end end, 1, 5)
    end
    if trusted(sender) and stamp > GG.db().armory.stamp and stamp < GG.now() + 86400 then askArmory(stamp) end
    offerArmory(stamp)
    if f[9] then offerRanks("notes", GG.from36(f[9])) end
    if f[10] then offerRanks("ticks", GG.from36(f[10])) end
  end
  if light then return end
  local h = hellos[sender]
  if not h or h.minute ~= minute then h = { minute = minute, n = 0, has = {} }; hellos[sender] = h end
  h.n = h.n + 1
  for key, own, seen, flag in string.gmatch(f[8] or "", "(%w%w%w%w)(%w%w%w)(%w%w%w)([s%-])") do
    local function at(text) local n = GG.from36(text); return n < 46655 and (minute - n) * 60 or 0 end
    h.has[key] = { at(own), at(seen), flag == "s" }
  end
  if h.n > 1 then return end
  after(math.min(parts, 15) + 1, function() -- the other parts are in by then
    hellos[sender] = nil
    if not enabled() then return end
    local all = trusted(sender)
    for name in pairs(GG.db().seen) do
      local has = h.has[nameHash(name)]
      -- Without all parts it's not certain what they have, so then only what they do mention counts.
      if name ~= sender and (has or h.n >= parts) then want(name, has and has[1] or 0, has and has[2] or 0) end
    end
    local list = {}
    for name in pairs(GG.rosterNames()) do
      local has = h.has[nameHash(name)]
      if has and has[3] and name ~= GG.me and name ~= sender then
        local own, seen = times(name)
        if all and has[1] > own + 60 or has[2] > seen + 60 then list[_len(list) + 1] = name end
      end
    end
    if _len(list) == 0 then return end
    local ask = {}
    for _, name in ipairs(list) do ask[nameHash(name)] = name end
    asks[sender] = ask
    waitThen(function()
      asks[sender] = nil
      if not enabled() then return end
      local out = {}
      for key, name in pairs(ask) do
        local own, seen = times(name)
        local has = h.has[key]
        if all and has[1] > own + 60 or has[2] > seen + 60 then out[_len(out) + 1] = key end
      end
      table.sort(out)
      for i = 1, _len(out), 50 do push("G" .. sender .. ";" .. table.concat(out, "", i, math.min(_len(out), i + 49))) end
    end, 1, 5)
  end)
end

-- Receiving --------------------------------------------------------------------------------------------------------

local READ = {}
READ.H = readHello

function READ.S(sender, f) accept(sender, readRecord(table.concat(f, ";"))) end

function READ.N(sender, f) readRanks("notes", sender, f) end
function READ.T(sender, f) readRanks("ticks", sender, f) end

function READ.C(sender, f) acceptCraft(sender, f) end
READ.K = readCatalogue

function READ.Q(_, f)
  for key in string.gmatch(f[2] or "", "%w%w%w%w%d[oh]") do
    if craftAsks[f[1]] then craftAsks[f[1]][key] = nil end -- someone else asked for it already
    if f[1] == GG.me then wantCraft(key, 0) end
  end
end

function READ.V(_, f)
  if not isNewer(GG.VERSION, f[1]) then tellVersion = false end
  if isNewer(f[1], GG.VERSION) then newer(f[1]) end
end

function READ.G(_, f)
  for key in string.gmatch(f[2] or "", "%w%w%w%w") do
    if asks[f[1]] then asks[f[1]][key] = nil end -- someone else asked for it already
    if f[1] == GG.me then
      for name in pairs(GG.db().seen) do if nameHash(name) == key then want(name, 0, 0) end end
    end
  end
end

function READ.W(_, f)
  local stamp = GG.from36(f[1])
  if stamp <= GG.db().armory.stamp then askingArmory = false end
  offerArmory(stamp)
end

function READ.B(sender, f)
  local id, kind, stamp, base, part, parts, data = f[1], f[2], GG.from36(f[3]), GG.from36(f[4]), GG.from36(f[5]), GG.from36(f[6]), f[7]
  if not data or part < 1 or part > parts or parts > 3000 then return end
  if kind == "A" then
    if not trusted(sender) then return end
    if armoryBase and base <= armoryBase and stamp >= GG.db().armory.stamp then armoryBase = nil end -- they are answering it
    if stamp <= GG.db().armory.stamp or base > GG.db().armory.stamp then return end
    armoryHeard[stamp] = GetTime()
  elseif kind == "R" or kind == "C" then heardBlobAt = GetTime()
  else return end
  id = sender .. id
  local b = receiving[id]
  if b and b.done then return end
  if not b then
    b = { kind = kind, stamp = stamp, parts = parts, got = {}, count = 0, from = sender, tries = 0, at = GetTime() }
    receiving[id] = b
    watch(id, b)
  end
  b.at = GetTime()
  if not b.got[part] and parts == b.parts then
    b.got[part], b.count = data, b.count + 1
    if b.count == parts then complete(id, b) end
  end
  if GG.changed then GG.changed(false) end
end

local lost = {} -- parts asked for again, once for everyone who misses them
function READ.M(_, f)
  local id = f[1]
  -- The id carries the sender's name in front, so two senders can use the same one.
  if string.sub(id, 1, _len(GG.me)) ~= GG.me then return end
  id = string.sub(id, _len(GG.me) + 1)
  local b = sent[id]
  if not b then return end
  if not lost[id] then
    lost[id] = {}
    after(3, function()
      local parts = lost[id]
      lost[id] = nil
      if not sent[id] then return end
      for part = 1, _len(b.parts) do if parts[part] then pushPart(id, part) end end
    end)
  end
  for from, to in string.gmatch(f[2] or "", "(%d+)%-?(%d*)") do
    from = tonumber(from)
    for part = from, math.min(tonumber(to) or from, _len(b.parts)) do lost[id][part] = true end
  end
end

local inbox, reading = {}, false

local function readInbox()
  if UnitAffectingCombat("player") then reading = false; return end
  for _ = 1, 15 do
    local item = table.remove(inbox, 1)
    if not item then break end
    local text, tooNew = GG.unpack(item[1], item[2])
    if tooNew then newer() end
    local read = text and READ[string.sub(text, 1, 1)]
    if read and enabled() then read(item[1], GG.split(string.sub(text, 2), ";")) end
  end
  if _len(inbox) > 0 then after(0.05, readInbox) else reading = false end
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event, prefix, message, channel, sender)
  if not running then return end
  if event == "CHAT_MSG_ADDON" then
    sender = GG.short(sender)
    if prefix ~= PREFIX or channel ~= "GUILD" or not sender or sender == GG.me or not GG.onRoster(sender) then return end
    if _len(inbox) < 3000 then inbox[_len(inbox) + 1] = { sender, message } end
  elseif event == "GUILD_ROSTER_UPDATE" and _len(held) > 0 then
    local list = held
    held = {}
    for _, item in ipairs(list) do if inRange(item[1], item[2]) then accept(item[1], item[2]) end end
  end
  if UnitAffectingCombat("player") then return end
  if _len(inbox) > 0 and not reading then reading = true; after(0, readInbox) end
  if first <= last and not pumping then pumping = true; after(0, pump) end
end)

-- For the bottom of the window.
function GG.syncStatus()
  if GG.settings.sync == false then return "Sync off" end
  for _, b in pairs(receiving) do
    if not b.done and b.kind == "A" then return "Receiving " .. math.floor(100 * b.count / b.parts) .. "%" end
  end
  if last - first >= 10 then return "Sending " .. (last - first + 1) end
  return ""
end

function GG.startSync()
  C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  running = true
  local db = GG.db()
  local light = db.helloAt and GG.now() - db.helloAt < 600 -- a /reload: they know what I have
  after(8 + math.random() * 4, function()
    if not enabled() then return end
    if not light then db.helloAt = GG.now() end
    hello(light)
    if not light then for _, text in ipairs(records(GG.me, 0, 0)) do push("S" .. text) end end
    if light then return end
    for what in pairs(LETTER) do if db[what] and db[what].at > 0 and trusted(GG.me) then pushRanks(what) end end
    helloCrafts()
  end)
end
