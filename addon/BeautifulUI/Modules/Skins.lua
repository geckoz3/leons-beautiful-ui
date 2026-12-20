-- Leon's Beautiful UI: game windows (1.6). Six of the game's windows in the Soft Slate look: character, spellbook,
-- talents, mail, merchant and the game menu. Each window gets a card behind it (a child one level under the window,
-- so its own text, buttons and item slots stay on top) and its frame art fades out (NS.hideBit, key prefix
-- "skin:<window>:"). Nothing is moved, resized or rewritten: the windows keep working exactly as the game made them.
-- Each window turns on or off on its own at once; off gives its art back and hides the card.
-- Windows that load later (the spellbook and talents can be load-on-demand addons of the game's) are dressed when
-- their addon loads. Several names are tried for each window because the client's frames differ between versions;
-- the self-check lists which were found.
local _, NS = ...
NS = NS or {}
local S = {on = false, done = {}, cards = {}, found = {}}
NS.skins = S
-- each window: its setting, the frame names to try (the first that exists wins for each name listed), and the
-- game addons that bring it in later
S.WINDOWS = {
  {key = "character", names = {"CharacterFrame"}},
  {key = "spellbook", names = {"SpellBookFrame", "PlayerSpellsFrame"}, addons = {"Blizzard_PlayerSpells", "Blizzard_SpellBook"}},
  {key = "talents", names = {"PlayerTalentFrame", "ClassTalentFrame", "TalentFrame"}, addons = {"Blizzard_TalentUI", "Blizzard_ClassTalentUI"}},
  {key = "mail", names = {"MailFrame", "OpenMailFrame"}},
  {key = "merchant", names = {"MerchantFrame"}},
  {key = "menu", names = {"GameMenuFrame"}},
  -- (1.36) the friends list: the window, and each friend's name in their class colour with a status dot
  {key = "friends", names = {"FriendsFrame"}},
}
-- the art a window draws its frame with: fields on the window (modern frames) and on its inset panels
S.ART = {"NineSlice", "Bg", "Background", "TopTileStreaks", "Border", "BorderFrame", "Header"}
S.INSETS = {"Inset", "InsetLeft", "InsetRight", "LeftInset", "RightInset"}
-- older frames draw their art as textures of their own in these layers (portrait included)
S.LAYERS = {BACKGROUND = true, BORDER = true}

-- (1.26) the character window's own pieces: the portrait, the model's backdrop and its frame, the slots' gold frames
-- and the tabs under the window. Faded like the rest; the slots get a slate square and their icons a crop.
S.CHAR_ART = {"CharacterFramePortrait", "CharacterFrameBg", "CharacterFrameTitleBg", "CharacterFrameTopTileStreaks",
  "CharacterModelFrameBackgroundTopLeft", "CharacterModelFrameBackgroundTopRight", "CharacterModelFrameBackgroundBotLeft",
  "CharacterModelFrameBackgroundBotRight", "CharacterModelFrameBackgroundOverlay", "PaperDollInnerBorderTopLeft",
  "PaperDollInnerBorderTopRight", "PaperDollInnerBorderBottomLeft", "PaperDollInnerBorderBottomRight", "PaperDollInnerBorderLeft",
  "PaperDollInnerBorderRight", "PaperDollInnerBorderTop", "PaperDollInnerBorderBottom", "PaperDollInnerBorderBottom2",
  "CharacterFrameInsetBg", "CharacterFrameInsetRightBg", "PaperDollEquipmentManagerPaneBg"}
S.SLOTS = {"Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet",
  "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo"}
S.TAB_ART = {"Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftDisabled", "MiddleDisabled", "RightDisabled",
  "LeftHighlight", "MiddleHighlight", "RightHighlight"}
function S.character(d, f)
  local K = NS.kit
  -- (1.33.2) pictures only: on Forever some of these names may be frames, and fading a frame hides all it holds
  -- (the Character tab's stats column went empty after 1.26.0)
  for _, n in ipairs(S.CHAR_ART) do S.fadeTex(d, rawget(_G, n), d.key .. n) end
  local pc = rawget(f, "PortraitContainer")
  if type(pc) == "table" then S.fade(d, pc, d.key .. "PortraitContainer") end
  for _, slot in ipairs(S.SLOTS) do
    local n = "Character" .. slot .. "Slot"
    local b = rawget(_G, n)
    if type(b) == "table" and b.CreateTexture then
      S.fadeTex(d, rawget(_G, n .. "Frame"), d.key .. n .. "Frame")
      local nt = b.GetNormalTexture and b:GetNormalTexture()
      if type(nt) == "table" then S.fade(d, nt, d.key .. n .. "Normal") end
      local icon = rawget(b, "icon") or rawget(_G, n .. "IconTexture")
      if icon and icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
      if not rawget(b, "buiBack") then
        local bg = CreateFrame("Frame", nil, b)
        bg:SetPoint("TOPLEFT", -1, 1); bg:SetPoint("BOTTOMRIGHT", 1, -1)
        bg:SetFrameLevel(math.max(0, (b:GetFrameLevel() or 1) - 1))
        K.dress(bg, K.C.deep, 1, K.C.edge, 4)
        rawset(b, "buiBack", bg)
        table.insert(d.backs, bg)
      end
    end
  end
  -- (1.30.1) the tabs: Forever puts them in a column of round icon buttons beside the window, other clients under it.
  -- Their frame art fades (named pieces and any texture that isn't the icon, the text or the hover), each gets a slate
  -- square, the chosen one a bar in the theme's colour, and they're raised over the panes that open beside the window
  -- (Reputation's detail pane covered them, so they couldn't be clicked). Their place is never changed.
  for i = 1, 6 do
    local tn = "CharacterFrameTab" .. i
    local tab = rawget(_G, tn)
    if type(tab) == "table" and tab.CreateTexture then S.charTab(d, tab, tn, i) end
  end
  -- (1.30.1) the panes inside the window (Reputation, Skills, Honor, Currency...) and the detail panes beside it
  for _, n in ipairs(S.CHAR_PANES) do
    local p = rawget(_G, n)
    if type(p) == "table" and p.CreateTexture then S.pane(d, p, n) end
  end
  for _, n in ipairs(S.CHAR_SIDE) do
    local p = rawget(_G, n)
    if type(p) == "table" and p.CreateTexture then S.sideCard(d, p, n) end
  end
  if f.HookScript and not rawget(f, "buiTabs") then
    rawset(f, "buiTabs", true)
    f:HookScript("OnShow", function() S.tabState(d) end)
  end
  local hs = rawget(_G, "hooksecurefunc")
  if hs and rawget(_G, "PanelTemplates_SetTab") and not S.tabHook then
    S.tabHook = true
    hs("PanelTemplates_SetTab", function(fr) if fr == f then S.tabState(d) end end)
  end
  S.tabState(d)
end
-- (1.30.3) the Character tab's own panes are left alone (1.26 already dresses them): fading there could take its stats
S.CHAR_PANES = {"ReputationFrame", "SkillFrame", "HonorFrame", "PVPFrame", "TokenFrame", "ReputationListScrollFrame",
  "SkillListScrollFrame", "SkillDetailScrollFrame"}
S.CHAR_SIDE = {"ReputationDetailFrame", "TokenFramePopup"}
S.ICON_KEYS = {"Icon", "icon", "TabIcon"}
-- is this texture a tab's icon? named so, or drawn in the ARTWORK layer
function S.isIcon(tab, r)
  for _, k in ipairs(S.ICON_KEYS) do if rawget(tab, k) == r then return true end end
  return r.GetDrawLayer and r:GetDrawLayer() == "ARTWORK"
end
function S.charTab(d, tab, tn, i)
  local K = NS.kit
  for _, k in ipairs(S.TAB_ART) do S.fadeTex(d, rawget(tab, k) or rawget(_G, tn .. k), d.key .. tn .. k) end
  local w, h = tab:GetWidth() or 0, tab:GetHeight() or 0
  local square = w > 0 and math.abs(w - h) <= 10
  if tab.GetRegions then
    local n = 0
    for _, r in ipairs({tab:GetRegions()}) do
      n = n + 1
      if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then
        local layer = r.GetDrawLayer and r:GetDrawLayer()
        if square and S.isIcon(tab, r) then
          if r.SetTexCoord then r:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        elseif layer ~= "HIGHLIGHT" and layer ~= "ARTWORK" or square and layer ~= "HIGHLIGHT" then
          S.fade(d, r, d.key .. tn .. "r" .. n)
        end
      end
    end
  end
  if not rawget(tab, "buiCard") then
    local c = CreateFrame("Frame", nil, tab)
    if square then c:SetPoint("TOPLEFT", 1, -1); c:SetPoint("BOTTOMRIGHT", -1, 1)
    else c:SetPoint("TOPLEFT", 4, -2); c:SetPoint("BOTTOMRIGHT", -4, 4) end
    c:SetFrameLevel(math.max(0, (tab:GetFrameLevel() or 1) - 1))
    K.dress(c, square and K.C.deep or K.C.card, 0.96, K.C.edge, square and 8 or 4)
    NS.skin.lift(c, square and 8 or 4, true)
    c.sel = c:CreateTexture(nil, "OVERLAY")
    if square then c.sel:SetPoint("TOPLEFT", 0, -4); c.sel:SetPoint("BOTTOMLEFT", 0, 4); c.sel:SetWidth(2)
    else c.sel:SetPoint("BOTTOMLEFT", 6, 0); c.sel:SetPoint("BOTTOMRIGHT", -6, 0); c.sel:SetHeight(2) end
    local lc = K.C.line
    c.sel:SetColorTexture(lc[1], lc[2], lc[3], 1)
    c.sel:Hide()
    c.square, c.index = square, i
    rawset(tab, "buiCard", c)
    table.insert(d.backs, c)
    if tab.HookScript then tab:HookScript("OnClick", function() S.tabState(d) end) end
  end
  d.tabs = d.tabs or {}
  if not d.tabSeen then d.tabSeen = {} end
  if not d.tabSeen[tab] then d.tabSeen[tab] = true; table.insert(d.tabs, tab) end
end
-- the chosen tab gets its bar, and every tab sits over the side panes so it can be clicked
function S.tabState(d)
  local f = rawget(_G, "CharacterFrame")
  if not (f and d.tabs) then return end
  local sel = rawget(f, "selectedTab")
  local top = (f.GetFrameLevel and f:GetFrameLevel() or 1)
  for _, n in ipairs(S.CHAR_SIDE) do
    local p = rawget(_G, n)
    if type(p) == "table" and p.GetFrameLevel then top = math.max(top, p:GetFrameLevel() or 0) end
  end
  for i, tab in ipairs(d.tabs) do
    local c = rawget(tab, "buiCard")
    if c then c.sel:SetShown(sel == c.index) end
    if tab.GetFrameLevel and (tab:GetFrameLevel() or 0) <= top + 1 then
      NS.LK.safe(nil, function()
        tab:SetFrameLevel(top + 3)
        if c then c:SetFrameLevel(top + 2) end
      end)
    end
  end
end
-- a pane inside the window: its frame art fades so the window's card shows through. (1.30.3) Only pictures and
-- NineSlice borders fade: a frame faded by its field name (Header, Border...) fades everything in it too.
function S.paneArt(d, obj, key)
  for _, k in ipairs(S.ART) do
    local x = rawget(obj, k)
    if type(x) == "table" and (k == "NineSlice" or (x.GetObjectType and x:GetObjectType() == "Texture")) then S.fade(d, x, key .. k) end
  end
end
function S.pane(d, p, n)
  local key = d.key .. n .. ":"
  S.paneArt(d, p, key)
  for _, ik in ipairs(S.INSETS) do
    local inset = rawget(p, ik) or rawget(_G, n .. ik)
    if type(inset) == "table" then S.paneArt(d, inset, key .. ik) end
  end
  if p.GetRegions then
    local i = 0
    for _, r in ipairs({p:GetRegions()}) do
      i = i + 1
      if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and S.LAYERS[r:GetDrawLayer() or ""] then
        S.fade(d, r, key .. "region" .. i)
      end
    end
  end
  if p.GetChildren then
    for _, ch in ipairs({p:GetChildren()}) do
      if type(ch) == "table" and not (ch.GetObjectType and ch:GetObjectType() == "StatusBar") then S.paneArt(d, ch, key .. tostring(ch) .. ":") end
    end
  end
end
-- a pane that opens beside the window (Reputation's detail): its art fades and it gets a card of its own
function S.sideCard(d, p, n)
  local K = NS.kit
  S.pane(d, p, n)
  if rawget(p, "buiCard") then return end
  local c = CreateFrame("Frame", nil, p)
  c:SetPoint("TOPLEFT", 0, 0); c:SetPoint("BOTTOMRIGHT", 0, 0)
  K.dress(c, K.C.card, 0.96, K.C.edge, 12)
  NS.skin.lift(c, 12, true)
  if NS.skin.backdrop then NS.skin.backdrop(c, 12) end
  c:SetFrameLevel(math.max(0, (p:GetFrameLevel() or 1) - 1))
  if p.HookScript then p:HookScript("OnShow", function() c:SetFrameLevel(math.max(0, (p:GetFrameLevel() or 1) - 1)) end) end
  rawset(p, "buiCard", c)
  table.insert(d.backs, c)
end
function S.fadeTex(d, obj, key)
  if type(obj) == "table" and obj.GetObjectType and obj:GetObjectType() == "Texture" then S.fade(d, obj, key)
  elseif type(obj) == "table" then S.skipped = S.skipped or {}; S.skipped[key] = true end
end
-- fade one piece of a window's art and remember it, so turning the window back on fades the same pieces
function S.fade(d, obj, key)
  if type(obj) ~= "table" or d.seen[obj] then return end
  if NS.hideBit(obj, key) then table.insert(d.bits, {obj, key}); d.seen[obj] = true end
end
function S.art(d, f, key)
  for _, k in ipairs(S.ART) do S.fade(d, rawget(f, k), key .. k) end
end
-- one window: fade its art and put the card behind it
function S.dress(w, name, f)
  if S.done[name] then return S.done[name] end
  local K = NS.kit
  local key = "skin:" .. w.key .. ":" .. name .. ":"
  local d = {window = w.key, key = key, bits = {}, seen = {}, backs = {}}
  S.art(d, f, key)
  for _, ik in ipairs(S.INSETS) do
    local inset = rawget(f, ik) or rawget(_G, name .. ik)
    if type(inset) == "table" then S.art(d, inset, key .. ik) end
  end
  if f.GetRegions then
    local i = 0
    for _, r in ipairs({f:GetRegions()}) do
      i = i + 1
      if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" and r.GetDrawLayer and S.LAYERS[r:GetDrawLayer() or ""] then
        S.fade(d, r, key .. "region" .. i)
      end
    end
  end
  local card = CreateFrame("Frame", nil, f)
  card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
  K.dress(card, K.C.card, 0.96, K.C.edge, 12)
  NS.skin.lift(card, 12, true)
  if NS.skin.backdrop then NS.skin.backdrop(card, 12) end
  card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  -- a thin line in the theme's colour under the title
  card.line = card:CreateTexture(nil, "ARTWORK")
  card.line:SetPoint("TOPLEFT", 10, -22); card.line:SetPoint("TOPRIGHT", -10, -22)
  card.line:SetHeight(1)
  local c = K.C.line
  card.line:SetColorTexture(c[1], c[2], c[3], 0.5)
  if f.HookScript then f:HookScript("OnShow", function() card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1)) end) end
  if w.key == "character" then S.character(d, f) end
  d.card, d.faded = card, #d.bits
  S.done[name] = d
  S.found[w.key] = S.found[w.key] or {}
  table.insert(S.found[w.key], name)
  return d
end
-- every window that's on and exists now (called at the start and when one of the game's addons loads)
function S.tryAll()
  for _, w in ipairs(S.WINDOWS) do
    if NS.get("skins", w.key) then
      for _, name in ipairs(w.names) do
        local f = rawget(_G, name)
        if type(f) == "table" and f.CreateTexture then S.dress(w, name, f) end
      end
    end
  end
end
-- a window turned on or off at once: its art faded again (or given back) and its card shown (or hidden)
function S.apply(wkey)
  local on = NS.get("skins", wkey)
  for _, d in pairs(S.done) do
    if d.window == wkey then
      if on then for _, b in ipairs(d.bits) do NS.hideBit(b[1], b[2]) end; d.card:Show()
      else NS.showBits(d.key); d.card:Hide() end
      for _, c in ipairs(d.backs) do c:SetShown(on and true or false) end
    end
  end
  if on then S.tryAll() end
end
function S.windowOf(key) for _, w in ipairs(S.WINDOWS) do if w.key == key then return w end end end

-- (1.36) a friend's row: the name in their class colour and a dot for their status (green online, yellow away, red
-- busy). Post-hooked after the game fills the row; the game's list, its buttons and clicks stay the game's.
S.STATUS = {online = {0.35, 0.85, 0.4}, afk = {0.95, 0.8, 0.3}, dnd = {0.95, 0.3, 0.25}}
function S.classToken(name)
  if type(name) ~= "string" then return nil end
  for _, t in ipairs({rawget(_G, "LOCALIZED_CLASS_NAMES_MALE"), rawget(_G, "LOCALIZED_CLASS_NAMES_FEMALE")}) do
    if type(t) == "table" then for token, n in pairs(t) do if n == name then return token end end end
  end
  return string.upper(name)
end
function S.friendRow(button)
  if not (S.on and NS.get("skins", "friends")) or type(button) ~= "table" then return end
  local id = rawget(button, "id")
  if rawget(button, "buttonType") ~= nil and rawget(button, "buttonType") ~= rawget(_G, "FRIENDS_BUTTON_TYPE_WOW") then return end
  local get = NS.api("FriendList", "GetFriendInfoByIndex")
  local info = get and type(id) == "number" and NS.V(get, id)
  if type(info) ~= "table" then return end
  local name = rawget(button, "name")
  local cc = rawget(_G, "RAID_CLASS_COLORS")
  local token = S.classToken(info.className)
  local c = info.connected and cc and token and cc[token]
  if c and type(name) == "table" and name.SetTextColor then name:SetTextColor(c.r, c.g, c.b) end
  -- our dot lives in a field of our own on the game's button (read with rawget: never one of the game's)
  local dot = rawget(button, "buiDot")
  if type(dot) ~= "table" then
    dot = button:CreateTexture(nil, "OVERLAY")
    dot:SetSize(6, 6)
    if type(name) == "table" then dot:SetPoint("RIGHT", name, "LEFT", -3, 0) else dot:SetPoint("LEFT", 2, 0) end
    button.buiDot = dot
  end
  local st = not info.connected and nil or (info.dnd and S.STATUS.dnd) or (info.afk and S.STATUS.afk) or S.STATUS.online
  if st then dot:SetColorTexture(st[1], st[2], st[3], 1); dot:Show() else dot:Hide() end
end
function S.hookFriends()
  if S.friendsHooked then return end
  local fn = rawget(_G, "FriendsFrame_UpdateFriendButton")
  if fn and hooksecurefunc then
    hooksecurefunc("FriendsFrame_UpdateFriendButton", function(button) S.friendRow(button) end)
    S.friendsHooked = true
  end
end

NS.module("skins", {name = "Game windows", order = 10, other = {"Skin", "Blizzard"},
  enable = function()
    S.on = true
    S.tryAll()
    S.hookFriends()
    NS.on("ADDON_LOADED", function(name)
      if not S.on then return end
      for _, w in ipairs(S.WINDOWS) do
        for _, a in ipairs(w.addons or {}) do if a == name then S.tryAll() end end
      end
    end)
  end,
  disable = function() NS.showBits("skin:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod == "skins" and S.on and S.windowOf(key) then S.apply(key) end
end)
