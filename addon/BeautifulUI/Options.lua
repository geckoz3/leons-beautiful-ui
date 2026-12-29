-- Leon's Beautiful UI: the settings window (/bui). Pages: Quick (layout, scale, which modules are
-- on), Look, Unit frames, Party and raid, Action bars, Minimap and info bar, Tooltips and chat, Nameplates, Windows and quests, Bags, Reminders, Profiles (with talent specs and sharing),
-- Guide. Undo in the header takes back the last change (NS.undo). Every control comes from the settings list (Settings.lua): each page shows a
-- few cards, each card at most 8 choices, the rest behind the card's More, and a Reset for the card.
-- The window is built the first time it opens (LeonKit's window), so it costs nothing until then.
local _, NS = ...
NS = NS or {}
local L = NS.L
local O = {}
NS.options = O

local UI = NS.LK.window(NS, {frameName = "BeautifulUIFrame", W = 960, H = 680, SIDE = 196,
  hint = "/bui help for commands. Drag the header to move this window.",
  pos = function() return NS.DB().win.pos end, savePos = function(p) NS.DB().win.pos = p end,
  buttons = {
    {"Move frames", "Drag, nudge and click your frames to place them (/bui move).", function() NS.mover.unlock() end, true, w = 120},
    {"Reload UI", "Some changes (theme, edges, font, modules on or off) apply after a reload.", function() if ReloadUI then ReloadUI() end end, false, w = 100},
    {"Undo", "Take back your last change: a setting, a layout, a frame move (/bui undo).", function() NS.undo.undo(); O.syncControls() end, false, w = 80},
    -- (1.28) switch profile in one click: a menu of your profiles under the button
    {"Profile", "Switch this character to another profile. Profiles makes, copies and shares them.", function() O.profileMenu() end, false, w = 150},
  },
  status = function()
    O.syncUndo()
    O.syncProfileBtn()
    if NS.undo.msg then return string.format(L["Undone: %s"], NS.undo.msg) .. (NS.reloadWanted and (NS.C.gold .. "  " .. L["Some changes apply after Reload UI."] .. "|r") or "") end
    if NS.reloadWanted then return NS.C.gold .. L["Some changes apply after Reload UI."] .. "|r" end
    return string.format(L["Profile: %s"], NS.profileName())
  end,
})
function O.syncProfileBtn()
  local b = UI.headBtns and UI.headBtns[4]
  if b then b:SetLabel(NS.profileName() .. "  v") end
end
function O.profileMenu()
  local b = UI.headBtns and UI.headBtns[4]
  if not b then return end
  local opts = {}
  for _, name in ipairs(NS.profiles.names()) do table.insert(opts, {name, name}) end
  NS.kit.menu(b, opts, NS.profileName(), function(name)
    if name ~= NS.profileName() then
      NS.profiles.use(name)
      NS.say(string.format(L["Profile: %s"], name))
    end
    O.syncAll()
  end)
end
-- the header's Undo: usable while there's something to undo, and its tip names the step
function O.syncUndo()
  local b = UI.headBtns and UI.headBtns[3]
  if not b then return end
  local top = NS.undo.top()
  b:SetUsable(top ~= nil, L["Nothing to undo."])
  b.tip = top and string.format(L["Undo: %s"], top.label or "") or L["Take back your last change: a setting, a layout, a frame move (/bui undo)."]
end
NS.on("BUI_UNDO", function() if UI.frame and UI.frame:IsShown() then UI.status() end end)

-- a short note under each card's heading
O.NOTES = {
  ["Layout"] = "Pick a layout, then fine-tune it in move-frames mode.",
  ["Modules"] = "What Beautiful UI draws. Turning one on or off applies after Reload UI, and the game's own frame comes back when it's off.",
  ["Look"] = "Shared by every part of Beautiful UI.",
  ["Example"] = "Your Edges, Font, Bars, Cards and Depth on a sample, before Reload UI puts them on your frames. The theme's colours come with the reload.",
  ["Frames"] = "Player, target, focus, pet and target of target. Dimmed effect icons show the last known buffs and debuffs.",
  ["Party"] = "Your group's frames: one block you move as one in move-frames mode.",
  ["Health and range"] = "What each party and raid member's bars show.",
  ["Raid"] = "Your raid's frames, group by group: one block you move as one in move-frames mode.",
  ["Tooltips"] = "The game's tooltips in Beautiful UI's look. Move their spot in move-frames mode.",
  ["Nameplates"] = "Shift+V toggles friendly plates in WoW. V also controls whether Beautiful UI shows plates.",
  ["Game windows"] = "Choose which windows to style. Each switch takes effect immediately.",
  ["Quest tracker"] = "The list of quests you follow, on a card at a spot of its own.",
  ["Buffs and debuffs"] = "With Always or In combat selected, WoW shows its own rows during combat. Your custom rows return afterward.",
  ["Buff reminders"] = "Icons for what's missing from you, out of a fight. Move the row in move-frames mode.",
  ["Bags"] = "Search, sort or switch to compact view in the header. Right-click food and drinks outside combat.",
  ["Slots"] = "What each slot shows: item level, upgrade arrows, quality edges and faded junk.",
  ["Threat and casts"] = "What a plate shows in a fight.",
  ["Chat"] = "General includes conversations from focused tabs. Click the count at the end of the row to see hidden tabs. Use + to create tabs.",
  ["Talent specs"] = "A profile for each talent spec: changing spec switches to it.",
  ["Bars"] = "Health, power and cast bars.",
  ["Minimap"] = "Hover over map markers for details. Use the mouse wheel to zoom.",
  ["Info bar"] = "Time, gold, durability and your addons' buttons.",
  ["Profiles"] = "A profile is a whole layout: your settings and where your frames sit.",
  ["Move frames"] = "Drag frames where you want them. Your moves are saved in the profile.",

  ["Combat meters"] = "Choose a fight on the meter. Clear resets all fights. After combat, click a player for spell details and sample comparisons.",
  ["Action bars"] = "Move bars, menu shortcuts and bags in Move frames. This module replaces WoW's experience and reputation bars.",
  ["Buttons"] = "What each button shows, and when the bars show.",
  ["Each bar"] = "Pick a bar by its number, the same as the game's Action bar 1 to 8: whether it shows, its scale and its shape. A bar's box in move-frames mode has the same settings.",
  ["Share"] = "Copy this profile as text to share it, or paste someone's string to use their layout.",
}

-- ---------------------------------------------------------------- controls from the settings list
local function tipOn(frame, title, text)
  frame:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
O.tipOn = tipOn
-- (1.35) the game's colour picker: pick(r, g, b) as the colour changes, and with the old colour on Cancel
function O.pickColour(r, g, b, pick)
  local cp = rawget(_G, "ColorPickerFrame")
  if not cp then return false end
  local function now() local nr, ng, nb = cp:GetColorRGB(); if nr then pick(nr, ng, nb) end end
  local function cancel() pick(r, g, b) end
  if cp.SetupColorPickerAndShow then
    return pcall(cp.SetupColorPickerAndShow, cp, {r = r, g = g, b = b, hasOpacity = false, swatchFunc = now, cancelFunc = cancel})
  end
  cp.func, cp.cancelFunc, cp.hasOpacity, cp.previousValues = now, cancel, false, {r, g, b}
  if cp.SetColorRGB then cp:SetColorRGB(r, g, b) end
  if ShowUIPanel then ShowUIPanel(cp) else cp:Show() end
  return true
end
-- a setting's control in parent at (x, y), w wide; returns the y under it and the control (with :Sync())
function O.control(parent, K, d, x, y, w)
  local get = function() return NS.get(d.mod, d.key) end
  local set = function(v) if d.apply then d.apply(v) else NS.set(d.mod, d.key, v) end; O.syncAll() end
  local label = L[d.label] .. ((d.reload and NS.C.grey .. "  " .. L["(after Reload UI)"] .. "|r") or "")
  local tip = d.tip and L[d.tip] or nil
  local c
  if d.kind == "toggle" then
    c = K.toggle(parent, label, get, set)
    c:SetPoint("TOPLEFT", x, y)
    c:SetWidth(w)
    if c.t then c.t:SetPoint("RIGHT", c, "RIGHT", 0, 0) end -- a long label stays inside the card
    tipOn(c, L[d.label], tip)
    return y - 26, c
  end
  local lab = K.label(parent, L[d.label])
  lab:SetPoint("TOPLEFT", x, y)
  if d.reload then
    local r = K.text(parent, 10, K.C.mute); r:SetPoint("LEFT", lab, "RIGHT", 6, 0); r:SetText(L["(after Reload UI)"])
  end
  local hover = CreateFrame("Frame", nil, parent)
  hover:SetPoint("TOPLEFT", x, y + 2); hover:SetSize(w, 14)
  hover:EnableMouse(true)
  tipOn(hover, L[d.label], tip)
  y = y - 16
  local SK = NS.skin
  if d.kind == "choice" then
    local opts = {}
    for _, o in ipairs(d.choices) do table.insert(opts, {o[1], L[o[2]], o[3] and L[o[3]] or nil}) end
    if #opts <= 4 then
      local bw = math.min(96, math.floor((w - 6 * (#opts - 1)) / #opts))
      c = K.seg(parent, opts, get, set, bw)
    else c = K.dropdown(parent, math.min(w, 220), opts, get, set) end
    c:SetPoint("TOPLEFT", x, y)
    return y - 32, c
  elseif d.kind == "swatches" then
    -- (1.35) two colour squares per bar (left end, right end); a click opens the game's colour picker
    c = CreateFrame("Frame", nil, parent)
    c.parts = {}
    for i, o in ipairs(d.choices) do
      local key = o[1]
      local rowY = -(i - 1) * 24
      local t = K.text(c, 12, K.C.text); t:SetPoint("TOPLEFT", 0, rowY - 4); t:SetText(L[o[2]])
      for e = 0, 1 do
        local sw = CreateFrame("Button", nil, c)
        sw:SetSize(34, 18); sw:SetPoint("TOPLEFT", 110 + e * 42, rowY)
        K.dress(sw, K.C.deep, 1, K.C.edge, 4)
        sw.fill = sw:CreateTexture(nil, "ARTWORK"); sw.fill:SetPoint("TOPLEFT", 3, -3); sw.fill:SetPoint("BOTTOMRIGHT", -3, 3)
        sw.key, sw.at = key, e * 3
        function sw:Sync()
          local col = NS.uf and NS.uf.swatch and NS.uf.swatch(self.key) or {1, 1, 1, 1, 1, 1}
          self.fill:SetColorTexture(col[self.at + 1], col[self.at + 2], col[self.at + 3], 1)
        end
        sw:SetScript("OnClick", function(self)
          local col = NS.uf.swatch(self.key)
          O.pickColour(col[self.at + 1], col[self.at + 2], col[self.at + 3], function(r, g, b)
            local all = NS.LK.copy(get() or {})
            local cur = {unpack(NS.uf.swatch(self.key))}
            cur[self.at + 1], cur[self.at + 2], cur[self.at + 3] = r, g, b
            all[self.key] = cur
            if not NS.uf.own() then NS.set("unitframes", "color", "own") end
            set(all)
          end)
        end)
        tipOn(sw, L[o[2]], tip)
        sw:Sync()
        table.insert(c.parts, sw)
      end
    end
    c:SetSize(w, #d.choices * 24)
    function c:Sync() for _, t in ipairs(self.parts) do t:Sync() end end
    c:SetPoint("TOPLEFT", x, y)
    return y - #d.choices * 24 - 6, c
  elseif d.kind == "flags" then
    -- (1.34) several rules at once: a toggle each, two to a row; the value is their sum
    c = CreateFrame("Frame", nil, parent)
    c.parts = {}
    local half = math.floor(w / 2)
    for i, o in ipairs(d.choices) do
      local bit = o[1]
      local has = function() return NS.fader.has(get(), bit) end
      local t = K.toggle(c, L[o[2]], has, function(on)
        local v = get() or 0
        if on and not has() then v = v + bit elseif not on and has() then v = v - bit end
        set(v)
      end)
      t:SetPoint("TOPLEFT", ((i - 1) % 2) * half, -math.floor((i - 1) / 2) * 24)
      t:SetWidth(half - 6)
      if t.t then t.t:SetPoint("RIGHT", t, "RIGHT", 0, 0) end
      tipOn(t, L[o[2]], o[3] and L[o[3]] or tip)
      table.insert(c.parts, t)
    end
    local rows = math.ceil(#d.choices / 2)
    c:SetSize(w, rows * 24)
    function c:Sync() for _, t in ipairs(self.parts) do t:Sync() end end
    c:SetPoint("TOPLEFT", x, y)
    return y - rows * 24 - 6, c
  elseif d.kind == "shapes" then
    -- (1.37) one bar at a time: pick it, then its buttons, rows and columns (rows and columns follow each other);
    -- (1.39) and whether it shows and its button size, its own or the Action bars card's
    -- (1.41.1) tabs for the bars (Action bar 1 to 8, stance, pet) instead of a dropdown; from a bar's own box in
    -- move-frames mode the card is that bar's alone (d.pick), with no tabs
    local AB = NS.bars
    c = CreateFrame("Frame", nil, parent)
    c.pick, c.parts = d.pick or "bar1", {}
    local function shape() return AB.shape(AB.byId[c.pick]) end
    local function put(n, cols, on, size, down)
      local all = NS.LK.copy(get() or {})
      local b = AB.byId[c.pick]
      local o = all[c.pick] or {}
      if on == nil then on = o[3] elseif on == "same" then on = nil end
      if down == nil then down = o[5] end
      if down == (b.side == true) then down = nil end
      if size == nil then size = o[4] elseif size == "same" then size = nil end
      n = math.max(1, math.min(b.n, n)); cols = math.max(1, math.min(n, cols))
      if n == b.n and cols == (b.side and 1 or b.n) and on == nil and size == nil and down == nil then all[c.pick] = nil
      else all[c.pick] = {n, cols, on, size, down} end
      set(next(all) and all or nil)
    end
    local function own() return AB.own(AB.byId[c.pick]) or {} end
    local top = 0
    c.title = false
    if not d.pick then
      local nums, more = {}, {}
      for i, b in ipairs(AB.DEF) do
        if i <= 8 then table.insert(nums, {b.id, tostring(i), L[b.label]}) else table.insert(more, {b.id, L[b.label]}) end
      end
      local bw = math.max(24, math.floor((math.min(w, 330) + 6) / 8) - 6)
      local pickIt = function(v) c.pick = v; c:Sync() end
      local t1 = K.seg(c, nums, function() return c.pick end, pickIt, bw)
      t1:SetPoint("TOPLEFT", 0, 0)
      local t2 = K.seg(c, more, function() return c.pick end, pickIt, math.floor((bw + 6) * 4 - 6))
      t2:SetPoint("TOPLEFT", 0, -28)
      table.insert(c.parts, t1); table.insert(c.parts, t2)
      c.title = K.text(c, 13, K.C.line); c.title:SetPoint("TOPLEFT", 0, -58)
      top = -80
    end
    local function nc() local n, cols = shape(); return n, cols end
    local show = K.toggle(c, L["Show this bar"], function() return AB.wanted(AB.byId[c.pick]) end,
      function(v) local n, cols = nc(); put(n, cols, v and true or false) end)
    show:SetPoint("TOPLEFT", 0, top); show:SetWidth(w)
    tipOn(show, L["Show this bar"], L["On or off for this bar. Out of the box bars 1 and 2 show, the side bars 4 and 5, bars 6 to 8 when the game had them on, and the stance and pet bars."])
    table.insert(c.parts, show)
    local order = K.toggle(c, L["Fill down columns"], function() return AB.downFirst(AB.byId[c.pick]) end,
      function(v) local n, cols = nc(); put(n, cols, nil, nil, v) end)
    order:SetPoint("TOPLEFT", 0, top - 28); order:SetWidth(w)
    tipOn(order, L["Fill down columns"], L["Fill each column from top to bottom before moving right. Turn off to fill across rows. Keybinds stay with their buttons."])
    table.insert(c.parts, order)
    top = top - 28
    -- (1.47.0) the bar's scale, in place of its Small/Medium/Large; from a bar's own box the card's Scale slider does it
    local sz = false
    if d.pick then top = top + 28
    else
      local wait
      local function apply() if wait then local v = wait; wait = nil; NS.mover.scaleSet(c.pick, v / 100) end end
      local sl = K.text(c, 12, K.C.text); sl:SetPoint("TOPLEFT", 0, top - 36); sl:SetText(L["Scale"])
      sz = K.slider(c, math.max(120, math.min(w, 300) - 80), 50, 200, 5, function() return math.floor(NS.ownScale(c.pick) * 100 + 0.5) end,
        function(v)
          local first = wait == nil
          wait = v
          if first then NS.LK.later(0.3, function() if not sz.held then apply() end end) end
        end, function(v) return v .. "%" end)
      sz:SetPoint("TOPLEFT", 80, top - 34)
      sz.held = false
      if sz.slider and sz.slider.HookScript then
        sz.slider:HookScript("OnMouseDown", function() sz.held = true end)
        sz.slider:HookScript("OnMouseUp", function() sz.held = false; apply(); sz:Sync() end)
      end
      local sync = sz.Sync
      function sz:Sync() if self.held or wait ~= nil then return end; sync(self) end
      tipOn(sz, L["Scale"], L["Scale this bar and its buttons together. 100% uses the layout's original size."])
      table.insert(c.parts, sz)
    end
    local rows = {
      {"Buttons", function() local n = shape(); return n end, function(v) local _, cols = shape(); put(v, cols) end},
      {"Rows", function() local _, _, r = shape(); return r end, function(v) local n = shape(); put(n, math.ceil(n / v)) end},
      {"Columns", function() local _, cols = shape(); return cols end, function(v) local n = shape(); put(n, v) end},
    }
    -- (1.41.1) a slider being dragged changes the bar once the drag rests a moment or ends, never at every step, and
    -- it isn't moved back under the mouse while you drag it (Rows can only take values that divide the buttons)
    c.wait = {}
    local function apply(i)
      local v = c.wait[i]
      if v == nil then return end
      c.wait[i] = nil
      if v ~= rows[i][2]() then rows[i][3](v) end
    end
    for i, r in ipairs(rows) do
      local t = K.text(c, 12, K.C.text); t:SetPoint("TOPLEFT", 0, top - 64 - (i - 1) * 28); t:SetText(L[r[1]])
      local sl
      sl = K.slider(c, math.max(120, math.min(w, 300) - 80), 1, 12, 1, r[2], function(v)
        local first = c.wait[i] == nil
        c.wait[i] = v
        if first then NS.LK.later(0.25, function() if not sl.held then apply(i) end end) end
      end)
      sl:SetPoint("TOPLEFT", 80, top - 62 - (i - 1) * 28)
      sl.held = false
      local inner = sl.slider
      if inner and inner.HookScript then
        inner:HookScript("OnMouseDown", function() sl.held = true end)
        inner:HookScript("OnMouseUp", function() sl.held = false; apply(i); sl:Sync() end)
      end
      local sync = sl.Sync
      function sl:Sync() if self.held or c.wait[i] ~= nil then return end; sync(self) end
      tipOn(sl, L[r[1]], tip)
      table.insert(c.parts, sl)
    end
    c.top = top
    c:SetSize(w, -top + 64 + #rows * 28)
    function c:Sync()
      if rawget(self, "title") then self.title:SetText(L[AB.byId[self.pick].label]) end
      for _, p in ipairs(self.parts) do p:Sync() end
    end
    c.rows, c.show, c.sizes = rows, show, sz
    c:Sync()
    c:SetPoint("TOPLEFT", x, y)
    return y + top - 64 - #rows * 28 - 4, c
  elseif d.kind == "slider" then
    c = K.slider(parent, math.min(w, 300), d.lo, d.hi, d.step, get, set, d.fmt)
    c:SetPoint("TOPLEFT", x, y - 2)
    return y - 30, c
  elseif d.kind == "theme" then
    c = SK.dropBtn(parent, math.min(w, 260), 26)
    c:SetPoint("TOPLEFT", x, y)
    function c:Sync()
      local cur = NS.look().theme
      local t = NS.themeOf(NS.themeKey())
      self:Pick(t)
      if cur == "class" or cur == nil then self:SetLabel(L["Your class"] .. " (" .. t[2] .. ")") end
    end
    c:SetScript("OnClick", function(self)
      local old = NS.look().theme
      SK.openThemeMenu(self, function()
        if NS.look().theme ~= old then NS.undo.lookChanged("theme", old, L[d.label]); old = NS.look().theme end
        NS.reloadWanted = true; NS.emit("BUI_SET", "look", "theme", NS.look().theme); O.syncAll()
      end)
    end)
    c:Sync()
    return y - 34, c
  elseif d.kind == "picture" then
    c = SK.dropBtn(parent, math.min(w, 260), 26)
    c:SetPoint("TOPLEFT", x, y)
    function c:Sync() self:PickArt(NS.themeKey()) end
    c:SetScript("OnClick", function(self)
      local old = NS.LK.copy(NS.look().artPick)
      SK.openPicMenu(self, NS.themeKey(), function()
        NS.undo.lookChanged("artPick", old, L[d.label]); old = NS.LK.copy(NS.look().artPick)
        O.syncAll()
      end)
    end)
    c:Sync()
    return y - 34, c
  end
  return y, nil
end
O.live = {}
-- several settings, one under another; returns the y under them
function O.controls(parent, K, defs, x, y, w)
  for _, d in ipairs(defs) do
    local c
    y, c = O.control(parent, K, d, x, y, w)
    if c then table.insert(O.live, c) end
  end
  return y
end
function O.syncControls()
  for _, c in ipairs(O.live) do if c.Sync then pcall(c.Sync, c) end end
end
function O.syncAll()
  O.syncControls()
  UI.refresh()
end

-- ---------------------------------------------------------------- cards
-- a page's cards in two columns; each card: heading, note, its settings, More (if any) and Reset.
-- cards = {{name, defs}} or {{name, build = function(card, K, y, w) -> y}}
function O.cardsPage(pf, K, cards)
  local W = UI.BW
  local colW = math.floor((W - 10) / 2)
  local built = {}
  for _, cd in ipairs(cards) do
    local c = K.card(pf, colW, 100)
    local hasReset = cd[2] and #cd[2] > 0 and not cd.noReset
    -- (1.28.1) the note stops short of Reset, so they never overlap
    local y, _, noteFS = K.heading(c, L[cd[1]], cd.note or (O.NOTES[cd[1]] and L[O.NOTES[cd[1]]]), colW - 28 - (hasReset and 56 or 0))
    c.noteFS = noteFS or false
    local main, more = {}, {}
    for _, d in ipairs(cd[2] or {}) do table.insert(d.more and more or main, d) end
    if cd.build then y = cd.build(c, K, y, colW - 28) end
    y = O.controls(c, K, main, 14, y, colW - 28)
    c.baseY, c.moreBtn, c.moreBox = y, false, false
    if #more > 0 then
      local box = CreateFrame("Frame", nil, c)
      box:SetPoint("TOPLEFT", 0, y - 30); box:SetSize(colW, 10)
      box:Hide()
      local my = O.controls(box, K, more, 14, 0, colW - 28)
      c.moreBox, c.moreH = box, -my
      local mb = K.button(c, L["More"], 70, 22)
      mb:SetPoint("TOPLEFT", 14, y - 4)
      mb:SetScript("OnClick", function(self)
        box:SetShown(not box:IsShown())
        self:SetLabel(box:IsShown() and L["Less"] or L["More"])
        O.layout(built)
      end)
      c.moreBtn = mb
    end
    if hasReset then
      -- (1.28.1) smaller and quieter: it's for putting a whole card back at once, Undo is for one change
      local rs = K.button(c, L["Reset"], 48, 18)
      rs.t:SetFont(K.FONT, 10, "")
      rs:SetAlpha(0.7)
      rs:HookScript("OnEnter", function(self) self:SetAlpha(1) end)
      rs:HookScript("OnLeave", function(self) self:SetAlpha(0.7) end)
      rs:SetPoint("TOPRIGHT", -10, -10)
      c.resetBtn = rs
      rs.tip = L["Put this card's settings back to their defaults."]
      local mod = cd[2][1].mod
      rs:SetScript("OnClick", function() NS.resetCard(mod, cd[1]); O.syncAll() end)
    end
    table.insert(built, c)
  end
  pf.cards, O.lastCards = built, built
  O.layout(built, colW)
  return built
end
function O.layout(built, colW)
  local cols = {0, 0}
  colW = colW or (built[1] and built[1]:GetWidth()) or 300
  for _, c in ipairs(built) do
    local h = -c.baseY + 14
    if c.moreBtn then h = h + 30 + ((c.moreBox:IsShown() and c.moreH) or 0) end
    c:SetHeight(h)
    local col = cols[1] <= cols[2] and 1 or 2
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", (col - 1) * (colW + 10), -cols[col])
    cols[col] = cols[col] + h + 10
  end
  -- the page scrolls when its cards are taller than the window's body
  if built[1] then UI.fit(built[1]:GetParent(), math.max(cols[1], cols[2]) - 10) end
end
local function defsOf(mod, card)
  local out = {}
  for _, d in ipairs(NS.SETTINGS) do if d.mod == mod and (not card or d.card == card) then table.insert(out, d) end end
  return out
end
O.defsOf = defsOf

-- ---------------------------------------------------------------- Quick
UI.addPage("quick", L["Quick"], function(pf, K)
  local C = K.C
  O.cardsPage(pf, K, {
    {"Layout", defsOf("quick")},
    {"Modules", nil, build = function(c, K2, y, w)
      O.modRows = {}
      for _, key in ipairs(NS.moduleOrder) do
        local m = NS.modules[key]
        local n = K2.text(c, 12, m.since and C.mute or C.text, K2.BOLD); n:SetPoint("TOPLEFT", 14, y); n:SetText(L[m.name])
        -- the state on one line, between the name and the toggle
        local s = K2.text(c, 11, C.mute); s:SetPoint("TOPLEFT", 170, y); s:SetWidth(w - 156 - 28)
        local t
        if not m.since and NS.SETTING[key .. ".enabled"] then
          t = K2.toggle(c, "", function() return NS.get(key, "enabled") end, function(v) NS.set(key, "enabled", v); O.syncAll() end)
          t:SetPoint("TOPRIGHT", c, "TOPLEFT", w + 14, y + 2); t:SetWidth(18)
          table.insert(O.live, t)
        end
        table.insert(O.modRows, {key, s})
        y = y - 20
      end
      return y
    end},
  })
end, function()
  for _, r in ipairs(O.modRows or {}) do
    local key, s = r[1], r[2]
    local m = NS.modules[key]
    local want = NS.wantOn(key)
    local txt = NS.stateText(key)
    if not m.since and ((m.state == "on") ~= want) and m.state ~= "beside" and m.state ~= "failed" then
      txt = NS.C.gold .. (want and L["On after Reload UI"] or L["Off after Reload UI"]) .. "|r"
    end
    s:SetText(txt)
  end
end)

-- ---------------------------------------------------------------- Look
-- (1.30) Example: a sample drawn with the Look choices you've picked, before Reload UI puts them on your frames. The
-- kit's edges, depth and cards are switched to the choices while the sample is drawn, then back; the theme's colours
-- come with the reload. The sample sits on a patch of warm ground, so the glass and shadows show as they will in game.
O.PREVIEW_H = 250
function O.lookPreview(c, y, w)
  local SK, K = NS.skin, NS.kit
  if O.lookBox then O.lookBox:Hide() end
  O.lookArgs = {c, y, w}
  local keep = {SK.square, SK.depth, SK.glassOn}
  SK.square = NS.get("look", "edges") == "square"
  SK.depth = NS.depth()
  SK.glassOn = NS.glass()
  local ok, err = pcall(function()
    local box = CreateFrame("Frame", nil, c)
    box:SetPoint("TOPLEFT", 14, y); box:SetSize(w, O.PREVIEW_H)
    O.lookBox = box
    local ground = SK.wash(box, "BACKGROUND", -8)
    ground:SetAllPoints()
    SK.grad(ground, "VERTICAL", {0.36, 0.17, 0.09, 1}, {0.62, 0.34, 0.18, 1})
    -- a unit frame: header, health and power
    local f = CreateFrame("Frame", nil, box)
    f:SetSize(220, 52); f:SetPoint("TOPLEFT", 18, -22)
    K.dress(f, K.C.card, 0.92, K.C.edge, 8); SK.lift(f, 8, true)
    local font = NS.get("look", "font") == "game" and NS.font() or K.BOLD
    local nm = NS.unitText(f, 12, true); nm:SetFont(font, 12, "OUTLINE"); nm:SetPoint("TOPLEFT", 6, -5); nm:SetText("60  " .. (NS.V(UnitName, "player") or "Armageddon"))
    local hp = NS.makeBar(f); hp:SetPoint("TOPLEFT", 4, -20); hp:SetPoint("TOPRIGHT", -4, -20); hp:SetHeight(20)
    local cr, cg, cb = 0.96, 0.55, 0.73
    if NS.uf and NS.uf.colour then cr, cg, cb = NS.uf.colour("player") end
    hp:PaintSoft(cr, cg, cb); hp:SetValue(0.82)
    local ht = NS.unitText(f, 11); ht:SetFont(NS.font(), 11, "OUTLINE"); ht:SetPoint("RIGHT", hp, "RIGHT", -6, 0); ht:SetText("4,690 · 82%")
    local pw = NS.makeBar(f); pw:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -2); pw:SetPoint("TOPRIGHT", hp, "BOTTOMRIGHT", 0, -2); pw:SetHeight(6)
    pw:Paint(0.25, 0.5, 0.95); pw:SetValue(0.6)
    -- action buttons
    local icons = {"Spell_Holy_HolyBolt", "Spell_Holy_SealOfMight", "Ability_ThunderBolt", "Spell_Holy_DivineIntervention", "INV_Shield_06"}
    for i, ic in ipairs(icons) do
      local b = CreateFrame("Frame", nil, box)
      b:SetSize(34, 34); b:SetPoint("TOPLEFT", 18 + (i - 1) * 40, -96)
      K.dress(b, K.C.card, 0.92, K.C.edge, 4); SK.lift(b, 4, true)
      local t = b:CreateTexture(nil, "ARTWORK"); t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
      t:SetTexCoord(0.08, 0.92, 0.08, 0.92); t:SetTexture("Interface\\Icons\\" .. ic)
    end
    -- a card with a header, like the quest tracker
    local q = CreateFrame("Frame", nil, box)
    q:SetSize(220, 84); q:SetPoint("TOPLEFT", 18, -146)
    K.dress(q, K.C.card, 0.82, K.C.edge, 8); SK.lift(q, 8, true); SK.header(q, 26, K.C.line, 8)
    local qt = K.text(q, 12, K.C.line, K.BOLD); qt:SetPoint("TOPLEFT", 10, -8); qt:SetText(L["Quests"])
    local qc = NS.unitText(q, 11); qc:SetPoint("TOPRIGHT", -10, -8); qc:SetText("37/40")
    local q1 = K.text(q, 11, K.C.gold, font); q1:SetPoint("TOPLEFT", 10, -34); q1:SetText("[60] Mantles of the Dawn")
    local q2 = K.text(q, 11, K.C.mute, NS.font()); q2:SetPoint("TOPLEFT", 16, -52); q2:SetText("- 0/10 Argent Dawn Valor Token")
  end)
  SK.square, SK.depth, SK.glassOn = keep[1], keep[2], keep[3]
  if not ok then NS.lastError = tostring(err) end
  return y - O.PREVIEW_H - 8
end
UI.addPage("look", L["Look"], function(pf, K)
  O.cardsPage(pf, K, {{"Look", defsOf("look")},
    {"Example", nil, noReset = true, build = function(c, K2, y, w) return O.lookPreview(c, y, w) end}})
end, function() O.syncControls() end)
NS.on("BUI_SET", function(mod, key)
  if mod == "look" and (key == "artLevel" or key == "artPick" or key == "artAll") and NS.skin.drawArt then NS.skin.drawArt() end
  if mod == "look" and O.lookArgs and (key == "edges" or key == "font" or key == "bars" or key == "cards" or key == "depth") then
    O.lookPreview(O.lookArgs[1], O.lookArgs[2], O.lookArgs[3])
  end
end)

-- ---------------------------------------------------------------- Unit frames, Minimap and info bar
local function stateLine(c, K, y, w, keys)
  local t = K.text(c, 11, K.C.mute); t:SetPoint("TOPLEFT", 14, y); t:SetWidth(w)
  O.stateLines = O.stateLines or {}
  table.insert(O.stateLines, {t, keys})
  return y - 20
end
local function drawStates()
  for _, s in ipairs(O.stateLines or {}) do
    local parts = {}
    for _, k in ipairs(s[2]) do table.insert(parts, L[NS.modules[k].name] .. ": " .. NS.stateText(k)) end
    s[1]:SetText(table.concat(parts, "   "))
  end
end
UI.addPage("unitframes", L["Unit frames"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Frames", defsOf("unitframes", "Frames"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"unitframes"}) end},
    {"Bars", defsOf("unitframes", "Bars")},
  })
end, function() drawStates() end)
UI.addPage("party", L["Party and raid"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Party", defsOf("party", "Party"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"party"}) end},
    {"Raid", defsOf("raid", "Raid"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"raid"}) end},
    {"Health and range", defsOf("party", "Health and range")},
    {"Buffs and debuffs", defsOf("party", "Buffs and debuffs"), note = L["Choose compact icons for party and raid frames. Hover over a frame for all effects."]},
  })
end, function() drawStates() end)
UI.addPage("actionbars", L["Action bars"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Action bars", defsOf("actionbars", "Action bars"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"actionbars"}) end},
    {"Each bar", defsOf("actionbars", "Each bar")},
    {"Buttons", defsOf("actionbars", "Buttons")},
  })
end, function() drawStates() end)
UI.addPage("minimap", L["Minimap and info bar"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Minimap", defsOf("minimap"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"minimap"}) end},
    {"Info bar", defsOf("infobar"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"infobar"}) end},
  })
end, function() drawStates() end)

UI.addPage("tooltips", L["Tooltips and chat"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Tooltips", defsOf("tooltips"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"tooltips"}) end},
    {"Chat", defsOf("chat"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"chat"}) end},
  })
end, function() drawStates() end)

local function updateFriendlyStatus()
  if not O.friendlyStatus then return end
  local get = C_CVar and C_CVar.GetCVar or GetCVar
  local value = NS.V(get, "nameplateShowFriendlyPlayers") or NS.V(get, "nameplateShowFriends")
  local state = value == "1" and L["On"] or value == "0" and L["Off"] or L["Unknown"]
  O.friendlyStatus:SetText(L["WoW friendly plates"] .. ": " .. state)
end
NS.on("CVAR_UPDATE", function(key)
  key = key and tostring(key):lower()
  if not key or key == "nameplateshowfriendlyplayers" or key == "nameplateshowfriends" then updateFriendlyStatus() end
end)

UI.addPage("nameplates", L["Nameplates"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Nameplates", defsOf("nameplates", "Nameplates"), build = function(c, K2, y, w)
      y = stateLine(c, K2, y, w, {"nameplates"})
      O.friendlyStatus = K2.text(c, 11, K2.C.mute)
      O.friendlyStatus:SetPoint("TOPLEFT", 14, y)
      updateFriendlyStatus()
      return y - 20
    end},
    {"Threat and casts", defsOf("nameplates", "Threat and casts")},
  })
end, function() drawStates(); updateFriendlyStatus() end)

UI.addPage("skins", L["Windows and quests"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Game windows", defsOf("skins", "Game windows"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"skins"}) end},
    {"Quest tracker", defsOf("questtracker"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"questtracker"}) end},
  })
end, function() drawStates() end)

UI.addPage("bags", L["Bags"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Bags", defsOf("bags", "Bags"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"bags"}) end},
    {"Slots", defsOf("bags", "Slots")},
  })
end, function() drawStates() end)

UI.addPage("meter", L["Combat meters"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Combat meters", defsOf("meter"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"meter"}) end},
  })
end, function() drawStates() end)

UI.addPage("reminders", L["Buffs and reminders"], function(pf, K)
  O.cardsPage(pf, K, {
    {"Buffs and debuffs", defsOf("auras"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"auras"}) end},
    {"Buff reminders", defsOf("reminders"), build = function(c, K2, y, w) return stateLine(c, K2, y, w, {"reminders"}) end},
  })
end, function() drawStates() end)

-- ---------------------------------------------------------------- Profiles
UI.addPage("profiles", L["Profiles"], function(pf, K)
  local C = K.C
  local PR = NS.profiles
  O.cardsPage(pf, K, {
    {"Profiles", defsOf("profiles"), noReset = true, build = function(c, K2, y, w)
      local l = K2.label(c, L["This character uses"]); l:SetPoint("TOPLEFT", 14, y); y = y - 16
      O.profDrop = K2.dropdown(c, 220, {}, NS.profileName, function(v) PR.use(v); O.drawProfiles() end)
      O.profDrop:SetPoint("TOPLEFT", 14, y)
      y = y - 34
      local nl = K2.label(c, L["New profile (a copy of this one)"]); nl:SetPoint("TOPLEFT", 14, y); y = y - 16
      O.newName = K2.edit(c, 180, function(t) local ok, why = PR.new(t); O.profMsg(ok, why) end)
      O.newName:SetPoint("TOPLEFT", 14, y)
      local mk = K2.button(c, L["Create"], 80, 24); mk:SetPoint("TOPLEFT", 200, y)
      mk:SetScript("OnClick", function() local ok, why = PR.new(O.newName:GetText()); O.profMsg(ok, why) end)
      y = y - 34
      -- reset and delete take two clicks: the first asks
      local function twoClick(label, ask, fn)
        local b = K2.button(c, label, 130, 24)
        b.armed = false
        b:SetScript("OnClick", function(self)
          if self.armed then self.armed = nil; self:SetLabel(label); local ok, why = fn(); O.profMsg(ok, why)
          else self.armed = true; self:SetLabel(ask); NS.later(4, function() if self.armed then self.armed = nil; self:SetLabel(label) end end) end
        end)
        return b
      end
      O.resetBtn = twoClick(L["Reset this profile"], L["Click again to reset"], PR.reset)
      O.resetBtn:SetPoint("TOPLEFT", 14, y)
      O.delBtn = twoClick(L["Delete this profile"], L["Click again to delete"], function() return PR.delete(NS.profileName()) end)
      O.delBtn:SetPoint("TOPLEFT", 152, y)
      y = y - 30
      O.profNote = K2.text(c, 11, C.mute); O.profNote:SetPoint("TOPLEFT", 14, y); O.profNote:SetWidth(w); O.profNote:SetWordWrap(true)
      return y - 34
    end},
    {"Move frames", defsOf("mover"), build = function(c, K2, y)
      local b = K2.button(c, L["Move frames"], 130, 26, true); b:SetPoint("TOPLEFT", 14, y)
      b:SetScript("OnClick", function() NS.mover.unlock() end)
      return y - 36
    end},
    {"Talent specs", nil, build = function(c, K2, y, w)
      O.specDrops = {}
      local specs = PR.specs()
      if #specs == 0 then
        local t = K2.text(c, 11, C.mute); t:SetPoint("TOPLEFT", 14, y); t:SetWidth(w); t:SetWordWrap(true)
        t:SetText(L["This character has one set of talents, so there's nothing to switch."])
        return y - 34
      end
      for _, sp in ipairs(specs) do
        local key = sp[1]
        local l = K2.label(c, sp[2]); l:SetPoint("TOPLEFT", 14, y); y = y - 16
        local dd = K2.dropdown(c, 220, {}, function() return PR.specProfile(key) or "" end,
          function(v) PR.setSpec(key, v ~= "" and v or nil); O.drawProfiles() end)
        dd:SetPoint("TOPLEFT", 14, y)
        table.insert(O.specDrops, dd)
        y = y - 32
      end
      return y - 4
    end},
    {"Share", nil, build = function(c, K2, y, w)
      O.shareBox = K2.edit(c, w, nil)
      O.shareBox.box:SetMaxLetters(0)
      O.shareBox:SetPoint("TOPLEFT", 14, y)
      y = y - 32
      local ex = K2.button(c, L["Copy this profile"], 140, 24, true); ex:SetPoint("TOPLEFT", 14, y)
      ex:SetScript("OnClick", function() O.export() end)
      local im = K2.button(c, L["Use a pasted string"], 150, 24); im:SetPoint("TOPLEFT", 162, y)
      im:SetScript("OnClick", function()
        local ok, why = PR.import(O.shareBox:GetText())
        if ok then O.shareBox:SetText("") end
        O.shareNote:SetText((ok and "" or NS.C.red) .. tostring(why) .. "|r")
        O.drawProfiles()
        O.syncAll()
      end)
      y = y - 30
      O.shareNote = K2.text(c, 11, C.mute); O.shareNote:SetPoint("TOPLEFT", 14, y); O.shareNote:SetWidth(w); O.shareNote:SetWordWrap(true)
      O.shareNote:SetText(L["The string holds your settings and frame places, nothing else."])
      return y - 34
    end},
  })
  -- the profile in use as text in the box, selected for Ctrl+C
  function O.export()
    if not O.shareBox then return end
    O.shareBox:SetText(PR.export())
    local e = O.shareBox.box
    if e.SetFocus then e:SetFocus() end
    if e.HighlightText then e:HighlightText() end
    O.shareNote:SetText(L["Selected: press Ctrl+C to copy it."])
  end
  function O.profMsg(ok, why)
    if ok then O.newName:SetText("") end
    O.drawProfiles(why and ((ok and "" or NS.C.red) .. why .. "|r") or nil)
  end
  function O.drawProfiles(msg)
    local opts = {}
    for _, n in ipairs(PR.names()) do
      local u = PR.users(n)
      table.insert(opts, {n, n == "Default" and L["Default (shared)"] or n, string.format(L["%d characters"], u)})
    end
    O.profDrop.opts = opts
    O.profDrop:Sync()
    local specOpts = {{"", L["Don't switch"]}}
    for _, o in ipairs(opts) do table.insert(specOpts, {o[1], o[2]}) end
    for _, dd in ipairs(O.specDrops or {}) do dd.opts = specOpts; dd:Sync() end
    O.delBtn:SetUsable(NS.profileName() ~= "Default", L["The Default profile can't be deleted."])
    O.profNote:SetText(msg or string.format(L["%d profiles. Switching applies at once; a new theme, edges, font or a part turned on or off waits for Reload UI."], #opts))
    UI.status()
  end
  O.drawProfiles()
end, function() if O.drawProfiles then O.drawProfiles() end; O.syncControls() end)

NS.LK.guidePage(NS, "guide", L["Guide"])

-- ---------------------------------------------------------------- feedback and Leon's other addons
-- (1.74) Comment and Report issue under the header's right end, and a small invitation that comes up once by itself.
-- The game can't open a web browser, so every link opens a box with the address selected, ready for Ctrl+C.
local FB = {DAY = 86400, NEW = 3, LATER = 7}
NS.feedback = FB
-- the CurseForge addresses go by project id (each TOC's X-Curse-Project-ID)
FB.LINKS = {
  comment = {title = L["Comment on CurseForge"], url = "https://www.curseforge.com/projects/1886858",
    help = L["Leave a comment or an idea on Beautiful UI's CurseForge page. The Comments tab is at the top of the page."]},
  issue = {title = L["Report an issue on GitHub"], url = "https://github.com/geckoz3/leons-beautiful-ui/issues",
    help = L["Found a bug, or want something added? Open a new issue on Beautiful UI's GitHub page. A screenshot helps."]},
  academy = {title = L["Leon's Academy"], url = "https://www.curseforge.com/projects/1866211",
    help = L["Leon's Academy's page on CurseForge, where you can download it."]},
  goblin = {title = L["Leon's Loot Goblin"], url = "https://www.curseforge.com/projects/1886106",
    help = L["Leon's Loot Goblin's page on CurseForge, where you can download it."]},
}
-- Leon's other addons: folder, link, what it does
FB.ADDONS = {
  {"Bulwark", "academy", L["Theorycrafting in game: a live stat sheet, talents, gear goals, item comparisons and dungeon loot."]},
  {"LootGoblin", "goblin", L["Auction house prices, deals, selling and a ledger of your gold."]},
}
-- a small window of ours: a card with a title and a wrapped line under it; Escape closes it
function FB.window(name, w, strata)
  local K = NS.makeKit()
  local C = K.C
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, 100)
  f:SetFrameStrata(strata)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:Hide()
  K.dress(f, C.bg, 1, C.edge, 12)
  NS.skin.lift(f, 12)
  if UISpecialFrames then table.insert(UISpecialFrames, name) end
  f.title = K.text(f, 16, C.line, K.BOLD); f.title:SetPoint("TOPLEFT", 18, -16)
  f.help = K.text(f, 12, C.mute); f.help:SetPoint("TOPLEFT", 18, -42); f.help:SetWidth(w - 36); f.help:SetWordWrap(true)
  return f, K
end
function FB.link(kind)
  local d = FB.LINKS[kind]
  if not d then return end
  local f = FB.box
  if not f then
    local K
    f, K = FB.window("BeautifulUILink", 460, "FULLSCREEN_DIALOG")
    f:SetPoint("CENTER", 0, 120)
    f.edit = K.edit(f, 424)
    local e = f.edit.box
    e:SetMaxLetters(200)
    -- the address can't be typed over: any change puts it back, selected again
    e:SetScript("OnTextChanged", function(self)
      if f.url and self:GetText() ~= f.url then self:SetText(f.url); self:HighlightText() end
    end)
    e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    e:SetScript("OnEscapePressed", function() f:Hide() end)
    e:SetScript("OnEnterPressed", function() f:Hide() end)
    f.hint = K.text(f, 11, K.C.mute)
    f.hint:SetPoint("TOPLEFT", f.edit, "BOTTOMLEFT", 2, -8)
    f.hint:SetText(L["Press Ctrl+C to copy it, then paste it into your web browser."])
    f.done = K.button(f, L["Done"], 76, 24)
    f.done:SetPoint("BOTTOMRIGHT", -14, 12)
    f.done:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnHide", function() e:ClearFocus() end)
    FB.box = f
  end
  f.kind, f.url = kind, d.url
  f.title:SetText(d.title); f.help:SetText(d.help)
  local y = -42 - NS.kit.textH(f.help) - 12
  f.edit:ClearAllPoints(); f.edit:SetPoint("TOPLEFT", 18, y)
  f:SetHeight(-y + 24 + 26 + 44)
  f:Show()
  f.edit:SetText(d.url)
  f.edit.box:SetFocus(); f.edit.box:HighlightText()
  return f
end
-- Comment and Report issue: used in the settings window and in the invitation
function FB.buttons(parent, K, h)
  local issue = K.button(parent, L["Report issue"], 96, h)
  issue.tip = L["Shows the address of Beautiful UI's GitHub issues page, ready to copy. Report a bug or ask for a feature there."]
  issue:SetScript("OnClick", function() FB.link("issue") end)
  local comment = K.button(parent, L["Comment"], 80, h)
  comment.tip = L["Shows the address of Beautiful UI's CurseForge page, ready to copy. Comments and ideas go there."]
  comment:SetScript("OnClick", function() FB.link("comment") end)
  return comment, issue
end
-- the settings window's pair, on the status line's right end
local buildWindow = UI.build
function UI.build()
  local had = UI.frame
  local f = buildWindow()
  if not had and f then
    UI.comment, UI.issue = FB.buttons(f, NS.kit, 20)
    UI.issue:SetPoint("TOPRIGHT", -12, -UI.HEAD - 4)
    UI.comment:SetPoint("RIGHT", UI.issue, "LEFT", -6, 0)
  end
  return f
end
-- is an addon in the AddOns folder, loaded or not
function FB.installed(folder)
  local n = NS.V(NS.api("AddOns", "GetNumAddOns")) or NS.V(rawget(_G, "GetNumAddOns")) or 0
  local info = NS.api("AddOns", "GetAddOnInfo") or rawget(_G, "GetAddOnInfo")
  for i = 1, n do if NS.V(info, i) == folder then return true end end
  return false
end
-- the invitation: Leon's other addons you don't have, and the two feedback buttons
function FB.invite()
  local f = FB.frame
  if not f then
    local K
    f, K = FB.window("BeautifulUIInvite", 480, "DIALOG")
    f:SetPoint("TOP", 0, -140)
    f.title:SetText(L["Enjoying Beautiful UI?"])
    f.rows = {}
    for i, a in ipairs(FB.ADDONS) do
      local r = K.card(f, 444, 58)
      r.name = K.text(r, 13, K.C.text, K.BOLD); r.name:SetPoint("TOPLEFT", 12, -9); r.name:SetText(FB.LINKS[a[2]].title)
      r.what = K.text(r, 11, K.C.mute); r.what:SetPoint("TOPLEFT", 12, -26); r.what:SetWidth(330); r.what:SetWordWrap(true); r.what:SetText(a[3])
      r.get = K.button(r, L["Get it"], 72, 24, true); r.get:SetPoint("RIGHT", -12, 0)
      r.get:SetScript("OnClick", function() FB.link(a[2]) end)
      f.rows[i] = r
    end
    f.comment, f.issue = FB.buttons(f, K, 24)
    f.comment:SetPoint("BOTTOMLEFT", 18, 14)
    f.issue:SetPoint("LEFT", f.comment, "RIGHT", 6, 0)
    f.done = K.button(f, L["Done"], 72, 24); f.done:SetPoint("BOTTOMRIGHT", -18, 14)
    f.done:SetScript("OnClick", function() f:Hide() end)
    f.later = K.button(f, L["Remind me later"], 124, 24); f.later:SetPoint("RIGHT", f.done, "LEFT", -6, 0)
    f.later.tip = L["Shows this again in a week."]
    f.later:SetScript("OnClick", function()
      NS.DB().invite = {at = NS.now() + FB.LATER * FB.DAY}
      f:Hide()
    end)
    FB.frame = f
  end
  local missing = 0
  for i, a in ipairs(FB.ADDONS) do
    f.rows[i].want = not FB.installed(a[1])
    if f.rows[i].want then missing = missing + 1 end
  end
  f.help:SetText(missing > 0 and L["Your comments and bug reports shape what comes next. Leon also makes these addons, in the same look:"]
    or L["Your comments and bug reports shape what comes next. Thank you for using all of Leon's addons!"])
  local y = -42 - NS.kit.textH(f.help) - 12
  for _, r in ipairs(f.rows) do
    r:SetShown(r.want)
    if r.want then r:ClearAllPoints(); r:SetPoint("TOPLEFT", 18, y); y = y - 66 end
  end
  f:SetHeight(-y + 24 + 20)
  f.auto = false
  f:Show()
  return f
end
-- By itself: once per account, never in a fight, an instance or move-frames mode (the next loading screen tries again).
-- A fresh install gets NEW days first. Remind me later brings it back after LATER days; closing it any other way is final.
function FB.offer()
  local d = NS.DB()
  if type(d.invite) ~= "table" then d.invite = {at = NS.now() + (d.setupDone and 0 or FB.NEW * FB.DAY)} end
  if d.invite.done or NS.now() < (tonumber(d.invite.at) or 0) then return false end
  if NS.LK.inCombat() or NS.V(rawget(_G, "IsInInstance")) or (NS.mover and NS.mover.on) then return false end
  FB.invite().auto = true
  d.invite.done = true
  return true
end
NS.on("PLAYER_ENTERING_WORLD", function() NS.later(15, FB.offer) end)
-- a fight starts while it's up by itself: out of the way, and it comes back after a later loading screen
NS.on("PLAYER_REGEN_DISABLED", function()
  local f = FB.frame
  if f and f.auto and f:IsShown() then
    f:Hide()
    NS.DB().invite.done = nil
  end
end)
