-- Leon's Beautiful UI: profiles. A profile is a whole layout: every setting you changed and every frame you moved.
-- Each character uses one; by default all of them share "Default". Profiles > New characters decides what a character
-- you haven't played since installing starts on. From 1.2 a profile can be shared as a text string (PR.export,
-- PR.import); from 1.3 each talent spec can have its own profile (PR.specs, end of this file), and switching applies
-- every setting it can at once. Reset this profile can be undone; switching, making or deleting a profile clears Undo.
local _, NS = ...
NS = NS or {}
local L = NS.L
local PR = {}
NS.profiles = PR

function PR.names()
  local out = {}
  for name in pairs(NS.DB().profiles) do table.insert(out, name) end
  table.sort(out, function(a, b)
    if a == "Default" then return true elseif b == "Default" then return false end
    return a:lower() < b:lower()
  end)
  return out
end
-- how many characters use each profile
function PR.users(name)
  local n = 0
  for _, c in pairs(NS.DB().chars) do if c.profile == name then n = n + 1 end end
  return n
end
-- after Reset this profile: frames move at once, the rest applies after Reload UI
local function changed()
  NS.reloadWanted = true
  if NS.mover then NS.mover.placeAll() end
  NS.applyScale()
  NS.emit("BUI_PROFILE", NS.profileName())
end
-- every setting's value in the profile in use (for applying a switch at once)
local function snapshot()
  local out = {}
  for _, d in ipairs(NS.SETTINGS) do if not d.account then out[d.id] = NS.get(d.mod, d.key) end end
  return out
end
-- after a switch: each setting that differs is applied at once (BUI_SET, as if you'd picked it), frames move, and
-- only a setting that waits for a reload (theme, edges, font, a part on or off) asks for one
local function switched(before)
  NS.applying = true
  for _, d in ipairs(NS.SETTINGS) do
    if not d.account then
      local v = NS.get(d.mod, d.key)
      if v ~= before[d.id] and type(v) ~= "table" then
        if d.reload then NS.reloadWanted = true
        else
          local ok, err = pcall(NS.emit, "BUI_SET", d.mod, d.key, v)
          if not ok then NS.lastError = tostring(err) end
        end
      end
    end
  end
  NS.applying = false
  if NS.mover then NS.mover.placeAll() end
  NS.applyScale()
  NS.emit("BUI_PROFILE", NS.profileName())
end
function PR.use(name)
  if type(NS.DB().profiles[name]) ~= "table" then return false, L["No profile by that name."] end
  local before = snapshot()
  NS.char().profile = name
  NS.undo.clear()
  switched(before)
  return true
end
-- a new profile, a copy of the one in use, and this character switches to it
function PR.new(name)
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return false, L["Type a name for the new profile."] end
  if #name > 40 then return false, L["That name is too long (40 letters at most)."] end
  local d = NS.DB()
  if d.profiles[name] then return false, L["There's already a profile by that name."] end
  d.profiles[name] = NS.LK.copy(NS.profile())
  return PR.use(name)
end
-- every setting and position in the profile in use back to the defaults
function PR.reset()
  local p = NS.profile()
  NS.undo.push({kind = "profile", mods = p.mods, pos = p.pos, label = L["Reset this profile"]})
  p.mods, p.pos = {}, {}
  changed()
  return true
end
-- delete a profile (never Default); characters on it move to Default
function PR.delete(name)
  if name == "Default" then return false, L["The Default profile can't be deleted."] end
  local d = NS.DB()
  if not d.profiles[name] then return false, L["No profile by that name."] end
  local before = snapshot()
  for _, c in pairs(d.chars) do
    if c.profile == name then c.profile = "Default" end
    if type(c.specs) == "table" then for k, v in pairs(c.specs) do if v == name then c.specs[k] = nil end end end
  end
  d.profiles[name] = nil
  NS.undo.clear()
  switched(before)
  return true
end

-- ---------------------------------------------------------------- sharing a profile as text (1.2)
-- A string is "BUI1:" .. the profile written out .. ":" .. a short check sum, in letters and digits only, so it
-- survives chat and web pages. Reading one never runs it as code: our own reader takes only strings, numbers, true,
-- false and tables, at most a few levels deep, and the import keeps only settings and frame places this version knows
-- (any other value is left out), so a string from a newer version or someone else's hand can't break the profile.
PR.PREFIX = "BUI1:"
PR.MAX = 30000
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local function enc64(src)
  local out = {}
  for i = 1, #src, 3 do
    local a, b, c = src:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    local k = {math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64}
    local len = c and 4 or (b and 3 or 2)
    for j = 1, len do out[#out + 1] = B64:sub(k[j] + 1, k[j] + 1) end
  end
  return table.concat(out)
end
local DEC = {}
for i = 1, 64 do DEC[B64:sub(i, i)] = i - 1 end
local function dec64(src)
  local out = {}
  for i = 1, #src, 4 do
    local q = {src:sub(i, i), src:sub(i + 1, i + 1), src:sub(i + 2, i + 2), src:sub(i + 3, i + 3)}
    local n, got = 0, 0
    for j = 1, 4 do
      local v = DEC[q[j]]
      if q[j] ~= "" and v == nil then return nil end
      if v then n = n * 64 + v; got = got + 1 else n = n * 64 end
    end
    if got < 2 then return nil end
    local a, b, c = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
    out[#out + 1] = string.char(a)
    if got >= 3 then out[#out + 1] = string.char(b) end
    if got >= 4 then out[#out + 1] = string.char(c) end
  end
  return table.concat(out)
end
local function sum(s)
  local n = 0
  for i = 1, #s do n = (n * 31 + s:byte(i)) % 65521 end
  return enc64(string.char(math.floor(n / 256), n % 256))
end
-- write: s<len>:<text>  n<number>;  t  f  { key value ... }   (keys in a fixed order, so one profile gives one string)
local function write(v, out, depth)
  local tv = type(v)
  if tv == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
  elseif tv == "number" then out[#out + 1] = "n" .. string.format("%.10g", v) .. ";"
  elseif tv == "boolean" then out[#out + 1] = v and "t" or "f"
  elseif tv == "table" and depth < 6 then
    out[#out + 1] = "{"
    local keys = {}
    for k in pairs(v) do if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      local val = v[k]
      local t = type(val)
      if t == "string" or t == "number" or t == "boolean" or t == "table" then write(k, out, depth + 1); write(val, out, depth + 1) end
    end
    out[#out + 1] = "}"
  end
end
-- read one value at position i; returns value, next position (nil on anything unexpected)
local function read(s, i, depth)
  local c = s:sub(i, i)
  if c == "s" then
    local len, at = s:match("^(%d+):()", i + 1)
    len = tonumber(len)
    if not len or len > 2000 then return nil end
    return s:sub(at, at + len - 1), at + len
  elseif c == "n" then
    local num, at = s:match("^([%-%d%.eE+]+);()", i + 1)
    num = tonumber(num)
    if not num then return nil end
    return num, at
  elseif c == "t" then return true, i + 1
  elseif c == "f" then return false, i + 1
  elseif c == "{" and depth < 6 then
    local t, n = {}, 0
    i = i + 1
    while s:sub(i, i) ~= "}" do
      if i > #s then return nil end
      local k, v
      k, i = read(s, i, depth + 1)
      if k == nil or type(k) == "table" or type(k) == "boolean" then return nil end
      v, i = read(s, i, depth + 1)
      if v == nil then return nil end
      n = n + 1
      if n > 500 then return nil end
      t[k] = v
    end
    return t, i + 1
  end
  return nil
end
PR.write, PR.read = write, read
-- a setting's value as this version would store it, or nil when it doesn't fit
local POINTS = {CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, TOPLEFT = true, TOPRIGHT = true,
  BOTTOMLEFT = true, BOTTOMRIGHT = true}
function PR.fits(d, v)
  if d.account then return false end
  if d.kind == "toggle" then return type(v) == "boolean" end
  if d.kind == "slider" then return type(v) == "number" and v >= d.lo and v <= d.hi end
  if d.kind == "choice" then
    for _, c in ipairs(d.choices) do if c[1] == v then return true end end
    return false
  end
  if d.kind == "theme" then return type(v) == "string" and #v <= 40 end
  if d.kind == "swatches" then
    if type(v) ~= "table" then return false end
    for k, c in pairs(v) do
      if type(k) ~= "string" or type(c) ~= "table" or #c ~= 6 then return false end
      for i = 1, 6 do if type(c[i]) ~= "number" or c[i] < 0 or c[i] > 1 then return false end end
    end
    return true
  end
  if d.kind == "shapes" then
    if type(v) ~= "table" then return false end
    for k, s in pairs(v) do
      if type(k) ~= "string" or #k > 12 or type(s) ~= "table" then return false end
      for i = 1, 2 do if type(s[i]) ~= "number" or s[i] < 1 or s[i] > 12 or s[i] ~= math.floor(s[i]) then return false end end
      if s[3] ~= nil and type(s[3]) ~= "boolean" then return false end
      if s[5] ~= nil and type(s[5]) ~= "boolean" then return false end
      if s[4] ~= nil and s[4] ~= "S" and s[4] ~= "M" and s[4] ~= "L" then return false end
    end
    return true
  end
  if d.kind == "scales" then
    if type(v) ~= "table" then return false end
    for k, s in pairs(v) do
      if type(k) ~= "string" or #k > 20 or type(s) ~= "number" or s < 0.5 or s > 2 then return false end
    end
    return true
  end
  if d.kind == "flags" then return type(v) == "number" and v >= 0 and v < 256 and v == math.floor(v) end
  if d.kind == "picture" then
    if type(v) ~= "table" then return false end
    for k, n in pairs(v) do if type(k) ~= "string" or type(n) ~= "number" then return false end end
    return true
  end
  return false
end
function PR.clean(t)
  local p = {mods = {}, pos = {}}
  local n = 0
  if type(t) ~= "table" then return p, 0 end
  for mod, keys in pairs(type(t.mods) == "table" and t.mods or {}) do
    if type(keys) == "table" then
      for key, v in pairs(keys) do
        local d = type(mod) == "string" and type(key) == "string" and NS.SETTING[mod .. "." .. key]
        if d and PR.fits(d, v) then
          p.mods[mod] = p.mods[mod] or {}
          p.mods[mod][key] = type(v) == "table" and NS.LK.copy(v) or v
          n = n + 1
        end
      end
    end
  end
  for id, pt in pairs(type(t.pos) == "table" and t.pos or {}) do
    if type(id) == "string" and #id <= 40 and type(pt) == "table" and POINTS[pt[1]] and POINTS[pt[2]]
        and type(pt[3]) == "number" and type(pt[4]) == "number" and math.abs(pt[3]) < 5000 and math.abs(pt[4]) < 5000 then
      p.pos[id] = {pt[1], pt[2], pt[3], pt[4]}
      -- (1.34) a pin to another frame, and a size from Match
      local q = p.pos[id]
      if type(pt.to) == "string" and #pt.to <= 40 then q.to = pt.to; q.side = ({LEFT = 1, RIGHT = 1, TOP = 1, BOTTOM = 1})[pt.side] and pt.side or "RIGHT" end
      for _, k in ipairs({"w", "h"}) do if type(pt[k]) == "number" and pt[k] >= 8 and pt[k] <= 1000 then q[k] = pt[k] end end
      n = n + 1
    end
  end
  return p, n
end
-- the profile in use as a string
function PR.export()
  local p = NS.profile()
  local out = {}
  write({v = 1, name = NS.profileName(), mods = p.mods, pos = p.pos}, out, 0)
  local body = enc64(table.concat(out))
  return PR.PREFIX .. body .. ":" .. sum(body)
end
-- a string into a new profile (named after the one it came from, made unique), and this character switches to it
function PR.import(text)
  text = tostring(text or ""):gsub("%s+", "")
  if text == "" then return false, L["Paste a profile string first."] end
  if #text > PR.MAX or text:sub(1, #PR.PREFIX) ~= PR.PREFIX then return false, L["That isn't a Beautiful UI profile string."] end
  local body, check = text:sub(#PR.PREFIX + 1):match("^([%w%-_]+):([%w%-_]+)$")
  if not body or sum(body) ~= check then return false, L["That string is cut short or changed. Copy all of it again."] end
  local raw = dec64(body)
  local t = raw and read(raw, 1, 0)
  if type(t) ~= "table" then return false, L["That string is cut short or changed. Copy all of it again."] end
  local p, n = PR.clean(t)
  local base = type(t.name) == "string" and t.name:gsub("[%c|]", ""):sub(1, 30) or ""
  if base == "" then base = L["Imported"] end
  local name, i = base, 2
  local d = NS.DB()
  while d.profiles[name] do name = base .. " " .. i; i = i + 1 end
  d.profiles[name] = p
  PR.use(name)
  return true, string.format(L["Imported as the profile %s (%d settings and places). Reload UI to see all of it."], name, n), name
end

-- ---------------------------------------------------------------- a profile per talent spec (1.3)
-- Profiles > Talent specs: each of this character's specs can name a profile, and changing spec switches to it (at
-- login too). Stored per character: chars[GUID].specs = {[spec key] = profile name}. A spec with no profile named
-- leaves the profile alone. The modern client's specializations first; else the older two talent groups (dual spec).
function PR.specs()
  local out = {}
  local n = NS.V(rawget(_G, "GetNumSpecializations"))
  if type(n) == "number" and n > 0 then
    local info = rawget(_G, "GetSpecializationInfo")
    for i = 1, n do
      local _, name = NS.V(info, i)
      table.insert(out, {"spec" .. i, type(name) == "string" and name or string.format(L["Spec %d"], i)})
    end
    return out
  end
  local g = NS.V(rawget(_G, "GetNumTalentGroups"))
  if type(g) == "number" and g > 1 then
    for i = 1, g do table.insert(out, {"group" .. i, i == 1 and L["Main talents"] or L["Second talents"]}) end
  end
  return out
end
-- the spec in use, as a key from PR.specs, or nil when the client can't tell
function PR.activeSpec()
  local i = NS.V(rawget(_G, "GetSpecialization"))
  if type(i) == "number" and i > 0 and (NS.V(rawget(_G, "GetNumSpecializations")) or 0) > 0 then return "spec" .. i end
  local g = NS.V(rawget(_G, "GetActiveTalentGroup"))
  if type(g) == "number" and g > 0 then return "group" .. g end
  return nil
end
function PR.specName(key)
  for _, s in ipairs(PR.specs()) do if s[1] == key then return s[2] end end
  return tostring(key)
end
function PR.specProfile(key)
  local c = NS.char()
  return type(c.specs) == "table" and c.specs[key] or nil
end
-- name a profile for a spec (nil: don't switch for it); picking one for the spec in use switches at once
function PR.setSpec(key, name)
  local c = NS.char()
  if type(c.specs) ~= "table" then c.specs = {} end
  if name ~= nil and type(NS.DB().profiles[name]) ~= "table" then return false, L["No profile by that name."] end
  c.specs[key] = name
  if name and key == PR.activeSpec() then PR.matchSpec() end
  return true
end
-- switch to the spec's profile if it names one; quiet at login (before the modules start)
function PR.matchSpec(quiet)
  local key = PR.activeSpec()
  local want = key and PR.specProfile(key)
  if not want or want == NS.profileName() then return false end
  if type(NS.DB().profiles[want]) ~= "table" then NS.char().specs[key] = nil; return false end
  if quiet then NS.char().profile = want; return true end
  PR.use(want)
  NS.say(string.format(L["Switched to the %s profile for %s."], want, PR.specName(key)))
  return true
end
NS.on("PLAYER_SPECIALIZATION_CHANGED", function(u) if u == nil or u == "player" then PR.matchSpec() end end)
NS.on("ACTIVE_TALENT_GROUP_CHANGED", function() PR.matchSpec() end)
NS.on("PLAYER_ENTERING_WORLD", function() if NS.loaded then PR.matchSpec() end end)
