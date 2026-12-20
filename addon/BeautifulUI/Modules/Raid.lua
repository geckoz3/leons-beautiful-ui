-- Leon's Beautiful UI: raid frames (1.3). Your raid's frames in one block that moves as one in move-frames mode, built
-- from the unit frames' pieces (UF.button, UF.layout, UF.update, UF.auras), like the party frames. There are 40 secure
-- unit buttons (raid1 to raid40), each shown by the game's unit watch while that member exists, placed in their raid
-- group's column (or row) by the raid roster. Places change only out of combat (LeonKit's combat queue): a member who
-- swaps groups in a fight keeps their old spot until it ends, but every button always shows its own member.
-- Health text, power bars, range fading, debuffs and Show follow the party frames' choices, so the two look alike;
-- debuffs sit inside each frame (two at most), and buffs are left off to keep a full raid readable.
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
-- the game's raid frames; the raid manager beside them (raid tools, markers) stays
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
  f.afterLayout = afterLayout
  -- no power numbers: they made the power bar tall and left the health bar too short for its text
  f.pmode = function() return "none" end
  f.nameMax = function() return R.NAMES[NS.get("raid", "size")] or R.NAMES.M end
  NS.uf.auras(f, {debuffs = function() return NS.get("party", "debuffs") end, buffs = function() return "none" end,
    max = 2, side = function() return "inside" end})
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
  R.layout()
  R.updateAll()
end

-- ---------------------------------------------------------------- (1.36) the raid tools bar
-- One bar for a group leader's buttons: the eight raid markers (click: on your target; right-click: off it), Ready
-- check, Pull in 10 (the game's own countdown where it has one, else a countdown in group chat) and Clear marks.
-- It shows only while you lead or assist a group, and moves in move-frames mode.
R.MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
R.PULL = 10
function R.leads()
  local inG = rawget(_G, "IsInGroup")
  local grouped = inG and NS.V(inG) or ((NS.V(rawget(_G, "GetNumGroupMembers")) or 0) > 0)
  if not grouped then return false end
  return (NS.V(rawget(_G, "UnitIsGroupLeader"), "player") or NS.V(rawget(_G, "UnitIsGroupAssistant"), "player")) and true or false
end
function R.toolsWanted() return NS.get("raid", "tools") and R.leads() end
function R.chat()
  local inR = rawget(_G, "IsInRaid")
  return (inR and NS.V(inR)) and "RAID" or "PARTY"
end
function R.say(msg)
  local send = (rawget(_G, "C_ChatInfo") and C_ChatInfo.SendChatMessage) or rawget(_G, "SendChatMessage")
  if send then pcall(send, msg, R.chat()) end
end
-- Pull in 10: the game's countdown if it has one; otherwise 10, then 5 to 1, then Pull!, in group chat. Again cancels.
function R.pull()
  local cd = NS.api("PartyInfo", "DoCountdown")
  if cd then
    if R.counting then pcall(cd, 0); R.counting = false else pcall(cd, R.PULL); R.counting = true; NS.later(R.PULL, function() R.counting = false end) end
    return
  end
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
function R.clearMarks()
  local set = rawget(_G, "SetRaidTarget")
  if not set then return end
  local units = {"target", "player"}
  local inR = rawget(_G, "IsInRaid") and NS.V(IsInRaid)
  local n = NS.V(rawget(_G, "GetNumGroupMembers")) or 0
  for i = 1, (type(n) == "number" and n or 0) do table.insert(units, (inR and "raid" or "party") .. i) end
  for _, u in ipairs(units) do
    local idx = NS.V(rawget(_G, "GetRaidTargetIndex"), u)
    if type(idx) == "number" and idx > 0 then pcall(set, u, 0) end
  end
end
function R.makeTools()
  local K = NS.kit
  local f = CreateFrame("Frame", "BeautifulUI_RaidTools", UIParent)
  f:SetFrameStrata("MEDIUM")
  K.dress(f, K.C.card, 0.94, K.C.edge, 8)
  local x = 6
  f.marks = {}
  for i = 1, 8 do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(22, 22); b:SetPoint("LEFT", x, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(R.MARKS)
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    b.icon:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    b.mark = i
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    b:SetScript("OnClick", function(self, btn)
      local set = rawget(_G, "SetRaidTarget")
      if set then pcall(set, "target", btn == "RightButton" and 0 or self.mark) end
    end)
    f.marks[i] = b
    x = x + 24
  end
  x = x + 6
  f.ready = K.button(f, L["Ready check"], 88, 22); f.ready:SetPoint("LEFT", x, 0)
  f.ready:SetScript("OnClick", function() local rc = rawget(_G, "DoReadyCheck"); if rc then pcall(rc) end end)
  x = x + 92
  f.pull = K.button(f, string.format(L["Pull in %d"], R.PULL), 76, 22); f.pull:SetPoint("LEFT", x, 0)
  f.pull:SetScript("OnClick", function() R.pull() end)
  f.count = K.text(f, 14, K.C.gold or K.C.text, K.BOLD); f.count:SetPoint("BOTTOM", f.pull, "TOP", 0, 4); f.count:SetText("")
  x = x + 80
  f.clear = K.button(f, L["Clear marks"], 84, 22); f.clear:SetPoint("LEFT", x, 0)
  f.clear:SetScript("OnClick", function() R.clearMarks() end)
  x = x + 90
  f:SetSize(x, 34)
  NS.scaleFrame(f)
  R.tools = f
  NS.mover.add(f, "raidtools", L["Raid tools"], "raid", {shown = function() return NS.get("raid", "tools") and true or false end})
  return f
end
function R.toolsSync()
  local want = R.toolsWanted()
  if want and not R.tools then R.makeTools() end
  if R.tools then R.tools:SetShown(want and true or false) end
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
    NS.on("PARTY_LEADER_CHANGED", function() R.updateAll(); R.toolsSync() end)
    NS.on("GROUP_ROSTER_UPDATE", R.toolsSync)
    NS.on("BUI_SET", function(mod, key) if mod == "raid" and key == "tools" then R.toolsSync() end end)
    R.makeTools()
    R.toolsSync()
    NS.on("PLAYER_ENTERING_WORLD", R.roster)
    R.setRange()
    NS.fader.add(R.holder, function() return NS.get("party", "show") end, nil, "party")
    R.on = true
  end,
  disable = function()
    for _, n in ipairs(R.GAME) do NS.giveBack(n) end
    NS.LK.untick("bui-raid")
  end,
})
NS.on("BUI_SET", function(mod, key)
  if not R.on then return end
  if mod == "unitframes" and (key == "color" or key == "alerts") then R.updateAll(); return end
  if mod == "raid" then R.layout(); R.updateAll(); return end
  if mod ~= "party" then return end
  if key == "power" or key == "style" then R.layout(); R.updateAll()
  elseif key == "range" then R.setRange()
  elseif key == "healthText" or key == "debuffs" then R.updateAll() end
end)
