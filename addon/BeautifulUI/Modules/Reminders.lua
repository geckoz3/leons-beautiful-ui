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
