-- Leon's Beautiful UI: the minimap (1.0.0). The game's own map, square in a slate card or round, small, medium or
-- large, the zone's name across its top, the mouse wheel zooms, and other addons' minimap buttons gathered into one
-- button at its corner. Move-frames mode places it.
-- Everything it changes on the game's map is remembered, so with the module off (after Reload UI) the game's map is
-- exactly as the game made it. The names of the game's map pieces differ between clients: the ones this client has
-- are listed by the self-check (see docs/research/forever-ui-api.md).
local _, NS = ...
NS = NS or {}
local L = NS.L
local MM = {}
NS.minimap = MM
MM.SIZE = {S = 150, M = 190, L = 230}
MM.PAD = 4
-- decorations of the game's map (hidden, never changed): globals and MinimapCluster fields
MM.DECOR = {"MinimapBorder", "MinimapBorderTop", "MinimapZoomIn", "MinimapZoomOut", "MinimapCompassTexture",
  "MiniMapWorldMapButton", "MinimapZoneTextButton", "MinimapToggleButton", "MinimapBackdrop", "MinimapNorthTag",
  "MinimapZoneText"}
MM.DECOR_CLUSTER = {"BorderTop", "ZoneTextButton", "Background"}
-- the game's buttons worth keeping, moved onto the map's corners: {global name or {"MinimapCluster", field...}, corner}
MM.KEEP = {
  {"MiniMapMailFrame", "TOPLEFT"}, {{"MinimapCluster", "IndicatorFrame"}, "TOPLEFT"}, {{"MinimapCluster", "MailFrame"}, "TOPLEFT"},
  {"MiniMapTracking", "TOPRIGHT"}, {{"MinimapCluster", "Tracking"}, "TOPRIGHT"}, {"MiniMapTrackingFrame", "TOPRIGHT"},
  {"MiniMapBattlefieldFrame", "RIGHT"}, {"QueueStatusButton", "RIGHT"}, {"MiniMapLFGFrame", "RIGHT"},
  {"GameTimeFrame", "BOTTOMRIGHT"}, -- (1.19) the calendar at the bottom right, the queue buttons at the right
}
MM.ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
MM.SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"

local function find(path)
  if type(path) == "string" then return rawget(_G, path) end
  local t = rawget(_G, path[1])
  for i = 2, #path do t = type(t) == "table" and t[path[i]] or nil end
  return t
end
MM.find = find
local function pathName(path) return type(path) == "string" and path or table.concat(path, ".") end

-- ---------------------------------------------------------------- remembered changes
MM.saved = {}
-- remember a frame's parent, points, size and scale once, before the first change
local function keep(obj, key)
  if MM.saved[key] or not obj then return end
  local pts = {}
  for i = 1, (obj.GetNumPoints and obj:GetNumPoints()) or 0 do pts[i] = {obj:GetPoint(i)} end
  MM.saved[key] = {obj = obj, parent = obj.GetParent and obj:GetParent(), pts = pts,
    w = obj.GetWidth and obj:GetWidth(), h = obj.GetHeight and obj:GetHeight(), scale = obj.GetScale and obj:GetScale()}
end
function MM.restore()
  NS.LK.safe("minimap restore", function()
    for key, s in pairs(MM.saved) do
      local o = s.obj
      if s.parent and o.SetParent then o:SetParent(s.parent) end
      if #s.pts > 0 then o:ClearAllPoints(); for _, p in ipairs(s.pts) do o:SetPoint(unpack(p)) end end
      if s.w and s.h and o.SetSize then o:SetSize(s.w, s.h) end
      if s.scale and o.SetScale then o:SetScale(s.scale) end
      MM.saved[key] = nil
    end
    if Minimap and Minimap.SetMaskTexture then pcall(Minimap.SetMaskTexture, Minimap, "Textures\\MinimapMask") end
    if Minimap and MM.oldWheel ~= nil then Minimap:SetScript("OnMouseWheel", MM.oldWheel or nil) end
    NS.showBits("minimap:")
  end)
end

-- ---------------------------------------------------------------- building and applying
function MM.size() return MM.SIZE[NS.get("minimap", "size")] or MM.SIZE.M end
function MM.build()
  local K = NS.kit
  local C = K.C
  local h = CreateFrame("Frame", "BeautifulUI_Minimap", UIParent)
  h:SetFrameStrata("LOW")
  K.dress(h, C.card, 0.95, C.edge, 8)
  NS.skin.lift(h, 8, true)
  h.zone = NS.unitText(h, 12, true)
  h.zone:SetPoint("TOP", 0, -8)
  h.zone:SetJustifyH("CENTER")
  MM.holder = h
  NS.scaleFrame(h)
  -- the gathered buttons: one button at the bottom-left corner, a card of them when clicked
  local b = K.button(h, "+", 22, 22)
  b:SetFrameLevel((h:GetFrameLevel() or 1) + 10)
  b.tip = L["Your addons' minimap buttons"]
  b:SetScript("OnClick", function() MM.flyout() end)
  MM.gatherBtn = b
  -- (1.19) a button of its own that opens Beautiful UI's settings, as /bui does
  local o = CreateFrame("Button", "BeautifulUI_MinimapButton", h)
  o:SetSize(22, 22)
  o:SetFrameLevel((h:GetFrameLevel() or 1) + 10)
  K.dress(o, C.card, 0.95, C.edge, 4)
  NS.skin.lift(o, 4, true)
  o.icon = o:CreateTexture(nil, "ARTWORK")
  o.icon:SetPoint("TOPLEFT", 3, -3); o.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  o.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  o.icon:SetTexture("Interface\\Icons\\INV_Misc_Gem_Pearl_04")
  o:RegisterForClicks("AnyUp")
  -- (1.24) right-click: move-frames mode (it says so and stays shut in a fight)
  o:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then
      if NS.mover then NS.mover.toggle() end
    elseif NS.ui then NS.ui.toggle() end
  end)
  o:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(L["Beautiful UI"])
    GameTooltip:AddLine(L["Click for the settings (/bui)."], 1, 1, 1)
    GameTooltip:AddLine(L["Right-click to move frames."], 1, 1, 1)
    GameTooltip:Show()
  end)
  o:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  MM.buiBtn = o
  return h
end
function MM.apply()
  local h = MM.holder
  if not h then return end
  NS.LK.safe("minimap apply", function()
    local s = MM.size()
    local round = NS.get("minimap", "shape") == "round"
    h:SetSize(s + MM.PAD * 2, s + MM.PAD * 2)
    if h.bg then h.bg:SetAlpha(round and 0 or 1) end
    if h.edge then h.edge:SetAlpha(round and 0 or 1) end
    keep(Minimap, "Minimap")
    Minimap:SetParent(h)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", h, "CENTER", 0, 0)
    Minimap:SetSize(s, s)
    if Minimap.SetMaskTexture then pcall(Minimap.SetMaskTexture, Minimap, round and MM.ROUND_MASK or MM.SQUARE_MASK) end
    -- the game's map keeps its zoom when resized; nudging it makes it redraw at the new size
    local z = NS.V(Minimap.GetZoom, Minimap)
    if z then pcall(Minimap.SetZoom, Minimap, z > 0 and z - 1 or z + 1); pcall(Minimap.SetZoom, Minimap, z) end
    h.zone:SetShown(NS.get("minimap", "zone") and true or false)
    h.zone:SetWidth(s - 20)
    MM.gatherBtn:ClearAllPoints()
    MM.gatherBtn:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", round and 6 or 8, round and 6 or 8)
    MM.buiBtn:ClearAllPoints()
    if NS.get("minimap", "collect") then MM.buiBtn:SetPoint("LEFT", MM.gatherBtn, "RIGHT", 4, 0)
    else MM.buiBtn:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", round and 6 or 8, round and 6 or 8) end
    for _, k in ipairs(MM.KEEP) do
      local o = find(k[1])
      if type(o) == "table" and o.SetPoint then
        keep(o, "keep:" .. pathName(k[1]))
        o:SetParent(h)
        o:ClearAllPoints()
        o:SetPoint(k[2], h, k[2], (k[2]:find("LEFT") and 4) or (k[2]:find("RIGHT") and -4) or 0, (k[2]:find("TOP") and -4) or (k[2]:find("BOTTOM") and 4) or 0)
        if o.SetFrameLevel then o:SetFrameLevel((h:GetFrameLevel() or 1) + 8) end
      end
    end
    if NS.infobar and NS.infobar.place then NS.infobar.place() end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
  MM.gatherBtn:SetShown(NS.get("minimap", "collect") and true or false)
  MM.zone()
end
function MM.hideDecor()
  for _, n in ipairs(MM.DECOR) do
    local o = rawget(_G, n)
    if o then NS.hideBit(o, "minimap:" .. n); MM.found = (MM.found or 0) + 1 end
  end
  local cl = rawget(_G, "MinimapCluster")
  for _, n in ipairs(MM.DECOR_CLUSTER) do
    local o = type(cl) == "table" and cl[n]
    if type(o) == "table" then NS.hideBit(o, "minimap:cluster." .. n); MM.found = (MM.found or 0) + 1 end
  end
end
function MM.zone()
  local h = MM.holder
  if not h then return end
  local z = NS.V(GetMinimapZoneText) or NS.V(GetZoneText) or ""
  h.zone:SetText(z)
  local pvp = NS.V(C_PvP and C_PvP.GetZonePVPInfo) or NS.V(GetZonePVPInfo)
  local col = {friendly = {0.3, 0.9, 0.4}, hostile = {0.95, 0.3, 0.3}, contested = {1, 0.75, 0.3}, sanctuary = {0.5, 0.8, 1}}
  local c = col[pvp or ""] or NS.kit.C.text
  h.zone:SetTextColor(c[1], c[2], c[3])
end
-- the mouse wheel zooms the map
function MM.wheel()
  if MM.oldWheel == nil then MM.oldWheel = Minimap:GetScript("OnMouseWheel") or false end
  Minimap:EnableMouseWheel(true)
  Minimap:SetScript("OnMouseWheel", function(self, d)
    local z = NS.V(self.GetZoom, self) or 0
    local mx = NS.V(self.GetZoomLevels, self) or 6
    z = math.max(0, math.min(mx - 1, z + (d > 0 and 1 or -1)))
    pcall(self.SetZoom, self, z)
  end)
end

-- ---------------------------------------------------------------- gathering other addons' buttons
MM.gathered, MM.gset = {}, {}
local function isAddonButton(c)
  if type(c) ~= "table" or not c.GetName or c == MM.gatherBtn then return false end
  local n = c:GetName()
  if type(n) ~= "string" then return false end
  if n:find("^BeautifulUI") then return false end
  for _, k in ipairs(MM.KEEP) do if type(k[1]) == "string" and k[1] == n then return false end end
  local low = n:lower()
  return n:find("^LibDBIcon") ~= nil or low:find("minimapbutton", 1, true) ~= nil
end
function MM.gather()
  if not NS.get("minimap", "collect") or NS.LK.inCombat() then return 0 end
  local found = 0
  for _, parent in ipairs({Minimap, rawget(_G, "MinimapBackdrop")}) do
    if parent and parent.GetChildren then
      for _, c in ipairs({parent:GetChildren()}) do
        if isAddonButton(c) and not MM.gset[c] then
          keep(c, "btn:" .. c:GetName())
          MM.gset[c] = true
          table.insert(MM.gathered, c)
          found = found + 1
        end
      end
    end
  end
  for _, c in ipairs(MM.gathered) do if c.Hide then c:Hide() end end
  return found
end
-- the card of gathered buttons beside the corner button
function MM.flyout()
  local K = NS.kit
  MM.gather()
  local F = MM.fly
  if not F then
    F = K.card(UIParent, 100, 40, K.C.card)
    F.solid = true
    F:SetFrameStrata("DIALOG")
    F:SetClampedToScreen(true)
    F:EnableMouse(true)
    F.empty = K.text(F, 11, K.C.mute); F.empty:SetPoint("CENTER"); F.empty:SetText(L["No addon buttons yet"])
    F:Hide()
    MM.fly = F
  end
  if F:IsShown() then
    for _, c in ipairs(MM.gathered) do c:Hide() end
    F:Hide(); return
  end
  local per, sz = 6, 32
  local n = #MM.gathered
  F:SetSize(math.max(150, math.min(n, per) * sz + 12), math.max(1, math.ceil(n / per)) * sz + 12)
  F:ClearAllPoints(); F:SetPoint("TOPLEFT", MM.gatherBtn, "BOTTOMLEFT", 0, -4)
  F.empty:SetShown(n == 0)
  for i, c in ipairs(MM.gathered) do
    c:SetParent(F)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", F, "TOPLEFT", 6 + ((i - 1) % per) * sz, -6 - math.floor((i - 1) / per) * sz)
    c:SetFrameLevel((F:GetFrameLevel() or 1) + 2)
    c:Show()
  end
  F:Show()
end

-- ---------------------------------------------------------------- the module
NS.module("minimap", {name = "Minimap", order = 2, other = {"Minimap"},
  enable = function()
    if not Minimap then error("this client has no Minimap") end
    MM.build()
    MM.hideDecor()
    MM.apply()
    MM.wheel()
    NS.mover.add(MM.holder, "minimap", L["Minimap"], "minimap")
    for _, e in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do NS.on(e, MM.zone) end
    for _, t in ipairs({2, 6, 15}) do NS.later(t, MM.gather) end
    MM.on = true
  end,
  disable = function() MM.restore() end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "minimap" or not MM.on then return end
  if key == "collect" and not NS.get("minimap", "collect") then
    -- every gathered button back where its addon put it
    for i = #MM.gathered, 1, -1 do
      local c = MM.gathered[i]
      local s = MM.saved["btn:" .. c:GetName()]
      if s then
        if s.parent then c:SetParent(s.parent) end
        if #s.pts > 0 then c:ClearAllPoints(); for _, p in ipairs(s.pts) do c:SetPoint(unpack(p)) end end
        c:Show()
        MM.saved["btn:" .. c:GetName()] = nil
      end
      MM.gset[c] = nil
      MM.gathered[i] = nil
    end
    if MM.fly then MM.fly:Hide() end
  end
  MM.apply()
end)
