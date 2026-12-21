-- Leon's Beautiful UI: chat (1.4, rebuilt in 1.44). The game's chat windows in the Soft Slate look: one card per window
-- holds its tabs, its lines and its typing box. The tabs are ours, drawn over the game's (which stay, invisible, to
-- take the clicks, drags and right-click menus); a slim scroll bar inside the card; a grip at the corner to resize;
-- the chat kept across Reload UI; web links you can click to copy, and a copy button.
-- Taint rules (1.44, the reason channels, tabs and whisper windows broke): never hook the game's FCF_* chat functions,
-- never write fields onto the game's chat frames, tabs or boxes, never reparent their buttons, never rewrite a
-- channel's name in a message (the game matches it to the window's channels and drops the line). Our state lives in
-- our own tables; the game's parts are hidden by alpha and mouse only; changes are watched from our own short ticker.
-- Hidden values: a line the game hides from addons is never stored, copied or given links.
local _, NS = ...
NS = NS or {}
local L = NS.L
local CH = {on = false, cards = {}, frames = {}, edits = {}, ghosts = {}, index = {}, pending = {}, muted = {}, blanked = {},
  open = {}, based = {}}
NS.chat = CH
CH.SIZE = {S = 12, M = 13, L = 15}
-- the art on a chat window and its typing box (named ChatFrame1Background and so on, or fields)
CH.WINDOW_ART = {"Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
  "LeftTexture", "RightTexture", "TopTexture", "BottomTexture"}
CH.EDIT_ART = {"Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight"}
-- player chat: links in it become clickable, and it's what Keep chat after reload keeps
CH.EVENTS = {"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY",
  "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_GUILD",
  "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_INSTANCE_CHAT",
  "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE"}
CH.TOP = 38 -- the tab strip at the card's top (1.60.4: 8 more for room above the tabs)
-- the game's buttons beside the chat (menu, channels, voice, speech): hidden unless Side buttons is on
-- (1.44.2) with Side buttons on they stand in a column inside the card's left edge, top to bottom in this order
CH.SIDE = {"QuickJoinToastButton", "FriendsMicroButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
  "ChatFrameToggleVoiceMuteButton", "TextToSpeechButton", "ChatFrameMenuButton"}
CH.SIDEW, CH.SIDE_SCALE = 30, 0.8
CH.LINK = "addon:BeautifulUI:url:"
CH.MAX_LINES = 300
CH.KEEP_MAX = 200          -- lines kept per window across Reload UI
CH.KEEP_FOR = 24 * 3600    -- and for a day
CH.MIN_W, CH.MIN_H, CH.MAX_W, CH.MAX_H = 260, 100, 1400, 900
CH.TAB_OFF = {0.92, 0.94, 0.96}
CH.TAB_INK = {0.035, 0.045, 0.055}

-- ---------------------------------------------------------------- hiding the game's parts (alpha and mouse only)
-- a texture the game fades in and out itself (the window's art, on mouse-over) is emptied, not just faded
function CH.blank(tex, key)
  if type(tex) ~= "table" or CH.blanked[key] or not tex.SetTexture then return end
  if tex.GetObjectType and tex:GetObjectType() ~= "Texture" then return end
  CH.blanked[key] = {tex = tex, file = tex.GetTexture and tex:GetTexture() or nil, atlas = tex.GetAtlas and tex:GetAtlas() or nil}
  NS.hideBit(tex, key)
  tex:SetTexture(nil)
end
function CH.blankAll(obj, key)
  if type(obj) ~= "table" or not obj.GetRegions then return end
  for n, r in ipairs({obj:GetRegions()}) do CH.blank(r, key .. ":" .. n) end
end
-- a frame of the game's: invisible and letting clicks through
function CH.mute(f, key)
  if type(f) ~= "table" or CH.muted[key] then return end
  CH.muted[key] = f
  NS.hideBit(f, key)
  if f.EnableMouse then pcall(f.EnableMouse, f, false) end
end
function CH.unmute(prefix)
  for k, f in pairs(CH.muted) do
    if k:sub(1, #prefix) == prefix then
      CH.muted[k] = nil
      if f.EnableMouse then pcall(f.EnableMouse, f, true) end
    end
  end
  NS.showBits(prefix)
end
function CH.unblank()
  for k, b in pairs(CH.blanked) do
    if b.atlas and b.tex.SetAtlas then b.tex:SetAtlas(b.atlas) elseif b.file then b.tex:SetTexture(b.file) end
    CH.blanked[k] = nil
  end
end
-- the window's art, its scroll bar and jump-to-bottom button (ours replace them); the side column by Side buttons
function CH.hideParts(i)
  local name, cf = "ChatFrame" .. i, CH.frames[i]
  for _, k in ipairs(CH.WINDOW_ART) do CH.blank(rawget(cf, k) or rawget(_G, name .. k), "chat:" .. name .. k) end
  CH.blankAll(cf, "chat:" .. name .. ":r")
  local bg = rawget(cf, "Background")
  if type(bg) == "table" and bg.GetRegions then CH.blankAll(bg, "chat:" .. name .. ":bg") end
  local bar = rawget(cf, "ScrollBar")
  if type(bar) == "table" then
    if bar.EnableMouse then pcall(bar.EnableMouse, bar, false) end
    for n, k in ipairs(bar.GetChildren and {bar:GetChildren()} or {}) do CH.mute(k, "chat:bar:" .. name .. n) end
    for _, k in ipairs({"Track", "Back", "Forward"}) do CH.mute(rawget(bar, k), "chat:bar:" .. name .. k) end
  end
  local down = rawget(cf, "ScrollToBottomButton")
  if type(down) == "table" then
    CH.blankAll(down, "chat:" .. name .. ":down")
    if down.EnableMouse then pcall(down.EnableMouse, down, false) end
  end
  local eb = CH.edits[i]
  if eb then
    for _, k in ipairs(CH.EDIT_ART) do CH.blank(rawget(eb, k) or rawget(_G, name .. "EditBox" .. k), "chat:" .. name .. "EditBox" .. k) end
    CH.blankAll(eb, "chat:" .. name .. ":eb")
  end
  local bf = rawget(cf, "buttonFrame") or rawget(_G, name .. "ButtonFrame")
  if type(bf) == "table" then CH.blankAll(bf, "chat:" .. name .. ":bf") end
end
function CH.side()
  local show = NS.get("chat", "buttons") and true or false
  local mine = {}
  for _, n in ipairs(CH.SIDE) do
    local b = rawget(_G, n)
    if type(b) == "table" then
      mine[b] = true
      if show then CH.unmute("chat:side:" .. n .. ":") else CH.unseat(n); CH.mute(b, "chat:side:" .. n .. ":") end
    end
  end
  -- the rest of the game's column (scroll buttons on older clients, minimize) stays hidden either way
  for i, cf in pairs(CH.frames) do
    local bf = rawget(cf, "buttonFrame") or rawget(_G, "ChatFrame" .. i .. "ButtonFrame")
    if type(bf) == "table" and bf.GetChildren then
      for n, k in ipairs({bf:GetChildren()}) do if not mine[k] then CH.mute(k, "chat:col:" .. i .. ":" .. n) end end
    end
  end
  CH.seatSig = nil
  CH.seat()
  for i in pairs(CH.frames) do CH.place(i) end
end
-- the shown side buttons, stacked in the column inside the card (their places are put back when Side buttons goes off)
CH.orig = {}
-- Decorative, mouse-transparent faces leave clicks and tooltips to the game.
CH.faces = {}
function CH.face(name, b)
  local face = CH.faces[b]
  if not face then
    face = CreateFrame("Frame", nil, b)
    face:EnableMouse(false)
    face:SetPoint("TOPLEFT", 1, -1)
    face:SetPoint("BOTTOMRIGHT", -1, 1)
    local C = NS.kit.C
    if name == "ChatFrameChannelButton" or name == "ChatFrameMenuButton" then
      NS.kit.dress(face, C.deep, 1, C.edge, 4)
      local function stroke(x, y, width, height)
        local t = face:CreateTexture(nil, "ARTWORK")
        t:SetSize(width, height)
        t:SetPoint("CENTER", x, y)
        t:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
      end
      if name == "ChatFrameChannelButton" then
        for _, v in ipairs({-3, 3}) do stroke(v, 0, 2, 14); stroke(0, v, 14, 2) end
      else
        stroke(0, 1, 15, 10); stroke(-4,-5,3,3)
        for _, x in ipairs({-4,0,4}) do
          local dot = face:CreateTexture(nil, "OVERLAY")
          dot:SetSize(2,2); dot:SetPoint("CENTER", x, 1)
          dot:SetColorTexture(C.deep[1], C.deep[2], C.deep[3], 1)
        end
      end
    else
      -- Friends and voice have live counts or mute states. Keep those visible.
      NS.skin.shape(face, "OVERLAY", C.line, 0.8, 4, true)
    end
    CH.faces[b] = face
  end
  face:SetFrameLevel(b:GetFrameLevel()+1)
  face:Show()
end
function CH.seat()
  local cf = CH.frames[1]
  if not (cf and NS.get("chat", "buttons")) then return end
  local list, sig = {}, ""
  for _, n in ipairs(CH.SIDE) do
    local b = rawget(_G, n)
    if type(b) == "table" and b.IsShown and b:IsShown() and b.SetPoint then table.insert(list, {n, b}); sig = sig .. n .. ";" end
  end
  local first = list[1] and list[1][2]
  local rel
  if first and first.GetPoint then rel = select(2, first:GetPoint(1)) end
  if sig == CH.seatSig and (not first or rel == cf) then return end
  CH.seatSig = sig
  NS.LK.safe("chat side", function()
    local prev
    local k = CH.SIDE_SCALE
    for _, e in ipairs(list) do
      local n, b = e[1], e[2]
      if not CH.orig[n] then
        local pts = {}
        for j = 1, (b.GetNumPoints and b:GetNumPoints() or 1) do pts[j] = {b:GetPoint(j)} end
        CH.orig[n] = {pts = pts, scale = b.GetScale and b:GetScale() or 1,
          strata = b:GetFrameStrata(), level = b:GetFrameLevel(), alpha = b:GetAlpha(),
          ignore = b.IsIgnoringParentAlpha and b:IsIgnoringParentAlpha() or false}
      end
      b:SetFrameStrata("MEDIUM")
      b:SetFrameLevel(35)
      CH.face(n, b)
      if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end
      b:SetAlpha(1)
      if b.SetScale then b:SetScale(k) end
      b:ClearAllPoints()
      if prev then b:SetPoint("TOP", prev, "BOTTOM", 0, -2)
      else b:SetPoint("TOP", cf, "TOPLEFT", -(6 + CH.SIDEW / 2) / k, -2 / k) end
      prev = b
    end
  end)
end
function CH.unseat(n)
  local o, b = CH.orig[n], rawget(_G, n)
  if not (o and b) then return end
  CH.orig[n] = nil
  if CH.faces[b] then CH.faces[b]:Hide() end
  NS.LK.safe("chat unseat " .. n, function()
    b:SetFrameStrata(o.strata)
    b:SetFrameLevel(o.level)
    if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(o.ignore) end
    b:SetAlpha(o.alpha)
    if b.SetScale then b:SetScale(o.scale or 1) end
    b:ClearAllPoints()
    for _, p in ipairs(o.pts) do if p[1] then b:SetPoint(p[1], p[2], p[3], p[4], p[5]) end end
  end)
end

-- ---------------------------------------------------------------- the card
function CH.docked(i)
  if i == 1 then return true end
  local cf = CH.frames[i]
  if not cf then return false end
  if rawget(cf, "isDocked") then return true end
  -- (1.44.2) the game's own record too: name, size, r, g, b, alpha, shown, locked, docked
  local info = rawget(_G, "GetChatWindowInfo")
  if info then
    local r = {pcall(info, i)}
    if r[1] and r[10] and r[10] ~= 0 then return true end
  end
  return false
end
-- the window a card follows: a docked window's card covers the whole dock (ChatFrame1's place)
function CH.base(i) return CH.docked(i) and CH.frames[1] or CH.frames[i] end
function CH.selected()
  local dock, get = rawget(_G, "GENERAL_CHAT_DOCK"), rawget(_G, "FCFDock_GetSelectedWindow")
  if dock and get then local ok, w = pcall(get, dock); if ok and type(w) == "table" then return w end end
  local gdm = rawget(_G, "GeneralDockManager")
  local w = gdm and rawget(gdm, "selected")
  if type(w) == "table" then return w end
  w = rawget(_G, "SELECTED_DOCK_FRAME") or rawget(_G, "SELECTED_CHAT_FRAME")
  return type(w) == "table" and w or CH.frames[1]
end
function CH.dress(i)
  local name = "ChatFrame" .. i
  local cf = rawget(_G, name)
  if type(cf) ~= "table" or CH.frames[i] then return end
  CH.frames[i], CH.index[cf] = cf, i
  CH.edits[i] = rawget(_G, name .. "EditBox")
  local K = NS.kit
  -- a child one level under the window, so the game's text stays on top
  local card = CreateFrame("Frame", nil, cf)
  K.dress(card, K.C.card, 0.82, K.C.edge, 8)
  NS.skin.lift(card, 8, true)
  card:SetFrameLevel(math.max(0, (cf:GetFrameLevel() or 1) - 1))
  CH.cards[i] = card
  NS.skin.header(card, CH.TOP - 6, K.C.line, 8)
  card.rule = card:CreateTexture(nil, "BORDER", nil, 3)
  card.rule:SetPoint("TOPLEFT", 6, -(CH.TOP - 2)); card.rule:SetPoint("TOPRIGHT", -6, -(CH.TOP - 2)); card.rule:SetHeight(1)
  local e = K.C.edge
  card.rule:SetColorTexture(e[1], e[2], e[3], 1)
  card.ebRule = card:CreateTexture(nil, "BORDER", nil, 3)
  card.ebRule:SetHeight(1); card.ebRule:SetColorTexture(e[1], e[2], e[3], 1); card.ebRule:Hide()
  -- (1.60.2) a darker well behind the lines themselves, so the text reads against the card (placed in CH.place)
  card.well = CreateFrame("Frame", nil, card)
  K.dress(card.well, K.C.deep, 0.78, K.C.edge, 4)
  card.well:SetFrameLevel(card:GetFrameLevel() or 0)
  CH.hideParts(i)
  CH.copyButton(cf, card)
  CH.scrollBar(i, card)
  CH.grip(i, card)
  CH.place(i)
  CH.font(cf)
  if cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false) end
  -- the lines kept across Reload UI are read as the game adds them (a post-hook: the game's own call stays as it is)
  if cf.AddMessage then hooksecurefunc(cf, "AddMessage", function(self, text, r, g, b) CH.capture(i, text, r, g, b); CH.noteLine(i) end) end
end
-- the card from the window's top (with the tab strip above it) to its bottom, or the typing box's while it shows;
-- the typing box sits inside the card, under the lines
function CH.place(i)
  local cf, card, eb = CH.frames[i], CH.cards[i], CH.edits[i]
  if not (cf and card) then return end
  local base = CH.base(i)
  local open = eb and eb.IsShown and eb:IsShown() and true or false
  CH.based[i], CH.open[i] = base, open
  card:ClearAllPoints()
  -- (1.44.2) the dock's card is wider by the side buttons' column while they show
  local side = (CH.docked(i) and NS.get("chat", "buttons")) and CH.SIDEW or 0
  CH.sided = CH.sided or {}
  CH.sided[i] = side
  if card.moveGrip then
    card.moveGrip:ClearAllPoints()
    if side > 0 then card.moveGrip:SetPoint("TOPLEFT", card, "TOPLEFT", 5, -7)
    else card.moveGrip:SetPoint("RIGHT", card.grip, "LEFT", -2, 0) end
  end
  card:SetPoint("TOPLEFT", base, "TOPLEFT", -6 - side, CH.TOP)
  if open then card:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 2, -4) else card:SetPoint("BOTTOMRIGHT", base, "BOTTOMRIGHT", 6, -6) end
  card.ebRule:ClearAllPoints()
  card.ebRule:SetPoint("TOPLEFT", base, "BOTTOMLEFT", 0, -4); card.ebRule:SetPoint("TOPRIGHT", base, "BOTTOMRIGHT", 0, -4)
  card.ebRule:SetShown(open)
  if card.well then
    card.well:ClearAllPoints()
    card.well:SetPoint("TOPLEFT", base, "TOPLEFT", -4, 2); card.well:SetPoint("BOTTOMRIGHT", base, "BOTTOMRIGHT", 4, -2)
    card.well:SetFrameLevel(card:GetFrameLevel() or 0)
  end
  CH.placeEdit(i)
end
-- the typing box under its window, as wide as the card (put back when the game lays the chat out again)
function CH.editAt(i)
  local eb = CH.edits[i]
  if not (eb and eb.GetPoint) then return true end
  local p, rel, _, x, y = eb:GetPoint(1)
  return p == "TOPLEFT" and rel == CH.base(i) and x == -4 and y == -8
end
function CH.placeEdit(i)
  local eb, base = CH.edits[i], CH.base(i)
  if not (eb and base and eb.SetPoint) or CH.editAt(i) then return end
  NS.LK.safe("chat edit " .. i, function()
    eb:ClearAllPoints()
    eb:SetPoint("TOPLEFT", base, "BOTTOMLEFT", -4, -8)
    eb:SetPoint("TOPRIGHT", base, "BOTTOMRIGHT", 4, -8)
    if eb.SetHeight then eb:SetHeight(22) end
  end)
end
function CH.font(cf)
  if not cf.SetFont then return end
  local size = CH.SIZE[NS.get("chat", "size")] or CH.SIZE.M
  cf:SetFont(NS.font(), size, "")
  if cf.SetShadowOffset then cf:SetShadowOffset(1, -1); cf:SetShadowColor(0, 0, 0, 0.8) end
end

-- ---------------------------------------------------------------- tabs (ours, over the game's)
-- The game's docked tabs stay where the game puts them and take every click, drag and right-click menu; their strip
-- is made invisible (GeneralDockManager's alpha, which the game never sets). Ours are drawn on frames anchored to them.
-- Only explicit clicks create windows. Keep the native dock, saved tabs and menus.
function CH.tradeChannel()
  local list = rawget(_G, "GetChannelList") or NS.api("ChatInfo", "GetChannelList")
  if not list then return end
  local channels = {NS.V(list)}
  for i = 2, #channels, 3 do
    local name = channels[i]
    if type(name) == "string" and (name == "Trade" or name:match("^Trade%s*%-")) and not name:match("^Trade%s*%-%s*Services") then
      return name
    end
  end
end
-- Only reset newly created dedicated windows. Leave custom tabs alone.
local function isolate(frame)
  for _, method in ipairs({"RemoveAllMessageGroups", "RemoveAllChannels"}) do
    local clear = rawget(_G, "ChatFrame_" .. method) or frame[method]
    if clear then pcall(clear, frame) end
  end
end
function CH.newTab(kind)
  if NS.LK.inCombat() then NS.say(L["Create chat tabs after combat."]); return end
  local function failed() NS.say(L["Could not create a tab. Check for a free chat window or right-click General."]) end
  if kind == "custom" then
    local open = rawget(_G, "FCF_NewChatWindow")
    if not open or not pcall(open) then failed() end
    return
  end
  local guild = kind == "guild"
  local label = guild and L["Guild"] or L["Trade"]
  for i, frame in pairs(CH.frames) do
    local tab = rawget(_G, "ChatFrame"..i.."Tab")
    if tab and CH.docked(i) and CH.tabName(i, tab) == label then
      local selectWindow = rawget(_G, "FCFDock_SelectWindow")
      if selectWindow and GENERAL_CHAT_DOCK then pcall(selectWindow, GENERAL_CHAT_DOCK, frame) end
      CH.update()
      return
    end
  end
  local channel
  if not guild then
    channel = CH.tradeChannel()
    if not channel then NS.say(L["Join Trade in a city before creating this tab."]); return end
  end
  local open = rawget(_G, "FCF_OpenNewWindow")
  if not open then failed(); return end
  local ok, frame = pcall(open, label, true)
  if not ok or type(frame) ~= "table" or frame == CH.frames[1] or frame == CH.frames[2] then failed(); return end
  isolate(frame)
  local method = guild and "AddMessageGroup" or "AddChannel"
  local add = rawget(_G, "ChatFrame_"..method) or frame[method]
  if not add or not pcall(add, frame, guild and "GUILD" or channel) then
    NS.say(L["Right-click the new tab to choose its channels."])
  end
  CH.update()
end
-- Dedicated tabs provide filtered views alongside General.
CH.SPLIT = {
  {key = "whispers", name = "Whispers", groups = {"WHISPER", "BN_WHISPER"}},
  {key = "group", name = "Group", groups = {"PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT",
    "INSTANCE_CHAT_LEADER", "BATTLEGROUND", "BATTLEGROUND_LEADER"}},
  {key = "guild", name = "Guild", groups = {"GUILD", "OFFICER", "GUILD_ACHIEVEMENT"}},
}
-- a channel's tab name: General is the zone's channel, so its tab is Zone
CH.CHANNEL_TAB = {General = "Zone", LocalDefense = "Defense", LookingForGroup = "LFG", WorldDefense = "World defense",
  GuildRecruitment = "Recruiting"}
function CH.channels()
  local list = rawget(_G, "GetChannelList") or NS.api("ChatInfo", "GetChannelList")
  local out = {}
  if not list then return out end
  local c = {NS.V(list)}
  for i = 2, #c, 3 do
    local name = c[i]
    if type(name) == "string" and not NS.issecret(name) and name ~= "" then
      local base = name:gsub("%s*%-.*$", "")
      table.insert(out, {name = name, tab = CH.CHANNEL_TAB[base] or base})
    end
  end
  return out
end
-- the docked window whose tab has this name
function CH.tabNamed(label)
  for i, frame in pairs(CH.frames) do
    local tab = rawget(_G, "ChatFrame" .. i .. "Tab")
    if i > 2 and tab and CH.docked(i) and CH.tabName(i, tab) == label then return frame end
  end
end
local function call(method, frame, arg)
  local f = rawget(_G, "ChatFrame_" .. method) or (frame and frame[method])
  return f and pcall(f, frame, arg) and true or false
end
-- Repair older split profiles without opening any windows.
function CH.general()
  local main = CH.frames[1]
  if not main or not CH.on then return end
  local groups = rawget(_G, "ChatTypeGroup")
  for _, g in ipairs({"SAY", "YELL", "EMOTE", "TEXT_EMOTE", "SYSTEM"}) do
    if not groups or groups[g] then call("AddMessageGroup", main, g) end
  end
  for _, t in ipairs(CH.SPLIT) do
    for _, g in ipairs(t.groups) do
      if not groups or groups[g] then call("AddMessageGroup", main, g) end
    end
  end
  for _, ch in ipairs(CH.channels()) do call("AddChannel", main, ch.name) end
end
function CH.split(force)
  if NS.LK.inCombat() then NS.say(L["Create chat tabs after combat."]); return end
  local d = type(BeautifulUIDB) == "table" and BeautifulUIDB or {}
  d.chatTabs = type(d.chatTabs) == "table" and d.chatTabs or {}
  CH.general()
  local made = d.chatTabs
  local groups = rawget(_G, "ChatTypeGroup")
  local open = rawget(_G, "FCF_OpenNewWindow")
  local main = CH.frames[1]
  local want = {}
  for _, t in ipairs(CH.SPLIT) do
    local loc = L[t.name]
    table.insert(want, {id = t.key, label = loc, groups = t.groups})
  end
  for _, ch in ipairs(CH.channels()) do table.insert(want, {id = "ch:" .. ch.tab, label = L[ch.tab] or ch.tab, channel = ch.name}) end
  local added, full = {}, false
  for _, w in ipairs(want) do
    local frame = CH.tabNamed(w.label)
    if not frame and (force or not made[w.id]) and open and not full then
      local ok, f = pcall(open, w.label, true)
      if ok and type(f) == "table" and f ~= main and f ~= CH.frames[2] then
        frame = f
        isolate(frame)
        table.insert(added, w.label)
      else
        full = true
      end
    end
    if frame then
      made[w.id] = true
      if w.channel then
        call("AddChannel", frame, w.channel)
      else
        for _, g in ipairs(w.groups) do
          if not groups or groups[g] then
            call("AddMessageGroup", frame, g)
          end
        end
      end
    end
  end
  d.chatSplit = true
  if #added > 0 then NS.say(L["New chat tabs:"] .. " " .. table.concat(added, ", ")) end
  if full then NS.say(L["No free chat window for every tab: close a tab you don't use, then choose One tab per type again."]) end
  CH.update()
  return added
end
-- unread lines on a docked tab you aren't looking at: its name in your theme's colour with a dot
CH.unread, CH.dots = {}, {}
function CH.noteLine(i)
  if CH.replaying or not CH.on or i == 2 then return end
  local cf = CH.frames[i]
  if cf and CH.docked(i) and CH.selected() ~= cf then CH.unread[i] = true end
end
function CH.addTabButton(s)
  local K = NS.kit
  local plus = K.button(s, "+", 20, 20)
  plus:SetPoint("TOPRIGHT", CH.frames[1], "TOPRIGHT", -22, 26)
  plus.tip = L["New chat tab"]
  CH.plus = plus
  local menu = CreateFrame("Frame", nil, plus)
  menu:SetFrameStrata("DIALOG")
  menu:SetClampedToScreen(true)
  menu:SetSize(164, 120)
  menu:SetPoint("TOPRIGHT", plus, "BOTTOMRIGHT", 0, -3)
  K.dress(menu, K.C.deep, 1, K.C.edge, 8)
  menu:EnableMouse(true)
  menu:Hide()
  plus.menu, menu.items = menu, {}
  for i, option in ipairs({{"split", L["One tab per type"]}, {"guild", L["Guild"]}, {"trade", L["Trade"]}, {"custom", L["Custom tab"]}}) do
    local kind = option[1]
    local b = K.button(menu, option[2], 152, 24)
    b:SetPoint("TOPLEFT", 6, -6-(i-1)*28)
    b:SetScript("OnClick", function() menu:Hide(); if kind == "split" then CH.split(true) else CH.newTab(kind) end end)
    menu.items[kind] = b
  end
  local badge = K.button(s, "", 36, 22)
  badge:SetPoint("RIGHT", plus, "LEFT", -3, 0)
  badge.tip = L["More chat tabs"]
  CH.moreTile = badge
  local list = CreateFrame("Frame", nil, badge)
  badge.menu, list.hiddenTabs = list, {}
  list:SetFrameStrata("DIALOG")
  list:SetClampedToScreen(true)
  list:SetSize(164, 36)
  list:SetPoint("TOPRIGHT", badge, "BOTTOMRIGHT", 0, -3)
  K.dress(list, K.C.deep, 1, K.C.edge, 8)
  list:EnableMouse(true)
  list:Hide()
  badge:SetScript("OnClick", function() menu:Hide(); list:SetShown(not list:IsShown()) end)
  badge:SetScript("OnHide", function() list:Hide() end)
  plus:SetScript("OnClick", function() list:Hide(); menu:SetShown(not menu:IsShown()) end)
  plus:SetScript("OnHide", function() menu:Hide() end)
  NS.on("GLOBAL_MOUSE_DOWN", function()
    if list:IsShown() and not list:IsMouseOver() and not badge:IsMouseOver() then list:Hide() end
    if menu:IsShown() and not menu:IsMouseOver() and not plus:IsMouseOver() then menu:Hide() end
  end)
end
function CH.strip()
  if CH.stripFrame then return CH.stripFrame end
  local gdm = rawget(_G, "GeneralDockManager")
  if type(gdm) ~= "table" then return nil end
  local s = CreateFrame("Frame", nil, UIParent)
  s:SetAllPoints(gdm)
  if s.EnableMouse then s:EnableMouse(false) end
  CH.stripFrame, CH.gdm = s, gdm
  if CH.frames[1] then CH.addTabButton(s) end
  return s
end
function CH.ghost(i, tab)
  local g = CH.ghosts[i]
  if g then return g end
  local K = NS.kit
  g = CreateFrame("Frame", nil, CH.stripFrame)
  if g.EnableMouse then g:EnableMouse(false) end
  g:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, 0); g:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
  -- (1.60.4) each tab an outlined tile, a pixel in from its neighbours; the chosen one edged in your theme's colour
  g.tile = CreateFrame("Frame", nil, g)
  g.tile:SetPoint("TOPLEFT", 1, -2); g.tile:SetPoint("BOTTOMRIGHT", -1, 1)
  K.dress(g.tile, K.C.card, 0.55, K.C.edge, 4)
  -- A child frame paints over every layer of its parent. Keep the label and
  -- indicators on the tile itself so its opaque fill cannot cover them.
  g.hover = g.tile:CreateTexture(nil, "ARTWORK")
  g.hover:SetPoint("BOTTOMLEFT", 8, 3); g.hover:SetPoint("BOTTOMRIGHT", -8, 3); g.hover:SetHeight(2)
  g.hover:SetColorTexture(K.C.line[1], K.C.line[2], K.C.line[3], 0.5); g.hover:Hide()
  g.text = K.text(g.tile, 11, K.C.text, K.BOLD)
  g.text:SetPoint("LEFT", 4, 1); g.text:SetPoint("RIGHT", -4, 1); g.text:SetJustifyH("CENTER")
  if g.text.SetShadowOffset then g.text:SetShadowOffset(1, -1); g.text:SetShadowColor(0, 0, 0, 1) end
  g.line = g.tile:CreateTexture(nil, "OVERLAY")
  g.line:SetPoint("BOTTOMLEFT", 8, 3); g.line:SetPoint("BOTTOMRIGHT", -8, 3); g.line:SetHeight(2)
  local c = K.C.line
  g.line:SetColorTexture(0, 0, 0, .42); g.line:Hide()
  -- Lift dark accents towards white for legible black text on every theme.
  g.activeFill = {.42 + .58*c[1], .42 + .58*c[2], .42 + .58*c[3]}
  g.unreadText = {.58 + .42*c[1], .58 + .42*c[2], .58 + .42*c[3]}
  CH.ghosts[i] = g
  return g
end
function CH.tabName(i, tab)
  local tx = rawget(tab, "Text") or rawget(_G, "ChatFrame" .. i .. "TabText")
  local s = tx and tx.GetText and tx:GetText()
  if (s == nil or s == "") and tab.GetText then s = tab:GetText() end
  -- (1.60.6) a tab whose text the game didn't fill (Combat Log on Forever): the window's own name
  if s == nil or s == "" then
    local info = rawget(_G, "GetChatWindowInfo")
    local ok, n = false, nil
    if info then ok, n = pcall(info, i) end
    if ok and type(n) == "string" and n ~= "" then s = n end
  end
  if (s == nil or s == "") and i == 2 then s = L["Combat log"] end
  return s
end
-- (1.60.6) the game slides docked tabs that don't fit out of its strip (its scroll area clips them; ours would draw
-- on top of each other): a ghost shows only while its tab sits inside that area
function CH.inDock(tab)
  local sf = rawget(CH.gdm, "scrollFrame")
  if type(sf) ~= "table" or not tab.GetParent then return true end
  local child = rawget(sf, "child") or (sf.GetScrollChild and NS.V(sf.GetScrollChild, sf))
  local par = tab:GetParent()
  if par ~= child and par ~= sf then return true end
  local l, r = tonumber(NS.V(tab.GetLeft, tab)), tonumber(NS.V(tab.GetRight, tab))
  local sl, sr = tonumber(NS.V(sf.GetLeft, sf)), tonumber(NS.V(sf.GetRight, sf))
  if not (l and r and sl and sr) then return true end
  return l >= sl - 2 and r <= sr + 2
end
local function selectExtra(self, button)
  CH.moreTile.menu:Hide()
  local tab = _G["ChatFrame"..self.index.."Tab"]
  if button == "RightButton" and tab and tab.Click then
    tab:Click(button)
  elseif FCFDock_SelectWindow and GENERAL_CHAT_DOCK then
    FCFDock_SelectWindow(GENERAL_CHAT_DOCK, CH.frames[self.index])
  elseif tab and tab.Click then
    tab:Click()
  end
  CH.update()
end

-- One final tab lists only conversations that no longer fit.
function CH.more(hidden)
  local badge = CH.moreTile
  if not badge then return end
  local menu, n = badge.menu, #hidden
  if n == 0 then menu:Hide() end
  local unread, active = false, false
  for _, id in ipairs(hidden) do
    if CH.frames[id] == CH.selected() then active = true; CH.unread[id] = nil end
    if CH.unread[id] then unread = true end
  end
  badge.t:SetText("+" .. n)
  badge:SetOn(active)
  if unread and not active then badge.t:SetTextColor(unpack(NS.kit.C.line)) end
  menu:SetHeight(10 + n*26)
  table.sort(hidden)
  for j, id in ipairs(hidden) do
    local b = menu.hiddenTabs[j]
    if not b then
      b = NS.kit.button(menu, "", 152, 24)
      b.t:SetWidth(144)
      b.t:SetWordWrap(false)
      b:SetPoint("TOPLEFT", 6, -6-(j-1)*26)
      b:SetScript("OnClick", selectExtra)
      menu.hiddenTabs[j] = b
    end
    b.index = id
    local name = CH.tabName(id, _G["ChatFrame"..id.."Tab"]) or ""
    b.t:SetText((CH.unread[id] and "* " or "") .. name)
    b:SetOn(CH.frames[id] == CH.selected())
    b:Show()
  end
  for j = n+1, #menu.hiddenTabs do menu.hiddenTabs[j]:Hide() end
end

local function edge(frame, method)
  local x = frame and NS.V(frame[method], frame)
  if type(x) == "number" then return x * (NS.V(frame.GetEffectiveScale, frame) or 1) end
end
function CH.tabs(over)
  local s = CH.strip()
  if not s then return end
  local gdm = CH.gdm
  if gdm.GetAlpha and gdm:GetAlpha() ~= 0 then gdm:SetAlpha(0) end
  local shown = gdm.IsShown and gdm:IsShown() and true or false
  if s:IsShown() ~= shown then s:SetShown(shown) end
  -- one layer above the chat and its card (checked every time: the game re-levels chat frames)
  local cf1 = CH.frames[1]
  if cf1 then
    local st = "MEDIUM"
    if s:GetFrameStrata() ~= st then s:SetFrameStrata(st) end
    local lv = math.max(40, (cf1:GetFrameLevel() or 1) + 20)
    if (s:GetFrameLevel() or 0) < lv then s:SetFrameLevel(lv) end
  end
  local sel, K = CH.selected(), NS.kit
  local hidden, limit = {}, edge(CH.plus, "GetLeft")
  for i, cf in pairs(CH.frames) do
    local tab = rawget(_G, "ChatFrame" .. i .. "Tab")
    if type(tab) == "table" then
      local g = CH.ghost(i, tab)
      local want = CH.docked(i) and tab.IsShown and tab:IsShown() and true or false
      local right = want and edge(tab, "GetRight")
      if want and (not CH.inDock(tab) or (limit and right and right > limit-1)) then
        want = false
        hidden[#hidden+1] = i
      end
      g:SetShown(want)
      if want and g:GetFrameLevel() <= s:GetFrameLevel() then g:SetFrameLevel(s:GetFrameLevel()+1) end
      if want then
        -- Keep the same type size across the strip. The dock owns the
        -- width, and the overflow menu handles tabs outside that width.
        g.text:SetText(CH.tabName(i, tab) or "")
        local on = sel == cf
        if on then CH.unread[i] = nil end
        local c = on and CH.TAB_INK or (CH.unread[i] and g.unreadText) or CH.TAB_OFF
        if g.text.SetShadowOffset then g.text:SetShadowOffset(on and 0 or 1, on and 0 or -1) end
        g.text:SetTextColor(c[1], c[2], c[3], 1)
        local dot = CH.dots[i]
        if not dot then
          dot = g.tile:CreateTexture(nil, "OVERLAY"); dot:SetSize(5, 5); dot:SetPoint("TOPRIGHT", -3, -4)
          dot:SetColorTexture(K.C.line[1], K.C.line[2], K.C.line[3], 1)
          CH.dots[i] = dot
        end
        dot:SetShown(CH.unread[i] and not on and true or false)
        local hot = tab.IsMouseOver and tab:IsMouseOver()
        local e = on and K.C.line or (hot and K.C.mute) or K.C.edge
        if g.tile.edge and g.tile.edge.SetVertexColor then g.tile.edge:SetVertexColor(e[1], e[2], e[3], 1) end
        local fill = on and g.activeFill or K.C.deep
        g.tile.bg:SetColorTexture(fill[1], fill[2], fill[3], on and 1 or .92)
        g.line:SetShown(on)
        g.hover:SetShown(not on and tab.IsMouseOver and tab:IsMouseOver() and true or false)
      end
    end
  end
  -- Reserve the count only after the first tab overflows.
  local badge = CH.moreTile
  if badge and #hidden > 0 then
    local left = edge(badge, "GetLeft")
    for i, g in pairs(CH.ghosts) do
      local right = g:IsShown() and edge(_G["ChatFrame"..i.."Tab"], "GetRight")
      if left and right and right > left-2 then
        g:Hide()
        hidden[#hidden+1] = i
      end
    end
  end
  CH.more(hidden)
  -- Tabs always shown off: the strip shows only while the mouse is over the chat
  local popup = CH.plus and (CH.plus.menu:IsShown() or badge.menu:IsShown())
  local a = (NS.get("chat", "tabs") or over or popup) and 1 or 0
  if CH.plus then CH.plus:SetShown(a > 0) end
  if badge then badge:SetShown(a > 0 and #hidden > 0) end
  if s:GetAlpha() ~= a then s:SetAlpha(a) end
end

-- ---------------------------------------------------------------- scrolling
-- a slim bar inside the card's right edge, shown while you've scrolled up or the mouse is over the chat, and a button
-- that jumps back to the newest line
function CH.scrollBar(i, card)
  local K, cf = NS.kit, CH.frames[i]
  local t = card:CreateTexture(nil, "ARTWORK")
  t:SetWidth(3); t:SetColorTexture(1, 1, 1, 0.06)
  local th = card:CreateTexture(nil, "OVERLAY")
  th:SetWidth(3); local c = K.C.line; th:SetColorTexture(c[1], c[2], c[3], 0.8)
  card.track, card.thumb = t, th
  local b = CreateFrame("Button", nil, card)
  b:SetSize(18, 18)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollEnd-Up")
  b:SetAlpha(0.7)
  b:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(L["Back to the newest line"]); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self:SetAlpha(0.7); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function() if cf.ScrollToBottom then cf:ScrollToBottom() end; CH.update() end)
  b:Hide()
  card.newest = b
  CH.placeBar(i)
end
function CH.placeBar(i)
  local card, base = CH.cards[i], CH.base(i)
  local t = card.track
  t:ClearAllPoints()
  t:SetPoint("TOPRIGHT", base, "TOPRIGHT", 4, 0); t:SetPoint("BOTTOMRIGHT", base, "BOTTOMRIGHT", 4, 0)
  card.newest:ClearAllPoints(); card.newest:SetPoint("BOTTOMRIGHT", base, "BOTTOMRIGHT", -14, 4)
end
function CH.scrollLook(i, over)
  local cf, card = CH.frames[i], CH.cards[i]
  local off = tonumber(NS.V(cf.GetScrollOffset, cf)) or 0
  local max = tonumber(cf.GetMaxScrollRange and NS.V(cf.GetMaxScrollRange, cf)) or 0
  card.newest:SetShown(off > 0)
  local show = max > 0 and (off > 0 or over)
  card.track:SetShown(show and true or false); card.thumb:SetShown(show and true or false)
  if not show then return end
  local h = tonumber(card.track:GetHeight()) or 0
  if h <= 0 then return end
  local size = CH.SIZE[NS.get("chat", "size")] or CH.SIZE.M
  local page = math.max(1, math.floor(h / (size + 1)))
  local th = math.max(14, h * page / (page + max))
  card.thumb:SetHeight(th)
  card.thumb:ClearAllPoints()
  card.thumb:SetPoint("BOTTOM", card.track, "BOTTOM", 0, (h - th) * math.min(1, off / max))
end

-- ---------------------------------------------------------------- resizing
-- The grip at the dock's bottom right. The chat window is never given a size (the game answers a size change with
-- work that must stay its own): its top left is pinned and its bottom right follows the mouse, and the game lays the
-- dock out again by itself. The size is kept for the account and put back at login.
function CH.grip(i, card)
  local b = CreateFrame("Button", nil, card)
  b:SetSize(22, 22)
  b:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(50)
  b:EnableMouse(true)
  b:RegisterForDrag("LeftButton")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.icon:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  b:SetAlpha(0.35)
  b:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(L["Drag to resize the chat"]); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) if not CH.sizing then self:SetAlpha(0.35) end; if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnMouseDown", function(self, key) if not key or key == "LeftButton" then CH.startSize(self) end end)
  b:SetScript("OnDragStart", CH.startSize)
  b:SetScript("OnDragStop", CH.stopSize)
  b:SetScript("OnHide", function(self) if CH.sizing and CH.sizing.btn == self then CH.stopSize(self) end end)
  b:SetScript("OnMouseUp", function(self) CH.stopSize(self) end)
  card.grip = b
  local move = CreateFrame("Button", nil, card)
  card.moveGrip = move
  move:SetSize(22, 22)
  move:SetFrameStrata("MEDIUM")
  move:SetFrameLevel(50)
  move:RegisterForDrag("LeftButton")
  for x = -3, 3, 6 do
    for y = -5, 5, 5 do
      local dot = move:CreateTexture(nil, "ARTWORK")
      dot:SetSize(3, 3)
      dot:SetPoint("CENTER", x, y)
      dot:SetColorTexture(1, 1, 1, 1)
    end
  end
  move:SetAlpha(0.35)
  move:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(L["Drag to move chat outside combat"]); GameTooltip:Show() end
  end)
  move:SetScript("OnLeave", b:GetScript("OnLeave"))
  move:SetScript("OnDragStart", function(self) CH.startSize(self, true) end)
  move:SetScript("OnDragStop", CH.stopSize)
  move:SetScript("OnHide", CH.stopSize)
end
function CH.clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
function CH.setSize(cf, l, t, w, h)
  w, h = CH.clamp(w, CH.MIN_W, CH.MAX_W), CH.clamp(h, CH.MIN_H, CH.MAX_H)
  cf:ClearAllPoints()
  cf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
  cf:SetSize(w, h)
  return w, h
end
function CH.position(cf, l, t, w, h)
  local scale = UIParent:GetEffectiveScale() / cf:GetEffectiveScale()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local left = 6 + (NS.get("chat", "buttons") and CH.SIDEW or 0)
  if sw and sw > 0 then l = CH.clamp(l, left, sw * scale - w - 6) end
  if sh and sh > 0 then t = math.min(sh * scale - CH.TOP, math.max(h + 6, t)) end
  cf:ClearAllPoints()
  cf:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
  return l, t
end
function CH.startSize(btn, moving)
  if CH.sizing then return end
  local cf = CH.frames[1]
  if NS.LK.inCombat() or not cf or not cf.GetLeft then return end
  local l, t = cf:GetLeft(), cf:GetTop()
  if not (l and t) then return end
  if GameTooltip then GameTooltip:Hide() end
  CH.sizing = {btn = btn, cf = cf, l = l, t = t, s = (cf.GetEffectiveScale and cf:GetEffectiveScale()) or 1, w = cf:GetWidth(), h = cf:GetHeight()}
  if moving then
    local x, y = GetCursorPosition()
    CH.sizing.dx, CH.sizing.dy = l - x / CH.sizing.s, t - y / CH.sizing.s
  end
  btn:SetScript("OnUpdate", function() CH.sizeTo() end)
end
function CH.sizeTo(x, y)
  local z = CH.sizing
  if not z then return end
  if NS.LK.inCombat() then CH.stopSize(z.btn); return end
  if not x then
    local gx, gy = GetCursorPosition()
    if not (gx and gy) then return end
    x, y = gx / z.s, gy / z.s
  end
  if z.dx then
    z.l, z.t = CH.position(z.cf, x + z.dx, y + z.dy, z.w, z.h)
    return
  end
  z.w, z.h = CH.setSize(z.cf, z.l, z.t, x - z.l, z.t - y)
end
function CH.stopSize(btn)
  local z = CH.sizing
  if not z or z.btn ~= btn then return end
  btn:SetScript("OnUpdate", nil); btn:SetAlpha(0.35)
  CH.sizing = nil
  if z.dx and type(BeautifulUIDB) == "table" then
    BeautifulUIDB.chatPosition = {left = z.l, top = z.t}
  end
  if type(BeautifulUIDB) == "table" and z.w and z.h then BeautifulUIDB.chatSize = {w = math.floor(z.w + 0.5), h = math.floor(z.h + 0.5)} end
  for i in pairs(CH.frames) do CH.place(i); CH.placeBar(i) end
end
-- the kept size, put back once the game has placed the chat at login
function CH.applySize()
  local sz = type(BeautifulUIDB) == "table" and BeautifulUIDB.chatSize
  local cf = CH.frames[1]
  if type(sz) ~= "table" or not (cf and cf.GetLeft) or NS.LK.inCombat() then return end
  local l, t = cf:GetLeft(), cf:GetTop()
  if not (l and t and tonumber(sz.w) and tonumber(sz.h)) then return end
  if CH.sizing then return end
  local w, h = CH.setSize(cf, l, t, sz.w, sz.h)
  local pos = BeautifulUIDB.chatPosition
  if type(pos) == "table" and tonumber(pos.left) and tonumber(pos.top) then
    CH.position(cf, tonumber(pos.left), tonumber(pos.top), w, h)
  end
end

-- ---------------------------------------------------------------- kept across Reload UI
-- this character's kept lines: BeautifulUIDB.chatLog[GUID][window] = {{text, r, g, b, time}, ...}
function CH.log()
  if type(BeautifulUIDB) ~= "table" then return nil end
  local who = rawget(_G, "UnitGUID") and NS.V(UnitGUID, "player")
  if type(who) ~= "string" then return nil end
  if type(BeautifulUIDB.chatLog) ~= "table" then BeautifulUIDB.chatLog = {} end
  local all = BeautifulUIDB.chatLog
  if type(all[who]) ~= "table" then all[who] = {} end
  return all[who]
end
local function num(v) if type(v) == "number" and not NS.issecret(v) then return v end end
-- a player's line, as the game wrote it in the window (time stamp, channel, names and links included)
function CH.capture(i, text, r, g, b)
  local p = CH.pending[i]
  CH.pending[i] = nil
  if CH.replaying or not CH.on or not NS.get("chat", "history") then return end
  if not p or p.at ~= (GetTime and GetTime()) then return end
  if type(text) ~= "string" or NS.issecret(text) or text == "" then return end
  local log = CH.log()
  if not log then return end
  local t = log[i]
  if type(t) ~= "table" then t = {}; log[i] = t end
  table.insert(t, {text, num(r), num(g), num(b), GetServerTime and GetServerTime() or 0})
  while #t > CH.KEEP_MAX do table.remove(t, 1) end
end
function CH.replay()
  if CH.replayed or not NS.get("chat", "history") then return end
  CH.replayed = true
  local log = CH.log()
  if not log then return end
  local now = GetServerTime and GetServerTime() or 0
  CH.replaying = true
  for i, lines in pairs(log) do
    local cf = CH.frames[i]
    if type(lines) == "table" then
      local keep = {}
      for _, ln in ipairs(lines) do
        if type(ln) == "table" and type(ln[1]) == "string" and now - (tonumber(ln[5]) or now) < CH.KEEP_FOR then
          table.insert(keep, ln)
          if cf and cf.AddMessage then pcall(cf.AddMessage, cf, ln[1], ln[2], ln[3], ln[4]) end
        end
      end
      log[i] = keep
    end
  end
  CH.replaying = false
end

-- ---------------------------------------------------------------- watching (no hooks on the game's chat code)
-- never lets an error stop the ticker: it's kept for the self-check
function CH.update()
  local ok, err = pcall(CH.updateNow)
  if not ok then CH.err = tostring(err) end
end
function CH.updateNow()
  if not CH.on then return end
  local over = false
  local sel, copy = CH.selected(), CH.wantCopy()
  for i, cf in pairs(CH.frames) do
    local b = CH.cards[i].copyBtn
    if b:IsShown() ~= copy then b:SetShown(copy) end
    local card, eb = CH.cards[i], CH.edits[i]
    local open = eb and eb.IsShown and eb:IsShown() and true or false
    if CH.based[i] ~= CH.base(i) or CH.open[i] ~= open then CH.place(i); CH.placeBar(i) elseif not CH.editAt(i) then CH.placeEdit(i) end
    -- in the dock, only the chosen window's card (the others' would stack over the tabs)
    local want = (not CH.docked(i)) or sel == cf
    local side = (CH.docked(i) and NS.get("chat", "buttons")) and CH.SIDEW or 0
    if CH.sided and CH.sided[i] ~= side then CH.place(i) end
    if card:IsShown() ~= want then card:SetShown(want) end
    -- the grip resizes the dock (a window of its own keeps the game's grip)
    if card.grip then card.grip:SetShown(CH.docked(i)); card.moveGrip:SetShown(CH.docked(i)) end
    local o = want and card.IsMouseOver and card:IsMouseOver() and true or false
    over = over or o or open
    CH.scrollLook(i, o)
  end
  if NS.get("chat", "buttons") then CH.seat() end
  over = over or (CH.stripFrame and CH.stripFrame.IsMouseOver and CH.stripFrame:IsMouseOver()) or false
  CH.tabs(over)
  CH.idle(over or CH.sizing)
end

-- Keep the tabs readable even when the message pane is idle.
function CH.idle(active)
  local now = GetTime()
  if active or not CH.lastActive then CH.lastActive = now end
  local fade = CH.on and NS.get("chat", "idle") and CH.clamp(now - CH.lastActive - 15, 0, 1) or 0
  CH.originalAlpha = CH.originalAlpha or {}
  for i, cf in pairs(CH.frames) do
    if fade > 0 and cf:IsShown() then
      local a = CH.originalAlpha[i] or cf:GetAlpha()
      CH.originalAlpha[i] = a
      cf:SetAlpha(a * (1 - fade * 0.7))
    elseif CH.originalAlpha[i] then
      cf:SetAlpha(CH.originalAlpha[i])
      CH.originalAlpha[i] = nil
    end
  end
end

-- ---------------------------------------------------------------- copying
-- the copy button at a window's top right: faint until the mouse is over the window
-- OneForAll can already provide the same copy action on every chat window.
-- Read its preference without touching its settings or its frames.
function CH.wantCopy()
  local db = rawget(_G, "OneForAllDB")
  return NS.get("chat","copy") and not (type(db) == "table" and type(db.qol) == "table" and db.qol.copyChat) or false
end
function CH.copyButton(cf, card)
  local b = CreateFrame("Button", nil, card)
  b:SetSize(16, 16)
  b:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -4)
  b:SetFrameLevel((cf:GetFrameLevel() or 1) + 4)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
  b:SetAlpha(0.35)
  b:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(L["Copy this chat"]); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self:SetAlpha(0.35); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function() CH.copy(cf) end)
  b:SetShown(CH.wantCopy())
  card.copyBtn = b
  return b
end
-- a chat line as plain text: no colours, pictures or link codes (a link keeps its [name])
function CH.plain(s)
  s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  s = s:gsub("|H.-|h(.-)|h", "%1")
  return s
end
-- the window's recent lines, oldest first; lines the game hides are left out
function CH.lines(cf)
  local out = {}
  if not (cf.GetNumMessages and cf.GetMessageInfo) then return nil end
  local n = NS.V(cf.GetNumMessages, cf) or 0
  for i = math.max(1, n - CH.MAX_LINES + 1), n do
    local text = NS.V(cf.GetMessageInfo, cf, i)
    if type(text) == "string" then table.insert(out, CH.plain(text)) end
  end
  return out
end
function CH.copy(cf)
  local lines = CH.lines(cf)
  if not lines then NS.say(L["This client can't read chat lines back, so there's nothing to copy."]); return end
  CH.box(L["Copy this chat"], table.concat(lines, "\n"), false)
end
-- the copy box: one shared window with the text selected for Ctrl+C (Escape closes it)
function CH.box(title, text, single)
  local K = NS.kit
  local B = CH.boxFrame
  if not B then
    B = K.card(UIParent, 560, 320)
    B.name = "BeautifulUI_Copy"
    _G.BeautifulUI_Copy = B
    table.insert(UISpecialFrames, "BeautifulUI_Copy")
    B:SetFrameStrata("DIALOG"); B:SetPoint("CENTER"); B:EnableMouse(true)
    B.title = K.text(B, 14, K.C.line, K.BOLD); B.title:SetPoint("TOPLEFT", 14, -12)
    B.note = K.text(B, 11, K.C.mute); B.note:SetPoint("TOPLEFT", 14, -32); B.note:SetText(L["Selected: press Ctrl+C to copy it."])
    B.close = K.button(B, L["Close"], 80, 22); B.close:SetPoint("TOPRIGHT", -12, -10)
    B.close:SetScript("OnClick", function() B:Hide() end)
    B.scroll = CreateFrame("ScrollFrame", nil, B, "UIPanelScrollFrameTemplate")
    B.scroll:SetPoint("TOPLEFT", 14, -54); B.scroll:SetPoint("BOTTOMRIGHT", -34, 14)
    B.edit = CreateFrame("EditBox", nil, B.scroll)
    B.edit:SetMultiLine(true); B.edit:SetAutoFocus(false); B.edit:SetWidth(500)
    B.edit:SetFont(K.FONT, 12, ""); B.edit:SetTextColor(K.C.text[1], K.C.text[2], K.C.text[3])
    B.edit:SetScript("OnEscapePressed", function() B:Hide() end)
    B.scroll:SetScrollChild(B.edit)
    CH.boxFrame = B
  end
  B.title:SetText(title)
  B:SetHeight(single and 110 or 320)
  B.edit:SetText(text or "")
  B:Show()
  if B.edit.SetFocus then B.edit:SetFocus() end
  if B.edit.HighlightText then B.edit:HighlightText() end
  return B
end

-- ---------------------------------------------------------------- web links
-- a web address in a chat line becomes a link (the text between the game's own links only); clicking it opens the
-- copy box with the address selected. The game can't open a web page itself.
CH.URL = {"(%a[%w+.-]*://[%w%-%._~:/%?#%[%]@!%$&'%*%+,;=%%]+)", "(www%.[%w%-]+%.[%w%-%.]+[%w%-%._~:/%?#%[%]@!%$&'%*%+,;=%%]*)"}
local function wrap(url) return "|cff8fb8ff|H" .. CH.LINK .. url .. "|h[" .. url .. "]|h|r" end
-- run fn on the parts of s outside the game's links
local function outside(s, fn)
  local out, pos = {}, 1
  while true do
    local a, b = s:find("|H.-|h.-|h", pos)
    if not a then break end
    table.insert(out, fn(s:sub(pos, a - 1)))
    table.insert(out, s:sub(a, b))
    pos = b + 1
  end
  table.insert(out, fn(s:sub(pos)))
  return table.concat(out)
end
function CH.linkify(msg)
  if type(msg) ~= "string" or NS.issecret(msg) then return nil end
  local new = outside(msg, function(part) return (part:gsub(CH.URL[1], wrap)) end)
  new = outside(new, function(part) return (part:gsub(CH.URL[2], wrap)) end)
  if new == msg then return nil end
  return new
end
-- a player's line on its way to a window: noted, so the line the game then adds there is kept across Reload UI
function CH.filter(self, event, msg, ...)
  CH.lastActive = GetTime()
  if not CH.on then return false end
  local i = type(self) == "table" and CH.index[self]
  if i then CH.pending[i] = {event = event, at = GetTime and GetTime()} end
  local new = NS.get("chat", "links") and CH.linkify(msg) or nil
  if new then return false, new, ... end
  return false
end
-- a click on one of our links (the modern client's addon links, else after the game's own handling)
function CH.onLink(link)
  if type(link) ~= "string" or link:sub(1, #CH.LINK) ~= CH.LINK then return false end
  local now = NS.now and NS.now() or 0
  if CH.lastClick == link and CH.lastAt == now then return true end
  CH.lastClick, CH.lastAt = link, now
  CH.box(L["Copy the link"], link:sub(#CH.LINK + 1), true)
  return true
end
function CH.hookLinks()
  local reg = rawget(_G, "EventRegistry")
  if reg and reg.RegisterCallback then
    pcall(reg.RegisterCallback, reg, "SetItemRef", function(_, link) CH.onLink(link) end, CH)
    CH.how = "addon links"
  end
  if rawget(_G, "SetItemRef") then
    hooksecurefunc("SetItemRef", function(link) CH.onLink(link) end)
    CH.how = CH.how and (CH.how .. " + SetItemRef") or "SetItemRef"
  end
  local add = rawget(_G, "ChatFrame_AddMessageEventFilter")
  if add then for _, e in ipairs(CH.EVENTS) do add(e, CH.filter) end end
end


local function whisper()
  if not CH.on then return end
  CH.lastActive = GetTime()
  local choice = NS.get("chat", "whisper")
  if choice == "bell" or choice == "chime" then
    if PlaySound then pcall(PlaySound, choice == "bell" and 3081 or 12867, "Master") end
  end
end
NS.on("CHAT_MSG_WHISPER", whisper)
NS.on("CHAT_MSG_BN_WHISPER", whisper)

NS.module("chat", {name = "Chat", order = 8, other = {"Chat"},
  enable = function()
    for i = 1, (rawget(_G, "NUM_CHAT_WINDOWS") or 10) do CH.dress(i) end
    CH.hookLinks()
    CH.on = true
    CH.side()
    CH.replay()
    CH.update()
    NS.LK.tick("bui chat", 0.1, CH.update)
    -- the kept size once the game has placed the chat (and again, in case its layout comes late)
    NS.LK.later(1, CH.applySize)
    NS.LK.later(4, CH.applySize)
    -- (1.58.0) the first time: one tab per chat type (later, the + menu's One tab per type adds new channels)
    NS.LK.later(6, function()
      if not CH.on then return end
      NS.LK.safe("chat general", function()
        if not CH.on then return end
        if BeautifulUIDB and BeautifulUIDB.chatSplit then CH.general() else CH.split() end
      end)
    end)
    NS.on("CHAT_MSG_CHANNEL_NOTICE", function(notice)
      if CH.on and not NS.issecret(notice) and notice == "YOU_JOINED" then
        NS.LK.safe("chat joined", CH.general)
      end
    end)
  end,
  disable = function()
    CH.on = false
    CH.idle(true)
    NS.LK.untick("bui chat")
    for n in pairs(CH.orig) do CH.unseat(n) end
    CH.unmute("chat:"); CH.unblank(); NS.showBits("chat:")
    if CH.gdm and CH.gdm.SetAlpha then CH.gdm:SetAlpha(1) end
    if CH.stripFrame then CH.stripFrame:Hide() end
    for _, c in pairs(CH.cards) do c:Hide() end
  end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "chat" or not CH.on then return end
  if key == "buttons" then CH.side(); return end
  if key == "tabs" or key == "idle" then CH.update(); return end
  if key == "history" then
    -- off forgets what was kept
    if not NS.get("chat", "history") and type(BeautifulUIDB) == "table" and type(BeautifulUIDB.chatLog) == "table" then
      local who = rawget(_G, "UnitGUID") and NS.V(UnitGUID, "player")
      if type(who) == "string" then BeautifulUIDB.chatLog[who] = nil end
    end
    return
  end
  for i, cf in pairs(CH.frames) do
    if key == "size" then CH.font(cf)
    elseif key == "fade" and cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false)
    elseif key == "copy" and CH.cards[i].copyBtn then CH.cards[i].copyBtn:SetShown(CH.wantCopy()) end
  end
end)
