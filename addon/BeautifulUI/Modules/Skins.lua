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
  S.forever(d, f)
  S.tabState(d)
end

-- (1.42) WoW: Forever's own character window is a retail-style one: a left pane (slots and model) and a right pane
-- (the stats, under Character, Equipment and Titles tabs), a model scene with its race backdrop and camera buttons,
-- and a column of round tabs beside it (ModeTabs). Its art lives in those panes, not on the window, so the window's
-- card alone left the bronze frame, the brown backdrop and the gold tabs showing. Each part is dressed only if it
-- exists; pictures fade (never frames, which would take what they hold with them) and the few the game paints again
-- on every show are hidden and kept hidden while the skin is on. The self-check lists the parts found.
S.SCENE_ART = {"BackgroundOverlay", "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight"}
S.CONTROLS = {"zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton"}
S.SIDE_NAMES = {"Character", "Equipment", "Titles", "Pet"}
S.STATS_LISTS = {CharacterStatsPaneScrollBox = true, CharacterStatsPanePetScrollBox = true}
-- every picture of one frame fades (its own regions only: its children keep theirs)
function S.texOf(d, obj, key, keep)
  if type(obj) ~= "table" or not obj.GetRegions then return 0 end
  local n, i = 0, 0
  for _, r in ipairs({obj:GetRegions()}) do
    i = i + 1
    if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" and not (keep and keep[r]) then
      S.fade(d, r, key .. i); n = n + 1
    end
  end
  return n
end
-- a picture the game shows again on its own: hidden now and on each show of the window while the skin is on
function S.hideKeep(d, t)
  if type(t) ~= "table" or not t.Hide then return end
  d.hid = d.hid or {}
  if not d.hidSeen then d.hidSeen = {} end
  if not d.hidSeen[t] then d.hidSeen[t] = true; table.insert(d.hid, t) end
  t:Hide()
end
function S.rehide(d)
  if not (S.on and NS.get("skins", d.window)) then return end
  for _, t in ipairs(d.hid or {}) do t:Hide() end
  S.sideTabsPaint(d)
end
-- a small square button (camera controls, the pane's fold arrow, close): a slate square behind it; its art greyed so
-- the gold goes but the arrow stays, or, given a glyph, its art faded and the glyph drawn instead
function S.miniButton(d, b, key, glyph)
  local K = NS.kit
  if type(b) ~= "table" or not b.GetRegions or rawget(b, "buiCard") then return end
  local icon = rawget(b, "Icon") or rawget(b, "icon")
  for i, r in ipairs({b:GetRegions()}) do
    if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then
      local layer = r.GetDrawLayer and r:GetDrawLayer()
      if glyph or (icon and r ~= icon) or layer == "HIGHLIGHT" then S.fade(d, r, key .. i)
      elseif r.SetDesaturated then
        r:SetDesaturated(true)
        local t = K.C.text
        r:SetVertexColor(t[1], t[2], t[3], 1)
        d.grey = d.grey or {}
        table.insert(d.grey, r)
      end
    end
  end
  local c = CreateFrame("Frame", nil, b)
  c:SetPoint("TOPLEFT", 1, -1); c:SetPoint("BOTTOMRIGHT", -1, 1)
  c:SetFrameLevel(math.max(0, (b:GetFrameLevel() or 1) - 1))
  K.dress(c, K.C.deep, 0.9, K.C.edge, 4)
  if glyph then
    c.glyph = K.text(b, 13, K.C.text, K.BOLD)
    c.glyph:SetPoint("CENTER", 0, 1)
    c.glyph:SetText(glyph)
    table.insert(d.backs, c.glyph)
  end
  S.hover(b, c)
  rawset(b, "buiCard", c)
  table.insert(d.backs, c)
  return c
end
-- (1.44.2) hook a script only where the object has it: Forever's round tabs aren't buttons, and hooking their
-- OnClick stopped the whole Game windows part from starting. else: the script to try instead (OnMouseUp)
function S.hook(obj, ev, fn, alt)
  if type(obj) ~= "table" or not obj.HookScript then return false end
  local has = obj.HasScript and obj:HasScript(ev)
  if has == false then
    if alt then return S.hook(obj, alt, fn) end
    return false
  end
  local ok = pcall(obj.HookScript, obj, ev, fn)
  if not ok and alt then return S.hook(obj, alt, fn) end
  return ok
end
-- hovering a dressed button edges it in the theme's colour
function S.hover(b, c)
  S.hook(b, "OnEnter", function() local l = NS.kit.C.line; if c.edge then c.edge:SetVertexColor(l[1], l[2], l[3], 1) end end)
  S.hook(b, "OnLeave", function() local e = NS.kit.C.edge; if c.edge then c.edge:SetVertexColor(e[1], e[2], e[3], e[4] or 1) end end)
end
function S.forever(d, f)
  local K = NS.kit
  local parts = {}
  d.parts = parts
  -- the panes: their backdrops, the stone header and the strip under the title
  local left, right = rawget(f, "LeftPaneHost"), rawget(f, "RightPaneHost")
  local n = S.texOf(d, left, d.key .. "LeftPane:") + S.texOf(d, right, d.key .. "RightPane:")
  if type(right) == "table" then
    local stone = rawget(right, "StoneBg")
    if type(stone) == "table" then S.fade(d, stone, d.key .. "StoneBg"); n = n + 1 end
    if right.GetChildren then
      for _, ch in ipairs({right:GetChildren()}) do
        local nm = type(ch) == "table" and ch.GetName and ch:GetName()
        if type(ch) == "table" and not S.STATS_LISTS[nm or ""] then n = n + S.texOf(d, ch, d.key .. "RightPane:" .. tostring(ch) .. ":") end
      end
    end
  end
  local doll = rawget(_G, "PaperDollFrame")
  n = n + S.texOf(d, doll, d.key .. "PaperDoll:")
  if type(doll) == "table" then n = n + S.texOf(d, rawget(doll, "TopBackgroundStripHost"), d.key .. "Strip:") end
  for nm in pairs(S.STATS_LISTS) do n = n + S.texOf(d, rawget(_G, nm), d.key .. nm .. ":") end
  if n > 0 then table.insert(parts, "pane art " .. n) end
  -- the model: its race backdrop and shade (repainted by the game on every show, so hidden), and a dark well behind
  -- the slots and the model in their place
  local scene = rawget(_G, "CharacterModelScene")
  if type(scene) == "table" then
    S.texOf(d, scene, d.key .. "Scene:")
    local k = 0
    for _, a in ipairs(S.SCENE_ART) do
      local t = rawget(scene, a)
      if type(t) == "table" then S.hideKeep(d, t); k = k + 1 end
    end
    table.insert(parts, "model backdrop " .. k)
    local ctl = rawget(scene, "ControlFrame")
    local c = 0
    if type(ctl) == "table" then
      S.texOf(d, ctl, d.key .. "Controls:")
      for _, bn in ipairs(S.CONTROLS) do
        if S.miniButton(d, rawget(ctl, bn), d.key .. bn .. ":") then c = c + 1 end
      end
    end
    table.insert(parts, "camera buttons " .. c)
  end
  local wellOn = type(left) == "table" and left or nil
  if wellOn and not d.well then
    local w = CreateFrame("Frame", nil, f)
    w:SetPoint("TOPLEFT", wellOn, "TOPLEFT", 6, -6); w:SetPoint("BOTTOMRIGHT", wellOn, "BOTTOMRIGHT", -6, 6)
    w:SetFrameLevel(f:GetFrameLevel() or 1)
    K.dress(w, K.C.deep, 0.55, K.C.edge, 8)
    d.well = w
    table.insert(d.backs, w)
    table.insert(parts, "model well")
  end
  if type(doll) == "table" and doll.HookScript and not rawget(doll, "buiShow") then
    rawset(doll, "buiShow", true)
    doll:HookScript("OnShow", function() S.rehide(d); if d.well and S.on and NS.get("skins", d.window) then d.well:Show() end end)
    doll:HookScript("OnHide", function() if d.well then d.well:Hide() end end)
  end
  -- the slots' bronze frames: a frame of their own (BorderFrame), or the ammo slot's small ring on the slot
  local sf = 0
  for _, slot in ipairs(S.SLOTS) do
    local nm = "Character" .. slot .. "Slot"
    local b = rawget(_G, nm)
    if type(b) == "table" and b.GetRegions then
      local bf = rawget(b, "BorderFrame")
      if type(bf) == "table" then sf = sf + 1; S.texOf(d, bf, d.key .. nm .. "Border:") end
      for i, r in ipairs({b:GetRegions()}) do
        if type(r) == "table" and r.GetAtlas and r:GetAtlas() == "UI-Character-Info-GearSlotSmall" then S.fade(d, r, d.key .. nm .. "Ring" .. i) end
      end
      -- the button's own art: the game rewrites its colour (and so its alpha) on every update, so it's hidden
      local nt = rawget(_G, nm .. "NormalTexture") or (b.GetNormalTexture and b:GetNormalTexture())
      if type(nt) == "table" then S.hideKeep(d, nt) end
    end
  end
  table.insert(parts, "slot frames " .. sf)
  -- the round tabs beside the window: square slate tiles with the theme's bar on the chosen one
  local mt = rawget(f, "ModeTabs")
  local tabs = type(mt) == "table" and rawget(mt, "Tabs")
  if type(tabs) == "table" then
    for i, tab in ipairs(tabs) do
      if type(tab) == "table" and tab.CreateTexture then
        local tn = "ModeTab" .. i
        for _, k in ipairs({"Background", "TabGlow", "SelectedTexture", "HighlightTexture"}) do S.fade(d, rawget(tab, k), d.key .. tn .. k) end
        local icon, mask = rawget(tab, "Icon"), rawget(tab, "Mask")
        if type(icon) == "table" and type(mask) == "table" and icon.RemoveMaskTexture and not rawget(tab, "buiMask") then
          icon:RemoveMaskTexture(mask)
          rawset(tab, "buiMask", true)
        end
        S.charTab(d, tab, tn, i)
        local c = rawget(tab, "buiCard")
        if c then c.selTex = rawget(tab, "SelectedTexture"); S.hover(tab, c) end
      end
    end
    d.modeTabs = tabs
    table.insert(parts, "bottom tabs " .. #tabs)
    S.hook(f, "OnSizeChanged", function() S.bottomTabs(d, f) end)
    for _, m in ipairs({"UpdateTabLayout", "UpdateTabs", "SetTab"}) do
      if type(rawget(f, m) or f[m]) == "function" and hooksecurefunc and not (S.modeHooks or {})[m] then
        S.modeHooks = S.modeHooks or {}
        S.modeHooks[m] = true
        pcall(hooksecurefunc, f, m, function() S.tabState(d) end)
      end
    end
  end
  S.sideTabs(d)
  -- the close button and the right pane's fold arrow
  if S.miniButton(d, rawget(f, "CloseButton"), d.key .. "Close:", "x") then table.insert(parts, "close") end
  if S.miniButton(d, rawget(f, "RightPaneToggleButton"), d.key .. "Fold:") then table.insert(parts, "fold arrow") end
end
-- (1.42) Character, Equipment and Titles over the stats: words with the theme's line under the chosen one, like the
-- tabs on Leon's Academy's panel, in place of the gold-framed icons
function S.sideTabs(d)
  local K = NS.kit
  local host = rawget(_G, "PaperDollSidebarTabs")
  d.side = d.side or {}
  local found = 0
  for i, name in ipairs(S.SIDE_NAMES) do
    local tab = rawget(_G, "PaperDollSidebarTab" .. i)
    if type(tab) == "table" and tab.CreateTexture then
      found = found + 1
      if not rawget(tab, "buiLabel") then
        S.texOf(d, tab, d.key .. "SideTab" .. i .. ":")
        local label = K.text(tab, 12, K.C.text, K.BOLD)
        label:SetPoint("CENTER", 0, 1)
        label:SetText(NS.L[name])
        local ul = tab:CreateTexture(nil, "OVERLAY")
        ul:SetHeight(2)
        ul:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3); ul:SetPoint("TOPRIGHT", label, "BOTTOMRIGHT", 0, -3)
        local l = K.C.line
        ul:SetColorTexture(l[1], l[2], l[3], 1)
        rawset(tab, "buiLabel", label)
        tab.buiLine = ul
        table.insert(d.side, tab)
        table.insert(d.backs, label); table.insert(d.backs, ul)
        S.hook(tab, "OnEnter", function() S.sideTabsPaint(d) end)
        S.hook(tab, "OnLeave", function() S.sideTabsPaint(d) end)
        S.hook(tab, "OnClick", function() S.sideTabsPaint(d) end, "OnMouseUp")
      end
    end
  end
  if found == 0 then return end
  table.insert(d.parts, "stats tabs " .. found)
  local hs = rawget(_G, "hooksecurefunc")
  if hs and not S.sideHooked then
    S.sideHooked = true
    if rawget(_G, "PaperDollFrame_UpdateSidebarTabLayout") then hs("PaperDollFrame_UpdateSidebarTabLayout", function() S.sideTabsLayout(d) end) end
    if rawget(_G, "PaperDollFrame_UpdateSidebarTabs") then hs("PaperDollFrame_UpdateSidebarTabs", function() S.sideTabsPaint(d) end) end
    if type(host) == "table" and host.HookScript then host:HookScript("OnShow", function() S.sideTabsLayout(d) end) end
  end
  S.sideTabsLayout(d)
  S.sideTabsPaint(d)
end
-- is this stats tab the chosen one? a check button says so; else the game's cover (Hider) is off it
function S.sideSelected(tab)
  local ok, c = pcall(function() return tab.GetChecked and tab:GetChecked() end)
  if ok and type(c) == "boolean" then return c end
  local h = rawget(tab, "Hider")
  return type(h) == "table" and h.IsShown and not h:IsShown() or false
end
function S.sideTabsPaint(d)
  if not (d.side and S.on and NS.get("skins", d.window)) then return end
  local t = NS.kit.C.text
  for _, tab in ipairs(d.side) do
    local label = rawget(tab, "buiLabel")
    local enabled = not (tab.IsEnabled and tab:IsEnabled() == false)
    local sel = enabled and S.sideSelected(tab)
    local over = tab.IsMouseOver and tab:IsMouseOver()
    if label then label:SetTextColor(t[1], t[2], t[3], not enabled and 0.3 or (sel or over) and 1 or 0.55) end
    if tab.buiLine then tab.buiLine:SetShown(sel and true or false) end
  end
end
-- the words need more room than the icons: each tab as wide as its word, the row centred where the game had it
function S.sideTabsLayout(d)
  local host = rawget(_G, "PaperDollSidebarTabs")
  if not (d.side and type(host) == "table" and S.on and NS.get("skins", d.window)) then return end
  NS.LK.safe(nil, function()
    local row, total = {}, 0
    for _, tab in ipairs(d.side) do
      if tab.IsShown and tab:IsShown() ~= false and not (tab.IsProtected and tab:IsProtected()) then
        local label = rawget(tab, "buiLabel")
        local w = (label and label.GetStringWidth and label:GetStringWidth() or 0)
        w = math.max(40, (type(w) == "number" and w or 0) + 20)
        table.insert(row, {tab, w}); total = total + w
      end
    end
    local x = -total / 2
    for _, e in ipairs(row) do
      e[1]:SetWidth(e[2])
      e[1]:ClearAllPoints()
      e[1]:SetPoint("TOPLEFT", host, "TOP", x, -2)
      x = x + e[2]
    end
  end)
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
    if square and not tn:match("^ModeTab") then c.sel:SetPoint("TOPLEFT", 0, -4); c.sel:SetPoint("BOTTOMLEFT", 0, 4); c.sel:SetWidth(2)
    else c.sel:SetPoint("BOTTOMLEFT", 6, 0); c.sel:SetPoint("BOTTOMRIGHT", -6, 0); c.sel:SetHeight(2) end
    local lc = K.C.line
    c.sel:SetColorTexture(lc[1], lc[2], lc[3], 1)
    c.sel:Hide()
    c.square, c.index = square, i
    rawset(tab, "buiCard", c)
    table.insert(d.backs, c)
    S.hook(tab, "OnClick", function() S.tabState(d) end, "OnMouseUp")
  end
  d.tabs = d.tabs or {}
  if not d.tabSeen then d.tabSeen = {} end
  if not d.tabSeen[tab] then d.tabSeen[tab] = true; table.insert(d.tabs, tab) end
end
-- the chosen tab gets its bar, and every tab sits over the side panes so it can be clicked
-- Keep the native mode controls and their scripts. Leave the lower right
-- corner free for the Academy launcher, including with the stats pane closed.
function S.bottomTabs(d, f)
  if not (d and d.modeTabs and f) then return end
  NS.LK.safe("character bottom tabs", function()
    if not NS.get("skins", "character") or not S.on then
      for tab, old in pairs(d.modeHome or {}) do
        tab:ClearAllPoints()
        tab:SetScale(old.scale)
        for _, point in ipairs(old.points) do tab:SetPoint(unpack(point, 1, 5)) end
      end
      d.modeHome = nil
      return
    end
    local tabs = d.modeTabs
    local count = 0
    for _, tab in ipairs(tabs) do if tab:IsShown() ~= false then count = count + 1 end end
    if count == 0 then return end
    local width = f:GetWidth() or 380
    local size = math.min(32, math.max(20, math.floor((width - 150) / count) - 3))
    d.modeHome = d.modeHome or {}
    local x = 6
    for _, tab in ipairs(tabs) do
      if tab:IsShown() ~= false then
        if not d.modeHome[tab] then
          local old = {points = {}, scale = tab:GetScale()}
          for i = 1, (tab:GetNumPoints() or 1) do old.points[i] = {tab:GetPoint(i)} end
          d.modeHome[tab] = old
        end
        local scale = size / math.max(1, tab:GetWidth() or 40, tab:GetHeight() or 40)
        tab:ClearAllPoints()
        tab:SetScale(scale)
        tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", x / scale, -2 / scale)
        x = x + size + 3
      end
    end
  end)
end
function S.tabState(d)
  local f = rawget(_G, "CharacterFrame")
  if not (f and d.tabs) then return end
  S.bottomTabs(d, f)
  local sel = rawget(f, "selectedTab")
  local top = (f.GetFrameLevel and f:GetFrameLevel() or 1)
  for _, n in ipairs(S.CHAR_SIDE) do
    local p = rawget(_G, n)
    if type(p) == "table" and p.GetFrameLevel then top = math.max(top, p:GetFrameLevel() or 0) end
  end
  for i, tab in ipairs(d.tabs) do
    local c = rawget(tab, "buiCard")
    if c then
      local st = c.selTex
      if type(st) == "table" and st.IsShown then c.sel:SetShown(st:IsShown() and true or false) else c.sel:SetShown(sel == c.index) end
    end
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
      -- (1.42) what the game shows again by itself, and the greyed buttons
      for _, t in ipairs(d.hid or {}) do if on then t:Hide() else t:Show() end end
      for _, t in ipairs(d.grey or {}) do
        if t.SetDesaturated then t:SetDesaturated(on) end
        local c = NS.kit.C.text
        if on then t:SetVertexColor(c[1], c[2], c[3], 1) else t:SetVertexColor(1, 1, 1, 1) end
      end
      if d.modeTabs then S.bottomTabs(d, CharacterFrame) end
      if on then S.sideTabsLayout(d); S.sideTabsPaint(d)
      elseif d.side and rawget(_G, "PaperDollFrame_UpdateSidebarTabLayout") then pcall(PaperDollFrame_UpdateSidebarTabLayout) end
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
  disable = function() S.on = false; S.bottomTabs(S.done.CharacterFrame, CharacterFrame); NS.showBits("skin:") end,
})
NS.on("BUI_SET", function(mod, key)
  if mod == "skins" and S.on and S.windowOf(key) then S.apply(key) end
end)
