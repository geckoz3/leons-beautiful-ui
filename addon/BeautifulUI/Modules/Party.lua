-- Leon's Beautiful UI: party frames (1.1). Your group's frames in one block that moves as one in move-frames mode,
-- built from the unit frames' pieces (UF.button, UF.layout, UF.update in UnitFrames.lua), so they share the look and
-- the hidden-value rules. Each member is a secure unit button (click to target, right-click for the menu) shown by the
-- game's unit watch while that member exists; the block shows only in a group (and, by default, not in a raid: raid
-- frames come in 1.3). Out-of-range members fade, and the group leader gets a small crown. From 1.2 each member has a
-- row of debuffs and buffs beside it (UF.auras), and the block follows its Show choice (NS.fader).
local _, NS = ...
NS = NS or {}
local L = NS.L
local P = {frames = {}, on = false}
NS.party = P
P.SIZE = {S = {150, 32}, M = {180, 40}, L = {210, 48}}
P.GAP = 6
P.FADE = 0.45
P.UNITS = {"party1", "party2", "party3", "party4"}
-- the game's party frames on the modern client and the older one; the ones this client has are hidden
P.GAME = {"PartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4", "CompactPartyFrame"}
P.LEADER = "Interface\\GroupFrame\\UI-Group-LeaderIcon"

local function dims()
  local s = P.SIZE[NS.get("party", "size")] or P.SIZE.M
  return s[1], s[2]
end

-- one member: the unit frames' button, reading the party's own settings
function P.member(unit, id)
  local f = NS.uf.button(unit, id, P.holder)
  f.dims = dims
  f.showPower = function() return NS.get("party", "power") end
  f.showLevel = function() return false end
  f.hmode = function() return NS.get("party", "healthText") end
  f.style = function() return NS.get("party", "style") end
  f.roles = true
  NS.uf.readyIcon(f)
  f.lead = f.over:CreateTexture(nil, "OVERLAY")
  f.lead:SetSize(12, 12)
  f.lead:SetPoint("CENTER", f, "TOPLEFT", 6, -1)
  f.lead:SetTexture(P.LEADER)
  f.lead:Hide()
  NS.uf.auras(f, {debuffs = function() return NS.get("party", "debuffs") end, buffs = function() return NS.get("party", "buffs") end,
    side = function() return NS.get("party", "grow") == "across" and "below" or "right" end})
  P.frames[id] = f
  return f
end

-- the members in the order they're drawn: you first (Include yourself), then party1 to party4
function P.order()
  local out = {}
  if NS.get("party", "player") then table.insert(out, P.frames.partyplayer) end
  for i = 1, #P.UNITS do table.insert(out, P.frames["party" .. i]) end
  return out
end
-- every member's place in the block, and the block's size (waits for the end of combat)
function P.layout()
  NS.LK.safe("party layout", function()
    local w, h = dims()
    local across = NS.get("party", "grow") == "across"
    local list = P.order()
    for i, f in ipairs(list) do
      f:ClearAllPoints()
      if across then f:SetPoint("TOPLEFT", P.holder, "TOPLEFT", (i - 1) * (w + P.GAP), 0)
      else f:SetPoint("TOPLEFT", P.holder, "TOPLEFT", 0, -(i - 1) * (h + P.GAP)) end
    end
    local n = #list
    if across then P.holder:SetSize(n * w + (n - 1) * P.GAP, h)
    else P.holder:SetSize(w, n * h + (n - 1) * P.GAP) end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
  for _, f in pairs(P.frames) do NS.uf.layout(f) end
end
-- your own frame in the block (Include yourself)
function P.setPlayer()
  local f = P.frames.partyplayer
  NS.LK.safe("party player", function()
    if NS.get("party", "player") then f:Show() else f:Hide() end
  end)
  P.layout()
end
-- when the block shows: in a group, and not in a raid unless Hide in a raid is off
function P.condition()
  if NS.get("party", "hideInRaid") then return "[group:raid] hide; [group] show; hide" end
  return "[group] show; hide"
end
function P.setDriver()
  local cond = P.condition()
  P.driver = cond
  NS.LK.safe("party driver", function()
    if RegisterStateDriver then RegisterStateDriver(P.holder, "visibility", cond) end
  end)
end
-- out of range: a member you can't reach with a spell fades. A range the game can't tell (or hides) counts as near.
function P.near(unit)
  local inRange, checked = NS.V(UnitInRange, unit)
  if checked ~= true then return true end
  return inRange == true
end
function P.rangeTick()
  for i = 1, #P.UNITS do
    local f = P.frames["party" .. i]
    if f and f:IsShown() then f:SetAlpha(P.near(f.unit) and 1 or P.FADE) end
  end
end
function P.setRange()
  if NS.get("party", "range") then NS.LK.tick("bui-party", 0.3, P.rangeTick); P.rangeTick()
  else
    NS.LK.untick("bui-party")
    for _, f in pairs(P.frames) do f:SetAlpha(1) end
  end
end
function P.updateAll()
  for _, f in pairs(P.frames) do if f:IsShown() then NS.uf.update(f) end end
end

NS.module("party", {name = "Party frames", order = 4, other = {"Raid", "Party"},
  enable = function()
    P.holder = CreateFrame("Frame", "BeautifulUI_Party", UIParent, "SecureHandlerStateTemplate")
    P.holder:SetFrameStrata("LOW")
    P.member("player", "partyplayer")
    for i, u in ipairs(P.UNITS) do
      local f = P.member(u, "party" .. i)
      if RegisterUnitWatch then RegisterUnitWatch(f) end
    end
    NS.scaleFrame(P.holder)
    P.setPlayer()
    P.setDriver()
    for _, n in ipairs(P.GAME) do NS.hideGame(n) end
    NS.mover.add(P.holder, "party", L["Party frames"], "party")
    NS.on("GROUP_ROSTER_UPDATE", P.updateAll)
    NS.on("PARTY_LEADER_CHANGED", P.updateAll)
    NS.on("PLAYER_ENTERING_WORLD", P.updateAll)
    P.setRange()
    NS.fader.add(P.holder, function() return NS.get("party", "show") end, nil, "party")
    P.on = true
  end,
  disable = function()
    for _, n in ipairs(P.GAME) do NS.giveBack(n) end
    NS.LK.untick("bui-party")
  end,
})
NS.on("BUI_SET", function(mod, key)
  if not P.on then return end
  if mod == "unitframes" and (key == "color" or key == "swatches" or key == "alerts") then P.updateAll(); return end
  if mod ~= "party" then return end
  if key == "size" or key == "grow" or key == "power" or key == "style" then P.layout(); P.updateAll()
  elseif key == "show" then return
  elseif key == "player" then P.setPlayer()
  elseif key == "hideInRaid" then P.setDriver()
  elseif key == "range" then P.setRange()
  else P.updateAll() end
end)
