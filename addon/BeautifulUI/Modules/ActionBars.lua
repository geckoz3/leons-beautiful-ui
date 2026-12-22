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
  {id = "bar1", label = "Action bar 1", prefix = "ActionButton", n = 12, game = {"MainActionBar", "MainMenuBar"}},
  {id = "bar2", label = "Action bar 2", prefix = "MultiBarBottomLeftButton", n = 12, game = {"MultiBarBottomLeft"}},
  {id = "bar3", label = "Action bar 3", prefix = "MultiBarBottomRightButton", n = 12, game = {"MultiBarBottomRight"}},
  {id = "bar4", label = "Action bar 4", prefix = "MultiBarRightButton", n = 12, game = {"MultiBarRight"}, side = true},
  {id = "bar5", label = "Action bar 5", prefix = "MultiBarLeftButton", n = 12, game = {"MultiBarLeft"}, side = true},
  {id = "bar6", label = "Action bar 6", prefix = "MultiBar5Button", n = 12, game = {"MultiBar5"}, extra = true},
  {id = "bar7", label = "Action bar 7", prefix = "MultiBar6Button", n = 12, game = {"MultiBar6"}, extra = true},
  {id = "bar8", label = "Action bar 8", prefix = "MultiBar7Button", n = 12, game = {"MultiBar7"}, extra = true},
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
-- (1.39) a bar's own settings (Each bar card): {buttons, columns, shown, size, downFirst}; nil where it follows the others
function AB.own(d)
  local t = NS.get("actionbars", "shapes")
  return type(t) == "table" and type(t[d.id]) == "table" and t[d.id] or nil
end
function AB.wanted(d)
  local o = AB.own(d)
  if o and o[3] ~= nil then
    -- turned on or off on its own: an extra bar shows even if the game had it hidden (it needs its buttons)
    if d.extra and #(d.buttons or {}) == 0 then return false end
    return o[3] and true or false
  end
  if d.id == "bar1" then return true end
  if d.id == "bar2" then return AB.rows() >= 2 end
  if d.id == "bar3" then return AB.rows() >= 3 end
  if d.side then return NS.get("actionbars", "side") and true or false end
  if d.extra then return (NS.get("actionbars", "extra") and AB.gameShown[d.id] and #(d.buttons or {}) > 0) and true or false end
  return NS.get("actionbars", "petStance") and true or false
end
function AB.size(d)
  -- Preserve the base size of existing profiles. Each bar is adjusted with Scale.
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
local XP -- (1.35) the experience and reputation strips, below
local function scaled(v) return v * (NS.get("quick", "scale") or 1) end
-- the extra bars that show, in order: they stack above the bottom bars
function AB.extras()
  local out = {}
  for _, d in ipairs(AB.DEF) do if d.extra and AB.wanted(d) then table.insert(out, d.id) end end
  return out
end
-- (1.37) each bar's shape (Bar shape card): how many buttons it shows and how many go in a row, so how many rows.
-- Stored as {buttons, columns} per bar; out of the box every bar shows all its buttons in one row, the side bars in
-- one column.
function AB.shape(d)
  local s = AB.own(d)
  local n = math.max(1, math.min(d.n, math.floor(tonumber(s and s[1]) or d.n)))
  local cols = math.floor(tonumber(s and s[2]) or (d.side and 1 or d.n))
  cols = math.max(1, math.min(n, cols))
  return n, cols, math.ceil(n / cols)
end
function AB.width(d)
  local s, _, cols = AB.size(d), AB.shape(d)
  return cols * (s + AB.GAP) - AB.GAP
end
function AB.height(d)
  local s, _, _, rows = AB.size(d), AB.shape(d)
  return rows * (s + AB.GAP) - AB.GAP
end
-- the bottom bars and the extra bars that show, from the bottom up: they stack, each as tall as its rows
function AB.stack()
  local out = {}
  for _, id in ipairs({"bar1", "bar2", "bar3"}) do if AB.wanted(AB.byId[id]) then table.insert(out, id) end end
  for _, e in ipairs(AB.extras()) do table.insert(out, e) end
  return out
end
-- how far up a stacked bar starts (screen units at scale 100%), or the height of the whole stack
function AB.below(id)
  local h = 0
  for _, e in ipairs(AB.stack()) do
    if e == id then return h end
    -- (1.47.0) a bar's own scale makes it taller in the stack
    h = h + AB.height(AB.byId[e]) * NS.ownScale(e) + AB.GAP
  end
  return h
end
-- the top of the bottom bars (and the extra bars above them), in screen units from the bottom of the screen
function AB.barsTop() return AB.base() + scaled(AB.below() - AB.GAP) end
-- (1.35) and above the experience and reputation strips while they show there
function AB.top() return AB.barsTop() + (XP and XP.room() or 0) end
for _, id in ipairs({"bar1", "bar2", "bar3", "bar6", "bar7", "bar8"}) do
  NS.posFor[id] = function() return {"BOTTOM", "BOTTOM", 0, AB.base() + scaled(AB.below(id))} end
end
NS.posFor.bar4 = function() return {"RIGHT", "RIGHT", -8, 0} end
NS.posFor.bar5 = function() return {"RIGHT", "RIGHT", -8 - scaled(AB.width(AB.byId.bar4) + AB.GAP), 0} end
NS.posFor.stancebar = function() return {"BOTTOMLEFT", "BOTTOM", -scaled(AB.width(AB.byId.bar1)) / 2, AB.top() + 6} end
NS.posFor.petbar = function() return {"BOTTOMRIGHT", "BOTTOM", scaled(AB.width(AB.byId.bar1)) / 2, AB.top() + 6} end
-- the quest tracker, the bags and the tooltip spot keep clear of the side bars while they're on: the layout's place,
-- moved left by the side bars' width
function AB.besideSide(p)
  if not (AB.on and p and NS.get("actionbars", "side")) then return nil end
  return {p[1], p[2], (p[3] or 0) - scaled(AB.width(AB.byId.bar4) + AB.width(AB.byId.bar5) + 2 * AB.GAP), p[4]}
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
-- The client can recreate or brighten the native equipped art on an action
-- update. Keep its shown state for clients without an equipped-action query.
AB.EQUIP_ART = {"Border", "BorderShadow"}
function AB.muteEquippedArt(b)
  for _, key in ipairs(AB.EQUIP_ART) do
    local t = AB.part(b, key)
    if type(t) == "table" and t.GetAlpha and t.SetAlpha and t:GetAlpha() ~= 0 then
      local id = "ab:equip:" .. tostring(t)
      if not NS.hideBit(t, id) then t:SetAlpha(0) end
    end
  end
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
  -- (1.37.1) the game's green border for an equipped item (a trinket) is drawn for its own button art, so it glowed
  -- off to one side of our square: it's faded, and a crisp green outline round our square shows instead
  AB.muteEquippedArt(b)
  if not rawget(b, "buiEquip") then
    local o = CreateFrame("Frame", nil, b); o:SetAllPoints(b)
    o:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
    NS.skin.lines(o, "OVERLAY", AB.EQUIP, 1); NS.skin.lines(o, "OVERLAY", AB.EQUIP, 0.55, {1, -1, -1, 1})
    o:Hide()
    rawset(b, "buiEquip", o)
  end
  AB.fit(b)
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
-- (1.42.1) the game's looks for a button that's lit (mouse over), checked (an active seal or aura), pressed, flashing or
-- new are drawn at the game's own button size from its top left corner, so on our smaller square they stuck out to the
-- bottom right. Each is pinned to our square's edges instead, so it grows and shrinks with the button.
AB.FIT = {"HighlightTexture", "CheckedTexture", "PushedTexture", "Flash", "NewActionTexture", "SpellHighlightTexture"}
function AB.fitted(b)
  local out, seen = {}, {}
  local function add(t) if type(t) == "table" and t.ClearAllPoints and not seen[t] then seen[t] = true; table.insert(out, t) end end
  if type(b.GetHighlightTexture) == "function" then add(b:GetHighlightTexture()) end
  if type(b.GetCheckedTexture) == "function" then add(b:GetCheckedTexture()) end
  if type(b.GetPushedTexture) == "function" then add(b:GetPushedTexture()) end
  for _, k in ipairs(AB.FIT) do add(AB.part(b, k)) end
  for _, k in ipairs(AB.EQUIP_ART) do add(AB.part(b, k)) end
  return out
end
-- The native atlas has asymmetric transparent padding. Resizing its
-- rectangle alone still leaves the gold ring up and left of the icon.
-- Keep the game's state textures so mouse and keyboard feedback stays native.
local function stateArt(b, key, getter, r, g, blue, alpha)
  local t = getter and getter(b) or AB.part(b, key)
  if type(t) ~= "table" then return end
  if t:SetTexture(NS.skin.media .. "r4e") == false then return end
  t:SetTexCoord(0, 1, 0, 1)
  if t.SetTextureSliceMargins then
    t:SetTextureSliceMargins(6, 6, 6, 6)
    if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end
  end
  t:SetBlendMode("BLEND")
  t:SetVertexColor(r, g, blue, alpha)
end
function AB.fit(b)
  stateArt(b, "CheckedTexture", b.GetCheckedTexture, 1, .78, .23, 1)
  stateArt(b, "HighlightTexture", b.GetHighlightTexture, 1, .94, .72, .85)
  stateArt(b, "PushedTexture", b.GetPushedTexture, 1, .66, .12, 1)
  stateArt(b, "SpellHighlightTexture", nil, 1, .82, .3, 1)
  stateArt(b, "NewActionTexture", nil, 1, .82, .3, 1)
  for _, t in ipairs(AB.fitted(b)) do
    t:ClearAllPoints()
    t:SetSize(b:GetWidth(), b:GetHeight())
    t:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
  end
  local cd = rawget(b, "cooldown") or AB.part(b, "Cooldown")
  local icon = rawget(b, "icon") or AB.part(b, "Icon")
  if type(cd) == "table" and cd.ClearAllPoints and icon then
    cd:ClearAllPoints(); cd:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0); cd:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, 0)
  end
end
-- (1.42.1) the looks that don't sit on the button's edges (for the self-check)
function AB.misfit(b)
  local n = 0
  for _, t in ipairs(AB.fitted(b)) do
    local pt, rel = t:GetPoint(1)
    if (t.GetNumPoints and t:GetNumPoints() or 0) ~= 2 or pt ~= "TOPLEFT" or rel ~= b then n = n + 1 end
  end
  return n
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
  if not AB.on then return end
  for b in pairs(AB.mine) do
    AB.muteEquippedArt(b)
    local icon = rawget(b, "icon") or AB.part(b, "Icon")
    local a = rawget(b, "action")
    if type(a) ~= "number" and b.GetAttribute then a = tonumber(NS.V(b.GetAttribute, b, "action")) end
    local k = icon and AB.tintOf(a)
    if k then local c = AB.TINT[k]; icon:SetVertexColor(c[1], c[2], c[3]) end
    -- (1.36.2) an empty slot is only a faint outline, so it doesn't look like a broken button; it comes back to full
    -- while you drag a spell or an item, so you can see where to drop it
    local eq = rawget(b, "buiEquip")
    if eq then local on = AB.equipped(b, a); if eq:IsShown() ~= on then eq:SetShown(on) end end
    local back = rawget(b, "buiBack")
    if back and type(a) == "number" then
      local has = HasAction and NS.V(HasAction, a)
      local want = (has or AB.dragging()) and 1 or AB.EMPTY
      if back:GetAlpha() ~= want then back:SetAlpha(want) end
    end
  end
end
AB.EMPTY = 0.25
AB.EQUIP = {0.35, 0.9, 0.45}
-- (1.37.1) is the button's action an item you have equipped (the game's own answer, else its border's)
function AB.equipped(b, a)
  local query = NS.api("ActionBar", "IsEquippedAction") or IsEquippedAction
  if type(a) == "number" and query then
    local equipped = NS.V(query, a)
    if equipped ~= nil then return equipped and true or false end
  end
  local bd = AB.part(b, "Border")
  return type(bd) == "table" and bd.IsShown and bd:IsShown() and true or false
end
function AB.dragging()
  local ci = rawget(_G, "GetCursorInfo")
  return ci and NS.V(ci) ~= nil or false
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
      if d and d.holder and p ~= d.holder and p ~= d.spare then
        AB.movedBack = (AB.movedBack or 0) + 1
        AB.layout(d)
      end
    end)
    -- or anchors it to its own bar again (it may skip the layout function we hook): back into place in ours
    -- (1.37.1) or puts it back in its old spot inside our bar: any point that isn't the one we gave it counts
    hooksecurefunc(b, "SetPoint", function(self, pt, rel, _, x, y)
      local d = not AB.placing and AB.on and AB.mine[self]
      if d and d.holder and self:GetParent() ~= d.spare and AB.offSpot(self, d, pt, rel, x, y) then
        AB.movedBack = (AB.movedBack or 0) + 1
        AB.fixSoon(d)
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
  -- (1.37) the buttons past the bar's shape wait in a hidden frame of their own: still the game's, just not shown
  d.spare = CreateFrame("Frame", nil, h)
  d.spare:Hide()
  AB.bars[d.id] = d
  NS.scaleFrame(h)
  NS.mover.add(h, d.id, L[d.label], "actionbars", {shown = function() return AB.wanted(d) end})
  NS.fader.add(h, function()
    if d.side and NS.get("actionbars", "sideHover") then return "hover" end
    return NS.get("actionbars", "show")
  end, nil, "actionbars")
  return h
end
-- every button's place in its bar and the bar's size (waits for the end of combat)
-- (1.37.1) is this point not the one our layout gave the button
function AB.offSpot(b, d, pt, rel, x, y)
  if type(rel) == "string" then rel = rawget(_G, rel) end
  if rel ~= d.holder then return true end
  local spot = rawget(b, "buiSpot")
  if not spot then return false end
  return pt ~= "TOPLEFT" or math.abs((tonumber(x) or 0) - spot[1]) > 0.5 or math.abs((tonumber(y) or 0) - spot[2]) > 0.5
end
-- lay the bar out again on the next frame, after whatever moved its buttons has finished (at most 5 times a second)
function AB.fixSoon(d)
  if d.fixing then return end
  d.fixing = true
  NS.LK.later(0, function()
    d.fixing = false
    local now = GetTime and GetTime() or 0
    if d.fixedAt and now - d.fixedAt < 0.2 then return end
    d.fixedAt = now
    AB.layout(d)
  end)
end
-- (1.37.1) the buttons of a bar that aren't where our layout put them (for the check after a change and the self-check)
function AB.drifted(d)
  local n = 0
  for i, b in ipairs(d.buttons or {}) do
    local spot = rawget(b, "buiSpot")
    if spot and b:GetParent() == d.holder and b.GetPoint then
      local pt, rel, _, x, y = b:GetPoint(1)
      if (b.GetNumPoints and b:GetNumPoints() or 1) ~= 1 or AB.offSpot(b, d, pt, rel, x, y) then n = n + 1 end
    end
  end
  return n
end
-- The two side bars are vertical by default. Only change visual positions,
-- keeping the native slot, hotkey and paging on each original button.
function AB.downFirst(d)
  local o = AB.own(d)
  if o and o[5] ~= nil then return o[5] end
  return d.side == true
end
function AB.cell(index, n, cols, down)
  if not down then return index % cols, math.floor(index / cols) end
  -- Give the first columns one extra slot when the last row is incomplete.
  local short = math.floor(n / cols)
  local tall = n % cols
  local split = tall * (short + 1)
  if index < split then return math.floor(index / (short + 1)), index % (short + 1) end
  index = index - split
  return tall + math.floor(index / short), index % short
end
function AB.layout(d)
  if not d.holder then return end
  NS.LK.safe("ab layout " .. d.id, function()
    local s = AB.size(d)
    local n, cols = AB.shape(d)
    local down = AB.downFirst(d)
    AB.placing = true
    for i, b in ipairs(d.buttons) do
      if i <= n then
        AB.take(b, d.holder)
        b:SetSize(s, s)
        AB.fit(b)
        b:ClearAllPoints()
        local col, row = AB.cell(i - 1, n, cols, down)
        local x, y = col * (s + AB.GAP), -row * (s + AB.GAP)
        rawset(b, "buiSpot", {x, y})
        b:SetPoint("TOPLEFT", d.holder, "TOPLEFT", x, y)
      else
        AB.take(b, d.spare)
      end
    end
    AB.placing = false
    d.holder:SetSize(math.max(1, AB.width(d)), math.max(1, AB.height(d)))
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
  -- (1.37.1) and a moment later, any bar whose buttons the game moved again is laid out once more
  NS.LK.later(0.1, function()
    for _, d in ipairs(AB.DEF) do
      local n = AB.drifted(d)
      if n > 0 then AB.drift = (AB.drift or 0) + n; AB.layout(d) end
    end
  end)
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

-- ---------------------------------------------------------------- (1.24, 1.29) the menu and bag bars
-- Our own buttons in place of the game's micro menu and bag buttons: flat slate squares with a quiet grey icon that
-- lights up in colour under the mouse. Each one clicks the game's own button (hidden under NS.hidden), so the game
-- does what it always did: opens the window, checks combat, shows its tooltip text in ours.
AB.MENUS = {{id = "micro", label = "Game menu", game = {"MicroMenuContainer", "MicroMenu"}},
  {id = "bagbar", label = "Bag buttons", game = {"BagsBar"}}}
-- the menu: {game button names to try, icon, label}
AB.MICRO = {
  {{"CharacterMicroButton"}, "Interface\\Icons\\INV_Chest_Plate04", "Character"},
  {{"SpellbookMicroButton", "PlayerSpellsMicroButton"}, "Interface\\Icons\\INV_Misc_Book_09", "Spellbook"},
  {{"TalentMicroButton"}, "Interface\\Icons\\Ability_Marksmanship", "Talents"},
  {{"QuestLogMicroButton"}, "Interface\\Icons\\INV_Misc_Note_01", "Quest log"},
  {{"SocialsMicroButton", "GuildMicroButton"}, "Interface\\Icons\\INV_Misc_GroupLooking", "Social"},
  {{"LFGMicroButton", "LFDMicroButton", "GroupFinderMicroButton"}, "Interface\\Icons\\INV_Misc_GroupNeedMore", "Group finder"},
  {{"PVPMicroButton"}, "Interface\\Icons\\INV_BannerPVP_02", "Player vs player"},
  {{"CollectionsMicroButton"}, "Interface\\Icons\\Ability_Mount_RidingHorse", "Collections"},
  {{"StoreMicroButton"}, "Interface\\Icons\\INV_Misc_Coin_01", "Shop"},
  {{"MainMenuMicroButton"}, "Interface\\Icons\\INV_Misc_Gear_01", "Game menu"},
  {{"HelpMicroButton"}, "Interface\\Icons\\INV_Misc_QuestionMark", "Help"},
}
-- the bags: {game button, bag id}
AB.BAGS = {{"MainMenuBarBackpackButton", 0}, {"CharacterBag0Slot", 1}, {"CharacterBag1Slot", 2}, {"CharacterBag2Slot", 3},
  {"CharacterBag3Slot", 4}}
AB.MBTN, AB.MGAP = 26, 4
AB.menus = {}
NS.posFor.micro = function() return {"BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8} end
NS.posFor.bagbar = function()
  local m = AB.menus.micro
  local h = m and m.holder and m.holder:GetHeight() or 34
  return {"BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8 + scaled(h) + 6}
end
-- one of our buttons: the icon greyed and dimmed until the mouse is over it
function AB.menuButton(h, icon, label, game, onClick)
  local K = NS.kit
  local template
  if not onClick then template = "SecureActionButtonTemplate" end
  local b = CreateFrame("Button", nil, h, template)
  b:SetSize(AB.MBTN, AB.MBTN)
  K.dress(b, K.C.deep, 1, K.C.edge, 4)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 3, -3); b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.icon:SetTexture(icon)
  b.game, b.label = game, label
  function b:Quiet(on)
    if self.icon.SetDesaturated then self.icon:SetDesaturated(on and true or false) end
    self.icon:SetVertexColor(on and 0.78 or 1, on and 0.8 or 1, on and 0.84 or 1)
    self.icon:SetAlpha(on and 0.85 or 1)
    local c = on and K.C.edge or K.C.line
    if self.edge then self.edge:SetColorTexture(c[1], c[2], c[3], 1) end
  end
  b:Quiet(true)
  b:RegisterForClicks("AnyUp")
  if onClick then
    b:SetScript("OnClick", onClick)
  else
    -- Let the game forward the hardware click to its own menu button.
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "click")
    b:SetAttribute("clickbutton", game)
  end
  b:SetScript("OnEnter", function(self)
    self:Quiet(false)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L[self.label] or self.label)
    if self.extra then GameTooltip:AddLine(self.extra, 1, 1, 1) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self:Quiet(true); if GameTooltip then GameTooltip:Hide() end end)
  return b
end
function AB.holder(def)
  local K = NS.kit
  local h = CreateFrame("Frame", "BeautifulUI_" .. def.id, UIParent)
  h:SetFrameStrata("LOW")
  K.dress(h, K.C.card, 0.9, K.C.edge, 8)
  NS.skin.lift(h, 8, true)
  return h
end
function AB.lineUp(h, list)
  local x = 6
  for _, b in ipairs(list) do b:ClearAllPoints(); b:SetPoint("LEFT", h, "LEFT", x, 0); x = x + AB.MBTN + AB.MGAP end
  h:SetSize(math.max(40, x - AB.MGAP + 6), AB.MBTN + 12)
end
-- a bag's icon and the backpack's free slots
function AB.bagIcon(b)
  local tex
  if b.bag == 0 then tex = "Interface\\Icons\\INV_Misc_Bag_08"
  else
    local inv = NS.api("Container", "ContainerIDToInventoryID") or rawget(_G, "ContainerIDToInventoryID")
    local slot = inv and NS.V(inv, b.bag)
    tex = slot and GetInventoryItemTexture and NS.V(GetInventoryItemTexture, "player", slot) or nil
  end
  b.icon:SetTexture(tex or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
  if b.bag == 0 and b.count then
    local free = NS.bags and NS.bags.freeSlots and NS.bags.freeSlots()
    b.count:SetText(type(free) == "number" and tostring(free) or "")
    b.extra = type(free) == "number" and string.format(L["%d free"], free) or nil
  end
end
function AB.buildMenus()
  if not NS.get("actionbars", "menus") then return end
  for _, def in ipairs(AB.MENUS) do
    local g
    for _, n in ipairs(def.game) do g = g or (rawget(_G, n) and n) end
    if g and not AB.menus[def.id] then
      local h = AB.holder(def)
      local m = {id = def.id, gameName = g, holder = h, buttons = {}}
      if def.id == "micro" then
        for _, d in ipairs(AB.MICRO) do
          local gb
          for _, n in ipairs(d[1]) do gb = gb or rawget(_G, n) end
          if type(gb) == "table" and gb.Click then
            table.insert(m.buttons, AB.menuButton(h, d[2], d[3], gb))
          end
        end
      else
        for _, d in ipairs(AB.BAGS) do
          local gb = rawget(_G, d[1])
          if type(gb) == "table" and gb.Click then
            local b = AB.menuButton(h, "", d[1] == "MainMenuBarBackpackButton" and "Backpack" or "Bag", gb, function(self, btn)
              if btn == "RightButton" or not rawget(_G, "ToggleAllBags") then self.game:Click(btn) else ToggleAllBags() end
            end)
            b.bag = d[2]
            if d[2] == 0 then
              b.count = NS.unitText(b, 9); b.count:SetPoint("BOTTOMRIGHT", -2, 2); b.count:SetJustifyH("RIGHT")
            end
            AB.bagIcon(b)
            table.insert(m.buttons, b)
          end
        end
      end
      if #m.buttons == 0 then h:Hide()
      else
      AB.lineUp(h, m.buttons)
      AB.menus[def.id] = m
      NS.hideGame(g)
      NS.fader.add(h, function() return NS.get("actionbars", "show") end, nil, "actionbars")
      NS.scaleFrame(h)
      NS.mover.add(h, def.id, L[def.label], "actionbars")
      end
    end
  end
  if AB.menus.bagbar and not AB.bagHooked then
    AB.bagHooked = true
    for _, e in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "BAG_SLOT_FLAGS_UPDATED"}) do
      pcall(NS.on, e, function() local bm = AB.menus.bagbar; if bm then for _, b in ipairs(bm.buttons) do AB.bagIcon(b) end end end)
    end
  end
end
function AB.giveMenus()
  for id, m in pairs(AB.menus) do
    AB.menus[id] = nil
    NS.giveBack(m.gameName)
    m.holder:Hide()
  end
end

-- ---------------------------------------------------------------- (1.35) experience and reputation over the bars
-- Two slim strips (XP.H tall) the width of the main bar, stacked right above the bottom bars: experience in purple
-- with your rested part in soft blue past it and a tick every tenth, then the faction you watch in its standing's
-- colour. Their words show under the mouse only. At the top level the reputation strip takes the experience one's
-- place. Each moves on its own in move-frames mode, and they follow the action bars' Show and Also hide.
XP = {H = 8, GAP = 3, frames = {}}
AB.xp = XP
XP.PURPLE, XP.RESTED = {0.6, 0.38, 0.88}, {0.3, 0.55, 0.95}
function XP.maxLevel()
  local m = NS.V(rawget(_G, "GetMaxPlayerLevel"))
  if type(m) ~= "number" then m = rawget(_G, "MAX_PLAYER_LEVEL") end
  return type(m) == "number" and m or 60
end
function XP.atMax()
  local lv = NS.V(UnitLevel, "player")
  return (type(lv) == "number" and lv >= XP.maxLevel()) or (NS.V(rawget(_G, "IsXPUserDisabled")) and true or false)
end
-- the faction you watch: name, standing (1-8), low, high, value; nil when you watch none
function XP.faction()
  local get = NS.api("Reputation", "GetWatchedFactionData")
  if get then
    local d = NS.V(get)
    if type(d) == "table" and d.name then
      return d.name, d.reaction, d.currentReactionThreshold or 0, d.nextReactionThreshold or 1, d.currentStanding or 0
    end
  end
  local name, standing, lo, hi, v = NS.V(rawget(_G, "GetWatchedFactionInfo"))
  if type(name) == "string" and name ~= "" then return name, standing, lo, hi, v end
  return nil
end
-- which strip shows what: the experience strip shows reputation at the top level
function XP.shows(which)
  if which == "xp" then
    if XP.atMax() then return NS.get("actionbars", "rep") and XP.faction() ~= nil and "rep" or false end
    return NS.get("actionbars", "xp") and "xp" or false
  end
  if XP.atMax() then return false end
  return NS.get("actionbars", "rep") and XP.faction() ~= nil and "rep" or false
end
-- the room the strips take over the bars, while they sit in their own places
function XP.room()
  if not AB.on then return 0 end
  local n = 0
  for _, id in ipairs({"xp", "rep"}) do
    local f = XP.frames[id]
    if f and XP.shows(id) and NS.profile().pos[id] == nil then n = n + 1 end
  end
  return n > 0 and scaled(n * (XP.H + XP.GAP)) or 0
end
NS.posFor.xp = function() if AB.on then return {"BOTTOM", "BOTTOM", 0, AB.barsTop() + scaled(XP.GAP)} end end
NS.posFor.rep = function()
  if not AB.on then return nil end
  local up = AB.barsTop() + scaled(XP.GAP)
  if XP.shows("xp") then up = up + scaled(XP.H + XP.GAP) end
  return {"BOTTOM", "BOTTOM", 0, up}
end
function XP.make(id, label)
  local K = NS.kit
  local f = CreateFrame("Frame", "BeautifulUI_" .. (id == "xp" and "XP" or "Rep"), UIParent)
  f:SetFrameStrata("LOW")
  f.id, f.kind = id, false
  K.dress(f, K.C.card, 0.9, K.C.edge, 4)
  f.rested = NS.makeBar(f)
  f.rested:SetPoint("TOPLEFT", 1, -1); f.rested:SetPoint("BOTTOMRIGHT", -1, 1)
  f.rested:SetStatusBarColor(XP.RESTED[1], XP.RESTED[2], XP.RESTED[3], 0.55)
  f.rested.bg:SetColorTexture(0, 0, 0, 0)
  f.bar = NS.makeBar(f)
  f.bar:SetPoint("TOPLEFT", 1, -1); f.bar:SetPoint("BOTTOMRIGHT", -1, 1)
  f.bar:SetFrameLevel((f.rested:GetFrameLevel() or 1) + 1)
  f.bar.bg:SetColorTexture(0, 0, 0, 0)
  f.ticks = {}
  for i = 1, 9 do
    local t = f.bar:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(0, 0, 0, 0.45); t:SetWidth(1)
    t:SetPoint("TOP"); t:SetPoint("BOTTOM")
    f.ticks[i] = t
  end
  -- the words: over the strip while the mouse is on it
  f.tip = CreateFrame("Frame", nil, f)
  f.tip:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2); f.tip:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 2); f.tip:SetHeight(16)
  f.text = NS.unitText(f.tip, 11)
  f.text:SetPoint("LEFT", 2, 0)
  f.right = NS.unitText(f.tip, 11)
  f.right:SetPoint("RIGHT", -2, 0); f.right:SetJustifyH("RIGHT")
  f.tip:Hide()
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self) self.tip:Show() end)
  f:SetScript("OnLeave", function(self) self.tip:Hide() end)
  NS.scaleFrame(f)
  XP.frames[id] = f
  NS.mover.add(f, id, L[label], "actionbars", {shown = function() return XP.shows(id) and true or false end})
  NS.fader.add(f, function() return NS.get("actionbars", "show") end, nil, "actionbars")
  return f
end
local function num(n)
  local f = rawget(_G, "BreakUpLargeNumbers")
  if f then local ok, s = pcall(f, n); if ok and s then return s end end
  return tostring(math.floor(n + 0.5))
end
function XP.layout(f)
  local w = AB.width(AB.byId.bar1)
  f:SetSize(w, XP.H)
  for i, t in ipairs(f.ticks) do t:ClearAllPoints(); t:SetPoint("TOP", f.bar, "TOPLEFT", (w - 2) * i / 10, 0); t:SetPoint("BOTTOM", f.bar, "BOTTOMLEFT", (w - 2) * i / 10, 0) end
end
function XP.fill(f)
  local what = XP.shows(f.id)
  f.kind = what
  f:SetShown(what and true or false)
  if not what then return end
  if what == "xp" then
    local cur, max = NS.V(UnitXP, "player"), NS.V(UnitXPMax, "player")
    local rest = NS.V(rawget(_G, "GetXPExhaustion"))
    if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then cur, max = 0, 1 end
    rest = type(rest) == "number" and rest or 0
    f.bar:SetMinMaxValues(0, max); f.bar:SetValue(cur)
    f.bar:Paint(XP.PURPLE[1], XP.PURPLE[2], XP.PURPLE[3]); f.bar.bg:SetColorTexture(0, 0, 0, 0)
    f.rested:SetMinMaxValues(0, max); f.rested:SetValue(math.min(max, cur + rest)); f.rested:SetShown(rest > 0)
    for _, t in ipairs(f.ticks) do t:Show() end
    local lv = NS.V(UnitLevel, "player") or 0
    f.text:SetText(string.format(L["Level %d"], lv))
    local parts = {string.format("%d%%", math.floor(cur / max * 100))}
    if rest > 0 then table.insert(parts, string.format(L["%d%% rested"], math.floor(rest / max * 100))) end
    table.insert(parts, string.format(L["%s to go"], num(max - cur)))
    f.right:SetText(table.concat(parts, " · "))
  else
    local name, standing, lo, hi, v = XP.faction()
    lo, hi, v = tonumber(lo) or 0, tonumber(hi) or 1, tonumber(v) or 0
    local span, got = math.max(1, hi - lo), math.max(0, v - lo)
    f.bar:SetMinMaxValues(0, span); f.bar:SetValue(math.min(span, got))
    local fc = rawget(_G, "FACTION_BAR_COLORS") and FACTION_BAR_COLORS[standing]
    if fc then f.bar:Paint(fc.r, fc.g, fc.b) else f.bar:Paint(0.3, 0.75, 0.4) end
    f.bar.bg:SetColorTexture(0, 0, 0, 0)
    f.rested:Hide()
    for _, t in ipairs(f.ticks) do t:Hide() end
    local word = rawget(_G, "FACTION_STANDING_LABEL" .. tostring(standing))
    f.text:SetText(type(word) == "string" and string.format("%s, %s", name, word) or name)
    f.right:SetText(string.format("%s / %s", num(got), num(span)))
  end
end
function XP.update()
  for _, f in pairs(XP.frames) do XP.layout(f); XP.fill(f) end
  NS.mover.placeAll()
end
-- Both tracking slots can change purpose. Keep their parent intact:
-- the game calls GetParent() to find its tracking manager.
local tracking = {"MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer"}
local legacy = {"MainMenuExpBar", "ReputationWatchBar"}
local watched, suppressed = {}, {}
local function syncTracking(frame)
  if not AB.on then return end
  NS.LK.safe("tracking " .. watched[frame], function()
    if not AB.on then return end
    local info = rawget(_G, "StatusTrackingBarInfo")
    local types = info and info.BarsEnum
    local index = rawget(frame, "shownBarIndex")
    local bar = NS.V(frame.GetShownBar, frame)
    local ours = (types and index and (index == types.Experience or index == types.Reputation))
      or (type(bar) == "table" and (bar.isExpBar or bar.isReputationBar))
    if ours then
      if frame:IsShown() then
        suppressed[frame] = true
        frame:Hide()
      end
    else
      suppressed[frame] = nil
    end
  end)
end
function XP.takeOver()
  if not AB.on then return end
  for _, name in ipairs(tracking) do
    local frame = rawget(_G, name)
    if frame then
      if not watched[frame] then
        watched[frame] = name
        frame:HookScript("OnShow", syncTracking)
        if frame.UpdateShownState then hooksecurefunc(frame, "UpdateShownState", syncTracking) end
      end
      syncTracking(frame)
    end
  end
  for _, name in ipairs(legacy) do
    if NS.hideGame(name) then table.insert(AB.hidden, name) end
  end
end
function XP.restore()
  for _, name in ipairs(legacy) do NS.giveBack(name) end
  for frame in pairs(suppressed) do
    if frame.UpdateShownState then frame:UpdateShownState() else frame:Show() end
    suppressed[frame] = nil
  end
end
function XP.build()
  XP.takeOver()
  NS.on("ADDON_LOADED", function(name)
    if name == "Blizzard_StatusTrackingBar" then XP.takeOver() end
  end)
  NS.on("PLAYER_ENTERING_WORLD", XP.takeOver)
  XP.make("xp", "Experience bar")
  XP.make("rep", "Reputation bar")
  for _, e in ipairs({"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "UPDATE_FACTION", "PLAYER_ENTERING_WORLD"}) do
    NS.on(e, function() if AB.on then XP.update() end end)
  end
  XP.update()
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
    XP.build()
    NS.on("UPDATE_BINDINGS", function() NS.later(0, function() AB.restyleAll() end) end)
  end,
  disable = function()
    AB.on = false
    NS.LK.safe("ab give back", function()
      XP.restore()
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
    for b in pairs(AB.mine) do
      local eq = rawget(b, "buiEquip")
      if eq then eq:Hide() end
    end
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
  elseif key == "size" or key == "rows" or key == "shapes" or key == "side" or key == "extra" or key == "petStance" then AB.layoutAll(); XP.update()
  elseif key == "xp" or key == "rep" then XP.update() end
end)
