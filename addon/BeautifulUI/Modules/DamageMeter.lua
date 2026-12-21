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
  local byID = type(period) == "number"
  local scope = byID and period or (E.DamageMeterSessionType and E.DamageMeterSessionType[period])
  local get = NS.api("DamageMeter", byID and "GetCombatSessionFromID" or "GetCombatSessionFromType")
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
            guid = readable(src.sourceGUID), creature = amount(src.sourceCreatureID), rate = rate,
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

-- Compare one DPS or HPS value with a user-supplied sample of other logs.
-- Midranks give ties half credit. Reject mixed text and incomplete values.
function M.percentile(rate, text)
  if not amount(rate) then return end
  local count, below = 0, 0
  for word in text:gmatch("%S+") do
    if not word:match("^%d+%.?%d*$") then return end
    local value = tonumber(word)
    if not value or value == math.huge then return end
    count = count + 1
    below = below + (rate > value and 1 or rate == value and .5 or 0)
  end
  if count >= 2 then return 100 * below / count, count end
end

local function popup(parent, height)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(284, height)
  p:SetFrameStrata("DIALOG")
  p:SetPoint("TOP", parent, "TOP")
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  NS.kit.dress(p, NS.kit.C.deep, 1, NS.kit.C.line, 8)
  p:Hide()
  return p
end

local function dismiss()
  M.menu:Hide()
  M.confirm:Hide()
  M.detail:Hide()
end

local function choose(scope, label)
  dismiss()
  M.scope, M.segment, M.offset = scope, label, 0
  M.refresh()
end

local function showSegments()
  local menu = M.menu
  if menu:IsShown() then menu:Hide(); return end
  dismiss()
  local list = NS.V(NS.api("DamageMeter", "GetAvailableCombatSessions"))
  local choices = {{"Current", L["Current"]}, {"Overall", L["Overall"]}}
  if type(list) == "table" then
    for _, entry in ipairs(list) do
      if not NS.issecret(entry) and type(entry) == "table" and amount(entry.sessionID) then
        local id, name = entry.sessionID, readable(entry.name)
        local seconds = amount(entry.durationSeconds)
        local time = seconds and string.format("  %d:%02d", math.floor(seconds/60), math.floor(seconds%60)) or ""
        choices[#choices+1] = {id, "#" .. id .. "  " .. (name or "") .. time}
      end
    end
  end
  local offset = 0
  local function paint(delta)
    offset = math.max(0, math.min(#choices-6, offset-delta))
    for i, b in ipairs(menu.items) do
      local item = choices[i+offset]
      b:SetShown(item ~= nil)
      if item then
        b.t:SetText(item[2])
        b.tip = item[2]
        b:SetOn(M.scope == item[1])
        b:SetScript("OnClick", function() choose(item[1], item[2]) end)
      end
    end
  end
  menu:SetHeight(34+24*math.min(6,#choices))
  menu:SetScript("OnMouseWheel", function(_, delta) paint(delta) end)
  paint(0)
  menu:Show()
end

local function spellRows(src)
  local byID = type(M.scope) == "number"
  local get = NS.api("DamageMeter", byID and "GetCombatSessionSourceFromID" or "GetCombatSessionSourceFromType")
  local scope = byID and M.scope or Enum.DamageMeterSessionType[M.scope]
  local data = NS.V(get, scope, Enum.DamageMeterType[M.mode], src.guid, src.creature)
  if type(data) ~= "table" or type(readable(data.combatSpells)) ~= "table" then return end
  local rows = {}
  for _, spell in ipairs(data.combatSpells) do
    if NS.issecret(spell) or type(spell) ~= "table" or not amount(spell.totalAmount) then return end
    local id = amount(spell.spellID)
    local name = id and (NS.V(NS.api("Spell","GetSpellName"), id) or NS.V(GetSpellInfo, id))
    local total = amount(data.totalAmount)
    local share = total and total > 0 and string.format("  %.1f%%", 100*spell.totalAmount/total) or ""
    rows[#rows+1] = {name = name or (id and "#"..id or L["Unknown"]), value = spell.totalAmount,
      text = short(spell.totalAmount) .. share}
  end
  table.sort(rows, function(a,b) return a.value > b.value end)
  return rows
end

local function inspect(src)
  if not src or M.mode == "Threat" then return end
  dismiss()
  local p = M.detail
  if NS.LK.inCombat() then NS.say(L["Open spell details after combat."]); return end
  local ok, rows = pcall(spellRows, src)
  if not ok or not rows then rows = {} end
  local metric = M.mode == "DamageDone" and L["DPS"] or L["HPS"]
  p.title:SetText(src.name .. "  " .. (src.rate and short(src.rate) .. " " .. metric or ""))
  p.context:SetText(M.segment or M.scopeButton.t:GetText())
  local offset = 0
  local function paint(delta)
    offset = math.max(0, math.min(#rows-6, offset-delta))
    for i, line in ipairs(p.lines) do
      local row = rows[offset+i]
      line:SetText(row and row.name or (#rows == 0 and i == 1 and L["No spell data"] or ""))
      line.total:SetText(row and row.text or "")
    end
  end
  paint(0)
  p:SetScript("OnMouseWheel", function(_, delta) paint(delta) end)
  p.hint:SetText(string.format(L["Other logs (%s), separated by spaces"],metric))
  p.input:SetText("")
  p.input.box:SetScript("OnTextChanged", function(self)
    local rank, count = M.percentile(src.rate, self:GetText() or "")
    p.result:SetText(rank and string.format(L["Sample percentile %.1f  (%d logs)"], rank, count) or L["Enter at least two rates."])
  end)
  p.result:SetText(src.rate and L["Enter at least two rates."] or L["Rate unavailable"])
  p.input:SetShown(src.rate ~= nil)
  p.hint:SetShown(src.rate ~= nil)
  p:Show()
end

local function buildTools(f, K)
  local menu = popup(f, 180)
  M.menu = menu
  menu:EnableMouseWheel(true)
  menu.items = {}
  local title = K.text(menu, 12, K.C.text)
  title:SetPoint("TOPLEFT", 10, -9)
  title:SetText(L["Segments (scroll for more)"])
  for i=1,6 do
    local b = K.button(menu, "", 268, 22)
    b:SetPoint("TOPLEFT",8,-28-(i-1)*24)
    b.t:SetWidth(258)
    b.t:SetJustifyH("CENTER")
    menu.items[i] = b
  end
  local p = popup(f, 248)
  M.detail = p
  p:EnableMouseWheel(true)
  for _, pane in ipairs({menu,p}) do
    local close = K.button(pane, "x", 20, 20)
    close:SetPoint("TOPRIGHT", -5, -4)
    close:SetScript("OnClick", dismiss)
  end
  local function label(y, width, colour)
    local t = K.text(p, 11, colour or K.C.text)
    t:SetPoint("TOPLEFT", 10, -y)
    t:SetWidth(width)
    return t
  end
  p.title, p.context = label(8,244,K.C.line), label(26,264)
  p.lines = {}
  for i=1,6 do
    local line = label(47+(i-1)*18, 156)
    line.total = K.text(p, 11, K.C.text)
    line.total:SetPoint("TOPRIGHT", -10, -47-(i-1)*18)
    p.lines[i] = line
  end
  p.hint, p.result = label(161,264), label(219,264,K.C.line)
  p.input = K.edit(p,264)
  p.input:SetPoint("TOPLEFT",10,-183)
  p.input.box:SetMaxLetters(8192)
  p:SetScript("OnHide", function() p.input.box:ClearFocus() end)
  local confirm = popup(f, 100)
  M.confirm = confirm
  local msg = K.text(confirm, 12, K.C.text)
  msg:SetPoint("TOPLEFT",10,-10)
  msg:SetWidth(264)
  msg:SetWordWrap(true)
  msg:SetText(L["Clear all game meter sessions, including Overall and saved fights? This cannot be undone."])
  M.clear = K.button(f,L["Clear"],46,23)
  M.clear:SetPoint("TOPLEFT",206,-7)
  M.clear.tip = L["Clear all game meter sessions, including Overall and saved fights? This cannot be undone."]
  M.clear:SetScript("OnClick", function()
    dismiss()
    if NS.LK.inCombat() then NS.say(L["Clear meters after combat."]); return end
    if not NS.api("DamageMeter","ResetAllCombatSessions") then NS.say(L["Combat sessions unavailable"]); return end
    confirm:Show()
  end)
  confirm.yes = K.button(confirm,L["Clear all"],126,23)
  confirm.yes:SetPoint("BOTTOMLEFT",10,9)
  confirm.no = K.button(confirm,L["Cancel"],126,23)
  confirm.no:SetPoint("BOTTOMRIGHT",-10,9)
  confirm.no:SetScript("OnClick", dismiss)
  confirm.yes:SetScript("OnClick", function()
    if not confirm:IsShown() then return end
    dismiss()
    if NS.LK.inCombat() then return end
    local reset = NS.api("DamageMeter","ResetAllCombatSessions")
    local ok, result = pcall(reset)
    if not ok or result == false then NS.say(L["The game could not clear the meters."]); return end
    overall = {}
    choose("Current")
  end)
  f:HookScript("OnHide", dismiss)
  NS.on("PLAYER_REGEN_DISABLED", dismiss)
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
    line.source = v and not v.native and not saved and mode ~= "Threat" and (v.guid or v.creature) and v or nil
    line:EnableMouse(line.source ~= nil)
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
  M.scopeButton.t:SetText(M.segment and ("#" .. M.scope) or M.scope == "Current" and L["Current"] or L["Overall"])
  M.scopeButton.tip = M.segment or L["Choose a combat segment."]
  M.clear:SetShown(mode ~= "Threat")
  M.caption:SetText(partial and #rows > 0 and L["Partial threat"] or saved and L["Last known"] or mode == "Threat" and (NS.V(UnitName, "target") or L["Threat"]) or
    (mode == "DamageDone" and L["Damage and DPS"] or L["Healing and HPS"]))
  local range = #rows > M.visible and string.format("%d-%d/%d", M.offset+1, M.offset+M.visible, #rows) or ""
  M.range:SetText(range)
end

function M.select(mode)
  dismiss()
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
  NS.headerMark(M.lock, locked and "locked" or "unlocked")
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
    local b = K.button(f, label, 64, 23)
    b:SetPoint("TOPLEFT", x, -7)
    b:SetScript("OnClick", function() M.select(mode) end)
    M.tabs[mode] = b
  end
  tab("DamageDone", L["Damage"], 8)
  tab("Threat", L["Threat"], 74)
  tab("HealingDone", L["Healing"], 140)
  M.scope = "Current"
  M.scopeButton = K.button(f, L["Current"], 75, 20)
  M.scopeButton:SetPoint("TOPRIGHT", -8, -33)
  buildTools(f, K)
  M.scopeButton:SetScript("OnClick", showSegments)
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
    local highlight = line:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(line)
    highlight:SetColorTexture(1, 1, 1, .12)
    line:SetScript("OnMouseUp", function(self, button)
      if button == "LeftButton" then inspect(rawget(self, "source")) end
    end)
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
    -- Only refresh on the notification for the selected segment.
    NS.on("DAMAGE_METER_COMBAT_SESSION_UPDATED", function(kind, id)
      if M.mode == "Threat" or NS.issecret(kind) or NS.issecret(id) then return end
      if type(M.scope) == "number" then
        if id ~= M.scope then return end
      elseif id ~= nil and id ~= 0 then return end
      local types = Enum and Enum.DamageMeterType
      if types and kind == types[M.mode] and M.frame:IsShown() then M.refresh() end
    end)
    NS.on("DAMAGE_METER_CURRENT_SESSION_UPDATED", function()
      if M.scope == "Current" and M.mode ~= "Threat" then M.select(M.mode) end
    end)
    NS.on("DAMAGE_METER_RESET", function()
      overall = {}
      dismiss()
      if type(M.scope) == "number" then M.scope, M.segment = "Current", nil end
      M.scopeButton.t:SetText(M.scope == "Overall" and L["Overall"] or L["Current"])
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
