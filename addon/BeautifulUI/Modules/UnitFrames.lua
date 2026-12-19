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
local UF = {frames = {}}
NS.uf = UF
UF.SIZE = {S = {180, 38}, M = {220, 46}, L = {260, 54}}
UF.TOT = {120, 26}
UF.FOCUS = {180, 38}
UF.PET = {140, 28}
UF.CAST = {240, 20}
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
  if NS.get("look", "bars") ~= "flat" then
    local s = b:CreateTexture(nil, "OVERLAY")
    s:SetAllPoints()
    s:SetTexture(WHITE)
    local ok = CreateColor and pcall(s.SetGradient, s, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.16))
    if not ok and s.SetGradientAlpha then pcall(s.SetGradientAlpha, s, "VERTICAL", 1, 1, 1, 0, 1, 1, 1, 0.16) end
    if not ok and not s.SetGradientAlpha then s:SetColorTexture(1, 1, 1, 0.06) end
    b.shine = s
  end
  function b:Paint(r, g, bl) self:SetStatusBarColor(r, g, bl, 1); self.bg:SetColorTexture(r * 0.25, g * 0.25, bl * 0.25, 0.7) end
  return b
end

-- ---------------------------------------------------------------- colours
local function classColour(unit)
  local _, token = NS.V(UnitClass, unit)
  local t = token and (rawget(_G, "CUSTOM_CLASS_COLORS") or rawget(_G, "RAID_CLASS_COLORS") or {})[token]
  if t then return t.r, t.g, t.b end
  return nil
end
function UF.colour(unit)
  if NS.get("unitframes", "color") == "theme" then local c = NS.kit.C.line; return c[1], c[2], c[3] end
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
      if mode == "percent" then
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
  else fs:SetText(short(cur) .. "  |cffaaaaaa" .. pct .. "%|r") end
end

-- ---------------------------------------------------------------- one frame
-- UF.button builds a secure unit button with its bars and text; what it reads (its size, whether it has a power bar,
-- its health text) comes from the frame's own functions, so party frames can follow their own settings.
function UF.button(unit, id, parent)
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Button", "BeautifulUI_" .. id, parent or UIParent, "SecureUnitButtonTemplate")
  f.unit, f.id = unit, id
  f.big, f.lead, f.afterLayout = true, false, false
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
  f.health = NS.makeBar(f)
  f.power = NS.makeBar(f)
  f.over = CreateFrame("Frame", nil, f)
  f.over:SetAllPoints()
  f.over:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
  f.name = NS.unitText(f.over, 12, true)
  f.htext = NS.unitText(f.over, 11)
  f.htext:SetJustifyH("RIGHT")
  f.level = NS.unitText(f.over, 10)
  f.level:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
  f:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT") end
    if GameTooltip.SetUnit then GameTooltip:SetUnit(self.unit) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f:SetScript("OnEvent", function(self, e, u) UF.onEvent(self, e, u) end)
  for _, e in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
      "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_CONNECTION", "UNIT_FLAGS"}) do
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
  local fixed = o.dims
  f.dims = function()
    local s = fixed or UF.SIZE[NS.get("unitframes", o.sizeKey)] or UF.SIZE.M
    return s[1], s[2]
  end
  if o.noPower then f.showPower = function() return false end end
  NS.scaleFrame(f)
  UF.frames[id] = f
  UF.layout(f)
  if unit ~= "player" and RegisterUnitWatch then RegisterUnitWatch(f) end
  NS.mover.add(f, id, L[label], "unitframes", o.shown and {shown = o.shown} or nil)
  return f
end
-- size and the bars' places for the size and settings in use (waits for the end of combat)
function UF.layout(f)
  NS.LK.safe("uf layout " .. f.id, function()
    local w, h = f.dims()
    f:SetSize(w, h)
    local pw = f.showPower() and math.max(f.big and 5 or 4, math.floor(h * 0.22)) or 0
    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", 3, -3); f.health:SetPoint("TOPRIGHT", -3, -3)
    f.health:SetHeight(h - 6 - (pw > 0 and pw + 2 or 0))
    f.power:ClearAllPoints()
    f.power:SetPoint("BOTTOMLEFT", 3, 3); f.power:SetPoint("BOTTOMRIGHT", -3, 3)
    f.power:SetHeight(math.max(1, pw))
    f.power:SetShown(pw > 0)
    local big = f.big
    f.name:ClearAllPoints(); f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
    f.name:SetWidth(big and (w * 0.55) or (w - 12))
    f.name:SetFont(NS.get("look", "font") == "game" and NS.font() or NS.kit.BOLD, big and 12 or 10, "")
    f.htext:ClearAllPoints(); f.htext:SetPoint("RIGHT", f.health, "RIGHT", -6, 0); f.htext:SetWidth(w * 0.4)
    f.htext:SetShown(big)
    f.level:ClearAllPoints(); f.level:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 4, 2)
    f.level:SetShown(big and f.showLevel() and true or false)
    if f.afterLayout then f.afterLayout(f) end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
  UF.update(f)
end
function UF.update(f)
  local unit = f.unit
  if not NS.V(UnitExists, unit) then return end
  local name = NS.V(UnitName, unit)
  f.name:SetText(name or "")
  local lv = NS.V(UnitLevel, unit)
  f.level:SetText(lv and (lv < 0 and "??" or tostring(lv)) or "")
  local r, g, b
  if NS.V(UnitIsConnected, unit) == false then r, g, b = 0.5, 0.5, 0.5 else r, g, b = UF.colour(unit) end
  f.health:Paint(r, g, b)
  local max, cur = NS.raw(UnitHealthMax, unit), NS.raw(UnitHealth, unit)
  if max ~= nil then pcall(f.health.SetMinMaxValues, f.health, 0, max) end
  if cur ~= nil then pcall(f.health.SetValue, f.health, cur) end
  UF.healthText(f.htext, unit, f.hmode())
  if f.lead then f.lead:SetShown(NS.V(UnitIsGroupLeader, unit) and true or false) end
  if f.auraRow then UF.auraUpdate(f) end
  if f.power:IsShown() then
    local pr, pg, pb = UF.powerColour(unit)
    f.power:Paint(pr, pg, pb)
    local pmax, pcur = NS.raw(UnitPowerMax, unit), NS.raw(UnitPower, unit)
    if pmax ~= nil then pcall(f.power.SetMinMaxValues, f.power, 0, pmax) end
    if pcur ~= nil then pcall(f.power.SetValue, f.power, pcur) end
  end
end
function UF.onEvent(f, e, u)
  if e == "UNIT_AURA" then if f.auraRow then UF.auraUpdate(f) end
  elseif e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then
    local max, cur = NS.raw(UnitHealthMax, f.unit), NS.raw(UnitHealth, f.unit)
    if max ~= nil then pcall(f.health.SetMinMaxValues, f.health, 0, max) end
    if cur ~= nil then pcall(f.health.SetValue, f.health, cur) end
    UF.healthText(f.htext, f.unit, f.hmode())
  elseif e == "UNIT_POWER_UPDATE" or e == "UNIT_MAXPOWER" then
    if f.power:IsShown() then
      local pmax, pcur = NS.raw(UnitPowerMax, f.unit), NS.raw(UnitPower, f.unit)
      if pmax ~= nil then pcall(f.power.SetMinMaxValues, f.power, 0, pmax) end
      if pcur ~= nil then pcall(f.power.SetValue, f.power, pcur) end
    end
  else UF.update(f) end
end
function UF.updateAll() for _, f in pairs(UF.frames) do UF.update(f) end end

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
-- one aura of a unit: {icon, count, kind, duration, expires, aid, index}, or nil past the last. The modern call first,
-- the older one if this client lacks it.
function UF.readAura(unit, i, filter)
  local get = NS.api("UnitAuras", "GetAuraDataByIndex")
  if get then
    local a = NS.raw(get, unit, i, filter)
    if type(a) ~= "table" then return nil end
    local r = {}
    pcall(function()
      r.icon, r.count, r.kind = a.icon, a.applications, a.dispelName
      r.duration, r.expires, r.aid = a.duration, a.expirationTime, a.auraInstanceID
    end)
    if r.icon == nil then return nil end
    r.index = i
    return r
  end
  local name, icon, count, kind, duration, expires = NS.raw(rawget(_G, "UnitAura"), unit, i, filter)
  if name == nil then return nil end
  return {icon = icon, count = count, kind = kind, duration = duration, expires = expires, index = i}
end
local function plain(v) return v ~= nil and not NS.issecret(v) end
function UF.showAura(b, a, harm, filter, size)
  b:SetSize(size, size)
  pcall(b.icon.SetTexture, b.icon, a.icon)
  b.aid, b.index, b.filter, b.harm = a.aid or false, a.index, filter, harm
  local c = harm and {0.8, 0.1, 0.1} or {0, 0, 0}
  if harm and plain(a.kind) and UF.DEBUFF_COLOUR[a.kind] then c = UF.DEBUFF_COLOUR[a.kind] end
  b.edge:SetColorTexture(c[1], c[2], c[3], 1)
  if plain(a.count) and type(a.count) == "number" and a.count > 1 then b.count:SetText(tostring(a.count)) else b.count:SetText("") end
  local cdShown = false
  if plain(a.duration) and plain(a.expires) and type(a.duration) == "number" and a.duration > 0 then
    cdShown = pcall(b.cd.SetCooldown, b.cd, a.expires - a.duration, a.duration)
  elseif a.aid and not plain(a.duration) then
    -- hidden timer: the game's own duration object, where this client has one
    local dur = NS.api("UnitAuras", "GetAuraDuration")
    local obj = dur and NS.raw(dur, b.f.unit, a.aid)
    if obj ~= nil and b.cd.SetCooldownFromDurationObject then cdShown = pcall(b.cd.SetCooldownFromDurationObject, b.cd, obj) end
  end
  if not cdShown and b.cd.Clear then b.cd:Clear() end
  b:Show()
end
-- fill the row from the unit's auras (the frame's own settings say which)
function UF.auraUpdate(f)
  local o, icons = f.auraOpts, f.auraIcons
  if not (o and icons) then return end
  local max = o.max or UF.MAX_AURAS
  local _, h = f.dims()
  local big, small = math.max(14, h - 10), math.max(12, math.floor((h - 10) * 0.7))
  if o.side and o.side() == "inside" then big = math.max(10, math.floor(h * 0.42)); small = big end
  local n = 0
  local exists = NS.V(UnitExists, f.unit)
  local function fill(filter, harm, size)
    local got = 0
    for i = 1, 40 do
      if got >= max then break end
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
  f.bar = NS.makeBar(f)
  f.bar:SetPoint("TOPLEFT", 2, -2); f.bar:SetPoint("BOTTOMRIGHT", -2, 2)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.over = CreateFrame("Frame", nil, f); f.over:SetAllPoints(); f.over:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
  f.spell = NS.unitText(f.over, own and 11 or 9)
  f.spell:SetPoint("LEFT", f.bar, "LEFT", 6, 0)
  f.time = NS.unitText(f.over, own and 11 or 9)
  f.time:SetPoint("RIGHT", f.bar, "RIGHT", -6, 0); f.time:SetJustifyH("RIGHT")
  f:Hide()
  f.own, f.casting, f.fade, f.off, f.channel = own, false, false, false, false
  if own then
    f:SetSize(UF.CAST[1], UF.CAST[2])
    f.icon:SetSize(UF.CAST[2], UF.CAST[2]); f.icon:SetPoint("RIGHT", f, "LEFT", -4, 0)
    NS.scaleFrame(f)
    NS.mover.add(f, id, L["Cast bar"], "unitframes", {shown = function() return NS.get("unitframes", "cast") end})
  else
    f:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -3); f:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -3)
    f:SetHeight(12)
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
function UF.castStart(f, channel)
  local fn = channel and UnitChannelInfo or UnitCastingInfo
  local name, text, tex, s, e = NS.V(fn, f.unit)
  if not (name and s and e) then f:Hide(); return false end
  f.start, f.stop, f.channel = s / 1000, e / 1000, channel
  f.spell:SetText(text or name)
  if tex then f.icon:SetTexture(tex) end
  local c = NS.kit.C.line
  f.bar:Paint(c[1], c[2], c[3])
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
local function shownIf(key) return function() return NS.get("unitframes", key) end end
NS.module("unitframes", {name = "Unit frames", order = 1, other = {"UnitFrame"},
  enable = function()
    UF.make("player", "player", "Player", {sizeKey = "playerSize"})
    UF.make("target", "target", "Target", {sizeKey = "targetSize"})
    UF.make("targettarget", "tot", "Target of target", {dims = UF.TOT, small = true, noPower = true, shown = shownIf("tot")})
    UF.make("focus", "focus", "Focus", {dims = UF.FOCUS, shown = shownIf("focus")})
    UF.make("pet", "pet", "Pet", {dims = UF.PET, small = true, shown = shownIf("pet")})
    UF.cast = UF.castBar("player", "castbar")
    UF.tcast = UF.castBar("target", "targetcast", UF.frames.target)
    UF.fcast = UF.castBar("focus", "focuscast", UF.frames.focus)
    local orig = UF.castStart
    UF.castStart = function(f, ch) if f.off then f:Hide(); return false end return orig(f, ch) end
    for _, n in ipairs(UF.GAME) do NS.hideGame(n) end
    UF.setCast()
    for _, id in ipairs({"tot", "focus", "pet"}) do UF.setWatch(id) end
    local show = function() return NS.get("unitframes", "show") end
    NS.fader.add(UF.frames.player, show)
    NS.fader.add(UF.frames.pet, show)
    NS.on("PLAYER_TARGET_CHANGED", targetChanged)
    NS.on("UNIT_TARGET", function(u) if u == "target" then targetChanged() end end)
    NS.on("PLAYER_FOCUS_CHANGED", function() local f = UF.frames.focus; if f and f:IsShown() then UF.update(f) end end)
    NS.on("UNIT_PET", function(u) local f = UF.frames.pet; if u == "player" and f and f:IsShown() then UF.update(f) end end)
    NS.on("PLAYER_ENTERING_WORLD", UF.updateAll)
    NS.LK.tick("bui-tot", 0.25, totTick)
    UF.on = true
  end,
  disable = function()
    for _, n in ipairs(UF.GAME) do NS.giveBack(n) end
    for _, n in ipairs(UF.GAME_CAST) do NS.giveBack(n) end
    for _, n in pairs(UF.GAME_OWN) do NS.giveBack(n) end
    NS.LK.untick("bui-tot")
  end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "unitframes" or not UF.on then return end
  if key == "playerSize" or key == "targetSize" or key == "power" or key == "level" then
    for _, f in pairs(UF.frames) do UF.layout(f) end
  elseif key == "tot" or key == "pet" then UF.setWatch(key)
  elseif key == "focus" then UF.setWatch(key); UF.setCast()
  elseif key == "cast" or key == "targetCast" then UF.setCast()
  else UF.updateAll() end
end)
