setfenv(1, GuildyGear.env) -- Gear seen in the game itself: your own, and that of guild members you inspect, by hand or with Examiner.
-- The addon never inspects anyone by itself and looks at nothing on a timer; it only reacts to what happens.
local _, GG = "GuildyGear-K5", GuildyGear

local EXAMINER_SLOTS = { "HeadSlot", "NeckSlot", "ShoulderSlot", "ShirtSlot", "ChestSlot", "WaistSlot", "LegsSlot", "FeetSlot", "WristSlot", "HandsSlot",
  "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot", "BackSlot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot", "TabardSlot" }
local SETTLE, AGAIN, FRESH = 20, 0.7, 6 * 3600 -- seconds after your last change; between two looks at an inspect; the same gear isn't filed again sooner

local function inCombat() return UnitAffectingCombat("player") or InCombatLockdown and InCombatLockdown() end

-- "item:16866:2504:::::-18:..." as a gear entry; the 1.12 client has "item:16866:2504:18:0"
local function readLink(link)
  local text = string.match(link or "", "item:([%-%d:]+)")
  if not text then return nil end
  local part = GG.split(text, ":")
  local id = tonumber(part[1])
  return id and { id, "", math.abs(tonumber(part[_len(part) <= 4 and 3 or 7]) or 0), false, tonumber(part[2]) or 0 }
end

-- What a unit wears, and whether the game has given all of it yet.
local function snapshot(unit)
  local gear, complete = {}, true
  for slot = 1, 18 do
    local g = readLink(GetInventoryItemLink(unit, slot))
    if g then gear[slot] = g elseif GetInventoryItemTexture(unit, slot) then complete = false end
  end
  return gear, complete and next(gear) ~= nil
end

local function pieces(gear)
  local n = 0
  for slot in pairs(gear) do if slot ~= 4 and slot ~= 19 then n = n + 1 end end
  return n
end

-- Yourself ---------------------------------------------------------------------------------------------------------

local function ownProfessions(list)
  local out = {}
  for i = 1, GetNumSkillLines and GetNumSkillLines() or 0 do
    local name, header, _, rank = GetSkillLineInfo(i)
    if not header then for _, known in ipairs(list) do if name == known then out[_len(out) + 1] = { name, rank } end end end
  end
  return GG.writeProf(out, list)
end

local waiting, changedAt, afterCombat = false, 0, false

local function seeMyself()
  if inCombat() then afterCombat = true; return end
  local gear, complete = snapshot("player")
  if not complete or pieces(gear) < 5 then return end
  for _, g in pairs(gear) do if GG.temporary(g[1]) then return end end -- riding or fishing: taking it off is a change again
  local text, prof, second, tal = GG.writeGear(gear), ownProfessions(GG.PROFS), ownProfessions(GG.SECOND), GG.ownTalents()
  local seen = GG.db().seen[GG.me]
  local last = seen and seen.out[1]
  if last and last[2] == GG.me and last[3] == text and seen.prof == prof and (seen.second or "") == second and (not tal or seen.tal == tal) and GG.now() - (seen.own or 0) < 86400 then return end
  if GG.file({ name = GG.me, t = GG.now(), by = GG.me, class = GG.className(select(2, UnitClass("player"))), race = GG.raceName(select(2, UnitRace("player"))),
    level = UnitLevel("player"), prof = prof, second = second, tal = tal, gear = text }) and GG.share then GG.share(GG.me) end
end

local function settle() -- wait until you are done changing
  local left = changedAt + SETTLE - GetTime()
  if left > 0.1 then C_Timer.After(left, settle) else waiting = false; seeMyself() end
end

function GG.lookAtMyself()
  if not GG.started then return end
  changedAt = GetTime()
  if not waiting then waiting = true; C_Timer.After(SETTLE, settle) end
end

-- Others -----------------------------------------------------------------------------------------------------------

local pending -- the player being inspected: { guid =, unit =, name =, stop = }

local function unitOf(p) -- a raid or party member can still be read when the target has changed
  if UnitGUID(p.unit) == p.guid then return p.unit end
  if UnitGUID("target") == p.guid then return "target" end
  local kind, count = IsInRaid() and "raid" or "party", GetNumGroupMembers()
  for i = 1, count do if UnitGUID(kind .. i) == p.guid then return kind .. i end end
end

local function saw(name, t, gear, class, race, level)
  if pieces(gear) < 5 then return false end -- undressed, or not all of it was sent
  local text, last = GG.writeGear(gear), GG.lastOutfit(name)
  if last and last[3] == text and t - last[1] < FRESH then return false end
  return GG.file({ name = name, t = t, by = GG.me, class = class, race = race, level = level, gear = text })
end

local function readInspected(p)
  if p ~= pending then return end
  local unit = unitOf(p)
  if not unit or GetTime() > p.stop then pending = nil; return end
  local gear, complete = snapshot(unit)
  local text = complete and GG.writeGear(gear)
  if not text or text ~= p.text then -- the same twice, so nothing is still coming in
    p.text = text
    C_Timer.After(AGAIN, function() readInspected(p) end)
    return
  end
  pending = nil
  local new = saw(p.name, GG.now(), gear, GG.className(select(2, UnitClass(unit))), GG.raceName(select(2, UnitRace(unit))), UnitLevel(unit))
  if new and GG.share then GG.share(p.name) end
end

hooksecurefunc("NotifyInspect", function(unit)
  if not GG.started or GG.settings.inspects == false or not unit or inCombat() then return end
  local name, realm = UnitName(unit)
  if name == GG.me or realm and realm ~= "" or not UnitIsPlayer(unit) or not GG.onRoster(name) then return end
  pending = { guid = UnitGUID(unit), unit = unit, name = name, stop = GetTime() + 10 }
end)

-- Examiner remembers everyone it inspected, with the time. What it has of guild members is taken over at login.
local function readExaminer()
  if type(Examiner_Cache) ~= "table" or GG.settings.inspects == false then return end
  for _, entry in pairs(Examiner_Cache) do
    if type(entry) == "table" and type(entry.Items) == "table" and type(entry.time) == "number" and not entry.realm
      and entry.name ~= GG.me and GG.onRoster(entry.name) and entry.time > GG.now() - GG.KEEP then
      local gear = {}
      for slot, key in ipairs(EXAMINER_SLOTS) do gear[slot] = readLink(entry.Items[key]) end
      local known = false -- a look that was filed before
      local seen = GG.db().seen[entry.name]
      for _, outfit in ipairs(seen and seen.out or {}) do if outfit[1] >= entry.time and outfit[3] == GG.writeGear(gear) then known = true end end
      if not known then saw(entry.name, entry.time, gear, GG.className(entry.classFixed), GG.raceName(entry.raceFixed), tonumber(entry.level)) end
    end
  end
end

-- Professions into the public guild notes --------------------------------------------------------------------------
-- The Guild Leader picks in the options which ranks may do it (see N in Sync.lua); the game itself also has to let them edit public notes.

local NOTE = { Alchemy = "Alch", Blacksmithing = "BS", Enchanting = "Ench", Engineering = "Engi", Herbalism = "Herb", Leatherworking = "LW", Mining = "Mine", Skinning = "Skin", Tailoring = "Tail" }
local LONGEST, PACE = 31, 1 -- what fits in a note; seconds between two notes, so the server isn't flooded
local writing, left -- { at =, of = } while it goes on; how many the server didn't take last time

function GG.isLeader() local me = GG.onRoster(GG.me); return me ~= nil and me.rank == 0 end
-- Whether the Guild Leader lets a rank do something. what: "notes" (write guild notes) or "ticks" (share crafts ticked by hand)
function GG.mayRank(what, rank) return rank == 0 or string.find(GG.db()[what] and GG.db()[what].ranks or "", tostring(rank), 1, true) ~= nil end
function GG.mayNote(rank) return GG.mayRank("notes", rank) end
function GG.mayTick(rank) return GG.mayRank("ticks", rank) end
function GG.canNote() local me = GG.onRoster(GG.me); return me ~= nil and GG.mayNote(me.rank) end

function GG.noteOf(m) -- "BS 300 / LW 300"
  local out = {}
  for _, p in ipairs(m.prof) do if _len(out) < 2 then out[_len(out) + 1] = NOTE[p[1]] .. " " .. p[2] end end
  table.sort(out)
  return string.sub(table.concat(out, " / "), 1, LONGEST)
end

-- Whose note is to change, as { name, text }. Someone whose professions aren't known keeps theirs.
function GG.notesToWrite()
  local out = {}
  for _, m in ipairs(GG.members()) do
    local there, text = GG.onRoster(m.name), GG.noteOf(m)
    if there and text ~= "" and there.note ~= text then out[_len(out) + 1] = { m.name, text } end
  end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end

function GG.noteState() return writing, left end

function GG.writeNotes()
  if writing or not GG.canNote() or not CanEditPublicNote() then return end
  local list = GG.notesToWrite()
  if _len(list) == 0 then return end
  writing, left = { at = 0, of = _len(list) }, nil
  local db = GG.db()
  db.notes = db.notes or { ranks = "", at = 0 }
  db.notes.old = db.notes.old or {}
  local function changed() if GG.drawOptions then GG.drawOptions() end end
  local function done() -- what the roster says now is what counts
    GG.askRoster()
    C_Timer.After(5, function() writing, left = nil, _len(GG.notesToWrite()); changed() end)
  end
  local function step()
    if inCombat() then C_Timer.After(5, step); return end
    writing.at = writing.at + 1
    local e = list[writing.at]
    for i = 1, GetNumGuildMembers() or 0 do -- looked up each time, because the order can change
      local name, _, _, _, _, _, note = GetGuildRosterInfo(i)
      if name and GG.short(name) == e[1] then
        db.notes.old[e[1]] = db.notes.old[e[1]] or note or ""
        GuildRosterSetPublicNote(i, e[2])
        break
      end
    end
    changed()
    if writing.at < _len(list) then C_Timer.After(PACE, step) else C_Timer.After(PACE, done) end
  end
  step()
end

function GG.start() -- once the guild's roster is known
  readExaminer()
  GG.lookAtMyself()
  GG.startCrafts()
  if GG.startSync then GG.startSync() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "INSPECT_READY" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, guid)
  if event == "INSPECT_READY" then
    local p = pending
    if p and p.guid == guid and not p.ready then p.ready = true; C_Timer.After(0.2, function() readInspected(p) end) end
  elseif event ~= "PLAYER_REGEN_ENABLED" then GG.lookAtMyself()
  elseif afterCombat then afterCombat = false; GG.lookAtMyself() end
end)
