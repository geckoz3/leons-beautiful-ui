-- Leon's Beautiful UI: buff reminders (1.9). A short row of icons in the middle of the screen for what's missing
-- from you: your class's own buffs (an aura, a blessing, armour, intellect...), a weapon oil, poison or imbue for the
-- classes that use them, and Well Fed in dungeons and raids. Each icon says what it is under it. The row moves in
-- move-frames mode, hides in a fight (the game can hide buffs from addons then, which would read as missing) and
-- shows only When you like: always, in a group, or in dungeons and raids.
-- A reminder counts only spells you know; any one buff of a group fills it (any paladin aura, any blessing).
-- Buffs are matched by name, taken from the spell's id through the game, so they work in any language.
-- The icons are plain frames that take no clicks, so they never get in the way and work the same in combat.
local _, NS = ...
NS = NS or {}
local L = NS.L
local R = {on = false, icons = {}, shown = {}}
NS.reminders = R
R.SIZE = {S = 28, M = 36, L = 46}
R.MAX = 4
-- each class's own buffs: {label, spell ids (any one known and on you fills it)}
R.CLASS = {
  PALADIN = {
    -- every rank (matched by id too), and form: a paladin aura is a stance, so any active stance fills it (1.40.3)
    {L["An aura"], {465, 7294, 19746, 19876, 19888, 19891, 20218, 10290, 643, 10291, 1032, 10292, 10293, 10298, 10299,
      10300, 10301, 19895, 19896, 19897, 19898, 19899, 19900, 32223}, form = true},
    {L["A blessing"], {19740, 19742, 20217, 19977, 1038, 20911, 25782, 25894, 25898, 25890, 25895, 25899}},
  },
  PRIEST = {{L["Fortitude"], {1243, 21562}}, {L["Inner Fire"], {588}}},
  MAGE = {{L["Intellect"], {1459, 23028}}, {L["Armour"], {168, 7302, 6117}}},
  DRUID = {{L["Mark of the Wild"], {1126, 21849}}},
  WARLOCK = {{L["Demon armour"], {687, 706}}},
  HUNTER = {{L["An aspect"], {13165, 5118, 13163, 20043, 13161, 13159}}},
}
-- classes whose main-hand weapon wants a temporary enchant (poison, imbue)
R.WEAPON = {ROGUE = true, SHAMAN = true}
R.FOOD = 19705 -- Well Fed (any food buff carries this name)
R.WEAPON_ICON = 136242
R.FOOD_ICON = 136000

-- ---------------------------------------------------------------- what you have and know
function R.spellName(id)
  local get = NS.api("Spell", "GetSpellName")
  local n = get and NS.V(get, id)
  if not n and rawget(_G, "GetSpellInfo") then n = NS.V(GetSpellInfo, id) end
  return type(n) == "string" and n or nil
end
function R.spellIcon(id)
  local get = NS.api("Spell", "GetSpellTexture")
  local t = get and NS.V(get, id)
  if not t and rawget(_G, "GetSpellTexture") then t = NS.V(GetSpellTexture, id) end
  return t
end
function R.knows(id)
  local f = rawget(_G, "IsPlayerSpell") or rawget(_G, "IsSpellKnown")
  return f and NS.V(f, id) and true or false
end
-- the names (and spell ids) of the buffs on you now (a name the game hides is left out)
function R.buffs()
  local out, ids = {}, {}
  local get = NS.api("UnitAuras", "GetAuraDataByIndex")
  for i = 1, 40 do
    local name
    if get then
      local a = NS.raw(get, "player", i, "HELPFUL")
      if type(a) ~= "table" then break end
      pcall(function() name = a.name; local id = a.spellId; if type(id) == "number" then ids[id] = true end end)
    else
      name = NS.raw(rawget(_G, "UnitAura") or rawget(_G, "UnitBuff"), "player", i, "HELPFUL")
      if name == nil then break end
    end
    if type(name) == "string" and not NS.issecret(name) then out[name] = true end
  end
  return out, ids
end
-- a stance on now (a paladin's aura sits on the stance bar)
function R.formOn()
  local n = NS.V(rawget(_G, "GetNumShapeshiftForms"))
  local info = rawget(_G, "GetShapeshiftFormInfo")
  if type(n) == "number" and info then
    for i = 1, n do
      local _, active = NS.V(info, i)
      if active then return true end
    end
  end
  local f = NS.V(rawget(_G, "GetShapeshiftForm"))
  return type(f) == "number" and f > 0
end
-- When: always, in a group, or in dungeons and raids
function R.wanted()
  local w = NS.get("reminders", "when")
  if w == "group" then return NS.V(rawget(_G, "IsInGroup")) and true or false end
  if w == "instance" then return R.inInstance() end
  return true
end
function R.inInstance()
  local inside, kind = NS.V(rawget(_G, "IsInInstance"))
  return inside and (kind == "party" or kind == "raid") and true or false
end

-- ---------------------------------------------------------------- the list
-- what's missing now: {{label, icon}}, at most R.MAX
function R.missing()
  local out = {}
  local _, token = NS.V(UnitClass, "player")
  local have, haveId = R.buffs()
  if NS.get("reminders", "class") then
    for _, g in ipairs(R.CLASS[token or ""] or {}) do
      local known, icon, on = false, nil, false
      for _, id in ipairs(g[2]) do
        if haveId[id] then on = true end
        if R.knows(id) then
          known = true
          icon = icon or R.spellIcon(id)
          local n = R.spellName(id)
          if n and have[n] then on = true end
        end
      end
      if known and not on and g.form and R.formOn() then on = true end
      if known and not on then table.insert(out, {g[1], icon}) end
    end
  end
  if NS.get("reminders", "weapon") and R.WEAPON[token or ""] then
    local hasMain = NS.V(rawget(_G, "GetWeaponEnchantInfo"))
    local weapon = NS.V(rawget(_G, "GetInventoryItemLink"), "player", 16)
    if weapon and not hasMain then table.insert(out, {L["A weapon buff"], R.WEAPON_ICON}) end
  end
  if NS.get("reminders", "food") and R.inInstance() then
    local n = R.spellName(R.FOOD)
    if n and not have[n] then table.insert(out, {L["Well Fed"], R.FOOD_ICON}) end
  end
  while #out > R.MAX do table.remove(out) end
  return out
end
-- in move-frames mode with nothing missing: every reminder that's on for your class, as if it were missing
function R.samples()
  local out = {}
  local _, token = NS.V(UnitClass, "player")
  if NS.get("reminders", "class") then
    for _, g in ipairs(R.CLASS[token or ""] or {}) do table.insert(out, {g[1], R.spellIcon(g[2][1])}) end
  end
  if NS.get("reminders", "weapon") and R.WEAPON[token or ""] then table.insert(out, {L["A weapon buff"], R.WEAPON_ICON}) end
  if NS.get("reminders", "food") then table.insert(out, {L["Well Fed"], R.FOOD_ICON}) end
  while #out > R.MAX do table.remove(out) end
  if #out == 0 then out = {{L["Buff reminders"], R.FOOD_ICON}} end
  return out
end
function R.icon(i)
  local f = R.icons[i]
  if f then return f end
  local K = NS.kit
  f = CreateFrame("Frame", nil, R.frame)
  K.dress(f, K.C.card, 0.92, K.C.line, 4)
  NS.skin.lift(f, 4, true)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetPoint("TOPLEFT", 2, -2); f.tex:SetPoint("BOTTOMRIGHT", -2, 2)
  f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.label = NS.unitText(f, 10)
  f.label:SetPoint("TOP", f, "BOTTOM", 0, -3)
  f.label:SetJustifyH("CENTER")
  f:EnableMouse(false)
  f:Hide()
  R.icons[i] = f
  return f
end
function R.update()
  if not R.on then return end
  local list = {}
  if not NS.LK.inCombat() and not R.fighting and R.wanted() and not (NS.V(UnitIsDeadOrGhost, "player")) then list = R.missing() end
  if NS.mover and NS.mover.on and #list == 0 then list = R.samples() end
  local size = R.SIZE[NS.get("reminders", "size")] or R.SIZE.M
  local w = #list * (size + 48) - 48
  for i, m in ipairs(list) do
    local f = R.icon(i)
    f:SetSize(size, size)
    f:ClearAllPoints()
    f:SetPoint("CENTER", R.frame, "CENTER", (i - 1) * (size + 48) - w / 2 + size / 2, 0)
    if m[2] then f.tex:SetTexture(m[2]) end
    f.label:SetText(m[1])
    f:Show()
  end
  for i = #list + 1, #R.icons do R.icons[i]:Hide() end
  R.shown = list
end

-- ---------------------------------------------------------------- (1.36) the cursor ring
-- A ring in your theme's colour round the pointer, so you find it in a busy fight. With Show global cooldown it
-- fills as the global cooldown runs (the game's own cooldown swipe, shaped by the round corner picture).
-- Cursor ring: Off, In combat or Always. It follows the pointer only while it shows.
R.RING = 30
R.GCD = 61304
function R.ringWanted()
  local m = NS.get("reminders", "cursor")
  if m == "always" then return true end
  if m == "combat" then return (NS.LK.inCombat() or NS.V(UnitAffectingCombat, "player")) and true or false end
  return false
end
function R.makeRing()
  if R.ring then return R.ring end
  local K, SK = NS.kit, NS.skin
  local f = CreateFrame("Frame", "BeautifulUI_CursorRing", UIParent)
  f:SetFrameStrata("TOOLTIP")
  f:SetSize(R.RING, R.RING)
  f:EnableMouse(false)
  local c = K.C.line
  f.ring = f:CreateTexture(nil, "OVERLAY")
  f.ring:SetAllPoints()
  if SK.square or f.ring:SetTexture(SK.media .. "r12e") == false then
    f.ring:Hide()
    f.lines = SK.lines(f, "OVERLAY", c, 0.9)
  else f.ring:SetVertexColor(c[1], c[2], c[3], 0.9) end
  f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  f.cd:SetPoint("TOPLEFT", 3, -3); f.cd:SetPoint("BOTTOMRIGHT", -3, 3)
  if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end
  if f.cd.SetDrawEdge then f.cd:SetDrawEdge(false) end
  if f.cd.SetDrawBling then f.cd:SetDrawBling(false) end
  if f.cd.SetReverse then f.cd:SetReverse(true) end
  if not SK.square and f.cd.SetSwipeTexture then pcall(f.cd.SetSwipeTexture, f.cd, SK.media .. "r12") end
  if f.cd.SetSwipeColor then f.cd:SetSwipeColor(c[1], c[2], c[3], 0.45) end
  f.x, f.y = false, false
  f:SetScript("OnUpdate", function(self) R.follow(self) end)
  f:Hide()
  R.ring = f
  return f
end
function R.follow(f)
  local gx = rawget(_G, "GetCursorPosition")
  if not gx then return end
  local x, y = gx()
  local s = UIParent:GetEffectiveScale() or 1
  if s <= 0 then s = 1 end
  if x == f.x and y == f.y then return end
  f.x, f.y = x, y
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end
-- the global cooldown on the ring: the game's own start and length for the GCD spell
function R.gcd()
  local f = R.ring
  if not (f and f:IsShown()) then return end
  if not NS.get("reminders", "gcd") then if f.cd.Clear then f.cd:Clear() end; return end
  local start, dur
  local get = NS.api("Spell", "GetSpellCooldown")
  if get then
    local t = NS.V(get, R.GCD)
    if type(t) == "table" then start, dur = t.startTime, t.duration end
  else start, dur = NS.V(rawget(_G, "GetSpellCooldown"), R.GCD) end
  if type(start) == "number" and type(dur) == "number" and dur > 0 and dur <= 2 then pcall(f.cd.SetCooldown, f.cd, start, dur) end
end
function R.ringSync()
  local want = R.ringWanted()
  if want then R.makeRing():Show(); R.ring.x = false; R.follow(R.ring) elseif R.ring then R.ring:Hide() end
end

NS.module("reminders", {name = "Buff reminders", order = 13, other = {"Reminder", "AuraBuff"},
  enable = function()
    R.on = true
    R.frame = CreateFrame("Frame", "BeautifulUI_Reminders", UIParent)
    R.frame:SetSize(240, 60)
    NS.scaleFrame(R.frame)
    NS.fader.add(R.frame, function() return "always" end, nil, "reminders")
    NS.mover.add(R.frame, "reminders", L["Buff reminders"], "reminders")
    NS.on("UNIT_AURA", function(u) if u == "player" then R.update() end end)
    for _, e in ipairs({"PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "SPELLS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_UNGHOST", "PLAYER_ALIVE"}) do
      NS.on(e, R.update)
    end
    NS.on("UNIT_INVENTORY_CHANGED", function(u) if u == "player" then R.update() end end)
    NS.on("PLAYER_REGEN_DISABLED", function() R.fighting = true; R.update(); R.ringSync() end)
    NS.on("PLAYER_REGEN_ENABLED", function() R.fighting = false; R.update(); R.ringSync() end)
    NS.on("SPELL_UPDATE_COOLDOWN", R.gcd)
    NS.on("ACTIONBAR_UPDATE_COOLDOWN", R.gcd)
    R.ringSync()
    NS.on("BUI_MOVER", R.update)
    -- weapon buffs run out without an event: a slow look every few seconds
    NS.LK.tick("bui-remind", 5, R.update)
    R.update()
  end,
  disable = function() NS.LK.untick("bui-remind") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod == "reminders" and R.on then R.update(); if key == "cursor" or key == "gcd" then R.ringSync(); R.gcd() end end
end)

-- ================================================================ (1.60) buffs and debuffs
-- Your buffs and debuffs in place of the game's icons by the minimap: two frames of their own (Buffs, with your
-- weapon oils and poisons first, and Debuffs), each moved and sized in move-frames mode, in the Soft Slate look with
-- the time left under each icon. They're the game's own secure aura header (SecureAuraHeaderTemplate), so the game
-- picks the auras and right-clicking a buff cancels it, in combat too; we only dress the icons and write their time.
-- A client without the header gets plain icons we lay out ourselves (no right-click). Hidden values: the picture goes
-- straight to the texture; a hidden timer is handed to the game's own cooldown numbers when it offers a duration
-- object, else left out.
local A = {on = false, frames = {}, secure = false, hidden = {}, dirty = false}
NS.auras = A
A.GAP = 4
A.TEXT = 12 -- room for the time under an icon
A.MAX = {buffs = 32, debuffs = 16}
A.FILTER = {buffs = "HELPFUL", debuffs = "HARMFUL"}
A.NAME = {buffs = "Buffs", debuffs = "Debuffs"}
A.HARM = {0.8, 0.15, 0.15}
A.GAME = {"BuffFrame", "DebuffFrame", "TemporaryEnchantFrame"}

-- icon size, icons per row, the step from one icon to the next, the height of a row (icon and its time)
function A.dims()
  local size = tonumber(NS.get("auras", "size")) or 32
  local per = tonumber(NS.get("auras", "perRow")) or 12
  local rowH = size + (NS.get("auras", "timers") and A.TEXT or 0) + A.GAP
  return size, per, size + A.GAP, rowH
end
function A.rows(kind) local _, per = A.dims(); return math.ceil(A.MAX[kind] / per) end
-- "2 h", "60 m", "45 s": the time left, the way the game writes it
function A.fmt(s)
  if type(s) ~= "number" or s <= 0 then return "" end
  if s >= 3600 then return string.format(L["%d h"], math.ceil(s / 3600)) end
  if s >= 60 then return string.format(L["%d m"], math.ceil(s / 60)) end
  return string.format(L["%d s"], math.floor(s + 0.5))
end

-- ---------------------------------------------------------------- one icon
function A.dress(b, kind)
  local K = NS.kit
  b.aKind, b.aIndex, b.aFilter, b.aSlot, b.aExp, b.aAid = kind, false, false, false, false, false
  K.dress(b, K.C.card, 0.92, K.C.edge, 4)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetPoint("TOPLEFT", 2, -2); b.cd:SetPoint("BOTTOMRIGHT", -2, 2)
  if b.cd.SetDrawSwipe then b.cd:SetDrawSwipe(false) end
  if b.cd.SetDrawEdge then b.cd:SetDrawEdge(false) end
  if b.cd.SetDrawBling then b.cd:SetDrawBling(false) end
  b.over = CreateFrame("Frame", nil, b); b.over:SetAllPoints(); b.over:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
  b.count = NS.unitText(b.over, 11, true)
  b.count:SetPoint("BOTTOMRIGHT", 1, 1)
  b.time = NS.unitText(b.over, 10)
  b.time:SetPoint("TOP", b, "BOTTOM", 0, -2)
  b.time:SetJustifyH("CENTER")
  pcall(b.SetScript, b, "OnEnter", A.enter)
  pcall(b.SetScript, b, "OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end
function A.enter(b)
  if not GameTooltip then return end
  GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
  if b.aSlot then pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", b.aSlot)
  elseif b.aAid and GameTooltip.SetUnitAuraByAuraInstanceID then
    pcall(GameTooltip.SetUnitAuraByAuraInstanceID, GameTooltip, "player", b.aAid)
  elseif b.aIndex then pcall(GameTooltip.SetUnitAura, GameTooltip, "player", b.aIndex, b.aFilter) end
  GameTooltip:Show()
end
local function plain(v) return not NS.issecret(v) and v ~= nil end
function A.tint(b, c) if b.edge and b.edge.SetVertexColor then b.edge:SetVertexColor(c[1], c[2], c[3], 1) end end
-- a weapon slot's temporary enchant: on, seconds left, charges (main hand 16, off hand 17)
function A.weapon(slot)
  local hm, em, cm, _, ho, eo, co = NS.V(rawget(_G, "GetWeaponEnchantInfo"))
  if slot == 16 then return hm and true or false, em, cm end
  return ho and true or false, eo, co
end
-- what an icon shows: its aura's picture, stacks, kind and time (or the weapon's)
function A.fill(b, aura)
  local C = NS.kit.C
  b.aExp, b.aAid = false, false
  local secretTime = false
  if b.aSlot then
    local on, ms, charges = A.weapon(b.aSlot)
    if not on then return false end
    pcall(b.icon.SetTexture, b.icon, NS.V(rawget(_G, "GetInventoryItemTexture"), "player", b.aSlot))
    A.tint(b, C.line)
    b.count:SetText(type(charges) == "number" and charges > 1 and tostring(charges) or "")
    if type(ms) == "number" and ms > 0 then b.aExp = GetTime() + ms / 1000 end
  else
    local a = aura or (b.aIndex and NS.uf.readAura("player", b.aIndex, b.aFilter))
    if not a then return false end
    local ok, accepted = pcall(b.icon.SetTexture, b.icon, a.icon)
    if not ok or (plain(accepted) and accepted == false) then return false end
    b.aAid = a.aid or false
    local c = C.edge
    if b.aKind == "debuffs" then
      c = A.HARM
      if plain(a.kind) and NS.uf.DEBUFF_COLOUR[a.kind] then c = NS.uf.DEBUFF_COLOUR[a.kind] end
    end
    A.tint(b, c)
    if plain(a.count) then
      b.count:SetText(type(a.count) == "number" and a.count > 1 and tostring(a.count) or "")
    else
      -- hidden stacks: the game's own text for them, where it has the call
      local show = NS.api("UnitAuras", "GetAuraApplicationDisplayCount")
      local t = show and b.aAid and NS.raw(show, "player", b.aAid, 2, 99)
      if not pcall(b.count.SetText, b.count, t) then b.count:SetText("") end
    end
    if plain(a.duration) and plain(a.expires) then
      if type(a.duration) == "number" and a.duration > 0 and type(a.expires) == "number" then b.aExp = a.expires end
    else secretTime = true end
  end
  -- a hidden timer: the game's cooldown numbers from its duration object (no swipe), else nothing
  local cdOn = false
  if secretTime and b.aAid and NS.get("auras", "timers") then
    local dur = NS.api("UnitAuras", "GetAuraDuration")
    local obj = dur and NS.raw(dur, "player", b.aAid)
    if obj ~= nil and b.cd.SetCooldownFromDurationObject then
      if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(false) end
      cdOn = pcall(b.cd.SetCooldownFromDurationObject, b.cd, obj)
    end
  end
  if not cdOn and b.cd.Clear then b.cd:Clear() end
  A.clock(b)
  return true
end
-- the time under one icon (every half second while it shows)
function A.clock(b)
  if not NS.get("auras", "timers") or not b.aExp then b.time:SetText(""); return end
  local left = b.aExp - GetTime()
  local C = NS.kit.C
  local c = left < 60 and C.text or C.mute
  b.time:SetTextColor(c[1], c[2], c[3], 1)
  b.time:SetText(A.fmt(left))
end

-- ---------------------------------------------------------------- the two frames
-- the game's secure header when this client has it; nil if not
function A.makeSecure(kind)
  if not rawget(_G, "SecureAuraHeader_Update") then return nil end
  local ok, h = pcall(CreateFrame, "Frame", "BeautifulUI_" .. A.NAME[kind], UIParent, "SecureAuraHeaderTemplate")
  if not ok or type(h) ~= "table" then return nil end
  h:Hide()
  h:SetAttribute("unit", "player")
  h:SetAttribute("filter", A.FILTER[kind])
  h:SetAttribute("template", "SecureActionButtonTemplate")
  h:SetAttribute("sortMethod", "INDEX")
  h:SetAttribute("sortDirection", "+")
  -- a child the game makes past ours (more auras than we made) can still be right-clicked off
  if kind == "buffs" then h:SetAttribute("initialConfigFunction", [[self:SetAttribute("type2", "cancelaura")]]) end
  h.kids = {}
  local function kid(attr, name)
    local b = CreateFrame("Button", name, h, "SecureActionButtonTemplate")
    if kind == "buffs" then b:SetAttribute("type2", "cancelaura") end
    if b.RegisterForClicks then b:RegisterForClicks("RightButtonUp") end
    A.dress(b, kind)
    if b.HookScript then
      b:HookScript("OnAttributeChanged", function(self, k, v)
        if NS.issecret(v) then return end
        if k == "index" then self.aIndex = v or false
        elseif k == "filter" then self.aFilter = v or false
        elseif k == "target-slot" then self.aSlot = v or false
        else return end
        A.dirty = true
      end)
    end
    h:SetAttribute(attr, b)
    table.insert(h.kids, b)
    return b
  end
  for i = 1, A.MAX[kind] do kid("child" .. i, "BeautifulUI_" .. A.NAME[kind] .. i) end
  if kind == "buffs" then
    h:SetAttribute("includeWeapons", NS.get("auras", "weapons") and 1 or 0)
    h:SetAttribute("weaponTemplate", "SecureActionButtonTemplate")
    for w = 1, 2 do kid("tempEnchant" .. w, "BeautifulUI_TempEnchant" .. w) end
  end
  -- a child the game made itself gets dressed when it's first given an aura
  if h.HookScript then
    h:HookScript("OnAttributeChanged", function(self, k, v)
      if type(k) == "string" and (k:find("^child") or k:find("^tempEnchant")) and type(v) == "table" and not rawget(v, "aKind") then
        A.dress(v, kind); table.insert(self.kids, v); A.dirty = true
      end
    end)
  end
  return h
end
-- plain icons, laid out by us
function A.makePlain(kind, backup)
  local name = "BeautifulUI_" .. A.NAME[kind]
  local h = CreateFrame("Frame", backup and (name .. "Display") or name, UIParent)
  if backup then h:Hide() end
  h.kids, h.secure = {}, false
  for i = 1, A.MAX[kind] + (kind == "buffs" and 2 or 0) do
    local b = CreateFrame("Button", nil, h)
    A.dress(b, kind)
    if backup then b:EnableMouse(true) end -- keep clicks off any mismatched secure button below
    b:Hide()
    h.kids[i] = b
  end
  return h
end
-- size, rows and direction: the header's attributes (or our own grid), and each icon's size
function A.layout(kind)
  local h = A.frames[kind]
  if not h then return end
  local size, per, step, rowH = A.dims()
  local left = NS.get("auras", "grow") ~= "right"
  local rows = A.rows(kind)
  local w, hh = per * step - A.GAP, rows * rowH - A.GAP
  h.point, h.xOff, h.per, h.rowH, h.rows = left and "TOPRIGHT" or "TOPLEFT", left and -step or step, per, rowH, rows
  NS.LK.safe("auras " .. kind, function()
    h:SetSize(w, hh)
    for _, b in ipairs(h.kids) do b:SetSize(size, size) end
    if h.secure then
      local display = h.display
      display:SetFrameLevel(h:GetFrameLevel() + 8)
      display.point, display.xOff, display.per, display.rowH, display.rows = h.point, h.xOff, h.per, h.rowH, h.rows
      display:SetAllPoints(h)
      for _, b in ipairs(display.kids) do b:SetSize(size, size) end
      h:SetAttribute("point", h.point)
      h:SetAttribute("xOffset", h.xOff)
      h:SetAttribute("yOffset", 0)
      h:SetAttribute("wrapAfter", per)
      h:SetAttribute("wrapXOffset", 0)
      h:SetAttribute("wrapYOffset", -rowH)
      h:SetAttribute("maxWraps", rows)
      h:SetAttribute("minWidth", w)
      h:SetAttribute("minHeight", hh)
      if kind == "buffs" then h:SetAttribute("includeWeapons", NS.get("auras", "weapons") and 1 or 0) end
    end
    if NS.mover then NS.mover.place(kind); if NS.mover.on then NS.mover.syncBoxes() end end
  end)
  A.dirty = true
end
-- Keep only player instance IDs between scans. Every icon must still be
-- confirmed by the game, so an expired effect cannot survive a failed scan.
local known = {buffs = {}, debuffs = {}}
local function remember(kind, id)
  if plain(id) then known[kind][id] = true end
end
local function changed(unit, info)
  if unit ~= "player" then return end
  A.dirty = true
  if not plain(info) or type(info) ~= "table" then return end
  if plain(info.removedAuraInstanceIDs) then
    for _, id in ipairs(info.removedAuraInstanceIDs) do
      if plain(id) then known.buffs[id], known.debuffs[id] = nil, nil end
    end
  end
  if plain(info.addedAuras) then
    for _, a in ipairs(info.addedAuras) do
      if plain(a) then
        if plain(a.isHelpful) and a.isHelpful then remember("buffs", a.auraInstanceID)
        elseif plain(a.isHarmful) and a.isHarmful then remember("debuffs", a.auraInstanceID) end
      end
    end
  end
end

local function byID(get, id)
  local a = NS.raw(get, "player", id)
  if not plain(a) or type(a) ~= "table" then return end
  local icon = a.icon
  if not NS.issecret(icon) and icon == nil then return end
  return {aid = id, icon = icon, count = a.applications, kind = a.dispelName,
    duration = a.duration, expires = a.expirationTime}
end

function A.list(kind)
  local out, seen = {}, {}
  local filter = A.FILTER[kind]
  if kind == "buffs" and NS.get("auras", "weapons") then
    for _, slot in ipairs({16, 17}) do if A.weapon(slot) then table.insert(out, {slot = slot}) end end
  end
  local get = NS.api("UnitAuras", "GetAuraDataByAuraInstanceID")
  local combat = NS.LK.inCombat()
  local ids = combat and get and NS.V(NS.api("UnitAuras", "GetUnitAuraInstanceIDs"), "player", filter)
  local function add(aura, i)
    if not aura then return end
    if plain(aura.aid) then
      if seen[aura.aid] then return end
      seen[aura.aid] = true
    end
    out[#out+1] = {index = i, aura = aura}
  end
  -- Prefer the game's ordered list during combat. A missing entry in the
  -- middle must not discard the rest of the row.
  if type(ids) == "table" and #ids > 0 then
    for i, id in ipairs(ids) do
      local aura
      if plain(id) then aura = byID(get, id) end
      add(aura or NS.uf.readAura("player", i, filter), i)
    end
  else
    for i = 1, 40 do
      local aura = NS.uf.readAura("player", i, filter)
      if not aura then break end
      add(aura, i)
    end
    if combat and get and type(ids) ~= "table" then
      for id in pairs(known[kind]) do
        if not seen[id] then add(byID(get, id)) end
      end
    end
  end
  if combat and get and type(ids) ~= "table" then
    -- Retry IDs on the next tick if a read failed. Never draw a cached icon.
    for id in pairs(known[kind]) do seen[id] = true end
  end
  known[kind] = seen
  return out
end

local function report(err)
  A.dirty = true
  if not NS.issecret(err) and NS.selfCheck then NS.selfCheck.record("player auras", err) end
end
local function fillIcon(b, aura)
  local ok, drawn = pcall(A.fill, b, aura)
  if not ok then report(drawn); return false end
  return drawn
end
function A.plainUpdate(kind, display, list)
  local h = display or A.frames[kind]
  local n = 0
  local most = (h.per or 12) * (h.rows or 1)
  for _, it in ipairs(list or A.list(kind)) do
    local b = h.kids[n + 1]
    if not b or n >= most then break end
    b.aIndex, b.aFilter, b.aSlot = it.index or false, A.FILTER[kind], it.slot or false
    if fillIcon(b, it.aura) then
      local tick, cycle = n % h.per, math.floor(n / h.per)
      b:ClearAllPoints()
      b:SetPoint(h.point, h, h.point, tick * h.xOff, -cycle * h.rowH)
      b:Show()
      n = n + 1
    end
  end
  for i = n + 1, #h.kids do h.kids[i]:Hide() end
  h.count = n
end
-- every icon showing now
function A.shownOf(kind)
  local out = {}
  local h = A.frames[kind]
  if h and h.secure and h.display:IsShown() then h = h.display end
  for _, b in ipairs(h and h.kids or {}) do if b:IsShown() then table.insert(out, b) end end
  return out
end
local function updateRow(kind, h)
  if not h.secure then A.plainUpdate(kind); return end
  local list = NS.LK.inCombat() and A.list(kind) or {}
  if not NS.LK.inCombat() then known[kind] = {} end
  local n, regular = 0, 0
  for _, b in ipairs(h.kids) do
    if b:IsShown() then
      b.aIndex = NS.V(b.GetAttribute, b, "index") or b.aIndex
      b.aFilter = NS.V(b.GetAttribute, b, "filter") or A.FILTER[kind]
      b.aSlot = NS.V(b.GetAttribute, b, "target-slot") or b.aSlot
      if fillIcon(b) then
        n = n + 1
        if not b.aSlot then regular = regular + 1; remember(kind, b.aAid) end
      end
    end
  end
  local display = h.display
  local expected = 0
  for _, it in ipairs(list) do if it.aura then expected = expected + 1 end end
  -- One working button or weapon enchant does not mean the row is complete.
  if NS.LK.inCombat() and (regular < expected or n < #list or not h:IsShown()) then
    if display:GetScale() ~= h:GetScale() then display:SetScale(h:GetScale()) end
    A.plainUpdate(kind, display, list)
    display:SetAlpha(h:GetAlpha())
    display:SetShown(display.count > 0)
    if display:IsShown() then n = display.count end
  else display:Hide() end
  h.count = n
end
function A.update()
  if not A.on then return end
  A.dirty = false
  for kind, h in pairs(A.frames) do
    local ok, err = pcall(updateRow, kind, h)
    if not ok then report(err) end
  end
end
function A.tick()
  A.ticks = (A.ticks or 0) + 1
  -- plain mode has no event for a weapon buff running out: a fresh look every couple of seconds
  if A.dirty or NS.LK.inCombat() or (not (A.frames.buffs and A.frames.buffs.secure) and A.ticks % 4 == 0) then A.update(); return end
  for _, h in pairs(A.frames) do for _, b in ipairs(h.kids) do if b.aExp and b:IsShown() then A.clock(b) end end end
end

-- ---------------------------------------------------------------- move-frames mode: samples when there are none
A.SAMPLES = {buffs = {{135987, "52 m"}, {135932, ""}, {136078, "28 m"}, {135964, "9 m"}, {132333, "45 s"}},
  debuffs = {{136071, "12 s", {0.2, 0.6, 1}}, {136118, "4 s", {0, 0.6, 0}}}}
function A.preview(p, e, w, hgt)
  local K = NS.kit
  local h = A.frames[e.id]
  local size = A.dims()
  for i, s in ipairs(A.SAMPLES[e.id] or {}) do
    local b = CreateFrame("Frame", nil, p)
    b:SetSize(size, size)
    K.dress(b, K.C.card, 0.92, s[3] or (e.id == "debuffs" and A.HARM) or K.C.edge, 4)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetTexture(s[1])
    if NS.get("auras", "timers") and s[2] ~= "" then
      local tx = NS.unitText(b, 10); tx:SetPoint("TOP", b, "BOTTOM", 0, -2); tx:SetText(s[2])
    end
    local pt = h and h.point or "TOPRIGHT"
    b:SetPoint(pt, p, pt, (i - 1) * (h and h.xOff or -(size + A.GAP)), 0)
  end
end

NS.module("auras", {name = "Buffs and debuffs", order = 13.5, other = {"BuffFrame", "AuraFrame"},
  enable = function()
    A.on = true
    if NS.mover and NS.mover.PV then NS.mover.PV.auras = A.preview end
    if NS.mover and NS.mover.PAGE then NS.mover.PAGE.auras = "reminders" end
    for _, kind in ipairs({"buffs", "debuffs"}) do
      local h = A.makeSecure(kind)
      if h then h.secure = true; h.display = A.makePlain(kind, true); A.secure = true else h = A.makePlain(kind); h.secure = false end
      A.frames[kind] = h
      A.layout(kind)
      NS.scaleFrame(h)
      NS.mover.add(h, kind, L[A.NAME[kind]], "auras", {preview = "auras", real = function() return A.shownOf(kind) end})
      NS.fader.add(h, function() return NS.get("auras", "show") end, nil, "auras")
      h:Show()
    end
    for _, name in ipairs(A.GAME) do if NS.hideGame(name) then table.insert(A.hidden, name) end end
    NS.on("UNIT_AURA", changed)
    for _, ev in ipairs({"PLAYER_ENTERING_WORLD", "UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED"}) do
      NS.on(ev, function() A.dirty = true end)
    end
    NS.on("PLAYER_REGEN_DISABLED", function() A.dirty = true end)
    NS.on("PLAYER_REGEN_ENABLED", A.update)
    NS.on("BUI_MOVER", function() A.dirty = true end)
    -- The shared ticker removes a callback that throws. Keep these rows
    -- retryable even after a transient widget or client error.
    NS.LK.tick("bui-auras", 0.5, function()
      local ok, err = pcall(A.tick)
      if not ok then report(err) end
    end)
    A.update()
  end,
  disable = function() NS.LK.untick("bui-auras") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "auras" or not A.on then return end
  if key == "size" or key == "perRow" or key == "grow" or key == "timers" or key == "weapons" then
    for kind in pairs(A.frames) do A.layout(kind) end
  end
  A.update()
end)
