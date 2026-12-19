-- LeonKit: the window, the guide page and the self-check runner.
-- LK.window(NS, opts) gives an addon its window (NS.ui): a header with the name in the brand font, a status line, a
-- sidebar of pages and a body. Pages register with UI.addPage(key, name, build(frame, kit), refresh, after) before
-- the window is built; the window is built the first time it opens, inside pcall, so a broken page shows its error
-- and the rest keeps working.
-- LK.selfCheck(NS, dbName) gives the addon NS.selfCheck: add(id, name, fn), need(cond, why), run(), record(kind, msg).
-- LK.guidePage(NS) adds the Guide page from NS.L.GUIDE (or NS.GUIDE).
-- This is LeonKit's last file: it closes the loading window the first file opened.
local LK = LeonKit and LeonKit.loading
if not LK then return end

-- opts = {frameName, W, H, SIDE, HEAD, hint, pos = function() -> saved {point, relPoint, x, y} table holder,
--   buttons = {{label, tip, fn, primary, w}} in the header (right to left), status = function() -> text, frac}
function LK.window(NS, opts)
  opts = opts or {}
  local UI = {pages = {}, order = {}, W = opts.W or 960, H = opts.H or 600, SIDE = opts.SIDE or 170, HEAD = opts.HEAD or 56, opts = opts}
  NS.ui = UI
  local function T(s) return (NS.L and NS.L[s]) or s end

  function UI.addPage(key, name, build, refresh, after)
    if not UI.pages[key] then
      local at = #UI.order + 1
      if after == "first" then at = 1
      elseif after then for i, k in ipairs(UI.order) do if k == after then at = i + 1 end end end
      table.insert(UI.order, at, key)
    end
    UI.pages[key] = {key = key, name = name, build = build, refresh = refresh}
  end
  function UI.place()
    local f = UI.frame
    if not f then return end
    f:ClearAllPoints()
    local p = opts.pos and opts.pos() or nil
    if type(p) == "table" and p[1] then f:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else f:SetPoint("CENTER") end
  end
  function UI.build()
    if UI.frame then return UI.frame end
    local K = NS.makeKit()
    local C, SK = K.C, NS.skin
    local f = CreateFrame("Frame", opts.frameName, UIParent)
    UI.frame = f
    f:SetSize(UI.W, UI.H)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    K.dress(f, C.bg, 0.97, C.edge, 12)
    -- the theme's picture behind everything, a slate shade over it (Skin.lua's SK.drawArt)
    SK.win = f
    SK.art = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    SK.art:Hide()
    SK.shade = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    SK.shade:SetPoint("TOPLEFT", 2, -2); SK.shade:SetPoint("BOTTOMRIGHT", -2, 2)
    SK.shade:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.97)
    if UISpecialFrames and opts.frameName then table.insert(UISpecialFrames, opts.frameName) end -- Escape closes it

    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", 8, -8); head:SetPoint("TOPRIGHT", -8, -8); head:SetHeight(UI.HEAD - 8)
    K.dress(head, C.card, SK.cardA or 1, C.edge, 12)
    if head.bg then table.insert(SK.cards, {head, head.bg, C.card}) end
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function()
      f:StopMovingOrSizing()
      local p, _, rp, x, y = f:GetPoint(1)
      if opts.savePos then opts.savePos({p, rp, x, y}) end
    end)
    UI.head = head
    local title = K.text(head, 28, C.line, K.BRAND)
    title:SetPoint("LEFT", 16, 0)
    title:SetText(NS.NAME)
    UI.title = title
    local ver = K.text(head, 11, C.mute)
    ver:SetPoint("LEFT", title, "RIGHT", 10, -4)
    ver:SetText("v" .. tostring(NS.VERSION or "dev"))
    local close = K.button(head, "x", 26, 26)
    close:SetPoint("RIGHT", -12, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    UI.close = close
    UI.headBtns = {}
    local prev = close
    for _, b in ipairs(opts.buttons or {}) do
      local x = K.button(head, T(b[1]), b.w or 120, 28, b[4])
      x:SetPoint("RIGHT", prev, "LEFT", -8, 0)
      x.tip = b[2] and T(b[2]) or nil
      x:SetScript("OnClick", function() b[3](); UI.refresh() end)
      table.insert(UI.headBtns, x)
      prev = x
    end

    local st = K.text(f, 11, C.mute)
    st:SetPoint("TOPLEFT", 20, -UI.HEAD - 8)
    st:SetWidth(UI.W - 260)
    UI.statusText = st
    local bar = K.bar(f, 200, 6)
    bar:SetPoint("TOPRIGHT", -22, -UI.HEAD - 12)
    bar:Hide()
    UI.bar = bar

    local side = K.card(f, UI.SIDE, UI.H - UI.HEAD - 44)
    side:SetPoint("TOPLEFT", 8, -UI.HEAD - 28)
    UI.side = side
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", side, "TOPRIGHT", 10, 0)
    body:SetPoint("BOTTOMRIGHT", -10, 10)
    UI.body = body
    UI.BW, UI.BH = UI.W - UI.SIDE - 28, UI.H - UI.HEAD - 38
    UI.nav = {}
    for i, key in ipairs(UI.order) do
      local p = UI.pages[key]
      local b = CreateFrame("Button", nil, side)
      b:SetSize(UI.SIDE - 16, 30)
      b:SetPoint("TOPLEFT", 8, -10 - (i - 1) * 34)
      b.on = SK.shape(b, "BACKGROUND", C.line, 0.16, 8)
      if b.on then b.on:Hide() end
      b.mark = K.tex(b, "ARTWORK", C.line)
      b.mark:SetSize(3, 16); b.mark:SetPoint("LEFT", 2, 0); b.mark:Hide()
      SK.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.05, 8)
      b.t = K.text(b, 13, C.text, K.BOLD)
      b.t:SetPoint("LEFT", 14, 0)
      b.t:SetText(p.name)
      b:SetScript("OnClick", function() UI.show(key) end)
      UI.nav[key] = b
      local pf = CreateFrame("Frame", nil, body)
      pf:SetAllPoints()
      pf:Hide()
      p.frame = pf
      local ok, err = pcall(p.build, pf, K)
      if not ok then
        p.failed = tostring(err)
        NS.lastError = p.failed
        if NS.selfCheck and NS.selfCheck.record then NS.selfCheck.record("page " .. key, err) end
        local t = K.text(pf, 12, C.red); t:SetPoint("TOPLEFT", 10, -10); t:SetWidth(UI.BW - 20); t:SetWordWrap(true)
        t:SetText(T("This page couldn't be built:") .. " " .. p.failed)
      end
    end
    if opts.hint then
      local hint = K.text(side, 10, C.mute)
      hint:SetPoint("BOTTOMLEFT", 12, 12); hint:SetWidth(UI.SIDE - 24); hint:SetWordWrap(true)
      hint:SetText(T(opts.hint))
    end
    f:SetScript("OnShow", function() UI.refresh() end)
    UI.place()
    UI.show(UI.current or UI.order[1])
    SK.drawArt()
    return f
  end
  function UI.show(key)
    if not UI.pages[key] then key = UI.order[1] end
    UI.current = key
    if not UI.frame then return end
    for k, p in pairs(UI.pages) do
      if p.frame then p.frame:SetShown(k == key) end
      local b = UI.nav and UI.nav[k]
      if b then if b.on then b.on:SetShown(k == key) end; b.mark:SetShown(k == key) end
    end
    UI.refresh()
  end
  function UI.refresh()
    if not (UI.frame and UI.frame:IsShown()) then return end
    UI.status()
    local p = UI.pages[UI.current]
    if p and p.refresh and not p.failed then
      local ok, err = pcall(p.refresh)
      if not ok then
        NS.lastError = tostring(err)
        if NS.selfCheck and NS.selfCheck.record then NS.selfCheck.record("page " .. tostring(UI.current), err) end
      end
    end
  end
  function UI.status()
    if not UI.statusText then return end
    local s, frac = "", nil
    if opts.status then s, frac = opts.status() end
    UI.statusText:SetText(s or "")
    UI.bar:SetShown(frac ~= nil)
    if frac then UI.bar:Set(frac) end
  end
  function UI.open(key)
    local ok, err = pcall(UI.build)
    if not ok then NS.uiError = tostring(err); NS.say(T("the window couldn't be built:") .. " " .. NS.uiError); return end
    UI.frame:Show()
    UI.show(key or UI.current)
  end
  function UI.toggle()
    if UI.frame and UI.frame:IsShown() then UI.frame:Hide() else UI.open() end
  end
  -- a card with a heading (and a note) on a page; returns the card
  function UI.section(pf, K, x, y, w, h, heading, note)
    local c = K.card(pf, w, h)
    c:SetPoint("TOPLEFT", x, y)
    K.heading(c, heading, note, w - 28)
    return c
  end
  return UI
end

-- ---------------------------------------------------------------- the guide page
-- areas on the left, the picked area's features on the right, each with its description wrapped under its name.
-- guide = {{area, note, {{name, what it does}, ...}}, ...}
function LK.guidePage(NS, key, name)
  local UI = NS.ui
  UI.guideArea = 1
  UI.addPage(key or "guide", name or ((NS.L and NS.L["Guide"]) or "Guide"), function(pf, K)
    local C = K.C
    local W, H = UI.BW, UI.BH
    local LW = 190
    local function guide() return (NS.L and NS.L.GUIDE) or NS.GUIDE or {} end
    UI.guideList = K.list(pf, LW, H, {{(NS.L and NS.L["Topics"]) or "Topics", LW - 16, function(a) return a[1] end}}, 26, function(a)
      for i, x in ipairs(guide()) do if x == a then UI.guideArea = i end end
      UI.guideDraw()
    end)
    UI.guideList:SetPoint("TOPLEFT")
    local RW = W - LW - 10
    local c = K.card(pf, RW, H)
    c:SetPoint("TOPLEFT", LW + 10, 0)
    UI.guideTitle = K.text(c, 16, C.line, K.BOLD); UI.guideTitle:SetPoint("TOPLEFT", 16, -14)
    UI.guideNote = K.text(c, 11, C.mute); UI.guideNote:SetPoint("TOPLEFT", 16, -36); UI.guideNote:SetWidth(RW - 32); UI.guideNote:SetWordWrap(true)
    UI.guideRows = {}
    local rowH = 52
    for n = 1, math.floor((H - 70) / rowH) do
      local a = K.text(c, 13, C.text, K.BOLD); a:SetPoint("TOPLEFT", 16, -64 - (n - 1) * rowH); a:SetWidth(RW - 32)
      local b = K.text(c, 12, C.mute); b:SetPoint("TOPLEFT", 16, -82 - (n - 1) * rowH); b:SetWidth(RW - 32)
      b:SetWordWrap(true); b:SetJustifyV("TOP"); b:SetHeight(30)
      UI.guideRows[n] = {a, b}
    end
    function UI.guideDraw()
      local areas = guide()
      local area = areas[UI.guideArea] or areas[1]
      UI.guideList.selected = area
      UI.guideList:SetData(areas)
      UI.guideTitle:SetText(area and area[1] or "")
      UI.guideNote:SetText(area and area[2] or "")
      for n, r in ipairs(UI.guideRows) do
        local it = area and area[3][n]
        r[1]:SetText(it and it[1] or ""); r[2]:SetText(it and it[2] or "")
      end
    end
    UI.guideDraw()
  end, function() if UI.guideDraw then UI.guideDraw() end end)
end

-- ---------------------------------------------------------------- the self-check runner
-- The addon's own checks run inside the game (/<cmd> selftest) and the results go into a saved variable, which the
-- game writes to WTF\Account\<account>\SavedVariables\<Addon>.lua on Reload UI or logout; tools/read_selfcheck.py
-- prints them. Lua errors that mention the addon's folder are kept too. Each check guards on what it tests with
-- need(): a feature this build or client doesn't have is skipped, not failed. Checks only read; they change nothing.
function LK.selfCheck(NS, dbName)
  local MAXERR, MAXRUNS = 40, 10
  local SC = {checks = {}, session = LK.now()}
  NS.selfCheck = SC
  local dateFn = date or (os and os.date)
  local function stamp() return dateFn and dateFn("%Y-%m-%d %H:%M:%S") or "" end
  local function db()
    if type(_G[dbName]) ~= "table" then _G[dbName] = {} end
    local d = _G[dbName]
    d.v = 1
    d.runs = type(d.runs) == "table" and d.runs or {}
    d.errors = type(d.errors) == "table" and d.errors or {}
    return d
  end
  SC.db = db
  local function trim(list, n) while #list > n do table.remove(list, 1) end end
  function SC.record(kind, msg)
    msg = tostring(msg or ""):sub(1, 700)
    if LK.issecret(msg) then msg = "(hidden by the game)" end
    local d = db()
    for _, e in ipairs(d.errors) do
      if e.msg == msg and e.session == SC.session then e.count = (e.count or 1) + 1; e.when = LK.now(); return end
    end
    table.insert(d.errors, {when = LK.now(), date = stamp(), kind = kind, msg = msg, step = SC.step, session = SC.session, count = 1})
    trim(d.errors, MAXERR)
  end
  if geterrorhandler and seterrorhandler and NS.ADDON then
    local prev = geterrorhandler()
    seterrorhandler(function(msg, ...)
      if type(msg) == "string" and not LK.issecret(msg) and msg:find(NS.ADDON, 1, true) then pcall(SC.record, "lua", msg) end
      if prev then return prev(msg, ...) end
    end)
  end
  function SC.add(id, name, fn) table.insert(SC.checks, {id = id, name = name, fn = fn}) end
  function SC.need(cond, why) if not cond then error({skip = why or "not in this build"}) end end
  function SC.run()
    local d = db()
    local run = {when = LK.now(), date = stamp(), session = SC.session, version = NS.VERSION, checks = {}, counts = {pass = 0, fail = 0, warn = 0, skip = 0}}
    for n, c in ipairs(SC.checks) do
      SC.step = c.id
      local ok, st, detail = pcall(c.fn)
      if not ok then
        if type(st) == "table" and st.skip then st, detail = "skip", st.skip
        else detail = tostring(st); st = "fail" end
      end
      st = run.counts[st] and st or "fail"
      run.counts[st] = run.counts[st] + 1
      table.insert(run.checks, {id = c.id, name = c.name, status = st, detail = detail, n = n})
    end
    SC.step = nil
    table.insert(d.runs, run)
    trim(d.runs, MAXRUNS)
    SC.last = run
    local c = run.counts
    local T = function(s) return (NS.L and NS.L[s]) or s end
    NS.say(string.format(T("self-check: %d passed, %d failed, %d warned, %d skipped. Reload UI to save it for tools/read_selfcheck.py."), c.pass, c.fail, c.warn, c.skip))
    for _, x in ipairs(run.checks) do
      if x.status == "fail" or x.status == "warn" then NS.say((x.status == "fail" and NS.C.red or NS.C.gold) .. x.status .. "|r " .. x.name .. ": " .. tostring(x.detail)) end
    end
    return run
  end
  return SC
end

LeonKit.loading = nil
