-- Leon's Beautiful UI: quest tracker (1.8). The game's quest tracker (the list of quests you follow, at the right of
-- the screen) on a Soft Slate card, at a spot of its own that moves in move-frames mode, and faded or hidden in a
-- fight if you like. The tracker itself stays the game's: its quests, objectives, clicks and collapse button work as
-- before. Its own background art fades (NS.hideBit, prefix "quest:").
-- The game places the tracker itself whenever its layout changes; a post-hook on its SetPoint puts it back at our spot
-- (out of combat only, through LK.safe, so the game's layout code never meets a frame we moved mid-fight).
local _, NS = ...
NS = NS or {}
local L = NS.L
local Q = {on = false, frame = false, name = false, placing = false, fighting = false}
NS.quests = Q
-- the tracker's name: modern client first, then the older ones
Q.FRAMES = {"ObjectiveTrackerFrame", "WatchFrame", "QuestWatchFrame"}
Q.SPOT = {260, 420}
Q.TALL = 560 -- the spot's height at most (some clients make the tracker as tall as the screen)
Q.FIGHT = {show = 1, fade = 0.3, hide = 0}

function Q.find()
  for _, n in ipairs(Q.FRAMES) do
    local f = rawget(_G, n)
    if type(f) == "table" and f.SetPoint then return f, n end
  end
  return nil
end
-- the card behind the tracker, a little larger than it, and its own background art faded
Q.ROW = 20
function Q.dress(f)
  local K = NS.kit
  for _, k in ipairs({"NineSlice", "Bg", "Background"}) do
    local t = rawget(f, k)
    if type(t) == "table" then NS.hideBit(t, "quest:" .. k) end
  end
  local head = rawget(f, "Header") or rawget(f, "HeaderMenu")
  if type(head) == "table" and type(rawget(head, "Background")) == "table" then NS.hideBit(head.Background, "quest:headerBackground") end
  local card = CreateFrame("Frame", nil, f)
  -- (1.26.1) a title row of its own above the game's header, so the count never sits on "All Objectives"
  card:SetPoint("TOPLEFT", f, "TOPLEFT", -10, 8 + Q.ROW)
  card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 8, -8)
  K.dress(card, K.C.card, 0.82, K.C.edge, 8)
  NS.skin.lift(card, 8, true)
  NS.skin.header(card, 26, K.C.line, 8)
  card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  Q.card = card
  -- (1.18) how many quests you have of the most you can hold, at the card's top right
  card.count = NS.unitText(card, 11)
  local m = K.C.mute; card.count:SetTextColor(m[1], m[2], m[3])
  card.count:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -8); card.count:SetJustifyH("RIGHT")
  card.title = K.text(card, 12, K.C.line, K.BOLD)
  card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
  card.title:SetText(L["Quests"])
  Q.count()
  Q.cardShow()
end
function Q.count()
  local c = Q.card and Q.card.count
  if not c then return end
  local QL = rawget(_G, "C_QuestLog")
  local n, max
  if QL and QL.GetNumQuestLogEntries then local _, q = NS.V(QL.GetNumQuestLogEntries); n = q end
  if n == nil and rawget(_G, "GetNumQuestLogEntries") then local _, q = NS.V(GetNumQuestLogEntries); n = q end
  if QL and QL.GetMaxNumQuestsCanAccept then max = NS.V(QL.GetMaxNumQuestsCanAccept) end
  if max == nil then max = rawget(_G, "MAX_QUESTLOG_QUESTS") end
  if type(n) == "number" and type(max) == "number" then c:SetText(n .. "/" .. max) else c:SetText("") end
end
function Q.cardShow() if Q.card then Q.card:SetShown(NS.get("questtracker", "card") and true or false) end end
-- at our spot (Where: Its own spot); the game's own place otherwise
function Q.place()
  if not Q.on or Q.placing or NS.get("questtracker", "place") ~= "spot" then return end
  NS.LK.safe("quest place", function()
    local f = Q.frame
    Q.placing = true
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", Q.spot, "TOPRIGHT", 0, 0)
    Q.placing = false
    -- the spot takes the tracker's real size, so its box in move-frames mode matches it
    local w, h = f.GetWidth and f:GetWidth(), f.GetHeight and f:GetHeight()
    if type(w) == "number" and type(h) == "number" and w > 40 and h > 40 then Q.spot:SetSize(w, math.min(h, Q.TALL)) end
  end)
end
-- In a fight: Show, Fade (faint until the fight ends) or Hide; alpha only, so it's safe in combat
function Q.fight(on)
  if not Q.on then return end
  Q.fighting = on and true or false
  local a = 1
  if on then a = Q.FIGHT[NS.get("questtracker", "combat")] or 1 end
  Q.frame:SetAlpha(a)
  Q.alpha = a
end

NS.module("questtracker", {name = "Quest tracker", order = 12, other = {"Quest", "Objective"},
  enable = function()
    local f, name = Q.find()
    if not f then error("the game's quest tracker wasn't found (" .. table.concat(Q.FRAMES, ", ") .. ")") end
    Q.frame, Q.name, Q.on = f, name, true
    Q.dress(f)
    Q.spot = CreateFrame("Frame", "BeautifulUI_QuestSpot", UIParent)
    Q.spot:SetSize(Q.SPOT[1], Q.SPOT[2])
    NS.mover.add(Q.spot, "quests", L["Quest tracker"], "questtracker", {shown = function() return NS.get("questtracker", "place") == "spot" end,
      real = function() return {Q.frame} end})
    hooksecurefunc(f, "SetPoint", function() if not Q.placing then Q.place() end end)
    Q.place()
    NS.on("QUEST_LOG_UPDATE", Q.count)
    NS.on("PLAYER_REGEN_DISABLED", function() Q.fight(true) end)
    NS.on("PLAYER_REGEN_ENABLED", function() Q.fight(false) end)
  end,
  disable = function() NS.showBits("quest:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "questtracker" or not Q.on then return end
  if key == "card" then Q.cardShow()
  elseif key == "place" then
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
    Q.place()
  elseif key == "combat" then Q.fight(Q.fighting) end
end)
-- after move-frames mode, the tracker's alpha follows the fight again
NS.on("BUI_MOVER", function(on) if not on and Q.on then Q.fight(Q.fighting) end end)
