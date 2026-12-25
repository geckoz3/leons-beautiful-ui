-- Leon's Beautiful UI: unit frames: player, target and target of target (1.0.0), focus and pet (1.1), with power bars,
-- your cast bar, and thin cast bars under the target and the focus. Party frames (Party.lua) are built from the same
-- pieces (UF.button, UF.layout, UF.update, and the aura row UF.auras from 1.2). Show (1.2) fades the player and pet.
-- The frames are the game's secure unit buttons (click to target, right-click for the unit's menu), so they work in
-- combat; anything that changes their size, place or visibility waits for the end of combat (LeonKit's combat queue).
-- Hidden values: in combat the game can hide health and power from addons. They go straight into the bars and
-- through the game's own number formatting, never into our maths (NS.raw, never NS.V, for those).
local _, NS = ...
NS = NS or {}
local L = NS.L
local UF = {frames = {}, pulsing = {}}
NS.uf = UF
UF.SIZE = {S = {180, 38}, M = {220, 46}, L = {260, 54}}
UF.TOT = {120, 26}
UF.FOCUS = {180, 38}
UF.PET = {140, 28}
UF.CAST = {240, 22}
UF.HEAD = 15 -- (1.13) the header line over the bars: level, name, class or kind
UF.SLATE = {0.21, 0.26, 0.31} -- Dark style's health fill
UF.LOST = {0.29, 0.11, 0.13} -- Dark style's lost health
UF.GAME = {"PlayerFrame", "TargetFrame"}
-- the game's frames for the frames you can turn off on their own: given back while ours is off
UF.GAME_OWN = {focus = "FocusFrame", pet = "PetFrame"}
UF.GAME_CAST = {"PlayerCastingBarFrame", "CastingBarFrame"}
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ---------------------------------------------------------------- shared pieces (party and raid frames reuse them)
function NS.font()
  if NS.get("look", "font") == "game" then return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" end
  return NS.kit.FONT
end
function NS.unitText(parent, size, bold)
  local K = NS.kit
  local t = K.text(parent, size, K.C.text, bold and NS.get("look", "font") ~= "game" and K.BOLD or NS.font())
  if t.SetShadowOffset then t:SetShadowOffset(1, -1); t:SetShadowColor(0, 0, 0, 1) end
  -- (1.12.1) a thin dark outline, so white names stay readable on pale class colours (Priest, Paladin, Rogue)
  local file, sz = nil, nil
  if t.GetFont then file, sz = t:GetFont() end
  if type(file) == "string" and t.SetFont then t:SetFont(file, sz or size, "OUTLINE") end
  return t
end
-- a status bar on the slate, with a soft shine from top to bottom (Look > Bars: Smooth) or flat
function NS.makeBar(parent)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(WHITE)
  b:SetMinMaxValues(0, 1)
  b:SetValue(1)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0, 0, 0, 0.35)
  local style, SK = NS.get("look", "bars"), NS.skin
  local deep = (SK.depth or 0) >= 2
  if style ~= "flat" and (SK.depth or 0) <= 0 then
    -- Depth: Flat keeps the 1.x shine
    b.shine = SK.grad(SK.wash(b, "OVERLAY"), "VERTICAL", {1, 1, 1, 0}, {1, 1, 1, 0.16})
    b.shine:SetAllPoints()
  elseif style ~= "flat" then
    -- (1.21) D3: lighter at the top, darker at the bottom. Gloss: a glassy top half with a hard line at the middle.
    local top = SK.wash(b, "OVERLAY", 1)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetPoint("BOTTOM", b, "CENTER")
    if style == "gloss" then top:SetColorTexture(1, 1, 1, deep and 0.2 or 0.15)
    else SK.grad(top, "VERTICAL", {1, 1, 1, 0}, {1, 1, 1, deep and 0.18 or 0.13}) end
    local low = SK.wash(b, "OVERLAY", 1)
    low:SetPoint("BOTTOMLEFT"); low:SetPoint("BOTTOMRIGHT"); low:SetPoint("TOP", b, "CENTER")
    SK.grad(low, "VERTICAL", {0, 0, 0, deep and 0.3 or 0.2}, {0, 0, 0, 0})
    b.shine, b.shade = top, low
    -- (1.21) D7: the colour deepens from right to left across the filled part, so a full bar reads as a gradient
    local st = b.GetStatusBarTexture and b:GetStatusBarTexture()
    if type(st) == "table" and st.GetObjectType then
      local dp = SK.wash(b, "ARTWORK", 2)
      if pcall(function() dp:SetPoint("TOPLEFT", st, "TOPLEFT"); dp:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT") end) then
        SK.grad(dp, "HORIZONTAL", {0, 0, 0, deep and 0.34 or 0.24}, {0, 0, 0, 0})
        b.deepen = dp
      else dp:Hide() end
    end
  end
  -- (1.13) a fine dark edge inside the bar, so the colour sits in the slate rather than on it
  b.inner = NS.skin.lines(b, "OVERLAY", {0, 0, 0}, 0.45)
  function b:Paint(r, g, bl) self:SetStatusBarColor(r, g, bl, 1); self.bg:SetColorTexture(r * 0.25, g * 0.25, bl * 0.25, 0.7) end
  -- (1.35) My own colours: the fill runs from one swatch to the other, left to right
  function b:PaintGrad(c)
    self:Paint(c[1], c[2], c[3])
    local st = self.GetStatusBarTexture and self:GetStatusBarTexture()
    if type(st) == "table" and st.SetGradient then NS.skin.grad(st, "HORIZONTAL", {c[1], c[2], c[3], 1}, {c[4], c[5], c[6], 1}) end
  end
  -- (1.13) the Class style's colour: softened 15% toward the slate, so a full raid of pale classes isn't glaring
  function b:PaintSoft(r, g, bl)
    local c = NS.kit.C.card
    self:Paint(r * 0.85 + c[1] * 0.15, g * 0.85 + c[2] * 0.15, bl * 0.85 + c[3] * 0.15)
  end
  -- (1.13) the Dark style: a slate fill over deep red, so what shows red is what's missing
  function b:PaintDark()
    self:SetStatusBarColor(UF.SLATE[1], UF.SLATE[2], UF.SLATE[3], 1)
    self.bg:SetColorTexture(UF.LOST[1], UF.LOST[2], UF.LOST[3], 1)
  end
  return b
end

-- ---------------------------------------------------------------- colours
local function classColour(unit)
  local _, token = NS.V(UnitClass, unit)
  local t = token and (rawget(_G, "CUSTOM_CLASS_COLORS") or rawget(_G, "RAID_CLASS_COLORS") or {})[token]
  if t then return t.r, t.g, t.b end
  return nil
end
-- (1.35) My own colours: two ends for health, mana and the cast bar, picked in the game's colour picker
UF.SWATCH = {health = {0.36, 0.85, 0.45, 0.13, 0.5, 0.25}, mana = {0.35, 0.6, 1, 0.15, 0.3, 0.75}, cast = {1, 0.78, 0.35, 0.85, 0.45, 0.15}}
UF.SWATCH_KEYS = {"health", "mana", "cast"}
function UF.own() return NS.get("unitframes", "color") == "own" end
function UF.swatch(which)
  local t = NS.get("unitframes", "swatches")
  local c = type(t) == "table" and t[which]
  if type(c) == "table" and #c == 6 then return c end
  return UF.SWATCH[which]
end
function UF.colour(unit)
  if NS.get("unitframes", "color") == "theme" then local c = NS.kit.C.line; return c[1], c[2], c[3] end
  if UF.own() then local c = UF.swatch("health"); return c[1], c[2], c[3] end
  if NS.V(UnitIsPlayer, unit) then
    local r, g, b = classColour(unit)
    if r then return r, g, b end
  end
  if NS.V(UnitIsTapDenied, unit) then return 0.55, 0.55, 0.55 end
  local re = NS.V(UnitReaction, unit, "player")
  local fc = re and rawget(_G, "FACTION_BAR_COLORS") and FACTION_BAR_COLORS[re]
  if fc then return fc.r, fc.g, fc.b end
  if re then
    if re <= 3 then return 0.85, 0.25, 0.25 elseif re == 4 then return 0.9, 0.8, 0.3 end
    return 0.3, 0.8, 0.35
  end
  return 0.3, 0.8, 0.35
end
function UF.powerColour(unit)
  local _, token = NS.V(UnitPowerType, unit)
  local pc = rawget(_G, "PowerBarColor")
  local c = pc and token and pc[token]
  if c then return c.r, c.g, c.b end
  return 0.25, 0.5, 0.95
end

-- ---------------------------------------------------------------- numbers
local function short(n)
  if type(n) ~= "number" then return "" end
  local f = rawget(_G, "AbbreviateLargeNumbers") or rawget(_G, "AbbreviateNumbers")
  if f then local ok, s = pcall(f, n); if ok then return s end end
  if n >= 1e6 then return string.format("%.1fm", n / 1e6) elseif n >= 1e4 then return string.format("%.0fk", n / 1e3) end
  return tostring(math.floor(n + 0.5))
end
-- (1.30) the power numbers: value, percent or both; hidden ones only through the game's formatting
UF.PTEXT_H = 11
function UF.powerText(f)
  local fs, mode = f.ptext, f.pmode()
  if not (fs and fs:IsShown()) or mode == "none" then return end
  local cur, max = NS.raw(UnitPower, f.unit), NS.raw(UnitPowerMax, f.unit)
  if cur == nil or max == nil then fs:SetText(""); return end
  if NS.issecret(cur) or NS.issecret(max) then
    local ok = pcall(function()
      local ab = rawget(_G, "AbbreviateLargeNumbers") or rawget(_G, "AbbreviateNumbers")
      if mode ~= "percent" and ab then fs:SetFormattedText("%s", ab(cur)) else fs:SetText("") end
    end)
    if not ok then fs:SetText("") end
    return
  end
  if max <= 0 then fs:SetText(""); return end
  local pct = math.floor(cur / max * 100 + 0.5)
  if mode == "percent" then fs:SetText(pct .. "%")
  elseif mode == "value" then fs:SetText(short(cur))
  else fs:SetText(short(cur) .. " · " .. pct .. "%") end
end
-- (1.37.1) a name cut to n letters (UTF-8 safe), for frames too narrow for a long one
function UF.cut(name, n)
  if type(name) ~= "string" or not n then return name end
  local out, count = {}, 0
  for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    count = count + 1
    if count > n then break end
    out[count] = ch
  end
  return table.concat(out)
end
-- the health text for a unit: plain numbers in our own maths; hidden ones only through the game's formatting
function UF.healthText(fs, unit, mode)
  if mode == "none" then fs:SetText(""); return end
  if NS.V(UnitIsDeadOrGhost, unit) then fs:SetText(NS.V(UnitIsGhost, unit) and L["Ghost"] or L["Dead"]); return end
  if NS.V(UnitIsConnected, unit) == false then fs:SetText(L["Offline"]); return end
  local cur, max = NS.raw(UnitHealth, unit), NS.raw(UnitHealthMax, unit)
  if cur == nil or max == nil then fs:SetText(""); return end
  if NS.issecret(cur) or NS.issecret(max) then
    -- the game formats it; we never look at it
    local ok = pcall(function()
      local ab = rawget(_G, "AbbreviateLargeNumbers") or rawget(_G, "AbbreviateNumbers")
      local pf = rawget(_G, "UnitHealthPercent")
      local curve = rawget(_G, "CurveConstants") and CurveConstants.ScaleTo100
      if mode == "percent" or mode == "missing" then
        if pf and curve then fs:SetFormattedText("%.0f%%", pf(unit, true, curve)) else fs:SetText("") end
      elseif mode == "value" or not (pf and curve) then
        fs:SetFormattedText("%s", ab and ab(cur) or cur)
      else fs:SetFormattedText("%s  |cffaaaaaa%.0f%%|r", ab and ab(cur) or cur, pf(unit, true, curve)) end
    end)
    if not ok then fs:SetText("") end
    UF.sawHidden = (UF.sawHidden or 0) + 1
    return
  end
  local pct = max > 0 and math.floor(cur / max * 100 + 0.5) or 0
  if mode == "value" then fs:SetText(short(cur))
  elseif mode == "percent" then fs:SetText(pct .. "%")
  elseif mode == "missing" then fs:SetText(cur < max and ("-" .. short(max - cur)) or "")
  else fs:SetText(short(cur) .. "  |cffaaaaaa" .. pct .. "%|r") end
end

-- ---------------------------------------------------------------- one frame
-- UF.button builds a secure unit button with its bars and text; what it reads (its size, whether it has a power bar,
-- its health text) comes from the frame's own functions, so party frames can follow their own settings.
-- ---------------------------------------------------------------- (1.32) heals on the way and shields
-- A status bar as wide as the health bar, starting where the health (or the heal before it) ends, with the same
-- maximum: its fill is the amount at the bar's own scale. The amounts go straight into the widget, so a value the
-- game hides in a fight still draws. The health bar clips what runs past its end.
UF.HEAL = {0.35, 0.9, 0.55}
function UF.predictBar(health, after, c, a)
  local b = CreateFrame("StatusBar", nil, health)
  b:SetStatusBarTexture(WHITE)
  b:SetStatusBarColor(c[1], c[2], c[3], a)
  b:SetMinMaxValues(0, 1); b:SetValue(0)
  b:SetFrameLevel((health:GetFrameLevel() or 1) + 1)
  pcall(function()
    b:SetPoint("TOPLEFT", after, "TOPRIGHT", 0, 0); b:SetPoint("BOTTOMLEFT", after, "BOTTOMRIGHT", 0, 0)
  end)
  if health.SetClipsChildren then pcall(health.SetClipsChildren, health, true) end
  return b
end
function UF.predict(f)
  if not f.heal then return end
  local on = NS.get("unitframes", "heals")
  local max = NS.raw(UnitHealthMax, f.unit)
  local w = f.health.GetWidth and f.health:GetWidth()
  local inc = on and NS.raw(rawget(_G, "UnitGetIncomingHeals"), f.unit) or nil
  local abs = on and NS.raw(rawget(_G, "UnitGetTotalAbsorbs"), f.unit) or nil
  for _, p in ipairs({{f.heal, inc}, {f.shield, abs}}) do
    local b, v = p[1], p[2]
    if type(w) == "number" and w > 0 then b:SetWidth(w) end
    if max ~= nil then pcall(b.SetMinMaxValues, b, 0, max) end
    if not pcall(b.SetValue, b, v or 0) then b:SetValue(0) end
    b:SetShown(on and true or false)
  end
end
-- Party and raid buttons share the same ready check. Use a texture so the
-- centre stays clickable for targeting and healing, even during combat.
local readyFrames, check, finished = {}, nil, false
local readyArt = {
  ready = "Interface\\RaidFrame\\ReadyCheck-Ready",
  notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
  waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
function UF.readyIcon(f)
  local layer = CreateFrame("Frame", nil, f.over)
  layer:SetAllPoints(f)
  layer:SetFrameLevel(f.over:GetFrameLevel() + 5)
  layer:EnableMouse(false)
  local icon = layer:CreateTexture(nil, "OVERLAY", nil, 7)
  icon:SetPoint("CENTER", f, "CENTER", 0, 0)
  icon:Hide()
  f.readyIcon = icon
  readyFrames[#readyFrames+1] = f
end

local function clearReady()
  check, finished = nil, false
  for _, f in ipairs(readyFrames) do f.readyIcon:Hide() end
end
local function refreshReady()
  if not check or finished then return end
  for _, f in ipairs(readyFrames) do
    local icon = f.readyIcon
    if NS.V(UnitExists, f.unit) then
      local state = NS.V(GetReadyCheckStatus, f.unit)
      icon:SetTexture(readyArt[state] or readyArt.waiting)
      icon:Show()
    else icon:Hide() end
  end
end
NS.on("READY_CHECK", function()
  check, finished = {}, false
  refreshReady()
end)
NS.on("READY_CHECK_CONFIRM", refreshReady)
NS.on("GROUP_ROSTER_UPDATE", function()
  if finished then clearReady() else refreshReady() end
end)
NS.on("READY_CHECK_FINISHED", function()
  if not check or finished then return end
  -- Some clients clear the answers immediately. Hold the last icons briefly.
  local current = check
  finished = true
  NS.later(4, function() if check == current then clearReady() end end)
end)
NS.on("PLAYER_ENTERING_WORLD", function()
  clearReady()
  if (NS.V(GetReadyCheckTimeLeft) or 0) > 0 then check = {}; refreshReady() end
end)

function UF.button(unit, id, parent)
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Button", "BeautifulUI_" .. id, parent or UIParent, "SecureUnitButtonTemplate")
  f.unit, f.id = unit, id
  f.big, f.lead, f.afterLayout, f.nameMax = true, false, false, false
  f.auraRow, f.auraOpts, f.auraIcons, f.auraCount = false, false, false, 0
  f.dims = function() local s = UF.SIZE.M; return s[1], s[2] end
  f.showPower = function() return NS.get("unitframes", "power") end
  f.showLevel = function() return NS.get("unitframes", "level") end
  f.hmode = function() return NS.get("unitframes", "healthText") end
  f:SetFrameStrata("LOW")
  f:SetAttribute("unit", unit)
  f:SetAttribute("*type1", "target")
  f:SetAttribute("*type2", "togglemenu")
  f:RegisterForClicks("AnyUp")
  K.dress(f, C.card, 0.92, C.edge, 8)
  NS.skin.lift(f, 8, true)
  -- (1.21) D8: the alert glow round the frame, and the target's slow pulse in a fight
  f.glow = NS.skin.glow(f, 12, 4)
  f.pulses = false
  f.health = NS.makeBar(f)
  -- (1.32) heals on the way and shields, drawn on the health bar right after its fill
  f.heal = UF.predictBar(f.health, f.health:GetStatusBarTexture(), UF.HEAL, 0.5)
  f.shield = UF.predictBar(f.health, f.heal:GetStatusBarTexture(), {1, 1, 1}, 0.4)
  f.power = NS.makeBar(f)
  f.over = CreateFrame("Frame", nil, f)
  f.over:SetAllPoints()
  f.over:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
  f.name = NS.unitText(f.over, 12, true)
  f.htext = NS.unitText(f.over, 11)
  -- (1.30) the power numbers, on a power bar tall enough to hold them (player, target and focus)
  f.ptext = NS.unitText(f.over, 9); f.ptext:SetJustifyH("RIGHT"); f.ptext:Hide()
  f.pmode = function() return f.big and NS.get("unitframes", "powerText") or "none" end
  f.htext:SetJustifyH("RIGHT")
  f.level = NS.unitText(f.over, 10)
  f.level:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
  -- (1.13) the header's class or kind (right), Dark style's class strip, the portrait (built on first use)
  f.info = NS.unitText(f.over, 10)
  f.info:SetTextColor(C.mute[1], C.mute[2], C.mute[3]); f.info:SetJustifyH("RIGHT"); f.info:Hide()
  f.strip = f.over:CreateTexture(nil, "ARTWORK")
  f.strip:SetColorTexture(1, 1, 1, 1); f.strip:SetWidth(3); f.strip:Hide()
  f.port, f.portKind, f.side = false, false, "left"
  f.header = function() return false end
  -- (1.15) the role tag (party and raid) and the alert edge
  f.role = NS.unitText(f.over, 9, true); f.role:Hide()
  f.roles, f.alerts, f.alertKind, f.happy = false, true, false, false
  f.portrait = function() return "off" end
  f.style = function() return NS.get("unitframes", "style") end
  f:SetScript("OnHide", function(self) UF.closeInspect(self) end)
  f:SetScript("OnEnter", function(self)
    UF.inspect(self)
    if not GameTooltip then return end
    if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT") end
    if GameTooltip.SetUnit then GameTooltip:SetUnit(self.unit) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function(self) UF.closeInspect(self); if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnEvent", function(self, e, u, info) UF.onEvent(self, e, u, info) end)
  for _, e in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
      "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_THREAT_SITUATION_UPDATE",
      "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED"}) do
    if f.RegisterUnitEvent then pcall(f.RegisterUnitEvent, f, e, unit) else pcall(f.RegisterEvent, f, e) end
  end
  f:SetScript("OnShow", function(self) UF.update(self) end)
  return f
end
-- one of the unit frames you place on their own: o = {sizeKey (its size setting), dims (a fixed size), small (no
-- health text or level), noPower, shown (its on/off setting, for its box in move-frames mode)}
function UF.make(unit, id, label, o)
  o = o or {}
  local f = UF.button(unit, id, UIParent)
  f.big = not o.small
  f.sized = false
  local fixed = o.dims
  f.header = function() return f.big end
  if o.portrait then f.portrait = function() return NS.get("unitframes", "portrait") end end
  f.side = o.side or "left"
  f.dims = function()
    local s = fixed or UF.SIZE[NS.get("unitframes", o.sizeKey)] or UF.SIZE.M
    local w, h = s[1], s[2] + (f.header() and UF.HEAD or 0)
    -- (1.34) Match in move-frames mode: the width or height of the frame it's pinned to
    local mw, mh = NS.mover.sizeOf(id)
    return mw or w, mh or h
  end
  if o.noPower then f.showPower = function() return false end end
  if o.small then f.hmode = function() return NS.get("unitframes", "healthText") == "none" and "none" or "percent" end end
  NS.scaleFrame(f)
  if unit == "player" or unit == "target" or unit == "focus" then
    f.auraIDs = {buffs = {}, debuffs = {}}
    UF.auras(f, {max = 0, grid = true})
    f.auraRow.pool = f.auraIcons
    UF.prepareCombatRow(f)
  end
  UF.frames[id] = f
  UF.layout(f)
  if unit ~= "player" and RegisterUnitWatch then RegisterUnitWatch(f) end
  NS.mover.add(f, id, L[label], "unitframes", {shown = o.shown, resize = function() if f.sized then UF.layout(f) end end})
  f.sized = true
  return f
end
-- size and the bars' places for the size and settings in use (waits for the end of combat)
function UF.layout(f)
  NS.LK.safe("uf layout " .. f.id, function()
    local w, h = f.dims()
    f:SetSize(w, h)
    local native = rawget(f, "combatAuras")
    if native then pcall(native.SetFlowLayoutMaximumLineSize, native, w) end
    if rawget(f, "readyIcon") then
      local size = math.min(32, math.floor(math.min(w, h) * .72))
      f.readyIcon:SetSize(size, size)
    end
    local head = f.header()
    local pw = f.showPower() and math.max(f.big and 5 or 4, math.floor((h - (head and UF.HEAD or 0)) * 0.12)) or 0
    if pw > 0 and f.pmode() ~= "none" then pw = math.max(pw, UF.PTEXT_H) end
    -- (1.13) the portrait: a square the frame's inner height, left of the bars (right for the target)
    local pk = f.portrait()
    local ps = (pk ~= "off") and (h - 6) or 0
    local x0, x1 = 3, -3
    if ps > 0 then
      UF.portraitFrame(f, ps)
      if f.side == "right" then x1 = -(3 + ps + 4) else x0 = 3 + ps + 4 end
    elseif f.port then f.port:Hide(); if f.port.model then f.port.model:Hide() end end
    f.portGuid = false
    local top = head and -(3 + UF.HEAD) or -3
    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", x0, top); f.health:SetPoint("TOPRIGHT", x1, top)
    f.health:SetHeight(h + top - 3 - (pw > 0 and pw + 2 or 0))
    f.power:ClearAllPoints()
    f.power:SetPoint("BOTTOMLEFT", x0, 3); f.power:SetPoint("BOTTOMRIGHT", x1, 3)
    f.power:SetHeight(math.max(1, pw))
    f.power:SetShown(pw > 0)
    local big = f.big
    local bw = w + x1 - x0
    local font = NS.get("look", "font") == "game" and NS.font() or NS.kit.BOLD
    f.name:ClearAllPoints(); f.level:ClearAllPoints(); f.info:ClearAllPoints()
    if head then
      -- level, name, then the class or kind at the right, on a line over the bars
      local lvOn = f.showLevel() and true or false
      f.level:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", 1, 2)
      if lvOn then f.name:SetPoint("LEFT", f.level, "RIGHT", 5, 0) else f.name:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", 1, 2) end
      f.name:SetWidth(bw * 0.62)
      f.name:SetFont(font, 12, "OUTLINE")
      f.info:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -1, 2); f.info:SetWidth(bw * 0.36)
      f.info:Show()
      f.level:SetShown(lvOn)
    else
      f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
      f.name:SetWidth(big and (bw * 0.55) or (bw * 0.6))
      f.name:SetFont(font, big and 12 or 10, "OUTLINE")
      f.info:Hide()
      f.level:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 4, 2)
      f.level:SetShown(big and f.showLevel() and true or false)
    end
    f.htext:ClearAllPoints(); f.htext:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
    -- (1.24) with the name on the header line, the health text has the whole bar (it was cut off at "5,721 10...")
    f.htext:SetWidth(head and (bw - 12) or (big and (bw * 0.45) or (bw * 0.36)))
    -- (1.40.1) small frames (target of target, pet) show the health percent too
    f.htext:SetShown(true)
    if not big then f.htext:SetFont(NS.font(), 10, "OUTLINE") end
    if f.name.SetWordWrap then f.name:SetWordWrap(false) end
    f.ptext:ClearAllPoints(); f.ptext:SetPoint("RIGHT", f.power, "RIGHT", -4, 0); f.ptext:SetWidth(bw - 8)
    f.ptext:SetShown(pw > 0 and f.pmode() ~= "none")
    f.strip:ClearAllPoints(); f.strip:SetPoint("TOPLEFT", f.health, "TOPLEFT", 0, 0); f.strip:SetPoint("BOTTOMLEFT", f.health, "BOTTOMLEFT", 0, 0)
    f.role:ClearAllPoints(); f.role:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", -3, -2)
    if f.afterLayout then f.afterLayout(f) end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
  UF.update(f)
end
-- (1.13) the portrait's frame: slate behind, the 3D face (a PlayerModel) or the game's flat portrait
function UF.portraitFrame(f, ps)
  local K = NS.kit
  if not f.port then
    local p = CreateFrame("Frame", nil, f)
    K.dress(p, K.C.deep, 1, K.C.edge, 8)
    p.tex = p:CreateTexture(nil, "ARTWORK")
    p.tex:SetPoint("TOPLEFT", 2, -2); p.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    p.tex:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, p)
    if ok and m then m:SetPoint("TOPLEFT", 2, -2); m:SetPoint("BOTTOMRIGHT", -2, 2); p.model = m else p.model = false end
    -- (1.21) D6: a soft glow in the unit's colour round the portrait, and a shade at the bottom of the face
    p.glow = NS.skin.depth > 0 and NS.skin.glow(p, 12, 3) or false
    if NS.skin.depth > 0 then
      local top = CreateFrame("Frame", nil, p)
      top:SetPoint("TOPLEFT", 2, -2); top:SetPoint("BOTTOMRIGHT", -2, 2)
      top:SetFrameLevel((p:GetFrameLevel() or 1) + 3)
      local sh = NS.skin.wash(top, "OVERLAY")
      sh:SetPoint("BOTTOMLEFT"); sh:SetPoint("BOTTOMRIGHT"); sh:SetPoint("TOP", top, "CENTER")
      NS.skin.grad(sh, "VERTICAL", {0, 0, 0, 0.45}, {0, 0, 0, 0})
      p.shadeTop = top
    end
    f.port = p
  end
  f.port:SetSize(ps, ps)
  f.port:ClearAllPoints()
  if f.side == "right" then f.port:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3) else f.port:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3) end
  f.port:Show()
end
-- (1.13) put the unit's face in the portrait: 3D when the model works, else the game's flat picture
function UF.portraitUpdate(f, r, g, b)
  local p = f.port
  if not (p and p:IsShown()) then return end
  local want = f.portrait()
  local m = p.model
  local three = want == "3d" and m and true or false
  if three then
    local ok = pcall(function()
      m:ClearModel()
      m:SetUnit(f.unit)
      if m.SetPortraitZoom then m:SetPortraitZoom(1) end
      if m.SetCamDistanceScale then m:SetCamDistanceScale(1) end
    end)
    if not ok then three = false end
  end
  if m then m:SetShown(three and f:GetAlpha() > 0) end
  p.tex:SetShown(not three)
  if not three then
    local sp = rawget(_G, "SetPortraitTexture")
    if sp then pcall(sp, p.tex, f.unit) end
  end
  f.portKind = three and "3d" or "2d"
  if p.edge and r then p.edge:SetColorTexture(r, g, b, 0.9) end
  if p.glow and r then NS.skin.glowOn(p.glow, {r, g, b}, NS.skin.depth >= 2 and 0.42 or 0.3) end
end
-- (1.13) the header's right side: the class for players, the kind (Elite, Rare, Boss, or the creature type) for others
function UF.infoOf(unit)
  if NS.V(UnitIsPlayer, unit) then
    local cls = NS.V(UnitClass, unit)
    return type(cls) == "string" and cls or ""
  end
  local c = NS.V(UnitClassification, unit)
  if c == "worldboss" then return L["Boss"] elseif c == "rareelite" then return L["Rare elite"]
  elseif c == "elite" then return L["Elite"] elseif c == "rare" then return L["Rare"] end
  local t = NS.V(UnitCreatureType, unit)
  return type(t) == "string" and t or ""
end
-- (1.13) the level's colour: how hard the unit is for you (the game's own colours), gold for yourself
function UF.levelColour(unit, lv)
  if unit == "player" then return 1, 0.83, 0.35 end
  local f = rawget(_G, "GetCreatureDifficultyColor") or rawget(_G, "GetQuestDifficultyColor")
  if f and type(lv) == "number" and lv > 0 then
    local ok, c = pcall(f, lv)
    if ok and type(c) == "table" and c.r then return c.r, c.g, c.b end
  end
  local m = NS.kit.C.mute
  return m[1], m[2], m[3]
end
function UF.update(f)
  local unit = f.unit
  if not NS.V(UnitExists, unit) then
    if f.auraRow then UF.auraUpdate(f) end
    if UF.pulsing[f] then UF.pulsing[f] = nil; f.alertKind = false; NS.skin.glowOn(f.glow, nil); UF.pulseTick() end
    return
  end
  local name = NS.V(UnitName, unit)
  if f.nameMax and name then name = UF.cut(name, f.nameMax()) end
  if name == nil then
    -- (1.40.1) a name the game hides in a fight: straight to the text, never looked at (it went blank before)
    local raw = NS.raw(UnitName, unit)
    if raw == nil or not pcall(f.name.SetText, f.name, raw) then f.name:SetText("") end
  else f.name:SetText(name) end
  local lv = NS.V(UnitLevel, unit)
  f.level:SetText(lv and (lv < 0 and "??" or tostring(lv)) or "")
  local r, g, b
  if NS.V(UnitIsConnected, unit) == false then r, g, b = 0.5, 0.5, 0.5 else r, g, b = UF.colour(unit) end
  local head = f.header()
  local dark = f.style() == "dark"
  if UF.own() and NS.V(UnitIsConnected, unit) ~= false then f.health:PaintGrad(UF.swatch("health"))
  elseif dark then f.health:PaintDark()
  else f.health:PaintSoft(r, g, b) end
  f.strip:SetColorTexture(r, g, b, 1); f.strip:SetShown(dark)
  -- the name in the unit's colour wherever it isn't on that colour (on a header, or on Dark's slate)
  if head or dark then f.name:SetTextColor(r, g, b) else local t = NS.kit.C.text; f.name:SetTextColor(t[1], t[2], t[3]) end
  if head then
    f.info:SetText(UF.infoOf(unit))
    f.level:SetTextColor(UF.levelColour(unit, lv))
  end
  if f.port then
    -- the face only when the unit changes (or the portrait setting did): SetUnit restarts the model
    local gd = NS.V(UnitGUID, unit)
    if gd == nil or gd ~= f.portGuid then f.portGuid = gd; UF.portraitUpdate(f, r, g, b)
    elseif f.port.edge then f.port.edge:SetColorTexture(r, g, b, 0.9) end
  end
  local max, cur = NS.raw(UnitHealthMax, unit), NS.raw(UnitHealth, unit)
  if max ~= nil then pcall(f.health.SetMinMaxValues, f.health, 0, max) end
  if cur ~= nil then pcall(f.health.SetValue, f.health, cur) end
  UF.healthText(f.htext, unit, f.hmode())
  UF.predict(f)
  if f.lead then f.lead:SetShown(NS.V(UnitIsGroupLeader, unit) and true or false) end
  if f.auraRow then UF.auraUpdate(f) end
  UF.alert(f)
  if f.happy then UF.happyUpdate(f) end
  if f.roles then UF.roleUpdate(f) end
  if f.power:IsShown() then
    local pr, pg, pb = UF.powerColour(unit)
    local _, ptok = NS.V(UnitPowerType, unit)
    if UF.own() and ptok == "MANA" then f.power:PaintGrad(UF.swatch("mana")) else f.power:Paint(pr, pg, pb) end
    local pmax, pcur = NS.raw(UnitPowerMax, unit), NS.raw(UnitPower, unit)
    if pmax ~= nil then pcall(f.power.SetMinMaxValues, f.power, 0, pmax) end
    if pcur ~= nil then pcall(f.power.SetValue, f.power, pcur) end
    UF.powerText(f)
  end
end
function UF.onEvent(f, e, u, info)
  if e == "UNIT_AURA" then
    if u and u ~= f.unit then return end
    if rawget(f, "auraIDs") then UF.noteAuras(f.auraIDs, info) end
    local compact = rawget(f, "raidPictures")
    if compact and not NS.issecret(info) and type(info) == "table" and not NS.issecret(info.removedAuraInstanceIDs) and type(info.removedAuraInstanceIDs) == "table" then
      for _, id in ipairs(info.removedAuraInstanceIDs) do
        if not NS.issecret(id) then
          for _, known in pairs(compact) do known[id] = nil end
        end
      end
    end
    if f.auraRow then UF.auraUpdate(f) end
    UF.alert(f)
  elseif e == "UNIT_THREAT_SITUATION_UPDATE" then UF.alert(f)
  elseif e == "UNIT_PORTRAIT_UPDATE" or e == "UNIT_MODEL_CHANGED" then if f.port then UF.portraitUpdate(f) end
  elseif e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then
    local max, cur = NS.raw(UnitHealthMax, f.unit), NS.raw(UnitHealth, f.unit)
    if max ~= nil then pcall(f.health.SetMinMaxValues, f.health, 0, max) end
    if cur ~= nil then pcall(f.health.SetValue, f.health, cur) end
    UF.healthText(f.htext, f.unit, f.hmode())
    UF.predict(f)
  elseif e == "UNIT_HEAL_PREDICTION" or e == "UNIT_ABSORB_AMOUNT_CHANGED" then UF.predict(f)
  elseif e == "UNIT_POWER_UPDATE" or e == "UNIT_MAXPOWER" then
    if f.power:IsShown() then
      local pmax, pcur = NS.raw(UnitPowerMax, f.unit), NS.raw(UnitPower, f.unit)
      if pmax ~= nil then pcall(f.power.SetMinMaxValues, f.power, 0, pmax) end
      if pcur ~= nil then pcall(f.power.SetValue, f.power, pcur) end
      UF.powerText(f)
    end
  else UF.update(f) end
end
function UF.updateAll() for _, f in pairs(UF.frames) do UF.update(f) end end

-- ---------------------------------------------------------------- (1.15) alerts and roles
-- the frame's edge: red while the unit has the enemy's attention (threat 2 or 3), else the colour of a debuff you can
-- remove, else the slate edge. Threat the game hides counts as none.
function UF.alertKind(unit)
  local t = NS.V(UnitThreatSituation, unit)
  if type(t) == "number" and t >= 2 then return "aggro" end
  local a = UF.readAura(unit, 1, "HARMFUL|RAID")
  if a and not NS.issecret(a.kind) and a.kind ~= nil and UF.DEBUFF_COLOUR[a.kind] then return a.kind end
  return false
end
function UF.alert(f)
  if not f.edge then return end
  local k = false
  if f.alerts and NS.get("unitframes", "alerts") and NS.V(UnitExists, f.unit) then k = UF.alertKind(f.unit) end
  -- (1.21) the target's slow pulse while it's in a fight (only with Depth on, and never over an alert)
  -- (1.35) an unhappy Hunter's pet glows like other alerts
  if not k and f.id == "pet" and UF.happiness() == 1 then k = "unhappy" end
  if not k and f.pulses and NS.skin.depth > 0 and NS.V(UnitExists, f.unit) and NS.V(UnitAffectingCombat, f.unit) == true then k = "pulse" end
  if k == f.alertKind then return end
  f.alertKind = k
  local c = NS.kit.C.edge
  if k == "aggro" then c = {0.95, 0.25, 0.25} elseif k == "unhappy" then c = UF.HAPPY[1][2] elseif k == "pulse" then c = NS.kit.C.edge elseif k then c = UF.DEBUFF_COLOUR[k] end
  f.edge:SetColorTexture(c[1], c[2], c[3], 1)
  -- (1.21) D8: a soft glow outside the edge in the alert's colour, easier to catch in a fight than a 1px line
  if NS.skin.depth > 0 and k and k ~= "pulse" then NS.skin.glowOn(f.glow, c) else NS.skin.glowOn(f.glow, nil) end
  UF.pulsing[f] = (k == "pulse") or nil
  UF.pulseTick()
end
-- the pulse: the theme's colour, breathing slowly between faint and soft, on one shared ticker that stops when no frame pulses
function UF.pulseTick()
  if next(UF.pulsing) == nil then NS.LK.untick("bui pulse"); return end
  NS.LK.tick("bui pulse", 0.05, function()
    local t = (GetTime and GetTime()) or 0
    local a = 0.12 + 0.28 * (0.5 + 0.5 * math.sin(t * 3))
    for f in pairs(UF.pulsing) do NS.skin.glowOn(f.glow, NS.kit.C.line, a) end
  end)
end
-- (1.35) a Hunter's pet: how it feels (1 unhappy, 2 content, 3 happy), the word and its colour beside the pet frame
UF.HAPPY = {{"Unhappy", {0.95, 0.3, 0.25}}, {"Content", {0.95, 0.8, 0.3}}, {"Happy", {0.35, 0.85, 0.4}}}
function UF.happiness()
  local _, token = NS.V(UnitClass, "player")
  if token ~= "HUNTER" or not NS.V(UnitExists, "pet") then return nil end
  local h, dmg = NS.V(rawget(_G, "GetPetHappiness"))
  if type(h) ~= "number" or h < 1 or h > 3 then return nil end
  return h, dmg
end
function UF.happyUpdate(f)
  if not f.happy then return end
  local h, dmg = UF.happiness()
  if not h then f.happy:Hide(); return end
  local w = UF.HAPPY[h]
  f.happy:SetText(type(dmg) == "number" and string.format("%s  %d%%", L[w[1]], dmg) or L[w[1]])
  f.happy:SetTextColor(w[2][1], w[2][2], w[2][3])
  f.happy:Show()
end
UF.ROLE = {TANK = {"T", {0.62, 0.72, 0.84}}, HEALER = {"H", {0.62, 0.84, 0.66}}}
function UF.roleUpdate(f)
  local r = UF.ROLE[NS.V(UnitGroupRolesAssigned, f.unit) or ""]
  if r then f.role:SetText(r[1]); f.role:SetTextColor(r[2][1], r[2][2], r[2][3]) end
  f.role:SetShown(r and true or false)
end

-- ---------------------------------------------------------------- buffs and debuffs (party and raid frames)
-- UF.auras(f, o) gives a frame a row of aura icons beside it: debuffs first (edged in their kind's colour), then
-- smaller buffs. o = {debuffs() -> "all" | "dispel" | "none", buffs() -> "mine" | "all" | "none", max = 3, side() ->
-- "right" | "below" | "inside"}. Hidden values: an aura's picture goes straight to the texture; its count, kind and timer are used
-- only when the game shows them (a hidden timer goes to the game's own cooldown swipe if it offers one, else none).
UF.MAX_AURAS = 3
UF.DEBUFF_COLOUR = {Magic = {0.2, 0.6, 1}, Curse = {0.6, 0, 1}, Disease = {0.6, 0.4, 0}, Poison = {0, 0.6, 0}}
function UF.auraIcon(row, f)
  local K = NS.kit
  local b = CreateFrame("Frame", nil, row)
  b:EnableMouse(true)
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetAllPoints()
  b.edge:SetColorTexture(0, 0, 0, 1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints(b.icon)
  if b.cd.SetReverse then b.cd:SetReverse(true) end
  if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
  if b.cd.SetDrawEdge then b.cd:SetDrawEdge(false) end
  b.over = CreateFrame("Frame", nil, b); b.over:SetAllPoints(); b.over:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
  b.count = NS.unitText(b.over, 10, true)
  b.count:SetPoint("BOTTOMRIGHT", 1, 0)
  b.f, b.aid, b.index, b.filter, b.harm = f, false, false, false, false
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    local u = self.f.unit
    local done = false
    if self.aid then
      local fn = self.harm and GameTooltip.SetUnitDebuffByAuraInstanceID or GameTooltip.SetUnitBuffByAuraInstanceID
      if fn then done = pcall(fn, GameTooltip, u, self.aid, self.filter) end
    end
    if not done and GameTooltip.SetUnitAura and self.index then pcall(GameTooltip.SetUnitAura, GameTooltip, u, self.index, self.filter) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  return b
end
function UF.auras(f, o)
  local row = CreateFrame("Frame", nil, f)
  row:SetSize(1, 1)
  f.auraRow, f.auraOpts, f.auraIcons = row, o, {}
  for i = 1, (o.max or UF.MAX_AURAS) * 2 do f.auraIcons[i] = UF.auraIcon(row, f) end
  -- inside the frame (raid frames): above its bars and text, and clicks go through to the frame (click to target)
  if o.side and o.side() == "inside" then
    row:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
    for _, b in ipairs(f.auraIcons) do b:EnableMouse(false) end
  end
  if f.RegisterUnitEvent then pcall(f.RegisterUnitEvent, f, "UNIT_AURA", f.unit) else pcall(f.RegisterEvent, f, "UNIT_AURA") end
  return row
end
-- one aura of a unit: {icon, count, kind, duration, expires, aid, index, steal}, or nil past the last. The modern call first,
-- the older one if this client lacks it.
function UF.readAura(unit, i, filter)
  local get = NS.api("UnitAuras", "GetAuraDataByIndex")
  local byKind
  if filter == "HELPFUL" then byKind = NS.api("UnitAuras", "GetBuffDataByIndex")
  elseif filter == "HARMFUL" then byKind = NS.api("UnitAuras", "GetDebuffDataByIndex") end
  if get or byKind then
    local a = NS.raw(get, unit, i, filter)
    if (NS.issecret(a) or type(a) ~= "table") and byKind then a = NS.raw(byKind, unit, i) end
    if NS.issecret(a) or type(a) ~= "table" then return nil end
    -- A restricted field must not end the scan or suppress later icons.
    local r = {index = i}
    if filter == "HARMFUL" then
      pcall(function() r.source = a.sourceUnit end)
    end
    pcall(function() r.icon = a.icon end)
    pcall(function() r.aid = a.auraInstanceID end)
    if NS.issecret(r.aid) then r.aid = nil end
    if not NS.issecret(r.icon) and r.icon == nil then
      if not r.aid then return nil end
      r.icon = 134400 -- unknown icon, still an active aura
    end
    pcall(function()
      r.count, r.kind = a.applications, a.dispelName
      r.duration, r.expires = a.duration, a.expirationTime
      r.steal = a.isStealable
    end)
    return r
  end
  local name, icon, count, kind, duration, expires, source, steal = NS.raw(rawget(_G, "UnitAura"), unit, i, filter)
  if not NS.issecret(name) and name == nil then return nil end
  return {icon = icon, count = count, kind = kind, duration = duration, expires = expires, index = i, steal = steal, source = source}
end
local function plain(v) return not NS.issecret(v) and v ~= nil end
-- A UNIT_AURA addition can arrive with its picture even when the indexed
-- lookup is unavailable. Keep it only until removal, refresh or a full update.
local function unpackAura(a, id)
  if not plain(a) or type(a) ~= "table" then return end
  local icon = a.icon
  if not NS.issecret(icon) and icon == nil then return end
  return {aid = id, icon = icon, count = a.applications, kind = a.dispelName,
    duration = a.duration, expires = a.expirationTime, source = a.sourceUnit}
end

function UF.noteAuras(known, info)
  if not plain(info) or type(info) ~= "table" then return end
  if plain(info.isFullUpdate) and info.isFullUpdate then
    -- A full update at lockdown can arrive before any readable scan.
    -- Keep only pictures for this unit. Live results replace them below.
    for _, row in ipairs({known.buffs, known.debuffs}) do
      for id, old in pairs(row) do
        if not NS.LK.inCombat() or type(old) ~= "table" or not old.picture then row[id] = nil end
      end
    end
  end
  if plain(info.removedAuraInstanceIDs) then
    for _, id in ipairs(info.removedAuraInstanceIDs) do
      if plain(id) then known.buffs[id], known.debuffs[id] = nil, nil end
    end
  end
  if plain(info.updatedAuraInstanceIDs) then
    for _, id in ipairs(info.updatedAuraInstanceIDs) do
      if plain(id) then
        for _, row in ipairs({known.buffs, known.debuffs}) do
          if row[id] then
            local old = row[id]
            if type(old) ~= "table" or not old.picture then row[id] = true end
          end
        end
      end
    end
  end
  if plain(info.addedAuras) then
    for _, a in ipairs(info.addedAuras) do
      if plain(a) and plain(a.auraInstanceID) then
        local id = a.auraInstanceID
        local entry = unpackAura(a, id) or true
        if plain(a.isHelpful) and a.isHelpful then known.buffs[id] = entry
        elseif plain(a.isHarmful) and a.isHarmful then known.debuffs[id] = entry end
      end
    end
  end
end

-- A slot scan can still supply pictures when the client lists instance
-- IDs but returns no data by ID or index. Keep the continuation token
-- separate because it can be nil even when the page contains slots.
local function slotAuras(unit, filter, limit)
  local slots = NS.api("UnitAuras", "GetAuraSlots")
  local read = NS.api("UnitAuras", "GetAuraDataBySlot")
  if not slots or not read then return end
  local result, token, visited = {}, nil, {}
  repeat
    local page = {pcall(slots, unit, filter, 32, token)}
    if not page[1] then break end
    for i = 3, table.maxn(page) do
      if plain(page[i]) then
        local a = NS.raw(read, unit, page[i])
        if plain(a) and type(a) == "table" then result[#result+1] = a end
        if limit and #result >= limit then return result end
      end
    end
    token = page[2]
    if not plain(token) or visited[token] then break end
    visited[token] = true
  until #result >= 255
  return result
end

UF.combatScans, UF.combatPaths = {}, {}
function UF.scanAuras(unit, filter, previous, out, limit)
  local seen, start, paths, positions = {}, #out, {}, {}
  local get = NS.api("UnitAuras", "GetAuraDataByAuraInstanceID")
  local combat = NS.LK.inCombat()
  local ids = combat and NS.raw(NS.api("UnitAuras", "GetUnitAuraInstanceIDs"), unit, filter)
  if NS.issecret(ids) then ids = nil end
  local function add(aura, i, path)
    if not aura or (limit and #out-start >= limit) then return end
    local id = aura.aid
    if plain(id) then
      if seen[id] then return end
      -- Reuse only the picture for a confirmed live ID. Never carry
      -- stacks, timers or dispel types across a restricted refresh.
      local old = previous[id]
      if type(old) == "table" and old == aura then seen[id] = old
      elseif plain(aura.icon) then
        local expires = plain(aura.expires) and aura.expires or nil
        seen[id] = {picture = aura.icon, expires = expires, position = i,
          saved = not combat or (type(old) == "table" and old.saved)}
      elseif type(old) == "table" and old.picture then seen[id] = old
      else seen[id] = true end
    end
    if i then positions[i] = true end
    paths[path] = true
    aura.index = i
    out[#out+1] = {index = i, aura = aura}
  end
  local function recover(id, i, confirmed)
    local old = previous[id]
    if type(old) ~= "table" then return end
    if old.picture then
      if confirmed then
        add({aid=id, icon=old.picture}, i, "picture")
        seen[id] = old
      end
    elseif not (plain(old.expires) and type(old.expires) == "number" and old.expires > 0 and old.expires <= GetTime()) then
      add(old, i, "event")
    end
  end
  local function batch(list, path)
    if NS.issecret(list) or type(list) ~= "table" then return end
    for index, a in ipairs(list) do
      if plain(a) and type(a) == "table" then
        local id = plain(a.auraInstanceID) and a.auraInstanceID or nil
        if not positions[index] or (id and not seen[id]) then add(unpackAura(a, id), index, path) end
      end
    end
  end
  local ordered = type(ids) == "table" and #ids > 0
  if ordered then
    for i, id in ipairs(ids) do
      local aura = plain(id) and unpackAura(NS.raw(get, unit, id), id)
      if aura then add(aura, i, "id")
      else add(UF.readAura(unit, i, filter), i, "index") end
    end
  else
    local i = 1
    while not limit or i <= limit do
      local aura = UF.readAura(unit, i, filter)
      if not aura then break end
      add(aura, i, "index")
      i = i + 1
    end
  end
  local function incomplete()
    return #out == start or (ordered and #out-start < #ids)
  end
  if combat and incomplete() then
    batch(NS.raw(NS.api("UnitAuras", "GetUnitAuras"), unit, filter), "list")
    if incomplete() then batch(slotAuras(unit, filter, limit), "slot") end
  end
  if ordered then
    for i, id in ipairs(ids) do
      if plain(id) and not seen[id] then recover(id, i, true) end
    end
  elseif combat and (type(ids) ~= "table" or #out == start) then
    local check = NS.api("UnitAuras", "IsAuraFilteredOutByInstanceID")
    for id, old in pairs(previous) do
      if not seen[id] then
        add(unpackAura(NS.raw(get, unit, id), id), nil, "id")
        if not seen[id] then
          local filtered = NS.raw(check, unit, id, filter)
          if NS.issecret(filtered) then filtered = nil end
          if filtered ~= true then
            recover(id, nil, filtered == false)
            if not seen[id] and (get or check) then seen[id] = type(old) == "table" and old.picture and old or true end
          end
        end
      end
    end
  end
  -- Some fights blank every enumeration, even the ID list. Keep the
  -- pre-pull pictures dimmed until a live scan, removal, expiry or unit reset.
  if combat and not ordered and not paths.index and not paths.id and not paths.slot and not paths.list and next(previous)
      and not UF.readAura(unit, 1, filter == "HELPFUL" and "HARMFUL" or "HELPFUL") then
    local saved = {}
    for id, old in pairs(previous) do
      if type(old) == "table" and old.saved and old.picture and (not seen[id] or seen[id] == old) and
          (type(old.expires) ~= "number" or old.expires <= 0 or old.expires > GetTime()) then
        local filtered = NS.V(NS.api("UnitAuras", "IsAuraFilteredOutByInstanceID"), unit, id, filter)
        if filtered ~= true then saved[#saved+1] = {id=id, old=old} end
      end
    end
    table.sort(saved, function(a,b) return (a.old.position or 0) < (b.old.position or 0) end)
    for _, item in ipairs(saved) do
      seen[item.id] = nil
      add({aid=item.id, icon=item.old.picture, estimated=true}, nil, "saved")
      seen[item.id] = item.old
    end
  end
  if ordered and (paths.slot or paths.list or paths.picture or paths.event) then
    -- The top-right list may start with weapon enchants. Only reorder the
    -- aura portion, so a recovered first icon keeps its original position.
    local entries = {}
    for i = start+1, #out do entries[#entries+1] = out[i] end
    table.sort(entries, function(a,b) return a.index < b.index end)
    for i, entry in ipairs(entries) do out[start+i] = entry end
  end
  if combat and (unit == "player" or unit == "target" or unit == "focus") then
    local key = unit .. filter
    UF.combatScans[key] = #out - start
    local used = {}
    for path in pairs(paths) do used[#used+1] = path end
    UF.combatPaths[key] = #used > 0 and table.concat(used, "+") or "empty"
  end
  return seen
end

function UF.showAura(b, a, harm, filter, size)
  b:SetSize(size, size)
  b.icon:SetAlpha(a.estimated and .65 or 1)
  pcall(b.icon.SetTexture, b.icon, a.icon)
  b.aid, b.index, b.filter, b.harm = plain(a.aid) and a.aid or false, a.index, filter, harm
  local c = harm and {0.8, 0.1, 0.1} or {0, 0, 0}
  if harm and plain(a.kind) and UF.DEBUFF_COLOUR[a.kind] then c = UF.DEBUFF_COLOUR[a.kind] end
  b.edge:SetColorTexture(c[1], c[2], c[3], 1)
  if plain(a.count) and type(a.count) == "number" and a.count > 1 then b.count:SetText(tostring(a.count)) else b.count:SetText("") end
  local cdShown = false
  if plain(a.duration) and plain(a.expires) and type(a.duration) == "number" and a.duration > 0 then
    cdShown = pcall(b.cd.SetCooldown, b.cd, a.expires - a.duration, a.duration)
  elseif b.aid and (not plain(a.duration) or not plain(a.expires)) then
    -- hidden timer: the game's own duration object, where this client has one
    local dur = NS.api("UnitAuras", "GetAuraDuration")
    local obj = dur and NS.raw(dur, b.f.unit, a.aid)
    if obj ~= nil and b.cd.SetCooldownFromDurationObject then cdShown = pcall(b.cd.SetCooldownFromDurationObject, b.cd, obj) end
  end
  if not cdShown and b.cd.Clear then b.cd:Clear() end
  b:Show()
end
-- Leave a nearby stance bar or focus frame clear, even at a different scale.
local function auraGap(f, height)
  local bar = NS.bars and NS.bars.bars and NS.bars.bars.stancebar
  local other = f.unit == "player" and bar and bar.holder or (f.unit == "target" and UF.frames.focus)
  if not other or not other:IsVisible() then return 4 end
  local x,y,w,h = NS.V(f.GetRect,f)
  local ox,oy,ow,oh = NS.V(other.GetRect,other)
  if not (x and y and w and h and ox and oy and ow and oh) then return 4 end
  local ratio = other:GetEffectiveScale() / f:GetEffectiveScale()
  local bottom, top = oy*ratio, (oy+oh)*ratio
  if ox*ratio < x+w and (ox+ow)*ratio > x and top > y+h and bottom < y+h+height+4 then
    return top-y-h+4
  end
  return 4
end
-- The game can draw effects that it cannot return to Lua during combat.
-- Give each token its own native container before lockdown. Only its
-- public layout methods are used. The top-right player rows are separate.
local function refreshNativeRow(f)
  local a = rawget(f, "combatAuras")
  if not a then return end
  pcall(a.SetTargetIsFriendly, a, f.unit == "player" or NS.V(UnitIsFriend, "player", f.unit) == true)
  pcall(a.UpdateAllAuras, a)
end

function UF.prepareCombatRow(f)
  if not RegisterStateDriver or NS.LK.inCombat() then return end
  local host = CreateFrame("Frame", nil, f, "SecureHandlerStateTemplate")
  host:SetAllPoints(f)
  host:Hide()
  local stage = "template"
  local ok, row = pcall(function()
    local a = CreateFrame("AuraContainer", nil, host, "TargetFrameAuraContainerTemplate")
    stage = "unit"
    a:SetUnit(f.unit)
    if a:GetUnit() ~= f.unit then return end
    stage = "layout"
    a:SetSmallAuraSize(22)
    a:SetLargeAuraSize(22)
    a:SetFlowLayoutSpacing(2, 2)
    a:SetFlowLayoutMaximumLineSize((f.dims()))
    a:SetNumConstrainedFlowLayoutLines(0)
    a:SetFlowLayoutMirroredVertically(true)
    a:SetShowAuraCount(true)
    a:SetPlayerIsTarget(f.unit == "player")
    a:SetTargetIsFriendly(f.unit == "player" or NS.V(UnitIsFriend, "player", f.unit) == true)
    a:ClearAllPoints()
    a:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, 4)
    a:Show()
    stage = "refresh"
    a:UpdateAllAuras()
    stage = "visibility"
    RegisterStateDriver(host, "visibility", "[combat] show; hide")
    return a
  end)
  if ok and row then
    f.combatAuras = row
    host:HookScript("OnShow", function() refreshNativeRow(f) end)
    f.auraSource = "native ready"
  else
    host:Hide()
    f.auraSource = "custom (" .. stage .. ")"
  end
end

local function nativeRowActive(f)
  local a = rawget(f, "combatAuras")
  if not a or not NS.LK.inCombat() then return false end
  local lines = NS.V(a.GetNumVisibleFlowLayoutLines, a)
  f.auraSource = "native " .. (type(lines) == "number" and tostring(lines) or "?")
  return lines ~= 0
end

-- Unit frames and the shared group inspection grid pool only icons actually seen.
function UF.grid(f, row, inspect)
  local icons, n, lines = row.pool, 0, 0
  local width = inspect and 260 or f.dims()
  local cols = math.max(1, math.floor(width / 24))
  if f.unit == "player" or NS.V(UnitExists, f.unit) then
    for _, filter in ipairs({"HARMFUL", "HELPFUL"}) do
      local list = {}
      local key = filter == "HARMFUL" and "debuffs" or "buffs"
      local known = rawget(f, "auraIDs")
      local ids = UF.scanAuras(f.unit, filter, known and known[key] or {}, list)
      if known then known[key] = ids end
      for i, entry in ipairs(list) do
        local a = entry.aura
        n = n + 1
        local b = icons[n]
        if not b then
          b = UF.auraIcon(row, f)
          if inspect then b:EnableMouse(false) end
          icons[n] = b
        end
        b.f = f
        UF.showAura(b, a, filter == "HARMFUL", filter, 22)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", row, "TOPLEFT", ((i-1) % cols)*24, -(lines + math.floor((i-1)/cols))*24)
      end
      lines = lines + math.ceil(#list/cols)
    end
  end
  for j = n+1, #icons do icons[j]:Hide() end
  row.total = n
  row:SetSize(cols*24, math.max(1, lines*24))
  row:ClearAllPoints()
  local top = f.GetTop and NS.V(f.GetTop, f)
  local gap = inspect and 4 or auraGap(f, lines*24)
  local screen = (UIParent:GetHeight() or 1080) * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
  if top and top + lines*24 + gap > screen then
    row:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, inspect and -4 or -28)
  else
    row:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, gap)
  end
  row:SetShown(n > 0)
end
function UF.inspect(f)
  if not f.auraRow or f.auraOpts.grid then return end
  if not UF.detail then
    local row = CreateFrame("Frame", nil, UIParent)
    row.pool = {}
    row:SetFrameStrata("TOOLTIP")
    row:SetClampedToScreen(true)
    UF.detail = row
  end
  UF.inspecting = f
  UF.grid(f, UF.detail, true)
end
function UF.closeInspect(f)
  if UF.inspecting == f then UF.inspecting = nil; UF.detail:Hide() end
end
-- fill the row from the unit's auras (the frame's own settings say which)
function UF.auraUpdate(f)
  local o, icons = f.auraOpts, f.auraIcons
  if not (o and icons) then return end
  if o.grid then
    if nativeRowActive(f) then
      f.auraRow:Hide()
      f.auraCount = 0
      return
    end
    UF.grid(f, f.auraRow, false)
    f.auraCount = f.auraRow.total
    return
  end
  if UF.inspecting == f then UF.grid(f, UF.detail, true) end
  local max = o.max or UF.MAX_AURAS
  local _, h = f.dims()
  local big, small = math.max(14, h - 10), math.max(12, math.floor((h - 10) * 0.7))
  if o.side and o.side() == "inside" then big = math.min(16, math.max(10, math.floor(h * 0.42))); small = big end
  local n = 0
  local exists = NS.V(UnitExists, f.unit)
  -- Raid slots are reused. Never replay icons for a previous occupant.
  local pictures
  if o.insideLimit then
    local guid = NS.V(UnitGUID, f.unit)
    if not exists or (guid and guid ~= rawget(f, "raidAuraGUID")) then f.raidPictures = nil end
    if guid then f.raidAuraGUID = guid end
    pictures = rawget(f, "raidPictures") or {}
    f.raidPictures = pictures
  end
  local function fill(filter, harm, size)
    if pictures then
      local list = {}
      pictures[filter] = UF.scanAuras(f.unit, filter, pictures[filter] or {}, list, max)
      for _, entry in ipairs(list) do
        if n >= o.insideLimit then break end
        n = n + 1
        UF.showAura(icons[n], entry.aura, harm, filter, size)
      end
      return
    end
    local got = 0
    for i = 1, 40 do
      if got >= max or (o.insideLimit and n >= o.insideLimit) then break end
      local a = UF.readAura(f.unit, i, filter)
      if not a then break end
      n, got = n + 1, got + 1
      UF.showAura(icons[n], a, harm, filter, size)
    end
  end
  if exists then
    local d = o.debuffs()
    if d ~= "none" then fill(d == "dispel" and "HARMFUL|RAID" or "HARMFUL", true, big) end
    local bf = o.buffs()
    if bf ~= "none" then fill(bf == "mine" and "HELPFUL|PLAYER" or "HELPFUL", false, small) end
  end
  for i = n + 1, #icons do icons[i]:Hide() end
  f.auraCount = n
  UF.auraPlace(f)
end
-- the icons in a line beside the frame (to its right), under it when frames stand side by side, or inside it at the
-- bottom left (raid frames)
function UF.auraPlace(f)
  local side = f.auraOpts.side and f.auraOpts.side()
  local below = side == "below"
  local prev
  for i = 1, f.auraCount or 0 do
    local b = f.auraIcons[i]
    b:ClearAllPoints()
    if not prev then
      if side == "inside" then b:SetPoint("BOTTOMLEFT", f.health, "BOTTOMLEFT", 2, 2)
      elseif below then b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3) else b:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, -2) end
    elseif below then b:SetPoint("TOPLEFT", prev, "TOPRIGHT", 2, 0)
    else b:SetPoint("TOPLEFT", prev, "TOPRIGHT", 2, 0) end
    prev = b
  end
end

-- ---------------------------------------------------------------- cast bars
-- yours on its own (moved in move-frames mode), the target's and the focus's under their frames. Each runs per frame only while
-- something is being cast.
function UF.castBar(unit, id, parent)
  local K = NS.kit
  local C = K.C
  local own = parent == nil
  local f = CreateFrame("Frame", own and "BeautifulUI_CastBar" or nil, parent or UIParent)
  f.unit = unit
  K.dress(f, C.card, 0.92, C.edge, 4)
  NS.skin.lift(f, 4, true)
  f.bar = NS.makeBar(f)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- (1.13) your latency at the end of your own casts: let go of the key once the bar reaches it
  f.lat = f.bar:CreateTexture(nil, "OVERLAY")
  f.lat:SetColorTexture(0.9, 0.25, 0.3, 0.55); f.lat:SetPoint("TOPRIGHT"); f.lat:SetPoint("BOTTOMRIGHT"); f.lat:SetWidth(1); f.lat:Hide()
  f.over = CreateFrame("Frame", nil, f); f.over:SetAllPoints(); f.over:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
  f.spell = NS.unitText(f.over, own and 11 or 9)
  f.spell:SetPoint("LEFT", f.bar, "LEFT", 6, 0)
  f.time = NS.unitText(f.over, own and 11 or 9)
  f.time:SetPoint("RIGHT", f.bar, "RIGHT", -6, 0); f.time:SetJustifyH("RIGHT")
  f:Hide()
  f.own, f.casting, f.fade, f.off, f.channel = own, false, false, false, false
  if own then
    f:SetSize(UF.CAST[1], UF.CAST[2])
    -- (1.13) the spell's icon inside the card, at its left, the bar beside it
    f.icon:SetSize(UF.CAST[2] - 4, UF.CAST[2] - 4); f.icon:SetPoint("LEFT", f, "LEFT", 2, 0)
    f.bar:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 3, 0); f.bar:SetPoint("BOTTOMRIGHT", -2, 2)
    NS.scaleFrame(f)
    NS.mover.add(f, id, L["Cast bar"], "unitframes", {shown = function() return NS.get("unitframes", "cast") end})
  else
    f:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -3); f:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -3)
    f:SetHeight(12)
    f.bar:SetPoint("TOPLEFT", 2, -2); f.bar:SetPoint("BOTTOMRIGHT", -2, 2)
    f.icon:Hide()
  end
  f:SetScript("OnEvent", function(self, e, u) UF.castEvent(self, e, u) end)
  for _, e in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
      "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP"}) do
    if f.RegisterUnitEvent then pcall(f.RegisterUnitEvent, f, e, unit) else pcall(f.RegisterEvent, f, e) end
  end
  if unit == "target" then pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
  elseif unit == "focus" then pcall(f.RegisterEvent, f, "PLAYER_FOCUS_CHANGED") end
  f:SetScript("OnUpdate", function(self, el) UF.castTick(self, el) end)
  return f
end
function UF.castStart(f, channel, unit)
  local fn = channel and UnitChannelInfo or UnitCastingInfo
  local name, text, tex, s, e, _, a7, a8 = NS.V(fn, unit or f.unit)
  if not (name and s and e) then f:Hide(); return false end
  f.start, f.stop, f.channel = s / 1000, e / 1000, channel
  f.spell:SetText(text or name)
  if tex then f.icon:SetTexture(tex) end
  -- (1.13) grey when it can't be interrupted (a channel's 7th answer, a cast's 8th), else the theme's colour
  local locked = (channel and a7 or a8) == true
  local c = locked and {0.55, 0.58, 0.62} or NS.kit.C.line
  if not locked and UF.own() then f.bar:PaintGrad(UF.swatch("cast")) else f.bar:Paint(c[1], c[2], c[3]) end
  f.lat:Hide()
  if f.own and not channel then
    local ns = rawget(_G, "GetNetStats")
    local home, world
    if ns then _, _, home, world = NS.V(ns) end
    local ms = type(world) == "number" and world or (type(home) == "number" and home or nil)
    local dur = f.stop - f.start
    local bw = f.bar:GetWidth() or 0
    if bw <= 0 then bw = (f:GetWidth() or 0) - UF.CAST[2] - 3 end
    if ms and ms > 0 and dur > 0 and bw > 0 then f.lat:SetWidth(math.min(bw, math.max(1, bw * (ms / 1000) / dur))); f.lat:Show() end
  end
  f.bar:SetMinMaxValues(0, math.max(0.001, f.stop - f.start))
  f.casting = true
  f:SetAlpha(1)
  f:Show()
  return true
end
function UF.castEvent(f, e)
  if e == "PLAYER_TARGET_CHANGED" or e == "PLAYER_FOCUS_CHANGED" then
    if not UF.castStart(f, false) and not UF.castStart(f, true) then f.casting = false; f:Hide() end
  elseif e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_DELAYED" then UF.castStart(f, false)
  elseif e == "UNIT_SPELLCAST_CHANNEL_START" or e == "UNIT_SPELLCAST_CHANNEL_UPDATE" then UF.castStart(f, true)
  elseif f.casting then
    f.casting = false
    if e == "UNIT_SPELLCAST_FAILED" or e == "UNIT_SPELLCAST_INTERRUPTED" then
      f.bar:Paint(0.85, 0.25, 0.3)
      f.spell:SetText(e == "UNIT_SPELLCAST_FAILED" and L["Failed"] or L["Interrupted"])
    end
    f.fade = 0.5
  end
end
function UF.castTick(f, el)
  if f.casting then
    local now = (GetTime and GetTime()) or 0
    local left = math.max(0, f.stop - now)
    local done = (f.stop - f.start) - left
    f.bar:SetValue(f.channel and left or done)
    f.time:SetFormattedText("%.1f", left)
    if left <= 0 then f.casting = false; f.fade = 0.3 end
  elseif f.fade then
    f.fade = f.fade - (el or 0.05)
    f:SetAlpha(math.max(0, f.fade * 2))
    if f.fade <= 0 then f.fade = false; f:Hide() end
  end
end

-- ---------------------------------------------------------------- the module
local function targetChanged()
  for _, id in ipairs({"target", "tot"}) do local f = UF.frames[id]; if f and f:IsShown() then UF.update(f) end end
end
-- target of target has no events of its own: it's read a few times a second while it's on screen
local function totTick()
  local f = UF.frames.tot
  if f and f:IsShown() then UF.update(f) end
end
-- a frame you can turn off on its own (target of target, focus, pet): shown with its unit while on; the game's own
-- frame for it (focus, pet) comes back while it's off
function UF.setWatch(id)
  local f = UF.frames[id]
  if not f then return end
  local on = NS.get("unitframes", id)
  local game = UF.GAME_OWN[id]
  if game then if on then NS.hideGame(game) else NS.giveBack(game) end end
  NS.LK.safe("uf watch " .. id, function()
    if on then
      if RegisterUnitWatch then RegisterUnitWatch(f) end
    else
      if UnregisterUnitWatch then UnregisterUnitWatch(f) end
      f:Hide()
    end
  end)
end
function UF.setCast()
  local on = NS.get("unitframes", "cast")
  if on then for _, n in ipairs(UF.GAME_CAST) do NS.hideGame(n) end
  else for _, n in ipairs(UF.GAME_CAST) do NS.giveBack(n) end end
  if UF.cast then UF.cast.off = not on; if not on then UF.cast:Hide() end end
  local enemy = NS.get("unitframes", "targetCast")
  if UF.tcast then UF.tcast.off = not enemy; if UF.tcast.off then UF.tcast:Hide() end end
  if UF.fcast then UF.fcast.off = not (enemy and NS.get("unitframes", "focus")); if UF.fcast.off then UF.fcast:Hide() end end
end
-- ---------------------------------------------------------------- (1.32) boss frames
-- Up to five, stacked in one block you move as one, each with the header (level, name, Boss), its health and its cast
-- under it. They show while their boss exists (the game's unit watch), so only in an encounter.
UF.BOSS = {S = {180, 30}, M = {210, 36}, L = {240, 42}}
UF.BOSS_N = 5
function UF.bosses()
  local h = CreateFrame("Frame", "BeautifulUI_Bosses", UIParent)
  UF.bossHolder, UF.bossFrames = h, {}
  NS.scaleFrame(h)
  for i = 1, UF.BOSS_N do
    local unit = "boss" .. i
    local f = UF.button(unit, unit, h)
    f.header = function() return true end
    f.showPower = function() return false end
    f.dims = function() local s = UF.BOSS[NS.get("unitframes", "bossSize")] or UF.BOSS.M; return s[1], s[2] + UF.HEAD end
    f.pmode = function() return "none" end
    f.bcast = UF.castBar(unit, unit .. "cast", f)
    UF.frames[unit] = f
    UF.bossFrames[i] = f
    UF.layout(f)
  end
  UF.bossPlace()
  UF.bossWatch()
  NS.mover.add(h, "bosses", L["Boss frames"], "unitframes", {shown = function() return NS.get("unitframes", "bosses") end})
  NS.on("INSTANCE_ENCOUNTER_ENGAGE_UNIT", function() for _, f in ipairs(UF.bossFrames) do UF.update(f) end end)
end
-- each frame's place in the block: one under the other, room for its cast bar between them
function UF.bossPlace()
  NS.LK.safe("uf bosses", function()
    local w, hh = UF.bossFrames[1].dims()
    local step = hh + 22
    UF.bossHolder:SetSize(w, step * UF.BOSS_N - 22)
    for i, f in ipairs(UF.bossFrames) do
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", UF.bossHolder, "TOPLEFT", 0, -(i - 1) * step)
    end
  end)
end
function UF.bossWatch()
  local on = NS.get("unitframes", "bosses")
  NS.LK.safe("uf boss watch", function()
    for _, f in ipairs(UF.bossFrames) do
      if on then if RegisterUnitWatch then RegisterUnitWatch(f) end
      else
        if UnregisterUnitWatch then UnregisterUnitWatch(f) end
        f:Hide()
      end
    end
  end)
end
local function shownIf(key) return function() return NS.get("unitframes", key) end end
NS.module("unitframes", {name = "Unit frames", order = 1, other = {"UnitFrame"},
  enable = function()
    UF.make("player", "player", "Player", {sizeKey = "playerSize", portrait = true})
    UF.make("target", "target", "Target", {sizeKey = "targetSize", portrait = true, side = "right"}).pulses = true
    UF.make("targettarget", "tot", "Target of target", {dims = UF.TOT, small = true, noPower = true, shown = shownIf("tot")})
    UF.make("focus", "focus", "Focus", {dims = UF.FOCUS, portrait = true, shown = shownIf("focus")})
    local pet = UF.make("pet", "pet", "Pet", {dims = UF.PET, small = true, shown = shownIf("pet")})
    pet.happy = NS.unitText(pet.over, 10, true)
    pet.happy:SetPoint("BOTTOMRIGHT", pet, "TOPRIGHT", -2, 2); pet.happy:SetJustifyH("RIGHT"); pet.happy:Hide()
    UF.cast = UF.castBar("player", "castbar")
    UF.tcast = UF.castBar("target", "targetcast", UF.frames.target)
    UF.fcast = UF.castBar("focus", "focuscast", UF.frames.focus)
    UF.bosses()
    local orig = UF.castStart
    UF.castStart = function(f, ch, unit) if f.off then f:Hide(); return false end return orig(f, ch, unit) end
    for _, n in ipairs(UF.GAME) do NS.hideGame(n) end
    UF.setCast()
    for _, id in ipairs({"tot", "focus", "pet"}) do UF.setWatch(id) end
    local show = function() return NS.get("unitframes", "show") end
    for _, f in pairs(UF.frames) do NS.fader.add(f, show, nil, "unitframes") end
    NS.fader.add(UF.cast, show, nil, "unitframes")
    NS.fader.add(UF.bossHolder, show, nil, "unitframes")
    NS.on("PLAYER_TARGET_CHANGED", function()
      UF.frames.target.auraIDs = {buffs = {}, debuffs = {}}
      refreshNativeRow(UF.frames.target)
      targetChanged()
    end)
    local function refreshRows()
      for _, id in ipairs({"player", "target", "focus"}) do
        local f = UF.frames[id]
        if f and f:IsShown() then
          local ok, err = pcall(UF.auraUpdate, f)
          if not ok and NS.selfCheck and not NS.issecret(err) then NS.selfCheck.record(id .. " auras", err) end
        end
      end
    end
    NS.LK.tick("bui-unit-auras", .5, function()
      if NS.LK.inCombat() then refreshRows() end
    end)
    NS.on("PLAYER_REGEN_DISABLED", refreshRows)
    NS.on("PLAYER_REGEN_ENABLED", refreshRows)
    NS.on("UNIT_TARGET", function(u) if u == "target" then targetChanged() end end)
    NS.on("PLAYER_FOCUS_CHANGED", function()
      local f = UF.frames.focus
      f.auraIDs = {buffs = {}, debuffs = {}}
      refreshNativeRow(f)
      if f:IsShown() then UF.update(f) end
    end)
    NS.on("UNIT_PET", function(u) local f = UF.frames.pet; if u == "player" and f and f:IsShown() then UF.update(f) end end)
    local function happy() local f = UF.frames.pet; if f then UF.happyUpdate(f); UF.alert(f) end end
    NS.on("UNIT_HAPPINESS", happy); NS.on("PET_UI_UPDATE", happy)
    NS.on("PLAYER_ENTERING_WORLD", UF.updateAll)
    NS.LK.tick("bui-tot", 0.25, totTick)
    UF.on = true
  end,
  disable = function()
    for _, n in ipairs(UF.GAME) do NS.giveBack(n) end
    for _, n in ipairs(UF.GAME_CAST) do NS.giveBack(n) end
    for _, n in pairs(UF.GAME_OWN) do NS.giveBack(n) end
    NS.LK.untick("bui-unit-auras")
    NS.LK.untick("bui-tot")
  end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "unitframes" or not UF.on then return end
  if key == "playerSize" or key == "targetSize" or key == "power" or key == "level" or key == "portrait" or key == "powerText" then
    for _, f in pairs(UF.frames) do UF.layout(f) end
  elseif key == "tot" or key == "pet" then UF.setWatch(key)
  elseif key == "focus" then UF.setWatch(key); UF.setCast()
  elseif key == "cast" or key == "targetCast" then UF.setCast()
  elseif key == "bosses" then UF.bossWatch()
  elseif key == "bossSize" then for _, f in ipairs(UF.bossFrames) do UF.layout(f) end; UF.bossPlace()
  else UF.updateAll() end
end)
