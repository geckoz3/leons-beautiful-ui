-- Leon's Beautiful UI: the self-check. /bui selftest runs these checks in the game and saves the results in
-- BeautifulUICheckDB (written to WTF\Account\<account>\SavedVariables\BeautifulUI.lua on Reload UI or logout);
-- tools/read_selfcheck.py prints them. One check per module, each guarded with need() so a module that's off, or a
-- client without a feature, is skipped rather than failed. The checks only read and open pages.
local _, NS = ...
NS = NS or {}
local SC = NS.LK.selfCheck(NS, "BeautifulUICheckDB")
local add, need = SC.add, SC.need

add("api", "The client's unit, minimap and addon functions", function()
  local want = {"UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitCastingInfo",
    "UnitChannelInfo", "RegisterUnitWatch", "UnitClass", "UnitReaction", "GetInventoryItemDurability", "GetMoney"}
  local miss = {}
  for _, f in ipairs(want) do if not NS.LK.fn(f) then table.insert(miss, f) end end
  if not (Minimap and Minimap.SetMaskTexture) then table.insert(miss, "Minimap:SetMaskTexture") end
  if not (NS.api("AddOns", "GetNumAddOns") or NS.LK.fn("GetNumAddOns")) then table.insert(miss, "GetNumAddOns") end
  local extra = string.format("hidden values: %s; UnitHealthPercent: %s; CurveConstants: %s",
    rawget(_G, "issecretvalue") and "yes" or "no", NS.LK.fn("UnitHealthPercent") and "yes" or "no", rawget(_G, "CurveConstants") and "yes" or "no")
  if #miss == 0 then return "pass", "all " .. (#want + 2) .. " there; " .. extra end
  return "fail", "missing: " .. table.concat(miss, ", ") .. "; " .. extra
end)
add("files", "Fonts and corner pictures (new files need a full game restart)", function()
  local SK = NS.skin
  NS.makeKit()
  local probe = UIParent:CreateTexture(nil, "BACKGROUND")
  local missing = {}
  for _, r in ipairs({4, 8, 12}) do
    for _, e in ipairs({"", "e"}) do
      if probe:SetTexture(SK.media .. "r" .. r .. e) == false then table.insert(missing, "r" .. r .. e) end
    end
  end
  probe:Hide()
  if SK.fontMissing then
    local names = {}
    if type(SK.fontMissing) == "table" then for f in pairs(SK.fontMissing) do table.insert(names, f) end; table.sort(names) end
    table.insert(missing, #names > 0 and table.concat(names, ", ") or "fonts")
  end
  if #missing > 0 then return "fail", "not found: " .. table.concat(missing, ", ") .. ". Restart the game (not just Reload UI) after installing." end
  return "pass", "Inter, Great Vibes and the six corner pictures load"
end)
add("saved", "Saved data and profile", function()
  local d = NS.DB()
  local np, nc = 0, 0
  for _ in pairs(d.profiles) do np = np + 1 end
  for _ in pairs(d.chars) do nc = nc + 1 end
  return "pass", string.format("schema %d; this character on \"%s\"; %d profiles, %d characters; new characters: %s", d.schema or 0, NS.profileName(), np, nc, d.newChars)
end)
add("budget", "Settings within their budgets", function()
  local n, over = NS.countSettings(), {}
  local total = 0
  for g, c in pairs(n) do total = total + c; if c > (NS.BUDGET[g] or 0) then table.insert(over, g .. " " .. c .. "/" .. tostring(NS.BUDGET[g])) end end
  if #over > 0 then return "fail", "over budget: " .. table.concat(over, ", ") end
  return "pass", total .. " settings in all"
end)
-- the settings window with the game's own fonts: every card as tall as its wrapped text, no text running into other
-- text, and which pages scroll (the tests can only estimate text sizes)
add("window", "Settings window layout", function()
  local UI = NS.ui
  need(UI and UI.build, "no settings window")
  UI.build()
  local K = NS.kit
  local bad, scroll = {}, {}
  for _, key in ipairs(UI.order) do
    local p = UI.pages[key]
    for ci, c in ipairs((p.page and rawget(p.page, "cards")) or {}) do
      need(c.GetRegions, "no GetRegions in this client")
      local ch, lines = c:GetHeight(), {}
      for _, fs in ipairs({c:GetRegions()}) do
        local pt, rel, _, x, y = fs:GetPoint(1)
        if fs.GetObjectType and fs:GetObjectType() == "FontString" and pt == "TOPLEFT" and (rel == nil or rel == c) and fs:IsShown() and (fs:GetText() or "") ~= "" then
          local h, w = K.textH(fs), math.min(fs:GetWidth() or 1e9, fs:GetStringWidth() or 0)
          if -y + h > ch + 2 then table.insert(bad, key .. " " .. ci .. ": past the card") end
          for _, o in ipairs(lines) do
            if x < o[1] + o[3] and o[1] < x + w and -y < o[2] + o[4] and o[2] < -y + h then table.insert(bad, key .. " " .. ci .. ": overlap") end
          end
          table.insert(lines, {x, -y, w, h})
        end
      end
    end
    if p.scroll and (p.scroll.max or 0) > 0 then table.insert(scroll, key .. " +" .. p.scroll.max) end
  end
  local note = "scrolls: " .. (#scroll > 0 and table.concat(scroll, ", ") or "none")
  if #bad > 0 then return "warn", table.concat(bad, "; ") .. "; " .. note end
  return "pass", note
end)
add("modules", "Modules", function()
  local parts, bad = {}, nil
  for _, k in ipairs(NS.moduleOrder) do
    local m = NS.modules[k]
    if not m.since then
      table.insert(parts, k .. " " .. m.state .. (m.besideOf and (" (" .. m.besideOf .. ")") or ""))
      if m.state == "failed" then bad = (bad and bad .. "; " or "") .. k .. ": " .. tostring(m.err) end
    end
  end
  if bad then return "fail", bad end
  return "pass", table.concat(parts, ", ")
end)
add("beside", "Another UI addon running beside it", function()
  local names = {}
  for _, n in ipairs(NS.loadedAddons()) do
    if n:sub(1, #NS.OTHER_PREFIX) == NS.OTHER_PREFIX then table.insert(names, n) end
  end
  need(#names > 0, "none loaded")
  local off = {}
  for _, k in ipairs(NS.moduleOrder) do if NS.modules[k].state == "beside" then table.insert(off, k) end end
  return "pass", "loaded: " .. table.concat(names, ", ") .. "; ours off beside them: " .. (#off > 0 and table.concat(off, ", ") or "none")
end)
add("unitframes", "Player, target, target-of-target, focus and pet frames", function()
  need(NS.uf and NS.uf.on, "unit frames are off")
  local UF = NS.uf
  local miss = {}
  for _, id in ipairs({"player", "target", "tot", "focus", "pet"}) do
    local f = UF.frames[id]
    if not f then table.insert(miss, id)
    elseif f.GetAttribute and f:GetAttribute("unit") == nil then table.insert(miss, id .. " (no unit: the secure template didn't take)") end
  end
  local hid = {}
  for _, n in ipairs(UF.GAME) do if NS.taken[n] then table.insert(hid, n) end end
  for _, n in ipairs(UF.GAME_CAST) do if NS.taken[n] then table.insert(hid, n) end end
  for _, n in pairs(UF.GAME_OWN) do if NS.taken[n] then table.insert(hid, n) end end
  table.sort(hid)
  if #miss > 0 then return "fail", "missing: " .. table.concat(miss, ", ") end
  local player = UF.frames.player
  if player:GetAlpha() == 0 and player.port and player.port.model and player.port.model:IsShown() then
    return "fail", "the hidden player frame still shows its 3D portrait"
  end
  local hp = NS.raw(UnitHealth, "player")
  local rows = {}
  for _, unit in ipairs({"player", "target", "focus"}) do
    rows[#rows+1] = unit .. " " .. (rawget(UF.frames[unit], "auraSource") or "custom")
  end
  return "pass", table.concat(rows, ", ") .. ". " .. string.format("game frames hidden: %s; player health read: %s; hidden values seen: %d",
    #hid > 0 and table.concat(hid, ", ") or "none", hp == nil and "no" or (NS.issecret(hp) and "hidden" or "yes"), UF.sawHidden or 0)
end)
-- (1.13) portraits: does the 3D model take the unit, or did it fall back to the flat picture
add("portraits", "Unit frame portraits and Bar style", function()
  need(NS.uf and NS.uf.on, "unit frames are off")
  local f = NS.uf.frames.player
  need(f and f.portrait and f.portrait() ~= "off", "portraits are off")
  if not (f.port and f.port:IsShown()) then return "fail", "the player's portrait isn't showing" end
  local m = f.port.model
  return "pass", string.format("portrait: %s (asked for %s); 3D model frame: %s; Bar style: %s",
    tostring(f.portKind), tostring(f.portrait()), m and "yes" or "no (this client has no PlayerModel)", tostring(f.style()))
end)
-- (1.21) Depth: are the shadows and shaded bars there, and does this client take gradients
add("depth", "Depth (shadows, shaded bars, glows)", function()
  local SK = NS.skin
  need(SK and SK.depth and SK.depth > 0, "Depth is Flat")
  need(NS.uf and NS.uf.on, "unit frames are off")
  local f = NS.uf.frames.player
  if not (f and rawget(f, "lift")) then return "fail", "the player frame has no shadow" end
  local t = f:CreateTexture(nil, "BACKGROUND")
  local grad = (CreateColor and t.SetGradient and pcall(t.SetGradient, t, "VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0))) and "SetGradient"
    or (t.SetGradientAlpha and "SetGradientAlpha") or "none (flat fills instead)"
  t:Hide()
  local h = f.health
  return "pass", string.format("depth %d; gradients: %s; bar shading: %s; deepen: %s; glow: %s", SK.depth, grad,
    rawget(h, "shade") and "yes" or "no", rawget(h, "deepen") and "yes" or "no", rawget(f, "glow") and "yes" or "no")
end)
-- (1.24) the menu and bag bars: found and in our cards
add("menus", "Menu and bag bars", function()
  need(NS.bars and NS.bars.on, "action bars are off")
  need(NS.get("actionbars", "menus"), "Menu and bag bars is off")
  local out, bad = {}, {}
  for _, def in ipairs(NS.bars.MENUS) do
    local m = NS.bars.menus[def.id]
    if not m then table.insert(out, def.id .. ": not on this client (" .. table.concat(def.game, " or ") .. ")")
    elseif #m.buttons == 0 then table.insert(bad, def.id .. ": none of the game's buttons were found")
    else table.insert(out, def.id .. string.format(": %d buttons", #m.buttons)) end
  end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", table.concat(out, ", ")
end)
add("party", "Party frames", function()
  need(NS.party and NS.party.on, "party frames are off")
  local P = NS.party
  local miss = {}
  for _, id in ipairs({"partyplayer", "party1", "party2", "party3", "party4"}) do
    local f = P.frames[id]
    if not f then table.insert(miss, id)
    elseif f.GetAttribute and f:GetAttribute("unit") == nil then table.insert(miss, id .. " (no unit: the secure template didn't take)") end
  end
  if #miss > 0 then return "fail", "missing: " .. table.concat(miss, ", ") end
  local hid, found = {}, {}
  for _, n in ipairs(P.GAME) do
    if rawget(_G, n) then table.insert(found, n) end
    if NS.taken[n] then table.insert(hid, n) end
  end
  local range = NS.LK.fn("UnitInRange") and "yes" or "no"
  return "pass", string.format("game party frames found: %s; hidden: %s; state driver: %s; UnitInRange: %s; shows: %s",
    #found > 0 and table.concat(found, ", ") or "none", #hid > 0 and table.concat(hid, ", ") or "none",
    RegisterStateDriver and "yes" or "no", range, tostring(P.driver))
end)
add("auras", "Player, target, focus, party and raid buffs and debuffs", function()
  need(NS.uf and (NS.uf.on or NS.party.on or NS.raid.on), "unit frames are off")
  if NS.uf.on then
    for _, id in ipairs({"player","target","focus"}) do
      local f = NS.uf.frames[id]
      if not (f and f.auraRow and f.auraOpts.grid) then return "fail", "missing aura grid on " .. id end
    end
  end
  local modern = NS.api("UnitAuras", "GetAuraDataByIndex") and "yes" or "no"
  local old = NS.LK.fn("UnitAura") and "yes" or "no"
  if modern == "no" and old == "no" then return "fail", "no aura call in this client: frames show no buffs or debuffs" end
  local p = NS.party.frames.party1
  local n = p and p.auraCount or 0
  local dur = NS.api("UnitAuras", "GetAuraDuration") and "yes" or "no"
  local swipe = p and p.auraIcons and p.auraIcons[1] and p.auraIcons[1].cd and p.auraIcons[1].cd.SetCooldownFromDurationObject and "yes" or "no"
  return "pass", string.format("C_UnitAuras.GetAuraDataByIndex: %s; UnitAura: %s; GetAuraDuration: %s; duration swipe: %s; party1 shows %d; target shows %d",
    modern, old, dur, swipe, n, NS.uf.frames.target and NS.uf.frames.target.auraCount or 0)
end)
add("raid", "Raid frames", function()
  need(NS.raid and NS.raid.on, "raid frames are off")
  local R = NS.raid
  local bad = 0
  for _, f in ipairs(R.frames) do if f.GetAttribute and f:GetAttribute("unit") == nil then bad = bad + 1 end end
  if #R.frames ~= R.MAX or bad > 0 then return "fail", string.format("%d of %d buttons, %d without a unit (the secure template didn't take)", #R.frames, R.MAX, bad) end
  local hid, found = {}, {}
  for _, n in ipairs(R.GAME) do
    if rawget(_G, n) then table.insert(found, n) end
    if NS.taken[n] then table.insert(hid, n) end
  end
  local placed = 0
  if NS.LK.fn("GetRaidRosterInfo") then for i = 1, R.MAX do if NS.V(GetRaidRosterInfo, i) then placed = placed + 1 end end end
  return "pass", string.format("game raid frames found: %s; hidden: %s; GetRaidRosterInfo: %s; members in the roster now: %d",
    #found > 0 and table.concat(found, ", ") or "none", #hid > 0 and table.concat(hid, ", ") or "none",
    NS.LK.fn("GetRaidRosterInfo") and "yes" or "no", placed)
end)
add("specs", "Talent specs for Profiles > Talent specs", function()
  local PR = NS.profiles
  local specs = PR.specs()
  local names = {}
  for _, sp in ipairs(specs) do table.insert(names, sp[1] .. " " .. sp[2] .. (PR.specProfile(sp[1]) and (" -> " .. PR.specProfile(sp[1])) or "")) end
  local how = NS.LK.fn("GetNumSpecializations") and "specializations" or (NS.LK.fn("GetNumTalentGroups") and "talent groups" or "neither")
  need(#specs > 0, "one set of talents on this character (calls: " .. how .. ")")
  return "pass", string.format("calls: %s; specs: %s; in use: %s", how, table.concat(names, ", "), tostring(PR.activeSpec()))
end)
add("tooltips", "Tooltips", function()
  need(NS.tooltips and NS.tooltips.on, "tooltips are off")
  local T = NS.tooltips
  local dressed, plain = {}, {}
  for _, n in ipairs(T.TIPS) do
    local tt = rawget(_G, n)
    if tt then
      if T.cards[n] and NS.hiddenBits["tip:" .. n] then table.insert(dressed, n) else table.insert(plain, n) end
    end
  end
  if not T.cards.GameTooltip then return "fail", "GameTooltip wasn't restyled" end
  return "pass", string.format("restyled: %s; no border to fade (left as they are): %s; contents read by: %s; default place hooked: %s; health bar: %s",
    table.concat(dressed, ", "), #plain > 0 and table.concat(plain, ", ") or "none", tostring(T.how),
    rawget(_G, "GameTooltip_SetDefaultAnchor") and "yes" or "no", rawget(_G, "GameTooltipStatusBar") and "yes" or "no")
end)
add("chat", "Chat", function()
  need(NS.chat and NS.chat.on, "chat is off")
  local CH = NS.chat
  local n, faded, blank, muted, ghosts = 0, 0, 0, 0, 0
  for _ in pairs(CH.frames) do n = n + 1 end
  for k in pairs(NS.hiddenBits) do if k:sub(1, 5) == "chat:" then faded = faded + 1 end end
  for _ in pairs(CH.blanked) do blank = blank + 1 end
  for _ in pairs(CH.muted) do muted = muted + 1 end
  for _, g in pairs(CH.ghosts) do if g:IsShown() then ghosts = ghosts + 1 end end
  if n == 0 then return "fail", "no chat windows found (ChatFrame1 and on)" end
  local cf = CH.frames[1]
  local lines = cf and CH.lines(cf)
  local log, kept = CH.log(), 0
  if log then for _, t in pairs(log) do if type(t) == "table" then kept = kept + #t end end end
  if CH.stripFrame and not CH.plus then return "fail", "missing new chat tab button" end
  local grip = CH.cards[1] and CH.cards[1].grip
  if not (grip and grip:GetScript("OnDragStart") and grip:GetScript("OnDragStop")) then return "fail", "chat grip has no drag handlers" end
  local sz = type(BeautifulUIDB) == "table" and BeautifulUIDB.chatSize
  -- (1.44) what the chat is made of on this client, so a part of the game's that still shows can be named
  local parts = {}
  for _, k in ipairs({"ScrollBar", "ScrollToBottomButton", "buttonFrame", "Background", "FontStringContainer", "isDocked"}) do
    if cf and rawget(cf, k) ~= nil then table.insert(parts, k) end
  end
  for _, k in ipairs(CH.SIDE) do if rawget(_G, k) then table.insert(parts, k) end end
  if rawget(_G, "ChatFrame1ButtonFrame") then table.insert(parts, "ChatFrame1ButtonFrame") end
  if rawget(_G, "ChatFrame1ResizeButton") then table.insert(parts, "ChatFrame1ResizeButton") end
  -- (1.44.2) which windows count as docked, which is chosen, and where our tabs sit
  local docked, sel = {}, CH.selected()
  for i, f in pairs(CH.frames) do if CH.docked(i) then table.insert(docked, i .. (f == sel and "*" or "") .. (f:IsVisible() and "v" or "")) end end
  table.sort(docked)
  local st = CH.stripFrame
  table.insert(parts, string.format("docked (*chosen, v visible): %s; tab strip alpha %s, ours %s/%s over chat %s/%s; side %s; error: %s",
    table.concat(docked, " "), CH.gdm and tostring(CH.gdm:GetAlpha()) or "-", st and tostring(st:GetFrameStrata()) or "-",
    st and tostring(st:GetFrameLevel()) or "-", cf and tostring(cf:GetFrameStrata()) or "-", cf and tostring(cf:GetFrameLevel()) or "-",
    tostring(CH.seatSig), tostring(CH.err or "none")))
  return "pass", string.format("windows: %d; game art faded: %d, emptied: %d, buttons hidden: %d; our tabs over the game's: %s (%d shown); "
    .. "scroll range read: %s; lines kept for reload: %d; size kept: %s; message filter: %s; link clicks by: %s; lines readable for copying: %s; parts: %s",
    n, faded, blank, muted, CH.stripFrame and "yes" or "no (GeneralDockManager missing)", ghosts,
    cf and cf.GetMaxScrollRange and "yes" or "no", kept, type(sz) == "table" and (tostring(sz.w) .. "x" .. tostring(sz.h)) or "none",
    rawget(_G, "ChatFrame_AddMessageEventFilter") and "yes" or "no", tostring(CH.how), lines and tostring(#lines) or "no", table.concat(parts, ", "))
end)
add("nameplates", "Nameplates", function()
  need(NS.plates and NS.plates.on, "nameplates are off")
  local NP = NS.plates
  local get = NS.api("NamePlate", "GetNamePlateForUnit")
  if not get then return "fail", "C_NamePlate.GetNamePlateForUnit is missing: no plate can be found" end
  local shown, faded = 0, 0
  for _, f in pairs(NP.byUnit) do
    shown = shown + 1
    local uf = rawget(f.plate, "UnitFrame")
    if type(uf) == "table" and uf.GetAlpha and uf:GetAlpha() == 0 then faded = faded + 1 end
  end
  -- (1.40.2) what a plate is made of, so a part of the game's that still shows can be named
  local parts = {}
  for _, f in pairs(NP.byUnit) do
    local ok, kids = pcall(function() return {f.plate:GetChildren()} end)
    for _, k in ipairs(ok and kids or {}) do
      if k ~= f then
        local n = (k.GetName and k:GetName()) or (k.GetObjectType and k:GetObjectType()) or "?"
        table.insert(parts, string.format("%s %.1f", tostring(n), k.GetAlpha and (k:GetAlpha() or 1) or 1))
      end
    end
    break
  end
  -- (1.69) the game's own settings for the group plates it draws itself in dungeons and raids
  local game, off = {}, false
  for _, w in ipairs(NP.gameWants()) do
    local v = NP.gameGet(w[1], w[2], type(w[3]) == "string")
    if v ~= w[3] then off = true end
    table.insert(game, string.format("%s%s %s", w[1], w[2] and (":" .. w[2]) or "", v == nil and "missing" or v == w[3] and "ok" or "not taken"))
  end
  local ok, pw, ph = pcall(NS.api("NamePlate", "GetNamePlateSize") or error)
  return off and "warn" or "pass", string.format("game settings: %s; small bars in this instance: %s; game plate size: %s; game fonts ours: %d of %d; ", table.concat(game, ", "),
    NP.compact() and "yes" or "no", ok and string.format("%.0f x %.0f", pw or 0, ph or 0) or "?", NP.fontsSet or 0, #NP.FONTS) .. string.format("plates made: %d; on screen now: %d (game look faded on %d); GetNamePlates: %s; UnitThreatSituation: %s; GetSpecializationRole: %s; threat role now: %s; UnitClassification: %s; your class can purge: %s; one plate's game parts: %s",
    NP.count, shown, faded, NS.api("NamePlate", "GetNamePlates") and "yes" or "no", NS.LK.fn("UnitThreatSituation") and "yes" or "no",
    NS.LK.fn("GetSpecializationRole") and "yes" or "no", NP.role(), NS.LK.fn("UnitClassification") and "yes" or "no",
    NP.canPurge and (NP.canPurge() and "yes" or "no") or "?", #parts > 0 and table.concat(parts, ", ") or "none")
end)
add("skins", "Game windows", function()
  need(NS.skins and NS.skins.on, "game windows are off")
  local S = NS.skins
  local parts, missing = {}, {}
  for _, w in ipairs(S.WINDOWS) do
    local got = {}
    for _, name in ipairs(w.names) do
      local d = S.done[name]
      if d then table.insert(got, name .. " (" .. d.faded .. " art)") end
    end
    if #got > 0 then table.insert(parts, w.key .. ": " .. table.concat(got, ", "))
    elseif NS.get("skins", w.key) then table.insert(missing, w.key .. " (tried " .. table.concat(w.names, ", ") .. ")") end
  end
  if not S.done.CharacterFrame and NS.get("skins", "character") then return "fail", "CharacterFrame wasn't found" end
  -- (1.30.1) the character tabs: size and each texture's layer, so the tab look can be checked against Forever's
  local tabs = {}
  for i = 1, 6 do
    local t = rawget(_G, "CharacterFrameTab" .. i)
    if type(t) == "table" and t.GetWidth then
      local ls = {}
      if t.GetRegions then
        for _, r in ipairs({t:GetRegions()}) do
          if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then
            table.insert(ls, tostring(r.GetDrawLayer and r:GetDrawLayer() or "?") .. "=" .. tostring(NS.V(r.GetTexture, r) or "-"))
          end
        end
      end
      table.insert(tabs, string.format("%d %dx%d lvl %s [%s]", i, t:GetWidth() or 0, t:GetHeight() or 0,
        tostring(t.GetFrameLevel and t:GetFrameLevel()), table.concat(ls, " ")))
    end
  end
  -- (1.42) Forever's character window: which of its parts were found and dressed
  local cd = S.done.CharacterFrame
  if cd and cd.modeTabs and NS.get("skins", "character") and not NS.LK.inCombat() then
    for _, tab in ipairs(cd.modeTabs) do
      if tab:IsVisible() then
        local point, parent, edge = tab:GetPoint(1)
        if point ~= "TOPLEFT" or parent ~= CharacterFrame or edge ~= "BOTTOMLEFT" then
          return "warn", "a character tab moved away from the bottom edge"
        end
      end
    end
  end
  if cd and cd.parts then table.insert(parts, "character parts: " .. (#cd.parts > 0 and table.concat(cd.parts, ", ") or "none")) end
  -- (1.60.1) the Social windows: what was found and dressed in the friends list and Chat Channels, and any error
  for n, sd in pairs(S.done) do
    if n ~= "CharacterFrame" and sd.parts then table.insert(parts, n .. " parts: " .. (#sd.parts > 0 and table.concat(sd.parts, ", ") or "none") .. (sd.socialOk == false and " (failed, retried on open)" or "")) end
  end
  -- (1.60.5) the friends list as it is now: is it the frame we dressed, and are its border and buttons faded
  local ff = rawget(_G, "FriendsFrame")
  if type(ff) == "table" then
    local fd = S.done.FriendsFrame
    local ns, pc, cb = rawget(ff, "NineSlice"), rawget(ff, "PortraitContainer"), rawget(ff, "CloseButton")
    local add = rawget(_G, "FriendsFrameAddFriendButton")
    local al = function(o) return type(o) == "table" and o.GetAlpha and string.format("%.1f%s", o:GetAlpha() or -1, o.IsShown and (o:IsShown() and "" or " hidden") or "") or "none" end
    table.insert(parts, string.format("friends now: dressed %s, same frame %s, shown %s, border %s, portrait %s, close dressed %s, add friend %s (%s, Left %s)",
      tostring(fd ~= nil), tostring(fd and fd.frame == ff), tostring(ff:IsShown()), al(ns), al(pc), tostring(type(cb) == "table" and rawget(cb, "buiCard") ~= nil),
      type(add) == "table" and (rawget(add, "buiCard") and "dressed" or "plain") or "missing", type(add) == "table" and add.GetObjectType and add:GetObjectType() or "-",
      type(add) == "table" and type(rawget(add, "Left")) or "-"))
  end
  if S.errs then table.insert(parts, "social errors: " .. table.concat(S.errs, " | ")) end
  -- (1.41) the theme's picture behind the windows: how many have one, and how many show it now
  local SK, nb, shown = NS.skin, 0, 0
  for _, f in ipairs(SK.backs or {}) do nb = nb + 1; if f.backArt.art:IsShown() then shown = shown + 1 end end
  table.insert(parts, string.format("pictures behind windows: %d, showing %d (Game art %d, Other windows %s)", nb, shown, SK.level and SK.level() or -1, tostring(SK.backsOn and SK.backsOn())))
  return "pass", "restyled: " .. table.concat(parts, "; ") .. "; character tabs: " .. (#tabs > 0 and table.concat(tabs, "; ") or "none") .. "; frames left alone (not pictures): " .. (function() local o = {}; for k in pairs(S.skipped or {}) do table.insert(o, (k:gsub("^skin:[^:]*:[^:]*:", ""))) end; table.sort(o); return #o > 0 and table.concat(o, ", ") or "none" end)() .. "; not found yet (load-on-demand windows dress when opened): " .. (#missing > 0 and table.concat(missing, "; ") or "none")
end)
add("bags", "Bags", function()
  need(NS.bags and NS.bags.on, "bags are off")
  local B = NS.bags
  local free, total = B.freeSlots()
  local yes = function(v) return v and "yes" or "no" end
  local sorts = string.format("sort call: %s; bank sort: %s; sell junk: %s", yes(B.fn("Container", "SortBags")), yes(B.fn("Container", "SortBankBags")),
    NS.api("MerchantFrame", "SellAllJunkItems") and "the game's call" or (B.fn("Container", "UseContainerItem") and "one by one" or "no"))
  local nchars = 0
  for _ in pairs(B.inv()) do nchars = nchars + 1 end
  if B.mode == "restyle" then
    local n = 0
    for _ in pairs(B.slots) do n = n + 1 end
    return "warn", string.format("this client couldn't make the game's item buttons, so the game's one-bag window is restyled (the 1.7 way); one-bag setting: %s; slots dressed: %d; filled by: %s; free: %d of %d; %s",
      tostring(B.combined), n, tostring(B.how), free, total, sorts)
  end
  local hidden = {}
  for _, f in ipairs(B.windows()) do local name = f.GetName and f:GetName(); if name and NS.taken[name] then table.insert(hidden, name) end end
  if #hidden == 0 then return "fail", "no game bag window was found to take over (ContainerFrameCombinedBags, ContainerFrame1...)" end
  local bags = B.win.bags
  if bags and bags:IsShown() and B.small() and (bags.search:IsShown() or bags.freeTile or bags.reagTile) then
    return "fail", "compact bags still show search or empty slots"
  end
  local made = B.made or {}
  local btn = B.btns[0] and B.btns[0][1]
  local bagOf = btn and NS.V(function() return btn.GetBagID and btn:GetBagID() end)
  if btn and bagOf ~= 0 then return "fail", "the backpack's first item button doesn't know its bag (GetBagID says " .. tostring(bagOf) .. ")" end
  local bank = {}
  for _, b in ipairs(B.bankList()) do table.insert(bank, b .. "=" .. B.numSlots(b)) end
  local loud = {}
  for _, k in ipairs(B.LOUD or {}) do if btn and type(rawget(btn, k)) == "table" then table.insert(loud, k) end end
  local _, _, rf, rt = B.freeSlots()
  return "pass", string.format("our window; item buttons: %s (bank: %s); the game's windows hidden: %s; follows: %s; new items: %s; tooltips: %s; characters remembered: %d; free: %d of %d, reagent bag %s: %d of %d; bank bags (id=slots, by %s): %s; game glows hidden: %s; sidebar rows: %d; %s",
    tostring(made.bags), tostring(made.bank or "not made yet (visit a banker)"), table.concat(hidden, ", "), tostring(B.how),
    NS.api("NewItems", "IsNewItem") and "the game's flags" or "since you last closed your bags", tostring(B.tipHow), nchars, free, total,
    tostring(B.reagentBag()), rf, rt, tostring(B.bankHow), table.concat(bank, " "), #loud > 0 and table.concat(loud, ", ") or "none found", #(B.win.bags and B.win.bags.sideRows or {}), sorts)
end)
-- (1.60) equipment set strips: the Equipment Manager's sets read, and how many of your slots carry a strip
add("bagsets", "Equipment set colours in bags", function()
  local B = NS.bags
  need(B and B.on and B.readSets, "not in this build")
  local E = rawget(_G, "C_EquipmentSet")
  need(E and E.GetEquipmentSetIDs, "no Equipment Manager in this client")
  B.readSets()
  local names, pieces, marked = {}, 0, 0
  for _, set in ipairs(B.setList) do table.insert(names, set.name) end
  for _ in pairs(B.setsOf) do pieces = pieces + 1 end
  for _, row in pairs(B.btns or {}) do
    for _, btn in pairs(row) do if type(btn) == "table" and btn.bui and (btn.bui.setCount or 0) > 0 then marked = marked + 1 end end
  end
  if #names == 0 then return "pass", "no sets saved" end
  return "pass", string.format("%d sets (%s), %d distinct pieces; slots with a strip now: %d (open your bags first)", #names, table.concat(names, ", "), pieces, marked)
end)
add("bagsize", "Bag window size", function()
  local B = NS.bags
  need(B and B.on and B.grip and B.win and B.win.bags, "no resize grip in this build")
  local w = B.win.bags
  return w.grip and "pass" or "fail", string.format("grip: %s; slots across: %d (%s view); window %dx%d",
    w.grip and "yes" or "missing", B.cols(w), B.small() and "compact" or "full", math.floor(w:GetWidth() or 0), math.floor(w:GetHeight() or 0))
end)
add("questtracker", "Quest tracker", function()
  need(NS.quests and NS.quests.on, "the quest tracker is off")
  local Q = NS.quests
  local p1, rel = Q.shown():GetPoint(1)
  local mode = "the game's tracker"
  -- (1.31) our list by zone: which calls read the quest log, how many zones and rows it drew, and how a click opens a quest
  if Q.mode == "ours" then
    local zones, quests = 0, 0
    for _, z in ipairs(Q.read() or {}) do zones = zones + 1; quests = quests + #z.quests end
    mode = string.format("by zone (from %s: %d zones, %d quests, %d rows; opens with %s)", tostring(Q.src), zones, quests, Q.shownRows or 0,
      rawget(_G, "QuestLog_OpenToQuest") and "QuestLog_OpenToQuest" or rawget(_G, "QuestLogFrame") and "QuestLogFrame"
      or rawget(_G, "QuestMapFrame_OpenToQuestDetails") and "QuestMapFrame" or rawget(_G, "ToggleQuestLog") and "ToggleQuestLog" or "nothing found")
  elseif NS.get("questtracker", "grouped") then mode = "the game's tracker (no quest log this client lets us read)" end
  return "pass", string.format("%s; tracker: %s; art faded: %s; at our spot: %s; card: %s", mode,
    tostring(Q.name), NS.hiddenBits["quest:NineSlice"] and "border" or "no border found", tostring(rel == Q.spot), Q.card and "yes" or "no")
end)
-- (1.32) incoming heals, shields and boss frames: which of the game's calls this client has
add("heals", "Incoming heals and boss frames", function()
  need(NS.uf and NS.uf.on and NS.uf.bossFrames, "the unit frames are off")
  local inc, abs = rawget(_G, "UnitGetIncomingHeals") ~= nil, rawget(_G, "UnitGetTotalAbsorbs") ~= nil
  local f = NS.uf.frames.player
  local w = f and f.heal and f.heal.GetWidth and f.heal:GetWidth()
  return (inc or abs) and "pass" or "warn", string.format("incoming heals call: %s; shields call: %s; heal band width: %s; boss frames: %d (%s)",
    inc and "yes" or "no", abs and "yes" or "no", tostring(w), #NS.uf.bossFrames, NS.get("unitframes", "bosses") and "on" or "off")
end)
add("xpbars", "Experience, reputation and the pet", function()
  need(NS.bars and NS.bars.on and NS.bars.xp and NS.bars.xp.frames.xp, "the action bars are off")
  local X = NS.bars.xp
  local fac = X.faction()
  local fn = function(n) return NS.LK.fn(n) and "yes" or "no" end
  return "pass", string.format("experience shows: %s; reputation shows: %s; watched faction: %s; UnitXP: %s; GetXPExhaustion: %s; GetWatchedFactionInfo: %s; C_Reputation: %s; GetPetHappiness: %s; colour picker: %s",
    tostring(X.shows("xp")), tostring(X.shows("rep")), fac and "yes" or "none", fn("UnitXP"), fn("GetXPExhaustion"), fn("GetWatchedFactionInfo"),
    NS.api("Reputation", "GetWatchedFactionData") and "yes" or "no", fn("GetPetHappiness"),
    rawget(_G, "ColorPickerFrame") and (ColorPickerFrame.SetupColorPickerAndShow and "new" or "old") or "none")
end)
add("extras", "Cursor ring, raid tools and friends list", function()
  local fn = function(n) return NS.LK.fn(n) and "yes" or "no" end
  local R, RD, S = NS.reminders, NS.raid, NS.skins
  local mark = NS.raw(rawget(_G, "GetRaidTargetIndex"), "target")
  mark = NS.issecret(mark) and "hidden number" or tostring(mark or "none")
  local tf = NS.uf and NS.uf.frames and NS.uf.frames.target
  if tf then mark = mark .. (tf.mark:IsShown() and " (shown)" or " (not shown)") end
  return "pass", string.format("cursor ring: %s (GetCursorPosition: %s, GCD from %s); raid tools: %s, you lead: %s (SetRaidTarget: %s, floor markers: %s, your target's marker: %s, DoReadyCheck: %s, InitiateRolePoll: %s, leave: %s, countdown: %s, game's manager hidden: %s); friends rows hooked: %s (C_FriendList: %s)",
    tostring(NS.get("reminders", "cursor")), fn("GetCursorPosition"), NS.api("Spell", "GetSpellCooldown") and "C_Spell" or (NS.LK.fn("GetSpellCooldown") and "GetSpellCooldown" or "none"),
    RD and RD.tools and "built" or "no", RD and RD.leads and tostring(RD.leads()) or "?", fn("SetRaidTarget"), RD and RD.floorReady() and "yes" or "no", mark, fn("DoReadyCheck"), fn("InitiateRolePoll"),
    NS.api("PartyInfo", "LeaveParty") and "C_PartyInfo" or fn("LeaveParty"),
    NS.api("PartyInfo", "DoCountdown") and "the game's" or "chat", NS.taken and NS.taken.CompactRaidFrameManager and "yes" or "no", S and S.friendsHooked and "yes" or "no", NS.api("FriendList", "GetFriendInfoByIndex") and "yes" or "no")
end)
-- (1.60) your buffs and debuffs: the game's secure header or our plain icons, what's showing, the game's frames hidden
add("playerauras", "Your buffs and debuffs", function()
  need(NS.auras and NS.auras.on, "buffs and debuffs are off")
  local A = NS.auras
  local b, d = A.frames.buffs, A.frames.debuffs
  local first = b and b.kids and b.kids[1]
  local scans = NS.uf.combatScans
  local paths = NS.uf.combatPaths
  local summary = {}
  for _, unit in ipairs({"player", "target", "focus"}) do
    summary[#summary+1] = unit .. " " .. (scans[unit .. "HELPFUL"] or "-") .. "/" .. (scans[unit .. "HARMFUL"] or "-")
      .. " [" .. (paths[unit .. "HELPFUL"] or "-") .. "/" .. (paths[unit .. "HARMFUL"] or "-") .. "]"
  end
  summary[#summary+1] = A.nativeCombat and "native combat rows" or "custom combat rows"
  return (b and d) and "pass" or "fail", table.concat(summary, ", ") .. " (last combat scans, buffs/debuffs). " .. string.format("mode: %s; buffs showing: %d; debuffs showing: %d; buff 1 index %s filter %s; managed game frames: %s; GetAuraDuration: %s; GetAuraApplicationDisplayCount: %s; GetWeaponEnchantInfo: %s",
    A.secure and "secure header (right-click cancels)" or "plain icons (no right-click)", #A.shownOf("buffs"), #A.shownOf("debuffs"),
    tostring(first and first.aIndex), tostring(first and first.aFilter), #A.hidden > 0 and table.concat(A.hidden, ", ") or "none found",
    NS.api("UnitAuras", "GetAuraDuration") and "yes" or "no", NS.api("UnitAuras", "GetAuraApplicationDisplayCount") and "yes" or "no",
    NS.LK.fn("GetWeaponEnchantInfo") and "yes" or "no")
end)
add("meter", "Combat meters", function()
  need(NS.meter and NS.meter.frame, "combat meters are off")
  local sessions = NS.api("DamageMeter", "GetCombatSessionFromType")
  if not sessions then return "warn", "Damage and healing sessions are unavailable." end
  if not UnitDetailedThreatSituation then return "warn", "Detailed target threat is unavailable." end
  return "pass", "Combat sessions and target threat are available."
end)

add("reminders", "Buff reminders", function()
  need(NS.reminders and NS.reminders.on, "buff reminders are off")
  local R = NS.reminders
  local _, token = NS.V(UnitClass, "player")
  local known = {}
  for _, g in ipairs(R.CLASS[token or ""] or {}) do
    for _, id in ipairs(g[2]) do if R.knows(id) then table.insert(known, (R.spellName(id) or ("?" .. id))) end end
  end
  local names = {}
  for _, m in ipairs(R.shown) do table.insert(names, m[1]) end
  local on = {}
  for n in pairs((R.buffs())) do if #on < 12 then table.insert(on, n) end end
  return "pass", string.format("class: %s; stance on: %s; buffs on you: %s; buffs known for reminders: %s; missing now: %s; spell names by: %s; known spells by: %s; weapon enchant call: %s",
    tostring(token), R.formOn and (R.formOn() and "yes" or "no") or "?", #on > 0 and table.concat(on, ", ") or "none", #known > 0 and table.concat(known, ", ") or "none", #names > 0 and table.concat(names, ", ") or "nothing",
    NS.api("Spell", "GetSpellName") and "C_Spell" or (rawget(_G, "GetSpellInfo") and "GetSpellInfo" or "none"),
    rawget(_G, "IsPlayerSpell") and "IsPlayerSpell" or (rawget(_G, "IsSpellKnown") and "IsSpellKnown" or "none"), rawget(_G, "GetWeaponEnchantInfo") and "yes" or "no")
end)
-- the plan's decision on a cooldown viewer: build it only if Forever has the game's own viewer to restyle
add("cooldownviewer", "The game's cooldown viewer (for a later release)", function()
  local found = {}
  for _, n in ipairs({"EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer", "CooldownViewerSettings"}) do
    if rawget(_G, n) then table.insert(found, n) end
  end
  local api = rawget(_G, "C_CooldownViewer") and "C_CooldownViewer" or nil
  need(#found > 0 or api, "this client has no cooldown viewer: the Cooldown viewer part stays off the plan")
  return "pass", "frames: " .. (#found > 0 and table.concat(found, ", ") or "none") .. "; API: " .. tostring(api)
end)
add("actionbars", "Action bars", function()
  need(NS.bars and NS.bars.on, "action bars are off")
  local AB = NS.bars
  local parts, empty = {}, {}
  for _, d in ipairs(AB.DEF) do
    local n = #(d.buttons or {})
    local shown, cols, rows = AB.shape(d)
    table.insert(parts, d.id .. " " .. n .. "/" .. d.n .. " (" .. shown .. " in " .. rows .. "x" .. cols .. ")")
    if n == 0 and (d.id == "bar1") then table.insert(empty, d.id) end
  end
  if #empty > 0 then return "fail", "no buttons found for the main bar (ActionButton1 to 12)" end
  local wrong = 0
  for b, d in pairs(AB.mine) do local p = b:GetParent(); if p ~= d.holder and p ~= d.spare then wrong = wrong + 1 end end
  local drifted = 0
  for _, d in ipairs(AB.DEF) do if d.holder then drifted = drifted + AB.drifted(d) end end
  local misfit, leaks = 0, 0
  for b in pairs(AB.mine) do
    for _, key in ipairs(AB.EQUIP_ART) do
      local t = AB.part(b, key)
      if type(t) == "table" and t:IsShown() and t:GetAlpha() > 0 then leaks = leaks + 1 end
    end
  end
  if AB.misfit then for b in pairs(AB.mine) do misfit = misfit + AB.misfit(b) end end
  local shownByGame = {}
  for _, d in ipairs(AB.DEF) do if d.extra and AB.gameShown[d.id] then table.insert(shownByGame, d.id) end end
  local info = string.format("buttons: %s; game bits hidden: %s; extra bars the game showed: %s; client: %s; keybind hook: %s; " ..
    "buttons outside our bars: %d; taken back from the game: %d buttons, %d bars; out of place now: %d, put back after a change: %d; " ..
    "lit/checked looks off the square: %d; visible native equipped layers: %d",
    table.concat(parts, ", "), #(AB.hidden or {}) > 0 and table.concat(AB.hidden, ", ") or "none",
    #shownByGame > 0 and table.concat(shownByGame, ", ") or "none",
    AB.modern() and "micro menu in its own frame" or "micro menu on the main bar", tostring(AB.hookedBy or "none"), wrong,
    AB.movedBack or 0, AB.reHidden or 0, drifted, AB.drift or 0, misfit, leaks)
  if leaks > 0 then return "warn", info end
  local still = AB.stillShown()
  if #still > 0 then return "fail", "the game's action bars still on screen: " .. table.concat(still, ", ") .. "; " .. info end
  return "pass", info
end)
add("minimap", "Minimap", function()
  need(NS.minimap and NS.minimap.on, "the minimap is off")
  local MM = NS.minimap
  local keep = {}
  for _, k in ipairs(MM.KEEP) do if type(MM.find(k[1])) == "table" then table.insert(keep, type(k[1]) == "string" and k[1] or table.concat(k[1], ".")) end end
  local parent = Minimap:GetParent()
  if parent ~= MM.holder then return "fail", "the map isn't in Beautiful UI's card (another addon may have moved it)" end
  -- (1.33.1) the zone name over the map, our coordinates, and the game's coordinate texts hidden
  local h = MM.holder
  local zoneOver = h.top and h.top:GetFrameLevel() > (Minimap:GetFrameLevel() or 0)
  return "pass", string.format("decorations hidden: %d; game buttons kept: %s; addon buttons gathered: %d; zone name over the map: %s (\"%s\"); coordinates: \"%s\"; game coordinate texts hidden: %d; another addon's coordinates in: %s; the game's addon menu: %s",
    MM.found or 0, #keep > 0 and table.concat(keep, ", ") or "none found", #MM.gathered, tostring(zoneOver),
    tostring(h.zone and h.zone:GetText() or ""), tostring(h.coords and h.coords:GetText() or ""), MM.gameCoords or 0, tostring(MM.otherCoords or "none"), MM.compartment() and "beside the calendar" or "none (the + button instead)")
end)
add("infobar", "Info bar", function()
  need(NS.infobar and NS.infobar.on, "the info bar is off")
  local IB = NS.infobar
  local lo = IB.durability()
  return "pass", string.format("launcher library: %s; launchers: %d (%d shown); lowest durability: %s",
    IB.ldb() and "yes" or "no", #IB.icons, IB.iconsShown or 0, lo and (lo .. "%") or "nothing wears")
end)
add("mover", "Move-frames mode", function()
  local MV = NS.mover
  local noPos = {}
  for _, e in ipairs(MV.list) do if not MV.locked(e) and not MV.posOf(e.id) then table.insert(noPos, e.id) end end
  if #noPos > 0 then return "fail", "no place for: " .. table.concat(noPos, ", ") end
  local pins = 0
  for _, e in ipairs(MV.list) do if MV.pinOf and MV.pinOf(e.id) then pins = pins + 1 end end
  return "pass", string.format("%d frames can move; layout %s; pinned: %d; hide rules can read: mounted %s, resting %s, group %s, instance %s",
    #MV.list, tostring(NS.get("quick", "preset")), pins, NS.LK.fn("IsMounted") and "yes" or "no", NS.LK.fn("IsResting") and "yes" or "no",
    (NS.LK.fn("IsInGroup") or NS.LK.fn("GetNumGroupMembers")) and "yes" or "no", NS.LK.fn("IsInInstance") and "yes" or "no")
end)
add("window", "The settings window and every page", function()
  local UI = NS.ui
  local ok, err = pcall(UI.build)
  if not ok then return "fail", tostring(err) end
  local bad = {}
  for _, k in ipairs(UI.order) do if UI.pages[k].failed then table.insert(bad, k .. ": " .. UI.pages[k].failed) end end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", #UI.order .. " pages build"
end)
-- (1.74) each link box shows its whole address, and the window goes back to how it was
add("feedback", "Comment, Report issue and the feedback window", function()
  local FB, UI = NS.feedback, NS.ui
  need(FB and FB.link, "no feedback links in this build")
  need(not (FB.box and FB.box:IsShown()), "the link box is open: close it and run the self-check again")
  UI.build()
  if not (UI.comment and UI.issue) then return "fail", "no Comment or Report issue button in the settings window" end
  local bad = {}
  for _, k in ipairs({"comment", "issue", "academy", "goblin"}) do
    local f = FB.link(k)
    local shown = f.edit:GetText()
    f:Hide()
    if shown ~= FB.LINKS[k].url then table.insert(bad, k .. " shows " .. tostring(shown)) end
  end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  local have = {}
  for _, a in ipairs(FB.ADDONS) do table.insert(have, a[1] .. (FB.installed(a[1]) and " installed" or " not installed")) end
  local inv = NS.DB().invite
  return "pass", "4 addresses; " .. table.concat(have, ", ") .. "; invitation " .. (inv and (inv.done and "shown" or "waiting") or "not yet")
end)
add("api-v1", "The public API for Leon's other addons", function()
  local look = BeautifulUI.API.v1.GetLook("selfcheck")
  if type(look) ~= "table" or not look.theme then return "fail", "GetLook gave nothing" end
  return "pass", string.format("theme %s (%s), edges %s", look.theme, look.name, look.edges)
end)
