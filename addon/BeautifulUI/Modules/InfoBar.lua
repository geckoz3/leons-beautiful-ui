-- Leon's Beautiful UI: the info bar (1.0.0). A slim strip under the minimap (or across the top of the screen) with the
-- time, your gold, your gear's lowest durability, optionally frame rate and latency, and buttons for your other addons
-- that publish a launcher (Leon's Academy and Leon's Loot Goblin among them).
-- It updates on events (money, durability) and once a second for the clock, only while it's on screen.
local _, NS = ...
NS = NS or {}
local L = NS.L
local IB = {cells = {}, icons = {}}
NS.infobar = IB
IB.H = 22
IB.TOP_W = 560
IB.SLOTS = {1, 3, 5, 6, 7, 8, 9, 10, 16, 17, 18} -- gear that wears: head, shoulders, chest, waist, legs, feet, wrists, hands, weapons, ranged

-- ---------------------------------------------------------------- the strip
local function cell(key, onClick, tip)
  local K = NS.kit
  local b = CreateFrame("Button", nil, IB.frame)
  b:SetHeight(IB.H - 4)
  b.t = NS.unitText(b, 11)
  b.t:SetPoint("CENTER")
  b.key = key
  b:SetScript("OnClick", function(self, btn) if onClick then onClick(self, btn) end end)
  b:SetScript("OnEnter", function(self)
    if not (tip and GameTooltip) then return end
    IB.anchorTip(GameTooltip, self)
    tip(GameTooltip)
    GameTooltip:Show()
    IB.fitTip(GameTooltip)
  end)
  b:SetScript("OnLeave", function()
    if not GameTooltip then return end
    if IB.tipNeed and GameTooltip.SetMinimumWidth then pcall(GameTooltip.SetMinimumWidth, GameTooltip, 0) end
    IB.tipNeed = nil
    GameTooltip:Hide()
  end)
  b.hl = NS.skin.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.06, 4)
  IB.cells[key] = b
  return b
end
-- the tooltip hangs off the strip, lined up with its edge nearest the screen's middle side, so it grows inward and
-- never runs off the screen (under the minimap: right edges together, growing left); above the strip in the lower half
function IB.anchorTip(tt, owner)
  local f = IB.frame or owner
  tt:SetOwner(owner, "ANCHOR_NONE")
  tt:ClearAllPoints()
  local x, y = f:GetCenter()
  local s = (f.GetEffectiveScale and f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  local right = x and x * s > (UIParent:GetWidth() or 0) / 2
  local low = y and y * s < (UIParent:GetHeight() or 0) / 2
  local side = right and "RIGHT" or "LEFT"
  if low then tt:SetPoint("BOTTOM" .. side, f, "TOP" .. side, 0, 4)
  else tt:SetPoint("TOP" .. side, f, "BOTTOM" .. side, 0, -4) end
end
-- widen a tooltip whose two columns don't fit (the game measures item links short, so the right column ran past the
-- edge): the widest left text, a gap and the widest right text, plus the tooltip's own padding on both sides
IB.TIP_PAD, IB.TIP_GAP = 12, 16
function IB.fitTip(tt)
  local name = tt and tt.GetName and tt:GetName()
  local n = name and tt.NumLines and NS.V(tt.NumLines, tt)
  if type(n) ~= "number" or n < 1 then return end
  local need = 0
  for i = 1, n do
    local l, r = rawget(_G, name .. "TextLeft" .. i), rawget(_G, name .. "TextRight" .. i)
    local lw = l and l.IsShown and l:IsShown() and NS.V(l.GetStringWidth, l) or 0
    local rw = r and r.IsShown and r:IsShown() and NS.V(r.GetStringWidth, r) or 0
    local w = lw + (rw > 0 and IB.TIP_GAP + rw or 0)
    if w > need then need = w end
  end
  need = math.ceil(need + IB.TIP_PAD * 2)
  local have = NS.V(tt.GetWidth, tt) or 0
  if need > have then
    if tt.SetMinimumWidth then pcall(tt.SetMinimumWidth, tt, need); tt:Show() end
    if (NS.V(tt.GetWidth, tt) or 0) < need then tt:SetWidth(need) end
  end
  IB.tipNeed = need
end
-- lowest durability: percent and the slot's name
function IB.durability()
  local lo, slot
  for _, s in ipairs(IB.SLOTS) do
    local cur, max = NS.V(GetInventoryItemDurability, s)
    if cur and max and max > 0 then
      local p = cur / max * 100
      if not lo or p < lo then lo, slot = p, s end
    end
  end
  return lo and math.floor(lo + 0.5) or nil, slot
end
function IB.build()
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Frame", "BeautifulUI_InfoBar", UIParent)
  f:SetFrameStrata("LOW")
  f:SetHeight(IB.H)
  K.dress(f, C.card, 0.92, C.edge, 4)
  NS.skin.lift(f, 4, true)
  IB.frame = f
  NS.scaleFrame(f)
  cell("clock", function()
    local tog = rawget(_G, "ToggleCalendar") or rawget(_G, "TimeManager_Toggle")
    if tog then pcall(tog) end
  end, function(tt)
    tt:AddLine(L["Time"])
    tt:AddDoubleLine(L["Local time"], NS.LK.clock(NS.get("infobar", "clock24")), 1, 1, 1, 1, 1, 1)
    local h, m = NS.V(GetGameTime)
    if h then tt:AddDoubleLine(L["Server time"], string.format("%d:%02d", h, m or 0), 1, 1, 1, 1, 1, 1) end
    tt:AddLine(L["Click for the calendar."], 0.7, 0.7, 0.7)
  end)
  cell("gold", nil, function(tt)
    tt:AddLine(L["Gold"])
    tt:AddDoubleLine(L["On this character"], NS.money(NS.V(GetMoney) or 0), 1, 1, 1, 1, 1, 1)
  end)
  cell("dura", function() if ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end end, function(tt)
    tt:AddLine(L["Durability"])
    local lo, slot = IB.durability()
    if not lo then tt:AddLine(L["Nothing you wear can wear out."], 1, 1, 1); return end
    for _, s in ipairs(IB.SLOTS) do
      local cur, max = NS.V(GetInventoryItemDurability, s)
      local link = NS.V(GetInventoryItemLink, "player", s)
      if cur and max and max > 0 then tt:AddDoubleLine(link or ("#" .. s), math.floor(cur / max * 100 + 0.5) .. "%", 1, 1, 1, 1, 1, 1) end
    end
    tt:AddLine(L["Click for your character."], 0.7, 0.7, 0.7)
  end)
  cell("speed", nil, function(tt)
    tt:AddLine(L["Frame rate and latency"])
    local _, _, home, world = NS.V(GetNetStats)
    tt:AddDoubleLine(L["Home"], tostring(home or 0) .. " ms", 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine(L["World"], tostring(world or 0) .. " ms", 1, 1, 1, 1, 1, 1)
  end)
  return f
end
-- where the strip goes: under the minimap (its width), or across the top (move-frames mode places it)
function IB.underMap() return NS.get("infobar", "place") == "minimap" and NS.minimap and NS.minimap.holder ~= nil end
function IB.place()
  local f = IB.frame
  if not f then return end
  NS.LK.safe("infobar place", function()
    if IB.underMap() then
      local h = NS.minimap.holder
      f:ClearAllPoints()
      f:SetPoint("TOP", h, "BOTTOM", 0, -4)
      f:SetWidth(math.max(140, h:GetWidth() or 190))
    else
      f:SetWidth(IB.TOP_W)
      if NS.mover then NS.mover.place("infobar") end
    end
  end)
  IB.layout()
end
-- the cells left to right, the launchers at the right end
function IB.layout()
  local f = IB.frame
  if not f then return end
  local order = {"clock", "gold", "dura"}
  if NS.get("infobar", "speed") then table.insert(order, "speed") end
  IB.cells.speed:SetShown(NS.get("infobar", "speed") and true or false)
  -- Reserve both margins and the gaps before sizing the hover buttons.
  local available = (f:GetWidth() or IB.TOP_W) - 12 - 2 * (#order - 1)
  local total = 0
  for _, k in ipairs(order) do
    local c = IB.cells[k]
    c.t:SetScale(1)
    c.labelWidth = math.max(18, c.t:GetStringWidth() or 40)
    total = total + c.labelWidth
  end
  local pad = math.max(4, math.min(12, (available - total) / #order))
  local scale = math.min(1, math.max(1, available - pad * #order) / total)
  local x = 6
  for _, k in ipairs(order) do
    local c = IB.cells[k]
    local w = c.labelWidth * scale + pad
    c.t:SetScale(scale)
    c:SetWidth(w)
    c:ClearAllPoints(); c:SetPoint("LEFT", f, "LEFT", x, 0)
    x = x + w + 2
  end
  local room = math.floor(((f:GetWidth() or IB.TOP_W) - x - 6) / 20)
  local shown = 0
  for i, b in ipairs(IB.icons) do
    local on = NS.get("infobar", "launchers") and i <= room
    b:SetShown(on and true or false)
    if on then
      shown = shown + 1
      b:ClearAllPoints(); b:SetPoint("RIGHT", f, "RIGHT", -6 - (i - 1) * 20, 0)
    end
  end
  IB.iconsShown = shown
end
function IB.update()
  if not (IB.frame and IB.frame:IsShown()) then return end
  local K = NS.kit
  IB.cells.clock.t:SetText(NS.LK.clock(NS.get("infobar", "clock24")))
  IB.cells.gold.t:SetText(NS.money(NS.V(GetMoney) or 0))
  local lo = IB.durability()
  if lo then
    local c = lo < 25 and K.C.red or lo < 50 and K.C.gold or K.C.text
    IB.cells.dura.t:SetText(lo .. "%")
    IB.cells.dura.t:SetTextColor(c[1], c[2], c[3])
  else IB.cells.dura.t:SetText("-") end
  if NS.get("infobar", "speed") then
    local fps = NS.V(GetFramerate) or 0
    local _, _, home, world = NS.V(GetNetStats)
    IB.cells.speed.t:SetText(string.format("%d fps  %d ms", math.floor(fps + 0.5), math.max(home or 0, world or 0)))
  end
  IB.layout()
end

-- ---------------------------------------------------------------- launchers (other addons' buttons)
-- Read through the shared launcher library, if any addon loaded it; read only, nothing is registered there.
function IB.ldb()
  local stub = rawget(_G, "LibStub")
  if type(stub) ~= "table" and type(stub) ~= "function" then return nil end
  local ok, lib = pcall(stub, "LibDataBroker-1.1", true)
  return ok and lib or nil
end
function IB.addLauncher(name, obj)
  if type(obj) ~= "table" or obj.type ~= "launcher" or IB.byName and IB.byName[name] then return end
  IB.byName = IB.byName or {}
  local K = NS.kit
  local b = CreateFrame("Button", nil, IB.frame)
  b:SetSize(18, 18)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if obj.icon then b.icon:SetTexture(obj.icon) end
  b.hl = NS.skin.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.15, 4)
  b.name, b.obj = name, obj
  b:RegisterForClicks("AnyUp")
  b:SetScript("OnClick", function(self, btn) if self.obj.OnClick then pcall(self.obj.OnClick, self, btn) end end)
  b:SetScript("OnEnter", function(self)
    local o = self.obj
    if o.OnTooltipShow and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      pcall(o.OnTooltipShow, GameTooltip)
      GameTooltip:Show()
    elseif o.OnEnter then pcall(o.OnEnter, self)
    elseif GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(o.label or self.name); GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    if self.obj.OnLeave then pcall(self.obj.OnLeave, self) end
    if GameTooltip then GameTooltip:Hide() end
  end)
  IB.byName[name] = b
  table.insert(IB.icons, b)
  table.sort(IB.icons, function(a, c) return tostring(a.name):lower() < tostring(c.name):lower() end)
  IB.layout()
end
function IB.readLaunchers()
  local lib = IB.ldb()
  if not lib then return 0 end
  local n = 0
  if lib.DataObjectIterator then
    for name, obj in lib:DataObjectIterator() do IB.addLauncher(name, obj); n = n + 1 end
  end
  if lib.RegisterCallback and not IB.listening then
    IB.listening = true
    pcall(lib.RegisterCallback, IB, "LibDataBroker_DataObjectCreated", function(_, name, obj) IB.addLauncher(name, obj) end)
  end
  return n
end

-- ---------------------------------------------------------------- the module
NS.module("infobar", {name = "Info bar", order = 3, other = {"DataBar", "DataText"},
  enable = function()
    IB.build()
    NS.mover.add(IB.frame, "infobar", L["Info bar"], "infobar", {locked = IB.underMap})
    IB.place()
    IB.readLaunchers()
    NS.later(3, function() IB.readLaunchers(); IB.layout() end)
    NS.on("PLAYER_MONEY", IB.update)
    NS.on("UPDATE_INVENTORY_DURABILITY", IB.update)
    NS.on("PLAYER_ENTERING_WORLD", IB.update)
    NS.LK.tick("bui-info", 1, IB.update)
    NS.fader.add(IB.frame, function() return NS.get("infobar", "show") end, nil, "infobar")
    IB.on = true
    IB.update()
  end,
  disable = function() NS.LK.untick("bui-info") end,
})
NS.on("BUI_SET", function(mod)
  if mod ~= "infobar" or not IB.on then return end
  IB.place(); IB.update()
end)
-- the minimap's size and place decide the strip's when it sits under the map
NS.on("BUI_SET", function(mod) if mod == "minimap" and IB.on then IB.place() end end)
