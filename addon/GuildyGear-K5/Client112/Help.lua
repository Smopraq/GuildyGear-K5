setfenv(1, GuildyGear.env) -- The explainer: "?" next to Options turns it on, a click anywhere turns it off. What the mouse is over stays bright and gets its label,
-- the rest goes grey. Every file says itself what there is to explain on its part of the window, as GG.explain[n](add):
--   add(region, words, hue, inside, clip)   hue: "actual", "guess" or nil; inside: { x, y, width, height } in the region, or "LEFT" or "RIGHT" for
--                                           a text, as wide as what it says; clip: the scrolling window it lies in
--   add.over(frame)                         what is added from here on lies on this frame, over what came before
-- They are asked again all the time, so the labels always fit what is on screen. What gets a label: what can be clicked, and every number,
-- colour and mark of which the meaning isn't written there. At most three words, and where that helps a short line from MORE under them.
local _, GG = "GuildyGear-K5", GuildyGear

local HUES = { actual = { 0.44, 0.86, 0.62 }, guess = { 1, 0.62, 0.33 }, other = { 1, 0.84, 0.25 } }
local GREY, DIM = { 0.05, 0.06, 0.08 }, 0.64
local AIR, POINT, TALL, EDGE = 3, 6, 24, 6 -- around what is lit, how long the pointer is, how high a label, how far it stays from the window's edge
local HIGH = 43 -- a label with a line under it
local MORE = { -- only where there is something to add
  ["Point at anything"] = "Click anywhere to close",
  ["By guild rank"] = "Click again to reverse",
  ["By raid group"] = "Click again to reverse",
  ["By name"] = "Click again to reverse",
  ["By class"] = "Click again to reverse",
  ["By profession"] = "Click again to reverse",
  ["By item level"] = "Click again to reverse",
  ["No data yet"] = "Not scanned or inspected",
  ["Actual talents"] = "From the player's own addon",
  ["Estimated spec"] = "Based on gear",
  ["Fire resistance"] = "Gear, race and talents",
  ["Nature resistance"] = "Gear, race and talents",
  ["Frost resistance"] = "Gear, race and talents",
  ["Shadow resistance"] = "Gear, race and talents",
  ["Arcane resistance"] = "Gear, race and talents",
  ["Drops without updates"] = "About 10% per day",
  ["You swapped items"] = "Preview only",
  ["Actual set"] = "Seen on the player",
  ["Estimated set"] = "Based on worn or looted items",
  ["Popular build"] = "Real talents unknown",
  ["Item swap"] = "Click to try other items",
  ["Enchanted"] = "Details in the Enchants tab",
  ["Estimated item"] = "Not seen on the player",
  ["Swapped item"] = "Preview only",
  ["Swap it in"] = "Updates the stats",
  ["Wrong spec, outdated"] = "Click to show or hide",
  ["Known items"] = "Worn or looted",
  ["Set pieces"] = "Including this item",
  ["Less used stats"] = "Click to show or hide",
  ["Gear stats only"] = "Base stats unknown at this level",
  ["Never seen worn"] = "Enchants unknown",
  ["All known weapons"] = "Worn or looted",
  ["Weapon type"] = "Main hand, off hand or two-hand",
  ["Open item"] = "Shows who wore or looted it",
  ["Players with it"] = "Worn or looted",
  ["Picked up before"] = "May be gone by now",
  ["Shares your gear"] = "Talents and professions too",
  ["Shares guildmates' gear"] = "Armory scans and inspects",
  ["Saves inspected players"] = "Works with Examiner too",
  ["Adds estimated talents"] = "Only when real talents are unknown",
  ["Add item"] = "Name, boss or shift-click",
  ["Wanted item"] = "Click for who wants it",
  ["Add to wishlist"] = "Everyone with the addon sees it",
  ["Already has it"] = "Worn, looted or in bags",
  ["On your wishlist"] = "Right-click to remove",
  ["On their wishlist"] = "Does not have it yet",
  ["Rare recipes"] = "And who can make them",
  ["Set rare crafts"] = "Right-click, for players without the addon",
  ["Open craft"] = "Shows who can make it",
  ["Players who craft"] = "Green when one is online",
  ["Not confirmed"] = "Not from the player's own addon",
  ["Actual crafts"] = "From the player's own addon",
  ["Only you"] = "The Guild Leader picks who shares",
  ["Guild sees this"] = "Everyone with the addon",
  ["Who shares ticks"] = "Crafts ticked by hand",
  ["Fills guild notes"] = "Replaces the current public notes",
  ["Who gets scanned"] = "Click a rank to turn it on or off",
  ["Scans before raid"] = "Within the hour before",
}
local kit, help, button, tag
local shades, lines, points = {}, {}, {}
local found, covers = {}, nil

-- Where something is in the window, from its top left; nil when it isn't in sight.
local function place(region, inside, clip)
  if not region or not region:IsVisible() then return end
  local left, top = region:GetLeft(), region:GetTop()
  if not left or not top then return end
  local x, y, w, h = left - kit.frame:GetLeft(), kit.frame:GetTop() - top, region:GetWidth(), region:GetHeight()
  if type(inside) == "table" then x, y, w, h = x + inside[1], y + inside[2], inside[3], inside[4]
  elseif inside then
    local wide = math.min(w, region:GetStringWidth())
    if wide < 1 then return end
    if inside == "RIGHT" then x = x + w - wide end
    w = wide
  end
  if clip then
    local cx, cy, cw, ch = place(clip)
    if not cx then return end
    local right, bottom = math.min(x + w, cx + cw), math.min(y + h, cy + ch)
    x, y = math.max(x, cx), math.max(y, cy)
    w, h = right - x, bottom - y
    if w < 8 or h < 8 then return end
  end
  return x, y, w, h
end

local function within(x, y, r) return r and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h end

local add = setmetatable({}, { __call = function(_, region, words, hue, inside, clip)
  if not words then return end
  local x, y, w, h = place(region, inside, clip)
  if x then found[_len(found) + 1] = { x = x, y = y, w = w, h = h, words = words, hue = hue or "other" } end
end })
function add.over(frame)
  local x, y, w, h = place(frame)
  if x then covers = { x = x, y = y, w = w, h = h, from = _len(found) + 1 } end
end

-- Everything with a label that is on screen now. Second: what lies over the rest, if anything.
function GG.explained()
  found, covers = {}, nil
  for _, ask in ipairs(GG.explain) do ask(add) end
  return found, covers
end

local function under(x, y) -- the smallest one there; what lies on top hides what is below it
  local best
  local all, cover = GG.explained()
  local first = within(x, y, cover) and cover.from or 1
  for i = first, _len(all) do
    local e = all[i]
    if within(x, y, e) and (not best or e.w * e.h < best.w * best.h) then best = e end
  end
  return best
end

-- The last thing pointed at, where it is now: a list can scroll or fill under the mouse. Nil when it is gone.
local function still(last)
  local best, off
  for i, e in ipairs(found) do
    local hidden = covers and i < covers.from and within(e.x + e.w / 2, e.y + e.h / 2, covers)
    if e.words == last.words and not hidden then
      local d = math.abs(e.x - last.x) + math.abs(e.y - last.y) + math.abs(e.w - last.w) + math.abs(e.h - last.h)
      if not best or d < off then best, off = e, d end
    end
  end
  return best
end

-- Where the label goes: beside something small, above or below something wide, always inside the window.
local function side(e, width, tall)
  local W, H = kit.frame:GetWidth(), kit.frame:GetHeight()
  local gap = AIR + POINT + 2
  local x = math.max(EDGE, math.min(W - EDGE - width, e.x + e.w / 2 - width / 2))
  local y = math.max(EDGE, math.min(H - EDGE - tall, e.y + e.h / 2 - tall / 2))
  local spots = { right = { e.x + e.w + gap, y }, left = { e.x - gap - width, y }, below = { x, e.y + e.h + gap }, above = { x, e.y - gap - tall } }
  for _, name in ipairs(e.w <= 120 and { "right", "left", "below", "above" } or { "below", "above", "right", "left" }) do
    local at = spots[name]
    if at[1] >= EDGE and at[2] >= EDGE and at[1] + width <= W - EDGE and at[2] + tall <= H - EDGE then return name, at[1], at[2] end
  end
  return "below", x, H - EDGE - tall -- as large as the window: in it
end

local function put(t, x, y, w, h)
  t:SetShown(w > 0 and h > 0)
  if w <= 0 or h <= 0 then return end
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", help, "TOPLEFT", x, -y)
  t:SetWidth(w)
  t:SetHeight(h)
end

local function light(r) -- grey around it, a line in the label's colour
  local W, H = kit.frame:GetWidth(), kit.frame:GetHeight()
  local x, y = math.max(0, r.x - AIR), math.max(0, r.y - AIR)
  local right, bottom = math.min(W, r.x + r.w + AIR), math.min(H, r.y + r.h + AIR)
  put(shades[1], 0, 0, W, y)
  put(shades[2], 0, bottom, W, H - bottom)
  put(shades[3], 0, y, x, bottom - y)
  put(shades[4], right, y, W - right, bottom - y)
  put(lines[1], x, y - 2, right - x, 2)
  put(lines[2], x, bottom, right - x, 2)
  put(lines[3], x - 2, y, 2, bottom - y)
  put(lines[4], right, y, 2, bottom - y)
end

local function name(e)
  tag.text:SetWidth(400) -- or the game measures what fits in the width it has now
  tag.text:SetText(e.words)
  local more = MORE[e.words]
  tag.more:SetWidth(500)
  tag.more:SetText(more or "")
  local width, tall = math.ceil(math.max(tag.text:GetStringWidth(), more and tag.more:GetStringWidth() or 0)) + 18, more and HIGH or TALL
  local at, x, y = side(e, width, tall)
  local c = HUES[e.hue]
  tag:ClearAllPoints()
  tag:SetPoint("TOPLEFT", help, "TOPLEFT", x, -y)
  tag:SetWidth(width)
  tag:SetHeight(tall)
  tag.fill:Resize(width, tall)
  tag.fill:SetVertexColor(c[1], c[2], c[3], 1)
  tag.text:SetWidth(width - 16)
  tag.more:SetWidth(width - 16)
  for _, t in ipairs(lines) do t:SetVertexColor(c[1], c[2], c[3], 1) end
  local middle, center = math.max(10, math.min(width - 10, e.x + e.w / 2 - x)), math.max(8, math.min(tall - 8, e.y + e.h / 2 - y))
  for i, t in ipairs(points) do -- a triangle of strips, from the label to its point
    local half = POINT + 1 - i
    t:SetVertexColor(c[1], c[2], c[3], 1)
    t:ClearAllPoints()
    if at == "below" or at == "above" then
      t:SetPoint("TOPLEFT", tag, "TOPLEFT", middle - half, at == "below" and i or -tall - i + 1)
      t:SetWidth(2 * half)
      t:SetHeight(1)
    else
      t:SetPoint("TOPLEFT", tag, "TOPLEFT", at == "right" and -i or width + i - 1, -center + half)
      t:SetWidth(1)
      t:SetHeight(2 * half)
    end
  end
  return at, x, y, width
end

local function same(a, b) return a and b and a.words == b.words and math.abs(a.x - b.x) + math.abs(a.y - b.y) + math.abs(a.w - b.w) + math.abs(a.h - b.h) < 1 end

-- Follows the mouse. The light glides from one thing to the next, and the label fades in when it is there.
local function follow(elapsed)
  elapsed = elapsed or 0
  local scale = help:GetEffectiveScale()
  local x, y = GetCursorPosition()
  x, y = x / scale - kit.frame:GetLeft(), kit.frame:GetTop() - y / scale
  help.wait = help.wait - elapsed
  local bx, by, bw, bh = place(button)
  local close = { x = bx, y = by, w = bw, h = bh, hue = "other", words = help.pointed and "Click to close" or "Point at anything" }
  if help.wait <= 0 then -- often enough to feel at once
    help.wait = 0.03
    local e = under(x, y)
    if e then help.pointed = true
    elseif help.under and not within(x, y, close) then e = still(help.under) end -- between two things the last one stays lit
    help.under = e
  end
  local e = help.under or close
  if not same(e, help.at) then
    local again = help.at and help.at.words == e.words and not help.lit
    help.at, help.lit = e, not again and 0 or help.lit
    name(e)
    help.r = help.r or { x = e.x, y = e.y, w = e.w, h = e.h }
    if help.lit then tag:SetAlpha(0) end
  end
  local part, r = math.min(1, elapsed * 20), help.r
  for _, k in ipairs({ "x", "y", "w", "h" }) do
    r[k] = r[k] + (e[k] - r[k]) * part
    if math.abs(e[k] - r[k]) < 0.5 then r[k] = e[k] end
  end
  light(r)
  if help.lit then
    help.lit = math.min(1, help.lit + elapsed * 7)
    tag:SetAlpha(help.lit)
    if help.lit >= 1 then help.lit = nil end
  end
  help.shade = math.max(0, math.min(1, help.shade + (help.off and -elapsed or elapsed) * 8))
  help:SetAlpha(help.shade)
  if help.off and help.shade <= 0 then help:Hide() end
end

local function build()
  help = CreateFrame("Frame", "GuildyGearHelp", kit.frame)
  help:SetFrameStrata("FULLSCREEN") -- above the pages and lists that lie on the window
  help:SetPoint("TOPLEFT", kit.frame, "TOPLEFT", 0, 0)
  help:SetWidth(kit.frame:GetWidth())
  help:SetHeight(kit.frame:GetHeight())
  help:EnableMouse(true)
  help:Hide()
  kit.onWheel(help)
  for i = 1, 4 do shades[i] = kit.box(help, "BACKGROUND", 0, 0, 1, 1, GREY[1], GREY[2], GREY[3], DIM) end
  for i = 1, 4 do lines[i] = kit.box(help, "BORDER", 0, 0, 1, 1, 1, 1, 1) end
  tag = CreateFrame("Frame", nil, help)
  tag:SetHeight(TALL)
  tag.fill = kit.round(tag, "ARTWORK", 0, 0, 0, 100, TALL, 4, { 1, 1, 1 })
  tag.text = kit.label(tag, 14, 9, -4, 100)
  tag.text:SetTextColor(0.06, 0.07, 0.1)
  tag.text:SetShadowColor(0, 0, 0, 0)
  tag.more = kit.label(tag, 12, 9, -22, 100)
  tag.more:SetTextColor(0.16, 0.17, 0.2)
  tag.more:SetShadowColor(0, 0, 0, 0)
  for i = 1, POINT do points[i] = kit.box(tag, "ARTWORK", 0, 0, 1, 1, 1, 1, 1) end
  help:SetScript("OnMouseDown", function() GG.toggleHelp(false) end)
  help:SetScript("OnUpdate", function(_, elapsed) follow(elapsed) end)
  help:SetScript("OnHide", function() help:Hide() end) -- also when the window closes, so it doesn't come back with it
end

-- on: true or false, or nil for the other way around
function GG.toggleHelp(on)
  kit = GG.kit
  if not kit then return end
  if not help then
    if on == false then return end
    build()
  end
  if on == nil then on = not help:IsShown() or help.off end
  if not on then
    help.off = true
    help:EnableMouse(false) -- what is under it can be used again at once
    return
  end
  GameTooltip:Hide()
  help.off, help.at, help.under, help.r, help.lit, help.pointed, help.shade, help.wait = nil, nil, nil, nil, nil, nil, 0, 0
  help:EnableMouse(true)
  help:SetAlpha(0)
  help:Show()
  follow(0)
end

function GG.buildHelpButton(frame)
  button = CreateFrame("Button", "GuildyGearHelpButton", frame)
  button:SetWidth(32)
  button:SetHeight(38)
  button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -134, -4)
  local shade = GG.kit.round(button, "ARTWORK", 0, 2, -6, 28, 26, 3, { 1, 1, 1 }, 0.1)
  shade:Hide()
  GG.kit.label(button, 16, 2, -9, 28, "CENTER"):SetText("?")
  button:SetScript("OnEnter", function() shade:Show() end)
  button:SetScript("OnLeave", function() shade:Hide() end)
  button:SetScript("OnClick", function() GG.toggleHelp() end)
end
