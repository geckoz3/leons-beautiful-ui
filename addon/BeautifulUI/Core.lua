-- Leon's Beautiful UI: saved data and profiles, modules, the game frames we hide and give back, the slash command and
-- the public API. Files share one namespace table (NS, the TOC's second vararg); LeonKit loads first, then Locale.lua,
-- then this file. Every game call that can fail or hand back a hidden value goes through NS.V (see AGENTS.md).
local ADDON, NS = ...
NS = NS or {}
NS.ADDON = ADDON or "BeautifulUI"
local L = NS.L
local LK = LeonKit and LeonKit["LeonKit-1"]
NS.LK = LK
local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
NS.VERSION = (meta and meta(NS.ADDON, "Version")) or "dev"
BeautifulUI = type(BeautifulUI) == "table" and BeautifulUI or {}

-- ---------------------------------------------------------------- the theme in use
-- "class" (the default) is the theme of the class you're logged in on; the nine classes each have one
function NS.classTheme()
  local _, token = NS.V(UnitClass, "player")
  local k = type(token) == "string" and token:lower() or nil
  if k and NS.THEME_CLASS and NS.THEME_CLASS[k] then return k end
  return "undermine"
end
function NS.themeKey()
  local t = NS.look().theme
  if t == nil or t == "class" then return NS.classTheme() end
  return t
end

-- ---------------------------------------------------------------- saved data
-- BeautifulUIDB (account-wide) = {schema, profiles = {[name] = {mods = {[module] = {[key] = value}}, pos = {[frame] =
-- {point, relPoint, x, y}}}}, chars = {[character GUID] = {profile, name}}, newChars = "shared" | "own", win = {...}}
-- A setting that's never been changed isn't stored: NS.get falls back to its default (Settings.lua), so new defaults
-- reach everyone and the saved file stays small.
NS.SCHEMA = 2
-- small numbered migrations, oldest first: MIGRATIONS[n] turns schema n - 1 into schema n
NS.MIGRATIONS = {
  [1] = function(db) db.fresh = true end, -- 1.0.0: the first schema (a fresh install starts here)
  -- 1.2: the setup questions open by themselves only on a fresh install; anyone who had 1.0 or 1.1 has set up already
  [2] = function(db) if not db.fresh then db.setupDone = true end; db.fresh = nil end,
}
local function blank() return {mods = {}, pos = {}} end
function NS.DB()
  if type(BeautifulUIDB) ~= "table" then BeautifulUIDB = {} end
  local d = BeautifulUIDB
  local from = tonumber(d.schema) or 0
  for n = from + 1, NS.SCHEMA do
    local m = NS.MIGRATIONS[n]
    if m then pcall(m, d) end
    d.schema = n
  end
  if type(d.profiles) ~= "table" then d.profiles = {} end
  if type(d.profiles.Default) ~= "table" then d.profiles.Default = blank() end
  for _, p in pairs(d.profiles) do
    if type(p.mods) ~= "table" then p.mods = {} end
    if type(p.pos) ~= "table" then p.pos = {} end
  end
  if type(d.chars) ~= "table" then d.chars = {} end
  if d.newChars ~= "own" then d.newChars = "shared" end
  if type(d.win) ~= "table" then d.win = {} end
  return d
end
-- this character's key: its GUID once the game knows it, else name-realm
function NS.charKey()
  local g = NS.V(UnitGUID, "player")
  if type(g) == "string" and g ~= "" then return g end
  local n, r = NS.V(UnitName, "player"), NS.V(GetRealmName)
  return tostring(n or "?") .. "-" .. tostring(r or "?")
end
function NS.charName()
  local n, r = NS.V(UnitName, "player"), NS.V(GetRealmName)
  if not n then return nil end
  return (r and r ~= "") and (n .. " - " .. r) or n
end
-- this character's entry: a new character takes the shared profile (Default), or one of its own when
-- Profiles > New characters says so
function NS.char()
  local d = NS.DB()
  local k = NS.charKey()
  local c = d.chars[k]
  if type(c) ~= "table" then
    c = {}
    d.chars[k] = c
    if d.newChars == "own" and NS.charName() then
      local name = NS.charName()
      if type(d.profiles[name]) ~= "table" then d.profiles[name] = LK.copy(d.profiles.Default) end
      c.profile = name
    else c.profile = "Default" end
  end
  c.name = NS.charName() or c.name
  if type(d.profiles[c.profile]) ~= "table" then c.profile = "Default" end
  return c
end
function NS.profileName() return NS.char().profile end
function NS.profile() return NS.DB().profiles[NS.profileName()] end
-- a module's stored settings in this profile (only what was changed)
function NS.mods(mod)
  local p = NS.profile()
  if type(p.mods[mod]) ~= "table" then p.mods[mod] = {} end
  return p.mods[mod]
end
-- the look LeonKit reads and writes (theme, edges, art)
-- (1.21) Look > Depth as LeonKit's level: 0 flat, 1 soft, 2 deep
function NS.depth()
  local v = NS.get and NS.get("look", "depth") or "soft"
  return (v == "flat" and 0) or (v == "deep" and 2) or 1
end
-- (1.27) Look > Cards: Glass (darker, with a sheen, like Leon's Academy) or Slate (the 1.x fill)
function NS.glass() return (NS.get and NS.get("look", "cards") or "glass") ~= "slate" end
function NS.look()
  local m = NS.mods("look")
  if m.theme == nil then m.theme = "class" end
  if m.edges == nil then m.edges = "round" end
  if m.artLevel == nil then m.artLevel = 2 end
  if type(m.artPick) ~= "table" then m.artPick = {} end
  return m
end

-- ---------------------------------------------------------------- LeonKit
LK.attach(NS, {name = L["Leon's Beautiful UI"], prefix = "BUI_", look = NS.look, themeKey = NS.themeKey})
NS.C.brand = "|cff8fb8ff"

-- ---------------------------------------------------------------- modules
-- NS.module(key, def): def = {name, order, since (the release it arrives in; later ones are placeholders), enable(),
-- disable(), refresh(), other = {words in another UI addon's folder name that mean it does this part}}
-- A module that's off builds no frames and costs nothing. Turning one on or off applies after Reload UI, so a module
-- never has to take a game frame back in the middle of play.
NS.modules, NS.moduleOrder = {}, {}
function NS.module(key, def)
  def.key = key
  def.state = "off"
  NS.modules[key] = def
  table.insert(NS.moduleOrder, key)
  table.sort(NS.moduleOrder, function(a, b) return (NS.modules[a].order or 99) < (NS.modules[b].order or 99) end)
  return def
end
function NS.isBuilt(key) local m = NS.modules[key]; return m and not m.since or false end
function NS.wantOn(key) return NS.get(key, "enabled") and true or false end

-- ---------------------------------------------------------------- running beside another UI addon
-- While you build your UI, Beautiful UI can run beside another full UI addon: each module stays off while that addon's
-- matching part is loaded. These are words in its folder names (integration code: the only place it's named; the
-- names are guesses until the self-check lists what's loaded, see docs/research/forever-ui-api.md).
NS.OTHER_PREFIX = "EllesmereUI"
function NS.loadedAddons()
  local n = NS.V(NS.api("AddOns", "GetNumAddOns")) or NS.V(GetNumAddOns) or 0
  local info = NS.api("AddOns", "GetAddOnInfo") or rawget(_G, "GetAddOnInfo")
  local loaded = NS.api("AddOns", "IsAddOnLoaded") or rawget(_G, "IsAddOnLoaded")
  local out = {}
  for i = 1, n do
    local name = NS.V(info, i)
    if type(name) == "string" and NS.V(loaded, name) then table.insert(out, name) end
  end
  return out
end
-- the other addon's folder that does this module's part, or nil
function NS.other(key)
  local m = NS.modules[key]
  if not (m and m.other) then return nil end
  for _, name in ipairs(NS.otherList or NS.loadedAddons()) do
    if name:sub(1, #NS.OTHER_PREFIX) == NS.OTHER_PREFIX then
      local low = name:lower()
      for _, w in ipairs(m.other) do if low:find(w:lower(), 1, true) then return name end end
    end
  end
  return nil
end
-- start every module that's on, built and not done by another addon
function NS.startModules()
  NS.otherList = NS.loadedAddons()
  for _, key in ipairs(NS.moduleOrder) do
    local m = NS.modules[key]
    if m.since then m.state = "later"
    elseif not NS.wantOn(key) then m.state = "off"
    elseif NS.other(key) then m.state = "beside"; m.besideOf = NS.other(key)
    elseif m.enable then
      local ok, err = pcall(m.enable)
      if ok then m.state = "on"
      else
        m.state, m.err = "failed", tostring(err)
        NS.lastError = m.err
        if NS.selfCheck then NS.selfCheck.record("module " .. key, err) end
        NS.say(string.format(L["%s couldn't start: %s"], m.name, m.err))
      end
    end
  end
  NS.otherList = nil
  NS.emit("BUI_MODULES")
end
-- one line on a module's state, for its page and the Quick page
function NS.stateText(key)
  local m = NS.modules[key]
  if not m then return "" end
  if m.state == "on" then return NS.C.green .. L["On"] .. "|r" end
  if m.state == "later" then return NS.C.grey .. string.format(L["Coming in %s"], m.since) .. "|r" end
  if m.state == "beside" then return NS.C.gold .. L["Off while another UI addon does this part"] .. "|r" end
  if m.state == "failed" then return NS.C.red .. L["Couldn't start (see the self-check)"] .. "|r" end
  return NS.C.grey .. L["Off"] .. "|r"
end

-- ---------------------------------------------------------------- the game's frames: hidden, and given back
-- A module that replaces a game frame hides it by moving it under a hidden frame (never by changing the frame
-- itself), and keeps what it changed so NS.giveBack puts it exactly as it was. Both wait for the end of combat.
NS.hidden = CreateFrame("Frame", nil, UIParent)
NS.hidden:Hide()
NS.taken = {}
function NS.hideGame(name)
  local f = rawget(_G, name)
  if type(f) ~= "table" or not f.SetParent or NS.taken[name] then return false end
  NS.taken[name] = {parent = f.GetParent and f:GetParent() or UIParent, holder = NS.hidden}
  LK.safe("hide " .. name, function() if NS.taken[name] then f:SetParent(NS.taken[name].holder) end end)
  NS.keepHidden(name, f)
  return true
end
-- the game can move a frame we hid back on screen (its layout code, like the right-side container the quest tracker
-- lives in, sets the parent again on zoning or a layout change): while it's ours, it goes straight back (out of combat)
NS.rehid = {}
function NS.keepHidden(name, f)
  if rawget(f, "buiHideHook") or type(f.SetParent) ~= "function" then return end
  rawset(f, "buiHideHook", true)
  hooksecurefunc(f, "SetParent", function(self, p)
    if NS.taken[name] and p ~= NS.taken[name].holder then
      NS.rehid[name] = (NS.rehid[name] or 0) + 1
      LK.safe("hide " .. name, function() if NS.taken[name] then self:SetParent(NS.taken[name].holder) end end)
    end
  end)
end
function NS.giveBack(name)
  local t = NS.taken[name]
  local f = rawget(_G, name)
  if not (t and f) then return end
  NS.taken[name] = nil
  LK.safe("hide " .. name, function() f:SetParent(t.parent or UIParent) end)
end
-- a texture or frame of the game's that only decorates: hidden and remembered (NS.giveBackAll shows them again)
NS.hiddenBits = {}
function NS.hideBit(obj, key)
  if type(obj) ~= "table" or not obj.Hide or NS.hiddenBits[key] then return false end
  local shown = obj.IsShown and obj:IsShown()
  NS.hiddenBits[key] = {obj = obj, shown = shown, alpha = obj.GetAlpha and obj:GetAlpha() or 1}
  if obj.SetAlpha then obj:SetAlpha(0) end
  return true
end
function NS.showBits(prefix)
  for k, b in pairs(NS.hiddenBits) do
    if not prefix or k:sub(1, #prefix) == prefix then
      if b.obj.SetAlpha then b.obj:SetAlpha(b.alpha or 1) end
      NS.hiddenBits[k] = nil
    end
  end
end

-- ---------------------------------------------------------------- scale
-- Quick > Scale: every frame Beautiful UI draws, not the game's own UI scale
NS.scaled = {}
-- (1.47.0) a frame's own scale (its box in move-frames mode), on top of Quick > Scale; frames know their id from
-- NS.mover.add (NS.scaleId)
NS.scaleId = NS.scaleId or {}
NS.SCALE_LO, NS.SCALE_HI = 0.5, 2
function NS.ownScale(id)
  local t = id and NS.get("mover", "frames")
  local v = type(t) == "table" and tonumber(t[id]) or 1
  return math.max(NS.SCALE_LO, math.min(NS.SCALE_HI, v))
end
function NS.scaleOf(f) return (NS.get("quick", "scale") or 1) * NS.ownScale(NS.scaleId[f]) end
function NS.scaleFrame(f)
  table.insert(NS.scaled, f)
  LK.safe(nil, function() f:SetScale(NS.scaleOf(f)) end)
end
NS.on("BUI_SET", function(mod, key)
  if mod == "mover" and key == "frames" then
    NS.applyScale()
    if NS.bars and NS.bars.on then NS.bars.layoutAll() end
  end
end)
function NS.applyScale()
  LK.safe("scale", function()
    for _, f in ipairs(NS.scaled) do f:SetScale(NS.scaleOf(f)) end
    if NS.mover then NS.mover.placeAll() end
  end)
end

-- (1.73) a unit's target marker, drawn as a picture inside a text: the game can hide an enemy's marker number from addons,
-- and its own formatting takes a hidden number where a texture may refuse it (it counted as no marker before)
NS.MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
function NS.markText(parent, size)
  local t = NS.unitText(parent, size)
  t.markFormat = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:" .. size .. ":" .. size .. "|t"
  t:Hide()
  return t
end
function NS.showMark(t, unit)
  local i = NS.raw(rawget(_G, "GetRaidTargetIndex"), unit)
  local ok = NS.issecret(i) or (type(i) == "number" and i > 0 and i <= 8)
  t:SetShown(ok and pcall(t.SetFormattedText, t, t.markFormat, i) or false)
end

-- ---------------------------------------------------------------- Show: always, in combat, out of combat, mouse over
-- NS.fader.add(frame, get) fades a frame in and out by its part's Show choice (get() returns "always", "combat", "ooc" or
-- "hover"). Only the alpha changes: a faded frame still works (keys, clicks, the game's unit watch), and alpha can
-- change in combat. A short ticker runs only while some frame's choice isn't Always. Move-frames mode shows everything.
local FD = {list = {}, STEP = 0.25}
NS.fader = FD
function FD.add(frame, get, hoverOf, mod)
  local e = {frame = frame, get = get, hoverOf = hoverOf or frame, alpha = 1, mod = mod or false}
  table.insert(FD.list, e)
  FD.sync()
  return e
end
function FD.hovered(e)
  local f = e.hoverOf
  if type(f) == "function" then return f() end
  if f:IsShown() == false then return false end
  if NS.V(f.IsMouseOver, f) or NS.V(rawget(_G, "MouseIsOver"), f) then return true end
  -- A transparent secure holder can fail hit testing. Compare physical pixels
  -- with its scaled rectangle without intercepting clicks on the buttons.
  local l, b, w, h = NS.V(f.GetRect, f)
  if not (l and b and w and h and w > 0 and h > 0) then return false end
  local x, y = NS.V(rawget(_G, "GetCursorPosition"))
  local scale = NS.V(f.GetEffectiveScale, f)
  if not (x and y and scale and scale > 0) then return false end
  x, y = x / scale, y / scale
  return x >= l and x <= l+w and y >= b and y <= b+h
end
-- (1.34) the hide rules a part adds to its Show choice (its "hide" setting, a sum of these): mouse over still shows it
FD.RULES = {{1, "mounted"}, {2, "resting"}, {4, "solo"}, {8, "outside"}}
function FD.has(mask, bit) return type(mask) == "number" and math.floor(mask / bit) % 2 == 1 end
function FD.rule(name)
  if name == "mounted" then return (NS.V(rawget(_G, "IsMounted")) or NS.V(rawget(_G, "UnitOnTaxi"), "player")) and true or false end
  if name == "resting" then return NS.V(rawget(_G, "IsResting")) and true or false end
  if name == "solo" then
    local inG = rawget(_G, "IsInGroup")
    if inG then return not NS.V(inG) end
    local n = NS.V(rawget(_G, "GetNumGroupMembers"))
    return not (type(n) == "number" and n > 0)
  end
  if name == "outside" then return not NS.V(rawget(_G, "IsInInstance")) end
  return false
end
function FD.hideOf(e) return e.mod and NS.get(e.mod, "hide") or 0 end
function FD.ruled(e)
  local mask = FD.hideOf(e)
  if type(mask) ~= "number" or mask <= 0 then return false end
  for _, r in ipairs(FD.RULES) do if FD.has(mask, r[1]) and FD.rule(r[2]) then return true end end
  return false
end
-- should this frame show now: 1 or 0
function FD.want(e)
  local mode = e.get()
  if NS.mover and NS.mover.on then return NS.mover.isGhost(e.frame) and 0 or 1 end
  local ruled = FD.ruled(e)
  if (mode == nil or mode == "always") and not ruled then return 1 end
  local fight = LK.inCombat() or (NS.V(UnitAffectingCombat, "player") and true or false)
  if FD.hovered(e) then return 1 end
  if ruled then return 0 end
  if mode == nil or mode == "always" then return 1 end
  if mode == "combat" then return fight and 1 or 0 end
  if mode == "ooc" then return fight and 0 or 1 end
  return 0
end
-- The client can render a PlayerModel even through a fully transparent parent.
function FD.setAlpha(frame, alpha)
  frame:SetAlpha(alpha)
  local portrait = rawget(frame, "port")
  if type(portrait) == "table" and portrait.model then
    portrait.model:SetShown(alpha > 0 and portrait:IsShown() and frame.portKind == "3d")
  end
end
function FD.apply(e)
  FD.setAlpha(e.frame, e.alpha * (e.factor or 1))
end
function FD.tick()
  for _, e in ipairs(FD.list) do
    local want = FD.want(e)
    if e.alpha ~= want then
      if want > e.alpha then e.alpha = math.min(want, e.alpha + FD.STEP * 2) else e.alpha = math.max(want, e.alpha - FD.STEP) end
      FD.apply(e)
    end
  end
end
-- start or stop the ticker after a Show choice changes; frames back at full strength when nothing fades
function FD.sync()
  local any = false
  for _, e in ipairs(FD.list) do if e.get() ~= "always" or (FD.hideOf(e) or 0) ~= 0 then any = true end end
  if any then LK.tick("bui-fade", 0.05, FD.tick); FD.tick()
  else
    LK.untick("bui-fade")
    for _, e in ipairs(FD.list) do if e.alpha ~= 1 then e.alpha = 1; FD.apply(e) end end
  end
end
-- jump straight to the right alpha (after login, after move-frames mode)
function FD.snap()
  for _, e in ipairs(FD.list) do e.alpha = FD.want(e); FD.apply(e) end
end
NS.on("BUI_SET", function(mod, key) if key == "show" or key == "sideHover" or key == "hide" then FD.sync() end end)

-- Keep the client-provided culprit and action visible when the default
-- warning reports only that an addon was blocked.
local function reportBlocked(addon, action)
  if NS.issecret(addon) or NS.issecret(action) or type(addon) ~= "string" or type(action) ~= "string" then return end
  local now = GetTime()
  local last = NS.lastBlocked
  if last and last.addon == addon and last.action == action and now - last.time < 10 then return end
  NS.lastBlocked = {addon = addon, action = action, time = now}
  if addon == NS.ADDON and debugstack then
    local ok, trace = pcall(debugstack, 2, 16, 0)
    if ok and not NS.issecret(trace) and type(trace) == "string" then
      NS.DB().lastBlocked = {action = action, stack = trace, combat = LK.inCombat()}
    end
  end
  NS.say(string.format(L["WoW blocked %s from calling %s."], addon, action))
end
NS.on("ADDON_ACTION_BLOCKED", reportBlocked)
NS.on("ADDON_ACTION_FORBIDDEN", reportBlocked)

-- ---------------------------------------------------------------- login
NS.on("ADDON_LOADED", function(name)
  if name ~= NS.ADDON then return end
  NS.DB()
  NS.loaded = true
end)
NS.on("PLAYER_LOGIN", function()
  if not NS.loaded then NS.DB(); NS.loaded = true end
  NS.char()
  -- a profile named for the talent spec in use takes over before anything is built (Profiles > Talent specs)
  if NS.profiles and NS.profiles.matchSpec then pcall(NS.profiles.matchSpec, true) end
  NS.makeKit()
  NS.startModules()
  if NS.mover then NS.mover.placeAll() end
  FD.sync()
  NS.emit("BUI_LOGIN")
  -- a fresh install opens on Quick, once
  if not NS.DB().setupDone then
    NS.later(3, function()
      if NS.DB().setupDone or LK.inCombat() then return end
      NS.DB().setupDone = true
      NS.say(L["Welcome! Choose a layout on Quick, then use Move frames to fine-tune it."])
      if NS.ui then NS.ui.open("quick") end
    end)
  end
end)

-- ---------------------------------------------------------------- slash command
NS.HELP = {
  {"", "open or close the settings"},
  {"tracker", "show or hide the quest tracker"},
  {"move", "move frames: drag, nudge with the arrow keys, click a frame for its settings"},
  {"quick", "choose a layout and scale"}, {"look", "open Look"}, {"profiles", "open Profiles"}, {"guide", "open the feature guide"},
  {"preset <centred|classic|compact>", "put every frame where a layout has it"},
  {"undo", "take back your last change (settings, a layout, a frame move)"},
  {"export", "a text string of this profile to share (on the Profiles page)"},
  {"feedback", "comment, report an issue or see Leon's other addons"},
  {"selftest", "run the self-check, then Reload UI to save it"},
  {"reset", "put the settings window back in the middle"},
}
local PAGES = {quick = "quick", look = "look", profiles = "profiles", guide = "guide", unitframes = "unitframes",
  frames = "unitframes", party = "party", raid = "party", minimap = "minimap", map = "minimap", info = "minimap", bars = "actionbars",
  actionbars = "actionbars", setup = "quick", tooltips = "tooltips", tips = "tooltips", chat = "tooltips", plates = "nameplates", nameplates = "nameplates", windows = "skins", skins = "skins", bags = "bags", bag = "bags", quests = "skins", quest = "skins", meters = "meter", meter = "meter", reminders = "reminders", buffs = "reminders", auras = "reminders", debuffs = "reminders"}
function NS.slash(msg)
  msg = tostring(msg or "")
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  rest = (rest or ""):lower()
  if cmd == "" then if NS.ui then NS.ui.toggle() end
  elseif cmd == "tracker" then
    if NS.quests and NS.quests.on then NS.quests.toggle()
    elseif NS.ui then NS.ui.open("skins") end
  elseif PAGES[cmd] then if NS.ui then NS.ui.open(PAGES[cmd]) end
  elseif cmd == "move" or cmd == "unlock" or cmd == "lock" then if NS.mover then NS.mover.toggle() end
  elseif cmd == "preset" then
    if NS.PRESETS[rest] then NS.applyPreset(rest); NS.say(string.format(L["frames placed for the %s layout"], L[NS.PRESETS[rest].name]))
    else NS.say(L["presets: centred, classic, compact"]) end
  elseif cmd == "undo" then
    local what = NS.undo.undo()
    if what then
      NS.say(string.format(L["Undone: %s"], what))
      if NS.options then NS.options.syncAll() end
    else NS.say(L["Nothing to undo."]) end
  elseif cmd == "export" then
    if NS.ui then NS.ui.open("profiles") end
    if NS.options and NS.options.export then NS.options.export() end
  elseif cmd == "feedback" then if NS.feedback then NS.feedback.invite() end
  elseif cmd == "selftest" then if NS.selfCheck then NS.selfCheck.run() end
  elseif cmd == "reset" then
    NS.DB().win.pos = nil
    if NS.ui then NS.ui.place() end
    NS.say(L["settings window back in the middle"])
  else
    NS.say(L["commands:"])
    for _, h in ipairs(NS.HELP) do NS.say(NS.C.gold .. "/bui " .. h[1] .. "|r  " .. L[h[2]]) end
  end
end
SLASH_BEAUTIFULUI1, SLASH_BEAUTIFULUI2 = "/bui", "/beautifului"
SlashCmdList.BEAUTIFULUI = NS.slash

-- the game's addon menu (minimap compartment)
function BeautifulUI_OnCompartmentClick() if NS.ui then NS.ui.toggle() end end
function BeautifulUI_OnCompartmentEnter(_, btn)
  if not GameTooltip then return end
  GameTooltip:SetOwner(btn or UIParent, "ANCHOR_LEFT")
  GameTooltip:AddLine(NS.NAME)
  GameTooltip:AddLine(L["Click for settings. /bui move to move frames."], 1, 1, 1, true)
  GameTooltip:Show()
end
function BeautifulUI_OnCompartmentLeave() if GameTooltip then GameTooltip:Hide() end end

-- ---------------------------------------------------------------- the public API (BeautifulUI.API.v1)
-- For Leon's Academy and Leon's Loot Goblin (their "Match Beautiful UI" theme choice) and anyone else. Caller first,
-- read with rawget and pcall on their side; keep v1's answers stable, or add a v2.
BeautifulUI.API = BeautifulUI.API or {}
BeautifulUI.API.v1 = {
  -- the look: {theme = key, name, accent = {r, g, b}, edges = "round" | "square", version}
  GetLook = function(caller)
    local key = NS.themeKey()
    local t = NS.themeOf(key)
    return {theme = t[1], name = t[2], accent = {t[3][1], t[3][2], t[3][3]}, edges = NS.look().edges == "square" and "square" or "round",
      version = NS.VERSION}
  end,
  -- is a module running: "unitframes", "minimap", "infobar", ...
  IsModuleOn = function(caller, key)
    local m = NS.modules[key]
    return m and m.state == "on" or false
  end,
}
