setfenv(1, GuildyGear.env) -- Wishlists: the items a player still wants. A right click on an item anywhere in the window puts it on your own list or takes it off again,
-- and on the Wishlist page any item can be found by its name or by who drops it. Everyone with the addon sees everyone's list; Sync.lua
-- shares them. What a player already has is ticked off.
local _, GG = "GuildyGear-K5", GuildyGear

local MOST = 40 -- items on a list, so it fits in a message

-- The lists --------------------------------------------------------------------------------------------------------
-- db.wishes[name] = { time, items }: per item its number in base 36, three characters, and "+" when the player's own game saw they have it, or "-".

local lists = {} -- name -> { text, list }, so a text is read once

function GG.wishRecords() -- everything there is, also for Sync.lua
  local db = GG.db()
  db.wishes = db.wishes or {}
  return db.wishes
end

-- A player's list, in the order they made it: { { id =, got = }, ... }
function GG.wishesOf(name)
  local rec = GG.db() and GG.wishRecords()[name]
  if not rec then return {} end
  local known = lists[name]
  if known and known[1] == rec[2] then return known[2] end
  local out, there = {}, {}
  for id, got in string.gmatch(rec[2], "([0-9a-z][0-9a-z][0-9a-z])([+-])") do
    id = tonumber(id, 36)
    if _len(out) < MOST and id > 0 and not there[id] then there[id] = true; out[_len(out) + 1] = { id = id, got = got == "+" } end
  end
  lists[name] = { rec[2], out }
  return out
end

local function changed(name)
  local m = GG.member(name)
  if m then m.search = nil end -- the search box looks at these too
  GG.changed(true)
end

local function save(list) -- your own
  local out, all = {}, GG.wishRecords()
  for i, w in ipairs(list) do out[i] = string.sub("00" .. GG.to36(w.id), -3) .. (w.got and "+" or "-") end
  local old = all[GG.me]
  all[GG.me] = { math.max(GG.now(), old and old[1] + 1 or 0), table.concat(out) }
  GG.shareWishes()
  changed(GG.me)
end

function GG.fileWishes(name, t, text) -- someone else's, from Sync.lua
  local all = GG.wishRecords()
  if t > GG.now() + 600 or all[name] and t <= all[name][1] or _len(text) > 4 * MOST then return end
  all[name] = { t, text }
  changed(name)
end

function GG.wished(id) -- whether it is on your own list
  for _, w in ipairs(GG.wishesOf(GG.me)) do if w.id == id then return true end end
  return false
end

local function carried(id) return GetItemCount(id, true) > 0 end -- worn, in the bags or in the bank

function GG.toggleWish(id)
  if not id or not GG.db() or id >= 46656 then return end
  local list, off = {}, false
  for _, w in ipairs(GG.wishesOf(GG.me)) do if w.id == id then off = true else list[_len(list) + 1] = w end end
  if not off then
    if _len(list) >= MOST then GG.say("Wishlist full"); return end
    list[_len(list) + 1] = { id = id, got = carried(id) }
  end
  save(list)
end

-- Whether a player has what is on their list: their own game said so, or it was seen worn or looted.
local function has(m, w) return w.got or GG.owned(m)[w.id] == true end

function GG.wanted(id) -- on your own list, and you don't have it yet
  local me = GG.member(GG.me)
  for _, w in ipairs(GG.wishesOf(GG.me)) do if w.id == id then return not (me and has(me, w) or w.got) end end
  return false
end

-- What a player still wants, for the item search.
function GG.openWishes(m)
  local out = {}
  for _, w in ipairs(GG.wishesOf(m.name)) do if not has(m, w) then out[_len(out) + 1] = w.id end end
  return out
end

local function lookInBags()
  if not GG.started then return end
  local list, new = {}, false
  for i, w in ipairs(GG.wishesOf(GG.me)) do
    local got = w.got or carried(w.id)
    if got ~= w.got then new = true end
    list[i] = { id = w.id, got = got }
  end
  if new then save(list) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", lookInBags)

-- Where items come from, and finding them --------------------------------------------------------------------------

local index, byId -- { id =, name =, who =, where =, quality =, words = }, the best first; id -> the same

local function build()
  index, byId = {}, {}
  local function add(id, name, who, where, quality)
    if byId[id] then return end
    local e = { id = id, name = name, who = who, where = where, quality = quality, words = string.lower(name .. " " .. who .. " " .. where), title = string.lower(name) }
    index[_len(index) + 1], byId[id] = e, e
  end
  for _, group in ipairs(GG.WISHES) do
    for _, item in ipairs(GG.split(group[3], ";")) do
      local id, mark, name = string.match(item, "^(%d+)([+-]?) (.+)$")
      add(tonumber(id), name, group[1], group[2], mark == "-" and 3 or mark == "+" and 5 or 4)
    end
  end
  for _, prof in ipairs(GG.CRAFT_PROFS) do
    for _, group in ipairs(GG.craftGroups(prof)) do
      for _, craft in ipairs(group) do if craft.item then add(craft.item, GG.craftName(craft), prof, "Crafted", 1) end end
    end
  end
end

local function sourceOf(id) -- "Nefarian, Blackwing Lair"
  if not index then build() end
  local e = byId[id]
  if not e then return "" end
  return e.who .. (e.who ~= "" and e.where ~= "" and ", " or "") .. e.where
end

-- The items with all these words in their name or in where they come from; those whose name starts with it first.
function GG.findWishes(text)
  if not index then build() end
  text = strtrim(string.lower(text))
  local words, out, at = GG.split(text, " "), {}, {}
  if tonumber(text) then return { tonumber(text) } end
  for place, e in ipairs(index) do
    local hit = true
    for _, word in ipairs(words) do if not string.find(e.words, word, 1, true) then hit = false; break end end
    if hit then
      local from = string.find(e.title, text, 1, true)
      out[_len(out) + 1] = e.id
      at[e.id] = place + (from == 1 and 0 or from and 10000 or 20000)
    end
  end
  table.sort(out, function(a, b) return at[a] < at[b] end)
  return out
end

-- In the window ----------------------------------------------------------------------------------------------------

-- Lets a right click on a button put its item on your list, and says so in its tooltip. idOf() gives the item. To be called when the button
-- has its scripts.
function GG.wishable(button, idOf)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local click, enter = button:GetScript("OnClick"), button:GetScript("OnEnter")
  local function point(a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_)
    enter(a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_)
    local id = idOf()
    if not id or not GameTooltip:IsShown() then return end
    if GG.wished(id) then GameTooltip:AddLine("On your wishlist", GG.kit.hexColor(GG.kit.hue.blue))
    else GameTooltip:AddLine("Right-click: add to wishlist", unpack(GG.kit.soft)) end
    GameTooltip:Show()
  end
  button:SetScript("OnEnter", point)
  button:SetScript("OnClick", function(self, mouse, a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_)
    if mouse ~= "RightButton" then if click then click(self, mouse, a1_, a2_, a3_, a4_, a5_, a6_, a7_, a8_, a9_) end return end
    local id = idOf()
    if not id then return end
    GG.toggleWish(id)
    if button:IsVisible() then point(self) end -- its tooltip changes at once
  end)
end

-- The page: the list, or what was found for the text in the box, and at the right who else wants the item under the mouse. ------

local ROWS, STEP, PEOPLE, APART = 10, 35, 12, 29
local LEFT, RIGHT, HEIGHT = 400, 216, 403
local panel, kit, player
local ids, offset, manOffset = {}, 0, 0 -- the items on the rows
local chosen, pointed -- the item that was clicked, and the one under the mouse

local function searching() return player ~= nil and player.name == GG.me and string.len(strtrim(panel.box:GetText() or "")) >= 2 end

local function wishers(id) -- who has it on their list: { member, whether they have it by now }, those who don't first
  local out = {}
  for _, m in ipairs(GG.members()) do
    for _, w in ipairs(GG.wishesOf(m.name)) do if w.id == id then out[_len(out) + 1] = { m, has(m, w) } end end
  end
  table.sort(out, function(a, b)
    if a[2] ~= b[2] then return b[2] end
    return a[1].name < b[1].name
  end)
  return out
end

local function drawWho()
  local id = pointed or chosen
  local list = id and wishers(id) or {}
  manOffset = math.max(0, math.min(manOffset, _len(list) - PEOPLE))
  panel.who:SetShown(_len(ids) > 0)
  local open = 0
  for _, w in ipairs(list) do if not w[2] then open = open + 1 end end
  panel.count:SetText(open)
  for i, man in ipairs(panel.people) do
    local w = list[i + manOffset]
    man.who = w
    man:SetShown(w ~= nil)
    if w then
      man.class:Class(w[1].class)
      man.text:SetText(kit.color(w[2] and kit.hue.off or kit.class[w[1].class or ""], w[1].name))
      man.check:SetShown(w[2])
    end
  end
  panel.peopleBar:Place(manOffset, PEOPLE, _len(list), PEOPLE * APART - 5)
end

local function draw()
  local own, search, done, got = player.name == GG.me, searching(), {}, 0
  panel.box:SetShown(own)
  panel.clear:SetShown(own and (panel.box:GetText() or "") ~= "")
  panel.title:SetShown(not own)
  ids = {}
  local wishes = GG.wishesOf(player.name)
  for _, w in ipairs(wishes) do if has(player, w) then done[w.id] = true; got = got + 1 end end
  if search then ids = GG.findWishes(panel.box:GetText())
  else
    for _, w in ipairs(wishes) do if not done[w.id] then ids[_len(ids) + 1] = w.id end end
    for _, w in ipairs(wishes) do if done[w.id] then ids[_len(ids) + 1] = w.id end end
  end
  panel.total:SetText(_len(wishes) > 0 and got .. "/" .. _len(wishes) or "")
  panel.gotten:SetShown(_len(wishes) > 0)
  panel.gotten:SetPoint("TOPLEFT", panel, "TOPLEFT", 386 - 5 - 14 - math.ceil(panel.total:GetStringWidth()), -13)
  panel.none:SetText(_len(ids) == 0 and (search and "None" or "Empty") or "")
  offset = math.max(0, math.min(offset, _len(ids) - ROWS))
  local there = false
  for _, id in ipairs(ids) do if id == chosen then there = true end end
  if not there then chosen = ids[1] end
  for i, row in ipairs(panel.rows) do
    local id = ids[i + offset]
    row.id = id
    row:SetShown(id ~= nil)
    if id then
      local item, e, off = GG.item(id), byId and byId[id], done[id] and not search
      local hex = kit.quality[item.loading and e and e.quality or item[2]] or "ffffff"
      row.tile.icon:SetTexture(GG.itemIcon(id))
      row.tile.icon:SetDesaturated(off == true)
      local light = off and 0.5 or kit.light
      row.tile.icon:SetVertexColor(light, light, light)
      if off then row.tile:Color(0.3, 0.33, 0.4) else row.tile:Color(kit.hexColor(hex)) end
      row.text:SetText(kit.color(off and kit.hue.off or hex, item.loading and e and e.name or item[1]))
      row.source:SetText(sourceOf(id))
      row.source:SetTextColor(unpack(off and kit.off or kit.soft))
      row.check:SetShown(done[id] == true)
      row.remove:SetShown(own and not search)
      row.add:SetText(search and (GG.wished(id) and kit.color(kit.hue.soft, "Added") or kit.color(kit.hue.blue, "Add")) or "")
      row.fill:SetVertexColor(1, 1, 1, id == chosen and 0.12 or 0)
      local others, all = 0, 0 -- the same number as over the names on the right
      for _, w in ipairs(wishers(id)) do
        if not w[2] then
          all = all + 1
          if w[1] ~= player then others = others + 1 end
        end
      end
      row.others = others
      row.users:SetShown(others > 0)
      row.number:SetText(others > 0 and all or "")
    end
  end
  panel.bar:Place(offset, ROWS, _len(ids), ROWS * STEP - 3)
  drawWho()
end

local function buildBox()
  local box = CreateFrame("EditBox", "GuildyGearWish", panel)
  box:SetWidth(300)
  box:SetHeight(24)
  box:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -9)
  kit.setFont(box, 14)
  box:SetTextColor(unpack(kit.ink))
  box:SetTextInsets(25, 26, 0, 0)
  box:SetAutoFocus(false)
  kit.glyph(box, "ARTWORK", "search", 7, -6, 12, 0.62, 0.65, 0.7)
  local edge = kit.round(box, "BACKGROUND", 0, -1, 1, 302, 26, 4, { 0.21, 0.23, 0.295 })
  kit.round(box, "BORDER", 0, 0, 0, 300, 24, 3, kit.tone.hole)
  local hint = kit.label(box, 13, 25, -4, 200)
  hint:SetTextColor(unpack(kit.soft))
  hint:SetText("Add item")
  box:SetScript("OnTextChanged", function()
    hint:SetShown((box:GetText() or "") == "" and not box:HasFocus())
    offset, manOffset, pointed, chosen = 0, 0, nil, nil
    if player then draw() end
  end)
  box:SetScript("OnEditFocusGained", function() edge:SetVertexColor(kit.accent[1], kit.accent[2], kit.accent[3]); hint:Hide() end)
  box:SetScript("OnEditFocusLost", function() edge:SetVertexColor(0.21, 0.23, 0.295); hint:SetShown((box:GetText() or "") == "") end)
  box:SetScript("OnEscapePressed", function() box:SetText(""); box:ClearFocus() end)
  box:SetScript("OnEnterPressed", function() -- the first one that was found
    if searching() and ids[1] and not GG.wished(ids[1]) then GG.toggleWish(ids[1]) end
    box:SetText("")
    box:ClearFocus()
  end)
  -- With the cursor in the box, a shift click on any item in the game (bags, chat, other addons) puts it on the list.
  hooksecurefunc("ChatEdit_InsertLink", function(link)
    local id = box:IsVisible() and box:HasFocus() and tonumber(string.match(link or "", "item:(%d+)"))
    if not id then return end
    box:SetText("")
    if not GG.wished(id) then GG.toggleWish(id) end
  end)
  panel.box = box
  panel.clear = CreateFrame("Button", nil, box)
  panel.clear:SetWidth(24)
  panel.clear:SetHeight(24)
  panel.clear:SetPoint("TOPLEFT", box, "TOPLEFT", 276, 0)
  kit.glyph(panel.clear, "OVERLAY", "close", 6, -6, 12, 0.62, 0.65, 0.7)
  panel.clear:SetScript("OnClick", function() box:SetText(""); box:ClearFocus() end)
end

local function buildRow(i, area)
  local row = CreateFrame("Button", nil, area)
  row:SetWidth(380)
  row:SetHeight(STEP - 2)
  row:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -(i - 1) * STEP)
  row.fill = kit.round(row, "BACKGROUND", 0, 0, 0, 380, STEP - 2, 3, { 1, 1, 1 }, 0)
  row.hover = kit.round(row, "BORDER", 0, 0, 0, 380, STEP - 2, 3, { 1, 1, 1 }, 0.08)
  row.hover:Hide()
  row.tile = kit.iconTile(row, "ARTWORK", 4, -4, 25, 2)
  row.text = kit.label(row, 13, 40, -1, 256)
  row.source = kit.label(row, 11, 40, -17, 256)
  row.users = kit.glyph(row, "ARTWORK", "users", 302, -10, 13, 0.62, 0.65, 0.7)
  row.number = kit.label(row, 12, 318, -9, 18)
  row.check = kit.glyph(row, "ARTWORK", "check", 336, -9, 15, kit.hexColor(kit.hue.green))
  row.add = kit.label(row, 12, 326, -9, 46, "RIGHT")
  row.remove = CreateFrame("Button", nil, row)
  row.remove:SetWidth(24)
  row.remove:SetHeight(24)
  row.remove:SetPoint("TOPLEFT", row, "TOPLEFT", 354, -5)
  local red = kit.round(row.remove, "ARTWORK", 0, 0, 0, 24, 24, 3, { 0.8, 0.22, 0.22 })
  red:Hide()
  kit.glyph(row.remove, "OVERLAY", "close", 6, -6, 12, 0.62, 0.65, 0.7)
  row.remove:SetScript("OnEnter", function() red:Show() end)
  row.remove:SetScript("OnLeave", function() red:Hide() end)
  row.remove:SetScript("OnClick", function() GG.toggleWish(row.id) end)
  row:SetScript("OnEnter", function()
    row.hover:Show()
    if pointed ~= row.id then pointed, manOffset = row.id, 0; drawWho() end
    GameTooltip:SetOwner(row, "ANCHOR_LEFT") -- away from who wants it
    GameTooltip:SetHyperlink("item:" .. row.id)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function()
    row.hover:Hide()
    GameTooltip:Hide()
    pointed = nil
    drawWho()
  end)
  row:SetScript("OnClick", function()
    chosen, manOffset = row.id, 0
    if searching() then GG.toggleWish(row.id) else draw() end
  end)
  GG.wishable(row, function() return row.id end)
  return row
end

local function buildPage()
  kit = GG.kit
  panel = CreateFrame("Frame", "GuildyGearWishes", kit.stage)
  panel:SetPoint("TOPLEFT", kit.stage, "TOPLEFT", 262, -182)
  panel:SetWidth(624)
  panel:SetHeight(HEIGHT)
  panel:SetFrameLevel(kit.stage:GetFrameLevel() + 10)
  panel:EnableMouse(true)
  kit.onWheel(panel, function(delta) offset, pointed = offset - 2 * delta, nil; draw() end)
  kit.sheet(panel, "BACKGROUND", -8, 0, 0, LEFT, HEIGHT, 4, kit.tone.sheet)
  buildBox()
  panel.title = kit.label(panel, 14, 14, -12, 200)
  panel.title:SetText("Wants")
  panel.total = kit.label(panel, 13, 326, -13, 60, "RIGHT")
  panel.total:SetTextColor(unpack(kit.soft))
  panel.gotten = kit.glyph(panel, "ARTWORK", "check", 326, -13, 14, kit.hexColor(kit.hue.green)) -- so 2/7 reads as: has 2 of the 7
  panel.none = kit.label(panel, 13, 14, -50, 200)
  panel.none:SetTextColor(unpack(kit.soft))
  local area = CreateFrame("Frame", nil, panel)
  area:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -46)
  area:SetWidth(380)
  area:SetHeight(ROWS * STEP)
  panel.rows, panel.people = {}, {}
  for i = 1, ROWS do panel.rows[i] = buildRow(i, area) end
  panel.bar = kit.scrollbar(panel, LEFT - 11, -46, function(first) offset = first; draw() end)

  local who = CreateFrame("Frame", nil, panel) -- who wants the item
  who:SetPoint("TOPLEFT", panel, "TOPLEFT", LEFT + 8, 0)
  who:SetWidth(RIGHT)
  who:SetHeight(HEIGHT)
  kit.sheet(who, "BACKGROUND", -8, 0, 0, RIGHT, HEIGHT, 4, kit.tone.sheet)
  kit.onWheel(who, function(delta) manOffset = manOffset - 2 * delta; drawWho() end)
  kit.label(who, 14, 14, -12, 120):SetText("Wanted by")
  panel.count = kit.label(who, 13, 142, -13, 60, "RIGHT")
  for i = 1, PEOPLE do
    local man = CreateFrame("Button", nil, who)
    man:SetWidth(198)
    man:SetHeight(APART - 3)
    man:SetPoint("TOPLEFT", who, "TOPLEFT", 8, -46 - (i - 1) * APART)
    man.hover = kit.round(man, "BORDER", 0, 0, 0, 198, APART - 3, 3, { 1, 1, 1 }, 0.08)
    man.hover:Hide()
    man.class = kit.classTile(man, "ARTWORK", 5, -4, 18, 1)
    man.text = kit.label(man, 13, 33, -5, 130)
    man.check = kit.glyph(man, "ARTWORK", "check", 176, -6, 14, kit.hexColor(kit.hue.green))
    man:SetScript("OnEnter", function() man.hover:Show() end)
    man:SetScript("OnLeave", function() man.hover:Hide() end)
    man:SetScript("OnClick", function() if man.who then kit.open(man.who[1]) end end)
    panel.people[i] = man
  end
  panel.peopleBar = kit.scrollbar(who, RIGHT - 9, -46, function(first) manOffset = first; drawWho() end)
  panel.who = who
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel or not panel:IsVisible() then return end
  local own, search = player.name == GG.me, searching()
  if own then add(panel.box, "Add item") end
  add(panel.total, "Items they have", nil, "RIGHT")
  for _, row in ipairs(panel.rows) do
    if row.id then
      add(row, search and "Add to wishlist" or "Wanted item")
      if row.others > 0 then add(row, "Players wanting it", nil, { 300, 7, 28, 18 }) end
      add(row.check, "Already has it")
      add(row.remove, "Remove item")
    end
  end
  add(panel.count, "Players wanting it", nil, "RIGHT")
  for _, man in ipairs(panel.people) do
    add(man, "Open player")
    add(man.check, "Already has it")
  end
end)

-- Called by Stats.lua. m is nil when the page isn't the one on screen.
function GG.showWishes(m)
  if not m then if panel then panel:Hide() end return end
  if not panel then buildPage() end
  if player ~= m and (not player or player.name ~= m.name) then
    player, chosen, pointed, offset, manOffset = nil, nil, nil, 0, 0
    panel.box:SetText("")
  end
  player = m
  draw()
  panel:Show()
end
