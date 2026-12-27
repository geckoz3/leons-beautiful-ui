-- Leon's Beautiful UI: raid frames (1.3). Your raid's frames in one block that moves as one in move-frames mode, built
-- from the unit frames' pieces (UF.button, UF.layout, UF.update, UF.auras), like the party frames. There are 40 secure
-- unit buttons (raid1 to raid40), each shown by the game's unit watch while that member exists, placed in their raid
-- group's column (or row) by the raid roster. Places change only out of combat (LeonKit's combat queue): a member who
-- swaps groups in a fight keeps their old spot until it ends, but every button always shows its own member.
-- Health text, power bars, range fading, debuffs and Show follow the party frames' choices, so the two look alike;
-- Two icons fit inside each frame. Hovering shows every effect.
local _, NS = ...
NS = NS or {}
local L = NS.L
local R = {frames = {}, on = false, groups = 8}
NS.raid = R
-- (1.37.1) bigger, so a name and the health text each get a line of their own; NAMES: how many letters of a name fit
R.SIZE = {S = {84, 38}, M = {104, 46}, L = {128, 54}}
R.NAMES = {S = 7, M = 10, L = 13}
R.GAP = 4
R.MAX = 40
R.FADE = 0.45
-- the game's raid frames; its raid manager steps aside for our raid tools (R.toolsSync)
R.GAME = {"CompactRaidFrameContainer"}

local function dims()
  local s = R.SIZE[NS.get("raid", "size")] or R.SIZE.M
  return s[1], s[2]
end

-- the name on the top line (cut short, never under the role tag), the health text on the bottom line: one line each,
-- so they never run into each other (1.37.1: they did on 34-pixel frames, with the power numbers squeezing the bar)
local function afterLayout(f)
  local w = f.dims()
  local x = NS.get("party", "style") == "dark" and 7 or 4
  f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", f.health, "TOPLEFT", x, -3); f.name:SetWidth(w - 6 - x - 22)
  f.name:SetFont(NS.get("look", "font") == "game" and NS.font() or NS.kit.BOLD, 11, "OUTLINE")
  f.name:SetJustifyH("LEFT")
  if f.name.SetWordWrap then f.name:SetWordWrap(false) end
  f.htext:ClearAllPoints(); f.htext:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", -3, 3); f.htext:SetWidth(w - 10)
  f.htext:SetFont(NS.font(), 10, "OUTLINE")
  if f.htext.SetWordWrap then f.htext:SetWordWrap(false) end
end

function R.member(i)
  local f = NS.uf.button("raid" .. i, "raid" .. i, R.holder)
  f.dims = dims
  f.showPower = function() return NS.get("party", "power") end
  f.showLevel = function() return false end
  f.hmode = function() return NS.get("party", "healthText") end
  f.style = function() return NS.get("party", "style") end
  f.roles = true
  NS.uf.readyIcon(f)
  f.afterLayout = afterLayout
  -- no power numbers: they made the power bar tall and left the health bar too short for its text
  f.pmode = function() return "none" end
  f.nameMax = function() return R.NAMES[NS.get("raid", "size")] or R.NAMES.M end
  NS.uf.auras(f, {debuffs = function() return NS.get("party", "debuffs") end, buffs = function() return NS.get("party", "buffs") end,
    max = 2, insideLimit = 2, side = function() return "inside" end})
  R.frames[i] = f
  return f
end

-- where each raid member goes: {group, place in the group}, by the roster; members it doesn't place fill the gaps
function R.slots()
  local count, slot, spare = {}, {}, {}
  local info = rawget(_G, "GetRaidRosterInfo")
  for i = 1, R.MAX do
    local g
    if info then local _, _, sub = NS.V(info, i); g = tonumber(sub) end
    if g and g >= 1 and g <= 8 and (count[g] or 0) < 5 then
      count[g] = (count[g] or 0) + 1
      slot[i] = {g, count[g]}
    else table.insert(spare, i) end
  end
  local g = 1
  for _, i in ipairs(spare) do
    while g <= 8 and (count[g] or 0) >= 5 do g = g + 1 end
    if g > 8 then break end
    count[g] = (count[g] or 0) + 1
    slot[i] = {g, count[g]}
  end
  return slot
end
-- every member's place, and the block's size (waits for the end of combat)
function R.layout()
  NS.LK.safe("raid layout", function()
    local w, h = dims()
    local rows = NS.get("raid", "grow") == "rows"
    local slot = R.slots()
    for i, f in ipairs(R.frames) do
      local s = slot[i] or {8, 5}
      local g, k = s[1], s[2]
      f:ClearAllPoints()
      if rows then f:SetPoint("TOPLEFT", R.holder, "TOPLEFT", (k - 1) * (w + R.GAP), -(g - 1) * (h + R.GAP))
      else f:SetPoint("TOPLEFT", R.holder, "TOPLEFT", (g - 1) * (w + R.GAP), -(k - 1) * (h + R.GAP)) end
    end
    local G = R.groups
    R.labelGroups(slot, rows, w, h)
    if rows then R.holder:SetSize(5 * w + 4 * R.GAP, G * h + (G - 1) * R.GAP)
    else R.holder:SetSize(G * w + (G - 1) * R.GAP, 5 * h + 4 * R.GAP) end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
  for _, f in ipairs(R.frames) do NS.uf.layout(f) end
end
-- (1.15) a small "Group n" over each column that has someone in it (columns only: stacked rows have no room)
function R.labelGroups(slot, rows, w, h)
  R.labels = R.labels or {}
  local used = {}
  for _, s in pairs(slot) do used[s[1]] = true end
  for g = 1, 8 do
    local t = R.labels[g]
    if not t then
      t = NS.unitText(R.holder, 9, true)
      local m = NS.kit.C.mute; t:SetTextColor(m[1], m[2], m[3])
      t:SetText(string.format(L["Group %d"], g))
      R.labels[g] = t
    end
    t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", R.holder, "TOPLEFT", (g - 1) * (w + R.GAP) + 2, 3)
    t:SetShown((not rows) and used[g] and NS.V(IsInRaid) and true or false)
  end
end
function R.setDriver()
  R.driver = "[group:raid] show; hide"
  NS.LK.safe("raid driver", function()
    if RegisterStateDriver then RegisterStateDriver(R.holder, "visibility", R.driver) end
  end)
end
function R.rangeTick()
  for _, f in ipairs(R.frames) do
    if f:IsShown() then f:SetAlpha(NS.party.near(f.unit) and 1 or R.FADE) end
  end
end
function R.setRange()
  if NS.get("party", "range") then NS.LK.tick("bui-raid", 0.4, R.rangeTick); R.rangeTick()
  else
    NS.LK.untick("bui-raid")
    for _, f in ipairs(R.frames) do f:SetAlpha(1) end
  end
end
function R.updateAll()
  for _, f in ipairs(R.frames) do if f:IsShown() then NS.uf.update(f) end end
end
function R.roster()
  for _, f in ipairs(R.frames) do
    local guid = NS.V(UnitGUID, f.unit)
    if not guid or guid ~= rawget(f, "raidAuraGUID") then f.raidPictures = nil end
  end
  R.layout()
  R.updateAll()
end

-- ---------------------------------------------------------------- (1.36) the raid tools, (1.38) a pop-out
-- A small Raid tools tab while you're in a group; a click opens the panel under it (over it when the tab sits low on
-- the screen): the eight raid markers (click: on your target; right-click: off it), Ready check, Role check, Pull in
-- 10 (the game's own countdown where it has one, else a countdown in group chat), Clear marks and Leave group. (1.72)
-- Floor markers: a second row, placed on the ground where you click next (right-click: off the floor), and Clear floor.
-- Only the game's secure buttons may set either kind of marker (1.72.1), which makes the panel and the tab protected: the tab opens the panel
-- through a secure click, so it works in combat, and everything else that shows or moves them waits for its end. The
-- checks, the countdown and (in a raid) the markers need you to lead or assist: they grey out otherwise. It takes
-- the place of the game's raid manager, which hides while the raid tools are on. The tab moves in move-frames mode.
R.MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
R.PULL = 10
-- the floor marker with the same picture as each target marker (the game numbers the two differently)
R.FLOOR = {5, 6, 3, 2, 7, 1, 4, 8}
-- the tab's click: the panel opens or closes (secure, so in combat too); the click that ends a drag does nothing
R.TOGGLE = [[
  if self:GetAttribute("dragged") then self:SetAttribute("dragged", nil) return end
  local p = self:GetFrameRef("panel")
  if p:IsShown() then p:Hide() else p:Show() end
]]
R.MANAGER = "CompactRaidFrameManager"
function R.grouped()
  local inG = rawget(_G, "IsInGroup")
  return (inG and NS.V(inG) or ((NS.V(rawget(_G, "GetNumGroupMembers")) or 0) > 0)) and true or false
end
function R.leads()
  if not R.grouped() then return false end
  return (NS.V(rawget(_G, "UnitIsGroupLeader"), "player") or NS.V(rawget(_G, "UnitIsGroupAssistant"), "player")) and true or false
end
function R.toolsWanted() return NS.get("raid", "tools") and R.grouped() end
function R.chat()
  local inR = rawget(_G, "IsInRaid")
  return (inR and NS.V(inR)) and "RAID" or "PARTY"
end
function R.say(msg)
  local send = (rawget(_G, "C_ChatInfo") and C_ChatInfo.SendChatMessage) or rawget(_G, "SendChatMessage")
  if send then pcall(send, msg, R.chat()) end
end
-- Pull in 10 where the game has no countdown button: 10, then 5 to 1, then Pull!, in group chat. Again cancels.
function R.pull()
  if R.counting then
    NS.LK.untick("bui pull"); R.counting = false; R.say(L["Pull cancelled"])
    if R.tools then R.tools.count:SetText("") end
    return
  end
  R.counting, R.left = true, R.PULL
  R.say(string.format(L["Pull in %d"], R.PULL))
  if R.tools then R.tools.count:SetText(tostring(R.PULL)) end
  NS.LK.tick("bui pull", 1, function()
    R.left = R.left - 1
    if R.tools then R.tools.count:SetText(R.left > 0 and tostring(R.left) or "") end
    if R.left <= 0 then NS.LK.untick("bui pull"); R.counting = false; R.say(L["Pull!"])
    elseif R.left <= 5 then R.say(tostring(R.left)) end
  end)
end
function R.call(name, ...)
  local fn = rawget(_G, name)
  if fn then pcall(fn, ...) end
end
function R.leave()
  local fn = NS.api("PartyInfo", "LeaveParty") or rawget(_G, "LeaveParty")
  if fn then pcall(fn) end
end
-- where the panel's text buttons start, under the two rows of markers
R.ROWS = -98
-- does this client have floor markers, and are they on?
function R.floorReady()
  local on = rawget(_G, "IsRaidMarkerSystemEnabled")
  return rawget(_G, "PlaceRaidMarker") ~= nil and not (on and NS.V(on) == false)
end
-- (1.72.1) a secure button: WoW blocks addon code from marking, ready checks and the countdown, so the game's own secure
-- click does them. attrs: its attributes; txt: a text button (else the caller gives it a picture)
function R.secureButton(p, w, attrs, title, tip, txt)
  local K = NS.kit
  local b = CreateFrame("Button", nil, p, "SecureActionButtonTemplate")
  b:SetSize(w, 22)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetAttribute("useOnKeyDown", false)
  for k, v in pairs(attrs) do b:SetAttribute(k, v) end
  if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
  if txt then
    K.dress(b, K.C.card2, 1, K.C.edge, 8)
    NS.skin.lift(b, 8)
    b.hl = NS.skin.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.07, 8)
    b.t = K.text(b, 12, K.C.text, K.BOLD); b.t:SetPoint("CENTER"); b.t:SetText(txt)
  end
  b.why = false
  -- out of combat only (toolsState waits for it)
  function b:SetUsable(ok, why)
    self.why = not ok and why or false
    self:SetEnabled(ok and true or false)
    self:SetAlpha(ok and 1 or 0.45)
  end
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(title)
    GameTooltip:AddLine(tip, 1, 1, 1, true)
    if self.why then GameTooltip:AddLine(self.why, 1, 0.42, 0.5, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end
-- what a marker button does: kind "raidtarget" or "worldmarker"; click places marker n, right-click takes it off
function R.markAttrs(kind, n)
  return {["*type*"] = kind, ["*action1"] = "set", ["*action2"] = "clear", marker = n}
end
-- the game's own raid manager button for this job (hidden with the manager, but it still takes a click)
function R.gameButton(name)
  local b = rawget(_G, R.MANAGER .. "DisplayFrame" .. name)
  return type(b) == "table" and b or nil
end
function R.makeTools()
  local K = NS.kit
  local C = K.C
  -- the tab
  local f = CreateFrame("Button", "BeautifulUI_RaidTools", UIParent, "SecureHandlerClickTemplate")
  f:SetFrameStrata("MEDIUM")
  f:SetSize(116, 24)
  K.dress(f, C.card, 0.94, C.edge, 8)
  f.hl = NS.skin.shape(f, "HIGHLIGHT", {1, 1, 1}, 0.07, 8)
  f.flag = f:CreateTexture(nil, "ARTWORK"); f.flag:SetSize(14, 14); f.flag:SetPoint("LEFT", 6, 0)
  f.flag:SetTexture(R.MARKS); f.flag:SetTexCoord(0, 0.25, 0, 0.25)
  f.label = K.text(f, 11, C.text, K.BOLD); f.label:SetPoint("LEFT", f.flag, "RIGHT", 5, 0); f.label:SetText(L["Raid tools"])
  f.arrow = K.text(f, 11, C.mute); f.arrow:SetPoint("RIGHT", -7, 0); f.arrow:SetText("+")
  f.count = K.text(f, 14, C.gold or C.text, K.BOLD); f.count:SetPoint("LEFT", f, "RIGHT", 6, 0); f.count:SetText("")
  f:SetAttribute("_onclick", R.TOGGLE)
  -- (1.38.3) drag the tab itself to move it (saved like move-frames mode); a click still opens the panel
  f.moving = false
  f:SetMovable(true); f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if NS.LK.inCombat() then return end
    self.moving = true
    self:SetAttribute("dragged", true)
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", function(self)
    if not self.moving then return end
    self.moving = false
    self:StopMovingOrSizing()
    NS.later(0, function() NS.LK.safe("raid tools drag", function() self:SetAttribute("dragged", nil) end) end)
    if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end
    local x, y = NS.mover.centreOf(self)
    NS.mover.save("raidtools", x, y, true)
    R.placePanel()
  end)
  -- the panel
  local p = CreateFrame("Frame", "BeautifulUI_RaidToolsPanel", f, "SecureHandlerBaseTemplate")
  p:SetFrameStrata("DIALOG")
  K.dress(p, C.card, 0.97, C.edge, 8)
  NS.skin.lift(p, 8, true)
  f.panel = p
  f:SetFrameRef("panel", p)
  p:SetScript("OnShow", function() f.arrow:SetText("-"); R.placePanel(); R.toolsState() end)
  p:SetScript("OnHide", function() f.arrow:SetText("+") end)
  local W = 8 * 26 - 4
  p.head = K.text(p, 10, C.mute); p.head:SetPoint("TOPLEFT", 10, -8); p.head:SetText(L["Target markers"])
  f.marks = {}
  for i = 1, 8 do
    local b = R.secureButton(p, 22, R.markAttrs("raidtarget", i), L["Target marker"],
      L["Click puts it on your target. Right-click takes it off."])
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 26, -24)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(R.MARKS)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    b.icon:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    f.marks[i] = b
  end
  p.floorHead = K.text(p, 10, C.mute); p.floorHead:SetPoint("TOPLEFT", 10, -52); p.floorHead:SetText(L["Floor markers"])
  f.floor = {}
  for i = 1, 8 do
    local b = R.secureButton(p, 22, R.markAttrs("worldmarker", R.FLOOR[i]), L["Floor marker"],
      L["Click, then click the ground: the marker goes where your cursor is. Right-click takes it off the floor."])
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 26, -68)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(R.MARKS)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    b.icon:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    f.floor[i] = b
  end
  local half = (W - 4) / 2
  local function btn(txt, col, row, w, fn)
    local b = K.button(p, txt, w or half, 22)
    b:SetPoint("TOPLEFT", 10 + col * (half + 4), R.ROWS - row * 26)
    b:SetScript("OnClick", fn)
    return b
  end
  local function secure(txt, col, row, w, attrs, tip)
    local b = R.secureButton(p, w or half, attrs, txt, tip, txt)
    b:SetPoint("TOPLEFT", 10 + col * (half + 4), R.ROWS - row * 26)
    return b
  end
  local ready, count = R.gameButton("InitiateReadyCheck"), R.gameButton("Countdown")
  f.ready = ready and secure(L["Ready check"], 0, 0, nil, {["*type*"] = "click", ["*clickbutton*"] = ready}, L["Asks everyone in the group if they're ready."])
    or btn(L["Ready check"], 0, 0, nil, function() R.call("DoReadyCheck") end)
  f.role = btn(L["Role check"], 1, 0, nil, function() R.call("InitiateRolePoll") end)
  local pull = string.format(L["Pull in %d"], R.PULL)
  f.pull = count and secure(pull, 0, 1, W, {["*type1"] = "click", ["*clickbutton1"] = count, ["*type2"] = "macro", ["*macrotext2"] = "/countdown 0"},
    L["Starts the game's countdown for the group. Right-click cancels it."]) or btn(pull, 0, 1, W, function() R.pull() end)
  f.clear = secure(L["Clear marks"], 0, 2, nil, {["*type*"] = "raidtarget", ["*action*"] = "clear-all"}, L["Takes every target marker off."])
  f.clearFloor = secure(L["Clear floor"], 1, 2, nil, {["*type*"] = "worldmarker", ["*action*"] = "clear"}, L["Takes every floor marker off the ground."])
  f.leave = btn(L["Leave group"], 0, 3, W, function() R.leave() end)
  p:SetSize(W + 20, -R.ROWS + 4 * 26 + 6)
  p:Hide()
  NS.scaleFrame(f)
  R.tools = f
  NS.fader.add(f, function() return NS.get("party", "show") end, nil, "party")
  NS.mover.add(f, "raidtools", L["Raid tools"], "raid", {shown = function() return NS.get("raid", "tools") and true or false end})
  return f
end
-- the panel opens below the tab, or above it when the tab sits in the lower half of the screen (out of combat only: in
-- a fight it keeps the place it had when the fight began)
function R.placePanel()
  local f = R.tools
  if not f then return end
  NS.LK.safe("raid tools panel", function()
    local p = f.panel
    p:ClearAllPoints()
    local b, H = f.GetBottom and f:GetBottom(), UIParent.GetHeight and UIParent:GetHeight()
    if type(b) == "number" and type(H) == "number" and H > 0 and b < H / 2 then p:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
    else p:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4) end
  end)
end
-- just before a fight locks protected frames: end a drag, and put the panel where it opens
function R.toolsFight()
  local f = R.tools
  if not f then return end
  if f.moving then f:GetScript("OnDragStop")(f) end
  f:SetAttribute("dragged", nil)
  R.placePanel()
end
-- what you may use: the checks and the countdown need lead or assist; so do the markers in a raid
function R.toolsState()
  local f = R.tools
  if not f then return end
  local lead = R.leads()
  local why = L["Needs raid lead or assist"]
  f.role:SetUsable(lead and rawget(_G, "InitiateRolePoll") ~= nil, why)
  -- the rest are secure buttons, so they switch out of combat only
  NS.LK.safe("raid tools buttons", function()
    local leads = R.leads()
    local mark = leads or not (rawget(_G, "IsInRaid") and NS.V(IsInRaid))
    f.ready:SetUsable(leads, why)
    f.pull:SetUsable(leads, why)
    f.clear:SetUsable(mark, why)
    for _, b in ipairs(f.marks) do b:SetUsable(mark, why) end
    local floor = R.floorReady()
    local fwhy = floor and why or L["This game version has no floor markers."]
    for _, b in ipairs(f.floor) do b:SetUsable(floor and mark, fwhy) end
    f.clearFloor:SetUsable(floor and mark, fwhy)
  end)
end
function R.toolsSync()
  local want = R.toolsWanted()
  if want and not R.tools then R.makeTools() end
  if R.tools then
    NS.LK.safe("raid tools shown", function()
      R.tools:SetShown(want and true or false)
      if not want then R.tools.panel:Hide() end
    end)
    if want then R.toolsState() end
  end
  -- the game's raid manager steps aside while ours is on
  if NS.get("raid", "tools") then NS.hideGame(R.MANAGER) else NS.giveBack(R.MANAGER) end
end

NS.module("raid", {name = "Raid frames", order = 6, other = {"Raid"},
  enable = function()
    R.holder = CreateFrame("Frame", "BeautifulUI_Raid", UIParent, "SecureHandlerStateTemplate")
    R.holder:SetFrameStrata("LOW")
    for i = 1, R.MAX do
      local f = R.member(i)
      if RegisterUnitWatch then RegisterUnitWatch(f) end
    end
    NS.scaleFrame(R.holder)
    R.layout()
    R.setDriver()
    for _, n in ipairs(R.GAME) do NS.hideGame(n) end
    NS.mover.add(R.holder, "raid", L["Raid frames"], "raid")
    NS.on("GROUP_ROSTER_UPDATE", R.roster)
    NS.on("PLAYER_REGEN_ENABLED", function() if R.on then R.updateAll() end end)
    NS.on("PARTY_LEADER_CHANGED", function() R.updateAll(); R.toolsSync() end)
    NS.on("GROUP_ROSTER_UPDATE", R.toolsSync)
    NS.on("BUI_SET", function(mod, key) if mod == "raid" and key == "tools" then R.toolsSync() end end)
    R.makeTools()
    R.placePanel()
    R.toolsSync()
    NS.on("PLAYER_REGEN_DISABLED", R.toolsFight)
    NS.on("PLAYER_ENTERING_WORLD", R.roster)
    R.setRange()
    NS.fader.add(R.holder, function() return NS.get("party", "show") end, nil, "party")
    R.on = true
  end,
  disable = function()
    for _, n in ipairs(R.GAME) do NS.giveBack(n) end
    NS.giveBack(R.MANAGER)
    NS.LK.untick("bui-raid")
  end,
})
NS.on("BUI_SET", function(mod, key)
  if not R.on then return end
  if mod == "unitframes" and (key == "color" or key == "swatches" or key == "alerts") then R.updateAll(); return end
  if mod == "raid" then R.layout(); R.updateAll(); return end
  if mod ~= "party" then return end
  if key == "power" or key == "style" then R.layout(); R.updateAll()
  elseif key == "range" then R.setRange()
  elseif key == "healthText" or key == "debuffs" or key == "buffs" then R.updateAll() end
end)
