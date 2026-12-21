-- Leon's Beautiful UI: quest tracker (1.8). The game's quest tracker (the list of quests you follow, at the right of
-- the screen) on a Soft Slate card, at a spot of its own that moves in move-frames mode, and faded or hidden in a
-- fight if you like. Its own background art fades (NS.hideBit, prefix "quest:").
-- The game places the tracker itself whenever its layout changes; a post-hook on its SetPoint puts it back at our spot
-- (out of combat only, through LK.safe, so the game's layout code never meets a frame we moved mid-fight).
-- (1.31) Group by zone (on by default): our own list drawn from the game's quest log instead (Q.list): quests under
-- their zone's header, the zone you're in open and the others folded (a dot per quest in its level's colour), the
-- level before each quest in the game's difficulty colours, finished steps ticked and dimmed (or hidden), quests
-- ready to hand in first with Turn in. Click a quest to open it in the quest log, shift-click to link it. The game's
-- tracker goes under NS.hidden. A client without a quest log we can read keeps the game's tracker (Q.mode "game").
local _, NS = ...
NS = NS or {}
local L = NS.L
local Q = {on = false, frame = false, name = false, placing = false, fighting = false, mode = "game", fold = {}, rows = {}, src = false}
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
function Q.dress(f, own)
  local K = NS.kit
  for _, k in ipairs({"NineSlice", "Bg", "Background"}) do
    local t = rawget(f, k)
    if type(t) == "table" then NS.hideBit(t, "quest:" .. k) end
  end
  local head = rawget(f, "Header") or rawget(f, "HeaderMenu")
  if type(head) == "table" and type(rawget(head, "Background")) == "table" then NS.hideBit(head.Background, "quest:headerBackground") end
  local card = CreateFrame("Frame", nil, own or f)
  if own then f = own end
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
  card.count:SetPoint("TOPRIGHT", card, "TOPRIGHT", -33, -8); card.count:SetJustifyH("RIGHT")
  card.title = K.text(card, 12, K.C.line, K.BOLD)
  card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
  card.title:SetText(L["Quests"])
  card.collapse = K.button(card, "-", 19, 18)
  card.collapse:SetPoint("TOPRIGHT", -6, -5)
  card.collapse.tip = L["Hide quests. Type /bui tracker to bring them back."]
  card.collapse:SetScript("OnClick", function() Q.toggle() end)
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
function Q.toggle()
  NS.set("questtracker", "visible", not NS.get("questtracker", "visible"))
  if NS.options then NS.options.syncAll() end
end

function Q.visibility()
  local visible = NS.get("questtracker", "visible")
  if Q.mode == "ours" then
    Q.list:SetShown(visible)
  elseif visible then
    if NS.taken[Q.name] then NS.giveBack(Q.name); Q.place() end
  else
    NS.hideGame(Q.name)
  end
  Q.fight(Q.fighting)
end

function Q.cardShow() if Q.card then Q.card:SetShown(NS.get("questtracker", "card") and true or false) end end
-- the frame on screen: our list, or the game's tracker
function Q.shown() return Q.mode == "ours" and Q.list or Q.frame end
-- at our spot (Where: Its own spot); the game's own place otherwise
function Q.place()
  if not Q.on or Q.placing or NS.get("questtracker", "place") ~= "spot" then return end
  NS.LK.safe("quest place", function()
    local f = Q.shown()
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
  if not NS.get("questtracker", "visible") then a = 0 end
  Q.fade.factor = a
  NS.fader.apply(Q.fade)
  Q.alpha = a
end

-- ---------------------------------------------------------------- (1.31) Group by zone: our own list
Q.W = 250
-- the game's difficulty colours: too hard, hard, even, easy, no experience
Q.DIFF = {red = {1, 0.25, 0.25}, orange = {1, 0.5, 0.25}, yellow = {1, 0.82, 0}, green = {0.25, 0.75, 0.25}, grey = {0.62, 0.62, 0.62}}
-- the level under which a quest gives no experience, from the game's rule for classic levels
function Q.greyAt(p)
  if p <= 5 then return 0 elseif p <= 39 then return p - math.floor(p / 10) - 5 elseif p <= 59 then return p - math.floor(p / 5) - 1 end
  return p - 9
end
function Q.diff(level)
  local p = NS.V(UnitLevel, "player")
  if type(level) ~= "number" or type(p) ~= "number" or level <= 0 then return Q.DIFF.yellow end
  local d = level - p
  if d >= 5 then return Q.DIFF.red elseif d >= 3 then return Q.DIFF.orange elseif d >= -2 then return Q.DIFF.yellow
  elseif level > Q.greyAt(p) then return Q.DIFF.green end
  return Q.DIFF.grey
end
-- one step of a quest: {text, done, have, need}. "Goretusk Snout: 1/3" (classic) or "1/3 Goretusk Snout" (modern)
function Q.step(text, done, have, need)
  text = type(text) == "string" and text or ""
  local name, a, b = text:match("^(.-):%s*(%d+)%s*/%s*(%d+)%s*$")
  if not name then a, b, name = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
  if name then text, have, need = name, tonumber(a), tonumber(b) end
  return {text = text, done = done and true or false, have = have, need = need}
end
-- the quest log as zones: {{name, quests = {{title, level, id, index, complete, steps}}}}. The classic calls first
-- (GetQuestLogTitle), then the modern C_QuestLog; nil when this client has neither.
function Q.read()
  local zones, zone = {}, nil
  local function add(name) zone = {name = name or L["Other"], quests = {}}; table.insert(zones, zone) end
  local QL = rawget(_G, "C_QuestLog")
  if rawget(_G, "GetQuestLogTitle") and rawget(_G, "GetNumQuestLogEntries") then
    Q.src = "GetQuestLogTitle"
    local n = NS.V(GetNumQuestLogEntries) or 0
    for i = 1, n do
      local title, level, _, isHeader, _, complete, _, id = NS.V(GetQuestLogTitle, i)
      if isHeader then add(title)
      elseif title then
        if not zone then add(nil) end
        local q = {title = title, level = level, id = id, index = i, complete = complete == 1 or complete == true, steps = {}}
        local ns = NS.V(rawget(_G, "GetNumQuestLeaderBoards"), i) or 0
        for j = 1, ns do
          local text, _, done = NS.V(GetQuestLogLeaderBoard, j, i)
          if text then table.insert(q.steps, Q.step(text, done)) end
        end
        table.insert(zone.quests, q)
      end
    end
    return zones
  elseif type(QL) == "table" and QL.GetInfo and QL.GetNumQuestLogEntries then
    Q.src = "C_QuestLog"
    local n = NS.V(QL.GetNumQuestLogEntries) or 0
    for i = 1, n do
      local info = NS.V(QL.GetInfo, i)
      if type(info) == "table" and info.isHeader then add(info.title)
      elseif type(info) == "table" and info.title and not info.isHidden then
        if not zone then add(nil) end
        local id = info.questID
        local q = {title = info.title, level = info.level, id = id, index = i, complete = (id and NS.V(QL.IsComplete, id)) and true or false, steps = {}}
        local objs = id and NS.V(QL.GetQuestObjectives, id)
        if type(objs) == "table" then
          for _, o in ipairs(objs) do table.insert(q.steps, Q.step(o.text, o.finished, o.numFulfilled, o.numRequired)) end
        end
        table.insert(zone.quests, q)
      end
    end
    return zones
  end
  Q.src = false
  return nil
end
-- the zone you're in
function Q.here() return NS.V(rawget(_G, "GetRealZoneText")) or NS.V(rawget(_G, "GetZoneText")) end
-- a zone is open when you opened it this session, or it's the zone you're in and you haven't folded it
function Q.isOpen(name)
  if Q.fold[name] ~= nil then return not Q.fold[name] end
  return name == Q.here()
end

-- one row of the list, reused: a zone header, a quest or a step
function Q.row(i)
  local r = Q.rows[i]
  if r then return r end
  local K = NS.kit
  r = CreateFrame("Button", nil, Q.list)
  r:SetSize(Q.W, 18)
  r:RegisterForClicks("LeftButtonUp")
  r.t = NS.unitText(r, 12)
  r.t:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.right = NS.unitText(r, 11)
  r.right:SetPoint("RIGHT", r, "RIGHT", -2, 0); r.right:SetJustifyH("RIGHT")
  r.t:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r.badge = K.tex(r, "ARTWORK", K.C.deep, 1); r.badge:SetSize(22, 14); r.badge:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.lvl = NS.unitText(r, 10, true); r.lvl:SetPoint("CENTER", r.badge, "CENTER", 0, 0); r.lvl:SetJustifyH("CENTER")
  r.box = K.tex(r, "ARTWORK", K.C.edge, 1); r.box:SetSize(9, 9)
  r.boxIn = K.tex(r, "OVERLAY", K.C.card, 1); r.boxIn:SetPoint("TOPLEFT", r.box, "TOPLEFT", 1, -1); r.boxIn:SetPoint("BOTTOMRIGHT", r.box, "BOTTOMRIGHT", -1, 1)
  r.tick = r:CreateTexture(nil, "OVERLAY"); r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); r.tick:SetSize(11, 11)
  r.bar = K.tex(r, "ARTWORK", K.C.deep, 1); r.bar:SetHeight(2)
  r.fill = K.tex(r, "OVERLAY", K.C.line, 1); r.fill:SetHeight(2); r.fill:SetPoint("LEFT", r.bar, "LEFT", 0, 0)
  r.dots = {}
  for d = 1, 6 do
    local t = K.tex(r, "ARTWORK", K.C.mute, 1); t:SetSize(5, 5)
    t:SetPoint("RIGHT", r.right, "LEFT", -6 - (d - 1) * 8, 0)
    r.dots[d] = t
  end
  r:SetScript("OnClick", function(self) Q.click(self) end)
  Q.rows[i] = r
  return r
end
function Q.clear(r)
  r.kind, r.zone, r.q = nil, nil, nil
  r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r, "LEFT", 0, 0); r.t:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r.t:SetText(""); r.right:SetText(""); r.t:SetAlpha(1); r.right:SetAlpha(1)
  for _, k in ipairs({"badge", "lvl", "box", "boxIn", "tick", "bar", "fill"}) do r[k]:Hide() end
  for _, t in ipairs(r.dots) do t:Hide() end
end
function Q.colour(fs, c, a) fs:SetTextColor(c[1], c[2], c[3], a or 1) end

-- draw the list from the quest log
function Q.draw()
  if Q.mode ~= "ours" or not Q.list then return end
  local K = NS.kit
  local zones = Q.read() or {}
  local levels, hide = NS.get("questtracker", "levels"), NS.get("questtracker", "steps") == "hide"
  local n, y, full = 0, 0, false
  local function take(kind, h)
    if y + h > Q.TALL then full = true; return nil end
    n = n + 1
    local r = Q.row(n)
    Q.clear(r)
    r.kind = kind
    r:SetHeight(h)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", Q.list, "TOPLEFT", 0, -y)
    r:Show()
    y = y + h
    return r
  end
  for _, z in ipairs(zones) do
    if #z.quests > 0 then
      -- quests ready to hand in first
      table.sort(z.quests, function(a, b) if a.complete ~= b.complete then return a.complete end return a.index < b.index end)
      local open = Q.isOpen(z.name)
      local r = take("zone", 22)
      if not r then break end
      r.zone = z.name
      r.t:SetFont(NS.get("look", "font") ~= "game" and K.BOLD or NS.font(), 11, "OUTLINE")
      r.t:SetText((open and "-  " or "+  ") .. string.upper(z.name))
      Q.colour(r.t, open and K.C.text or K.C.mute)
      r.right:SetText(#z.quests); Q.colour(r.right, K.C.mute)
      if not open then
        for d, q in ipairs(z.quests) do
          local t = r.dots[d]
          if not t then break end
          local c = levels and Q.diff(q.level) or K.C.mute
          t:SetColorTexture(c[1], c[2], c[3], 1); t:Show()
        end
      else
        for _, q in ipairs(z.quests) do
          local qr = take("quest", 19)
          if not qr then break end
          qr.q = q
          qr.badge:Show(); qr.lvl:Show()
          qr.lvl:SetText(type(q.level) == "number" and q.level > 0 and q.level or "")
          Q.colour(qr.lvl, levels and Q.diff(q.level) or K.C.mute)
          qr.t:ClearAllPoints(); qr.t:SetPoint("LEFT", qr.badge, "RIGHT", 7, 0); qr.t:SetPoint("RIGHT", qr.right, "LEFT", -6, 0)
          qr.t:SetFont(NS.get("look", "font") ~= "game" and K.BOLD or NS.font(), 12, "OUTLINE")
          qr.t:SetText(q.title); Q.colour(qr.t, K.C.text)
          if q.complete then qr.right:SetText(L["Turn in"]); Q.colour(qr.right, K.C.gold) end
          for _, st in ipairs(q.steps) do
            if not (st.done and hide) then
              local part = not st.done and st.have and st.need and st.need > 0 and st.have > 0
              local sr = take("step", part and 19 or 16)
              if not sr then break end
              sr.q = q
              local box = st.done and sr.tick or sr.box
              box:ClearAllPoints(); box:SetPoint("LEFT", sr, "LEFT", 30, part and 2 or 0); box:Show()
              if not st.done then sr.boxIn:Show() end
              sr.t:ClearAllPoints(); sr.t:SetPoint("LEFT", sr, "LEFT", 46, part and 2 or 0); sr.t:SetPoint("RIGHT", sr.right, "LEFT", -6, 0)
              sr.t:SetFont(NS.font(), 11, "OUTLINE")
              sr.right:ClearAllPoints(); sr.right:SetPoint("RIGHT", sr, "RIGHT", -2, part and 2 or 0)
              sr.t:SetText(st.text)
              if st.need then sr.right:SetText(st.have .. "/" .. st.need) end
              local c = st.done and K.C.mute or K.C.text
              Q.colour(sr.t, c, st.done and 0.6 or 1); Q.colour(sr.right, K.C.mute, st.done and 0.6 or 1)
              if part then
                sr.bar:ClearAllPoints(); sr.bar:SetPoint("BOTTOMLEFT", sr, "BOTTOMLEFT", 30, 1); sr.bar:SetPoint("BOTTOMRIGHT", sr, "BOTTOMRIGHT", -2, 1)
                sr.bar:Show(); sr.fill:Show()
                sr.fill:SetWidth(math.max(1, (Q.W - 32) * math.min(1, st.have / st.need)))
              end
            end
          end
          if full then break end
        end
      end
      if full then break end
    end
  end
  if full then
    n = n + 1
    local r = Q.row(n); Q.clear(r); r.kind = "more"; r:SetHeight(16)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", Q.list, "TOPLEFT", 0, -y); r:Show()
    r.t:SetText(L["More in the quest log"]); Q.colour(r.t, K.C.mute)
    y = y + 16
  end
  if n == 0 then
    n = 1
    local r = Q.row(1); Q.clear(r); r.kind = "empty"; r:SetHeight(18)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", Q.list, "TOPLEFT", 0, 0); r:Show()
    r.t:SetText(L["No quests"]); Q.colour(r.t, K.C.mute)
    y = 18
  end
  for i = n + 1, #Q.rows do Q.rows[i]:Hide() end
  Q.shownRows = n
  Q.list:SetHeight(math.max(18, y))
  Q.count()
end
-- a zone header folds or opens; a quest opens in the quest log, or is linked in chat with shift
function Q.click(r)
  if r.kind == "zone" then
    Q.fold[r.zone] = Q.isOpen(r.zone)
    Q.draw()
  elseif (r.kind == "quest" or r.kind == "step") and r.q then
    local q = r.q
    if IsShiftKeyDown and IsShiftKeyDown() then
      local link = (q.id and NS.V(rawget(_G, "GetQuestLink"), q.id)) or NS.V(rawget(_G, "GetQuestLink"), q.index)
      if link and rawget(_G, "ChatEdit_InsertLink") then ChatEdit_InsertLink(link) end
      return
    end
    Q.open(q)
  end
end
function Q.open(q)
  if rawget(_G, "QuestLog_OpenToQuest") then NS.V(QuestLog_OpenToQuest, q.index); return "QuestLog_OpenToQuest" end
  if rawget(_G, "QuestLogFrame") and rawget(_G, "ShowUIPanel") then
    NS.V(ShowUIPanel, QuestLogFrame)
    if rawget(_G, "SelectQuestLogEntry") then NS.V(SelectQuestLogEntry, q.index) end
    if rawget(_G, "QuestLog_SetSelection") then NS.V(QuestLog_SetSelection, q.index) end
    if rawget(_G, "QuestLog_Update") then NS.V(QuestLog_Update) end
    return "QuestLogFrame"
  end
  if q.id and rawget(_G, "QuestMapFrame_OpenToQuestDetails") then NS.V(QuestMapFrame_OpenToQuestDetails, q.id); return "QuestMapFrame" end
  if rawget(_G, "ToggleQuestLog") then NS.V(ToggleQuestLog); return "ToggleQuestLog" end
end
-- our list in place of the game's tracker, when the quest log can be read here
function Q.makeList()
  if not Q.read() then return false end
  Q.mode = "ours"
  Q.list = CreateFrame("Frame", "BeautifulUI_QuestList", UIParent)
  Q.list:SetSize(Q.W, 18)
  NS.scaleFrame(Q.list)
  NS.hideGame(Q.name)
  Q.dress(Q.frame, Q.list)
  Q.draw()
  return true
end

NS.module("questtracker", {name = "Quest tracker", order = 12, other = {"Quest", "Objective"},
  enable = function()
    local f, name = Q.find()
    if not f then error("the game's quest tracker wasn't found (" .. table.concat(Q.FRAMES, ", ") .. ")") end
    Q.frame, Q.name, Q.on = f, name, true
    if not (NS.get("questtracker", "grouped") and Q.makeList()) then Q.mode = "game"; Q.dress(f) end
    Q.fade = NS.fader.add(Q.shown(), function() return "always" end, nil, "questtracker")
    Q.spot = CreateFrame("Frame", "BeautifulUI_QuestSpot", UIParent)
    Q.spot:SetSize(Q.SPOT[1], Q.SPOT[2])
    NS.mover.add(Q.spot, "quests", L["Quest tracker"], "questtracker", {shown = function() return NS.get("questtracker", "place") == "spot" end,
      real = function() return {Q.shown()} end})
    hooksecurefunc(f, "SetPoint", function() if not Q.placing then Q.place() end end)
    Q.place()
    Q.visibility()
    NS.on("QUEST_LOG_UPDATE", function() if Q.mode == "ours" then Q.draw() else Q.count() end end)
    NS.on("UNIT_QUEST_LOG_CHANGED", function() Q.draw() end)
    NS.on("ZONE_CHANGED_NEW_AREA", function() Q.fold = {}; Q.draw() end)
    NS.on("PLAYER_LEVEL_UP", function() Q.draw() end)
    NS.on("PLAYER_REGEN_DISABLED", function() Q.fight(true) end)
    NS.on("PLAYER_REGEN_ENABLED", function() Q.fight(false) end)
  end,
  disable = function() NS.showBits("quest:"); if NS.taken[Q.name] then NS.giveBack(Q.name) end end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "questtracker" or not Q.on then return end
  if key == "visible" then Q.visibility()
  elseif key == "card" then Q.cardShow()
  elseif key == "place" then
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
    Q.place()
  elseif key == "combat" then Q.fight(Q.fighting)
  elseif key == "levels" or key == "steps" then Q.draw() end
end)
-- after move-frames mode, the tracker's alpha follows the fight again
NS.on("BUI_MOVER", function(on) if not on and Q.on then Q.fight(Q.fighting) end end)
