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
local function session(rows, mode)
  local E = rawget(_G, "Enum") or {}
  local kind = E.DamageMeterType and E.DamageMeterType[mode]
  local scope = E.DamageMeterSessionType and E.DamageMeterSessionType[M.scope]
  local get = NS.api("DamageMeter", "GetCombatSessionFromType")
  if not (get and kind and scope) then return L["Combat sessions unavailable"] end
  local data = NS.V(get, scope, kind)
  local sources = type(data) == "table" and readable(data.combatSources)
  local hidden = type(data) == "table" and NS.issecret(data.combatSources)
  if type(sources) == "table" then
    for _, src in ipairs(sources) do
      if not NS.issecret(src) and type(src) == "table" then
        local total, rate = amount(src.totalAmount), amount(src.amountPerSecond)
        local name = readable(src.name)
        if total and type(name) == "string" then
          rows[#rows+1] = {name = name, class = readable(src.classFilename), value = total,
            text = short(total) .. (rate and ("   " .. short(rate) .. "/s") or "")}
        else hidden = true end
      else hidden = true end
    end
  end
  if hidden then return L["Some combat data is hidden"] end
  return L["Waiting for combat data"]
end
local function threat(rows)
  if not UnitDetailedThreatSituation then return L["Threat unavailable"] end
  if not NS.V(UnitCanAttack, "player", "target") then return L["Select a hostile target"] end
  local function add(unit)
    local tank, _, scaled, raw, points = NS.V(UnitDetailedThreatSituation, unit, "target")
    local pct = amount(raw) or amount(scaled)
    local name = NS.V(UnitName, unit)
    if not (pct and name) then return end
    local _, class = NS.V(UnitClass, unit)
    local value = amount(points)
    rows[#rows+1] = {name = name, class = class, value = pct,
      text = (tank and "* " or "") .. (value and short(value) .. "   " or "") .. string.format("%.0f%%", pct)}
  end
  local raid = NS.V(IsInRaid)
  if not raid then add("player"); if NS.V(UnitExists, "pet") then add("pet") end end
  local count = raid and NS.V(GetNumGroupMembers) or NS.V(GetNumSubgroupMembers)
  for i = 1, count or 0 do
    local prefix = raid and "raid" or "party"
    add(prefix .. i)
    if NS.V(UnitExists, prefix .. "pet" .. i) then add(prefix .. "pet" .. i) end
  end
  return L["No threat on this target"]
end

function M.refresh()
  local rows = {}
  local mode = M.mode
  local empty
  if mode == "Threat" then empty = threat(rows) else empty = session(rows, mode) end
  table.sort(rows, function(a,b)
    if a.value == b.value then return a.name < b.name end
    return a.value > b.value
  end)
  M.offset = math.max(0, math.min(M.offset, #rows - M.visible))
  local max = rows[1] and math.max(1, rows[1].value) or 1
  local colours = rawget(_G, "RAID_CLASS_COLORS") or {}
  for i, line in ipairs(M.rows) do
    local v = rows[M.offset+i]
    line:SetShown(v ~= nil)
    if v then
      local c = colours[v.class]
      local accent = NS.kit.C.line
      line.fill:SetColorTexture(c and c.r or accent[1], c and c.g or accent[2], c and c.b or accent[3], .48)
      line.fill:SetWidth(math.max(1, 268 * v.value / max))
      line.name:SetText((M.offset+i) .. ". " .. v.name)
      line.total:SetText(v.text)
    end
  end
  M.empty:SetText(#rows == 0 and empty or "")
  M.scopeButton:SetShown(mode ~= "Threat")
  M.scopeButton.t:SetText(M.scope == "Current" and L["Current"] or L["Overall"])
  M.caption:SetText(mode == "Threat" and (NS.V(UnitName, "target") or L["Threat"]) or
    (mode == "DamageDone" and L["Damage and DPS"] or L["Healing and HPS"]))
  local range = #rows > M.visible and string.format("%d-%d/%d", M.offset+1, M.offset+M.visible, #rows) or ""
  M.range:SetText(range)
end

function M.select(mode)
  M.mode, M.offset = mode, 0
  for key, button in pairs(M.tabs) do button:SetOn(key == mode) end
  M.refresh()
end
local function build()
  local K = NS.kit
  local f = CreateFrame("Frame", "BeautifulUI_CombatMeters", UIParent)
  M.frame = f
  f:SetSize(284, 186)
  K.dress(f, K.C.card, .92, K.C.line, 8)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta) M.offset = M.offset - delta; M.refresh() end)
  local function tab(mode, label, x)
    local b = K.button(f, label, 88, 23)
    b:SetPoint("TOPLEFT", x, -7)
    b:SetScript("OnClick", function() M.select(mode) end)
    M.tabs[mode] = b
  end
  tab("DamageDone", L["Damage"], 8)
  tab("Threat", L["Threat"], 98)
  tab("HealingDone", L["Healing"], 188)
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
    local line = CreateFrame("Frame", nil, f)
    line:SetSize(268, 19)
    line:SetPoint("TOPLEFT", 8, -56 - (i-1)*21)
    line.fill = line:CreateTexture(nil, "BACKGROUND")
    line.fill:SetPoint("LEFT")
    line.fill:SetHeight(19)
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
end

NS.module("meter", {name = "Combat meters", order = 15, other = {"DamageMeters"},
  enable = function()
    build()
    NS.on("PLAYER_TARGET_CHANGED", function() if M.mode == "Threat" then M.select("Threat") end end)
    NS.LK.tick("bui-meter", .5, function()
      if M.frame:IsShown() and M.frame:GetAlpha() > 0 then M.refresh() end
    end)
  end,
  disable = function() NS.LK.untick("bui-meter"); M.frame:Hide() end})
