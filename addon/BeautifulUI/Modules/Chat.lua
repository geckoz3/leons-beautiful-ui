-- Leon's Beautiful UI: chat (1.4), slim. The game's chat windows in the Soft Slate look: a card behind each window and
-- its typing box, flat tabs, the look's font at three sizes; web links in chat you can click to copy, and a copy button
-- that puts a window's recent lines in a box to copy from. The windows themselves stay the game's (docking, tabs,
-- channels, its own settings); their art is faded out (NS.hideBit) and comes back when the part is off.
-- Hidden values: a line the game hides from addons is left out of the copy box and never gets links.
local _, NS = ...
NS = NS or {}
local L = NS.L
local CH = {on = false, cards = {}, frames = {}, tabs = {}, edits = {}}
NS.chat = CH
CH.SIZE = {S = 12, M = 13, L = 15}
-- the art on a chat window, its tab and its typing box (named ChatFrame1Background and so on, or fields)
CH.WINDOW_ART = {"Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
  "LeftTexture", "RightTexture", "TopTexture", "BottomTexture"}
CH.TAB_ART = {"Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle",
  "HighlightRight", "SelectedLeft", "SelectedMiddle", "SelectedRight"}
CH.EDIT_ART = {"Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight"}
CH.EVENTS = {"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY",
  "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
  "CHAT_MSG_CHANNEL", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_INSTANCE_CHAT",
  "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_EMOTE"}
CH.TOP = 30 -- the tab strip at the card's top
-- (1.25) the game's buttons beside the chat (menu, channels, voice, the scroll buttons): hidden unless Side buttons is on
CH.SIDE = {"ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton",
  "QuickJoinToastButton", "FriendsMicroButton", "ChatFrame1ButtonFrame"}
-- (1.25) channel names, short: "[2. Trade - English 54]" becomes "[T]"
CH.SHORT = {{"^General", "G"}, {"^Trade", "T"}, {"^LocalDefense", "LD"}, {"^LookingForGroup", "LFG"}, {"^WorldDefense", "WD"},
  {"^Services", "S"}, {"^GuildRecruitment", "GR"}, {"^World", "W"}, {"^Newcomer", "N"}}
CH.LINK = "addon:BeautifulUI:url:"
CH.MAX_LINES = 300

-- ---------------------------------------------------------------- the look
local function art(obj, base, key, list)
  for _, k in ipairs(list) do
    local t = (type(obj) == "table" and rawget(obj, k)) or rawget(_G, base .. k)
    if t then NS.hideBit(t, key .. k) end
  end
end
-- a card behind f (a child one level under it, so the game's text stays on top)
function CH.cardBehind(f, pad, a)
  local K = NS.kit
  local c = CreateFrame("Frame", nil, f)
  c:SetPoint("TOPLEFT", f, "TOPLEFT", -pad, pad)
  c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", pad, -pad)
  K.dress(c, K.C.card, a, K.C.edge, 8)
  NS.skin.lift(c, 8, true)
  c:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  return c
end
function CH.dress(i)
  local name = "ChatFrame" .. i
  local cf = rawget(_G, name)
  if type(cf) ~= "table" or CH.frames[i] then return end
  CH.frames[i] = cf
  art(cf, name, "chat:" .. name, CH.WINDOW_ART)
  local card = CH.cardBehind(cf, 6, 0.82)
  CH.cards[i] = card
  -- (1.25) one card for the tabs, the lines and the typing box: the tabs on a strip at its top, a line under them
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", cf, "TOPLEFT", -6, CH.TOP)
  card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 6, -6)
  NS.skin.header(card, CH.TOP - 4, NS.kit.C.line, 8)
  card.rule = card:CreateTexture(nil, "BORDER", nil, 3)
  card.rule:SetPoint("TOPLEFT", 6, -(CH.TOP - 2)); card.rule:SetPoint("TOPRIGHT", -6, -(CH.TOP - 2)); card.rule:SetHeight(1)
  local e = NS.kit.C.edge
  card.rule:SetColorTexture(e[1], e[2], e[3], 1)
  local tab = rawget(_G, name .. "Tab")
  if tab then
    art(tab, name .. "Tab", "chat:" .. name .. "Tab", CH.TAB_ART)
    CH.tabs[i] = tab
    local tx = CH.tabText(tab, i)
    -- the font at the game's tab size, so names fit the tab the game sized for them (bold cut them: "Gene...")
    if tx and tx.SetFont then tx:SetFont(NS.kit.BOLD, 10, ""); if tx.SetShadowOffset then tx:SetShadowOffset(1, -1); tx:SetShadowColor(0, 0, 0, 1) end end
    local resize = rawget(_G, "PanelTemplates_TabResize")
    if resize then pcall(resize, tab, 8) end
    -- the chosen tab underlined in the theme's colour
    tab.buiLine = tab:CreateTexture(nil, "OVERLAY")
    tab.buiLine:SetPoint("BOTTOMLEFT", 6, 2); tab.buiLine:SetPoint("BOTTOMRIGHT", -6, 2); tab.buiLine:SetHeight(2)
    local c = NS.kit.C.line
    tab.buiLine:SetColorTexture(c[1], c[2], c[3], 1)
    tab.buiLine:Hide()
    -- (1.28) the game fades tabs out frame by frame (UIFrameFade); with Tabs always shown, each fade step is undone
    if tab.SetAlpha and not rawget(tab, "buiAlphaHook") then
      rawset(tab, "buiAlphaHook", true)
      hooksecurefunc(tab, "SetAlpha", function(self, a)
        if CH.on and NS.get("chat", "tabs") and not CH.settingAlpha and type(a) == "number" and a < 1 and self:IsShown() then
          CH.settingAlpha = true; self:SetAlpha(1); CH.settingAlpha = false
        end
      end)
      -- (1.36.2) and the same for the words, which some clients fade apart from the tab
      if tx and tx.SetAlpha then
        hooksecurefunc(tx, "SetAlpha", function(self, a)
          if CH.on and NS.get("chat", "tabs") and not CH.settingAlpha and type(a) == "number" and a < 1 then
            CH.settingAlpha = true; self:SetAlpha(1); CH.settingAlpha = false
          end
        end)
      end
    end
  end
  local eb = rawget(_G, name .. "EditBox")
  if eb then
    art(eb, name .. "EditBox", "chat:" .. name .. "EditBox", CH.EDIT_ART)
    CH.edits[i] = eb
    eb.buiCard = card
    -- the typing box: inside the card, under the lines, the card growing down to hold it while it's open
    eb.buiRule = card:CreateTexture(nil, "BORDER", nil, 3)
    eb.buiRule:SetHeight(1); eb.buiRule:SetColorTexture(e[1], e[2], e[3], 1); eb.buiRule:Hide()
    CH.placeEdit(i)
    if eb.HookScript then
      eb:HookScript("OnShow", function() CH.fitCard(i) end)
      eb:HookScript("OnHide", function() CH.fitCard(i) end)
    end
    CH.fitCard(i)
  end
  CH.copyButton(cf, card)
  CH.font(cf)
  if cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false) end
end
function CH.placeEdit(i)
  local eb, cf = CH.edits[i], CH.frames[i]
  if not (eb and cf and eb.SetPoint) then return end
  NS.LK.safe("chat edit " .. i, function()
    eb:ClearAllPoints()
    eb:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", -4, -8)
    eb:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", 4, -8)
    if eb.SetHeight then eb:SetHeight(22) end
  end)
end
function CH.fitCard(i)
  local eb, cf, card = CH.edits[i], CH.frames[i], CH.cards[i]
  if not (cf and card) then return end
  local open = eb and eb.IsShown and eb:IsShown() and true or false
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", cf, "TOPLEFT", -6, CH.TOP)
  if open then card:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 2, -4) else card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 6, -6) end
  if eb and eb.buiRule then
    eb.buiRule:ClearAllPoints()
    eb.buiRule:SetPoint("TOPLEFT", cf, "BOTTOMLEFT", 0, -4); eb.buiRule:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", 0, -4)
    eb.buiRule:SetShown(open)
  end
end
-- the chosen tab: white text and the accent line; the others muted, and always readable (the game fades them)
function CH.tabLook()
  local sel = rawget(_G, "SELECTED_CHAT_FRAME") or rawget(_G, "SELECTED_DOCK_FRAME") or CH.frames[1]
  local K = NS.kit
  for i, tab in pairs(CH.tabs) do
    local on = sel == CH.frames[i]
    local tx = CH.tabText(tab, i)
    -- (1.27) never under the card (it was, and the names couldn't be read); the others a light grey, not muted
    local card = CH.cards[i]
    -- (1.30.2) a level only counts inside one layer: the tabs sat in a lower layer than the chat's card, so raising
    -- their level did nothing and they stayed under it. They join the card's layer first.
    if card and tab.SetFrameStrata and card.GetFrameStrata and tab.GetFrameStrata then
      local cs, ts = card:GetFrameStrata(), tab:GetFrameStrata()
      if CH.STRATA[cs] and (CH.STRATA[ts] or 0) < CH.STRATA[cs] then tab:SetFrameStrata(cs) end
    end
    if card and tab.SetFrameLevel and tab.GetFrameLevel and (tab:GetFrameLevel() or 0) <= (card:GetFrameLevel() or 0) + 1 then
      tab:SetFrameLevel((card:GetFrameLevel() or 0) + 3)
    end
    local c = on and K.C.text or CH.TAB_OFF
    if tx and tx.SetTextColor then tx:SetTextColor(c[1], c[2], c[3], 1) end
    -- (1.36.2) the game can fade the tab's words on their own: they stay at full strength too
    if tx and tx.SetAlpha and NS.get("chat", "tabs") then tx:SetAlpha(1) end
    if tx and tx.SetShadowOffset then tx:SetShadowOffset(1, -1); tx:SetShadowColor(0, 0, 0, 1) end
    if tab.buiLine then tab.buiLine:SetShown(on) end
    if NS.get("chat", "tabs") and tab.SetAlpha and tab.IsShown and tab:IsShown() then tab:SetAlpha(1) end
  end
end
CH.TAB_OFF = {0.86, 0.89, 0.92}
CH.STRATA = {BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8}
function CH.tabText(tab, i)
  local tx = rawget(tab, "Text") or rawget(_G, "ChatFrame" .. i .. "TabText")
  if not tx and tab.GetFontString then local ok, fs = pcall(tab.GetFontString, tab); if ok and type(fs) == "table" then tx = fs end end
  return tx
end
function CH.side()
  local show = NS.get("chat", "buttons")
  for _, n in ipairs(CH.SIDE) do
    if show then NS.giveBack(n) else NS.hideGame(n) end
  end
end
function CH.shortName(ch)
  if type(ch) ~= "string" or NS.issecret(ch) then return nil end
  local num, rest = ch:match("^(%d+)%. (.+)$")
  local base = rest or ch
  for _, p in ipairs(CH.SHORT) do
    if base:find(p[1]) then return p[2] end
  end
  if num then return num .. ". " .. base:gsub(" %- .*$", "") end
  return nil
end
function CH.font(cf)
  if not cf.SetFont then return end
  local size = CH.SIZE[NS.get("chat", "size")] or CH.SIZE.M
  cf:SetFont(NS.font(), size, "")
  if cf.SetShadowOffset then cf:SetShadowOffset(1, -1); cf:SetShadowColor(0, 0, 0, 0.8) end
end

-- ---------------------------------------------------------------- copying
-- the copy button at a window's top right: faint until the mouse is over the window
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
  b:SetShown(NS.get("chat", "copy") and true or false)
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
function CH.filter(_, event, msg, ...)
  if not CH.on then return false end
  local new = NS.get("chat", "links") and CH.linkify(msg) or nil
  if event == "CHAT_MSG_CHANNEL" and NS.get("chat", "short") then
    local a = {n = select("#", ...), ...}
    local short = CH.shortName(a[3])
    if short then
      a[3] = short
      return false, new or msg, unpack(a, 1, a.n)
    end
  end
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

NS.module("chat", {name = "Chat", order = 8, other = {"Chat"},
  enable = function()
    for i = 1, (rawget(_G, "NUM_CHAT_WINDOWS") or 10) do CH.dress(i) end
    CH.hookLinks()
    CH.on = true
    CH.side()
    for _, fn in ipairs({"FCF_Tab_OnClick", "FCFTab_UpdateColors", "FCFTab_UpdateAlpha", "FCF_FadeOutChatFrame", "FCF_SelectDockFrame"}) do
      if rawget(_G, fn) then hooksecurefunc(fn, function() CH.tabLook() end) end
    end
    -- the game puts the typing box back under its window when it lays the chat out again
    for _, fn in ipairs({"FCF_UpdateButtonSide", "FCF_DockUpdate", "FCF_RestorePositionAndDimensions"}) do
      if rawget(_G, fn) then hooksecurefunc(fn, function() for i in pairs(CH.edits) do CH.placeEdit(i); CH.fitCard(i) end end) end
    end
    CH.tabLook()
  end,
  disable = function() NS.showBits("chat:"); for _, n in ipairs(CH.SIDE) do NS.giveBack(n) end end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "chat" or not CH.on then return end
  if key == "buttons" then CH.side(); return end
  if key == "tabs" then CH.tabLook(); return end
  for i, cf in pairs(CH.frames) do
    if key == "size" then CH.font(cf)
    elseif key == "fade" and cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false)
    elseif key == "copy" and CH.cards[i].copyBtn then CH.cards[i].copyBtn:SetShown(NS.get("chat", "copy") and true or false) end
  end
end)
