-- Leon's Beautiful UI: nameplates (1.5). A slim plate in the Soft Slate look on each of the game's nameplates: a
-- health bar in the unit's colour (or its threat colour in a fight), the name above it, health text, a cast bar
-- under it, your own debuffs above it and the raid marker beside it. The game's own plate stays where it is (it still
-- takes the clicks and does the stacking); only its look fades out, and it comes back when the part is off.
-- Plates are reused by the game for different units, so each of ours is bound to whichever unit its plate shows now
-- (NAME_PLATE_UNIT_ADDED / _REMOVED), and the module's events find it by unit (NP.byUnit).
-- Plates the game keeps to itself (friendly plates in dungeons and raids) can't be read or restyled by addons: those
-- follow the game's own nameplate settings, size and font, which NP.gameSet, gameSize and gameFonts set to match.
-- Hidden values: health may be hidden in combat; it goes straight to the bar and the game's own formatting.
local _, NS = ...
NS = NS or {}
local NP = {on = false, plates = {}, byUnit = {}, count = 0}
NS.plates = NP
-- the health bar's width and height for each size
NP.SIZE = {S = {110, 8}, M = {140, 11}, L = {170, 14}}
NP.MAX_DEBUFFS = 4
-- (1.70) someone in your group (Group members: Health bar): an enemy's plate, a step slimmer, for each size
NP.MATE = {S = {90, 6}, M = {110, 8}, L = {140, 10}}
NP.THREAT = {red = {0.9, 0.2, 0.2}, orange = {1, 0.55, 0.1}, green = {0.25, 0.8, 0.35}, yellow = {1, 0.85, 0.2},
  blue = {0.35, 0.6, 1}}
-- (1.40) each threat state's colour, and the states that flash the plate when it turns to them
NP.STATE = {secure = "green", losing = "orange", gaining = "yellow", cotank = "blue", lost = "red", close = "orange", aggro = "red"}
NP.ALARM = {tank = {losing = true, lost = true}, dps = {aggro = true}}
NP.FLASH = 1.5
-- a tank's stance or form: the role when the game gives no spec role
NP.TANK_AURAS = {25780, 71, 5487, 9634}
-- (1.33) picking out the pack: a casting plate grows by CAST_GROW; casters' names, elites' edges, the purge glow
NP.CAST_GROW = 1.15
NP.CASTER = {0.72, 0.55, 1}
NP.ELITE = {elite = true, rareelite = true, worldboss = true}
NP.PURGE = {0.35, 0.75, 1}
-- classes that can take a magic buff off an enemy (a stealable buff counts for anyone the game says can steal it)
NP.PURGERS = {PRIEST = true, SHAMAN = true, WARLOCK = true, MAGE = true}
local MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

-- ---------------------------------------------------------------- one plate
function NP.make(plate)
  local K = NS.kit
  local C = K.C
  local f = CreateFrame("Frame", nil, plate)
  f.unit, f.plate, f.debuffs, f.isTarget, f.auraCount, f.nameOnly, f.mate = false, plate, {}, false, 0, false, false
  f:SetPoint("CENTER", plate, "CENTER", 0, 0)
  f.body = CreateFrame("Frame", nil, f)
  K.dress(f.body, C.card, 0.9, C.edge, 4)
  f.health = NS.makeBar(f.body)
  f.health:SetPoint("TOPLEFT", 1, -1); f.health:SetPoint("BOTTOMRIGHT", -1, 1)
  f.over = CreateFrame("Frame", nil, f)
  f.over:SetAllPoints(f.body)
  f.over:SetFrameLevel((f.body:GetFrameLevel() or 1) + 3)
  f.name = NS.unitText(f, 12, true)
  f.rank = NS.unitText(f, 14, true)
  f.rank:SetPoint("BOTTOMRIGHT", f.body, "TOPRIGHT", -1, 2)
  f.rank:Hide()
  f.guild = NS.unitText(f, 9)
  f.guild:SetTextColor(.8, .88, .94)
  f.guild:Hide()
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
  f.cast:SetHeight(16)
  f.cast.spell:SetPoint("RIGHT", f.cast.time, "LEFT", -3, 0)
  f.cast.spell:SetJustifyH("LEFT")
  f.cast.spell:SetWordWrap(false)
  -- your debuffs on it, in a row above the name
  for i = 1, NP.MAX_DEBUFFS do f.debuffs[i] = NS.uf.auraIcon(f, f) end
  -- (1.33) a buff you can purge: its icon right of the plate, and a soft glow round the plate
  f.purge = NS.uf.auraIcon(f, f)
  f.purge:SetPoint("LEFT", f.body, "RIGHT", 4, 0)
  f.glow = f:CreateTexture(nil, "BACKGROUND")
  f.glow:SetPoint("TOPLEFT", f.body, "TOPLEFT", -3, 3); f.glow:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 3, -3)
  f.glow:SetColorTexture(NP.PURGE[1], NP.PURGE[2], NP.PURGE[3], 0.45)
  f.glow:Hide()
  -- (1.40) the threat alarm: a red glow that pulses round the plate for a moment when you lose a creature (or pull one)
  f.alarm = f:CreateTexture(nil, "BACKGROUND")
  f.alarm:SetPoint("TOPLEFT", f.body, "TOPLEFT", -4, 4); f.alarm:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 4, -4)
  f.alarm:SetColorTexture(NP.THREAT.red[1], NP.THREAT.red[2], NP.THREAT.red[3], 0.7)
  f.alarm:Hide()
  f.threat, f.flashUntil = false, false
  f.purgeable, f.elite, f.caster, f.level = false, false, false, f:GetFrameLevel() or 1
  NP.layout(f)
  return f
end
function NP.layout(f)
  local sizes = f.mate and NP.MATE or NP.SIZE
  local s = sizes[NS.get("nameplates", "size")] or sizes.M
  f:SetSize(s[1], s[2] + 14)
  f.body:ClearAllPoints()
  f.body:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
  f.body:SetSize(s[1], s[2])
  local width = f.unit and NS.V(UnitIsPlayer, f.unit) and math.max(224, s[1]) or s[1] - 2
  f.name:SetWidth(width - (f.rank:IsShown() and 24 or 0))
  f.guild:SetWidth(width)
  f.guild:ClearAllPoints()
  local align = f.nameOnly and "CENTER" or "LEFT"
  f.guild:SetJustifyH(align)
  f.guild:SetPoint("TOP", f.name, "BOTTOM", 0, -1)
  local offset = f.guild:IsShown() and 14 or 2
  -- (1.36.1) friends get their name only, so a city isn't a wall of bars; enemies get the whole plate
  f.body:SetShown(not f.nameOnly)
  f.name:ClearAllPoints()
  if f.nameOnly then f.name:SetPoint("BOTTOM", f, "BOTTOM", 0, offset); f.name:SetJustifyH("CENTER")
  else f.name:SetPoint("BOTTOMLEFT", f.body, "TOPLEFT", 1, offset); f.name:SetJustifyH("LEFT") end
  -- (1.38.2) a name-only plate has no health text either (it sat on top of the name)
  f.htext:SetShown(not f.nameOnly and s[2] >= 10 and NS.get("nameplates", "healthText") ~= "none")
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
  if role == "TANK" or NS.V(rawget(_G, "UnitGroupRolesAssigned"), "player") == "TANK" then return "tank" end
  if role == nil and NP.tankAura() then return "tank" end
  return "dps"
end
-- (1.40) Righteous Fury, Defensive Stance, Bear or Dire Bear Form on you
function NP.tankAura()
  local get = NS.api("UnitAuras", "GetPlayerAuraBySpellID")
  if not get then return false end
  for _, id in ipairs(NP.TANK_AURAS) do if NS.V(get, id) then return true end end
  return false
end
-- Some clients report roles only on the roster token, not nameplateNtarget.
local function groupRole(t)
  if NS.V(rawget(_G, "GetPartyAssignment"), "MAINTANK", t) then return "TANK" end
  local r = NS.V(rawget(_G, "UnitGroupRolesAssigned"), t)
  if r == "TANK" or r == "HEALER" or r == "DAMAGER" then return r end
end

local function targetRole(unit)
  local t = unit .. "target"
  if not NS.V(UnitExists, t) then return end
  if NS.V(UnitIsUnit, t, "player") then return "self" end
  local r = groupRole(t)
  if r then return r end
  local index = NS.V(rawget(_G, "UnitInRaid"), t)
  if type(index) == "number" and index > 0 then
    r = groupRole("raid" .. index)
    if r then return r end
  end
  for i = 1, 4 do
    local token = "party" .. i
    if NS.V(UnitIsUnit, t, token) then return groupRole(token) end
  end
end

-- Some enemies expose no target token. A party member with tanking threat
-- still identifies the holder, even if the player has no threat entry.
local function victim(unit)
  local role = targetRole(unit)
  if role then return role end
  local threat = rawget(_G, "UnitThreatSituation")
  for i = 1, 4 do
    local token = "party" .. i
    if NS.V(UnitExists, token) then
      local status = NS.V(threat, token, unit)
      if type(status) == "number" and status >= 2 then return groupRole(token) end
    end
  end
end

function NP.threatState(unit)
  local role = NP.role()
  if role == "off" or NS.V(UnitIsPlayer, unit) then return nil end
  local s = NS.V(rawget(_G, "UnitThreatSituation"), "player", unit)
  if type(s) == "number" and s >= 2 then
    if role ~= "tank" then return "aggro" end
    return s == 3 and "secure" or "losing"
  end
  if NS.V(UnitAffectingCombat, unit) and NS.V(UnitCanAttack, "player", unit) then
    local who = victim(unit)
    if who == "self" then return role == "tank" and "secure" or "aggro" end
    if who == "TANK" then return "cotank" end
    if who == "HEALER" or who == "DAMAGER" or (role == "tank" and s ~= 1) then return "lost" end
  end
  if s == 1 then return role == "tank" and "gaining" or "close" end
end
function NP.threatColour(unit)
  local st = NP.threatState(unit)
  return st and NP.THREAT[NP.STATE[st]] or nil
end
-- (1.40) a plate that turns to an alarm state (from any other in the fight) flashes for NP.FLASH seconds
function NP.threatChange(f)
  local st = NP.threatState(f.unit) or false
  if st ~= f.threat then
    local alarm = NP.ALARM[NP.role()]
    if st and f.threat and alarm and alarm[st] then f.flashUntil = ((GetTime and GetTime()) or 0) + NP.FLASH end
    f.threat = st
  end
end
function NP.flash(f, now)
  local on = f.flashUntil and now < f.flashUntil
  if on then f.alarm:SetAlpha(0.35 + 0.65 * math.abs(math.sin(now * 8))); f.alarm:Show()
  elseif f.flashUntil then f.flashUntil = false; f.alarm:Hide() end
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
  if f.htext:IsShown() then
    -- (1.36.1) no numbers at full health: they only matter once it drops
    local vc, vm = NS.V(UnitHealth, u), NS.V(UnitHealthMax, u)
    if type(vc) == "number" and type(vm) == "number" and vm > 0 and vc >= vm then f.htext:SetText("")
    else NS.uf.healthText(f.htext, u, NS.get("nameplates", "healthText")) end
  end
end
function NP.paint(f)
  NP.threatChange(f)
  local colour = NP.THREAT[NP.STATE[f.threat]]
  local r, g, b
  if colour then r, g, b = colour[1], colour[2], colour[3] else r, g, b = NP.baseColour(f.unit) end
  f.health:Paint(r, g, b)
  NP.kind(f)
  if NS.V(UnitIsPlayer, f.unit) then f.name:SetTextColor(r, g, b)
  elseif f.caster then f.name:SetTextColor(NP.CASTER[1], NP.CASTER[2], NP.CASTER[3])
  else f.name:SetTextColor(1, 1, 1) end
end
-- (1.33) Casters and elites: a creature with mana is a caster, an elite (rare elite, boss) gets a gold edge
function NP.kind(f)
  local on = NS.get("nameplates", "kinds") and not NS.V(UnitIsPlayer, f.unit)
  local c = on and NS.V(UnitClassification, f.unit)
  f.elite = (on and NP.ELITE[c]) and true or false
  local rare = c == "rare" or c == "rareelite"
  local symbol = c == "rareelite" and "*+" or rare and "*" or f.elite and "+" or ""
  f.rank:SetText(symbol)
  if rare then f.rank:SetTextColor(.72, .88, 1) else f.rank:SetTextColor(1, .8, .15) end
  local show = symbol ~= "" and not f.nameOnly
  if f.rank:IsShown() ~= show then f.rank:SetShown(show); NP.layout(f) end
  local pt, pm = nil, nil
  if on then pt = NS.V(UnitPowerType, f.unit); pm = NS.V(UnitPowerMax, f.unit, 0) end
  f.caster = (pt == 0 and type(pm) == "number" and pm > 0) and true or false
end
function NP.marker(f)
  local i = NS.V(rawget(_G, "GetRaidTargetIndex"), f.unit)
  -- (1.69) a group member's name stands alone, with nothing beside it
  if type(i) == "number" and i > 0 and i <= 8 and not (f.mate and f.nameOnly) then
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    f.mark:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    f.mark:Show()
  else f.mark:Hide() end
end
-- your own debuffs on it, in the game's order, up to four, in a row above the name
-- Target and focus may receive combat updates before the plate token.
function NP.alias(unit)
  if NS.V(UnitIsUnit, unit, "target") then return "target" end
  if NS.V(UnitIsUnit, unit, "focus") then return "focus" end
end
local personal = "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY"
local harmful = "HARMFUL|INCLUDE_NAME_PLATE_ONLY" -- (1.71) on your group: whoever put it there
local function initEffect(button)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexCoord(.08, .92, .08, .92)
  button:SetIcon(icon)
  local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  cd:SetAllPoints()
  cd:EnableMouse(false)
  button:SetDurationCooldown(cd)
  local count = NS.unitText(button, 10)
  count:SetPoint("BOTTOMRIGHT", -1, 1)
  button:SetApplicationCount(count, {})
end

-- A client-managed row can still render effects when no icon data reaches Lua.
-- Keep one per reusable plate, and never display both renderers together.
-- (1.71) A plate reused between an enemy and your group has a row for each filter; the one not in use stays hidden.
local function nativeEffects(f, enabled, below, filter)
  filter = filter or personal
  if enabled and (rawget(f, "rowFilter") or personal) ~= filter then
    local rows = rawget(f, "rows") or {}
    rows[rawget(f, "rowFilter") or personal] = rawget(f, "personalRow")
    if rawget(f, "personalRow") then f.personalRow:Hide() end
    f.rows, f.rowFilter, f.personalRow = rows, filter, rows[filter]
    f.rowUnit, f.rowBelow, f.rowRetry = false, nil, false
  end
  local row = rawget(f, "personalRow")
  if not enabled then
    if row then row:Hide() end
    return
  end
  if row == false or (rawget(f, "rowRetry") and NS.LK.inCombat()) then return end
  -- A recycled plate can now represent a different enemy. Wait for the
  -- existing regen refresh before creating or rebinding a native row.
  if NS.LK.inCombat() and (not row or rawget(f, "rowUnit") ~= f.unit) then
    if row then row:Hide() end
    return
  end
  f.rowRetry = false
  local ok = pcall(function()
    if not row then
      row = CreateFrame("AuraContainer", nil, f, "CustomAuraContainerTemplate")
      row:SetSize(1, 1)
      row:SetPoint("BOTTOMLEFT", f.name, "TOPLEFT", -1, 4)
      row:AddAuraGroup("personal", filter, {
        maxFrameCount = NP.MAX_DEBUFFS, initializeFrame = initEffect,
        layout = {elementWidth = 20, elementHeight = 20, elementSpacing = 2, lineSpacing = 2},
      })
      row:SetFlowLayoutMaximumLineSize(100)
      f.personalRow = row
    end
    if rawget(f, "rowBelow") ~= below then
      row:ClearAllPoints()
      if below then row:SetPoint("TOPLEFT", f.body, "BOTTOMLEFT", 0, f.mate and -4 or -21)
      else row:SetPoint("BOTTOMLEFT", f.name, "TOPLEFT", -1, 4) end
      f.rowBelow = below
    end
    if rawget(f, "rowUnit") ~= f.unit then
      row:SetUnit(f.unit)
      f.rowUnit = f.unit
    end
    row:Show()
    row:UpdateAllAuras()
  end)
  if not ok then
    if row then row:Hide() end
    if NS.LK.inCombat() then f.rowRetry = true else f.personalRow = false end
  end
end

-- (1.71) someone in your group by their party or raid token, which can answer when the plate's token doesn't
function NP.groupToken(unit)
  local i = NS.V(rawget(_G, "UnitInRaid"), unit)
  if type(i) == "number" and i > 0 and NS.V(UnitIsUnit, unit, "raid" .. i) then return "raid" .. i end
  for n = 1, 4 do if NS.V(UnitIsUnit, unit, "party" .. n) then return "party" .. n end end
end
-- (1.71) a debuff on your group counts unless a player is known to have put it there (Forbearance, Weakened Soul)
function NP.fromEnemy(a)
  return NS.issecret(a.source) or type(a.source) ~= "string" or NS.V(UnitIsPlayer, a.source) ~= true
end
function NP.auras(f)
  local n, seen = 0, 0
  local enemy = false
  local mate = f.mate and not f.nameOnly
  local function scan(unit, filter)
    local effects = {}
    NS.uf.scanAuras(unit, filter, {}, effects, filter == "HARMFUL" and 40 or NP.MAX_DEBUFFS)
    for _, entry in ipairs(effects) do
      local a = entry.aura
      seen = seen + 1
      if n >= NP.MAX_DEBUFFS then break end
      if mate and NP.fromEnemy(a) or not mate and (filter ~= "HARMFUL" or not NS.issecret(a.source) and a.source == "player") then
        n = n + 1
        local b = f.debuffs[n]
        NS.uf.showAura(b, a, true, filter, mate and 18 or 20)
        -- the timer, for the refresh warning, only when the game shows it
        local d, e = a.duration, a.expires
        local plain = type(d) == "number" and type(e) == "number" and not NS.issecret(d) and not NS.issecret(e) and d > 0 and not mate
        b.dur, b.exp, b.warn = plain and d or false, plain and e or false, false
        b:SetAlpha(1)
      end
    end
  end
  if mate then
    scan(f.unit, "HARMFUL")
    if seen == 0 then
      local token = NP.groupToken(f.unit)
      if token then scan(token, "HARMFUL") end
    end
  elseif NS.get("nameplates", "debuffs") then
    local alt = NP.alias(f.unit)
    if NS.V(UnitCanAttack, "player", f.unit) or (alt and NS.V(UnitCanAttack, "player", alt)) then
      enemy = true
      scan(f.unit, personal)
      if n == 0 and alt then scan(alt, "HARMFUL|PLAYER") end
      if n == 0 then scan(f.unit, "HARMFUL|PLAYER") end
      -- When the filtered list is unavailable, require explicit ownership.
      if n == 0 and alt then scan(alt, "HARMFUL") end
      if n == 0 then scan(f.unit, "HARMFUL") end
    end
  end
  for i = n + 1, NP.MAX_DEBUFFS do f.debuffs[i]:Hide(); f.debuffs[i].dur = false end
  local below = NS.get("nameplates", "auraPlace") == "below"
  if mate then nativeEffects(f, seen == 0, below, harmful) else nativeEffects(f, enemy and n == 0, below) end
  local prev
  for i = 1, n do
    local b = f.debuffs[i]
    b:ClearAllPoints()
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0)
    elseif below then b:SetPoint("TOPLEFT", f.body, "BOTTOMLEFT", 0, f.mate and -4 or -21)
    else b:SetPoint("BOTTOMLEFT", f.name, "TOPLEFT", -1, 4) end
    prev = b
  end
  f.auraCount = n
  NP.purge(f)
  NP.refresh(f)
end
-- (1.33) Buffs you can purge: the first enemy buff your class can take off, beside the plate, and the plate glows
function NP.canPurge()
  local _, token = NS.V(UnitClass, "player")
  return NP.PURGERS[token] and true or false
end
function NP.purge(f)
  local found
  if NS.get("nameplates", "purge") and NP.canPurge() and NS.V(UnitCanAttack, "player", f.unit) then
    for i = 1, 40 do
      local a = NS.uf.readAura(f.unit, i, "HELPFUL")
      if not a then break end
      local k, st = a.kind, a.steal
      if (not NS.issecret(k) and k == "Magic") or (not NS.issecret(st) and st == true) then found = a; break end
    end
  end
  if found then NS.uf.showAura(f.purge, found, false, "HELPFUL", 18); f.purge.edge:SetColorTexture(NP.PURGE[1], NP.PURGE[2], NP.PURGE[3], 1)
  else f.purge:Hide() end
  f.purgeable = found and true or false
  f.glow:SetShown(f.purgeable)
end
-- (1.33) Refresh warning: a debuff of yours with this share of its time left pulses in gold until it's renewed
function NP.refresh(f)
  local pct = NS.get("nameplates", "refresh")
  local now = (GetTime and GetTime()) or 0
  local gold, any = NS.kit.C.gold or {1, 0.82, 0}, false
  for i = 1, f.auraCount or 0 do
    local b = f.debuffs[i]
    local warn = false
    if type(pct) == "number" and pct > 0 and b.dur then
      local left = b.exp - now
      warn = left > 0 and left <= b.dur * pct / 100
    end
    if warn then
      any = true
      b.edge:SetColorTexture(gold[1], gold[2], gold[3], 1)
      b:SetAlpha(0.55 + 0.45 * math.abs(math.sin(now * 4)))
    elseif b.warn then
      b.edge:SetColorTexture(0.8, 0.1, 0.1, 1)
      b:SetAlpha(1)
    end
    b.warn = warn
  end
  return any
end
function NP.refreshTick()
  NP.each(NP.refresh)
  local now = (GetTime and GetTime()) or 0
  -- Some target changes arrive only on the roster or target token.
  if now >= (NP.nextThreat or 0) then
    NP.nextThreat = now + 0.25
    NP.each(function(f)
      if (NP.threatState(f.unit) or false) ~= f.threat then NP.paint(f) end
    end)
  end
  NP.each(function(f) NP.flash(f, now) end)
end
-- your target's plate is edged in your theme's colour; the others fade a little while you have one (Fade the others)
function NP.target(f)
  local K = NS.kit
  local isT = NS.V(UnitIsUnit, f.unit, "target") and true or false
  local c = isT and K.C.line or (f.elite and (K.C.gold or {1, 0.82, 0})) or K.C.edge
  if f.body.edge then f.body.edge:SetColorTexture(c[1], c[2], c[3], 1) end
  local fade = NS.get("nameplates", "fade") and NS.V(UnitExists, "target") and not isT
  f:SetAlpha(fade and 0.6 or 1)
  f.isTarget = isT
  NP.scale(f)
end
-- (1.33) Target size and Grow while casting: the plate's scale; a casting plate comes forward over its neighbours
function NP.scale(f)
  local s = 1
  if f.isTarget then s = (tonumber(NS.get("nameplates", "targetSize")) or 100) / 100 end
  local casting = NS.get("nameplates", "growCast") and f.cast.casting == true
  if casting then s = s * NP.CAST_GROW end
  f:SetScale(s)
  f:SetFrameLevel(f.level + ((casting or f.isTarget) and 10 or 0))
end
function NP.cast(f)
  local cb = f.cast
  local function read(unit)
    return unit and (NS.uf.castStart(cb, false, unit) or NS.uf.castStart(cb, true, unit))
  end
  if f.mate or not (NS.get("nameplates", "cast") and (read(NP.alias(f.unit)) or read(f.unit))) then
    cb.casting = false
    cb:Hide()
  end
  NP.scale(f)
end
-- Forever returns the surname separately. Plates are reused even for creatures.
function NP.identity(f)
  local u = f.unit
  local name, surname = NS.raw(UnitName, u)
  -- A restricted name can go straight to the font string. Never compare it.
  if NS.issecret(name) then
    f.guild:SetText("")
    f.guild:Hide()
    if not pcall(f.name.SetText, f.name, name) then f.name:SetText("") end
    NP.layout(f)
    return
  end
  if NS.issecret(surname) then surname = nil end
  local guild
  if name and name ~= "" and NS.V(UnitIsPlayer, u) then
    if type(surname) == "string" and surname ~= "" then name = name .. " " .. surname end
    guild = NS.V(GetGuildInfo, u)
  end
  f.name:SetText(name or "")
  local show = not f.mate and type(guild) == "string" and guild ~= ""
  f.guild:SetText(show and ("<" .. guild .. ">") or "")
  f.guild:SetShown(show)
  NP.layout(f)
end

function NP.update(f)
  if not f.unit then return end
  NP.identity(f)
  NP.paint(f)
  NP.health(f)
  NP.marker(f)
  NP.auras(f)
  NP.cast(f)
  NP.target(f)
end

-- ---------------------------------------------------------------- the game's plates
-- the game's own plates for friends in dungeons are off limits to addons: those come back nil and are left alone
function NP.plateOf(unit)
  local get = NS.api("NamePlate", "GetNamePlateForUnit")
  local plate = get and NS.V(get, unit)
  if type(plate) ~= "table" or (plate.IsForbidden and plate:IsForbidden()) then return nil end
  return plate
end
function NP.party(unit)
  if NS.V(UnitInParty, unit) or NS.V(rawget(_G, "UnitInRaid"), unit) then return true end
  if NS.V(UnitIsPlayer, unit) == false then return false end
  local guid = NS.V(UnitGUID, unit)
  for i = 1, 4 do
    local member = "party" .. i
    if NS.V(UnitIsUnit, unit, member) or (guid and guid == NS.V(UnitGUID, member)) then return true end
  end
  return false
end
function NP.wanted(unit)
  -- Gathering objects can receive a plate token without being a unit.
  local guid = NS.V(UnitGUID, unit)
  if type(guid) == "string" and guid:match("^GameObject%-") then return false end
  if NS.V(UnitIsPlayer, unit) == false and NS.V(UnitIsConnected, unit) == false
      and not NS.V(UnitName, unit) and (NS.V(UnitHealthMax, unit) or 0) == 0 then return false end
  if NP.party(unit) or NS.get("nameplates", "friendly") then return true end
  return NS.V(UnitCanAttack, "player", unit) and true or false
end
-- (1.69) someone in your group, unless they can be attacked (a duel, mind control): then they get an enemy's plate
function NP.isMate(unit)
  return NP.party(unit) and NS.V(UnitCanAttack, "player", unit) ~= true
end
-- (1.38.2) name only: friends outside your group, and your group too when Group members says Name only.
-- Anyone the game won't call a friend keeps the bar (a hidden answer must never take an enemy's bar away)
function NP.nameOnly(unit)
  if NP.isMate(unit) then return NS.get("nameplates", "group") ~= "bar" end
  if NP.party(unit) then return false end
  return NS.V(rawget(_G, "UnitIsFriend"), "player", unit) == true
end
-- (1.69) In dungeons and raids the game draws your group's plates itself and lets no addon touch them, so those follow
-- the game's own nameplate settings: name only or a bar, class colours, debuffs with the bar, and friendly plates stack
-- instead of overlapping. Each is {setting, bit, value}; a bit is one part of a setting that holds several.
-- What the player had is kept in BeautifulUIDB.plateCVars and comes back when the nameplates part is off.
-- (1.70) With Health bar, inside an instance only, the game's bar is also its thin, small one (NP.compact).
function NP.compact()
  return NP.on and NS.get("nameplates", "group") == "bar" and NS.V(rawget(_G, "IsInInstance")) == true
    and NS.api("NamePlate", "SetNamePlateSize") ~= nil and NS.api("NamePlate", "GetNamePlateSize") ~= nil
end
function NP.gameWants()
  local names, colours = NS.get("nameplates", "group") ~= "bar", NS.get("nameplates", "classColours") and true or false
  local wants = {
    {"nameplateShowOnlyNameForFriendlyPlayerUnits", false, names},
    {"nameplateUseClassColorForFriendlyPlayerUnitNames", false, colours},
    {"nameplateShowFriendlyClassColor", false, colours},
    {"nameplateStackingTypes", 2, true},
    {"nameplateFriendlyPlayerAuraDisplay", 1, false},
    {"nameplateFriendlyPlayerAuraDisplay", 2, not names},
    {"nameplateFriendlyPlayerAuraDisplay", 3, not names}, -- stuns, fears and the like: the game keeps them apart
  }
  if NP.compact() then
    table.insert(wants, {"nameplateStyle", false, "1"}) -- Thin: the name above the bar
    table.insert(wants, {"nameplateSize", false, "1"}) -- Small
    -- (1.71) without this the game leaves out every debuff not flagged for plates, most bosses' included
    table.insert(wants, {"nameplateShowAllPersonalAuras", false, true})
  end
  return wants
end
-- one of those settings now: true, false (or its text, with raw), or nil when this client doesn't have it
function NP.gameGet(name, bit, raw)
  local v = NS.V(NS.api("CVar", "GetCVar"), name)
  if v == nil then return nil end
  if raw then return tostring(v) end
  if bit then return NS.V(NS.api("CVar", "GetCVarBitfield"), name, bit) end
  return v == "1"
end
local function gamePut(name, bit, value)
  if bit then
    local set = NS.api("CVar", "SetCVarBitfield")
    if set then pcall(set, name, bit, value) end
  else
    local set = NS.api("CVar", "SetCVar")
    if set then pcall(set, name, type(value) == "string" and value or value and "1" or "0") end
  end
end
-- the game refuses these in combat: both wait for its end
function NP.gameSet()
  NS.LK.safe("bui np game settings", function()
    if not NP.on then return end
    local db = NS.DB()
    -- the size of the game's plates before we make its bars small: enemy plates keep their height and spacing
    if NP.compact() and type(db.plateSize) ~= "table" then
      local ok, w, h = pcall(NS.api("NamePlate", "GetNamePlateSize"))
      if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then db.plateSize = {w, h} end
    end
    local wanted = {}
    for _, w in ipairs(NP.gameWants()) do
      local name, bit, value = w[1], w[2], w[3]
      local now = NP.gameGet(name, bit, type(value) == "string")
      local key = name .. ":" .. (bit or 0)
      wanted[key] = true
      if now ~= nil and now ~= value then
        if type(db.plateCVars) ~= "table" then db.plateCVars = {} end
        if db.plateCVars[key] == nil then db.plateCVars[key] = now end
        gamePut(name, bit, value)
      end
    end
    -- the instance-only ones go back when you leave
    for key, value in pairs(type(db.plateCVars) == "table" and db.plateCVars or {}) do
      if not wanted[key] then NP.gameKey(key, value); db.plateCVars[key] = nil end
    end
    NP.gameSize()
    if C_Timer and C_Timer.After then C_Timer.After(0, NP.gameSize) end
  end)
end
function NP.gameKey(key, value)
  local name, bit = key:match("^(.-):(%d+)$")
  bit = tonumber(bit)
  if name then gamePut(name, bit ~= 0 and bit or false, value) end
end
-- (1.70) The game's bar is as wide as its plate less GAME_PAD (its margins and level box at the Small size), so the
-- plate's width makes that bar as long as ours. The height stays the player's, so enemy plates sit and stack as before.
-- The game sets the size again after some of its settings change; NP.hookSize puts ours back.
NP.GAME_PAD = 45
function NP.gameSize()
  NS.LK.safe("bui np plate size", function()
    local db, set = NS.DB(), NS.api("NamePlate", "SetNamePlateSize")
    if not set or type(db.plateSize) ~= "table" then return end
    if NP.compact() then
      pcall(set, (NP.MATE[NS.get("nameplates", "size")] or NP.MATE.M)[1] + NP.GAME_PAD, db.plateSize[2])
    else
      pcall(set, db.plateSize[1], db.plateSize[2])
      db.plateSize = nil
    end
  end)
end
function NP.hookSize()
  local driver = rawget(_G, "NamePlateDriverFrame")
  if NP.sizeHooked or type(driver) ~= "table" or type(driver.UpdateNamePlateSize) ~= "function" then return end
  NP.sizeHooked = true
  hooksecurefunc(driver, "UpdateNamePlateSize", function()
    if NP.compact() and C_Timer and C_Timer.After then C_Timer.After(0, NP.gameSize) end
  end)
end
-- (1.70) clicks: the game's click area follows its own small bar, so an enemy's is set to our plate instead. The game
-- allows it as a plate appears, and out of combat.
function NP.hit(f)
  local p = f.plate
  if f.mate or not NP.compact() or type(p.SetHitTestPoints) ~= "function" then return end
  if type(p.CanChangeHitTestPoints) == "function" and not NS.V(p.CanChangeHitTestPoints, p) then return end
  pcall(p.SetHitTestPoints, p, {
    {point = "TOPLEFT", relativeTo = f, relativePoint = "TOPLEFT", offsetX = -10, offsetY = 4},
    {point = "BOTTOMRIGHT", relativeTo = f, relativePoint = "BOTTOMRIGHT", offsetX = 10, offsetY = -8},
  })
end
-- (1.70) the fonts the game writes its own plates with take ours. They're shared objects, not part of a protected plate,
-- so this reaches your group in dungeons and raids. Only the Latin letters change: ours has no others.
NP.FONTS = {"SystemFont_NamePlate", "SystemFont_NamePlate_Outlined", "SystemFont_NamePlateLevel"}
function NP.gameFonts()
  local file = NS.get("look", "font") ~= "game" and NS.kit.BOLD or NS.font()
  NP.fontsSet = 0
  for _, name in ipairs(NP.FONTS) do
    local obj = rawget(_G, name)
    if type(obj) == "table" then
      local ok = pcall(function()
        local one = type(obj.GetFontObjectForAlphabet) == "function" and obj:GetFontObjectForAlphabet("roman") or obj
        local _, size, flags = one:GetFont()
        flags = type(flags) == "string" and flags or ""
        if not flags:find("OUTLINE", 1, true) then flags = flags == "" and "OUTLINE" or flags .. ", OUTLINE" end
        one:SetFont(file, size, flags)
      end)
      if ok then NP.fontsSet = NP.fontsSet + 1 end
    end
  end
end
function NP.gameBack()
  if type(NS.DB().plateCVars) ~= "table" and type(NS.DB().plateSize) ~= "table" then return end
  NS.LK.safe("bui np game settings", function()
    local db = NS.DB()
    for key, value in pairs(db.plateCVars or {}) do NP.gameKey(key, value) end
    db.plateCVars = nil
    NP.gameSize()
  end)
end
-- the game's own look on a plate fades out (alpha only: its frames keep working), and back when ours isn't on it.
-- (1.39.1) the game sets its alpha again (range, target, stacking): while ours is on it, it goes straight back to 0.
-- (1.40.2) every part of the plate but ours fades, not only its UnitFrame: in dungeons and raids the game draws group
-- members' plates (name, level, class badge) in a part of its own, which showed through under ours
function NP.fadeOne(part, on)
  if type(part) ~= "table" or type(part.SetAlpha) ~= "function" then return end
  rawset(part, "buiFaded", on and true or false)
  if on and not rawget(part, "buiFadeHook") then
    rawset(part, "buiFadeHook", true)
    hooksecurefunc(part, "SetAlpha", function(self, a) if rawget(self, "buiFaded") and a ~= 0 then self:SetAlpha(0) end end)
  end
  pcall(part.SetAlpha, part, on and 0 or 1)
end
function NP.fadeGame(plate, on)
  local mine = NP.plates[plate]
  -- Some group labels are drawn directly on the plate.
  if plate.GetRegions then
    for _, region in ipairs({plate:GetRegions()}) do
      if region.GetObjectType and region:GetObjectType() == "FontString" then NP.fadeOne(region, on) end
    end
  end
  NP.fadeOne(rawget(plate, "UnitFrame"), on)
  local ok, kids = pcall(function() return {plate:GetChildren()} end)
  if ok then for _, k in ipairs(kids) do if k ~= mine then NP.fadeOne(k, on) end end end
end
-- (1.40.4) the game's nameplate key (V, the "show enemy plates" choice) turns ours off and on too, friends' included,
-- so V clears the screen as it does without Beautiful UI. Unknown (no value) counts as on.
function NP.allowed()
  local C = rawget(_G, "C_CVar")
  local get = C and C.GetCVar or rawget(_G, "GetCVar")
  return NS.V(get, "nameplateShowEnemies") ~= "0"
end
function NP.showAll()
  local on = NP.allowed()
  for _, f in pairs(NP.byUnit) do f:SetShown(on) end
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
  if not NP.wanted(unit) then
    nativeEffects(f, false)
    f.rowUnit, f.unit = false, false
    f:Hide()
    NP.fadeGame(plate, false)
    if NS.V(UnitIsPlayer, unit) and C_Timer and C_Timer.After then
      C_Timer.After(0.2, function()
        if NP.on and not f.unit and NP.plateOf(unit) == plate and NP.party(unit) then NP.added(unit) end
      end)
    end
    return
  end
  f.unit, f.cast.unit = unit, unit
  f.nameOnly, f.mate = NP.nameOnly(unit), NP.isMate(unit)
  NP.byUnit[unit] = f
  NP.fadeGame(plate, true)
  f:SetShown(NP.allowed())
  NP.update(f)
  NP.hit(f)
  -- The plate may arrive before the group token. Recheck once after
  -- creation, but never attach to a frame recycled for a different unit.
  if NS.V(UnitIsPlayer, unit) and C_Timer and C_Timer.After then
    C_Timer.After(0.2, function()
      if NP.on and NP.byUnit[unit] == f and NP.plateOf(unit) == plate and NP.party(unit) then
        local only, mate = NP.nameOnly(unit), NP.isMate(unit)
        if f.nameOnly ~= only or f.mate ~= mate then f.nameOnly, f.mate = only, mate; NP.update(f) end
        NP.fadeGame(plate, true)
      end
    end)
  end
end
function NP.removed(unit)
  local f = NP.byUnit[unit]
  if not f then return end
  NP.byUnit[unit] = nil
  nativeEffects(f, false)
  f.rowUnit = false
  NP.fadeGame(f.plate, false)
  f.unit = false
  f.cast.casting = false
  f.cast:Hide()
  f:SetScale(1)
  f.threat, f.flashUntil = false, false
  f.alarm:Hide()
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
  if not f and (unit == "target" or unit == "focus") and (NP.CAST[e] or e == "UNIT_AURA" or e == "UNIT_TARGET" or NP.PAINT[e]) then
    for token, plate in pairs(NP.byUnit) do
      if NS.V(UnitIsUnit, token, unit) then f = plate; break end
    end
  end
  if not f then return end
  if e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then NP.health(f)
  elseif e == "UNIT_AURA" then NP.auras(f)
  elseif NP.PAINT[e] or e == "UNIT_TARGET" then NP.paint(f)
  elseif e == "UNIT_NAME_UPDATE" then NP.identity(f)
  elseif NP.CAST[e] then
    if e:find("START") or e:find("UPDATE") or e:find("DELAYED") then NP.cast(f)
    elseif NS.get("nameplates", "cast") then NS.uf.castEvent(f.cast, e); NP.scale(f) end
  end
end
function NP.each(fn) for _, f in pairs(NP.byUnit) do fn(f) end end

NS.module("nameplates", {name = "Nameplates", order = 9, other = {"Nameplate"},
  enable = function()
    NP.on = true
    NS.on("GROUP_ROSTER_UPDATE", function() if NP.on then NP.rebind() end end)
    NS.on("PLAYER_ENTERING_WORLD", function() if NP.on then NP.gameSet(); NP.rebind() end end)
    NS.on("PLAYER_ROLES_ASSIGNED", function() if NP.on then NP.each(NP.paint) end end)
    NS.on("PLAYER_GUILD_UPDATE", function() if NP.on then NP.each(NP.identity) end end)
    NS.on("NAME_PLATE_UNIT_ADDED", function(u) if NP.on then NP.added(u) end end)
    NS.on("NAME_PLATE_UNIT_REMOVED", function(u) if NP.on then NP.removed(u) end end)
    for _, e in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_AURA", "UNIT_NAME_UPDATE"}) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    for e in pairs(NP.PAINT) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    -- (1.40) your threat changes come as the player's own event, and a creature turning to someone else as UNIT_TARGET
    NS.on("UNIT_THREAT_SITUATION_UPDATE", function(u) if NP.on and not NP.byUnit[u] then NP.each(NP.paint) end end)
    NS.on("UNIT_TARGET", function(u) NP.onUnit("UNIT_TARGET", u) end)
    for e in pairs(NP.CAST) do NS.on(e, function(u) NP.onUnit(e, u) end) end
    NS.on("PLAYER_TARGET_CHANGED", function()
      NP.each(function(f)
        local was = f.isTarget
        NP.target(f)
        if was or f.isTarget then NP.auras(f); NP.cast(f) end
      end)
    end)
    NS.on("PLAYER_FOCUS_CHANGED", function()
      NP.each(function(f)
        if NS.V(UnitIsUnit, f.unit, "focus") then NP.auras(f); NP.cast(f) end
      end)
    end)
    NS.on("CVAR_UPDATE", function(name) if NP.on and (name == nil or tostring(name):lower() == "nameplateshowenemies") then NP.showAll() end end)
    NS.on("RAID_TARGET_UPDATE", function() NP.each(NP.marker) end)
    NS.on("PLAYER_REGEN_ENABLED", function() NP.each(NP.paint); NP.each(NP.auras); NP.each(NP.hit) end)
    NS.on("PLAYER_REGEN_DISABLED", function() NP.each(NP.auras) end)
    NS.on("UNIT_CLASSIFICATION_CHANGED", function(u) local f = NP.on and NP.byUnit[u]; if f then NP.paint(f); NP.target(f) end end)
    -- the refresh warning's pulse, a few times a second
    NS.LK.tick("bui np refresh", 0.1, NP.refreshTick)
    NP.gameFonts()
    NP.hookSize()
    NP.gameSet()
    NP.rebind()
  end,
  disable = function() NP.on = false; NS.LK.untick("bui np refresh") end,
})
NS.on("BUI_SET", function(mod)
  if mod == "nameplates" and NP.on then NP.gameSet(); NP.rebind() end
end)
-- the part is off (or another addon does it): the game's own nameplate settings go back to what they were
NS.on("BUI_MODULES", function()
  if not NP.on then NP.gameBack() end
end)
