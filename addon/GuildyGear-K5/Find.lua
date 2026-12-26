-- Item search: which items match the search box, and who wears or owns them. Drawn over the gear side of the window.
local _, GG = ...

local ROWS, STEP, PEOPLE, APART = 18, 27, 12, 35 -- items close together, people on a card each
local panel, title, kit
local items = {}                    -- the matching items
local itemOffset, manOffset = 0, 0
local chosen, lastText = nil, nil -- chosen: id of the item whose owners are listed

-- Every item with the text in its name that one of these members has, best item first:
-- { id, name, quality, level, link gear entry, who = { { member, set number or nil } } }. A set number means they were seen wearing it.
function GG.findItems(text, members)
  local out, byId, other = {}, {}, {} -- other: ids whose name doesn't match, so each name is looked at once
  local function add(m, g, worn)
    if other[g[1]] then return end
    local item = byId[g[1]]
    if not item then
      local info = GG.item(g[1])
      if info.loading or not string.find(string.lower(info[1]), text, 1, true) then other[g[1]] = true; return end
      item = { id = g[1], name = info[1], quality = info[2], level = info[3] or 0, gear = g, who = {}, has = {} }
      byId[g[1]] = item
      table.insert(out, item)
    end
    local known = item.has[m]
    if not known then
      item.has[m] = { m, worn }
      table.insert(item.who, item.has[m])
    elseif worn and not known[2] then known[2] = worn end
  end
  for _, m in ipairs(members) do
    if not m.missing then
      for i, view in ipairs(kit.views(m)) do
        for _, g in pairs(view.gear) do add(m, g, view.seen and not g[4] and i or nil) end
      end
      for _, g in pairs(m.gear) do add(m, g, 1) end
      for _, list in pairs(m.spares) do for _, g in ipairs(list) do add(m, g) end end
      for _, id in ipairs(m.looted) do add(m, { id, "", 0, false, 0 }) end
    end
  end
  table.sort(out, function(a, b)
    if a.level ~= b.level then return a.level > b.level end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  for _, item in ipairs(out) do
    table.sort(item.who, function(a, b)
      if (a[2] ~= nil) ~= (b[2] ~= nil) then return a[2] ~= nil end
      return a[1].name < b[1].name
    end)
  end
  return out
end

local function clamp(offset, total, rows)
  return math.max(0, math.min(offset, total - rows))
end

local function range(offset, total, rows)
  if total <= rows then return "" end
  return (offset + 1) .. "-" .. math.min(offset + rows, total) .. "/" .. total
end

local function draw()
  local current = items[1]
  if not current then return end
  for _, item in ipairs(items) do if item.id == chosen then current = item end end
  chosen = current.id
  itemOffset, manOffset = clamp(itemOffset, #items, ROWS), clamp(manOffset, #current.who, PEOPLE)
  panel.left:SetText(range(itemOffset, #items, ROWS))
  panel.right:SetText(range(manOffset, #current.who, PEOPLE))
  local hero, hex = panel.hero, kit.quality[current.quality] or "ffffff"
  hero.tile.icon:SetTexture(GG.itemIcon(current.id))
  local red, green, blue = kit.hexColor(hex)
  hero.tile:Color(red, green, blue, 0)
  hero.text:SetText(kit.color(hex, current.name))
  hero.count:SetText(#current.who)
  for i = 1, ROWS do
    local row, item = panel.items[i], items[i + itemOffset]
    row.item = item
    if item then
      row.tile.icon:SetTexture(GG.itemIcon(item.id))
      row.tile:Color(kit.hexColor(kit.quality[item.quality] or "ffffff"))
      row.text:SetText(kit.color(kit.quality[item.quality] or "ffffff", item.name))
      row.count:SetText(#item.who)
      if item == current then row.fill:SetVertexColor(1, 1, 1, 0.14) else row.fill:SetVertexColor(1, 1, 1, 0) end
      row:Show()
    else row:Hide() end
  end
  for i = 1, PEOPLE do
    local man, w = panel.people[i], current.who[i + manOffset]
    man.who = w
    if w then
      local hex = kit.class[w[1].class or ""] or "ffffff"
      man.class:Class(w[1].class)
      man.text:SetText(kit.color(hex, w[1].name))
      man.note:SetText(w[2] and kit.color(kit.hue.green, "Worn") or kit.color(kit.hue.soft, "Looted"))
      man:Show()
    else man:Hide() end
  end
end

local function list(x, y, width, count, step, turned)
  local area = CreateFrame("Frame", nil, panel)
  area:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
  area:SetWidth(width)
  area:SetHeight(count * step)
  kit.onWheel(area, function(delta) turned(-3 * delta); draw() end)
  local rows = {}
  for i = 1, count do
    local row = CreateFrame("Button", nil, area)
    row:SetWidth(width)
    row:SetHeight(step - 4)
    row:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -(i - 1) * step)
    rows[i] = row
  end
  return rows
end

local function build()
  kit = GG.kit
  panel = CreateFrame("Frame", "GuildyGearFind", kit.frame)
  panel:SetFrameStrata("DIALOG") -- above the cards and the stats
  panel:SetPoint("TOPLEFT", kit.frame, "TOPLEFT", kit.edge, -48)
  panel:SetWidth(632)
  panel:SetHeight(537)
  panel:EnableMouse(true)
  kit.round(panel, "BACKGROUND", -8, 1, 4, 641, 552, 4, kit.tone.ground)
  kit.sheet(panel, "BACKGROUND", 0, 8, 0, 306, 537, 4, kit.tone.sheet)
  title = kit.label(panel, 14, 20, -12, 200)
  title:SetText("Items")
  panel.left = kit.label(panel, 11, 204, -13, 100, "RIGHT")
  panel.left:SetTextColor(unpack(kit.soft))
  panel.right = kit.label(panel, 11, 518, -520, 104, "RIGHT")
  panel.right:SetTextColor(unpack(kit.soft))
  -- The chosen item, large, and under it a card for everyone who has it.
  local hero = CreateFrame("Frame", nil, panel)
  hero:SetPoint("TOPLEFT", panel, "TOPLEFT", 322, 0)
  hero:SetWidth(310)
  hero:SetHeight(66)
  kit.sheet(hero, "BACKGROUND", 0, 0, 0, 310, 66, 4, kit.tone.card, true)
  hero.tile = kit.iconTile(hero, "ARTWORK", 9, -9, 48, 2)
  hero.text = kit.label(hero, 15, 70, -24, 180)
  hero.count = kit.label(hero, 20, 254, -21, 40, "RIGHT")
  panel.hero = hero
  panel.items = list(12, -38, 298, ROWS, STEP, function(by) itemOffset = itemOffset + by end)
  panel.people = list(322, -74, 310, PEOPLE, APART, function(by) manOffset = manOffset + by end)
  for _, row in ipairs(panel.items) do
    row.fill = kit.round(row, "BACKGROUND", 6, 0, 0, 298, STEP - 4, 3, { 1, 1, 1 }, 0)
    row.hover = kit.round(row, "BORDER", 0, 0, 0, 298, STEP - 4, 3, { 1, 1, 1 }, 0.08)
    row.hover:Hide()
    row.tile = kit.iconTile(row, "ARTWORK", 9, -2, 19, 1)
    row.text = kit.label(row, 13, 38, -4, 210)
    row.count = kit.label(row, 13, 254, -4, 38, "RIGHT")
    row.count:SetTextColor(1, 1, 1)
    row:SetScript("OnEnter", function()
      row.hover:Show()
      if not row.item then return end
      GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(GG.itemLink(row.item.gear))
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
    row:SetScript("OnClick", function() if row.item then chosen, manOffset = row.item.id, 0; draw() end end)
  end
  for _, man in ipairs(panel.people) do
    kit.sheet(man, "BACKGROUND", 0, 0, 0, 310, APART - 6, 4, kit.tone.card)
    man.hover = kit.round(man, "BORDER", 0, 0, 0, 310, APART - 6, 4, { 1, 1, 1 }, 0.08)
    man.hover:Hide()
    man.class = kit.classTile(man, "ARTWORK", 5, -5, 19, 1)
    man.text = kit.label(man, 13, 34, -6, 160)
    man.note = kit.label(man, 11, 192, -7, 102, "RIGHT")
    man:SetScript("OnEnter", function() man.hover:Show() end)
    man:SetScript("OnLeave", function() man.hover:Hide() end)
    man:SetScript("OnClick", function() if man.who then GameTooltip:Hide(); kit.open(man.who[1], man.who[2]) end end)
  end
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel or not panel:IsVisible() then return end
  add(panel.hero.count, "Players with it", nil, "RIGHT")
  for _, row in ipairs(panel.items) do
    add(row, "Open item")
    add(row.count, "Players with it", nil, "RIGHT")
  end
  for _, man in ipairs(panel.people) do
    add(man, "Open player")
    if man.who then add(man.note, man.who[2] and "Seen wearing it" or "Picked up before", nil, "RIGHT") end
  end
end)

-- Called by Window.lua whenever the window is drawn. text is nil when the search doesn't ask for items.
function GG.showFind(text, members)
  if not GG.kit then return end
  if not panel then build() end
  text = text and string.lower(text)
  items = text and GG.findItems(text, members) or {}
  if #items == 0 then panel:Hide(); kit.cover("find", false); lastText = nil; return end
  if text ~= lastText then lastText, chosen, itemOffset, manOffset = text, nil, 0, 0 end
  draw()
  panel:Show()
  kit.cover("find", true)
end
