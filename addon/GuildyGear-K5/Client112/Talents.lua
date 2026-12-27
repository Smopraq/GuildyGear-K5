setfenv(1, GuildyGear.env) -- Talents: your own go to guildmates as a short text, and the Talents page shows a player's three trees.
-- Players without the addon can't share theirs: for them it shows popular builds to go through, and calls them estimated.
local _, GG = "GuildyGear-K5", GuildyGear

local FULL, SOME, NONE = { 0.9, 0.72, 0.2 }, { 0.3, 0.78, 0.5 }, { 0.34, 0.38, 0.46 }
local trees = {} -- class -> three lists of { row, column, points, spells, row and column of the talent it needs }

local function treesOf(class)
  if trees[class] or not GG.TREES[class] then return trees[class] end
  local out = {}
  for i, tree in ipairs(GG.TREES[class]) do
    local list = { name = tree[1], picture = tree[2] }
    for _, text in ipairs(GG.split(tree[3], " ")) do
      local row, column, points, spells, needRow, needColumn = string.match(text, "^(%d)(%d)(%d):([%d,]+)>?(%d?)(%d?)$")
      local ids = {}
      for id in string.gmatch(spells, "%d+") do ids[_len(ids) + 1] = tonumber(id) end
      list[_len(list) + 1] = { tonumber(row), tonumber(column), tonumber(points), ids, tonumber(needRow), tonumber(needColumn) }
    end
    out[i] = list
  end
  trees[class] = out
  return out
end
GG.treesOf = treesOf

-- The text: per tree two talents in one character (0-5 points each, in base 36), in the order of GameData.lua.
function GG.writeTalents(class, points)
  local out = {}
  for i, tree in ipairs(treesOf(class)) do
    for j = 1, _len(tree), 2 do out[_len(out) + 1] = GG.to36((points[i][j] or 0) * 6 + (points[i][j + 1] or 0)) end
  end
  return table.concat(out)
end

-- Three lists of points and the three totals, or nil when the text can't be a build of this class.
function GG.readTalents(class, text)
  local all = treesOf(class)
  if not all or not text then return nil end
  local points, totals, at = {}, {}, 1
  for i, tree in ipairs(all) do
    points[i], totals[i] = {}, 0
    for j = 1, _len(tree), 2 do
      local n = tonumber(string.sub(text, at, at), 36)
      if not n then return nil end
      at = at + 1
      points[i][j], points[i][j + 1] = math.floor(n / 6), _mod( n, 6)
    end
    if _len(points[i]) > _len(tree) then points[i][_len(points[i])] = nil end
    for j, talent in ipairs(tree) do
      if points[i][j] > talent[3] then return nil end
      totals[i] = totals[i] + points[i][j]
    end
  end
  if at <= _len(text) or totals[1] + totals[2] + totals[3] > 51 then return nil end
  return points, totals
end

-- Your own build, or nil while the game doesn't have it yet.
function GG.ownTalents()
  local class = GG.className(select(2, UnitClass("player")))
  local all, points, spent = treesOf(class), {}, 0
  if not all or not GetNumTalentTabs or GetNumTalentTabs() ~= 3 then return nil end
  for i, tree in ipairs(all) do
    local places = {}
    for j, talent in ipairs(tree) do places[talent[1] * 10 + talent[2]] = j end
    points[i] = {}
    if GetNumTalents(i) ~= _len(tree) then return nil end
    for n = 1, _len(tree) do
      local _, _, row, column, rank = GetTalentInfo(i, n)
      local j = row and places[row * 10 + column]
      if not j then return nil end
      points[i][j] = rank
      spent = spent + rank
    end
  end
  return spent > 0 and GG.writeTalents(class, points) or nil
end

-- What to call the build of a player: "31/20/0   Synced 24 Dec 17:24" and true, or the spec that fits the gear and false.
function GG.buildText(m, spec, shown)
  local points, totals = GG.readTalents(m.class, m.talents and m.talents.text)
  if not points then return spec and spec ~= shown and spec or "", false end -- shown: what the title says already
  return table.concat(totals, "/") .. "   Synced " .. GG.when(m.talents.at), true
end

-- Popular builds, for players whose own isn't known ----------------------------------------------------------------

-- The points of a build in Builds.lua, as readTalents gives them.
function GG.readBuild(class, text)
  local points, totals, at = {}, { 0, 0, 0 }, 1
  for i, tree in ipairs(treesOf(class)) do
    local digits = string.match(text, "^%d*", at)
    at = at + _len(digits) + 1
    points[i] = {}
    for j = 1, _len(tree) do
      points[i][j] = tonumber(string.sub(digits, j, j)) or 0
      totals[i] = totals[i] + points[i][j]
    end
  end
  return points, totals
end

local chosen, chosenFor -- which build is on screen, and for whom

-- The build to begin with: of the set's kind (raid or PvP) and spec, or else as close as it gets.
local function fitting(list, who)
  local best, most = 1, -1
  for i, b in ipairs(list) do
    local tank = who.spec == "Main tank" and (b[2] == "Protection" or b[2] == "Bear")
    local score = (b[3] == (who.pvp or false) and 2 or 0) + ((tank or b[2] == who.spec) and 1 or 0)
    if score > most then best, most = i, score end
  end
  return best
end

-- The builds to choose from and which one is chosen, or nil when the player's own talents are known. who: see wearer in Window.lua.
function GG.estimates(m, who)
  local list = GG.BUILDS[m.class]
  if not list or GG.readTalents(m.class, m.talents and m.talents.text) then return nil end
  local asked = m.name .. "/" .. who.spec .. (who.pvp and "/PvP" or "")
  if asked ~= chosenFor then chosen, chosenFor = fitting(list, who), asked end
  return list, chosen
end

-- The points of the popular build that stands in for unknown talents in the stats: the one picked on the Talents page, or else the most fitting.
function GG.estimatedTalents(m, who)
  local list = GG.BUILDS[m.class]
  if not list or not who.spec then return nil end
  local asked = m.name .. "/" .. who.spec .. (who.pvp and "/PvP" or "")
  return (GG.readBuild(m.class, list[asked == chosenFor and chosen or fitting(list, who)][4]))
end

function GG.chooseBuild(index)
  chosen = index
  GG.kit.redraw()
end

-- The page ---------------------------------------------------------------------------------------------------------

local WIDTH, HEIGHT, STEP_X, STEP_Y, ICON, TOP = 202, 403, 49, 52, 42, 39
local panel, columns, kit
local builds -- the popular ones, while those are on the page

local function spellIcon(id) return GetSpellTexture and GetSpellTexture(id) or select(3, GetSpellInfo(id)) end

local function place(row, column) return 6 + (column - 1) * STEP_X, -TOP - (row - 1) * STEP_Y end

local function build()
  kit = GG.kit
  panel, columns = CreateFrame("Frame", "GuildyGearTalents", kit.stage), {}
  panel:SetPoint("TOPLEFT", kit.stage, "TOPLEFT", 262, -182)
  panel:SetWidth(624)
  panel:SetHeight(HEIGHT)
  panel:SetFrameLevel(kit.stage:GetFrameLevel() + 10)
  panel:EnableMouse(true)
  kit.onWheel(panel, function(delta) if builds then GG.chooseBuild(_mod((chosen - 1 - delta), _len(builds)) + 1) end end)
  for i = 1, 3 do
    local column = CreateFrame("Frame", nil, panel)
    column:SetPoint("TOPLEFT", panel, "TOPLEFT", (i - 1) * 211, 0)
    column:SetWidth(WIDTH)
    column:SetHeight(HEIGHT)
    kit.sheet(column, "BACKGROUND", 0, 0, 0, WIDTH, HEIGHT, 4, kit.tone.sheet)
    -- The tree's own picture, as bright as in the game. It is 300 by 331 in four files; a column is narrower, so it shows the middle
    -- of it, which lies in the two files on the left.
    column.art = { TopLeft = kit.box(column, "BORDER", 2, -29, 198, 324, 1, 1, 1), BottomLeft = kit.box(column, "BORDER", 2, -353, 198, 48, 1, 1, 1) }
    column.art.TopLeft:SetTexCoord(0.281, 0.891, 0, 1)
    column.art.BottomLeft:SetTexCoord(0.281, 0.891, 0, 0.296)
    kit.sheet(column, "ARTWORK", -8, 0, 0, WIDTH, 30, 4, kit.tone.card) -- a lid
    column.title = kit.label(column, 14, 13, -6, 130)
    column.total = kit.label(column, 14, 137, -6, 50, "RIGHT")
    column.icons, column.lines = {}, {}
    columns[i] = column
  end
end

local function iconButton(column, index)
  local button = column.icons[index]
  if button then return button end
  button = CreateFrame("Button", nil, column)
  button:SetWidth(ICON)
  button:SetHeight(ICON)
  button.frame = kit.round(button, "BACKGROUND", 7, -4, 4, ICON + 8, ICON + 8, 4, { 0, 0, 0 }) -- black around it, so it stands out from the picture behind
  button.tile = kit.iconTile(button, "BORDER", 0, 0, ICON, 2)
  button.icon = button.tile.icon
  button.badge = kit.round(button, "ARTWORK", 1, ICON - 18, -ICON + 15, 20, 17, 2, { 0, 0, 0 })
  button.points = kit.label(button, 13, ICON - 18, -ICON + 15, 20, "CENTER")
  button:SetScript("OnEnter", function()
    local talent, points = button.talent, button.count
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("spell:" .. (talent[4][math.max(points, 1)] or talent[4][_len(talent[4])])) -- a few talents lack the spells of their higher ranks
    GameTooltip:AddLine(points .. "/" .. talent[3], 0.31, 0.82, 0.54)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  column.icons[index] = button
  return button
end

local function line(column, used, x, y, width, height, c)
  local t = column.lines[used + 1] or kit.box(column, "ARTWORK", 0, 0, 1, 1, 1, 1, 1)
  column.lines[used + 1] = t
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", column, "TOPLEFT", x, y)
  t:SetWidth(width)
  t:SetHeight(height)
  t:SetVertexColor(c[1], c[2], c[3], 0.9)
  t:Show()
  return used + 1
end

local function drawTree(column, tree, points, total)
  for side, texture in pairs(column.art) do texture:SetTexture("Interface\\TalentFrame\\" .. tree.picture .. "-" .. side) end
  column.title:SetText(tree.name)
  column.total:SetText(total)
  local used = 0
  for j, talent in ipairs(tree) do
    local button, count = iconButton(column, j), points[j]
    local x, y = place(talent[1], talent[2])
    local c = count == talent[3] and FULL or count > 0 and SOME or NONE
    button.talent, button.count = talent, count
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", column, "TOPLEFT", x, y)
    local picture, off = spellIcon(talent[4][1]) or "Interface\\Icons\\INV_Misc_QuestionMark", count == 0
    button.icon:SetTexture(picture)
    if button.icon.SetDesaturation then button.icon:SetDesaturation(off and 0.85 or 0) else button.icon:SetDesaturated(off) end -- a hint of colour stays
    local light = off and 0.42 or 0.88
    button.icon:SetVertexColor(light, light, light)
    button.tile:Color(c[1], c[2], c[3], count > 0 and 0.15 or 0)
    button.points:SetText(count)
    button.points:SetTextColor(c[1], c[2], c[3])
    button.points:SetShown(count ~= 0)
    button.badge:SetShown(count ~= 0)
    button:Show()
    if talent[5] then -- from the talent it needs: sideways first, then down
      local fromX, fromY = place(talent[5], talent[6])
      local middle, top = x + ICON / 2 - 1, fromY - ICON
      if fromX ~= x then
        top = fromY - ICON / 2 + 1
        local from = fromX < x and fromX + ICON or x + (talent[5] == talent[1] and ICON or ICON / 2 - 1)
        local to = fromX < x and x + (talent[5] == talent[1] and 0 or ICON / 2 + 1) or fromX
        used = line(column, used, from, top, to - from, 2, c)
      end
      if talent[5] ~= talent[1] then used = line(column, used, middle, top, 2, top - y, c) end
    end
  end
  for j = _len(tree) + 1, _len(column.icons) do column.icons[j]:Hide() end
  for j = used + 1, _len(column.lines) do column.lines[j]:Hide() end
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if not panel or not panel:IsVisible() then return end
  for _, column in ipairs(columns) do
    add(column.total, "Points in tree", nil, "RIGHT")
    for _, button in ipairs(column.icons) do
      if button.count then add(button, button.count == 0 and "Not taken" or button.count == button.talent[3] and "Full points" or "Not full yet") end
    end
  end
end)

-- Called by Stats.lua. m is nil when the page isn't the one on screen.
function GG.showTalents(m, who)
  if not m then if panel then panel:Hide() end return end
  if not panel then build() end
  local all = treesOf(m.class)
  if not all then panel:Hide(); return end
  local points, totals = GG.readTalents(m.class, m.talents and m.talents.text)
  builds = GG.estimates(m, who)
  if builds then points, totals = GG.readBuild(m.class, builds[chosen][4]) end
  for i = 1, 3 do drawTree(columns[i], all[i], points[i], totals[i]) end
  panel:Show()
end
