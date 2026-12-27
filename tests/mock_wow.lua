-- The game world for Leon's Beautiful UI's tests: a paladin with a target, a focus, a pet and a party of two, the game's
-- own unit frames, party frames, cast bar and minimap (with another addon's minimap button), gear that wears, a launcher library and the addon list.
-- Loads after mock_frames.lua. Events fire at once (__fire), as the game answers; timers wait for __runTimers().
local Obj = getmetatable(CreateFrame("Frame"))
function Obj:CreateLine() return setmetatable({kind = "Line", _p = self}, Obj) end
function Obj:SetStartPoint(...) self.fromPoint = {...} end
function Obj:SetEndPoint(...) self.toPoint = {...} end
function Obj:CreateTexture() local t = setmetatable({kind = "Texture"}, Obj); rawset(t, "_p", self); return t end
__texfiles = {}
function Obj:SetTexture(f) if type(f) == "string" then __texfiles[f] = true end; rawset(self, "file", f) end
function Obj:SetColorTexture(r, g, b, a) rawset(self, "rgba", {r, g, b, a}) end
function Obj:SetVertexColor(r, g, b, a) rawset(self, "rgba", {r, g, b, a}) end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:IsEnabled() return rawget(self, "_en") ~= false end
function Obj:SetEnabled(v) rawset(self, "_en", v and true or false) end
function Obj:SetTextColor(r, g, b, a) rawset(self, "color", {r, g, b, a}) end
function Obj:SetAlpha(v) rawset(self, "_alpha", v) end
function Obj:GetAlpha() return rawget(self, "_alpha") or 1 end
function Obj:SetScale(v) rawset(self, "_scale", v) end
function Obj:GetScale() return rawget(self, "_scale") or 1 end
function Obj:GetEffectiveScale() return rawget(self, "_scale") or 1 end
function Obj:GetNumPoints() return self.points and #self.points or 0 end
function Obj:HookScript(n, fn)
  local sc = rawget(self, "scripts") or {}; rawset(self, "scripts", sc)
  local prev = sc[n]
  sc[n] = function(...) if prev then prev(...) end; fn(...) end
end
-- secure attributes
function Obj:SetAttribute(k, v) local a = rawget(self, "_attr") or {}; rawset(self, "_attr", a); a[k] = v end
function Obj:GetAttribute(k) local a = rawget(self, "_attr"); return a and a[k] end
-- secure handlers: frame references, and a click that runs the button's snippet as the game does (or its OnClick)
function Obj:SetFrameRef(k, f) self:SetAttribute("frameref-" .. k, f) end
function Obj:GetFrameRef(k) return self:GetAttribute("frameref-" .. k) end
function Obj:Hide()
  local was = self.shown
  self.shown = false
  if was and self.scripts and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function __click(b, button)
  local body = b:GetAttribute("_onclick")
  local n = button == "RightButton" and "2" or "1"
  local function at(k) local v = b:GetAttribute("*" .. k .. n); if v == nil then v = b:GetAttribute("*" .. k .. "*") end; return v end
  local kind = at("type")
  if body then assert(loadstring("local self, button = ...\n" .. body))(b, button or "LeftButton")
  elseif kind == "raidtarget" then
    local action = at("action")
    if action == "clear-all" then RemoveRaidTargets() else SetRaidTarget("target", action == "set" and b:GetAttribute("marker") or 0) end
  elseif kind == "click" then __click(at("clickbutton"), button)
  elseif kind == "macro" then __macro = at("macrotext")
  else b:GetScript("OnClick")(b, button or "LeftButton") end
end
-- unit events: kept with their unit
function Obj:RegisterUnitEvent(e, u) self.events = self.events or {}; self.events[e] = u or true end
function Obj:UnregisterEvent(e) if self.events then self.events[e] = nil end end
-- status bars and sliders keep their values
function Obj:SetMinMaxValues(lo, hi) rawset(self, "_min", lo); rawset(self, "_max", hi) end
function Obj:SetValue(v) rawset(self, "_val", v); local s = self.scripts and self.scripts.OnValueChanged; if s then s(self, v) end end
function Obj:GetValue() return rawget(self, "_val") end
function Obj:SetFormattedText(fmt, ...)
  local args, n = {...}, select("#", ...)
  for i = 1, n do
    if issecretvalue(args[i]) then
      __formattedSecret = true
      if fmt:find("%%d") then args[i] = rawget(args[i], "n") end
    end
  end
  self.text = string.format(fmt, unpack(args, 1, n))
end
function Obj:GetStringWidth() return #(self.text or "") * 6 end
function Obj:SetWordWrap(v) rawset(self, "_wrap", v and true or false) end
function Obj:CanWordWrap() return rawget(self, "_wrap") end
-- frames' centres from their first point (enough for the move-frames maths)
function Obj:GetCenter()
  if self == UIParent then return 960, 540 end
  local p = self.points and self.points[1]
  if not p then return 960, 540 end
  local s = self:GetScale()
  local w, h = (self:GetWidth() or 0), (self:GetHeight() or 0)
  local ax, ay = 960, 540
  local rp = p[3] or "CENTER"
  if rp:find("LEFT") then ax = 0 elseif rp:find("RIGHT") then ax = 1920 end
  if rp:find("TOP") then ay = 1080 elseif rp:find("BOTTOM") then ay = 0 end
  local cx, cy = ax / s + p[4], ay / s + p[5]
  local pt = p[1] or "CENTER"
  if pt:find("LEFT") then cx = cx + w / 2 elseif pt:find("RIGHT") then cx = cx - w / 2 end
  if pt:find("TOP") then cy = cy - h / 2 elseif pt:find("BOTTOM") then cy = cy + h / 2 end
  return cx, cy
end
function Obj:StartMoving() rawset(self, "_moving", true) end
function Obj:StopMovingOrSizing() rawset(self, "_moving", false) end
function Obj:GetName() return self.name end
function Obj:GetChildren() local k = rawget(self, "_kids"); if k then return unpack(k) end end
UIParent:SetSize(1920, 1080)
GameTooltip.HasScript = function() return true end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
date = os.date
__shift = false
function IsShiftKeyDown() return __shift end
ReloadUI = function() __reloaded = true end
__combat = false
function InCombatLockdown() return __combat end

-- timers wait until the test runs them (__runTimers)
__timers = {}
C_Timer = {After = function(sec, fn) table.insert(__timers, fn) end}
function __runTimers(rounds)
  for _ = 1, rounds or 40 do
    if #__timers == 0 then return end
    local now = __timers; __timers = {}
    for _, fn in ipairs(now) do fn() end
  end
end
function hooksecurefunc(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local orig = t[name]
  t[name] = function(...) local r = orig(...); fn(...); return r end
end
-- events: every frame that registered it hears it (a unit event only for its unit)
function __fire(e, ...)
  local u = ...
  for _, f in ipairs(__frames) do
    local reg = f.events and f.events[e]
    if reg and (reg == true or reg == u) and f.scripts and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end
  end
end

-- ---------------------------------------------------------------- hidden values
-- a value made with __secret(n) is "hidden by the game": issecretvalue says so, and Lua maths on it errors
local SecretMT = {__index = function() error("attempt to use a secret value") end,
  __add = function() error("secret maths") end, __div = function() error("secret maths") end, __mul = function() error("secret maths") end,
  __lt = function() error("secret compare") end, __le = function() error("secret compare") end, __tostring = function() return "secret" end}
function __secret(n) return setmetatable({n = n}, SecretMT) end
function issecretvalue(v) return getmetatable(v) == SecretMT end
function AbbreviateLargeNumbers(n) if issecretvalue(n) then return "12.3K" end return tostring(n) end

-- ---------------------------------------------------------------- the player and the target
__units = {
  player = {name = "Leon", class = {"Paladin", "PALADIN"}, level = 60, hp = 4200, hpMax = 5000, pp = 1800, ppMax = 3000, player = true},
  target = {name = "Hogger", level = 11, hp = 300, hpMax = 600, pp = 0, ppMax = 0, reaction = 2},
  targettarget = {name = "Leon", class = {"Paladin", "PALADIN"}, level = 60, hp = 4200, hpMax = 5000, pp = 0, ppMax = 0, player = true},
  focus = {name = "Defias Mage", level = 14, hp = 450, hpMax = 500, pp = 200, ppMax = 400, reaction = 2},
  pet = {name = "Wolf", level = 58, hp = 900, hpMax = 1200, pp = 50, ppMax = 100},
  party1 = {name = "Mira", class = {"Paladin", "PALADIN"}, level = 60, hp = 3000, hpMax = 4000, pp = 900, ppMax = 1000, player = true},
  party2 = {name = "Tobin", class = {"Paladin", "PALADIN"}, level = 59, hp = 2500, hpMax = 5000, pp = 0, ppMax = 100, player = true},
}
-- the group: party1 leads; party2 is out of range
__leader = "party1"
__range = {party1 = true, party2 = false}
function UnitIsGroupLeader(u) return u == __leader end
function UnitInRange(u) if __range[u] == nil then return false, false end return __range[u], true end
__drivers = {}
function RegisterStateDriver(f, state, cond) __drivers[f] = cond end
local function U(u) return __units[u] end
function UnitExists(u) return U(u) ~= nil end
function UnitName(u) return U(u) and U(u).name end
function UnitGUID(u) return u == "player" and "Player-1-0000AAAA" or nil end
function GetRealmName() return "Forever" end
function UnitClass(u) local x = U(u); if x and x.class then return x.class[1], x.class[2] end return nil end
function UnitLevel(u) return U(u) and U(u).level end
function UnitHealth(u) return U(u) and U(u).hp end
function UnitHealthMax(u) return U(u) and U(u).hpMax end
function UnitPower(u) return U(u) and U(u).pp end
function UnitPowerMax(u) return U(u) and U(u).ppMax end
function UnitPowerType(u) return 0, "MANA" end
function UnitIsPlayer(u) return U(u) and U(u).player or false end
function UnitReaction(u) return U(u) and U(u).reaction or 5 end
function UnitIsTapDenied() return false end
function UnitIsDeadOrGhost(u) return U(u) and U(u).dead or false end
function UnitIsGhost() return false end
function UnitIsConnected(u) return not (U(u) and U(u).offline) end
function UnitFactionGroup() return "Alliance" end
RAID_CLASS_COLORS = {PALADIN = {r = 0.96, g = 0.55, b = 0.73}}
FACTION_BAR_COLORS = {[2] = {r = 0.85, g = 0.2, b = 0.2}, [5] = {r = 0.2, g = 0.8, b = 0.3}}
PowerBarColor = {MANA = {r = 0, g = 0.44, b = 0.87}}
__watched = {}
function RegisterUnitWatch(f) __watched[f] = true end
function UnregisterUnitWatch(f) __watched[f] = nil end
function GetTime() return 1000 end
-- casting: {name, text, texture, startMS, endMS}
__cast = nil
__castUnit = "player"
function UnitCastingInfo(u) if u == __castUnit and __cast then return __cast[1], __cast[2], __cast[3], __cast[4], __cast[5] end end
function UnitChannelInfo() return nil end
GameTooltip_SetDefaultAnchor = function(tt, owner) tt:SetOwner(owner) end

-- ---------------------------------------------------------------- the game's frames
PlayerFrame = CreateFrame("Frame", "PlayerFrame", UIParent)
TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent)
PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
FocusFrame = CreateFrame("Frame", "FocusFrame", UIParent)
PetFrame = CreateFrame("Frame", "PetFrame", UIParent)
PartyFrame = CreateFrame("Frame", "PartyFrame", UIParent)
MinimapCluster = CreateFrame("Frame", "MinimapCluster", UIParent)
MinimapCluster.BorderTop = CreateFrame("Frame", nil, MinimapCluster)
Minimap = CreateFrame("Frame", "Minimap", MinimapCluster)
Minimap:SetSize(140, 140)
Minimap:SetPoint("CENTER", MinimapCluster, "TOP", 9, -92)
__zoom = 0
function Minimap:GetZoom() return __zoom end
function Minimap:SetZoom(z) __zoom = z end
function Minimap:GetZoomLevels() return 6 end
function Minimap:SetMaskTexture(t) __mask = t end
MinimapBorder = Minimap:CreateTexture()
MinimapZoomIn = CreateFrame("Button", "MinimapZoomIn", Minimap)
MiniMapTracking = CreateFrame("Button", "MiniMapTracking", Minimap)
MiniMapMailFrame = CreateFrame("Button", "MiniMapMailFrame", Minimap)
-- another addon's button on the map, and the game's tracking button (which stays)
__addonBtn = CreateFrame("Button", "LibDBIcon10_SomeAddon", Minimap)
__addonBtn:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 4, -4)
rawset(Minimap, "_kids", {__addonBtn, MinimapZoomIn, MiniMapTracking})
function GetMinimapZoneText() return "Elwynn Forest" end
function GetZonePVPInfo() return "friendly" end

-- ---------------------------------------------------------------- gear, gold, the connection
__dura = {[1] = {80, 100}, [5] = {30, 120}, [16] = {90, 90}}
function GetInventoryItemDurability(s) local d = __dura[s]; if d then return d[1], d[2] end end
function GetInventoryItemLink() return nil end
function GetMoney() return 1234567 end
function GetFramerate() return 59.6 end
function GetNetStats() return 0, 0, 42, 61 end
function GetGameTime() return 21, 7 end

-- ---------------------------------------------------------------- the addon list
__addons = {"BeautifulUI", "Bulwark"}
C_AddOns = {
  GetNumAddOns = function() return #__addons end,
  GetAddOnInfo = function(i) return __addons[i] end,
  IsAddOnLoaded = function(n) for _, a in ipairs(__addons) do if a == n then return true end end return false end,
  GetAddOnMetadata = function(a, k) if k == "Version" then return __tocVersion end end,
}

-- ---------------------------------------------------------------- a launcher library with one launcher (read only)
__clicked = nil
local ldbObjects = {Academy = {type = "launcher", icon = 134400, label = "Academy", OnClick = function(self, b) __clicked = b end,
  OnTooltipShow = function(tt) tt:AddLine("Academy") end}, Prices = {type = "data source", text = "12g"}}
local LDB = {}
function LDB:DataObjectIterator() return pairs(ldbObjects) end
function LDB:RegisterCallback(owner, ev, fn) __ldbCallback = fn end
LibStub = setmetatable({}, {__call = function(_, name, silent) if name == "LibDataBroker-1.1" then return LDB end end})

-- ---------------------------------------------------------------- 1.2: auras, action bars, Show
-- auras: party1 (Mira) has a magic debuff (2 stacks, 10 s, 5 left) and two buffs, one of them yours
__auras = {party1 = {
  HARMFUL = {{icon = 136071, applications = 2, dispelName = "Magic", duration = 10, expirationTime = 1005, auraInstanceID = 11, mine = false}},
  HELPFUL = {{icon = 135987, applications = 0, duration = 1800, expirationTime = 2500, auraInstanceID = 12, mine = true},
    {icon = 135932, applications = 0, duration = 0, expirationTime = 0, auraInstanceID = 13, mine = false}}}}
C_UnitAuras = {GetAuraDataByIndex = function(u, i, filter)
  local a = __auras[u]
  if not a then return nil end
  local list = filter:find("HARMFUL") and a.HARMFUL or a.HELPFUL
  local out, n = nil, 0
  for _, x in ipairs(list or {}) do
    if not filter:find("PLAYER") or x.mine then
      if not filter:find("RAID") or x.dispelName == "Magic" then n = n + 1; if n == i then out = x end end
    end
  end
  return out
end}
function Obj:SetCooldown(start, dur) rawset(self, "_cd", {start, dur}) end
function Obj:Clear() rawset(self, "_cd", false) end
function UnregisterStateDriver(f, state) __drivers[f] = nil end
__mouseOver = {}
function MouseIsOver(f) return __mouseOver[f] and true or false end
-- shown, and every parent shown too (a frame under a hidden one is not on screen)
function Obj:IsVisible()
  local f = self
  while f do
    if f.shown == false then return false end
    f = rawget(f, "_p")
  end
  return true
end
function UnitAffectingCombat(u) return __combat end
RANGE_INDICATOR = "●"
-- the game's action bars, the modern way round: the micro menu and bags in frames of their own
MicroMenuContainer = CreateFrame("Frame", "MicroMenuContainer", UIParent)
MainMenuBar = CreateFrame("Frame", "MainMenuBar", UIParent)
local function gameBar(frameName, prefix, n)
  local bar = frameName and CreateFrame("Frame", frameName, UIParent) or nil
  if bar then bar:Show() end
  for i = 1, n do
    local b = CreateFrame("CheckButton", prefix .. i, bar or MainMenuBar)
    b:SetSize(45, 45)
    b:SetPoint("LEFT", bar or MainMenuBar, "LEFT", (i - 1) * 50, 0)
    b.icon = b:CreateTexture()
    b.HotKey = b:CreateFontString(); b.HotKey:SetText(i == 1 and "SHIFT-1" or (i == 2 and "Mouse Button 4" or "●"))
    b.Count = b:CreateFontString()
    b.Name = b:CreateFontString(); b.Name:SetText("Mount")
    b.NormalTexture = b:CreateTexture()
    b.SlotBackground = b:CreateTexture()
    function b:GetNormalTexture() return self.NormalTexture end
  end
  return bar
end
gameBar(nil, "ActionButton", 12)
gameBar("MultiBarBottomLeft", "MultiBarBottomLeftButton", 12)
gameBar("MultiBarBottomRight", "MultiBarBottomRightButton", 12)
gameBar("MultiBarRight", "MultiBarRightButton", 12)
gameBar("MultiBarLeft", "MultiBarLeftButton", 12)
gameBar("MultiBar5", "MultiBar5Button", 12)
gameBar("MultiBar6", "MultiBar6Button", 12)
gameBar("MultiBar7", "MultiBar7Button", 12)
MultiBar7:Hide() -- the game shows bars 6 and 7, not 8
gameBar("StanceBar", "StanceButton", 10)
gameBar("PetActionBar", "PetActionButton", 10)
-- the modern client lays a bar's buttons out again after its own layout changes
function MultiBarBottomLeft:UpdateGridLayout()
  for i = 1, 12 do local b = _G["MultiBarBottomLeftButton" .. i]; b:ClearAllPoints(); b:SetPoint("LEFT", self, "LEFT", (i - 1) * 50, 0) end
end

-- ---------------------------------------------------------------- 1.3: the raid roster, the game's raid frames, talent specs
-- __raid[i] = {name, rank, subgroup}: empty (not in a raid) until a test fills it
__raid = {}
function GetRaidRosterInfo(i) local r = __raid[i]; if r then return r[1], r[2], r[3] end end
CompactRaidFrameContainer = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
CompactRaidFrameManager = CreateFrame("Frame", "CompactRaidFrameManager", UIParent)
-- three specs, Holy in use
__spec = 1
function GetNumSpecializations() return 3 end
function GetSpecialization() return __spec end
function GetSpecializationInfo(i) return 64 + i, ({"Holy", "Protection", "Retribution"})[i] end

-- ---------------------------------------------------------------- 1.4: the game's tooltips and chat windows
GameTooltip.NineSlice = CreateFrame("Frame", nil, GameTooltip)
ItemRefTooltip.NineSlice = CreateFrame("Frame", nil, ItemRefTooltip)
GameTooltipTextLeft1 = GameTooltip:CreateFontString()
GameTooltipStatusBar = CreateFrame("StatusBar", "GameTooltipStatusBar", GameTooltip)
-- what the tooltip shows: a unit token, or an item link
__ttUnit, __ttLink = nil, nil
function GameTooltip:GetUnit() if __ttUnit then return UnitName(__ttUnit), __ttUnit end end
function GameTooltip:GetItem() if __ttLink then return "Thunderfury", __ttLink end end
function GameTooltip:SetOwner(owner, anchor, x, y) rawset(self, "_owner", {owner, anchor, x, y}) end
function UnitIsUnit(a, b) return a == b or (UnitExists(a) and UnitExists(b) and UnitName(a) == UnitName(b)) end
__quality = {["item:19019"] = 5, ["item:2589"] = 1}
C_Item = {GetItemQualityByID = function(l) return __quality[l] end}
ITEM_QUALITY_COLORS = {[5] = {r = 1, g = 0.5, b = 0}}
-- two chat windows with the game's art, tabs and typing boxes
NUM_CHAT_WINDOWS = 2
__chatLines = {"|cffffd000[Guild] Mira: hi|r", "|Hitem:19019|h[Thunderfury]|h for sale", "plain line"}
-- (1.44) the docked tabs live in the dock's strip; window 2 is docked; window 1 has the modern scroll bar, the
-- jump-to-bottom button and the button column with the chat menu in it; what a window is given is kept in __added
GeneralDockManager = CreateFrame("Frame", "GeneralDockManager", UIParent); GeneralDockManager:Show()
GENERAL_CHAT_DOCK = GeneralDockManager
__chatSel = nil
function FCFDock_GetSelectedWindow(dock) return __chatSel or ChatFrame1 end
__scroll, __scrollMax, __added = 0, 0, {}
for i = 1, 2 do
  local n = "ChatFrame" .. i
  local cf = CreateFrame("ScrollingMessageFrame", n, UIParent)
  for _, k in ipairs({"Background", "TopLeftTexture", "BottomRightTexture"}) do _G[n .. k] = cf:CreateTexture() end
  local tab = CreateFrame("Button", n .. "Tab", GeneralDockManager)
  tab.Left = tab:CreateTexture(); tab.Middle = tab:CreateTexture(); tab.Text = tab:CreateFontString()
  tab.Text:SetText(i == 1 and "General" or "Combat Log"); tab:Show()
  local eb = CreateFrame("EditBox", n .. "EditBox", UIParent)
  _G[n .. "EditBoxLeft"] = eb:CreateTexture()
  cf:Show()
  function cf:SetFading(v) rawset(self, "_fade", v) end
  function cf:GetNumMessages() return i == 1 and #__chatLines or 0 end
  function cf:GetMessageInfo(k) return __chatLines[k] end
  function cf:GetScrollOffset() return i == 1 and __scroll or 0 end
  function cf:GetMaxScrollRange() return i == 1 and __scrollMax or 0 end
  function cf:ScrollToBottom() if i == 1 then __scroll = 0 end end
  function cf:AddMessage(text, r, g, b) __added[i] = __added[i] or {}; table.insert(__added[i], text) end
  function cf:GetLeft() return 20 end
  function cf:GetTop() return 300 end
end
ChatFrame2.isDocked = 1
ChatFrame1.ScrollBar = CreateFrame("Frame", nil, ChatFrame1)
ChatFrame1.ScrollBar.Track = CreateFrame("Frame", nil, ChatFrame1.ScrollBar)
ChatFrame1.ScrollToBottomButton = CreateFrame("Button", nil, ChatFrame1)
ChatFrame1.ScrollToBottomButton.Flash = ChatFrame1.ScrollToBottomButton:CreateTexture()
ChatFrame1ButtonFrame = CreateFrame("Frame", "ChatFrame1ButtonFrame", UIParent)
ChatFrame1ButtonFrame.Background = ChatFrame1ButtonFrame:CreateTexture()
rawset(ChatFrame1ButtonFrame, "_regs", {ChatFrame1ButtonFrame.Background})
rawset(ChatFrame1.ScrollToBottomButton, "_regs", {ChatFrame1.ScrollToBottomButton.Flash})
ChatFrameChannelButton = CreateFrame("Button", "ChatFrameChannelButton", ChatFrame1ButtonFrame)
rawset(ChatFrame1ButtonFrame, "_kids", {ChatFrameChannelButton})
__cursor = {0, 0}
function GetCursorPosition() return __cursor[1], __cursor[2] end
__chatFilters = {}
function ChatFrame_AddMessageEventFilter(e, fn) __chatFilters[e] = fn end
__itemRefCallbacks = {}
EventRegistry = {RegisterCallback = function(self, e, fn, owner) __itemRefCallbacks[e] = fn end}
function SetItemRef(link, text, button) end

-- ---------------------------------------------------------------- 1.5: nameplates
-- two plates on screen: an enemy creature (nameplate1, skull marker, one of your debuffs on it) and a friendly player
-- (nameplate2). Each of the game's plates has its own look in a UnitFrame child.
__units.nameplate1 = {name = "Defias Thug", level = 15, hp = 700, hpMax = 1000, pp = 0, ppMax = 0, reaction = 2}
__units.nameplate2 = {name = "Nora", class = {"Paladin", "PALADIN"}, level = 60, hp = 3000, hpMax = 4000, pp = 0, ppMax = 0, player = true}
__auras.nameplate1 = {HARMFUL = {{icon = 135812, applications = 0, dispelName = nil, duration = 12, expirationTime = 1010, auraInstanceID = 21, mine = true}}, HELPFUL = {}}
__plates = {}
for i = 1, 2 do
  local p = CreateFrame("Frame", "NamePlate" .. i, UIParent)
  p.namePlateUnitToken = "nameplate" .. i
  p.UnitFrame = CreateFrame("Frame", nil, p)
  __plates["nameplate" .. i] = p
end
C_NamePlate = {GetNamePlateForUnit = function(u) return __plates[u] end,
  GetNamePlates = function() local o = {}; for i = 1, 2 do o[i] = __plates["nameplate" .. i] end; return o end}
-- threat: 0 none, 1 higher than the tank, 2 tanking but losing it, 3 tanking securely
__threat = {}
function UnitThreatSituation(p, u) return __threat[u] end
__marks = {nameplate1 = 8}
function GetRaidTargetIndex(u) return __marks[u] end
function UnitCanAttack(a, u) return U(u) ~= nil and (U(u).reaction or 5) <= 4 end
function UnitIsFriend(a, u) return U(u) ~= nil and (U(u).reaction or 5) >= 5 end
function UnitInParty(u) return U(u) ~= nil and U(u).group == true end
function UnitInRaid(u) return U(u) ~= nil and U(u).group == true and 1 or nil end
__role = "DAMAGER"
function GetSpecializationRole() return __role end

-- ---------------------------------------------------------------- 1.6: the game's windows
-- the character window the modern way (NineSlice, Bg, an inset), the merchant the older way (textures of its own, one
-- of them a portrait in the background layer), the game menu with a border; the talent window loads later
function Obj:GetObjectType() return rawget(self, "kind") == "Texture" and "Texture" or "Frame" end
function Obj:SetDrawLayer(l) rawset(self, "_layer", l) end
function Obj:GetDrawLayer() return rawget(self, "_layer") end
local baseCreateTexture = Obj.CreateTexture
function Obj:CreateTexture(name, layer)
  local t = baseCreateTexture(self)
  rawset(t, "_layer", layer)
  local regs = rawget(self, "_regs") or {}; rawset(self, "_regs", regs); table.insert(regs, t)
  return t
end
function Obj:GetRegions() local r = rawget(self, "_regs"); if r then return unpack(r) end end
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame.NineSlice = CreateFrame("Frame", nil, CharacterFrame)
CharacterFrame.Bg = CharacterFrame:CreateTexture(nil, "BACKGROUND")
CharacterFrame.Inset = CreateFrame("Frame", nil, CharacterFrame)
CharacterFrame.Inset.NineSlice = CreateFrame("Frame", nil, CharacterFrame.Inset)
CharacterFrame.Inset.Bg = CharacterFrame.Inset:CreateTexture(nil, "BACKGROUND")
CharacterFrame.title = CharacterFrame:CreateTexture(nil, "ARTWORK")
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
__merchantArt = {MerchantFrame:CreateTexture(nil, "BORDER"), MerchantFrame:CreateTexture(nil, "BACKGROUND"), MerchantFrame:CreateTexture(nil, "OVERLAY")}
GameMenuFrame = CreateFrame("Frame", "GameMenuFrame", UIParent)
GameMenuFrame.Border = CreateFrame("Frame", nil, GameMenuFrame)
GameMenuFrame.Header = CreateFrame("Frame", nil, GameMenuFrame)
MailFrame = CreateFrame("Frame", "MailFrame", UIParent)
MailFrame.NineSlice = CreateFrame("Frame", nil, MailFrame)
SpellBookFrame = CreateFrame("Frame", "SpellBookFrame", UIParent)
SpellBookFrame.NineSlice = CreateFrame("Frame", nil, SpellBookFrame)

-- ---------------------------------------------------------------- 1.7 and 1.12: bags and the bank
-- Bag 0 (16 slots, 5 free): slot 1 an epic plate chest (item level 70), slot 2 three grey fangs (junk, 50c each),
-- slot 3 empty, slot 4 five potions, slot 5 a quest item, slot 6 a cloth robe (item level 80, not for a paladin).
-- The bank (bag -1): slot 1 a green ring. The paladin wears a chest of item level 60.
local function link(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
__items = {
  [1001] = {"Lionheart Breastplate", 4, 70, 50, 4, 4, "INVTYPE_CHEST", 5000, 132000},
  [1002] = {"Broken Fang", 0, 5, 1, 15, 0, "", 50, 133000},
  [1003] = {"Healing Potion", 1, 25, 15, 0, 1, "", 100, 134000},
  [1004] = {"Torn Map", 1, 1, 1, 12, 0, "", 0, 135000},
  [1005] = {"Silk Robe", 3, 80, 50, 4, 1, "INVTYPE_ROBE", 900, 136000},
  [1006] = {"Band of Mirrors", 2, 58, 50, 4, 0, "INVTYPE_FINGER", 700, 137000},
  [1010] = {"Old Chestguard", 3, 60, 50, 4, 4, "INVTYPE_CHEST", 400, 138000},
}
__links = {}
for id, d in pairs(__items) do __links[id] = link(id, d[1]) end
local function item(id, n) local d = __items[id]; return {hyperlink = __links[id], itemID = id, iconFileID = d[9], stackCount = n or 1, quality = d[2]} end
__bagItems = {[0] = {[1] = item(1001), [2] = item(1002, 3), [4] = item(1003, 5), [5] = item(1004), [6] = item(1005)},
  [-1] = {[1] = item(1006)}}
__bagSlots = {[0] = 16, [-1] = 28}
__questItems = {[0] = {[5] = true}}
local function idOf(x) if type(x) == "number" then return x end return tonumber(tostring(x):match("item:(%d+)")) end
function GetItemInfo(x)
  local id = idOf(x); local d = id and __items[id]
  if not d then return nil end
  return d[1], __links[id], d[2], d[3], d[4], "", "", 20, d[7], d[9], d[8], d[5], d[6]
end
function GetItemInfoInstant(x)
  local id = idOf(x); local d = id and __items[id]
  if not d then return nil end
  return id, "", "", d[7], d[9], d[5], d[6]
end
__equipped = {[5] = 1010}
function GetInventoryItemLink(unit, slot) local id = __equipped[slot]; return id and __links[id] or nil end
__cvars = {combinedBags = "0"}
C_CVar = {GetCVar = function(k) return __cvars[k] end, SetCVar = function(k, v) if __combat then error("blocked in combat") end; __cvars[k] = v end}
-- settings of several bits: __bits[name][bit]; the text GetCVar gives for one is the game's own packing
__bits = {nameplateStackingTypes = {[1] = true}, nameplateFriendlyPlayerAuraDisplay = {[1] = true, [2] = true}}
for k, v in pairs({nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateUseClassColorForFriendlyPlayerUnitNames = "0",
  nameplateShowFriendlyClassColor = "1", nameplateStackingTypes = "A", nameplateFriendlyPlayerAuraDisplay = "A"}) do __cvars[k] = v end
C_CVar.GetCVarBitfield = function(k, i) return __bits[k] and __bits[k][i] or false end
C_CVar.SetCVarBitfield = function(k, i, v) if __combat then error("blocked in combat") end; __bits[k][i] = v; return true end
__sorted, __bankSorted, __used = 0, 0, {}
C_Container = {
  GetContainerItemInfo = function(bag, slot) return __bagItems[bag] and __bagItems[bag][slot] end,
  GetContainerNumFreeSlots = function(bag) return bag == 0 and 5 or 0 end,
  GetContainerNumSlots = function(bag) return __bagSlots[bag] or 0 end,
  GetContainerItemQuestInfo = function(bag, slot) return {isQuestItem = __questItems[bag] and __questItems[bag][slot] or false} end,
  UseContainerItem = function(bag, slot) table.insert(__used, bag .. ":" .. slot) end,
  SortBags = function() __sorted = __sorted + 1 end,
  SortBankBags = function() __bankSorted = __bankSorted + 1 end,
}
-- item buttons keep their bag and slot; the game's item button templates can be taken away (__noItemButtons)
function Obj:SetID(v) rawset(self, "_id", v) end
function Obj:GetID() return rawget(self, "_id") end
function Obj:SetBagID(v) rawset(self, "_bag", v) end
function Obj:GetBagID() return rawget(self, "_bag") or (self:GetParent() and self:GetParent():GetID()) end
function Obj:GetTexture() return rawget(self, "file") end
function Obj:SetAllPoints(rel) rawset(self, "_all", rel or true) end
local mockCreate = CreateFrame
function CreateFrame(kind, name, parent, template)
  if __noItemButtons and (template == "ContainerFrameItemButtonTemplate" or template == "BankItemButtonGenericTemplate") then error("unknown template") end
  return mockCreate(kind, name, parent, template)
end
__desat = {}
function SetItemButtonDesaturated(btn, v) __desat[btn] = v and true or false end
ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
ContainerFrameCombinedBags.NineSlice = CreateFrame("Frame", nil, ContainerFrameCombinedBags)
__bagButtons = {}
for i = 1, 3 do
  local b = CreateFrame("Button", nil, ContainerFrameCombinedBags)
  b.icon = b:CreateTexture()
  b.NormalTexture = b:CreateTexture()
  function b:GetNormalTexture() return self.NormalTexture end
  function b:GetBagID() return 0 end
  function b:GetID() return i end
  function b:SetDesaturated() end
  __bagButtons[i] = b
end
function ContainerFrameCombinedBags:EnumerateValidItems() local i = 0; return function() i = i + 1; if __bagButtons[i] then return i, __bagButtons[i] end end end
function ContainerFrameCombinedBags:UpdateItems() end
function Obj:SetDesaturated(v) rawset(self, "_desat", v) end
function UpdateContainerFrameAnchors() ContainerFrameCombinedBags:ClearAllPoints(); ContainerFrameCombinedBags:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -100, 100) end
-- the game opens and closes its bag window (under our hidden frame, when our window is on)
function OpenAllBags() ContainerFrameCombinedBags:Show() end
function CloseAllBags() ContainerFrameCombinedBags:Hide() end
function ToggleAllBags() if ContainerFrameCombinedBags:IsShown() then CloseAllBags() else OpenAllBags() end end
function CloseBankFrame() __bankClosed = (__bankClosed or 0) + 1 end
ITEM_QUALITY_COLORS[4] = {r = 0.64, g = 0.21, b = 0.93}; ITEM_QUALITY_COLORS[2] = {r = 0.12, g = 1, b = 0}
ITEM_QUALITY_COLORS[3] = {r = 0, g = 0.44, b = 0.87}; ITEM_QUALITY_COLORS[0] = {r = 0.62, g = 0.62, b = 0.62}; ITEM_QUALITY_COLORS[1] = {r = 1, g = 1, b = 1}
BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
BankFrame.NineSlice = CreateFrame("Frame", nil, BankFrame)
BankFrameItem1 = CreateFrame("Button", "BankFrameItem1", BankFrame)
function BankFrameItem1:GetBagID() return -1 end
function BankFrameItem1:GetID() return 1 end
BankFrameItem1.icon = BankFrameItem1:CreateTexture()

-- ---------------------------------------------------------------- 1.8: the quest tracker
-- the modern tracker: a border, a header with its own background, placed by the game at the right of the screen
ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
ObjectiveTrackerFrame.NineSlice = CreateFrame("Frame", nil, ObjectiveTrackerFrame)
ObjectiveTrackerFrame.Header = CreateFrame("Frame", nil, ObjectiveTrackerFrame)
ObjectiveTrackerFrame.Header.Background = ObjectiveTrackerFrame.Header:CreateTexture()
ObjectiveTrackerFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -300)
function __gameLayout() ObjectiveTrackerFrame:ClearAllPoints(); ObjectiveTrackerFrame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -300) end

-- ---------------------------------------------------------------- 1.9: buff reminders
-- the paladin knows Devotion Aura and Blessing of Might; nothing is on them yet
__spells = {[465] = {"Devotion Aura", 135893}, [19740] = {"Blessing of Might", 135906}, [19705] = {"Well Fed", 136000}}
__known = {[465] = true, [19740] = true}
C_Spell = {GetSpellName = function(id) return __spells[id] and __spells[id][1] end, GetSpellTexture = function(id) return __spells[id] and __spells[id][2] end}
function IsPlayerSpell(id) return __known[id] or false end
__instance = nil
function IsInInstance() if __instance then return true, __instance end return false, "none" end
function IsInGroup() return true end
__mainEnchant = false
function GetWeaponEnchantInfo() return __mainEnchant end
