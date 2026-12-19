-- Leon's Beautiful UI: action bars (1.2). Your bars in Beautiful UI's places and look, built from the game's own action
-- buttons: each button is moved into one of our bars (never copied), so what's on it, its keybind, its cooldown, the
-- main bar's paging (stances, forms, stealth) and every click stay the game's own. We only place the buttons, size them
-- and dress them in the Soft Slate look: a slate square behind each, the picture cropped, the keybind text shortened.
-- Bars: the main bar and up to two more stacked at the bottom (Bottom bars), the two right-hand bars standing up at the
-- right edge (Side bars), the game's bars 6, 7 and 8 stacked above the bottom bars (Extra bars: those the game showed),
-- and the stance and pet bars above them. Each bar moves on its own in move-frames mode; until you move one, its place
-- follows the layout, the button size and how many bars stack (NS.posFor). Every game action bar is taken over: one the
-- game shows or moves back again is put back under the hidden frame, and a button it takes back goes back into ours.
-- Everything that moves, sizes, shows or hides a button waits for the end of combat (LeonKit's combat queue); Show
-- fades the bars (NS.fader), which works in combat.
local _, NS = ...
NS = NS or {}
local L = NS.L
local AB = {bars = {}, byId = {}, mine = {}, taken = {}, gameShown = {}, on = false, hooked = false}
NS.bars = AB
AB.SIZE = {S = 30, M = 36, L = 42}
AB.GAP = 4
AB.SMALL = 0.8 -- the stance and pet buttons, against the others
-- {id, label, the game's button names (prefix .. 1 to n), the game's frames that held them}
AB.DEF = {
  {id = "bar1", label = "Main bar", prefix = "ActionButton", n = 12, game = {"MainActionBar", "MainMenuBar"}},
  {id = "bar2", label = "Bottom left bar", prefix = "MultiBarBottomLeftButton", n = 12, game = {"MultiBarBottomLeft"}},
  {id = "bar3", label = "Bottom right bar", prefix = "MultiBarBottomRightButton", n = 12, game = {"MultiBarBottomRight"}},
  {id = "bar4", label = "Right bar", prefix = "MultiBarRightButton", n = 12, game = {"MultiBarRight"}, side = true},
  {id = "bar5", label = "Second right bar", prefix = "MultiBarLeftButton", n = 12, game = {"MultiBarLeft"}, side = true},
  {id = "bar6", label = "Extra bar 1", prefix = "MultiBar5Button", n = 12, game = {"MultiBar5"}, extra = true},
  {id = "bar7", label = "Extra bar 2", prefix = "MultiBar6Button", n = 12, game = {"MultiBar6"}, extra = true},
  {id = "bar8", label = "Extra bar 3", prefix = "MultiBar7Button", n = 12, game = {"MultiBar7"}, extra = true},
  {id = "stancebar", label = "Stance bar", prefix = "StanceButton", n = 10, game = {"StanceBar", "StanceBarFrame"}, small = true},
  {id = "petbar", label = "Pet bar", prefix = "PetActionButton", n = 10, game = {"PetActionBar", "PetActionBarFrame"}, small = true,
    driver = "[pet] show; hide"},
}
-- On a client whose micro menu and bags sit in frames of their own, the whole old main bar is hidden. On one where they
-- sit on the main bar, only its art is (by name, whichever exist), and its page arrows are moved away.
AB.MODERN = {"MicroMenuContainer", "MicroMenu", "BagsBar"}
AB.ART = {"MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3", "MainMenuBarLeftEndCap",
  "MainMenuBarRightEndCap", "MainMenuBarPageNumber", "MainMenuBarArtFrameBackground", "MainMenuMaxLevelBar0",
  "MainMenuMaxLevelBar1", "MainMenuMaxLevelBar2", "MainMenuMaxLevelBar3", "SlidingActionBarTexture0", "SlidingActionBarTexture1"}
AB.PAGERS = {"ActionBarUpButton", "ActionBarDownButton"}
-- keybind words shortened, longest first where one contains another
AB.SHORT = {{"SHIFT%-", "S"}, {"CTRL%-", "C"}, {"ALT%-", "A"}, {"META%-", "M"}, {"Middle Mouse", "M3"},
  {"Mouse Wheel Up", "WU"}, {"Mouse Wheel Down", "WD"}, {"MOUSEWHEELUP", "WU"}, {"MOUSEWHEELDOWN", "WD"},
  {"Mouse Button ", "M"}, {"BUTTON", "M"}, {"Num Pad ", "N"}, {"NUMPAD", "N"}, {"Spacebar", "Spc"}, {"SPACE", "Spc"},
  {"Page Up", "PU"}, {"Page Down", "PD"}, {"Insert", "Ins"}, {"Delete", "Del"}, {"Backspace", "BS"}, {"Capslock", "Cap"}}
for _, d in ipairs(AB.DEF) do AB.byId[d.id] = d end

function AB.modern()
  for _, n in ipairs(AB.MODERN) do if rawget(_G, n) then return true end end
  return false
end
-- is this bar wanted by the settings
function AB.rows() return math.max(1, math.min(3, tonumber(NS.get("actionbars", "rows")) or 2)) end
function AB.wanted(d)
  if d.id == "bar1" then return true end
  if d.id == "bar2" then return AB.rows() >= 2 end
  if d.id == "bar3" then return AB.rows() >= 3 end
  if d.side then return NS.get("actionbars", "side") and true or false end
  if d.extra then return (NS.get("actionbars", "extra") and AB.gameShown[d.id] and #(d.buttons or {}) > 0) and true or false end
  return NS.get("actionbars", "petStance") and true or false
end
function AB.size(d)
  local s = AB.SIZE[NS.get("actionbars", "size")] or AB.SIZE.M
  if d and d.small then s = math.floor(s * AB.SMALL + 0.5) end
  return s
end
-- the game's buttons of a bar that this client has
function AB.buttonsOf(d)
  local out = {}
  for i = 1, d.n do
    local b = rawget(_G, d.prefix .. i)
    if type(b) == "table" and b.SetParent then table.insert(out, b) end
  end
  return out
end

-- ---------------------------------------------------------------- places (until you move a bar)
-- Positions are in the screen's units, so the stack grows with Quick > Scale. The bottom bars start a little higher
-- where the game's micro menu and bags still sit along the bottom.
function AB.base() return AB.modern() and 18 or 48 end
local function scaled(v) return v * (NS.get("quick", "scale") or 1) end
-- the extra bars that show, in order: they stack above the bottom bars
function AB.extras()
  local out = {}
  for _, d in ipairs(AB.DEF) do if d.extra and AB.wanted(d) then table.insert(out, d.id) end end
  return out
end
function AB.stacked() return AB.rows() + #AB.extras() end
-- the top of the bottom bars (and the extra bars above them), in screen units from the bottom of the screen
function AB.top()
  local s = AB.size()
  return AB.base() + scaled(AB.stacked() * (s + AB.GAP) - AB.GAP)
end
function AB.width(d)
  local s = AB.size(d)
  return d.n * (s + AB.GAP) - AB.GAP
end
NS.posFor.bar1 = function() return {"BOTTOM", "BOTTOM", 0, AB.base()} end
NS.posFor.bar2 = function() return {"BOTTOM", "BOTTOM", 0, AB.base() + scaled(AB.size() + AB.GAP)} end
NS.posFor.bar3 = function() return {"BOTTOM", "BOTTOM", 0, AB.base() + scaled(2 * (AB.size() + AB.GAP))} end
NS.posFor.bar4 = function() return {"RIGHT", "RIGHT", -8, 0} end
NS.posFor.bar5 = function() return {"RIGHT", "RIGHT", -8 - scaled(AB.size() + AB.GAP), 0} end
for _, id in ipairs({"bar6", "bar7", "bar8"}) do
  NS.posFor[id] = function()
    local row = AB.rows()
    for i, e in ipairs(AB.extras()) do if e == id then row = AB.rows() + i - 1 end end
    return {"BOTTOM", "BOTTOM", 0, AB.base() + scaled(row * (AB.size() + AB.GAP))}
  end
end
NS.posFor.stancebar = function() return {"BOTTOMLEFT", "BOTTOM", -scaled(AB.width(AB.byId.bar1)) / 2, AB.top() + 6} end
NS.posFor.petbar = function() return {"BOTTOMRIGHT", "BOTTOM", scaled(AB.width(AB.byId.bar1)) / 2, AB.top() + 6} end
-- the quest tracker, the bags and the tooltip spot keep clear of the side bars while they're on: the layout's place,
-- moved left by the side bars' width
function AB.besideSide(p)
  if not (AB.on and p and NS.get("actionbars", "side")) then return nil end
  return {p[1], p[2], (p[3] or 0) - scaled(2 * (AB.size() + AB.GAP)), p[4]}
end
NS.posFor.quests = function(_, p) return AB.besideSide(p) end
NS.posFor.bags = function(_, p) return AB.besideSide(p) end
NS.posFor.tooltip = function(_, p) return AB.besideSide(p) end
-- your cast bar sits above the bars while they're on (the layout's own place otherwise)
NS.posFor.castbar = function()
  if not AB.on then return nil end
  local up = AB.top() + 8
  if NS.get("actionbars", "petStance") then up = up + scaled(AB.size(AB.byId.petbar)) + 8 end
  return {"BOTTOM", "BOTTOM", 0, up + 10}
end

-- ---------------------------------------------------------------- one button: moved into our bar and dressed
function AB.part(b, key)
  local n = b.GetName and b:GetName() or ""
  local v = rawget(b, key)
  if v == nil then v = rawget(_G, n .. key) end
  return v
end
function AB.dress(b, d)
  local K = NS.kit
  local C = K.C
  local n = b:GetName() or tostring(b)
  local icon = rawget(b, "icon") or AB.part(b, "Icon")
  if icon then
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 2, -2); icon:SetPoint("BOTTOMRIGHT", -2, 2)
    -- (1.18) a fine dark line round the icon, so it sits in its slate frame
    if not rawget(b, "buiInner") then
      local o = CreateFrame("Frame", nil, b); o:SetPoint("TOPLEFT", icon, "TOPLEFT"); o:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT")
      NS.skin.lines(o, "OVERLAY", {0, 0, 0}, 0.6)
      rawset(b, "buiInner", o)
    end
  end
  -- the game's square art goes (faded, so it comes back exactly); the pressed, lit and checked looks stay
  local art = {AB.part(b, "NormalTexture"), rawget(b, "SlotArt"), rawget(b, "SlotBackground"), AB.part(b, "FloatingBG"),
    AB.part(b, "NormalTexture2")}
  local nt = b.GetNormalTexture and b:GetNormalTexture()
  if type(nt) == "table" then table.insert(art, nt) end
  for i = 1, 6 do if type(art[i]) == "table" then NS.hideBit(art[i], "ab:" .. n .. ":" .. i) end end
  if not rawget(b, "buiBack") then
    local bg = CreateFrame("Frame", nil, b)
    bg:SetAllPoints()
    bg:SetFrameLevel(math.max(0, (b:GetFrameLevel() or 1) - 1))
    K.dress(bg, C.card, 0.92, C.edge, 4)
    NS.skin.lift(bg, 4, true)
    rawset(b, "buiBack", bg)
  end
  local font = NS.font()
  local hk, ct, nm = AB.part(b, "HotKey"), AB.part(b, "Count"), AB.part(b, "Name")
  -- (1.18) the keybind smaller and muted, so the icon leads; the count stays white
  if hk then hk:SetFont(font, 9, "OUTLINE"); hk:ClearAllPoints(); hk:SetPoint("TOPRIGHT", -3, -3); hk:SetJustifyH("RIGHT")
    if hk.SetTextColor then hk:SetTextColor(0.80, 0.84, 0.88) end end
  if ct then ct:SetFont(font, 11, "OUTLINE"); ct:ClearAllPoints(); ct:SetPoint("BOTTOMRIGHT", -2, 2) end
  if nm then nm:SetFont(font, 9, "OUTLINE"); nm:ClearAllPoints(); nm:SetPoint("BOTTOMLEFT", 2, 2); nm:SetPoint("BOTTOMRIGHT", -2, 2) end
  AB.mine[b] = d
  AB.hotkey(b)
  AB.macro(b)
  if not AB.tinting then AB.tinting = true; NS.LK.tick("bui ab tint", 0.2, AB.tintAll) end
end
-- (1.21) the icon tinted red while the target is out of range, blue without the mana, grey when it can't be used
AB.TINT = {range = {0.95, 0.32, 0.32}, mana = {0.42, 0.52, 1}, no = {0.45, 0.45, 0.45}, ok = {1, 1, 1}}
function AB.tintOf(a)
  if type(a) ~= "number" or not (HasAction and NS.V(HasAction, a)) then return nil end
  if IsActionInRange and NS.V(IsActionInRange, a) == false then return "range" end
  if not IsUsableAction then return "ok" end
  local usable, noMana = NS.V(IsUsableAction, a)
  if noMana then return "mana" elseif usable == false then return "no" end
  return "ok"
end
function AB.tintAll()
  for b in pairs(AB.mine) do
    local icon = rawget(b, "icon") or AB.part(b, "Icon")
    local a = rawget(b, "action")
    if type(a) ~= "number" and b.GetAttribute then a = tonumber(NS.V(b.GetAttribute, b, "action")) end
    local k = icon and AB.tintOf(a)
    if k then local c = AB.TINT[k]; icon:SetVertexColor(c[1], c[2], c[3]) end
  end
end
-- the keybind text, shortened (the game writes it; we shorten what it wrote)
function AB.short(t)
  for _, r in ipairs(AB.SHORT) do t = t:gsub(r[1], r[2]) end
  return t
end
function AB.hotkey(b)
  local hk = AB.part(b, "HotKey")
  if not hk then return end
  if not NS.get("actionbars", "keybinds") then hk:SetAlpha(0); return end
  hk:SetAlpha(1)
  local t = hk.GetText and hk:GetText()
  if type(t) ~= "string" or t == "" or NS.issecret(t) or t == rawget(_G, "RANGE_INDICATOR") then return end
  local s = AB.short(t)
  if s ~= t then hk:SetText(s) end
end
function AB.macro(b)
  local nm = AB.part(b, "Name")
  if nm then nm:SetAlpha(NS.get("actionbars", "macros") and 1 or 0) end
end
-- after the game rewrites a button's keybind, shorten it again: the button's own method on a modern client, the
-- game's global functions on an older one (hooked once)
function AB.hookHotkeys(b)
  if type(rawget(b, "UpdateHotkeys")) == "function" then
    hooksecurefunc(b, "UpdateHotkeys", function(self) AB.hotkey(self) end)
    AB.hookedBy = "button"
    return
  end
  if AB.hooked then return end
  AB.hooked = true
  for _, g in ipairs({"ActionButton_UpdateHotkeys", "PetActionButton_SetHotkeys"}) do
    if type(rawget(_G, g)) == "function" then
      hooksecurefunc(g, function(self) if AB.mine[self] then AB.hotkey(self) end end)
      AB.hookedBy = "global"
    end
  end
end
-- take a button from the game's bar into ours, remembering where it was (given back when the module is off)
function AB.take(b, holder)
  if not AB.taken[b] then
    local pts = {}
    for i = 1, (b.GetNumPoints and b:GetNumPoints() or 0) do table.insert(pts, {b:GetPoint(i)}) end
    AB.taken[b] = {parent = b:GetParent(), points = pts}
  end
  if b:GetParent() ~= holder then b:SetParent(holder) end
  -- the game may take a button back (its own bar code, after a layout change): it goes back into ours
  if not rawget(b, "buiTakeHook") and type(b.SetParent) == "function" then
    rawset(b, "buiTakeHook", true)
    hooksecurefunc(b, "SetParent", function(self, p)
      local d = AB.on and AB.mine[self]
      if d and d.holder and p ~= d.holder then
        AB.movedBack = (AB.movedBack or 0) + 1
        AB.layout(d)
      end
    end)
    -- or anchors it to its own bar again (it may skip the layout function we hook): back into place in ours
    hooksecurefunc(b, "SetPoint", function(self, _, rel)
      local d = not AB.placing and AB.on and AB.mine[self]
      if d and d.holder and rel ~= d.holder then
        AB.movedBack = (AB.movedBack or 0) + 1
        AB.layout(d)
      end
    end)
  end
end

-- ---------------------------------------------------------------- one bar
function AB.build(d)
  local h = CreateFrame("Frame", "BeautifulUI_" .. d.id, UIParent, "SecureHandlerStateTemplate")
  h:SetFrameStrata("LOW")
  h:SetSize(1, 1)
  d.holder, d.buttons = h, AB.buttonsOf(d)
  AB.bars[d.id] = d
  NS.scaleFrame(h)
  NS.mover.add(h, d.id, L[d.label], "actionbars", {shown = function() return AB.wanted(d) end})
  NS.fader.add(h, function()
    if d.side and NS.get("actionbars", "sideHover") then return "hover" end
    return NS.get("actionbars", "show")
  end)
  return h
end
-- every button's place in its bar and the bar's size (waits for the end of combat)
function AB.layout(d)
  if not d.holder then return end
  NS.LK.safe("ab layout " .. d.id, function()
    local s = AB.size(d)
    local up = d.side
    AB.placing = true
    for i, b in ipairs(d.buttons) do
      AB.take(b, d.holder)
      b:SetSize(s, s)
      b:ClearAllPoints()
      if up then b:SetPoint("TOPLEFT", d.holder, "TOPLEFT", 0, -(i - 1) * (s + AB.GAP))
      else b:SetPoint("TOPLEFT", d.holder, "TOPLEFT", (i - 1) * (s + AB.GAP), 0) end
    end
    AB.placing = false
    local len = math.max(1, d.n * (s + AB.GAP) - AB.GAP)
    if up then d.holder:SetSize(s, len) else d.holder:SetSize(len, s) end
    if NS.mover and NS.mover.on then NS.mover.syncBoxes() end
  end)
end
-- shown when wanted; the pet bar only while you have a pet (the game's own condition, in combat too)
function AB.setShown(d)
  if not d.holder then return end
  local want = AB.wanted(d)
  NS.LK.safe("ab shown " .. d.id, function()
    if d.driver then
      if want then
        if RegisterStateDriver then RegisterStateDriver(d.holder, "visibility", d.driver) end
        d.shownBy = d.driver
      else
        if UnregisterStateDriver then UnregisterStateDriver(d.holder, "visibility") end
        d.holder:Hide()
        d.shownBy = false
      end
    else d.holder:SetShown(want) end
  end)
end
function AB.layoutAll()
  for _, d in ipairs(AB.DEF) do AB.layout(d); AB.setShown(d) end
  if NS.mover then NS.mover.placeAll() end
end
function AB.restyleAll(what)
  for b in pairs(AB.mine) do if what == "macro" then AB.macro(b) else AB.hotkey(b) end end
end

-- ---------------------------------------------------------------- the game's bars: emptied, then hidden
-- a game bar the game moves out from under the hidden frame again goes straight back (out of combat)
function AB.keepHidden(g, f)
  if rawget(f, "buiKeepHook") or type(f.SetParent) ~= "function" then return end
  rawset(f, "buiKeepHook", true)
  hooksecurefunc(f, "SetParent", function(self, p)
    if AB.on and NS.taken[g] and p ~= NS.hidden then
      AB.reHidden = (AB.reHidden or 0) + 1
      NS.LK.safe("ab rehide " .. g, function() self:SetParent(NS.hidden) end)
    end
  end)
end
-- the game's action bars still on screen (for the self-check): any we know by name, and any other MultiBar<n> frame
function AB.stillShown()
  local out, known = {}, {}
  for _, d in ipairs(AB.DEF) do
    for _, g in ipairs(d.game) do
      known[g] = true
      local f = rawget(_G, g)
      local inGame = not (d.id == "bar1" and not AB.modern())
      if inGame and type(f) == "table" and f.IsVisible and f:IsVisible() then table.insert(out, g) end
    end
  end
  for i = 1, 12 do
    local g = "MultiBar" .. i
    local f = rawget(_G, g)
    if not known[g] and type(f) == "table" and f.IsVisible and f:IsVisible() then table.insert(out, g .. " (not taken over)") end
  end
  for b, d in pairs(AB.mine) do
    if b.IsVisible and b:IsVisible() and b:GetParent() ~= d.holder then table.insert(out, (b:GetName() or "a button") .. " (outside our bar)") end
  end
  return out
end
function AB.hideGame()
  AB.hidden = {}
  for _, d in ipairs(AB.DEF) do
    if d.id == "bar1" and not AB.modern() then
      -- the micro menu and bags still live on the old main bar: only its art goes
      for _, a in ipairs(AB.ART) do if NS.hideBit(rawget(_G, a), "abart:" .. a) then table.insert(AB.hidden, a) end end
      for _, p in ipairs(AB.PAGERS) do if NS.hideGame(p) then table.insert(AB.hidden, p) end end
    else
      for _, g in ipairs(d.game) do
        local gf = rawget(_G, g)
        if d.extra and type(gf) == "table" and gf.IsShown then AB.gameShown[d.id] = gf:IsShown() and true or false end
        if NS.hideGame(g) then table.insert(AB.hidden, g); AB.keepHidden(g, gf) end
        -- a modern client may lay its bars' buttons out again (after its own layout changes): put ours back
        local f = rawget(_G, g)
        if type(f) == "table" and type(f.UpdateGridLayout) == "function" and not rawget(f, "buiHooked") then
          rawset(f, "buiHooked", true)
          hooksecurefunc(f, "UpdateGridLayout", function() if AB.on then AB.layout(d) end end)
        end
      end
    end
  end
end

-- ---------------------------------------------------------------- (1.24) the menu and bag bars
-- The game's micro menu and bag buttons, each moved into a slate card of ours that move-frames mode places. The
-- buttons stay the game's (their clicks, alerts and tooltips); the bag buttons are dressed like our action buttons.
-- The game may put a bar back where its own layout says: a hook moves it into our card again (out of combat).
AB.MENUS = {{id = "micro", label = "Game menu", game = {"MicroMenuContainer", "MicroMenu"}},
  {id = "bagbar", label = "Bag buttons", game = {"BagsBar"}}}
AB.BAG_BUTTONS = {"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
  "CharacterReagentBag0Slot"}
AB.menus = {}
NS.posFor.micro = function() return {"BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8} end
NS.posFor.bagbar = function()
  local m = AB.menus.micro
  local h = m and m.holder and m.holder:GetHeight() or 40
  return {"BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8 + scaled(h) + 6}
end
function AB.menuFit(m)
  local w, h = m.game:GetWidth() or 0, m.game:GetHeight() or 0
  if w < 10 or h < 10 then w, h = 200, 36 end
  m.holder:SetSize(w + 12, h + 12)
end
function AB.menuSeat(m)
  NS.LK.safe("ab menu " .. m.id, function()
    m.seating = true
    if m.game:GetParent() ~= m.holder then m.game:SetParent(m.holder) end
    m.game:ClearAllPoints()
    m.game:SetPoint("CENTER", m.holder, "CENTER", 0, 0)
    m.seating = false
  end)
end
-- a bag button dressed like our action buttons: the icon cropped in a slate frame, the game's gold frame faded
function AB.dressBag(b, name)
  local icon = rawget(b, "icon") or rawget(_G, name .. "IconTexture")
  if icon and icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  local nt = b.GetNormalTexture and b:GetNormalTexture()
  if type(nt) == "table" then NS.hideBit(nt, "abbag:" .. name .. ":n") end
  for _, k in ipairs({"IconBorder", "SlotHighlightTexture", "CircleMask"}) do
    local t = rawget(b, k)
    if type(t) == "table" and k ~= "SlotHighlightTexture" then NS.hideBit(t, "abbag:" .. name .. ":" .. k) end
  end
  if not rawget(b, "buiBack") then
    local bg = CreateFrame("Frame", nil, b)
    bg:SetAllPoints()
    bg:SetFrameLevel(math.max(0, (b:GetFrameLevel() or 1) - 1))
    NS.kit.dress(bg, NS.kit.C.card, 0.92, NS.kit.C.edge, 4)
    rawset(b, "buiBack", bg)
  end
end
function AB.buildMenus()
  if not NS.get("actionbars", "menus") then return end
  local K = NS.kit
  for _, def in ipairs(AB.MENUS) do
    local g
    for _, n in ipairs(def.game) do g = g or rawget(_G, n) end
    if type(g) == "table" and g.SetParent and not AB.menus[def.id] then
      local h = CreateFrame("Frame", "BeautifulUI_" .. def.id, UIParent)
      h:SetFrameStrata("LOW")
      K.dress(h, K.C.card, 0.9, K.C.edge, 8)
      NS.skin.lift(h, 8, true)
      local m = {id = def.id, game = g, holder = h, parent = g:GetParent(), points = {}, seating = false}
      for i = 1, (g.GetNumPoints and g:GetNumPoints() or 0) do m.points[i] = {g:GetPoint(i)} end
      AB.menus[def.id] = m
      AB.menuFit(m)
      AB.menuSeat(m)
      if g.HookScript then g:HookScript("OnSizeChanged", function() if AB.menus[def.id] then AB.menuFit(m) end end) end
      hooksecurefunc(g, "SetPoint", function() if AB.menus[def.id] and not m.seating then AB.menuSeat(m) end end)
      NS.fader.add(h, function() return NS.get("actionbars", "show") end)
      NS.scaleFrame(h)
      NS.mover.add(h, def.id, L[def.label], "actionbars")
    end
  end
  for _, n in ipairs(AB.BAG_BUTTONS) do
    local b = rawget(_G, n)
    if type(b) == "table" and b.CreateTexture then AB.dressBag(b, n) end
  end
end
function AB.giveMenus()
  for id, m in pairs(AB.menus) do
    AB.menus[id] = nil
    NS.LK.safe("ab menu back " .. id, function()
      m.game:SetParent(m.parent or UIParent)
      m.game:ClearAllPoints()
      for _, p in ipairs(m.points) do m.game:SetPoint(unpack(p)) end
      m.holder:Hide()
    end)
  end
  NS.showBits("abbag:")
end

NS.module("actionbars", {name = "Action bars", order = 5, other = {"ActionBar"},
  enable = function()
    for _, d in ipairs(AB.DEF) do
      AB.build(d)
      for _, b in ipairs(d.buttons) do
        NS.LK.safe(nil, function() AB.take(b, d.holder) end)
        AB.dress(b, d)
        AB.hookHotkeys(b)
      end
    end
    AB.hideGame()
    AB.on = true
    AB.buildMenus()
    AB.layoutAll()
    NS.on("UPDATE_BINDINGS", function() NS.later(0, function() AB.restyleAll() end) end)
  end,
  disable = function()
    AB.on = false
    NS.LK.safe("ab give back", function()
      for b, t in pairs(AB.taken) do
        b:SetParent(t.parent or UIParent)
        b:ClearAllPoints()
        for _, p in ipairs(t.points) do b:SetPoint(unpack(p)) end
      end
    end)
    for _, d in ipairs(AB.DEF) do for _, g in ipairs(d.game) do NS.giveBack(g) end end
    for _, p in ipairs(AB.PAGERS) do NS.giveBack(p) end
    NS.showBits("abart:")
    NS.showBits("ab:")
    AB.giveMenus()
  end,
})
NS.on("BUI_SET", function(mod, key)
  if not AB.on then return end
  if mod == "quick" and key == "scale" then NS.mover.placeAll(); return end
  if mod ~= "actionbars" then return end
  if key == "menus" then if NS.get("actionbars", "menus") then AB.buildMenus(); NS.mover.placeAll() else AB.giveMenus() end
  elseif key == "keybinds" then AB.restyleAll()
  elseif key == "macros" then AB.restyleAll("macro")
  elseif key == "size" or key == "rows" or key == "side" or key == "extra" or key == "petStance" then AB.layoutAll() end
end)
