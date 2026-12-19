-- Leon's Beautiful UI: profiles. A profile is a whole layout: every setting you changed and every frame you moved.
-- Each character uses one; by default all of them share "Default". Profiles > New characters decides what a character
-- you haven't played since installing starts on. Import and export strings come in 1.2 (in this file), and a profile
-- per talent spec in 1.3. Reset this profile can be undone; switching, making or deleting a profile clears Undo.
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
-- after a switch or a reset: frames move at once, the rest applies after Reload UI
local function changed()
  NS.reloadWanted = true
  if NS.mover then NS.mover.placeAll() end
  NS.applyScale()
  NS.emit("BUI_PROFILE", NS.profileName())
end
function PR.use(name)
  if type(NS.DB().profiles[name]) ~= "table" then return false, L["No profile by that name."] end
  NS.char().profile = name
  NS.undo.clear()
  changed()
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
  for _, c in pairs(d.chars) do if c.profile == name then c.profile = "Default" end end
  d.profiles[name] = nil
  NS.undo.clear()
  changed()
  return true
end
