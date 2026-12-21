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
  -- (1.47.0) the frame's own scale goes with its id
  NS.scaleId[frame] = id
  if NS.ownScale(id) ~= 1 then NS.LK.safe(nil, function() frame:SetScale(NS.scaleOf(frame)) end) end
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
-- (1.34) pinned: a place may hang on another frame (to = its id, side = the edge it sits on), so it follows that frame
-- when it moves or grows. MV.SIDE[side] = this frame's point, the other's point, and which way the gap goes.
MV.SIDE = {RIGHT = {"LEFT", "RIGHT", 1, 0}, LEFT = {"RIGHT", "LEFT", -1, 0}, TOP = {"BOTTOM", "TOP", 0, 1}, BOTTOM = {"TOP", "BOTTOM", 0, -1}}
MV.GAP = 6
-- the frame a place hangs on, while it's there to hang on (its part may be off) and the chain doesn't loop
function MV.pinOf(id, p)
  p = p or MV.posOf(id)
  local to = type(p) == "table" and p.to
  local o = to and MV.byId[to]
  if not o or to == id or MV.loops(id, to) then return nil end
  return o
end
-- would pinning id to "to" make a loop (to, or something it hangs on, already hangs on id)?
function MV.loops(id, to)
  local seen, cur = {}, to
  while cur and not seen[cur] do
    if cur == id then return true end
    seen[cur] = true
    local p = NS.profile().pos[cur]
    cur = type(p) == "table" and p.to or nil
  end
  return cur ~= nil
end
-- put one frame where its profile (or the layout) says
function MV.place(id)
  local e = MV.byId[id]
  if not e or MV.locked(e) then return end
  local p = MV.posOf(id)
  if not p then return end
  NS.LK.safe("place " .. id, function()
    if e.opts.resize then e.opts.resize() end
    local f = e.frame
    local s = (f.GetScale and f:GetScale()) or 1
    if s <= 0 then s = 1 end
    f:ClearAllPoints()
    local o = MV.pinOf(id, p)
    if o then f:SetPoint(p[1], o.frame, p[2] or p[1], (p[3] or 0) / s, (p[4] or 0) / s)
    else
      local q = (p.to and NS.presetPos(id)) or p
      if q.to then q = {"CENTER", "CENTER", 0, 0} end
      f:SetPoint(q[1], UIParent, q[2] or q[1], (q[3] or 0) / s, (q[4] or 0) / s)
    end
  end)
end
-- pin id to another frame on a side (to = nil or "" unpins it where it stands now)
function MV.pin(id, to, side)
  local e = MV.byId[id]
  if not e then return false end
  if to == nil or to == "" then
    local old = NS.profile().pos[id]
    if not (type(old) == "table" and old.to) then return false end
    local x, y = MV.centreOf(e.frame)
    MV.remember(id)
    NS.profile().pos[id] = {"CENTER", "CENTER", x, y, w = old.w, h = old.h}
  else
    if to == id or not MV.byId[to] or MV.loops(id, to) then return false end
    local sd = MV.SIDE[side] or MV.SIDE.RIGHT
    local old = NS.profile().pos[id]
    MV.remember(id)
    NS.profile().pos[id] = {sd[1], sd[2], sd[3] * MV.GAP, sd[4] * MV.GAP, to = to, side = MV.SIDE[side] and side or "RIGHT",
      w = type(old) == "table" and old.w or nil, h = type(old) == "table" and old.h or nil}
  end
  MV.place(id)
  MV.placeAll()
  return true
end
-- (1.34) Match: this frame takes the width or height of the frame it's pinned to (frames that can resize: unit frames)
function MV.match(id, which)
  local e = MV.byId[id]
  local p = NS.profile().pos[id]
  local o = e and e.opts.resize and MV.pinOf(id, p)
  if not o then return false end
  local os, s = o.frame:GetScale() or 1, e.frame:GetScale() or 1
  local v = (which == "h" and o.frame:GetHeight() or o.frame:GetWidth() or 0) * os / s
  if v <= 0 then return false end
  MV.remember(id)
  local q = NS.LK.copy(p)
  q[which] = math.floor(v + 0.5)
  NS.profile().pos[id] = q
  MV.placeAll()
  return true
end
-- a frame's own size from Match, or nil (unit frames ask this in their size)
function MV.sizeOf(id)
  local p = NS.profile().pos[id]
  if type(p) ~= "table" or not MV.pinOf(id, p) then return nil, nil end
  return tonumber(p.w), tonumber(p.h)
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
function MV.save(id, x, y, exact)
  local g = tonumber(NS.get("mover", "grid")) or 0
  if g > 0 and not exact then x, y = math.floor(x / g + 0.5) * g, math.floor(y / g + 0.5) * g end
  MV.remember(id)
  local old = NS.profile().pos[id]
  -- dragging a pinned frame unpins it; a size from Match goes with the pin
  NS.profile().pos[id] = {"CENTER", "CENTER", x, y}
  MV.place(id)
  if type(old) == "table" and old.to then MV.placeAll() end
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
  MV.group = MV.group or ((NS.V(IsInRaid) and "raid40") or "party")
  if MV.groupSeg then MV.groupSeg:Sync() end
  for _, e in ipairs(MV.list) do MV.makeBox(e) end
  MV.syncBoxes()
  MV.frame:Show()
  if NS.ui and NS.ui.frame then NS.ui.frame:Hide() end
  NS.emit("BUI_MOVER", true)
  return true
end
function MV.lock()
  MV.on = false
  MV.ghostAll(false)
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
  local bar = K.card(f, 950, 76, C.card)
  bar.solid = true
  bar:SetPoint("TOP", 0, -60)
  bar:SetFrameStrata("FULLSCREEN_DIALOG")
  local t = K.text(bar, 16, C.line, K.BOLD); t:SetPoint("TOPLEFT", 14, -12); t:SetText(L["Move frames"])
  local h = K.text(bar, 11, C.mute); h:SetPoint("TOPLEFT", 14, -34); h:SetWidth(330); h:SetWordWrap(true)
  h:SetText(L["Drag a frame. Arrow keys nudge it (Shift: 10). Point at it for its name, click it for its settings."])
  h:SetWidth(300)
  local done = K.button(bar, L["Done"], 80, 28, true); done:SetPoint("RIGHT", -12, 0)
  done:SetScript("OnClick", function() MV.lock() end)
  MV.undoBtn = K.button(bar, L["Undo"], 70, 28); MV.undoBtn:SetPoint("RIGHT", done, "LEFT", -8, 0)
  MV.undoBtn:SetScript("OnClick", function() NS.undo.undo(); MV.syncBoxes() end)
  MV.syncUndo()
  -- (1.12.1) which group the previews show: one at a time, so the party and the raid never cover each other
  local pl = K.label(bar, L["Preview"]); pl:SetPoint("TOPLEFT", 330, -14)
  MV.groupSeg = K.seg(bar, {{"party", L["Party"]}, {"raid10", L["Raid 10"]}, {"raid25", "25"}, {"raid40", "40"}},
    function() return MV.group end, function(v) MV.group = v; MV.syncBoxes() end, 52)
  MV.groupSeg:SetPoint("TOPLEFT", 330, -30)
  -- (1.40.6) Grid follows Preview with a gap: at a fixed x it touched Preview's last button
  local gl = K.label(bar, L["Grid"]); gl:SetPoint("TOPLEFT", MV.groupSeg, "TOPRIGHT", 24, 16)
  MV.gridSeg = K.seg(bar, {{0, L["Off"]}, {8, "8"}, {16, "16"}, {32, "32"}}, function() return NS.get("mover", "grid") end,
    function(v) NS.set("mover", "grid", v) end, 36)
  MV.gridSeg:SetPoint("TOPLEFT", MV.groupSeg, "TOPRIGHT", 24, 0)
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
    l:SetColorTexture(c[1], c[2], c[3], centre and 0.3 or 0.05)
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
  b.fill = NS.skin.shape(b, "BACKGROUND", C.card, 0.55, 8)
  -- the outline sits on its own frame above the preview
  b.ov = CreateFrame("Frame", nil, b)
  b.ov:SetAllPoints()
  b.ov:SetFrameLevel((b:GetFrameLevel() or 1) + 20)
  b.edge = NS.skin.shape(b.ov, "BORDER", C.line, 0.9, 8, true)
  -- the frame's name: on a tag just outside the box (above it, or under it at the top of the screen), so it never
  -- covers the frame; shown while the pointer is over the box or it's selected
  b.tag = CreateFrame("Frame", nil, b)
  b.tag:SetFrameLevel((b:GetFrameLevel() or 1) + 21)
  b.tag:SetHeight(20)
  K.dress(b.tag, C.card, 0.96, C.line, 4)
  b.t = K.text(b.tag, 11, C.text, K.BOLD); b.t:SetPoint("LEFT", 7, 0); b.t:SetText(e.label)
  b.tag:Hide()
  b:SetScript("OnEnter", function(self) self.hover = true; MV.syncTag(self) end)
  b:SetScript("OnLeave", function(self) self.hover = false; MV.syncTag(self) end)
  b.e, b.dragging, b.moved = e, false, false
  b.pv, b.pvSig, b.hover, b.cy = false, false, false, 0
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
    -- (1.17) with Grid off, a frame lined up with another lands exactly in line (with a grid, the grid places it)
    local ax, ay = MV.align(self, x, y)
    MV.showGuides(false)
    local g = tonumber(NS.get("mover", "grid")) or 0
    if g <= 0 and (ax or ay) then MV.save(self.e.id, ax or x, ay or y, true) else MV.save(self.e.id, x, y) end
    self.moved = true
    MV.syncBoxes()
  end)
  b:SetScript("OnUpdate", function(self)
    if not self.dragging then return end
    local x, y = MV.centreOf(self)
    local f, s = self.e.frame, self.e.frame:GetScale() or 1
    if not NS.LK.inCombat() then f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s) end
    local ax, ay, gx, gy = MV.align(self, x, y)
    MV.showGuides(true, gx, gy)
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
    if p and MV.pinOf(self.e.id, p) then
      -- (1.34) a pinned frame keeps its pin: the nudge moves it against the frame it hangs on
      local q = NS.LK.copy(p); q[3], q[4] = (q[3] or 0) + dx, (q[4] or 0) + dy
      NS.profile().pos[self.e.id] = q
      if MV.card and MV.card:IsShown() and MV.selected == self.e and MV.card.nudge then MV.card.nudge() end
    else
      NS.profile().pos[self.e.id] = {"CENTER", "CENTER", x + dx, y + dy}
    end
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
      b.cy = y
      local lk = MV.locked(e)
      local C = NS.kit.C
      b.t:SetText(lk and (e.label .. "  " .. L["(follows the minimap)"]) or e.label)
      b:SetAlpha(lk and 0.5 or 1)
      local sel = MV.selected == e
      if b.edge then
        if sel then b.edge:SetColorTexture(C.line[1], C.line[2], C.line[3], 1) else b.edge:SetColorTexture(0.42, 0.48, 0.53, 0.9) end
      end
      if b.EnableKeyboard then b:EnableKeyboard(sel and not lk) end
      local show = MV.on and (not e.opts.shown or e.opts.shown()) and MV.groupShows(e) and true or false
      b:SetShown(show)
      -- (1.45.0) a frame that's on screen shows itself (your real bars, unit frames, minimap...): its box is only an
      -- outline. A preview is drawn only for one that isn't there now (no target, no group, a tooltip, faded out).
      local real = show and MV.hasReal(e)
      if real and b.pv then b.pv:Hide(); b.pv, b.pvSig = false, false end
      local pv = show and not real and MV.preview(e)
      if b.fill then b.fill:SetAlpha((pv or real) and 0 or 1) end
      MV.ghost(e, pv and true or false)
      MV.syncTag(b)
    end
  end
end

-- (1.17) alignment: while you drag, a line in your theme's colour shows when the box's left edge, centre or right edge
-- (or top, middle, bottom) is within MV.NEAR of another frame's. Returns the centre that puts it exactly in line, and
-- where the lines go.
MV.NEAR = 5
function MV.edges(b, x, y)
  local w, h = b:GetWidth() or 0, b:GetHeight() or 0
  return {x - w / 2, x, x + w / 2}, {y + h / 2, y, y - h / 2}
end
function MV.align(b, x, y)
  local xs, ys = MV.edges(b, x, y)
  local bestX, bestY, ax, ay, gx, gy = MV.NEAR + 1, MV.NEAR + 1, nil, nil, nil, nil
  for _, e in ipairs(MV.list) do
    local o = e.box
    if o and o ~= b and o:IsShown() then
      local oxs, oys = MV.edges(o, MV.centreOf(o))
      for i = 1, 3 do
        for j = 1, 3 do
          local d = math.abs(xs[i] - oxs[j])
          if d < bestX then bestX, ax, gx = d, x + (oxs[j] - xs[i]), oxs[j] end
          d = math.abs(ys[i] - oys[j])
          if d < bestY then bestY, ay, gy = d, y + (oys[j] - ys[i]), oys[j] end
        end
      end
    end
  end
  return ax, ay, gx, gy
end
function MV.showGuides(on, gx, gy)
  local f = MV.frame
  if not f then return end
  if not MV.vline then
    local c = NS.kit.C.line
    MV.vline = f:CreateTexture(nil, "OVERLAY"); MV.vline:SetColorTexture(c[1], c[2], c[3], 0.85); MV.vline:SetWidth(1)
    MV.hline = f:CreateTexture(nil, "OVERLAY"); MV.hline:SetColorTexture(c[1], c[2], c[3], 0.85); MV.hline:SetHeight(1)
  end
  MV.vline:ClearAllPoints(); MV.hline:ClearAllPoints()
  if on and gx then MV.vline:SetPoint("TOP", f, "TOP", gx, 0); MV.vline:SetPoint("BOTTOM", f, "BOTTOM", gx, 0) end
  if on and gy then MV.hline:SetPoint("LEFT", f, "LEFT", 0, gy); MV.hline:SetPoint("RIGHT", f, "RIGHT", 0, gy) end
  MV.vline:SetShown(on and gx and true or false)
  MV.hline:SetShown(on and gy and true or false)
end

-- (1.12.1) the party box shows with Preview: Party, the raid box with a raid size
function MV.groupShows(e)
  if e.id == "party" then return MV.group == "party" end
  if e.id == "raid" then return MV.group ~= "party" end
  return true
end
MV.GROUPS = {raid10 = 2, raid25 = 5, raid40 = 8}
-- (1.12.1) while a box shows its preview, the real frame behind it fades out, so each frame shows once (alpha only;
-- the mode is never open in combat). opts.real() names the frames to fade when they aren't the frame itself (the
-- game's quest tracker, the tooltip, the bag windows). Each frame's alpha comes back when the mode closes.
MV.ghosted = {}
function MV.realOf(e)
  if e.opts.real then
    local ok, list = pcall(e.opts.real)
    if ok and type(list) == "table" then return list end
  end
  return {e.frame}
end
-- (1.45.0) is the frame itself on screen now: shown, and not faded out (by its Show choice; our own fading while a
-- preview covers it doesn't count)
MV.NEVER_REAL = {tooltip = true} -- the tooltip's box is a place, not a frame: always its sample
local function exists(u) return type(u) == "string" and UnitExists and NS.V(UnitExists, u) and true or false end
function MV.hasReal(e)
  local kind = MV.kindOf(e)
  if MV.NEVER_REAL[e.id] then return false end
  -- a unit frame is there when its unit is (the game hides the frame without one, but not always at once)
  if kind == "unit" then
    local u = rawget(e.frame, "unit")
    if type(u) == "string" and not exists(u) then return false end
  elseif kind == "party" or kind == "raid" then
    -- a group block is there when one of its members is
    for _, c in ipairs({e.frame:GetChildren()}) do
      if type(c) == "table" and exists(rawget(c, "unit")) and c.IsVisible and c:IsVisible() then return true end
    end
    return false
  end
  for _, f in ipairs(MV.realOf(e)) do
    if type(f) == "table" and f.IsVisible and f:IsVisible() then
      local a = MV.ghosted[f]
      if a == nil then a = f.GetAlpha and f:GetAlpha() or 1 end
      if (tonumber(a) or 1) > 0.05 then return true end
    end
  end
  return false
end
function MV.ghost(e, on)
  for _, f in ipairs(MV.realOf(e)) do
    if type(f) == "table" and f.SetAlpha then
      if on and MV.ghosted[f] == nil then
        MV.ghosted[f] = (f.GetAlpha and f:GetAlpha()) or 1
        NS.fader.setAlpha(f, 0)
      elseif not on and MV.ghosted[f] ~= nil then
        NS.fader.setAlpha(f, MV.ghosted[f])
        MV.ghosted[f] = nil
      end
    end
  end
end
function MV.ghostAll(on)
  for _, e in ipairs(MV.list) do MV.ghost(e, on) end
  for f, a in pairs(MV.ghosted) do if f.SetAlpha then NS.fader.setAlpha(f, a) end end
  MV.ghosted = {}
end
function MV.isGhost(f) return MV.on and MV.ghosted[f] ~= nil end

-- ---------------------------------------------------------------- previews: each box shows a sample of its frame
-- While move-frames mode is open, each box draws a look-alike of its frame at its frame's size and scale: unit frames
-- with names and health (the real unit's when there is one, a sample otherwise), filled action bars (each button's
-- own picture, or a sample), a cast bar mid-cast, a tooltip, the quest tracker and the bags. They're our own plain
-- frames, children of the boxes, so Done (or combat) hides them with the boxes. The minimap, the info bar and the
-- buff reminders show their real selves, so their boxes are only an outline.
MV.ICONS = {"Spell_Holy_HolyBolt", "Spell_Holy_FlashHeal", "Ability_Warrior_Charge", "Spell_Fire_FlameBolt",
  "Spell_Nature_Lightning", "Ability_Rogue_Sprint", "Spell_Holy_PowerWordShield", "INV_Sword_04", "Spell_Frost_FrostBolt02",
  "Ability_Hunter_SniperShot", "Spell_Shadow_ShadowWordPain", "Spell_Nature_HealingTouch", "INV_Potion_54",
  "Spell_Holy_SealOfMight", "INV_Misc_Bag_08", "Spell_Holy_Renew"}
function MV.icon(i) return "Interface\\Icons\\" .. MV.ICONS[(i - 1) % #MV.ICONS + 1] end
MV.KEYS = {"1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="}
-- sample group members: a name and a class (for its colour)
MV.MATES = {{"Aria", "PRIEST"}, {"Brann", "WARRIOR"}, {"Cela", "MAGE"}, {"Doran", "ROGUE"}, {"Elwyn", "DRUID"},
  {"Fen", "HUNTER"}, {"Gord", "WARLOCK"}, {"Hale", "PALADIN"}, {"Isla", "SHAMAN"}}
-- which preview each frame gets
MV.KIND = {player = "unit", target = "unit", tot = "unit", focus = "unit", pet = "unit", castbar = "cast", party = "party",
  raid = "raid", tooltip = "tooltip", quests = "quests", bags = "bags", bar1 = "bar", bar2 = "bar", bar3 = "bar", bar4 = "bar",
  bar5 = "bar", bar6 = "bar", bar7 = "bar", bar8 = "bar", stancebar = "bar", petbar = "bar"}
-- a sample unit when there's no real one: name, colour, health
MV.SAMPLE = {target = {"Defias Bandit", {0.85, 0.25, 0.25}, 0.62, 18}, focus = {"Kobold Miner", {0.9, 0.8, 0.3}, 0.9, 12},
  pet = {"Wolf", {0.3, 0.8, 0.35}, 0.8, 58}}
function MV.kindOf(e) return e.opts.preview or MV.KIND[e.id] end

local function classRGB(token)
  local t = token and (rawget(_G, "CUSTOM_CLASS_COLORS") or rawget(_G, "RAID_CLASS_COLORS") or {})[token]
  if t then return {t.r, t.g, t.b} end
  return {0.3, 0.8, 0.35}
end
local function short(n)
  if n >= 1000 then return string.format("%.1fk", n / 1000) end
  return tostring(n)
end
-- what a unit preview shows: {name, colour, health 0-1, level}; the real unit's when it's there and plain
function MV.unitData(unit, id, i)
  if unit and NS.V(UnitExists, unit) then
    local name = NS.V(UnitName, unit)
    local cur, max = NS.V(UnitHealth, unit), NS.V(UnitHealthMax, unit)
    local c = {0.3, 0.8, 0.35}
    if NS.uf and NS.uf.colour then local r, g, b = NS.uf.colour(unit); c = {r, g, b} end
    if type(name) == "string" then
      return {name, c, (type(cur) == "number" and type(max) == "number" and max > 0) and cur / max or 1, NS.V(UnitLevel, unit)}
    end
  end
  local s = MV.SAMPLE[id]
  if s then return {L[s[1]], s[2], s[3], s[4]} end
  local m = MV.MATES[((i or 1) - 1) % #MV.MATES + 1]
  return {L[m[1]], classRGB(m[2]), 1 - ((i or 1) % 4) * 0.12, 60}
end
-- one unit button's look (UnitFrames.lua's layout): o = {w, h, big, power, level, hmode, raid, head, port, side, dark}
function MV.pvUnit(parent, x, y, o, d)
  local K = NS.kit
  local C = K.C
  local w, h = o.w, o.h
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  K.dress(f, C.card, 0.92, C.edge, 8)
  NS.skin.lift(f, 8)
  local UH = (NS.uf and NS.uf.HEAD) or 15
  local head = o.head and true or false
  local pw = o.power and math.max(o.big and 5 or 4, math.floor((h - (head and UH or 0)) * (o.raid and 0.22 or 0.12))) or 0
  local ps = o.port and (h - 6) or 0
  local x0, x1 = 3, -3
  if ps > 0 then
    local p = CreateFrame("Frame", nil, f)
    p:SetSize(ps, ps)
    K.dress(p, C.deep, 1, d[2], 8)
    local t = p:CreateTexture(nil, "ARTWORK"); t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
    t:SetColorTexture(d[2][1] * 0.3, d[2][2] * 0.3, d[2][3] * 0.3, 1)
    if o.side == "right" then p:SetPoint("TOPRIGHT", -3, -3); x1 = -(3 + ps + 4) else p:SetPoint("TOPLEFT", 3, -3); x0 = 3 + ps + 4 end
  end
  local top = head and -(3 + UH) or -3
  local hb = NS.makeBar(f)
  hb:SetPoint("TOPLEFT", x0, top); hb:SetPoint("TOPRIGHT", x1, top)
  hb:SetHeight(h + top - 3 - (pw > 0 and pw + 2 or 0))
  if o.dark then hb:PaintDark() else hb:PaintSoft(d[2][1], d[2][2], d[2][3]) end
  hb:SetValue(d[3])
  if o.dark then
    local st = f:CreateTexture(nil, "OVERLAY"); st:SetColorTexture(d[2][1], d[2][2], d[2][3], 1); st:SetWidth(3)
    st:SetPoint("TOPLEFT", hb, "TOPLEFT"); st:SetPoint("BOTTOMLEFT", hb, "BOTTOMLEFT")
  end
  if pw > 0 then
    local pb = NS.makeBar(f)
    pb:SetPoint("BOTTOMLEFT", x0, 3); pb:SetPoint("BOTTOMRIGHT", x1, 3); pb:SetHeight(pw)
    pb:Paint(0.25, 0.5, 0.95); pb:SetValue(0.7)
  end
  local bw = w + x1 - x0
  local name = NS.unitText(f, o.raid and 10 or (o.big and 12 or 10), true)
  name:SetText(d[1])
  if head or o.dark then name:SetTextColor(d[2][1], d[2][2], d[2][3]) end
  local ht = NS.unitText(f, o.raid and 9 or 11)
  local pct = math.floor(d[3] * 100 + 0.5)
  local hp = math.floor(5000 * d[3])
  local mode = o.hmode or "both"
  if mode == "value" then ht:SetText(short(hp)) elseif mode == "percent" then ht:SetText(pct .. "%")
  elseif mode == "none" then ht:SetText("") else ht:SetText(short(hp) .. "  |cffaaaaaa" .. pct .. "%|r") end
  if o.raid then
    name:SetPoint("TOPLEFT", hb, "TOPLEFT", 4, -3); name:SetWidth(w - 12)
    ht:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", -3, 2); ht:SetJustifyH("RIGHT")
  elseif head then
    local lv = NS.unitText(f, 10)
    lv:SetPoint("BOTTOMLEFT", hb, "TOPLEFT", 1, 2); lv:SetText(tostring(d[4] or ""))
    lv:SetTextColor(1, 0.83, 0.35); lv:SetShown(o.level and true or false)
    if o.level then name:SetPoint("LEFT", lv, "RIGHT", 5, 0) else name:SetPoint("BOTTOMLEFT", hb, "TOPLEFT", 1, 2) end
    name:SetWidth(bw * 0.62)
    ht:SetPoint("RIGHT", hb, "RIGHT", -6, 0); ht:SetWidth(bw * 0.45); ht:SetJustifyH("RIGHT")
  else
    name:SetPoint("LEFT", hb, "LEFT", 6, 0); name:SetWidth(o.big and bw * 0.55 or (bw - 12))
    ht:SetPoint("RIGHT", hb, "RIGHT", -6, 0); ht:SetWidth(bw * 0.4); ht:SetJustifyH("RIGHT")
    ht:SetShown(o.big and true or false)
    if o.level and d[4] then
      local lv = NS.unitText(f, 10); lv:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
      lv:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 4, 2); lv:SetText(tostring(d[4]))
    end
  end
  return f
end
local function uopts(f, w, h)
  local head = f.header and f.header() and true or false
  return {w = w, h = h, big = f.big ~= false, power = f.showPower and f.showPower() and true or false,
    level = f.big ~= false and f.showLevel and f.showLevel() and true or false, hmode = f.hmode and f.hmode() or "both",
    head = head, port = f.portrait and f.portrait() ~= "off" and true or false, side = f.side,
    dark = f.style and f.style() == "dark" and true or false}
end
-- a square button: slate behind, a picture, a keybind
function MV.pvButton(parent, x, y, s, tex, key)
  local K = NS.kit
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(s, s)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  K.dress(b, K.C.card, 0.92, K.C.edge, 4)
  NS.skin.lift(b, 4)
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
  t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if tex then t:SetTexture(tex) end
  if key then
    local k = K.text(b, 10, {1, 1, 1}, NS.font()); k:SetPoint("TOPRIGHT", -2, -3); k:SetJustifyH("RIGHT"); k:SetText(key)
  end
  return b
end
-- a button's own picture, when the game's button has one
local function buttonTex(btn)
  if type(btn) ~= "table" then return nil end
  local n = btn.GetName and btn:GetName()
  local icon = rawget(btn, "icon") or (type(n) == "string" and rawget(_G, n .. "Icon")) or nil
  if type(icon) ~= "table" or not icon.GetTexture then return nil end
  local ok, t = pcall(icon.GetTexture, icon)
  if ok and t ~= nil and not NS.issecret(t) and (type(t) == "number" or type(t) == "string") then return t end
  return nil
end
-- a card with a few lines of text, top to bottom: {text, size, colour}
local function lines(p, list, x, y, w)
  for _, l in ipairs(list) do
    local t = NS.unitText(p, l[2], l[4])
    if l[3] then t:SetTextColor(l[3][1], l[3][2], l[3][3]) end
    t:SetPoint("TOPLEFT", x, y); t:SetWidth(w); t:SetText(l[1])
    y = y - l[2] - (l[5] or 5)
  end
  return y
end

MV.PV = {}
function MV.PV.unit(p, e, w, h)
  local f = e.frame
  local d = MV.unitData(f.unit, e.id)
  if e.id == "tot" and not NS.V(UnitExists, "targettarget") then d = MV.unitData("player", "player") end
  MV.pvUnit(p, 0, 0, uopts(f, w, h), d)
end
function MV.PV.party(p, e, w, h)
  local P = NS.party
  if not (P and P.order) then return end
  local s = P.SIZE[NS.get("party", "size")] or P.SIZE.M
  local across = NS.get("party", "grow") == "across"
  for i, f in ipairs(P.order()) do
    local x, y = 0, -(i - 1) * (s[2] + P.GAP)
    if across then x, y = (i - 1) * (s[1] + P.GAP), 0 end
    local o = uopts(f, s[1], s[2]); o.level = false
    MV.pvUnit(p, x, y, o, MV.unitData(f.unit, f.id, i))
  end
end
function MV.PV.raid(p, e, w, h)
  local R = NS.raid
  if not R then return end
  local s = R.SIZE[NS.get("raid", "size")] or R.SIZE.M
  local rows = NS.get("raid", "grow") == "rows"
  local o = {w = s[1], h = s[2], big = true, raid = true, power = NS.get("party", "power") and true or false,
    hmode = NS.get("party", "healthText"), dark = NS.get("party", "style") == "dark"}
  for g = 1, MV.GROUPS[MV.group] or R.groups or 8 do
    for k = 1, 5 do
      local x, y = (g - 1) * (s[1] + R.GAP), -(k - 1) * (s[2] + R.GAP)
      if rows then x, y = (k - 1) * (s[1] + R.GAP), -(g - 1) * (s[2] + R.GAP) end
      MV.pvUnit(p, x, y, o, MV.unitData(nil, "raid", (g - 1) * 5 + k))
    end
  end
end
function MV.PV.bar(p, e, w, h)
  local AB = NS.bars
  local d = AB and AB.byId and AB.byId[e.id]
  if not d then return end
  local s = AB.size(d)
  local keys = e.id == "bar1" and NS.get("actionbars", "keybinds")
  local off = 0
  for i, x in ipairs(AB.DEF) do if x == d then off = (i - 1) * 3 end end
  -- (1.41.1) in the bar's own shape: its buttons, in its rows and columns
  local n, cols = AB.shape(d)
  for i = 1, n do
    local x, y = ((i - 1) % cols) * (s + AB.GAP), -math.floor((i - 1) / cols) * (s + AB.GAP)
    local tex = buttonTex(d.buttons and d.buttons[i]) or MV.icon(i + off)
    MV.pvButton(p, x, y, s, tex, keys and MV.KEYS[i] or nil)
  end
end
function MV.PV.cast(p, e, w, h)
  local K = NS.kit
  local f = CreateFrame("Frame", nil, p)
  f:SetAllPoints()
  K.dress(f, K.C.card, 0.92, K.C.edge, 4)
  NS.skin.lift(f, 4)
  local ic = f:CreateTexture(nil, "ARTWORK")
  ic:SetSize(h - 4, h - 4); ic:SetPoint("LEFT", f, "LEFT", 2, 0); ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local b = NS.makeBar(f)
  b:SetPoint("TOPLEFT", ic, "TOPRIGHT", 3, 0); b:SetPoint("BOTTOMRIGHT", -2, 2)
  local c = K.C.line
  b:Paint(c[1], c[2], c[3]); b:SetValue(0.6)
  ic:SetTexture("Interface\\Icons\\INV_Misc_Rune_01")
  local sp = NS.unitText(f, 11); sp:SetPoint("LEFT", b, "LEFT", 6, 0); sp:SetText(L["Hearthstone"])
  local tm = NS.unitText(f, 11); tm:SetPoint("RIGHT", b, "RIGHT", -6, 0); tm:SetJustifyH("RIGHT"); tm:SetText("4.0")
end
function MV.PV.tooltip(p, e, w, h)
  local K = NS.kit
  local d = MV.unitData("player", "player")
  local f = CreateFrame("Frame", nil, p)
  f:SetSize(w, 84)
  f:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
  K.dress(f, K.C.card, 0.94, K.C.edge, 8)
  NS.skin.lift(f, 8)
  local cls = NS.V(UnitClass, "player")
  local y = lines(f, {{d[1], 13, d[2], true}, {string.format(L["Level %s %s"], tostring(d[4] or 60), type(cls) == "string" and cls or ""), 11},
    {L["A sample tooltip"], 11, K.C.mute}}, 10, -10, w - 20)
  if NS.get("tooltips", "health") ~= false then
    local hb = NS.makeBar(f)
    hb:SetPoint("BOTTOMLEFT", 8, 8); hb:SetPoint("BOTTOMRIGHT", -8, 8); hb:SetHeight(6)
    hb:Paint(0.3, 0.8, 0.35); hb:SetValue(1)
  end
end
function MV.PV.quests(p, e, w, h)
  local K = NS.kit
  local f = CreateFrame("Frame", nil, p)
  f:SetAllPoints()
  if NS.get("questtracker", "card") ~= false then K.dress(f, K.C.card, 0.82, K.C.edge, 8) end
  local hd = NS.unitText(f, 14, true); hd:SetPoint("TOPLEFT", 12, -10); hd:SetText(L["Quests"])
  local gold, mute = {1, 0.82, 0}, K.C.mute
  lines(f, {{L["A sample quest"], 12, gold, true, 3}, {L["- Wolves slain: 4/10"], 11, mute, false, 8},
    {L["Another quest"], 12, gold, true, 3}, {L["- Linen gathered: 2/6"], 11, mute, false, 3}, {L["- Talk to the innkeeper"], 11, mute, false, 8},
    {L["A third quest"], 12, gold, true, 3}, {L["- Explore the old mine"], 11, mute, false, 8}}, 16, -34, w - 28)
end
-- (1.12.1) your own bags' pictures in order (what the window shows), or a short sample with empty slots after it
function MV.bagIcons()
  local out = {}
  local CC = rawget(_G, "C_Container")
  if not (CC and CC.GetContainerNumSlots and CC.GetContainerItemInfo) then return out end
  for bag = 0, 4 do
    local n = NS.V(CC.GetContainerNumSlots, bag)
    for slot = 1, (type(n) == "number" and n or 0) do
      local info = NS.V(CC.GetContainerItemInfo, bag, slot)
      local tex = type(info) == "table" and info.iconFileID or nil
      if tex ~= nil and not NS.issecret(tex) then table.insert(out, tex) end
    end
  end
  return out
end
function MV.PV.bags(p, e, w, h)
  local K = NS.kit
  local f = CreateFrame("Frame", nil, p)
  f:SetAllPoints()
  K.dress(f, K.C.card, 0.94, K.C.edge, 8)
  NS.skin.lift(f, 8)
  local s, gap, pad = 37, 4, 10
  local cols = math.max(1, math.floor((w - 2 * pad + gap) / (s + gap)))
  local rows = math.max(1, math.floor((h - 2 * pad - 52 + gap) / (s + gap)))
  local free, total = 0, 0
  if NS.bags and NS.bags.freeSlots then free, total = NS.bags.freeSlots() end
  local icons = MV.bagIcons()
  local used = #icons
  if used == 0 then for i = 1, 12 do icons[i] = MV.icon(i + 5) end; used = 12 end
  local n = cols * rows
  if total > 0 and total < n then n = total end
  local hd = NS.unitText(f, 12, true); hd:SetPoint("TOPLEFT", pad, -pad); hd:SetText(L["Bags"])
  for i = 1, n do
    local x, y = pad + ((i - 1) % cols) * (s + gap), -pad - 22 - math.floor((i - 1) / cols) * (s + gap)
    MV.pvButton(f, x, y, s, icons[i])
  end
  local t = NS.unitText(f, 11); t:SetPoint("BOTTOMLEFT", pad, 10)
  t:SetText(string.format(L["%d of %d free"], total > 0 and free or (n - used), total > 0 and total or n))
end

-- the preview of one box: drawn again when its size or the settings it shows change
function MV.preview(e)
  local b, kind = e.box, MV.kindOf(e)
  local build = kind and MV.PV[kind]
  if not (b and build) then return false end
  local f = e.frame
  local s = f.GetScale and f:GetScale() or 1
  if s <= 0 then s = 1 end
  local w, h = f:GetWidth() or 100, f:GetHeight() or 30
  local sig = table.concat({math.floor(w), math.floor(h), s, tostring(NS.get("look", "bars")), tostring(NS.get("unitframes", "power")),
    tostring(NS.get("unitframes", "healthText")), tostring(NS.get("unitframes", "level")), tostring(NS.get("party", "power")),
    tostring(NS.get("party", "healthText")), tostring(NS.get("party", "player")), tostring(NS.get("party", "grow")),
    tostring(NS.get("raid", "grow")), tostring(NS.get("actionbars", "keybinds")), tostring(NS.get("questtracker", "card")),
    tostring(MV.group), tostring(NS.get("unitframes", "style")), tostring(NS.get("unitframes", "portrait")), tostring(NS.get("party", "style"))}, ":")
  local AB = NS.bars
  if kind == "bar" and AB and AB.byId and AB.byId[e.id] then sig = sig .. ":" .. table.concat({AB.shape(AB.byId[e.id])}, "x") end
  if b.pv and b.pvSig == sig then return true end
  if b.pv then b.pv:Hide() end
  local p = CreateFrame("Frame", nil, b)
  p:SetScale(s)
  p:SetSize(w, h)
  p:SetPoint("CENTER", b, "CENTER", 0, 0)
  p:SetFrameLevel((b:GetFrameLevel() or 1) + 1)
  p:EnableMouse(false)
  local ok, err = pcall(build, p, e, w, h)
  if not ok then NS.lastError = "preview " .. e.id .. ": " .. tostring(err) end
  b.pv, b.pvSig = p, sig
  return true
end

-- the name tag: above the box, or under it when the box touches the top of the screen
function MV.syncTag(b)
  local tag = b.tag
  if not tag then return end
  tag:SetWidth(math.max(60, (b.t.GetStringWidth and b.t:GetStringWidth() or 0) + 14))
  tag:ClearAllPoints()
  local top = (b.cy or 0) + (b:GetHeight() or 0) / 2
  local sh = (UIParent:GetHeight() or 768) / 2
  if top > sh - 26 then tag:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -3)
  else tag:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 3) end
  tag:SetShown((b.hover or MV.selected == b.e) and true or false)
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
  -- (1.47.0) a frame's card holds that frame's own settings only: its scale, an action bar's shape, its pin. The
  -- settings its whole part shares are one click away (All settings)
  y = MV.scaleControl(body, K, e, y)
  local bar = e.mod == "actionbars" and NS.bars and NS.bars.byId and NS.bars.byId[e.id]
  if bar then
    for _, d in ipairs(NS.SETTINGS) do
      if d.mod == "actionbars" and d.kind == "shapes" then table.insert(defs, setmetatable({pick = e.id}, {__index = d})) end
    end
  end
  -- (1.60) settings that belong to this frame (frames = {[id] = true}): the buffs' and debuffs' icon size, rows...
  for _, d in ipairs(NS.SETTINGS) do
    if type(d.frames) == "table" and d.frames[e.id] then table.insert(defs, d) end
  end
  y = NS.options and NS.options.controls(body, K, defs, 14, y, 272) or y
  y = MV.pinControls(body, K, e, y)
  local rp = K.button(body, L["Reset position"], 130, 24); rp:SetPoint("TOPLEFT", 14, y - 6)
  rp:SetScript("OnClick", function() MV.reset(e.id) end)
  local page = MV.PAGE[e.mod]
  if page and NS.ui and NS.ui.open then
    local al = K.button(body, L["All settings"], 130, 24); al:SetPoint("LEFT", rp, "RIGHT", 8, 0)
    al:SetScript("OnClick", function() NS.ui.open(page) end)
    card.all = al
  end
  card:SetHeight(-y + 44)
  card:ClearAllPoints()
  local b = e.box
  local bx = b and MV.centreOf(b) or 0
  if bx > 0 then card:SetPoint("TOPRIGHT", b, "TOPLEFT", -10, 0) else card:SetPoint("TOPLEFT", b, "TOPRIGHT", 10, 0) end
  card:Show()
  return card
end

-- (1.47.0) the settings page of each part, for All settings on a frame's card
MV.PAGE = {unitframes = "unitframes", party = "party", raid = "party", actionbars = "actionbars", minimap = "minimap",
  infobar = "minimap", tooltips = "tooltips", chat = "tooltips", nameplates = "nameplates", questtracker = "skins",
  skins = "skins", bags = "bags", meter = "meter", reminders = "reminders", auras = "reminders"}
-- (1.47.0) a frame's own scale: a slider from 50% to 200%, on top of Quick > Scale. It applies when you let go (or after
-- a short pause), so the frame doesn't jump under the mouse; the box follows.
function MV.scaleSet(id, v)
  local all = NS.LK.copy(NS.get("mover", "frames") or {})
  v = math.max(NS.SCALE_LO, math.min(NS.SCALE_HI, v))
  if math.abs(v - 1) < 0.001 then all[id] = nil else all[id] = v end
  NS.set("mover", "frames", next(all) and all or nil)
end
function MV.scaleControl(body, K, e, y)
  local lab = K.label(body, L["Scale"]); lab:SetPoint("TOPLEFT", 14, y - 4)
  local wait, sl
  local function apply() if wait then local v = wait; wait = nil; MV.scaleSet(e.id, v / 100) end end
  sl = K.slider(body, 182, 50, 200, 5, function() return math.floor(NS.ownScale(e.id) * 100 + 0.5) end, function(v)
    local first = wait == nil
    wait = v
    if first then NS.LK.later(0.3, function() if not sl.held then apply() end end) end
  end, function(v) return v .. "%" end)
  sl:SetPoint("TOPLEFT", 90, y - 2)
  sl.held = false
  local inner = sl.slider
  if inner and inner.HookScript then
    inner:HookScript("OnMouseDown", function() sl.held = true end)
    inner:HookScript("OnMouseUp", function() sl.held = false; apply(); sl:Sync() end)
  end
  local O_tip = NS.options and NS.options.tipOn
  if O_tip then O_tip(sl, L["Scale"], L["This frame's own size, on top of Quick > Scale. 100% is as the layout has it."]) end
  MV.card.scale = sl
  return y - 32
end
-- (1.34) the pin controls on a frame's card: Pin to (another frame or None), Side, Match width or height, and the gap
function MV.pinControls(body, K, e, y)
  local C = K.C
  local id = e.id
  local p = NS.profile().pos[id]
  local pinned = type(p) == "table" and MV.pinOf(id, p) ~= nil
  local lab = K.label(body, L["Pin to"]); lab:SetPoint("TOPLEFT", 14, y - 4)
  local opts = {{"", L["None"]}}
  local others = {}
  for _, o in ipairs(MV.list) do
    if o.id ~= id and not MV.loops(id, o.id) and (not o.opts.shown or o.opts.shown()) then table.insert(others, o) end
  end
  table.sort(others, function(a, b) return tostring(a.label) < tostring(b.label) end)
  for _, o in ipairs(others) do table.insert(opts, {o.id, o.label}) end
  local function cur() local q = NS.profile().pos[id]; return type(q) == "table" and q.to or "" end
  local function side() local q = NS.profile().pos[id]; return type(q) == "table" and q.side or "RIGHT" end
  local dd = K.dropdown(body, 180, opts, cur, function(v) MV.pin(id, v, side()); MV.select(e) end)
  dd:SetPoint("TOPLEFT", 90, y)
  y = y - 30
  if pinned then
    local sl = K.label(body, L["Side"]); sl:SetPoint("TOPLEFT", 14, y - 4)
    local seg = K.seg(body, {{"LEFT", L["Left"]}, {"RIGHT", L["Right"]}, {"TOP", L["Above"]}, {"BOTTOM", L["Below"]}}, side,
      function(v) MV.pin(id, cur(), v); MV.select(e) end, 42)
    seg:SetPoint("TOPLEFT", 90, y)
    y = y - 30
    if e.opts.resize then
      local ml = K.label(body, L["Match"]); ml:SetPoint("TOPLEFT", 14, y - 4)
      local mw = K.button(body, L["Width"], 84, 22); mw:SetPoint("TOPLEFT", 90, y)
      mw:SetScript("OnClick", function() MV.match(id, "w") end)
      local mh = K.button(body, L["Height"], 84, 22); mh:SetPoint("LEFT", mw, "RIGHT", 6, 0)
      mh:SetScript("OnClick", function() MV.match(id, "h") end)
      y = y - 30
    end
    local nt = K.text(body, 11, C.mute); nt:SetPoint("TOPLEFT", 14, y - 2); nt:SetWidth(272); nt:SetJustifyH("LEFT")
    local function nudge()
      local q = NS.profile().pos[id] or {}
      nt:SetText(string.format(L["Nudge: X %d, Y %d. Arrow keys move 1, Shift 10."], math.floor((q[3] or 0) + 0.5), math.floor((q[4] or 0) + 0.5)))
    end
    nudge()
    MV.card.nudge = nudge
    y = y - 22
  else MV.card.nudge = nil end
  return y
end
