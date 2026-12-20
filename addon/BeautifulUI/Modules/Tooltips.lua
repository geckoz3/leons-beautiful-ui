-- Leon's Beautiful UI: tooltips (1.4). The game's tooltips in the Soft Slate look, edged in the item's quality colour,
-- a player's class colour or a creature's friend-or-foe colour; a thin health bar under unit tooltips and a line saying
-- who a unit targets. Nothing is copied or replaced: the game's tooltips get a card behind them (their own border
-- faded out, NS.hideBit) and post-hooks, so every line other addons add (prices, item notes) stays. The tooltips that
-- use the game's default place go to Beautiful UI's own spot (moved in move-frames mode) or follow the mouse, and can
-- stay hidden in a fight.
-- Hidden values: a unit's name or target may be hidden in combat; those lines are simply left out.
local _, NS = ...
NS = NS or {}
local L = NS.L
local T = {on = false, cards = {}}
NS.tooltips = T
T.TIPS = {"GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
  "ItemRefShoppingTooltip2", "EmbeddedItemTooltip"}
T.ANCHOR = {200, 60}
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- a card behind one of the game's tooltips; its own border fades out (given back when the part is off: Reload UI)
function T.dress(tt, name)
  if T.cards[name] or type(tt) ~= "table" then return end
  local K = NS.kit
  local ns = rawget(tt, "NineSlice")
  if ns then NS.hideBit(ns, "tip:" .. name) end
  local card = CreateFrame("Frame", nil, tt)
  card:SetAllPoints()
  K.dress(card, K.C.card, 0.96, K.C.edge, 8)
  NS.skin.lift(card, 8, true)
  -- (1.21) with Depth on, an item's quality is a strip down the left side; the outline stays slate
  card.strip = card:CreateTexture(nil, "BORDER", nil, 3)
  card.strip:SetPoint("TOPLEFT", 2, -6); card.strip:SetPoint("BOTTOMLEFT", 2, 6); card.strip:SetWidth(3)
  card.strip:SetColorTexture(1, 1, 1, 1); card.strip:Hide()
  card:SetFrameLevel(math.max(0, (tt:GetFrameLevel() or 1) - 1))
  T.cards[name] = card
  if tt.HookScript then
    tt:HookScript("OnShow", function(self) T.shown(self, card) end)
    tt:HookScript("OnTooltipCleared", function() T.edge(card); card.strip:Hide() end)
  end
end
-- the card's outline: the theme's edge, or a colour (quality, class, reaction)
function T.edge(card, r, g, b)
  if not (card and card.edge) then return end
  local c = NS.kit.C.edge
  card.edge:SetColorTexture(r or c[1], g or c[2], b or c[3], 1)
end
function T.shown(tt, card)
  card:SetFrameLevel(math.max(0, (tt:GetFrameLevel() or 1) - 1))
  if tt == GameTooltip and T.hideNow() then tt:Hide() end
end
-- In a fight: Show, With Shift (only while Shift is held) or Hide
function T.hideNow()
  local mode = NS.get("tooltips", "combat")
  if mode == "show" or not NS.LK.inCombat() then return false end
  if mode == "shift" and IsShiftKeyDown and IsShiftKeyDown() then return false end
  return true
end

-- ---------------------------------------------------------------- items: edged in their quality's colour
function T.quality(link)
  if type(link) ~= "string" then return nil end
  local q
  local byLink = NS.api("Item", "GetItemQualityByID")
  if byLink then q = NS.V(byLink, link) end
  if q == nil and GetItemInfo then local _, _, qq = NS.V(GetItemInfo, link); q = qq end
  if type(q) ~= "number" or q < 2 then return nil end
  local c = rawget(_G, "ITEM_QUALITY_COLORS") and ITEM_QUALITY_COLORS[q]
  if c then return c.r, c.g, c.b end
  local get = NS.api("Item", "GetItemQualityColor") or rawget(_G, "GetItemQualityColor")
  local r, g, b = NS.V(get, q)
  return r, g, b
end
function T.onItem(tt)
  local card = T.cardOf(tt)
  if not card or not tt.GetItem then return end
  local _, link = NS.V(tt.GetItem, tt)
  local r, g, b = T.quality(link)
  if NS.skin.depth > 0 and card.strip then
    T.edge(card)
    if r then card.strip:SetColorTexture(r, g, b, 1) end
    card.strip:SetShown(r and true or false)
  else T.edge(card, r, g, b) end
end
function T.cardOf(tt)
  for name, card in pairs(T.cards) do if rawget(_G, name) == tt then return card end end
  return nil
end

-- ---------------------------------------------------------------- units: colours, health bar, target line
function T.unitOf(tt)
  if not tt.GetUnit then return nil end
  local _, unit = NS.V(tt.GetUnit, tt)
  if type(unit) ~= "string" then
    local f = rawget(_G, "GetMouseFocus") and NS.V(GetMouseFocus)
    unit = type(f) == "table" and f.unit or "mouseover"
  end
  return NS.V(UnitExists, unit) and unit or nil
end
-- a player's class colour, or a creature's friend-or-foe colour (the unit frames' colours)
function T.colourOf(unit)
  if NS.V(UnitIsPlayer, unit) then
    local _, token = NS.V(UnitClass, unit)
    local c = token and (rawget(_G, "CUSTOM_CLASS_COLORS") or rawget(_G, "RAID_CLASS_COLORS") or {})[token]
    if c then return c.r, c.g, c.b end
  end
  if NS.uf and NS.uf.colour then return NS.uf.colour(unit) end
  return nil
end
function T.onUnit(tt)
  if tt ~= GameTooltip then return end
  local unit = T.unitOf(tt)
  if not unit then return end
  local r, g, b = T.colourOf(unit)
  T.edge(T.cards.GameTooltip, r, g, b)
  local first = rawget(_G, "GameTooltipTextLeft1")
  if r and first and NS.V(UnitIsPlayer, unit) then first:SetTextColor(r, g, b) end
  T.barFor(unit, r, g, b)
  if NS.get("tooltips", "target") then
    local tu = unit .. "target"
    if NS.V(UnitExists, tu) then
      local name
      if NS.V(UnitIsUnit, tu, "player") then name = L["You"] else name = NS.V(UnitName, tu) end
      if type(name) == "string" then
        local tr, tg, tb = T.colourOf(tu)
        tt:AddLine(string.format(L["Target: %s"], name), tr or 1, tg or 1, tb or 1)
        T.lastTarget = name
        if tt.Show then tt:Show() end
      end
    end
  end
end
-- the game's health bar under a unit tooltip: thin, flat, in the unit's colour; hidden when Health bar is off
function T.styleBar()
  local sb = rawget(_G, "GameTooltipStatusBar")
  if not sb or T.barDone then return sb end
  T.barDone = true
  if sb.SetStatusBarTexture then sb:SetStatusBarTexture(WHITE) end
  sb:SetHeight(4)
  sb:ClearAllPoints()
  sb:SetPoint("TOPLEFT", GameTooltip, "BOTTOMLEFT", 2, -2)
  sb:SetPoint("TOPRIGHT", GameTooltip, "BOTTOMRIGHT", -2, -2)
  return sb
end
function T.barFor(unit, r, g, b)
  local sb = T.styleBar()
  if not sb then return end
  local on = NS.get("tooltips", "health")
  sb:SetAlpha(on and 1 or 0)
  if on and r and sb.SetStatusBarColor then sb:SetStatusBarColor(r, g, b) end
end

-- ---------------------------------------------------------------- where tooltips go
-- the spot tooltips sit at (when they'd go to the game's default place): moved in move-frames mode, bottom right
-- by default. At the mouse: they follow the cursor instead.
function T.anchorTip(tt, parent)
  if not T.on or tt ~= GameTooltip then return end
  if NS.get("tooltips", "anchor") == "cursor" then
    tt:SetOwner(parent or UIParent, "ANCHOR_CURSOR_RIGHT", 16, 4)
  else
    tt:ClearAllPoints()
    -- (1.36.1) while the bag window is open over the spot, the tooltip sits beside the bags instead of on them
    local bag = T.bagsOver()
    if bag then tt:SetPoint("BOTTOMRIGHT", bag, "BOTTOMLEFT", -8, 0)
    else tt:SetPoint("BOTTOMRIGHT", T.anchor, "BOTTOMRIGHT", 0, 0) end
  end
end
-- the open bag (or bank) window that covers the tooltip spot, or nil
function T.bagsOver()
  local B = NS.bags
  if not (B and B.win and T.anchor) then return nil end
  local MV = NS.mover
  local ax, ay = MV.centreOf(T.anchor)
  local s = (T.anchor:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local aw, ah = (T.anchor:GetWidth() or 0) * s / 2, (T.anchor:GetHeight() or 0) * s / 2
  for _, w in pairs(B.win) do
    if type(w) == "table" and w.IsShown and w:IsShown() then
      local wx, wy = MV.centreOf(w)
      local ws = (w:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
      local ww, wh = (w:GetWidth() or 0) * ws / 2, (w:GetHeight() or 0) * ws / 2
      if math.abs(ax - wx) < aw + ww and math.abs(ay - wy) < ah + wh then return w end
    end
  end
  return nil
end

-- how the client tells us about a tooltip's contents: the modern data processor, else the older script hooks
function T.hookData()
  local P = rawget(_G, "TooltipDataProcessor")
  local E = rawget(_G, "Enum") and Enum.TooltipDataType
  if P and P.AddTooltipPostCall and E then
    if E.Item then P.AddTooltipPostCall(E.Item, function(tt) if T.on then T.onItem(tt) end end) end
    if E.Unit then P.AddTooltipPostCall(E.Unit, function(tt) if T.on then T.onUnit(tt) end end) end
    T.how = "data processor"
    return
  end
  for _, name in ipairs(T.TIPS) do
    local tt = rawget(_G, name)
    if type(tt) == "table" and tt.HookScript then
      pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self) T.onItem(self) end)
    end
  end
  if GameTooltip and GameTooltip.HookScript then pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(self) T.onUnit(self) end) end
  T.how = "script hooks"
end

NS.module("tooltips", {name = "Tooltips", order = 7, other = {"Tooltip"},
  enable = function()
    for _, name in ipairs(T.TIPS) do T.dress(rawget(_G, name), name) end
    T.anchor = CreateFrame("Frame", "BeautifulUI_TooltipSpot", UIParent)
    T.anchor:SetSize(T.ANCHOR[1], T.ANCHOR[2])
    NS.scaleFrame(T.anchor)
    NS.mover.add(T.anchor, "tooltip", L["Tooltips"], "tooltips",
      {shown = function() return NS.get("tooltips", "anchor") ~= "cursor" end,
        real = function() return {rawget(_G, "GameTooltip")} end})
    if rawget(_G, "GameTooltip_SetDefaultAnchor") then hooksecurefunc("GameTooltip_SetDefaultAnchor", T.anchorTip) end
    T.hookData()
    T.styleBar()
    T.on = true
  end,
  disable = function() NS.showBits("tip:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "tooltips" or not T.on then return end
  if key == "health" then local sb = rawget(_G, "GameTooltipStatusBar"); if sb then sb:SetAlpha(NS.get("tooltips", "health") and 1 or 0) end end
  if key == "anchor" and NS.mover and NS.mover.on then NS.mover.syncBoxes() end
end)
