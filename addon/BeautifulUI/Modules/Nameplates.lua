-- Leon's Beautiful UI: nameplates (1.5). A slim plate in the Soft Slate look on each of the game's nameplates: a
-- health bar in the unit's colour (or its threat colour in a fight), the name above it, health text, a cast bar
-- under it, your own debuffs above it and the raid marker beside it. The game's own plate stays where it is (it still
-- takes the clicks and does the stacking); only its look fades out, and it comes back when the part is off.
-- Plates are reused by the game for different units, so each of ours is bound to whichever unit its plate shows now
-- (NAME_PLATE_UNIT_ADDED / _REMOVED), and the module's events find it by unit (NP.byUnit).
-- Plates the game keeps to itself (friendly plates in dungeons) can't be read or restyled by addons: they're left as
-- the game draws them.
-- Hidden values: health may be hidden in combat; it goes straight to the bar and the game's own formatting.
local _, NS = ...
NS = NS or {}
local NP = {on = false, plates = {}, byUnit = {}, count = 0}
NS.plates = NP
-- the health bar's width and height for each size
NP.SIZE = {S = {110, 8}, M = {140, 11}, L = {170, 14}}
NP.MAX_DEBUFFS = 4
NP.THREAT = {red = {0.9, 0.2, 0.2}, orange = {1, 0.55, 0.1}, green = {0.25, 0.8, 0.35}}
local MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

-- ---------------------------------------------------------------- one plate
function NP.make(plate)
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Frame", nil, plate)
  f.unit, f.plate, f.debuffs, f.isTarget, f.auraCount = false, plate, {}, false, 0
  f:SetPoint("CENTER", plate, "CENTER", 0, 0)
  f.body = CreateFrame("Frame", nil, f)
  K.dress(f.body, C.card, 0.9, C.edge, 4)
  f.health = NS.makeBar(f.body)
  f.health:SetPoint("TOPLEFT", 1, -1); f.health:SetPoint("BOTTOMRIGHT", -1, 1)
  f.over = CreateFrame("Frame", nil, f)
  f.over:SetAllPoints(f.body)
  f.over:SetFrameLevel((f.body:GetFrameLevel() or 1) + 3)
  f.name = NS.unitText(f, 10, true)
  f.name:SetPoint("BOTTOMLEFT", f.body, "TOPLEFT", 1, 2)
  f.htext = NS.unitText(f.over, 9)
  f.htext:SetPoint("RIGHT", f.body, "RIGHT", -3, 0)
  f.htext:SetJustifyH("RIGHT")
  f.mark = f.over:CreateTexture(nil, "OVERLAY")
  f.mark:SetSize(16, 16)
  f.mark:SetPoint("RIGHT", f.body, "LEFT", -4, 0)
  f.mark:SetTexture(MARKS)
  f.mark:Hide()
  -- the cast bar under the plate: the unit frames' own cast bar, fed by this module's events (the unit changes)
  f.cast = NS.uf.castBar("player", nil, f.body)
  if f.cast.UnregisterAllEvents then f.cast:UnregisterAllEvents() end
  f.cast.events = nil
  f.cast:ClearAllPoints()
  f.cast:SetPoint("TOPLEFT", f.body, "BOTTOMLEFT", 0, -2); f.cast:SetPoint("TOPRIGHT", f.body, "BOTTOMRIGHT", 0, -2)
  f.cast:SetHeight(8)
  -- your debuffs on it, in a row above the name
  for i = 1, NP.MAX_DEBUFFS do f.debuffs[i] = NS.uf.auraIcon(f, f) end
  NP.layout(f)
  return f
end
function NP.layout(f)
  local s = NP.SIZE[NS.get("nameplates", "size")] or NP.SIZE.M
  f:SetSize(s[1], s[2] + 14)
  f.body:ClearAllPoints()
  f.body:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
  f.body:SetSize(s[1], s[2])
  f.name:SetWidth(s[1] - 2)
  f.htext:SetShown(s[2] >= 10 and NS.get("nameplates", "healthText") ~= "none")
end

-- ---------------------------------------------------------------- colours
-- a player's class colour (Class colours on), else friend or foe; grey when someone else tapped it
function NP.baseColour(unit)
  if NS.V(UnitIsPlayer, unit) and NS.get("nameplates", "classColours") then
    local _, token = NS.V(UnitClass, unit)
    local c = token and (rawget(_G, "CUSTOM_CLASS_COLORS") or rawget(_G, "RAID_CLASS_COLORS") or {})[token]
    if c then return c.r, c.g, c.b end
  end
  if NS.V(UnitIsTapDenied, unit) then return 0.55, 0.55, 0.55 end
  local re = NS.V(UnitReaction, unit, "player")
  local fc = re and rawget(_G, "FACTION_BAR_COLORS") and FACTION_BAR_COLORS[re]
  if fc then return fc.r, fc.g, fc.b end
  if re and re <= 3 then return 0.85, 0.25, 0.25 elseif re == 4 then return 0.9, 0.8, 0.3 end
  return 0.3, 0.8, 0.35
end
-- the role threat colours follow: Tank, Damage or healer, or By your spec (the spec's role; damage when unknown)
function NP.role()
  local mode = NS.get("nameplates", "threat")
  if mode ~= "auto" then return mode end
  local spec = NS.V(rawget(_G, "GetSpecialization"))
  local role = spec and NS.V(rawget(_G, "GetSpecializationRole"), spec)
  return role == "TANK" and "tank" or "dps"
end
-- a creature in a fight, by your threat on it. Damage or healer: red when it's on you, orange when you're about to
-- pull it. Tank: green while you hold it, orange when you're losing it, red when it's on someone else.
-- nil: no threat colour (out of a fight, a player, or the game hides it)
function NP.threatColour(unit)
  local role = NP.role()
  if role == "off" or NS.V(UnitIsPlayer, unit) then return nil end
  local s = NS.V(rawget(_G, "UnitThreatSituation"), "player", unit)
  local T = NP.THREAT
  if role == "tank" then
    if s == 3 then return T.green end
    if s == 2 then return T.orange end
    if NS.V(UnitAffectingCombat, unit) and NS.V(UnitCanAttack, "player", unit) then return T.red end
    return nil
  end
  if type(s) ~= "number" then return nil end
  if s >= 2 then return T.red end
  if s == 1 then return T.orange end
  return nil
end
function NP.colour(unit)
  local t = NP.threatColour(unit)
  if t then return t[1], t[2], t[3] end
  return NP.baseColour(unit)
end

-- ---------------------------------------------------------------- what a plate shows
function NP.health(f)
  local u = f.unit
  local max, cur = NS.raw(UnitHealthMax, u), NS.raw(UnitHealth, u)
  if max ~= nil then pcall(f.health.SetMinMaxValues, f.health, 0, max) end
  if cur ~= nil then pcall(f.health.SetValue, f.health, cur) end
  if f.htext:IsShown() then NS.uf.healthText(f.htext, u, NS.get("nameplates", "healthText")) end
end
function NP.paint(f)
  local r, g, b = NP.colour(f.unit)
  f.health:Paint(r, g, b)
  if NS.V(UnitIsPlayer, f.unit) then f.name:SetTextColor(r, g, b) else f.name:SetTextColor(1, 1, 1) end
end
function NP.marker(f)
  local i = NS.V(rawget(_G, "GetRaidTargetIndex"), f.unit)
  if type(i) == "number" and i > 0 and i <= 8 then
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    f.mark:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    f.mark:Show()
  else f.mark:Hide() end
end
-- your own debuffs on it, in the game's order, up to four, in a row above the name
function NP.auras(f)
  local n = 0
  if NS.get("nameplates", "debuffs") and NS.V(UnitCanAttack, "player", f.unit) then
    for i = 1, 40 do
      if n >= NP.MAX_DEBUFFS then break end
      local a = NS.uf.readAura(f.unit, i, "HARMFUL|PLAYER")
      if not a then break end
      n = n + 1
      NS.uf.showAura(f.debuffs[n], a, true, "HARMFUL|PLAYER", 18)
    end
  end
  for i = n + 1, NP.MAX_DEBUFFS do f.debuffs[i]:Hide() end
  local prev
  for i = 1, n do
    local b = f.debuffs[i]
    b:ClearAllPoints()
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("BOTTOMLEFT", f.body, "TOPLEFT", 0, 16) end
    prev = b
  end
  f.auraCount = n
end
-- your target's plate is edged in your theme's colour; the others fade a little while you have one (Fade the others)
function NP.target(f)
  local K = NS.kit
  local isT = NS.V(UnitIsUnit, f.unit, "target") and true or false
  local c = isT and K.C.line or K.C.edge
  if f.body.edge then f.body.edge:SetColorTexture(c[1], c[2], c[3], 1) end
  local fade = NS.get("nameplates", "fade") and NS.V(UnitExists, "target") and not isT
  f:SetAlpha(fade and 0.6 or 1)
  f.isTarget = isT
end
function NP.cast(f)
  local cb = f.cast
  if NS.get("nameplates", "cast") and (NS.uf.castStart(cb, false) or NS.uf.castStart(cb, true)) then return end
  cb.casting = false
  cb:Hide()
end
function NP.update(f)
  if not f.unit then return end
  f.name:SetText(NS.V(UnitName, f.unit) or "")
  NP.paint(f)
  NP.health(f)
  NP.marker(f)
  NP.auras(f)
  NP.target(f)
  NP.cast(f)
end

-- ---------------------------------------------------------------- the game's plates
-- the game's own plates for friends in dungeons are off limits to addons: those come back nil and are left alone
function NP.plateOf(unit)
  local get = NS.api("NamePlate", "GetNamePlateForUnit")
  local plate = get and NS.V(get, unit)
  return type(plate) == "table" and plate or nil
end
-- friendly plates join only with Friendly plates on
function NP.wanted(unit)
  if NS.get("nameplates", "friendly") then return true end
  return NS.V(UnitCanAttack, "player", unit) and true or false
end
-- the game's own look on a plate fades out (alpha only: its frames keep working), and back when ours isn't on it
function NP.fadeGame(plate, on)
  local uf = rawget(plate, "UnitFrame")
  if type(uf) == "table" and uf.SetAlpha then uf:SetAlpha(on and 0 or 1) end
end
function NP.added(unit)
  local plate = NP.plateOf(unit)
  -- your own plate (the game's personal resource display) stays the game's
  if not plate or NS.V(UnitIsUnit, unit, "player") then return end
  local f = NP.plates[plate]
  if not f then
    f = NP.make(plate)
    NP.plates[plate] = f
    NP.count = NP.count + 1
  end
  if f.unit and NP.byUnit[f.unit] == f then NP.byUnit[f.unit] = nil end
  if not NP.wanted(unit) then f.unit = false; f:Hide(); NP.fadeGame(plate, false); return end
  f.unit, f.cast.unit = unit, unit
  NP.byUnit[unit] = f
  NP.fadeGame(plate, true)
  f:Show()
  NP.update(f)
end
function NP.removed(unit)
  local f = NP.byUnit[unit]
  if not f then return end
  NP.byUnit[unit] = nil
  f.unit = false
  f.cast.casting = false
  f.cast:Hide()
  f:Hide()
end
-- after a setting changes, and at the start: every plate on screen again (one may join or leave with Friendly plates)
function NP.rebind()
  for _, f in pairs(NP.plates) do NP.layout(f) end
  local get = NS.api("NamePlate", "GetNamePlates")
  local all = get and NS.V(get)
  local units = {}
  for _, f in pairs(NP.plates) do if f.unit then units[f.unit] = true end end
  if type(all) == "table" then
    for _, plate in ipairs(all) do
      local u = rawget(plate, "namePlateUnitToken")
      if type(u) == "string" then units[u] = true end
    end
  end
  for u in pairs(units) do NP.added(u) end
end

-- ---------------------------------------------------------------- events
NP.CAST = {UNIT_SPELLCAST_START = 1, UNIT_SPELLCAST_STOP = 1, UNIT_SPELLCAST_FAILED = 1, UNIT_SPELLCAST_INTERRUPTED = 1,
  UNIT_SPELLCAST_DELAYED = 1, UNIT_SPELLCAST_CHANNEL_START = 1, UNIT_SPELLCAST_CHANNEL_UPDATE = 1, UNIT_SPELLCAST_CHANNEL_STOP = 1}
NP.PAINT = {UNIT_THREAT_SITUATION_UPDATE = 1, UNIT_THREAT_LIST_UPDATE = 1, UNIT_FACTION = 1, UNIT_FLAGS = 1}
function NP.onUnit(e, unit)
  local f = NP.byUnit[unit]
  if not f then return end
  if e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then NP.health(f)
  elseif e == "UNIT_AURA" then NP.auras(f)
  elseif NP.PAINT[e] then NP.paint(f)
  elseif e == "UNIT_NAME_UPDATE" then f.name:SetText(NS.V(UnitName, unit) or "")
  elseif NP.CAST[e] then if NS.get("nameplates", "cast") then NS.uf.castEvent(f.cast, e) end end
end
function NP.each(fn) for _, f in pairs(NP.byUnit) do fn(f) end end

NS.module("nameplates", {name = "Nameplates", order = 9, other = {"Nameplate"},
  enable = function()
    NP.on = true
    NS.on("NAME_PLATE_UNIT_ADDED", function(u) if NP.on then NP.added(u) end end)
    NS.on("NAME_PLATE_UNIT_REMOVED", function(u) if NP.on then NP.removed(u) end end)
    for _, e in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_AURA", "UNIT_NAME_UPDATE"}) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    for e in pairs(NP.PAINT) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    for e in pairs(NP.CAST) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    NS.on("PLAYER_TARGET_CHANGED", function() NP.each(NP.target) end)
    NS.on("RAID_TARGET_UPDATE", function() NP.each(NP.marker) end)
    NS.on("PLAYER_REGEN_ENABLED", function() NP.each(NP.paint) end)
    NP.rebind()
  end,
  disable = function() NP.on = false end,
})
NS.on("BUI_SET", function(mod)
  if mod == "nameplates" and NP.on then NP.rebind() end
end)
