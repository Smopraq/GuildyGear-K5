setfenv(1, GuildyGear.env) -- The options: what is shared with guildmates, and what the scanner app has to know. Kept in GuildyGearDB, where the app reads its part.
-- Laid out as Windows and Android do it: one column, related settings together under a one word heading, on every row a picture and a name
-- on the left and the control or the value on the same line on the right. A change counts at once, so there is nothing to confirm.
local _, GG = "GuildyGear-K5", GuildyGear

local DAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local WIDTH, RIGHT, ROW = 624, 610, 46 -- RIGHT: where every control ends
local BLUE = { 0.3, 0.64, 1 } -- not the class colour: these aren't about a player
local panel, page, bar, kit, groups, ranks, writers, tickers, times, intervals, status, lamp, write, sure
local ROOM, scroll = 499, 0 -- how much of the page is in sight, and how far it is scrolled

local function tint(surface, part) -- a card that lights up
  local t = kit.tone.card
  surface:SetVertexColor(t[1] + (BLUE[1] - t[1]) * part, t[2] + (BLUE[2] - t[2]) * part, t[3] + (BLUE[3] - t[3]) * part, 1)
end

local function hint(frame, title, text)
  GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
  GameTooltip:SetText(title, 1, 1, 1)
  if text then GameTooltip:AddLine(text, 0.72, 0.75, 0.8) end
  GameTooltip:Show()
end

local function synced() return GG.settings.sync ~= false end

-- The rows that apply under each other; the sheet they lie on is as high as they are together.
local function layout()
  local y = -2
  for _, group in ipairs(groups) do
    local any = false
    for _, row in ipairs(group.rows) do any = any or not (row.hidden and row.hidden()) end
    group.heading:SetShown(any)
    group.frame:SetShown(any)
    if any then
    group.heading:ClearAllPoints()
    group.heading:SetPoint("TOPLEFT", page, "TOPLEFT", 10, y)
    y = y - 20
    group.frame:ClearAllPoints()
    group.frame:SetPoint("TOPLEFT", page, "TOPLEFT", 8, y)
    local down = 0
    for _, row in ipairs(group.rows) do
      local there = not (row.hidden and row.hidden())
      row:SetShown(there)
      if there then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", group.frame, "TOPLEFT", 0, -down)
        row.line:SetShown(down > 0)
        row:SetAlpha(row.needs and not row.needs() and 0.35 or 1)
        down = down + row.height
      end
    end
    group.all:Resize(WIDTH, down)
    y = y - down - 10
    end
  end
  local need = -y - 10
  page:SetHeight(math.max(ROOM, need))
  scroll = math.max(0, math.min(scroll, need - ROOM))
  page.window:SetVerticalScroll(scroll)
  bar:Place(scroll, ROOM, need, ROOM - 6)
end

local function drawRanks(list, names, from, on) -- the chips of the guild's ranks, five on a line; from: the first rank that counts
  local count, n = 0, 0
  for i = 1, _len(list) do if names[i - 1] and i > from then count = count + 1 end end
  local columns = math.min(5, count)
  for i, b in ipairs(list) do
    local name = i > from and names[i - 1] or nil
    b:SetShown(name ~= nil)
    if name then
      b.name = name
      b.text:SetText(name)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", list.row, "TOPLEFT", RIGHT + 4 - (columns - _mod( n, 5)) * 96, -12 - math.floor(n / 5) * 27)
      b:Choose(on(i - 1), BLUE[1], BLUE[2], BLUE[3])
      n = n + 1
    end
  end
  list.row.height = math.max(ROW, 19 + 27 * math.ceil(count / 5))
end

local function drawWrite() -- first how many it is, on the second click it starts
  local running, left = GG.noteState()
  local many = _len(GG.notesToWrite())
  local able = CanEditPublicNote() and true or false
  local text = running and (running.at .. "/" .. running.of) or sure and "Overwrite " .. many .. "?" or many == 0 and "Done" or left and left > 0 and "Retry " .. many or "Write"
  write.ready = able and not running and many > 0
  write.text:SetText(text)
  if sure and write.ready then write:Choose(true, 1, 0.3, 0.25) else write:Choose(write.ready, BLUE[1], BLUE[2], BLUE[3]) end
end

local function draw()
  local names = {}
  for _, there in pairs(GG.rosterNames()) do names[there.rank] = there.rankName end
  local skip = GuildyGearDB.scanner.skip or {}
  drawRanks(ranks, names, 0, function(rank) return not skip[rank] end)
  drawRanks(writers, names, 1, GG.mayNote)
  drawRanks(tickers, names, 1, GG.mayTick)
  drawWrite()
  for _, group in ipairs(groups) do
    for _, row in ipairs(group.rows) do if row.get then row.knob:Turn(row.get(), BLUE) end end
  end
  for i, b in ipairs(intervals) do b:Choose(GG.interval() == GG.INTERVALS[i] * 60, BLUE[1], BLUE[2], BLUE[3]) end
  for i, box in ipairs(times) do
    local at = (GuildyGearDB.scanner.raids or {})[i]
    box:Light(at ~= nil)
    if not box.typing then box:SetText(at or "") end
    box.off:SetShown(not at and not box.typing)
  end
  local app = GG.appStatus
  local bad = app and app.error and app.error ~= ""
  if not app then lamp:SetVertexColor(0.45, 0.48, 0.55) elseif bad then lamp:SetVertexColor(1, 0.42, 0.37) else lamp:SetVertexColor(0.31, 0.82, 0.54) end
  if not app then status:SetText(kit.color(kit.hue.soft, "Stopped"))
  else
    status:SetText((bad and kit.color(kit.hue.red, app.error .. "   ") or "") .. (app.note and app.note ~= "" and kit.color(kit.hue.soft, app.note .. "   ") or "")
      .. (app.last and app.last > 0 and GG.when(app.last) or ""))
  end
  layout()
end

local function group(title)
  local g = { rows = {}, heading = kit.label(page, 13, 10, 0, 300), frame = CreateFrame("Frame", nil, page) }
  g.heading:SetText(title)
  g.heading:SetTextColor(unpack(kit.soft))
  g.frame:SetWidth(WIDTH)
  g.frame:SetHeight(ROW)
  local _, all = kit.sheet(g.frame, "BACKGROUND", -8, 0, 0, WIDTH, ROW, 4, kit.tone.sheet)
  g.all = all
  groups[_len(groups) + 1] = g
  return g
end

local function addRow(g, picture, text, words, height) -- words: what the explainer says about it
  local row = CreateFrame("Button", nil, g.frame)
  row.words = words
  row.height = height or ROW
  row:SetWidth(WIDTH)
  row:SetHeight(row.height)
  local middle = -(ROW - 16) / 2
  kit.glyph(row, "ARTWORK", picture, 15, middle, 16)
  kit.label(row, 14, 46, middle, 90):SetText(text)
  row.line = kit.box(row, "BORDER", 46, 0, WIDTH - 60, 1, 1, 1, 1, 0.08)
  g.rows[_len(g.rows) + 1] = row
  return row
end

local function switch(g, picture, text, words, tip, get, set) -- the whole row can be clicked
  local row = addRow(g, picture, text, words)
  row.get = get
  row.hover = kit.round(row, "BACKGROUND", 4, 4, -4, WIDTH - 8, ROW - 8, 3, { 1, 1, 1 }, 0.05)
  row.hover:Hide()
  row.knob = CreateFrame("Frame", nil, row)
  row.knob:SetWidth(30)
  row.knob:SetHeight(18)
  row.knob:SetPoint("TOPLEFT", row, "TOPLEFT", RIGHT - 30, -14)
  kit.toggle(row.knob)
  row:SetScript("OnEnter", function() row.hover:Show(); hint(row, text, tip) end)
  row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
  row:SetScript("OnClick", function()
    if row.needs and not row.needs() then return end
    set(not get())
    draw()
    GG.changed(false)
  end)
  return row
end

local function chip(parent, width, click) -- a choice that is a raised button when it is on
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(width)
  b:SetHeight(22)
  b.text = kit.label(b, 11, 2, -4, width - 4, "CENTER")
  b.hover = kit.round(b, "BORDER", 0, 0, 0, width, 22, 3, { 1, 1, 1 }, 0.08)
  b.hover:Hide()
  kit.choice(b, width, 22)
  b:SetScript("OnEnter", function() b.hover:Show(); if b.name then hint(b, b.name) end end)
  b:SetScript("OnLeave", function() b.hover:Hide(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function()
    if parent.needs and not parent.needs() then return end
    click()
    draw()
  end)
  return b
end

-- "7", "1930", "19.30" and "19:30" are all fine; anything else is no raid.
local function readTime(text)
  local hour, minute = string.match(text, "^%s*(%d%d?)[:%.]?(%d?%d?)%s*$")
  hour, minute = tonumber(hour), tonumber(minute ~= "" and minute or 0)
  if hour and hour < 24 and minute < 60 then return string.format("%02d:%02d", hour, minute) end
end

local function timeBox(row, i) -- the day with its time under it
  local x = RIGHT + 7 - (8 - i) * 69
  local day = kit.label(row, 11, x, -11, 62, "CENTER")
  day:SetText(DAYS[i])
  local box = CreateFrame("EditBox", "GuildyGearRaid" .. i, row)
  box:SetWidth(62)
  box:SetHeight(24)
  box:SetPoint("TOPLEFT", row, "TOPLEFT", x, -29)
  kit.setFont(box, 14)
  box:SetTextColor(1, 1, 1)
  box:SetJustifyH("CENTER")
  box:SetAutoFocus(false)
  kit.round(box, "BACKGROUND", 0, 0, 0, 62, 24, 3, kit.tone.hole)
  local surface, lit = kit.sheet(box, "BACKGROUND", 1, 0, 0, 62, 24, 3, kit.tone.card)
  tint(surface, 0.4)
  box.off = kit.label(box, 11, 0, -5, 62, "CENTER")
  box.off:SetText("Off")
  box.off:SetTextColor(unpack(kit.off))
  function box:Light(on)
    lit:SetShown(on)
    if on then day:SetTextColor(1, 1, 1) else day:SetTextColor(unpack(kit.off)) end
  end
  local function save()
    box.typing = false
    local scanner = GuildyGearDB.scanner
    scanner.raids = scanner.raids or {}
    scanner.raids[i] = readTime(box:GetText() or "")
    draw()
  end
  box:SetScript("OnEditFocusGained", function() box.typing = true; box.off:Hide() end)
  box:SetScript("OnEditFocusLost", save)
  box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
  box:SetScript("OnEscapePressed", function() box:SetText((GuildyGearDB.scanner.raids or {})[i] or ""); box:ClearFocus() end)
  times[i] = box
end

local function build()
  kit = GG.kit
  groups, ranks, writers, tickers, times, intervals = {}, {}, {}, {}, {}, {}
  panel = CreateFrame("Frame", "GuildyGearOptions", kit.frame)
  panel:SetPoint("TOPLEFT", kit.frame, "TOPLEFT", kit.edge, -48)
  panel:SetWidth(632)
  panel:SetHeight(537)
  panel:SetFrameStrata("DIALOG")
  panel:EnableMouse(true)
  panel:Hide()
  kit.round(panel, "BACKGROUND", -8, 1, 4, 641, 552, 4, kit.tone.ground)

  local back = CreateFrame("Button", "GuildyGearOptionsBack", panel)
  back:SetWidth(120)
  back:SetHeight(30)
  back:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, 0)
  local shade = kit.round(back, "BACKGROUND", 0, 0, 0, 120, 30, 3, { 1, 1, 1 }, 0.08)
  shade:Hide()
  kit.glyph(back, "ARTWORK", "back", 4, -7, 16)
  kit.label(back, 20, 26, -4, 92):SetText("Options")
  back:SetScript("OnEnter", function() shade:Show() end)
  back:SetScript("OnLeave", function() shade:Hide() end)
  back:SetScript("OnClick", function() GG.toggleOptions(false) end)
  local version = kit.label(panel, 11, 432, -10, 200, "RIGHT")
  version:SetTextColor(unpack(kit.soft))
  version:SetText("GuildyGear-K5 " .. GG.VERSION)

  local window = CreateFrame("ScrollFrame", nil, panel) -- the rows lie on a page that scrolls when there are many
  window:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -38)
  window:SetWidth(646)
  window:SetHeight(ROOM)
  page = CreateFrame("Frame", nil, window)
  page:SetWidth(646)
  page:SetHeight(ROOM)
  page.window = window
  window:SetScrollChild(page)
  bar = kit.scrollbar(panel, 634, -40, function(to) scroll = to; layout() end)
  kit.onWheel(window, function(delta) scroll = scroll - 46 * delta; layout() end)

  local sync = group("Sync")
  switch(sync, "users", "Guild", "Shares your gear", "Gear, professions, crafts, talents, wishlist", synced, function(on) GG.settings.sync = on end)
  local all = switch(sync, "globe", "Everything", "Shares guildmates' gear", "Armory and all inspects", GG.relays, function(on) GG.settings.relay = on end)
  all.hidden = function() return not GG.trusted(GG.me) end
  all.needs = synced
  local interval = addRow(sync, "timer", "Interval", "Time between updates")
  interval.needs = synced
  kit.round(interval, "BACKGROUND", 0, RIGHT - 306, -9, 306, 28, 4, kit.tone.hole)
  for i, minutes in ipairs(GG.INTERVALS) do local i, minutes = i, minutes
    intervals[i] = chip(interval, 58, function() GG.settings.interval = i > 1 and minutes or nil end)
    intervals[i]:SetPoint("TOPLEFT", interval, "TOPLEFT", RIGHT - 303 + (i - 1) * 60.5, -12)
    intervals[i].text:SetText(minutes .. " min")
  end
  switch(sync, "eye", "Inspects", "Saves inspected players", "Also from Examiner", function() return GG.settings.inspects ~= false end, function(on) GG.settings.inspects = on end)

  switch(group("Stats"), "bars", "Estimates", "Adds estimated talents", "Estimated talents count", function() return GG.settings.estimates == true end, function(on) GG.settings.estimates = on or nil end)

  local notes = group("Notes")
  writers.row = addRow(notes, "crown", "Ranks", "Who writes notes")
  writers.row.hidden = function() return not GG.isLeader() end
  writers.row:SetScript("OnEnter", function() hint(writers.row, "Ranks", "Who may write notes") end)
  writers.row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  for i = 1, 10 do local i = i
    writers[i] = chip(writers.row, 92, function() GG.setRank("notes", i - 1, not GG.mayNote(i - 1)) end)
    kit.round(writers[i], "BACKGROUND", -1, 0, 0, 92, 22, 3, kit.tone.hole)
  end
  local profs = addRow(notes, "hammer", "Professions", "Fills guild notes")
  profs.hidden = function() return not GG.canNote() end
  write = chip(profs, 116, function()
    if not write.ready then return end
    if sure then sure = nil; GG.writeNotes(); return end
    local mine = {}
    sure = mine
    C_Timer.After(6, function() if sure == mine then sure = nil; draw() end end)
  end)
  kit.round(write, "BACKGROUND", -1, 0, 0, 116, 22, 3, kit.tone.hole)
  write:SetPoint("TOPLEFT", profs, "TOPLEFT", RIGHT - 116, -12)
  write:SetScript("OnEnter", function() -- what will be in the notes
    write.hover:Show()
    local list = GG.notesToWrite()
    GameTooltip:SetOwner(write, "ANCHOR_LEFT")
    GameTooltip:AddDoubleLine("Public notes", CanEditPublicNote() and tostring(_len(list)) or "No permission", 1, 1, 1, 1, 1, 1)
    for i = 1, math.min(8, _len(list)) do GameTooltip:AddDoubleLine(list[i][1], list[i][2], 0.72, 0.75, 0.8, 1, 1, 1) end
    GameTooltip:Show()
  end)

  local crafts = group("Professions")
  tickers.row = addRow(crafts, "crown", "Ranks", "Who shares ticks")
  tickers.row.hidden = function() return not GG.isLeader() end
  tickers.row:SetScript("OnEnter", function() hint(tickers.row, "Ranks", "Whose ticked crafts are shared") end)
  tickers.row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  for i = 1, 10 do local i = i
    tickers[i] = chip(tickers.row, 92, function() GG.setRank("ticks", i - 1, not GG.mayTick(i - 1)) end)
    kit.round(tickers[i], "BACKGROUND", -1, 0, 0, 92, 22, 3, kit.tone.hole)
  end

  local scanner = group("Scanner")
  local state = addRow(scanner, "activity", "Status", "Last scan")
  status = kit.label(state, 13, 140, -15, RIGHT - 160, "RIGHT")
  lamp = kit.round(state, "ARTWORK", 0, RIGHT - 10, -18, 10, 10, 2, { 1, 1, 1 })
  ranks.row = addRow(scanner, "crown", "Ranks", "Who gets scanned")
  for i = 1, 10 do local i = i
    ranks[i] = chip(ranks.row, 92, function()
      local config = GuildyGearDB.scanner
      config.skip = config.skip or {}
      config.skip[i - 1] = not config.skip[i - 1] or nil
    end)
    kit.round(ranks[i], "BACKGROUND", -1, 0, 0, 92, 22, 3, kit.tone.hole)
  end
  local raids = addRow(scanner, "calendar", "Raids", "Scans before raid", 65)
  for i = 1, 7 do timeBox(raids, i) end
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel or not panel:IsVisible() then return end
  add(GuildyGearOptionsBack, "Back to gear")
  for _, group in ipairs(groups) do
    for _, row in ipairs(group.rows) do add(row, row.words, row.words == "Adds estimated talents" and "guess" or nil, { 0, 0, WIDTH, row.height }, page.window) end
  end
end)

-- show: true or false, or nil for the other way around
function GG.toggleOptions(show)
  if not GG.kit or not GG.db() then return end
  if not panel then
    if show == false then return end
    build()
  end
  if show == nil then show = not panel:IsShown() end
  if show then GG.toggleCrafts(false) end
  sure = nil
  panel:SetShown(show)
  kit.cover("options", show)
  if show then draw() end
end

function GG.drawOptions() if panel and panel:IsShown() then draw() end end
