setfenv(1, GuildyGear.env) -- What is known about the guild, and how it is put together: gear seen in the game (own gear, inspects) laid over armory data.
-- Newest wins, and gear that was really seen wins over sets that were put together from what someone owns.
local _, GG = "GuildyGear-K5", GuildyGear

local KEEP, OUTFITS, SETS = 30 * 86400, 4, 6 -- how long outfits stay, how many of them a player, and how many sets are shown
GG.KEEP = KEEP
GG.PROFS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring" }
GG.SECOND = { "Cooking", "First Aid", "Fishing" } -- the armory doesn't have these, only players with the addon tell them
GG.CLASSES = { "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid" }
GG.RACES = { "Human", "Orc", "Dwarf", "Night Elf", "Undead", "Tauren", "Gnome", "Troll" }
local RACE_FILES = { NightElf = "Night Elf", Scourge = "Undead" }
-- Worn for riding or fishing, so they don't belong in a set.
local TEMPORARY = { [11122] = true, [25653] = true, [6256] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true, [19022] = true, [19970] = true, [19972] = true, [19969] = true }

function GG.now() return GetServerTime and GetServerTime() or time() end

function GG.say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff40a0ffGuildyGear-K5|r " .. text) end

function GG.split(text, separator)
  local out, from = {}, 1
  while true do
    local at = string.find(text, separator, from, true)
    out[_len(out) + 1] = string.sub(text, from, (at or 0) - 1)
    if not at then return out end
    from = at + 1
  end
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
function GG.to36(n)
  local out = ""
  repeat
    local rest = _mod( n, 36)
    out = string.sub(DIGITS, rest + 1, rest + 1) .. out
    n = (n - rest) / 36
  until n == 0
  return out
end
function GG.from36(text) return tonumber(text or "", 36) or 0 end

function GG.short(name) return name and (string.match(name, "^([^-]+)")) end -- without the realm

function GG.when(t) return (string.gsub(date("%d %b %H:%M", t), "^0", "")) end
function GG.day(t) return (string.gsub(date("%d %b", t), "^0", "")) end

-- Gear as text -----------------------------------------------------------------------------------------------------
-- "A3kz.1z-1204?": slot letter, item id, .enchant, -random suffix, ? for a guess. Item and enchant in base 36.

function GG.readGear(text, base)
  local gear = {}
  for slot, g in pairs(base or {}) do gear[slot] = g end
  for letter, id, enchant, suffix, guess in string.gmatch(text or "", "(%u)([0-9a-z]+)%.?([0-9a-z]*)%-?(%d*)(%??)") do
    local slot = string.byte(letter) - 64
    id, enchant = tonumber(id, 36), enchant ~= "" and tonumber(enchant, 36) or 0
    if slot <= 19 then
      if id == 0 then gear[slot] = nil
      else gear[slot] = { id, GG.enchantText(enchant, id), tonumber(suffix) or 0, guess == "?", enchant } end
    end
  end
  return gear
end

function GG.writeGear(gear) -- shirt and tabard are left out
  local out = {}
  for slot = 1, 18 do
    local g = gear[slot]
    if g and slot ~= 4 then
      out[_len(out) + 1] = string.char(64 + slot) .. GG.to36(g[1]) .. ((g[5] or 0) > 0 and "." .. GG.to36(g[5]) or "") .. (g[3] > 0 and "-" .. g[3] or "")
    end
  end
  return table.concat(out)
end

function GG.temporary(id) return TEMPORARY[id] end

-- How much of the first gear is also in the second, from 0 to 1. Shirts, tabards, riding and fishing gear don't count.
local function likeness(gear, other)
  local ids, same, all = {}, 0, 0
  for _, g in pairs(other) do ids[g[1]] = true end
  for slot, g in pairs(gear) do
    if slot ~= 4 and slot ~= 19 and not TEMPORARY[g[1]] then
      all = all + 1
      if ids[g[1]] then same = same + 1 end
    end
  end
  return all > 0 and same / all or 0
end

-- Riding and fishing pieces give way to what is worn there otherwise.
local function withoutTemporary(gear, other)
  for slot, g in pairs(gear) do
    if TEMPORARY[g[1]] and other[slot] and not TEMPORARY[other[slot][1]] then gear[slot] = other[slot] end
  end
  return gear
end

-- Professions as text: "18c" is Alchemy 300 (its place in GG.PROFS, then the skill in base 36, two characters).
-- The secondary ones go the same way with GG.SECOND as the list, always in a field of their own.
function GG.writeProf(prof, list)
  local out = {}
  for _, p in ipairs(prof or {}) do
    for i, name in ipairs(list or GG.PROFS) do if name == p[1] then out[_len(out) + 1] = i .. string.sub("0" .. GG.to36(p[2]), -2) end end
  end
  table.sort(out)
  return table.concat(out)
end
function GG.readProf(text, list)
  local out = {}
  list = list or GG.PROFS
  for i, skill in string.gmatch(text or "", "(%d)([0-9a-z][0-9a-z])") do
    if list[tonumber(i)] then out[_len(out) + 1] = { list[tonumber(i)], tonumber(skill, 36) } end
  end
  return out
end

-- The guild's roster -----------------------------------------------------------------------------------------------

local roster, complete = {}, false
local CLASS_NAMES = {}
for _, class in ipairs(GG.CLASSES) do CLASS_NAMES[string.upper(class)] = class end

function GG.className(file) return CLASS_NAMES[file or ""] end
function GG.raceName(file) return RACE_FILES[file or ""] or file end
function GG.onRoster(name) return roster[name or ""] end
function GG.rosterNames() return roster end
function GG.rosterReady() return next(roster) ~= nil end
function GG.askRoster()
  if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
end

local function readRoster()
  local total, found, n = GetNumGuildMembers() or 0, {}, 0
  for i = 1, total do
    local name, rankName, rank, level, _, zone, note, _, online, _, class = GetGuildRosterInfo(i)
    if name then
      n = n + 1
      found[GG.short(name)] = { rank = rank, rankName = rankName, level = level, class = CLASS_NAMES[class or ""], zone = zone, online = online, note = note or "" }
    end
  end
  if n == 0 then return end
  roster, complete = found, n == total -- without the offline members the list isn't complete, so nobody is missing from it
end

-- The database -----------------------------------------------------------------------------------------------------
-- GuildyGearDB.guilds["Realm Guild"] = { armory = { stamp =, members = { [name] = { stamp, text } }, enchants = {} }, seen = { [name] = ... } }
-- seen[name] = { class =, race =, level =, at =, prof =, profAt =, second =, secondAt =, tal =, talAt =, own =, out = { { time, by, gear text }, ... newest first } }
-- crafts: see Crafts.lua. ticks = { ranks = (whose ticks of crafts are shared, besides the Guild Leader's), at = }
-- notes = { ranks = "12" (who may write guild notes besides the Guild Leader), at =, old = { [name] = what the note was before } }
-- "own" is the time of the newest record from their own game, and by is their own name there.

local db                          -- this guild's part
local members, byName = {}, {}    -- what is shown
GG.settings = {}

function GG.db() return db end
function GG.members() return members end
function GG.member(name) return byName[name or ""] end
function GG.guildName() return db and db.guild or "" end

-- One member's armory text: name;rank;class;race;level;professions;gear;sets;other pieces they own;looted;time of the worn gear
-- A set is "name~time~w when worn now~changed slots", and sets are divided by "!".
local function readMember(text)
  local f = GG.split(text, ";")
  if _len(f) < 8 then return nil end
  local m = { name = f[1], rankNumber = tonumber(f[2]) or 9, class = f[3], race = f[4], level = tonumber(f[5]) or 0, prof = GG.readProf(f[6]),
    gear = GG.readGear(f[7]), sets = {}, spares = {}, looted = {}, readAt = GG.from36(f[11]) }
  for _, s in ipairs(GG.split(f[8], "!")) do
    local part = GG.split(s, "~")
    if _len(part) >= 4 then
      local seen = GG.from36(part[2])
      m.sets[_len(m.sets) + 1] = { name = part[1], seen = seen > 0 and seen or nil, worn = part[3] == "w", gear = GG.readGear(part[4], m.gear) }
    end
  end
  for letter, id in string.gmatch(f[9] or "", "(%u)([0-9a-z]+)") do
    local slot = string.byte(letter) - 64
    m.spares[slot] = m.spares[slot] or {}
    table.insert(m.spares[slot], { tonumber(id, 36), "", 0, false, 0 })
  end
  local id = 0
  for step in string.gmatch(f[10] or "", "[0-9a-z]+") do id = id + tonumber(step, 36); m.looted[_len(m.looted) + 1] = id end
  return m
end

local function laySeen(m, rec)
  m.class, m.race = m.class or rec.class, m.race or rec.race
  m.level = math.max(m.level or 0, rec.level or 0)
  if rec.prof and (rec.profAt or 0) > (m.readAt or 0) then m.prof, m.profAt = GG.readProf(rec.prof), rec.profAt end
  if rec.second then m.second = GG.readProf(rec.second, GG.SECOND) end
  if rec.tal then m.talents = { at = rec.talAt, text = rec.tal } end
  local newest
  for i = _len(rec.out), 1, -1 do -- oldest first, so the newest one is laid on top
    local outfit = rec.out[i]
    local t, gear = outfit[1], GG.readGear(outfit[3])
    gear[4], gear[19] = m.gear[4], m.gear[19]
    local best, share
    for _, set in ipairs(m.sets) do
      local s = likeness(gear, set.gear)
      if s >= 0.6 and (not best or s > share) then best, share = set, s end
    end
    if not best then
      best = { gear = gear, seen = t, by = outfit[2], unnamed = true }
      table.insert(m.sets, best)
    elseif not best.seen or t > best.seen then
      best.gear, best.seen, best.by = withoutTemporary(gear, best.gear), t, outfit[2]
    end
    if i == 1 and t > (m.readAt or 0) then newest = best end
  end
  if newest then
    -- What they wore last comes first. The armory's own view stays, unless one of the sets already is that.
    local sets, known = { newest }, not next(m.gear)
    for _, set in ipairs(m.sets) do
      if likeness(m.gear, set.gear) >= 0.6 then known = true end
      set.worn = set == newest
      if set ~= newest then sets[_len(sets) + 1] = set end
    end
    if not known then table.insert(sets, 2, { name = "Armory", seen = m.readAt, gear = m.gear, armory = true }) end
    m.sets, m.gear = sets, newest.gear
  end
  while _len(m.sets) > SETS do -- too many: first a guess goes, then the oldest
    local drop = _len(m.sets)
    for i = 2, _len(m.sets) do if not m.sets[i].seen then drop = i end end
    table.remove(m.sets, drop)
  end
end

local SHORT_PROF = { Alchemy = "Alch", Blacksmithing = "Smith", Enchanting = "Ench", Engineering = "Engi", Herbalism = "Herb",
  Leatherworking = "Leather", Mining = "Mining", Skinning = "Skin", Tailoring = "Tailor" }

local function prepare(name)
  local armory, seen, there = db.armory.members[name], db.seen[name], roster[name]
  if complete and not there then return nil end -- left the guild
  local m = armory and readMember(armory[2]) or { name = name, prof = {}, gear = {}, sets = {}, spares = {}, looted = {}, rankNumber = 9 }
  m.profAt = m.readAt
  if seen then laySeen(m, seen) end
  if not next(m.gear) then return nil end
  if there then
    m.rankNumber, m.rank, m.level, m.class = there.rank, there.rankName, there.level or m.level, there.class or m.class
  end
  m.rank = m.rank or (m.rankNumber == 0 and "Guild Leader" or "Rank " .. m.rankNumber)
  m.class, m.race, m.level = m.class or "", m.race or "", m.level or 0
  local short = {}
  m.second = m.second or {}
  table.sort(m.prof, function(a, b) return (SHORT_PROF[a[1]] or a[1]) < (SHORT_PROF[b[1]] or b[1]) end)
  for _, p in ipairs(m.prof) do short[_len(short) + 1] = SHORT_PROF[p[1]] or p[1] end
  m.profKey = table.concat(short, ", ")
  m.profKey2 = short[2] and (short[2] .. ", " .. short[1]) or m.profKey
  return m
end

function GG.rebuild()
  members, byName = {}, {}
  if not db then return end
  local names = {}
  for name in pairs(db.armory.members) do names[name] = true end
  for name in pairs(db.seen) do names[name] = true end
  for name in pairs(names) do
    local m = prepare(name)
    if m then members[_len(members) + 1] = m; byName[name] = m end
  end
  if GG.changed then GG.changed(true) end
end

local function updateMember(name)
  local old, m = byName[name], prepare(name)
  if old then for i, other in ipairs(members) do if other == old then if m then members[i] = m else table.remove(members, i) end break end end
  elseif m then members[_len(members) + 1] = m end
  byName[name] = m
  if GG.changed then GG.changed(true) end
end

-- Files a record of someone, see Live.lua and Sync.lua. True when it told something new.
-- rec = { name =, t =, by =, class =, race =, level =, prof =, second =, tal =, gear = }, by is their own name when it comes from their own game.
function GG.file(rec)
  local now = GG.now()
  if not db or rec.t > now + 600 or rec.t < now - KEEP then return false end
  local seen = db.seen[rec.name] or { out = {} }
  local own, new = rec.by == rec.name, false
  if rec.t >= (seen.at or 0) then
    seen.at, seen.class, seen.race, seen.level = rec.t, rec.class or seen.class, rec.race or seen.race, rec.level or seen.level
  end
  if own and rec.t > (seen.own or 0) then seen.own = rec.t; new = true end
  if own and rec.prof and rec.prof ~= "" and rec.t > (seen.profAt or 0) then new = new or rec.prof ~= seen.prof; seen.prof, seen.profAt = rec.prof, rec.t end
  if own and rec.second and rec.second ~= "" and rec.t > (seen.secondAt or 0) then new = new or rec.second ~= seen.second; seen.second, seen.secondAt = rec.second, rec.t end
  if own and rec.tal and rec.tal ~= "" and rec.t > (seen.talAt or 0) then new = new or rec.tal ~= seen.tal; seen.tal, seen.talAt = rec.tal, rec.t end
  if rec.gear and rec.gear ~= "" then
    local text, gear, found = rec.gear, GG.readGear(rec.gear), nil
    for i, outfit in ipairs(seen.out) do
      if outfit[3] == text then found = i; break end
      if not found and likeness(gear, GG.readGear(outfit[3])) >= 0.8 then found = i end -- the same set with a piece or two changed
    end
    local old = found and seen.out[found]
    if not old or rec.t > old[1] then
      if old then
        text = GG.writeGear(withoutTemporary(gear, GG.readGear(old[3])))
        table.remove(seen.out, found)
      end
      local at = 1
      while seen.out[at] and seen.out[at][1] > rec.t do at = at + 1 end
      table.insert(seen.out, at, { rec.t, rec.by, text })
      while _len(seen.out) > OUTFITS do table.remove(seen.out) end
      new = true
    end
  end
  if new then
    db.seen[rec.name] = seen
    updateMember(rec.name)
  end
  return new
end

-- Armory data from the scanner app or from a guildmate: stamp is when it was made, list[name] = { stamp, text }, names is everyone in it.
function GG.fileArmory(stamp, list, names, enchants)
  local armory = db.armory
  if stamp <= armory.stamp or stamp > GG.now() + 86400 then return false end
  local new = {}
  for _, name in ipairs(names) do
    local mine, theirs = armory.members[name], list[name]
    new[name] = theirs and (not mine or theirs[1] >= mine[1]) and theirs or mine
    if not new[name] then return false end -- something is missing, so it has to be asked for again
  end
  for id, text in pairs(enchants or {}) do GG.ENCHANTS[id], armory.enchants[id] = text, text end
  armory.stamp, armory.members = stamp, new
  GG.rebuild()
  return true
end

-- What someone last wore, as the record that goes to guildmates. by: only what this player saw.
function GG.lastOutfit(name, by)
  local seen = db.seen[name]
  for _, outfit in ipairs(seen and seen.out or {}) do if not by or outfit[2] == by then return outfit, seen end end
end

-- Start ------------------------------------------------------------------------------------------------------------

local function open()
  local guild = IsInGuild() and GetGuildInfo("player")
  if not guild then return false end
  local realm = GetRealmName() or ""
  local key = realm .. " " .. guild
  if db and db.key == key then return true end
  local all = GuildyGearDB.guilds
  all[key] = all[key] or {}
  db = all[key]
  db.key, db.guild, db.seen = key, guild, db.seen or {}
  db.armory = db.armory or { stamp = 0, members = {}, enchants = {} }
  for id, text in pairs(db.armory.enchants) do GG.ENCHANTS[id] = text end
  for name, seen in pairs(db.seen) do
    for i = _len(seen.out), 1, -1 do if seen.out[i][1] < GG.now() - KEEP then table.remove(seen.out, i) end end
    if not seen.out[1] and (seen.own or 0) < GG.now() - KEEP then db.seen[name] = nil end
  end
  local scanner = GuildyGearDB.scanner -- the app reads this
  scanner.guild, scanner.realm = guild, realm
  local file = GuildyGearArmory
  if file and file.guild == guild and GG.realmKey(file.realm) == GG.realmKey(realm) then
    GG.appStatus = file.status
    local names = {}
    for name in pairs(file.members) do names[_len(names) + 1] = name end
    if _len(names) > 0 then
      GG.hasApp = true
      if not GG.fileArmory(file.stamp, file.members, names, file.enchants) then GG.rebuild() end
    end
  end
  GuildyGearArmory = nil
  GG.rebuild()
  return true
end

function GG.realmKey(realm) return (string.gsub(string.lower(realm or ""), "[^%w]", "")) end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if type(GuildyGearDB) ~= "table" or GuildyGearDB.version ~= 2 then -- only the view is kept from version 1
      local old = type(GuildyGearDB) == "table" and GuildyGearDB or {}
      GuildyGearDB = { version = 2, raidOnly = old.raidOnly, sortBy = old.sortBy, sortDown = old.sortDown, raidSortBy = old.raidSortBy, raidSortDown = old.raidSortDown }
    end
    local all = GuildyGearDB
    all.guilds, all.settings, all.scanner = all.guilds or {}, all.settings or {}, all.scanner or {}
    GG.settings = all.settings
    GG.me = UnitName("player")
    GG.say(GG.VERSION .. " loaded (/gg)")
    GG.checkLatest()
    GG.askRoster()
  end
  if not GG.me then return end
  local first = not db
  if not open() then return end
  if event == "GUILD_ROSTER_UPDATE" then
    local was = GG.rosterReady()
    readRoster()
    if not was and GG.rosterReady() then GG.rebuild() end
  end
  if (first or not GG.started) and GG.rosterReady() then
    GG.started = true
    if GG.start then GG.start() end
  end
end)
