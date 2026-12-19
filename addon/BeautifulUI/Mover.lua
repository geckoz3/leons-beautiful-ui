-- Leon's Beautiful UI: move-frames mode (/bui move, or Move frames in the settings window). Our own, not the game's
-- Edit Mode. Every frame Beautiful UI draws registers here; in move-frames mode each gets an outlined box you can drag
-- (it snaps to the grid), nudge with the arrow keys (Shift: 10 at a time) or click for that frame's settings beside it.
-- Positions are saved per profile, as an offset from a point of the screen in the screen's own units, so they keep
-- their place at any scale. Frames can't move in combat: the mode closes when combat starts. Every move can be undone
-- (Undo on the bar, NS.undo in Settings.lua); a frame's arrow-key nudges in a row are one step.
local _, NS = ...
NS = NS or {}
local L = NS.L
local MV = {list = {}, byId = {}}
NS.mover = MV

-- frame: what moves; id: its key in the profile's positions; label: its name in the box; mod: whose settings a click
-- opens; opts.locked() true while the frame is placed by something else (the info bar under the minimap)
function MV.add(frame, id, label, mod, opts)
  local e = {frame = frame, id = id, label = label, mod = mod, opts = opts or {}}
  table.insert(MV.list, e)
  MV.byId[id] = e
  MV.place(id)
  if MV.on then MV.makeBox(e) end
  return e
end
function MV.posOf(id)
  local p = NS.profile().pos[id]
  if type(p) == "table" and p[1] then return p end
  return NS.presetPos(id)
end
function MV.locked(e) return e.opts.locked and e.opts.locked() or false end
-- put one frame where its profile (or the layout) says
function MV.place(id)
  local e = MV.byId[id]
  if not e or MV.locked(e) then return end
  local p = MV.posOf(id)
  if not p then return end
  NS.LK.safe("place " .. id, function()
    local f = e.frame
    local s = (f.GetScale and f:GetScale()) or 1
    if s <= 0 then s = 1 end
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2] or p[1], (p[3] or 0) / s, (p[4] or 0) / s)
  end)
end
function MV.placeAll()
  for _, e in ipairs(MV.list) do MV.place(e.id) end
  if MV.on then MV.syncBoxes() end
end
-- remember a frame's place before it changes, so Undo can put it back (nudge: the step joins the nudges before it)
function MV.remember(id, nudge)
  local e = MV.byId[id]
  local old = NS.profile().pos[id]
  NS.undo.push({kind = "pos", id = id, old = old and NS.LK.copy(old) or nil,
    label = string.format(L["%s moved"], e and e.label or id), merge = nudge and ("nudge " .. id) or nil})
end
-- save a frame's place: its centre against the screen's centre, snapped to the grid
function MV.save(id, x, y)
  local g = tonumber(NS.get("mover", "grid")) or 0
  if g > 0 then x, y = math.floor(x / g + 0.5) * g, math.floor(y / g + 0.5) * g end
  MV.remember(id)
  NS.profile().pos[id] = {"CENTER", "CENTER", x, y}
  MV.place(id)
end
function MV.reset(id)
  if NS.profile().pos[id] == nil then return end
  MV.remember(id)
  NS.profile().pos[id] = nil
  MV.place(id)
  if MV.on then MV.syncBoxes() end
end
-- a frame's centre against the screen's centre, in the screen's units
function MV.centreOf(f)
  local fx, fy = f:GetCenter()
  local ux, uy = UIParent:GetCenter()
  if not (fx and ux) then return 0, 0 end
  local s = (f.GetEffectiveScale and f:GetEffectiveScale() or 1) / (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1)
  return fx * s - ux, fy * s - uy
end

-- ---------------------------------------------------------------- the mode
function MV.toggle() if MV.on then MV.lock() else MV.unlock() end end
function MV.unlock()
  if NS.LK.inCombat() then NS.say(L["Frames can't move in combat: try again after the fight."]); return false end
  local K = NS.makeKit()
  MV.on = true
  MV.build(K)
  MV.drawGrid()
  for _, e in ipairs(MV.list) do MV.makeBox(e) end
  MV.syncBoxes()
  MV.frame:Show()
  if NS.ui and NS.ui.frame then NS.ui.frame:Hide() end
  NS.emit("BUI_MOVER", true)
  return true
end
function MV.lock()
  MV.on = false
  if MV.frame then MV.frame:Hide() end
  if MV.card then MV.card:Hide() end
  for _, e in ipairs(MV.list) do if e.box then e.box:Hide() end end
  MV.selected = nil
  NS.emit("BUI_MOVER", false)
end
NS.on("PLAYER_REGEN_DISABLED", function()
  if MV.on then MV.lock(); NS.say(L["Move-frames mode closed for combat."]) end
end)
NS.on("BUI_SET", function(mod, key) if mod == "mover" and key == "grid" and MV.on then MV.drawGrid() end end)

-- the dimmed screen with the grid, and the bar across the top with the help text, Grid and Done
function MV.build(K)
  if MV.frame then return end
  local C = K.C
  local f = CreateFrame("Frame", "BeautifulUIMover", UIParent)
  f:SetAllPoints(UIParent)
  f:SetFrameStrata("DIALOG")
  f:Hide()
  f.dim = K.tex(f, "BACKGROUND", {0, 0, 0}, 0.35)
  f.dim:SetAllPoints()
  f.lines = {}
  MV.frame = f
  local bar = K.card(f, 720, 64, C.card)
  bar.solid = true
  bar:SetPoint("TOP", 0, -60)
  bar:SetFrameStrata("FULLSCREEN_DIALOG")
  local t = K.text(bar, 16, C.line, K.BOLD); t:SetPoint("TOPLEFT", 14, -12); t:SetText(L["Move frames"])
  local h = K.text(bar, 11, C.mute); h:SetPoint("TOPLEFT", 14, -34); h:SetWidth(330); h:SetWordWrap(true)
  h:SetText(L["Drag a frame. Arrow keys nudge it (Shift: 10). Click it for its settings."])
  local done = K.button(bar, L["Done"], 80, 28, true); done:SetPoint("RIGHT", -12, 0)
  done:SetScript("OnClick", function() MV.lock() end)
  MV.undoBtn = K.button(bar, L["Undo"], 70, 28); MV.undoBtn:SetPoint("RIGHT", done, "LEFT", -8, 0)
  MV.undoBtn:SetScript("OnClick", function() NS.undo.undo(); MV.syncBoxes() end)
  MV.syncUndo()
  local gl = K.label(bar, L["Grid"]); gl:SetPoint("TOPLEFT", 360, -14)
  MV.gridSeg = K.seg(bar, {{0, L["Off"]}, {8, "8"}, {16, "16"}, {32, "32"}}, function() return NS.get("mover", "grid") end,
    function(v) NS.set("mover", "grid", v) end, 36)
  MV.gridSeg:SetPoint("TOPLEFT", 360, -30)
  MV.bar = bar
end
-- the bar's Undo: usable while there's something to undo, its tip names the step
function MV.syncUndo()
  local b = MV.undoBtn
  if not b then return end
  local top = NS.undo.top()
  b:SetUsable(top ~= nil, L["Nothing to undo."])
  b.tip = top and string.format(L["Undo: %s"], top.label or "") or nil
end
NS.on("BUI_UNDO", function() MV.syncUndo() end)
function MV.drawGrid()
  local f = MV.frame
  if not f then return end
  for _, l in ipairs(f.lines) do l:Hide() end
  local g = tonumber(NS.get("mover", "grid")) or 0
  if MV.gridSeg then MV.gridSeg:Sync() end
  if g <= 0 then return end
  local K = NS.kit
  local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
  local n = 0
  local function line(vertical, off, centre)
    n = n + 1
    local l = f.lines[n]
    if not l then l = f:CreateTexture(nil, "BORDER"); f.lines[n] = l end
    local c = centre and K.C.line or {1, 1, 1}
    l:SetColorTexture(c[1], c[2], c[3], centre and 0.5 or 0.07)
    l:ClearAllPoints()
    if vertical then l:SetPoint("TOP", f, "TOP", off, 0); l:SetPoint("BOTTOM", f, "BOTTOM", off, 0); l:SetWidth(1)
    else l:SetPoint("LEFT", f, "LEFT", 0, off); l:SetPoint("RIGHT", f, "RIGHT", 0, off); l:SetHeight(1) end
    l:Show()
  end
  local step = g * math.max(1, math.floor(32 / g)) -- never denser than one line every 32
  for x = 0, w / 2, step do line(true, x, x == 0); if x > 0 then line(true, -x) end end
  for y = 0, h / 2, step do line(false, y, y == 0); if y > 0 then line(false, -y) end end
end
-- a frame's box: its outline, its name, drag to move, arrows to nudge, click for settings
function MV.makeBox(e)
  if e.box then return e.box end
  local K = NS.kit
  local C = K.C
  local b = CreateFrame("Button", nil, MV.frame)
  b:SetFrameStrata("FULLSCREEN")
  b:SetMovable(true)
  b:EnableMouse(true)
  b:RegisterForDrag("LeftButton")
  b:SetClampedToScreen(true)
  b.fill = NS.skin.shape(b, "BACKGROUND", C.line, 0.18, 8)
  b.edge = NS.skin.shape(b, "BORDER", C.line, 0.9, 8, true)
  b.t = K.text(b, 12, C.text, K.BOLD); b.t:SetPoint("CENTER"); b.t:SetText(e.label)
  b.e, b.dragging, b.moved = e, false, false
  b:SetScript("OnDragStart", function(self)
    if MV.locked(self.e) or NS.LK.inCombat() then return end
    local x, y = MV.centreOf(self)
    self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "CENTER", x, y)
    self.dragging = true
    self:StartMoving()
  end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.dragging = nil
    local x, y = MV.centreOf(self)
    MV.save(self.e.id, x, y)
    self.moved = true
    MV.syncBoxes()
  end)
  b:SetScript("OnUpdate", function(self)
    if not self.dragging then return end
    local x, y = MV.centreOf(self)
    local f, s = self.e.frame, self.e.frame:GetScale() or 1
    if not NS.LK.inCombat() then f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s) end
  end)
  b:SetScript("OnClick", function(self)
    if self.moved then self.moved = nil end
    MV.select(self.e)
  end)
  b:SetScript("OnKeyDown", function(self, key)
    local d = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
    local dx, dy = 0, 0
    if key == "LEFT" then dx = -d elseif key == "RIGHT" then dx = d elseif key == "UP" then dy = d elseif key == "DOWN" then dy = -d end
    if key == "ESCAPE" then MV.lock(); return end
    if dx == 0 and dy == 0 then
      if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, true) end
      return
    end
    if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
    local p = MV.posOf(self.e.id)
    local x, y = MV.centreOf(self.e.frame)
    if p and p[1] == "CENTER" and p[2] == "CENTER" then x, y = p[3], p[4] end
    -- a nudge isn't snapped: it's for the last pixel
    MV.remember(self.e.id, true)
    NS.profile().pos[self.e.id] = {"CENTER", "CENTER", x + dx, y + dy}
    MV.place(self.e.id)
    MV.syncBoxes()
  end)
  e.box = b
  return b
end
-- every box over its frame, at its frame's size
function MV.syncBoxes()
  for _, e in ipairs(MV.list) do
    local b = e.box
    if b then
      local f = e.frame
      local s = f.GetScale and f:GetScale() or 1
      b:SetSize(math.max(40, (f:GetWidth() or 100) * s), math.max(20, (f:GetHeight() or 30) * s))
      b:ClearAllPoints()
      local x, y = MV.centreOf(f)
      b:SetPoint("CENTER", UIParent, "CENTER", x, y)
      local lk = MV.locked(e)
      b.t:SetText(lk and (e.label .. "  " .. L["(follows the minimap)"]) or e.label)
      b:SetAlpha(lk and 0.5 or 1)
      local sel = MV.selected == e
      if b.edge then b.edge:SetColorTexture(1, 1, 1, sel and 1 or 0.6) end
      if b.EnableKeyboard then b:EnableKeyboard(sel and not lk) end
      b:SetShown(MV.on and (not e.opts.shown or e.opts.shown()))
    end
  end
end

-- ---------------------------------------------------------------- click to edit: the frame's settings beside it
function MV.select(e)
  MV.selected = e
  MV.syncBoxes()
  local K = NS.kit
  local C = K.C
  local card = MV.card
  if not card then
    card = K.card(MV.frame, 300, 200, C.card)
    card.solid = true
    card:SetFrameStrata("FULLSCREEN_DIALOG")
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card.body = false
    card.x = K.button(card, "x", 24, 24); card.x:SetPoint("TOPRIGHT", -8, -8)
    card.x:SetScript("OnClick", function() card:Hide(); MV.selected = nil; MV.syncBoxes() end)
    MV.card = card
  end
  if card.body then card.body:Hide() end
  local body = CreateFrame("Frame", nil, card)
  body:SetPoint("TOPLEFT"); body:SetPoint("BOTTOMRIGHT")
  card.body = body
  local y = K.heading(body, e.label, L["Its settings; Reset position puts it back where the layout has it."], 272)
  local defs = {}
  for _, d in ipairs(NS.SETTINGS) do
    if d.mod == e.mod and not d.more and d.kind ~= "theme" and d.kind ~= "picture" then table.insert(defs, d) end
  end
  y = NS.options and NS.options.controls(body, K, defs, 14, y, 272) or y
  local rp = K.button(body, L["Reset position"], 130, 24); rp:SetPoint("TOPLEFT", 14, y - 6)
  rp:SetScript("OnClick", function() MV.reset(e.id) end)
  card:SetHeight(-y + 44)
  card:ClearAllPoints()
  local b = e.box
  local bx = b and MV.centreOf(b) or 0
  if bx > 0 then card:SetPoint("TOPRIGHT", b, "TOPLEFT", -10, 0) else card:SetPoint("TOPLEFT", b, "TOPRIGHT", 10, 0) end
  card:Show()
  return card
end
