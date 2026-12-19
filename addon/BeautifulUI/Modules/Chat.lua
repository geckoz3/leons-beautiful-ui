-- Leon's Beautiful UI: chat (1.4), slim. The game's chat windows in the Soft Slate look: a card behind each window and
-- its typing box, flat tabs, the look's font at three sizes; web links in chat you can click to copy, and a copy button
-- that puts a window's recent lines in a box to copy from. The windows themselves stay the game's (docking, tabs,
-- channels, its own settings); their art is faded out (NS.hideBit) and comes back when the part is off.
-- Hidden values: a line the game hides from addons is left out of the copy box and never gets links.
local _, NS = ...
NS = NS or {}
local L = NS.L
local CH = {on = false, cards = {}, frames = {}}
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
  NS.skin.lift(c, 8)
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
  local tab = rawget(_G, name .. "Tab")
  if tab then
    art(tab, name .. "Tab", "chat:" .. name .. "Tab", CH.TAB_ART)
    local tx = rawget(tab, "Text") or rawget(_G, name .. "TabText")
    if tx and tx.SetFont then tx:SetFont(NS.kit.BOLD, 11, "") end
  end
  local eb = rawget(_G, name .. "EditBox")
  if eb then
    art(eb, name .. "EditBox", "chat:" .. name .. "EditBox", CH.EDIT_ART)
    CH.cardBehind(eb, 0, 0.95)
  end
  CH.copyButton(cf, card)
  CH.font(cf)
  if cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false) end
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
function CH.filter(_, _, msg, ...)
  if not (CH.on and NS.get("chat", "links")) then return false end
  local new = CH.linkify(msg)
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
  end,
  disable = function() NS.showBits("chat:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod ~= "chat" or not CH.on then return end
  for i, cf in pairs(CH.frames) do
    if key == "size" then CH.font(cf)
    elseif key == "fade" and cf.SetFading then cf:SetFading(NS.get("chat", "fade") and true or false)
    elseif key == "copy" and CH.cards[i].copyBtn then CH.cards[i].copyBtn:SetShown(NS.get("chat", "copy") and true or false) end
  end
end)
