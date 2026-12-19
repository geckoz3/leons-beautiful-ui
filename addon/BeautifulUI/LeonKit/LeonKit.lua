-- LeonKit: the shared core of Leon's addons (Leon's Beautiful UI, Leon's Academy, Leon's Loot Goblin).
-- Source of truth: leonkit/ in the leons-beautiful-ui repo. tools/sync_leonkit.py copies these files into each addon's
-- LeonKit folder; never edit a copy inside an addon.
--
-- How the copies share one library (an embedded library): every addon carries its own copy and loads it first. The
-- copy with the highest MINOR defines the functions in the one global table LeonKit[MAJOR]; an older copy loading
-- later finds a newer one and defines nothing. Addons call the library through that table at run time, so they all
-- run the newest code. Players install nothing extra.
--
-- This file: the library table, safe calls (V, api), each addon's event bus (on, emit), timers, the combat queue,
-- the shared ticker, and money and time formatting. LK.attach(NS, opts) gives an addon all of it on its NS.
-- Skin.lua (look), Widgets.lua (kit) and Window.lua (window, guide, self-check runner) load after this file.
local MAJOR, MINOR = "LeonKit-1", 6

LeonKit = type(LeonKit) == "table" and LeonKit or {}
local LK = LeonKit[MAJOR]
if LK and (LK.minor or 0) >= MINOR then
  LeonKit.loading = nil -- a newer (or the same) copy is already in: the rest of this copy defines nothing
  return
end
LK = LK or {}
LeonKit[MAJOR] = LK
LeonKit.loading = LK
LK.minor, LK.major = MINOR, MAJOR
LK.apps = LK.apps or {} -- every attached addon's NS, by folder name

-- ---------------------------------------------------------------- safe calls
-- Some values can be hidden from addons in combat ("secret values"): using one in Lua is an error, so V turns them
-- into nil. Values that only go into a widget (a status bar's value) use LK.raw instead, which keeps them.
local issecret = issecretvalue or function() return false end
LK.issecret = issecret
local function check(ok, ...)
  if not ok then return nil end
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if v ~= nil and issecret(v) then return nil end
  end
  return ...
end
-- f(...) safely: nil when f is missing, errors, or hands back a hidden value
function LK.V(f, ...)
  if type(f) ~= "function" then return nil end
  return check(pcall(f, ...))
end
-- f(...) safely, hidden values kept (only for passing straight into a widget)
function LK.raw(f, ...)
  if type(f) ~= "function" then return nil end
  local r = {pcall(f, ...)}
  if not r[1] then return nil end
  return unpack(r, 2, table.maxn(r))
end
-- a function from a C_ table, or nil: LK.api("AddOns", "IsAddOnLoaded")
function LK.api(sys, fn)
  local t = rawget(_G, "C_" .. sys)
  local f = type(t) == "table" and t[fn]
  return type(f) == "function" and f or nil
end
-- a global function, or nil
function LK.fn(name)
  local f = rawget(_G, name)
  return type(f) == "function" and f or nil
end

-- ---------------------------------------------------------------- timers and the shared ticker
function LK.later(sec, fn)
  if C_Timer and C_Timer.After then C_Timer.After(sec or 0, fn) else fn() end
end
-- One ticker for every addon: LK.tick(key, every, fn) runs fn about every `every` seconds until LK.untick(key).
-- It runs only while something is registered, so nothing polls for nothing.
LK.ticks = LK.ticks or {}
function LK.tick(key, every, fn)
  LK.ticks[key] = {every = every or 1, fn = fn, left = 0}
  if not LK.tickFrame then
    LK.tickFrame = CreateFrame("Frame")
    LK.tickFrame:SetScript("OnUpdate", function(self, el) LK.onTick(el) end)
  end
  LK.tickFrame:Show()
end
function LK.untick(key)
  LK.ticks[key] = nil
  if LK.tickFrame and next(LK.ticks) == nil then LK.tickFrame:Hide() end
end
function LK.onTick(el)
  for key, t in pairs(LK.ticks) do
    t.left = t.left - (el or 0)
    if t.left <= 0 then
      t.left = t.every
      local ok, err = pcall(t.fn, el)
      if not ok then LK.ticks[key] = nil; LK.lastError = tostring(err) end
    end
  end
end

-- ---------------------------------------------------------------- the combat queue
-- Protected work (moving, showing or reparenting secure frames) can't run in combat. LK.safe(key, fn) runs fn now when
-- out of combat, else once combat ends; a later call with the same key replaces the waiting one.
LK.queue = LK.queue or {list = {}, keys = {}}
function LK.inCombat() return (InCombatLockdown and InCombatLockdown()) and true or false end
function LK.safe(key, fn)
  if not LK.inCombat() then
    local ok, err = pcall(fn)
    if not ok then LK.lastError = tostring(err) end
    return true
  end
  local q = LK.queue
  if key and q.keys[key] then q.list[q.keys[key]] = fn
  else
    table.insert(q.list, fn)
    if key then q.keys[key] = #q.list end
  end
  if not LK.queueFrame then
    LK.queueFrame = CreateFrame("Frame")
    LK.queueFrame:SetScript("OnEvent", function() LK.flush() end)
  end
  LK.queueFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
  return false
end
function LK.flush()
  local q = LK.queue
  local list = q.list
  q.list, q.keys = {}, {}
  for _, fn in ipairs(list) do
    local ok, err = pcall(fn)
    if not ok then LK.lastError = tostring(err) end
  end
end
function LK.pending() return #LK.queue.list end

-- ---------------------------------------------------------------- money and time
function LK.now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
-- "12g 34s 5c", shortest form, coins in their colours; plain = no colours
function LK.money(c, plain)
  if type(c) ~= "number" then return "-" end
  local neg = c < 0
  c = math.floor(math.abs(c) + 0.5)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local G, S, K = "|cffffd35ag|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
  if plain then G, S, K = "g", "s", "c" end
  local out = {}
  if g > 0 then table.insert(out, (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. G) end
  if s > 0 then table.insert(out, s .. S) end
  if (k > 0 or #out == 0) and g < 100 then table.insert(out, k .. K) end
  if #out == 0 then table.insert(out, "0" .. K) end
  return (neg and "-" or "") .. table.concat(out, " ")
end
-- "3 min ago", "2 h ago", "5 days ago"
function LK.ago(t)
  if type(t) ~= "number" or t <= 0 then return "never" end
  local d = LK.now() - t
  if d < 90 then return "just now" end
  if d < 5400 then return math.floor(d / 60 + 0.5) .. " min ago" end
  if d < 129600 then return math.floor(d / 3600 + 0.5) .. " h ago" end
  local n = math.floor(d / 86400 + 0.5)
  return n .. (n == 1 and " day ago" or " days ago")
end
-- a clock: "14:05" or "2:05 PM"
function LK.clock(h24, t)
  local d = date or (os and os.date)
  if not d then return "" end
  if h24 then return d("%H:%M", t) end
  local s = d("%I:%M %p", t)
  return (s:gsub("^0", ""))
end
-- defaults into t, keeping what's there (tables merge, nothing is overwritten)
function LK.fill(t, d)
  for k, v in pairs(d) do
    if type(v) == "table" then
      if type(t[k]) ~= "table" then t[k] = {} end
      LK.fill(t[k], v)
    elseif t[k] == nil then t[k] = v end
  end
  return t
end
function LK.copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = LK.copy(v) end
  return o
end

-- ---------------------------------------------------------------- attach: everything above on an addon's NS
-- opts = {name = "Leon's Beautiful UI", prefix = "BUI_" (its own messages), look = function() -> {theme, edges,
-- artLevel, artPick} (saved, writable), themeKey = function() -> the theme in use}
-- Each addon gets its own event frame and handler list: one addon's error never stops another's handlers.
function LK.attach(NS, opts)
  opts = opts or {}
  NS.LK = LK
  NS.NAME = opts.name or NS.NAME or NS.ADDON
  NS.V, NS.raw, NS.api, NS.issecret = LK.V, LK.raw, LK.api, LK.issecret
  NS.later, NS.now, NS.money, NS.ago, NS.safe = LK.later, LK.now, LK.money, LK.ago, LK.safe
  NS.look = opts.look or NS.look
  NS.themeKey = opts.themeKey or NS.themeKey
  local prefix = opts.prefix or "LK_"
  local handlers = {}
  local ev = CreateFrame("Frame")
  NS.eventFrame = ev
  function NS.on(e, fn)
    if not handlers[e] then
      handlers[e] = {}
      if e:upper() == e and e:sub(1, #prefix) ~= prefix then pcall(ev.RegisterEvent, ev, e) end
    end
    table.insert(handlers[e], fn)
  end
  local function dispatch(e, ...)
    local list = handlers[e]
    if not list then return end
    for _, fn in ipairs(list) do
      local ok, err = pcall(fn, ...)
      if not ok then
        NS.lastError = tostring(err)
        if NS.selfCheck and NS.selfCheck.record then NS.selfCheck.record("event " .. e, err) end
      end
    end
  end
  NS.emit = dispatch
  ev:SetScript("OnEvent", function(_, e, ...) dispatch(e, ...) end)
  NS.C = NS.C or {gold = "|cffffd35a", red = "|cffff6b7f", green = "|cff4fe0a0", grey = "|cffaaaaaa", white = "|cffffffff"}
  NS.C.brand = NS.C.brand or "|cff7fb2ff"
  function NS.say(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(NS.C.brand .. NS.NAME .. "|r " .. tostring(msg)) end
  end
  if LK.installSkin then LK.installSkin(NS) end
  LK.apps[NS.ADDON or NS.NAME] = NS
  return NS
end
