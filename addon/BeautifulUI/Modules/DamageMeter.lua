-- Beautiful UI combat meters. Read the client's sessions and live target threat.
local _, NS = ...
local L = NS.L
local M = {offset = 0, rows = {}, tabs = {}, visible = 6}
NS.meter = M

local function readable(v)
  if not NS.issecret(v) then return v end
end
local function amount(v)
  if not NS.issecret(v) and type(v) == "number" and v >= 0 then return v end
end
local function short(n)
  if n >= 1000000 then return string.format("%.2fM", n / 1000000) end
  if n >= 1000 then return string.format("%.1fk", n / 1000) end
  return string.format("%.0f", n)
end
local function session(rows, mode, period)
  local E = rawget(_G, "Enum") or {}
  local kind = E.DamageMeterType and E.DamageMeterType[mode]
  local scope = E.DamageMeterSessionType and E.DamageMeterSessionType[period]
  local get = NS.api("DamageMeter", "GetCombatSessionFromType")
  if not (get and kind and scope) then return L["Combat sessions unavailable"] end
  local data = NS.V(get, scope, kind)
  local sources = type(data) == "table" and readable(data.combatSources)
  -- The session maximum also covers sources outside the visible six rows.
  if type(data) == "table" then rows.maximum = data.maxAmount end
  local native = false
  local hidden = type(data) == "table" and NS.issecret(data.combatSources)
  if type(sources) == "table" then
    for _, src in ipairs(sources) do
      if not NS.issecret(src) and type(src) == "table" then
        local total, rate = amount(src.totalAmount), amount(src.amountPerSecond)
        local name = readable(src.name)
        if NS.issecret(src.totalAmount) or NS.issecret(src.amountPerSecond) or NS.issecret(src.name) then
          -- Opaque values can be passed to supported widgets. Do not use
          -- them in comparisons, arithmetic, concatenation or a saved snapshot.
          native = true
          rows[#rows+1] = {native = true, name = src.name, class = readable(src.classFilename),
            value = src.totalAmount, rate = src.amountPerSecond}
        elseif total and type(name) == "string" then
          rows[#rows+1] = {name = name, class = readable(src.classFilename), value = total,
            text = short(total) .. (rate and ("   " .. short(rate) .. "/s") or "")}
        else hidden = true end
      else hidden = true end
    end
  end
  if native then return L["Some combat data is hidden"], false, true end
  if hidden then return L["Some combat data is hidden"] end
  return L["Waiting for combat data"], #rows > 0
end

-- Overall can temporarily return empty, partial or restricted data on a new
-- pull. Retain complete display rows, never add Current to Overall ourselves.
local overall = {}
local function results(mode, period)
  local rows = {}
  local ok, message, complete, native = pcall(session, rows, mode, period)
  if native then return rows, message, false, true end
  if not ok then rows, message = {}, L["Some combat data is hidden"] end
  if period == "Overall" then
    local previous = overall[mode]
    local total = 0
    for _, row in ipairs(rows) do total = total + row.value end
    if previous and (not complete or total < previous.total or #rows < #previous.rows) then
      return previous.rows, message, true
    end
    if complete and not NS.issecret(rows.maximum) then overall[mode] = {rows = rows, total = total} end
  end
  return rows, message
end

local function snapshot()
  results("DamageDone", "Overall")
  results("HealingDone", "Overall")
end
local function threat(rows)
  if not UnitDetailedThreatSituation then return L["Threat unavailable"] end
  if not NS.V(UnitCanAttack, "player", "target") then return L["Select a hostile target"] end
  local holder, restricted
  local function add(unit)
    -- A restricted pull percentage must not discard otherwise readable points.
    local ok, tank, _, _, raw, points = pcall(UnitDetailedThreatSituation, unit, "target")
    if not ok or NS.issecret(points) then restricted = true; return end
    local value = amount(points)
    if not value or value == 0 then return end
    local name = NS.V(UnitName, unit)
    if not name then restricted = true; return end
    local _, class = NS.V(UnitClass, unit)
    tank = readable(tank)
    if tank then holder = value end
    rows[#rows+1] = {name = name, class = class, value = value, tank = tank, raw = amount(raw)}
  end
  local raid = NS.V(IsInRaid)
  if not raid then add("player"); if NS.V(UnitExists, "pet") then add("pet") end end
  local count = raid and NS.V(GetNumGroupMembers) or NS.V(GetNumSubgroupMembers)
  for i = 1, count or 0 do
    local prefix = raid and "raid" or "party"
    add(prefix .. i)
    if NS.V(UnitExists, prefix .. "pet" .. i) then add(prefix .. "pet" .. i) end
  end
  -- Raw percentage can stop updating for the holder. Scaled percentage
  -- measures distance to pulling aggro and is not comparable across units.
  for _, row in ipairs(rows) do
    local pct = holder and (100 * row.value / holder) or row.raw
    row.text = (row.tank and "* " or "") .. short(row.value) ..
      (pct and string.format("   %.0f%%", pct) or "")
  end
  if restricted then return L["Threat restricted by the game"], true end
  return L["No threat on this target"]
end

local function nativeTotal(label, total, rate)
  local ab = rawget(_G, "AbbreviateLargeNumbers") or rawget(_G, "AbbreviateNumbers")
  if ab then
    if NS.issecret(rate) or type(rate) == "number" then
      label:SetFormattedText("%s   %s/s", ab(total), ab(rate))
    else label:SetText(ab(total)) end
  else label:SetText(total) end
end

function M.refresh()
  local rows = {}
  local mode = M.mode
  local empty, saved, native, partial
  if mode == "Threat" then empty, partial = threat(rows)
  else rows, empty, saved, native = results(mode, M.scope) end
  if not native then
    table.sort(rows, function(a,b)
      if a.value == b.value then return a.name < b.name end
      return a.value > b.value
    end)
  end
  M.offset = math.max(0, math.min(M.offset, #rows - M.visible))
  local max = 1
  if NS.issecret(rows.maximum) or (type(rows.maximum) == "number" and rows.maximum > 0) then
    max = rows.maximum
  elseif native then max = rows[1].value
  elseif rows[1] then max = math.max(1, rows[1].value) end
  local colours = rawget(_G, "RAID_CLASS_COLORS") or {}
  for i, line in ipairs(M.rows) do
    local v = rows[M.offset+i]
    line:SetShown(v ~= nil)
    if v then
      local c = colours[v.class]
      local accent = NS.kit.C.line
      line:SetStatusBarColor(c and c.r or accent[1], c and c.g or accent[2], c and c.b or accent[3], .48)
      if not pcall(line.SetMinMaxValues, line, 0, max) or not pcall(line.SetValue, line, v.value) then
        line:SetMinMaxValues(0, 1)
        line:SetValue(0)
      end
      if v.native then
        line.name:SetText("")
        line.total:SetText("")
        if not pcall(line.name.SetFormattedText, line.name, "%d. %s", M.offset+i, v.name) then
          pcall(line.name.SetText, line.name, v.name)
        end
        if not pcall(nativeTotal, line.total, v.value, v.rate) then pcall(line.total.SetText, line.total, v.value) end
      else
        line.name:SetText((M.offset+i) .. ". " .. v.name)
        line.total:SetText(v.text)
      end
    end
  end
  M.empty:SetText(#rows == 0 and empty or "")
  M.scopeButton:SetShown(mode ~= "Threat")
  M.scopeButton.t:SetText(M.scope == "Current" and L["Current"] or L["Overall"])
  M.caption:SetText(partial and #rows > 0 and L["Partial threat"] or saved and L["Last known"] or mode == "Threat" and (NS.V(UnitName, "target") or L["Threat"]) or
    (mode == "DamageDone" and L["Damage and DPS"] or L["Healing and HPS"]))
  local range = #rows > M.visible and string.format("%d-%d/%d", M.offset+1, M.offset+M.visible, #rows) or ""
  M.range:SetText(range)
end

function M.select(mode)
  M.mode, M.offset = mode, 0
  for key, button in pairs(M.tabs) do button:SetOn(key == mode) end
  M.refresh()
end
-- Direct dragging uses the same profile position, scale and undo as Move frames.
local function stopDrag()
  if not M.dragging then return end
  M.dragging = false
  M.frame:StopMovingOrSizing()
  local x, y = NS.mover.centreOf(M.frame)
  NS.mover.save("meter", x, y, true)
end
local function syncLock()
  local locked = NS.get("meter", "locked")
  if locked then stopDrag() end
  M.grip:EnableMouse(not locked)
  M.lock.icon:SetTexture(locked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
  M.lock.tip = locked and L["Unlock to drag the meter by its heading outside combat."] or L["Drag the heading to move the meter. Click to lock it."]
end
NS.on("BUI_SET", function(mod, key)
  if mod == "meter" and key == "locked" and M.lock then syncLock() end
end)
local function build()
  local K = NS.kit
  local f = CreateFrame("Frame", "BeautifulUI_CombatMeters", UIParent)
  M.frame = f
  f:SetSize(284, 186)
  K.dress(f, K.C.card, .92, K.C.line, 8)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  M.lock = K.button(f, "", 22, 23)
  M.lock:SetPoint("TOPRIGHT", -8, -7)
  M.lock.icon = M.lock:CreateTexture(nil, "OVERLAY")
  M.lock.icon:SetSize(15, 15)
  M.lock.icon:SetPoint("CENTER")
  M.lock:SetScript("OnClick", function()
    NS.set("meter", "locked", not NS.get("meter", "locked"))
    if NS.options then NS.options.syncAll() end
  end)
  M.grip = CreateFrame("Frame", nil, f)
  M.grip:SetPoint("TOPLEFT", 6, -31)
  M.grip:SetSize(192, 24)
  M.grip:RegisterForDrag("LeftButton")
  M.grip:SetScript("OnDragStart", function()
    if NS.get("meter", "locked") or NS.LK.inCombat() or NS.mover.on then return end
    M.dragging = true
    f:StartMoving()
  end)
  M.grip:SetScript("OnDragStop", stopDrag)
  NS.on("PLAYER_REGEN_DISABLED", stopDrag)
  syncLock()
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta) M.offset = M.offset - delta; M.refresh() end)
  local function tab(mode, label, x)
    local b = K.button(f, label, 80, 23)
    b:SetPoint("TOPLEFT", x, -7)
    b:SetScript("OnClick", function() M.select(mode) end)
    M.tabs[mode] = b
  end
  tab("DamageDone", L["Damage"], 8)
  tab("Threat", L["Threat"], 90)
  tab("HealingDone", L["Healing"], 172)
  M.scope = "Current"
  M.scopeButton = K.button(f, L["Current"], 75, 20)
  M.scopeButton:SetPoint("TOPRIGHT", -8, -33)
  M.scopeButton:SetScript("OnClick", function()
    M.scope = M.scope == "Current" and "Overall" or "Current"
    M.offset = 0
    M.refresh()
  end)
  M.caption = K.text(f, 11, K.C.text)
  M.caption:SetPoint("TOPLEFT", 10, -37)
  M.caption:SetWidth(130)
  M.caption:SetWordWrap(false)
  M.caption:SetJustifyH("LEFT")
  M.range = K.text(f, 10, K.C.text)
  M.range:SetPoint("TOPRIGHT", -88, -37)
  M.empty = K.text(f, 12, K.C.text)
  M.empty:SetPoint("CENTER", 0, -20)
  for i = 1, M.visible do
    local line = CreateFrame("StatusBar", nil, f)
    line:SetSize(268, 19)
    line:SetPoint("TOPLEFT", 8, -56 - (i-1)*21)
    line:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    line.name = NS.unitText(line, 11, true)
    line.name:SetPoint("LEFT", 4, 0)
    line.name:SetWidth(126)
    line.name:SetWordWrap(false)
    line.name:SetJustifyH("LEFT")
    line.total = NS.unitText(line, 11, true)
    line.total:SetPoint("RIGHT", -4, 0)
    M.rows[i] = line
  end
  NS.mover.add(f, "meter", L["Combat meters"], "meter")
  NS.fader.add(f, function() return NS.get("meter", "show") end, nil, "meter")
  M.select("DamageDone")
  f:Show()
end

NS.module("meter", {name = "Combat meters", order = 15, other = {"DamageMeters"},
  enable = function()
    build()
    -- Forever sends an Overall and a numbered notification for each update.
    -- The two views use session types, so consume only the unnumbered one.
    NS.on("DAMAGE_METER_COMBAT_SESSION_UPDATED", function(kind, id)
      if M.mode == "Threat" or NS.issecret(kind) or NS.issecret(id) then return end
      if id ~= nil and id ~= 0 then return end
      local types = Enum and Enum.DamageMeterType
      if types and kind == types[M.mode] and M.frame:IsShown() then M.refresh() end
    end)
    NS.on("DAMAGE_METER_CURRENT_SESSION_UPDATED", function()
      if M.scope == "Current" and M.mode ~= "Threat" then M.select(M.mode) end
    end)
    NS.on("DAMAGE_METER_RESET", function()
      overall = {}
      if M.mode ~= "Threat" then
        M.offset = 0
        for _, line in ipairs(M.rows) do line:Hide() end
        M.range:SetText("")
        M.empty:SetText(L["Waiting for combat data"])
        M.caption:SetText("")
      end
    end)
    NS.on("PLAYER_ENTERING_WORLD", snapshot)
    NS.on("PLAYER_REGEN_DISABLED", snapshot)
    NS.on("PLAYER_REGEN_ENABLED", snapshot)
    -- Prime both tabs between pulls, including when a different tab is open.
    NS.LK.tick("bui-overall", 3, function()
      if not NS.LK.inCombat() then snapshot() end
    end)
    NS.on("PLAYER_TARGET_CHANGED", function() if M.mode == "Threat" then M.select("Threat") end end)
    local elapsed = 0
    NS.LK.tick("bui-meter", .5, function()
      if not M.frame:IsShown() or M.frame:GetAlpha() == 0 then return end
      elapsed = elapsed + .5
      if M.mode == "Threat" or elapsed >= 2 then
        elapsed = 0
        M.refresh()
      end
    end)
  end,
  disable = function() NS.LK.untick("bui-overall"); NS.LK.untick("bui-meter"); M.frame:Hide() end})
