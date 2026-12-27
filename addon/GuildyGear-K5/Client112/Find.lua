setfenv(1, GuildyGear.env) -- Item search: which items and rare crafts match the search box, and who wears, owns or can make them. Drawn over the gear side of the window.
local _, GG = "GuildyGear-K5", GuildyGear

local ROWS, STEP, PEOPLE, APART = 18, 27, 12, 35 -- items close together, people on a card each
local panel, title, kit
local items = {}                    -- the matching items
local itemOffset, manOffset = 0, 0
local chosen, lastText = nil, nil -- chosen: id of the item whose owners are listed

-- Every item with the text in its name that one of these members has, best item first:
-- { id, name, quality, level, link gear entry, who = { { member, set number or nil } } }. A set number means they were seen wearing it.
function GG.findItems(text, members)
  local out, byId, other = {}, {}, {} -- other: ids whose name doesn't match, so each name is looked at once
  local function add(m, g, worn, wants)
    if other[g[1]] then return end
    local item = byId[g[1]]
    if not item then
      local info = GG.item(g[1])
      if info.loading or not string.find(string.lower(info[1]), text, 1, true) then other[g[1]] = true; return end
      item = { id = g[1], name = info[1], quality = info[2], level = info[3] or 0, gear = g, who = {}, has = {}, wants = 0 }
      byId[g[1]] = item
      table.insert(out, item)
    end
    local known = item.has[m]
    if not known then
      item.has[m] = { m, worn, wants and kit.color(kit.hue.gold, "Wants"), wants }
      if wants then item.wants = item.wants + 1 end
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
      for _, id in ipairs(GG.openWishes(m)) do add(m, { id, "", 0, false, 0 }, nil, true) end
    end
  end
  table.sort(out, function(a, b)
    if a.level ~= b.level then return a.level > b.level end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  for _, item in ipairs(out) do
    table.sort(item.who, function(a, b)
      if a[4] ~= b[4] then return a[4] == true end -- who wants it first
      if (a[2] ~= nil) ~= (b[2] ~= nil) then return a[2] ~= nil end
      return a[1].name < b[1].name
    end)
  end
  return out
end

-- The rare crafts with the text in their name, those someone can make first: like the items, with craft = instead of a gear entry.
-- who = { member, nil, what the note says, whether there is a player to open }
local function findCrafts(text)
  local out = {}
  for _, prof in ipairs(GG.CRAFT_PROFS) do
    local who
    for _, group in ipairs(GG.craftGroups(prof)) do
      for _, craft in ipairs(group) do
        local name = GG.craftName(craft)
        if string.find(string.lower(name), text, 1, true) then
          who = who or GG.crafters(prof)
          local list = {}
          for _, w in ipairs(who[craft.spell] or {}) do
            list[_len(list) + 1] = { w.m or { name = w.name, class = w.class }, nil, w.hand and kit.color(kit.hue.amber, "Added by hand") or kit.color(kit.hue.blue, "Crafter"), w.m ~= nil }
          end
          if _len(list) > 0 or not craft.later then
            out[_len(out) + 1] = { id = "c" .. craft.spell, craft = craft, name = name, quality = craft.item and GG.item(craft.item)[2] or 1, who = list, at = _len(out) }
          end
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if (_len(a.who) > 0) ~= (_len(b.who) > 0) then return _len(a.who) > 0 end
    return a.at < b.at
  end)
  return out
end

local function iconOf(item) return item.craft and GG.craftIcon(item.craft) or GG.itemIcon(item.id) end

local function clamp(offset, total, rows)
  return math.max(0, math.min(offset, total - rows))
end

local function range(offset, total, rows)
  if total <= rows then return "" end
  return (offset + 1) .. "-" .. math.min(offset + rows, total) .. "/" .. total
end

-- How many have it, and beside a star how many want it. A zero is left out when there is a star.
local function counts(on, item)
  local wants = item.wants or 0
  local have = _len(item.who) - wants
  on.count:SetText((have > 0 or wants == 0) and have or "")
  on.wants:SetText(wants > 0 and wants or "")
  on.star:SetShown(wants > 0)
  return have > 0 and wants > 0
end

local function draw()
  local current = items[1]
  if not current then return end
  for _, item in ipairs(items) do if item.id == chosen then current = item end end
  chosen = current.id
  itemOffset, manOffset = clamp(itemOffset, _len(items), ROWS), clamp(manOffset, _len(current.who), PEOPLE)
  panel.left:SetText(range(itemOffset, _len(items), ROWS))
  panel.right:SetText(range(manOffset, _len(current.who), PEOPLE))
  local hero, hex = panel.hero, kit.quality[current.quality] or "ffffff"
  hero.tile.icon:SetTexture(iconOf(current))
  local red, green, blue = kit.hexColor(hex)
  hero.tile:Color(red, green, blue, 0)
  hero.text:SetText(kit.color(hex, current.name))
  local both = counts(hero, current)
  hero.count:SetPoint("TOPLEFT", hero, "TOPLEFT", 254, both and -10 or -21)
  hero.wants:SetPoint("TOPLEFT", hero, "TOPLEFT", 254, both and -38 or -24)
  hero.star:SetPoint("TOPLEFT", hero, "TOPLEFT", 257, both and -40 or -26)
  local long = hero.text:GetStringWidth() > 180 -- a long name takes two lines
  hero.text:SetHeight(long and 38 or 18)
  hero.text:SetPoint("TOPLEFT", hero, "TOPLEFT", 70, long and -14 or -24)
  panel.craft = current.craft
  for i = 1, ROWS do
    local row, item = panel.items[i], items[i + itemOffset]
    row.item = item
    if item then
      row.tile.icon:SetTexture(iconOf(item))
      row.craft:SetShown(item.craft ~= nil)
      row.tile:Color(kit.hexColor(kit.quality[item.quality] or "ffffff"))
      row.text:SetText(kit.color(kit.quality[item.quality] or "ffffff", item.name))
      local two = counts(row, item)
      row.wants:SetPoint("TOPLEFT", row, "TOPLEFT", two and 226 or 254, -4)
      row.star:SetPoint("TOPLEFT", row, "TOPLEFT", two and 233 or 261, -5)
      row.text:SetWidth(two and 186 or 210)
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
      man.note:SetText(w[3] or w[2] and kit.color(kit.hue.green, "Worn") or kit.color(kit.hue.soft, "Looted"))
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
  hero.wants = kit.label(hero, 15, 254, -24, 40, "RIGHT")
  hero.star = kit.glyph(hero, "ARTWORK", "star", 254, -26, 14, kit.hexColor(kit.hue.gold))
  panel.hero = hero
  panel.items = list(12, -38, 298, ROWS, STEP, function(by) itemOffset = itemOffset + by end)
  panel.people = list(322, -74, 310, PEOPLE, APART, function(by) manOffset = manOffset + by end)
  for _, row in ipairs(panel.items) do local row = row
    row.fill = kit.round(row, "BACKGROUND", 6, 0, 0, 298, STEP - 4, 3, { 1, 1, 1 }, 0)
    row.hover = kit.round(row, "BORDER", 0, 0, 0, 298, STEP - 4, 3, { 1, 1, 1 }, 0.08)
    row.hover:Hide()
    row.tile = kit.iconTile(row, "ARTWORK", 9, -2, 19, 1)
    row.text = kit.label(row, 13, 38, -4, 210)
    row.count = kit.label(row, 13, 254, -4, 38, "RIGHT")
    row.count:SetTextColor(1, 1, 1)
    row.wants = kit.label(row, 13, 254, -4, 38, "RIGHT")
    row.star = kit.glyph(row, "ARTWORK", "star", 256, -5, 13, kit.hexColor(kit.hue.gold)) -- how many want it
    row.craft = kit.glyph(row, "ARTWORK", "hammer", 254, -5, 13, 0.42, 0.68, 0.87) -- a craft: who can make it, not who has it
    row:SetScript("OnEnter", function()
      row.hover:Show()
      if not row.item then return end
      GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(row.item.craft and GG.craftLink(row.item.craft) or GG.itemLink(row.item.gear))
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
    row:SetScript("OnClick", function() if row.item then chosen, manOffset = row.item.id, 0; draw() end end)
    GG.wishable(row, function() local item = row.item; return item and (item.craft and item.craft.item or not item.craft and item.id) end)
  end
  for _, man in ipairs(panel.people) do local man = man
    kit.sheet(man, "BACKGROUND", 0, 0, 0, 310, APART - 6, 4, kit.tone.card)
    man.hover = kit.round(man, "BORDER", 0, 0, 0, 310, APART - 6, 4, { 1, 1, 1 }, 0.08)
    man.hover:Hide()
    man.class = kit.classTile(man, "ARTWORK", 5, -5, 19, 1)
    man.text = kit.label(man, 13, 34, -6, 160)
    man.note = kit.label(man, 11, 192, -7, 102, "RIGHT")
    man:SetScript("OnEnter", function() man.hover:Show() end)
    man:SetScript("OnLeave", function() man.hover:Hide() end)
    man:SetScript("OnClick", function() if man.who and (not man.who[3] or man.who[4]) then GameTooltip:Hide(); kit.open(man.who[1], man.who[2]) end end)
  end
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel or not panel:IsVisible() then return end
  add(panel.hero.count, panel.craft and "Players who craft" or "Players with it", nil, "RIGHT")
  add(panel.hero.wants, "Players wanting it", nil, "RIGHT")
  for _, row in ipairs(panel.items) do
    local craft = row.item and row.item.craft
    add(row, craft and "Open craft" or "Open item")
    add(row.wants, "Players wanting it", nil, "RIGHT")
    add(row.count, craft and "Players who craft" or "Players with it", nil, "RIGHT")
  end
  for _, man in ipairs(panel.people) do
    add(man, "Open player")
    if panel.craft then if man.who and string.find(man.who[3], "hand") then add(man.note, "Not confirmed", "guess", "RIGHT") end
    elseif man.who then add(man.note, man.who[4] and "On their wishlist" or man.who[2] and "Seen wearing it" or "Picked up before", nil, "RIGHT") end
  end
end)

-- Called by Window.lua whenever the window is drawn. text is nil when the search doesn't ask for items.
function GG.showFind(text, members)
  if not GG.kit then return end
  if not panel then build() end
  text = text and string.lower(text)
  items = text and GG.findItems(text, members) or {}
  if text then
    local all = findCrafts(text)
    for _, item in ipairs(items) do all[_len(all) + 1] = item end
    items = all
  end
  if _len(items) == 0 then panel:Hide(); kit.cover("find", false); lastText = nil; return end
  if text ~= lastText then lastText, chosen, itemOffset, manOffset = text, nil, 0, 0 end
  draw()
  panel:Show()
  kit.cover("find", true)
end

-- On the game's own tooltips -----------------------------------------------------------------------------------------
-- Alt held over any item, in the bags, on a corpse, in chat, at the auction house or in this window: who has it on their wishlist,
-- as the last lines of its tooltip.

local MOST = 12 -- names
local known
local added = {} -- the tooltips that have the lines now

local function whoWants(id) -- from A to Z
  local out = {}
  for _, m in ipairs(GG.members()) do
    if not m.missing then
      for _, wish in ipairs(GG.openWishes(m)) do if wish == id then out[_len(out) + 1] = m break end end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

local function addLines(tooltip)
  if added[tooltip] or not IsAltKeyDown() then return end
  local _, link = tooltip:GetItem()
  local id = tonumber(string.match(link or "", "item:(%d+)"))
  if not id then return end
  if not known or known.id ~= id or GetTime() - known.at > 2 then known = { id = id, at = GetTime(), list = whoWants(id) } end -- the game sets some tooltips again all the time
  local list, names = known.list, {}
  if _len(list) == 0 then return end
  for n = 1, math.min(_len(list), MOST) do names[n] = "|cff" .. (GG.classColors[list[n].class or ""] or "ffffff") .. list[n].name .. "|r" end
  added[tooltip] = true
  tooltip:AddLine(" ")
  tooltip:AddLine("Wishlist", 1, 0.82, 0) -- the game's own gold
  tooltip:AddLine(table.concat(names, ", ") .. (_len(list) > MOST and "  +" .. _len(list) - MOST or ""), 1, 1, 1, true)
end

local function inWindow(f)
  while f and f ~= GuildyGearFrame do f = f:GetParent() end
  return f ~= nil
end

local TOOLTIPS = { GameTooltip, ItemRefTooltip } -- the second is the one a click on a link in chat opens
for _, tooltip in ipairs(TOOLTIPS) do
  tooltip:HookScript("OnTooltipSetItem", addLines)
  tooltip:HookScript("OnTooltipCleared", function(self) added[self] = nil end)
end

local keys = CreateFrame("Frame")
keys:RegisterEvent("MODIFIER_STATE_CHANGED")
keys:SetScript("OnEvent", function()
  for _, tooltip in ipairs(TOOLTIPS) do
    if tooltip:IsShown() then
      if IsAltKeyDown() then
        addLines(tooltip)
        if added[tooltip] then tooltip:Show() end -- makes it as large as its lines
      elseif added[tooltip] then
        -- Lines can't be taken out, so it is made again. Most of the game's tooltips do that by themselves, several times a second.
        local owner, _, link = tooltip:GetOwner(), tooltip:GetItem()
        if tooltip == ItemRefTooltip then
          tooltip:SetOwner(UIParent, "ANCHOR_PRESERVE")
          tooltip:SetHyperlink(string.match(link, "item:[%-%d:]+"))
          tooltip:Show()
        elseif inWindow(owner) and owner:GetScript("OnEnter") then owner:GetScript("OnEnter")(owner) end
      end
    end
  end
end)
