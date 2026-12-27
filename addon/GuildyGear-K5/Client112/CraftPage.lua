setfenv(1, GuildyGear.env) -- The Professions page: pick a profession, see its rare crafts with the best on top, and who can make each. And the list to tick crafts
-- by hand, for players without the addon: a right click on a profession's icon in the list of players opens it.
local _, GG = "GuildyGear-K5", GuildyGear

local ROWS, STEP, HEAD, ROOM = 13, 34, 28, 335 -- the recipes, three next to each other: how many lines there are, how high one is, how high a heading is, and all of them
local ACROSS, CELL = 3, 201
local NEEDS, SIDE = 7, 32 -- what a craft takes: how many fit, and the size of one
local panel, kit
local shown = 1 -- how many lines the end of the list has room for
local prof, chosen, offset = "Enchanting", nil, 0 -- chosen: the craft whose crafters are in the list of players
local lines, who = {}, {} -- { craft, craft, craft } or { head = "Flasks" }; spell -> its crafters


local function clamp(at, total, rows) return math.max(0, math.min(at, total - rows)) end

local function title(craft) -- under a heading "Weapon" it needn't say "Enchant Weapon" again
  local name = GG.craftName(craft)
  return string.match(name, "^Enchant .- %- (.+)$") or string.match(name, "^Transmute: (.+)$") or name
end

local function gives(craft) -- what an enchant does, "+15 Agi", when its name doesn't say it
  local text = craft.enchant and GG.ENCHANTS[craft.enchant]
  if not text then return "" end
  text = GG.shortEnchant(text)
  local short, name = string.lower(text), string.lower(title(craft))
  return (string.find(name, short, 1, true) or string.find(short, name, 1, true)) and "" or text
end

local function hue(craft)
  return craft.item and kit.quality[GG.item(craft.item)[2]] or kit.quality[1]
end

local function pointAt(frame, craft, side)
  GameTooltip:SetOwner(frame, side or "ANCHOR_RIGHT")
  GameTooltip:SetHyperlink(GG.craftLink(craft))
  GameTooltip:Show()
end

-- The crafts of a profession under their headings, the best on top. On the page those someone can make come first. What comes from Zul'Gurub and later is only there once someone can make it, or with all.
local function listOf(name, all, known)
  local out = {}
  for _, group in ipairs(GG.craftGroups(name)) do
    local some, rest = {}, {}
    for _, craft in ipairs(group) do
      if all or known[craft.spell] then some[_len(some) + 1] = craft elseif not craft.later then rest[_len(rest) + 1] = craft end
    end
    if some[1] or rest[1] then out[_len(out) + 1] = { head = group.title } end
    for _, craft in ipairs(some) do out[_len(out) + 1] = { craft = craft } end
    for _, craft in ipairs(rest) do out[_len(out) + 1] = { craft = craft } end
  end
  return out
end

local function headLine(row, width, down) -- a word and a thin line after it, as in the list of players
  down = down or 6
  row.head, row.line = kit.label(row, 11, 6, -down, 150), kit.box(row, "BORDER", 0, -down - 7, 10, 1, 1, 1, 1, 0.1)
  row.head:SetTextColor(unpack(kit.soft))
  function row:Head(text)
    row.head:SetText(text or "")
    row.line:SetShown(text ~= nil)
    if not text then return end
    local from = 14 + math.ceil(row.head:GetStringWidth())
    row.line:SetPoint("TOPLEFT", row, "TOPLEFT", from, -down - 7)
    row.line:SetWidth(math.max(1, width - 6 - from))
  end
end

local function draw()
  who = GG.crafters(prof)
  local flat, current = listOf(prof, false, who), nil
  for _, line in ipairs(flat) do if line.craft and line.craft == chosen then current = chosen end end
  if not current then -- the best one someone can make
    for _, line in ipairs(flat) do if not current and line.craft and who[line.craft.spell] then current = line.craft end end
    current = current or flat[2].craft
    chosen = current
  end
  lines = {}
  for _, line in ipairs(flat) do
    local last = lines[_len(lines)]
    if line.head then lines[_len(lines) + 1] = line
    elseif last and not last.head and _len(last) < ACROSS then last[_len(last) + 1] = line.craft
    else lines[_len(lines) + 1] = { line.craft } end
  end
  for name, tab in pairs(panel.tabs) do
    local on = name == prof
    tab:Choose(on, 0.3, 0.64, 1)
    if on then tab.tile:Color(0.3, 0.64, 1) else tab.tile:Color(0.42, 0.46, 0.55) end
    local light = on and 1 or 0.7
    tab.tile.icon:SetVertexColor(light, light, light)
  end
  local room = ROOM
  shown = 0
  for i = _len(lines), 1, -1 do -- how far down it can go: until the last one is in sight
    room = room - (lines[i].head and HEAD or STEP)
    if room < 0 then break end
    shown = shown + 1
  end
  offset = clamp(offset, _len(lines), shown)
  local y = 0
  for i, row in ipairs(panel.rows) do
    local line = lines[i + offset]
    local high = line and not line.head and STEP or HEAD
    if y + high > ROOM then line = nil end
    row:SetShown(line ~= nil)
    if line then
      row:SetPoint("TOPLEFT", panel.list, "TOPLEFT", 0, -y)
      row:Head(line.head)
      y = y + high
    end
    for j, cell in ipairs(row.cells) do
      local craft = line and line[j]
      cell.craft = craft
      cell:SetShown(craft ~= nil)
      if craft then
        local many = who[craft.spell] and _len(who[craft.spell]) or 0
        local does, light = gives(craft), many == 0 and 0.45 or kit.light
        cell.fill:SetVertexColor(1, 1, 1, craft == current and 0.14 or 0)
        cell.tile.icon:SetTexture(GG.craftIcon(craft))
        cell.tile.icon:SetDesaturated(many == 0)
        cell.tile.icon:SetVertexColor(light, light, light)
        if many == 0 then cell.tile:Color(0.3, 0.33, 0.4) elseif craft.item then cell.tile:Color(kit.hexColor(hue(craft))) else cell.tile:Color(0.42, 0.46, 0.55) end
                cell.text:SetText(kit.color(many == 0 and "8d97ab" or hue(craft), title(craft)))
        cell.text:SetPoint("TOPLEFT", cell, "TOPLEFT", 39, does == "" and -7 or -1)
        cell.gives:SetText(kit.color(many == 0 and "8d97ab" or kit.hue.soft, does))
        cell.badge:SetShown(many > 0)
        cell.count:SetText(many > 0 and kit.color(who[craft.spell][1].online and kit.hue.green or "d4d9e2", many) or "")
      end
    end
  end
  panel.bar:Place(offset, shown, _len(lines), ROOM - 4)
  local list, hero = who[current.spell] or {}, panel.hero
  local on = string.match(GG.craftName(current), "^Enchant (.-) %- ") -- the enchant's name large, and what it goes on with what it does under it
  local does = on and on .. "  " .. kit.color(kit.hue.green, gives(current)) or ""
  hero.craft = current
  hero.tile.icon:SetTexture(GG.craftIcon(current))
  if current.item then hero.tile:Color(kit.hexColor(hue(current))) else hero.tile:Color(0.42, 0.46, 0.55) end
  hero.text:SetText(kit.color(hue(current), on and title(current) or GG.craftName(current)))
  hero.text:SetPoint("TOPLEFT", hero, "TOPLEFT", 68, does == "" and -23 or -14)
  hero.gives:SetText(does)
  for i, need in ipairs(hero.needs) do
    local n = current.needs[i]
    need.item = n and n[1]
    need:SetShown(n ~= nil)
    if n then
      need.tile.icon:SetTexture(GG.itemIcon(n[1]))
      local item, have = GG.item(n[1]), GetItemCount(n[1], true)
      need.tile:Color(kit.hexColor(kit.quality[item[2]] or "ffffff"))
      need:SetPoint("TOPLEFT", hero, "TOPLEFT", 624 - 6 - (_len(current.needs) - i + 1) * (SIDE + 10), -6)
      need.count:SetText(kit.color(have >= n[2] and kit.hue.green or kit.hue.soft, have .. "/" .. n[2])) -- green: you have them, bank and all
    end
  end
  kit.only(list) -- the list of players shows who can make it
end

local function area(x, y, width, count, step, turned)
  local out = CreateFrame("Frame", nil, panel)
  out:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
  out:SetWidth(width)
  out:SetHeight(count * step)
  kit.onWheel(out, function(delta) turned(-3 * delta); draw() end)
  local rows = {}
  for i = 1, count do
    local row = CreateFrame("Button", nil, out)
    row:SetWidth(width)
    row:SetHeight(step - 4)
    row:SetPoint("TOPLEFT", out, "TOPLEFT", 0, -(i - 1) * step)
    rows[i] = row
  end
  return rows, out
end

local function build()
  kit = GG.kit
  panel = CreateFrame("Frame", "GuildyGearCrafts", kit.frame)
  panel:SetFrameStrata("DIALOG") -- above the cards and the stats
  panel:SetPoint("TOPLEFT", kit.frame, "TOPLEFT", kit.edge, -48)
  panel:SetWidth(632)
  panel:SetHeight(537)
  panel:EnableMouse(true)
  panel:Hide()
  kit.round(panel, "BACKGROUND", -8, 1, 4, 641, 552, 4, kit.tone.ground)

  local back = CreateFrame("Button", "GuildyGearCraftsBack", panel)
  back:SetWidth(146)
  back:SetHeight(30)
  back:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, 0)
  local shade = kit.round(back, "BACKGROUND", 0, 0, 0, 146, 30, 3, { 1, 1, 1 }, 0.08)
  shade:Hide()
  kit.glyph(back, "ARTWORK", "back", 4, -7, 16)
  kit.label(back, 20, 26, -4, 116):SetText("Professions")
  back:SetScript("OnEnter", function() shade:Show() end)
  back:SetScript("OnLeave", function() shade:Hide() end)
  back:SetScript("OnClick", function() GG.toggleCrafts(false) end)

  -- The professions: large pictures with their names under them, the chosen one raised and in full light.
  kit.round(panel, "BACKGROUND", 0, 8, -36, 624, 66, 4, kit.tone.hole)
  panel.tabs = {}
  for i, name in ipairs(GG.CRAFT_PROFS) do local name = name
    local tab = CreateFrame("Button", "GuildyGearCraft" .. name, panel)
    tab:SetWidth(101)
    tab:SetHeight(60)
    tab:SetPoint("TOPLEFT", panel, "TOPLEFT", 11 + (i - 1) * 103, -39)
    local hover = kit.round(tab, "BORDER", 0, 0, 0, 101, 60, 3, { 1, 1, 1 }, 0.08)
    hover:Hide()
    kit.choice(tab, 101, 60)
    tab.tile = kit.iconTile(tab, "ARTWORK", 34, -5, 33, 1)
    tab.tile.icon:SetTexture(kit.profIcon(name))
    tab.text = kit.label(tab, 12, 0, -42, 101, "CENTER")
    tab.text:SetText(name)
    tab:SetScript("OnEnter", function() hover:Show() end)
    tab:SetScript("OnLeave", function() hover:Hide() end)
    tab:SetScript("OnClick", function() prof, chosen, offset = name, nil, 0; draw() end)
    panel.tabs[name] = tab
  end

  kit.sheet(panel, "BACKGROUND", 0, 8, -182, 624, 355, 4, kit.tone.sheet)
  panel.rows, panel.list = area(13, -192, ACROSS * CELL, ROWS, STEP, function(by) offset = offset + (by > 0 and 1 or -1) end)
  for _, row in ipairs(panel.rows) do
    row:EnableMouse(false)
    headLine(row, ACROSS * CELL)
    row.cells = {}
    for j = 1, ACROSS do -- a recipe: its picture with how many can make it in the corner, as the level on a piece of gear, its name and what it does
      local cell = CreateFrame("Button", nil, row)
      cell:SetPoint("TOPLEFT", row, "TOPLEFT", (j - 1) * CELL, 0)
      cell:SetWidth(CELL - 2)
      cell:SetHeight(STEP - 2)
      cell.fill = kit.round(cell, "BACKGROUND", 6, 0, 0, CELL - 2, STEP - 2, 3, { 1, 1, 1 }, 0)
      cell.hover = kit.round(cell, "BORDER", 0, 0, 0, CELL - 2, STEP - 2, 3, { 1, 1, 1 }, 0.08)
      cell.hover:Hide()
      cell.tile = kit.iconTile(cell, "ARTWORK", 3, -2, 28, 1)
      cell.badge = kit.round(cell, "ARTWORK", 4, 18, -17, 14, 14, 2, kit.tone.hole, 0.9)
      cell.count = kit.label(cell, 11, 18, -16, 14, "CENTER")
      cell.text = kit.label(cell, 13, 39, -1, CELL - 42)
      cell.gives = kit.label(cell, 11, 39, -16, CELL - 42)
      cell:SetScript("OnEnter", function() if cell.craft then cell.hover:Show(); pointAt(cell, cell.craft) end end)
      cell:SetScript("OnLeave", function() cell.hover:Hide(); GameTooltip:Hide() end)
      cell:SetScript("OnClick", function() if cell.craft then chosen = cell.craft; draw() end end)
      GG.wishable(cell, function() return cell.craft and cell.craft.item end)
      row.cells[j] = cell
    end
  end
  panel.bar = kit.scrollbar(panel, 622, -192, function(first) offset = first; draw() end)

  -- The chosen craft, large, with what it takes, and under it a card for everyone who can make it.
  local hero = CreateFrame("Frame", nil, panel)
  hero:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -110)
  hero:SetWidth(624)
  hero:SetHeight(66)
  hero:EnableMouse(true)
  kit.sheet(hero, "BACKGROUND", 0, 0, 0, 624, 66, 4, kit.tone.card, true)
  hero.tile = kit.iconTile(hero, "ARTWORK", 9, -9, 48, 2)
  hero.text = kit.label(hero, 18, 68, -14, 250)
  hero.gives = kit.label(hero, 13, 68, -37, 250)
  hero.gives:SetTextColor(unpack(kit.soft))
  hero.needs = {}
  for i = 1, NEEDS do -- what it takes, and how many you have of how many it needs
    local need = CreateFrame("Frame", nil, hero)
    need:SetWidth(SIDE + 10)
    need:SetHeight(54)
    need:EnableMouse(true)
    need.tile = kit.iconTile(need, "ARTWORK", 5, 0, SIDE, 1)
    need.count = kit.label(need, 12, 0, -36, SIDE + 10, "CENTER")
    need:SetScript("OnEnter", function()
      GameTooltip:SetOwner(need, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink("item:" .. need.item)
      GameTooltip:Show()
    end)
    need:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hero.needs[i] = need
  end
  hero:SetScript("OnEnter", function() pointAt(hero, hero.craft, "ANCHOR_LEFT") end)
  hero:SetScript("OnLeave", function() GameTooltip:Hide() end)
  panel.hero = hero
end

-- show: true or false, or nil for the other way around; at: the profession to open it at, else where it was left
function GG.toggleCrafts(show, at)
  if not GG.kit or not GG.db() then return end
  if not panel then
    if show == false then return end
    build()
  end
  if show == nil then show = not panel:IsShown() end
  if show then
    if GG.toggleOptions then GG.toggleOptions(false) end
    if at and at ~= prof then prof, chosen, offset = at, nil, 0 end
    GG.askRoster() -- who is online
    draw()
  end
  panel:SetShown(show)
  if not show then kit.only(nil) end
  kit.cover("crafts", show)
end

function GG.craftsShown() return panel ~= nil and panel:IsShown() end

-- Ticking by hand --------------------------------------------------------------------------------------------------

local TICKS, WIDE = 14, 262
local picker, man, skill, first, all -- all: the lines of the list

local function drawTicks()
  local set, kind = GG.craftsOf(man, skill)
  local own, me = kind == "own", GG.onRoster(GG.me)
  local there = GG.onRoster(man)
  first = clamp(first, _len(all), TICKS)
  picker.icon:SetTexture(kit.profIcon(skill))
  picker.name:SetText(kit.color(there and kit.class[there.class or ""], man))
  -- Where it comes from, or who will see it.
  local shared = me and GG.mayTick(me.rank)
  picker.state:SetText(own and kit.color(kit.hue.green, "Synced") or kit.color(shared and kit.hue.blue or kit.hue.soft, shared and "Shared" or "Not shared"))
  for i, row in ipairs(picker.rows) do
    local line = all[i + first]
    local craft = line and line.craft
    row.craft, row.own = craft, own
    row:SetShown(line ~= nil)
    row:Head(line and line.head)
    row.text:SetText("")
    row.gives:SetText("")
    row.tile:SetShown(craft ~= nil and craft.item ~= nil)
    if craft and craft.item then row.tile.icon:SetTexture(GG.craftIcon(craft)); row.tile:Color(kit.hexColor(hue(craft))) end
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", craft and craft.item and 54 or 30, -4)
    row.box:SetShown(craft ~= nil)
    local on = craft and set and set[craft.spell]
    row.on:SetShown(on == true)
    row.check:SetShown(on == true)
    if craft then row.text:SetText(kit.color(on and hue(craft) or own and kit.hue.off or kit.hue.soft, title(craft))); row.gives:SetText(kit.color(kit.hue.soft, gives(craft))) end
  end
  picker.bar:Place(first, TICKS, _len(all), TICKS * 24 - 4)
end

local function buildTicks()
  kit = GG.kit
  picker = CreateFrame("Frame", "GuildyGearTicks", kit.frame)
  picker:SetFrameStrata("DIALOG")
  picker:SetFrameLevel(60) -- also over the pages
  picker:SetWidth(WIDE)
  picker:SetHeight(46 + TICKS * 24)
  picker:EnableMouse(true)
  kit.onWheel(picker, function(delta) first = first - 3 * delta; drawTicks() end)
  kit.sheet(picker, "BACKGROUND", 0, 0, 0, WIDE, 46 + TICKS * 24, 4, kit.tone.card, true)
  picker.icon = kit.iconTile(picker, "ARTWORK", 9, -9, 20, 1).icon
  picker.name = kit.label(picker, 14, 38, -10, 110)
  picker.state = kit.label(picker, 11, 142, -11, 84, "RIGHT")
  local close = CreateFrame("Button", nil, picker)
  close:SetWidth(24)
  close:SetHeight(24)
  close:SetPoint("TOPLEFT", picker, "TOPLEFT", WIDE - 30, -7)
  local fill = kit.round(close, "ARTWORK", 0, 0, 0, 24, 24, 3, { 0.8, 0.22, 0.22 })
  fill:Hide()
  kit.glyph(close, "OVERLAY", "close", 6, -6, 12)
  close:SetScript("OnEnter", function() fill:Show() end)
  close:SetScript("OnLeave", function() fill:Hide() end)
  close:SetScript("OnClick", function() GG.hideTicks() end)
  picker.rows = {}
  for i = 1, TICKS do
    local row = CreateFrame("Button", nil, picker)
    row:SetWidth(WIDE - 20)
    row:SetHeight(23)
    row:SetPoint("TOPLEFT", picker, "TOPLEFT", 6, -38 - (i - 1) * 24)
    row.hover = kit.round(row, "BORDER", 0, 0, 0, WIDE - 20, 23, 3, { 1, 1, 1 }, 0.08)
    row.hover:Hide()
    row.box = kit.round(row, "ARTWORK", 0, 6, -4, 15, 15, 2, kit.tone.hole)
    row.on = kit.round(row, "ARTWORK", 1, 6, -4, 15, 15, 2, { 0.24, 0.51, 0.8 })
    row.check = kit.glyph(row, "OVERLAY", "check", 7, -5, 13, 1, 1, 1)
    row.tile = kit.iconTile(row, "ARTWORK", 30, -3, 17, 1)
    row.text = kit.label(row, 13, 30, -4, WIDE - 78)
    row.gives = kit.label(row, 11, WIDE - 124, -5, 100, "RIGHT")
    headLine(row, WIDE - 20)
    row:SetScript("OnEnter", function() if row.craft then row.hover:SetShown(not row.own); pointAt(row, row.craft) end end)
    row:SetScript("OnLeave", function() row.hover:Hide(); GameTooltip:Hide() end)
    row:SetScript("OnClick", function() if row.craft and not row.own then GG.tickCraft(man, row.craft) end end)
    picker.rows[i] = row
  end
  picker.bar = kit.scrollbar(picker, WIDE - 11, -40, function(at) first = at; drawTicks() end)
end

function GG.hideTicks() if picker then picker:Hide() end end

-- name: the player, name2: a profession; y: how far down the window that player is in the list
function GG.showTicks(name, name2, y)
  if not GG.craftGroups(name2) then GG.hideTicks(); return end -- nothing to make with it
  if not picker then buildTicks() end
  if picker:IsShown() and man == name and skill == name2 then picker:Hide(); return end
  GameTooltip:Hide()
  man, skill, first = name, name2, 0
  all = listOf(skill, true)
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", kit.frame, "TOPLEFT", kit.edge, -math.max(48, math.min(kit.frame:GetHeight() - picker:GetHeight() - 14, y - 20)))
  picker:Show()
  drawTicks()
end

-- Called when a record changed, once for all that come in together.
local again = false
function GG.craftsChanged()
  if picker and picker:IsShown() then drawTicks() end
  if again then return end
  again = true
  C_Timer.After(0.2, function()
    again = false
    if panel and panel:IsVisible() then draw() end
  end)
end

local roster = CreateFrame("Frame") -- who is online changes
roster:RegisterEvent("GUILD_ROSTER_UPDATE")
roster:RegisterEvent("BAG_UPDATE_DELAYED") -- the materials you have
roster:SetScript("OnEvent", function() if panel and panel:IsVisible() then GG.craftsChanged() end end)

function GG.drawCrafts() -- items came in, so there are names and colours now
  if panel and panel:IsVisible() then draw() end
  if picker and picker:IsVisible() then drawTicks() end
end

table.insert(GG.explain, function(add) -- what the explainer says about this page
  if panel and panel:IsVisible() then
    add(GuildyGearCraftsBack, "Back to gear")
    for name, tab in pairs(panel.tabs) do add(tab, name .. " crafts") end
    for _, row in ipairs(panel.rows) do
      for _, cell in ipairs(row:IsShown() and row.cells or {}) do
        if cell.craft then
          add(cell, "Open recipe")
          if who[cell.craft.spell] then add(cell, "Players who craft", nil, { 18, 17, 14, 14 }) end
        end
      end
    end
    for _, need in ipairs(panel.hero.needs) do if need.item then add(need, "Needed material") end end
  end
  if not picker or not picker:IsVisible() then return end
  add.over(picker)
  local text = picker.state:GetText() or ""
  add(picker.state, string.find(text, "Synced") and "Actual crafts" or string.find(text, "Not") and "Only you" or "Guild sees this", string.find(text, "Synced") and "actual" or nil, "RIGHT")
  for _, row in ipairs(picker.rows) do if row.craft and not row.own then add(row, "Tick craft") end end
end)
