-- LeonKit: the widgets (the kit). LK.makeKit(NS) builds an addon's kit once its saved data has loaded: the theme
-- decides the colours, the edges setting the corners. NS.kit = {C = colours, FONT, BOLD, BRAND, theme, and the
-- widget makers}. Every widget looks right with rounded and with square edges.
local LK = LeonKit and LeonKit.loading
if not LK then return end

function LK.makeKit(NS)
  if NS.kit then return NS.kit end
  local SK = NS.skin
  local lum, hex = SK.lum, SK.hex
  local look = NS.look()
  local TH = NS.themeOf((NS.themeKey and NS.themeKey()) or look.theme)
  local A = TH[3]
  SK.square = look.edges == "square"
  SK.depth = (NS.depth and NS.depth()) or 0
  SK.glassOn = (NS.glass and NS.glass()) or false
  local S = SK.slate
  local th = function(c) return SK.themed(c, A) end
  local C = {
    bg = th(S.bg), card = th(S.card), card2 = th(S.raised), deep = th(S.inset), edge = th(S.edge), line = {A[1], A[2], A[3]},
    ink = lum(A) > 0.5 and {0.063, 0.086, 0.102} or {1, 1, 1},
    text = S.text, mute = S.mute, gold = {1, 0.83, 0.35}, red = {1, 0.42, 0.5}, green = {0.31, 0.88, 0.63},
  }
  NS.C.brand = hex(A)
  SK.C, SK.theme = C, TH[1]
  local FONT = SK.font("Inter-Regular.ttf", STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
  local BOLD = SK.font("Inter-SemiBold.ttf", FONT)
  local BRAND = SK.font("GreatVibes-Regular.ttf", "Fonts\\MORPHEUS.TTF")
  local K = {C = C, FONT = FONT, BOLD = BOLD, BRAND = BRAND, theme = TH}
  NS.kit = K

  function K.tex(parent, layer, c, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
    return t
  end
  function K.text(parent, size, c, font, layer)
    local s = parent:CreateFontString(nil, layer or "OVERLAY")
    s:SetFont(font or FONT, size or 12, "")
    s.lkSize = size or 12
    local col = c or C.text
    s:SetTextColor(col[1], col[2], col[3], col[4] or 1)
    s:SetJustifyH("LEFT")
    s:SetWordWrap(false)
    return s
  end
  -- a rounded slate fill and outline on f (f.bg, f.edge)
  function K.dress(f, c, a, ec, r)
    f.bg = SK.shape(f, "BACKGROUND", c, a, r)
    f.edge = SK.shape(f, "BORDER", ec or C.edge, 1, r, true)
    return f
  end
  function K.card(parent, w, h, c)
    local f = CreateFrame("Frame", nil, parent)
    if w then f:SetSize(w, h) end
    K.dress(f, c or C.card, SK.cardA or 1, C.edge, SK.radius(12, h))
    SK.lift(f, SK.radius(12, h))
    if f.bg then table.insert(SK.cards, {f, f.bg, c or C.card}) end
    return f
  end
  -- small grey capitals over a group
  function K.label(parent, s)
    local t = K.text(parent, 10, C.mute, BOLD)
    t:SetText(string.upper(s))
    return t
  end
  -- (2.11.0) an x at the right end of a search box (holder: its dressed frame; e: the edit box inside it, which must
  -- leave 28 on the right). It shows only while there's text; a click empties the box, lets go of the cursor and
  -- calls onClear. It's only text, no fill, so it looks the same with square or rounded edges. Call it after the box's
  -- own OnTextChanged is set: it runs that first, then shows or hides the x.
  function K.clear(holder, e, onClear)
    local x = CreateFrame("Button", nil, holder)
    x:SetSize(22, 22)
    x:SetPoint("RIGHT", holder, "RIGHT", -4, 0)
    x:SetFrameLevel((e:GetFrameLevel() or 1) + 2)
    x.t = K.text(x, 13, C.mute, BOLD)
    x.t:SetPoint("CENTER", 0, 1)
    x.t:SetText("x")
    x.box = e
    function x:Sync() self:SetShown((self.box:GetText() or "") ~= "") end
    local own = e:GetScript("OnTextChanged")
    e:SetScript("OnTextChanged", function(self, user)
      x.fired = true
      if own then own(self, user) end
      x:Sync()
    end)
    x:SetScript("OnClick", function(self)
      self.fired = false
      e:SetText("")
      -- the game runs OnTextChanged on SetText; if it didn't, run it here so the page catches up
      if not self.fired then e:GetScript("OnTextChanged")(e, false) end
      e:ClearFocus()
      if onClear then onClear() end
      self:Sync()
    end)
    x:SetScript("OnEnter", function(self)
      self.t:SetTextColor(C.text[1], C.text[2], C.text[3])
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(SK.T("Clear the search"))
      GameTooltip:Show()
    end)
    x:SetScript("OnLeave", function(self)
      self.t:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
      if GameTooltip then GameTooltip:Hide() end
    end)
    x:Sync()
    return x
  end
  -- a button: raised slate, or (primary, or on) the accent with ink-coloured text
  function K.button(parent, txt, w, h, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or 24)
    local r = SK.radius(8, h or 24)
    K.dress(b, primary and C.line or C.card2, 1, primary and C.line or C.edge, r)
    SK.lift(b, r)
    b.hl = SK.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.07, r)
    b.t = K.text(b, 12, primary and C.ink or C.text, BOLD)
    b.t:SetPoint("CENTER")
    b.t:SetText(txt)
    b.primary = primary
    function b:SetLabel(s) self.t:SetText(s) end
    function b:SetOn(on)
      self.on = on
      local c = (on or self.primary) and C.line or C.card2
      if self.bg then self.bg:SetColorTexture(c[1], c[2], c[3], 1) end
      local tc = (on or self.primary) and C.ink or C.text
      self.t:SetTextColor(tc[1], tc[2], tc[3])
    end
    -- greyed out and unclickable, with a reason in its tooltip
    function b:SetUsable(ok, why)
      self.why = (not ok) and why or nil
      if self.SetEnabled then self:SetEnabled(ok and true or false) end
      self:SetAlpha(ok and 1 or 0.45)
    end
    b:SetScript("OnEnter", function(self)
      if not (self.tip or self.why) or not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.t:GetText() or "")
      if self.tip then GameTooltip:AddLine(self.tip, 1, 1, 1, true) end
      if self.why then GameTooltip:AddLine(self.why, 1, 0.42, 0.5, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
    return b
  end
  -- a thin progress bar in the accent
  function K.bar(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.track = SK.shape(f, "BACKGROUND", {1, 1, 1}, 0.08, 4)
    f.fill = K.tex(f, "ARTWORK", C.line)
    f.fill:SetPoint("TOPLEFT"); f.fill:SetPoint("BOTTOMLEFT")
    f.w = w
    function f:Set(frac)
      frac = math.max(0, math.min(1, frac or 0))
      self.fill:SetWidth(math.max(0.01, self.w * frac))
      self.fill:SetShown(frac > 0)
    end
    f:Set(0)
    return f
  end
  -- (LeonKit 5) a label that's wider than its button steps down a size at a time (to 9), so it never spills over
  function K.fitText(fs, maxW)
    if not (fs and fs.GetStringWidth and fs.GetFont) then return end
    local file, size, flags = fs:GetFont()
    size = size or 12
    while size > 9 do
      local wd = fs:GetStringWidth()
      if type(wd) ~= "number" or wd <= maxW then return end
      size = size - 1
      fs:SetFont(file, size, flags or "")
    end
  end
  -- a row of choices; get() returns the current value, set(v) picks one
  function K.seg(parent, opts, get, set, w)
    local f = CreateFrame("Frame", nil, parent)
    local x = 0
    f.btns = {}
    for _, o in ipairs(opts) do
      local b = K.button(f, o[2], w or 70, 22)
      b:SetPoint("TOPLEFT", x, 0)
      b.value = o[1]
      b.tip = o[3]
      K.fitText(b.t, (w or 70) - 10)
      b:SetScript("OnClick", function() set(o[1]); f:Sync() end)
      table.insert(f.btns, b)
      x = x + (w or 70) + 6
    end
    f:SetSize(math.max(1, x - 6), 22)
    function f:Sync() local v = get(); for _, b in ipairs(self.btns) do b:SetOn(b.value == v) end end
    f:Sync()
    return f
  end
  -- an on/off box with a label
  function K.toggle(parent, txt, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(240, 20)
    b.box = CreateFrame("Frame", nil, b)
    b.box:SetSize(16, 16); b.box:SetPoint("LEFT")
    K.dress(b.box, C.deep, 1, C.edge, 4)
    b.dot = SK.shape(b.box, "ARTWORK", C.line, 1, 4, nil, nil, {3, -3, -3, 3})
    b.t = K.text(b, 12, C.text)
    b.t:SetPoint("LEFT", b.box, "RIGHT", 8, 0)
    b.t:SetText(txt)
    function b:Sync() if self.dot then self.dot:SetShown(get() and true or false) end end
    b:SetScript("OnClick", function(self) set(not get()); self:Sync() end)
    b:Sync()
    return b
  end
  -- the game's item icon for an id
  function K.icon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
  end

  -- a list of rows that scrolls with the mouse wheel. cols: {{title, width, get(row) -> text, right = true,
  -- icon = true (get returns a texture), button = "label" with click(row)}}. onClick(row) for the whole row.
  -- (2.10.0) onSort(key): columns with sort = key get a clickable title; L.sortKey and L.sortDesc mark the one in use
  function K.list(parent, w, h, cols, rowH, onClick, onSort)
    rowH = rowH or 22
    local L = K.card(parent, w, h, C.deep)
    L.cols, L.data, L.off = cols, {}, 0
    L.n = math.max(1, math.floor((h - 30) / rowH))
    L.heads = {}
    local x = 10
    for _, c in ipairs(cols) do
      c.x = x
      if c[1] and c[1] ~= "" then
        local hd = K.label(L, c[1])
        hd:SetPoint("TOPLEFT", x, -9)
        if c.right then hd:SetWidth(c[2] - 6); hd:SetJustifyH("RIGHT") end
        if c.sort and onSort then
          local b = CreateFrame("Button", nil, L)
          b:SetPoint("TOPLEFT", x - 4, -4); b:SetSize(c[2], 20)
          b:SetScript("OnClick", function() onSort(c.sort) end)
          b.tip = SK.T("Click to sort by this; click again to turn it round.")
          b.hd, b.col = hd, c
          table.insert(L.heads, b)
        end
      end
      x = x + c[2]
    end
    L.rows = {}
    for i = 1, L.n do
      local r = CreateFrame("Button", nil, L)
      r:SetSize(w - 12, rowH)
      r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * rowH)
      r.hl = SK.shape(r, "HIGHLIGHT", {1, 1, 1}, 0.05, 4)
      r.sel = SK.shape(r, "BACKGROUND", C.line, 0.14, 4)
      r.sel:Hide()
      r.cells = {}
      for k, c in ipairs(cols) do
        if c.icon then
          local t = K.icon(r, rowH - 6)
          t:SetPoint("LEFT", c.x - 6, 0)
          r.cells[k] = t
        elseif c.spark then
          local sp = K.spark(r, c[2] - 8, rowH - 8)
          sp.n = c.n
          sp:SetPoint("LEFT", c.x - 6, 0)
          r.cells[k] = sp
        elseif c.button then
          local b = K.button(r, c.button, c[2] - 8, rowH - 4)
          b:SetPoint("LEFT", c.x - 6, 0)
          b:SetScript("OnClick", function() if r.row and c.click then c.click(r.row) end end)
          r.cells[k] = b
        else
          local t = K.text(r, 12, C.text)
          t:SetPoint("LEFT", c.x - 6, 0)
          t:SetWidth(c[2] - 6)
          if c.right then t:SetJustifyH("RIGHT") end
          r.cells[k] = t
        end
      end
      r:SetScript("OnClick", function(self) if self.row and onClick then onClick(self.row) end end)
      -- a row's tooltip: L.tipFn(row frame, row data), set by the page
      r:SetScript("OnEnter", function(self)
        if not (self.row and L.tipFn and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        L.tipFn(self, self.row)
        GameTooltip:Show()
      end)
      r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      L.rows[i] = r
    end
    L.empty = K.text(L, 12, C.mute)
    L.empty:SetPoint("TOP", 0, -60)
    L.empty:SetWidth(w - 40); L.empty:SetJustifyH("CENTER"); L.empty:SetWordWrap(true)
    L.more = K.text(L, 10, C.mute)
    L.more:SetPoint("BOTTOMRIGHT", -10, 6)
    L:EnableMouseWheel(true)
    L:SetScript("OnMouseWheel", function(self, d)
      self.off = math.max(0, math.min(math.max(0, #self.data - self.n), self.off - d * 3))
      self:Draw()
    end)
    function L:SetData(d, emptyText)
      self.data = d or {}
      self.emptyText = emptyText
      self.off = math.max(0, math.min(self.off, math.max(0, #self.data - self.n)))
      self:Draw()
    end
    function L:Draw()
      for _, b in ipairs(self.heads) do
        local on = self.sortKey == b.col.sort
        b.hd:SetText(b.col[1] .. (on and (self.sortDesc and "  v" or "  ^") or ""))
        b.hd:SetTextColor(on and C.line[1] or C.mute[1], on and C.line[2] or C.mute[2], on and C.line[3] or C.mute[3])
      end
      for i, r in ipairs(self.rows) do
        local row = self.data[self.off + i]
        r.row = row
        if row then
          r:Show()
          r.sel:SetShown(row == self.selected or (self.chosen and self.chosen(row)) or false)
          for k, c in ipairs(self.cols) do
            local cell = r.cells[k]
            if c.icon then cell:SetTexture(c[3](row))
            elseif c.spark then cell:Set(c[3](row))
            elseif c.button then
              local ok, why = true, nil
              if c.usable then ok, why = c.usable(row) end
              cell:SetUsable(ok, why)
            else cell:SetText(c[3](row) or "") end
          end
        else r:Hide() end
      end
      self.empty:SetText(#self.data == 0 and (self.emptyText or "") or "")
      self.more:SetText(#self.data > self.n and string.format("%d-%d of %d  (scroll)", self.off + 1, math.min(#self.data, self.off + self.n), #self.data) or "")
    end
    -- (2.5.0) scroll so a row shows
    function L:ScrollTo(row)
      for i, r in ipairs(self.data) do
        if r == row then
          if i <= self.off then self.off = i - 1
          elseif i > self.off + self.n then self.off = i - self.n end
          self:Draw()
          return true
        end
      end
    end
    return L
  end

  -- (2.3.0) a chart: lines (and bars) over a run of days, with a few gridlines and their values, and each day's numbers
  -- on mouse-over. f:Plot(series, opt): series = {{name, values = {v or nil, ...}, color = {r, g, b}, bar = true}};
  -- opt = {fmt = function(v) -> text, left = "first label", right = "last label", labels = {per point, for the tooltip},
  -- zero = true (start the scale at 0)}. Bars share the bottom quarter; lines use the whole height.
  -- The modern client draws lines (CreateLine); without it, each point is a dot.
  function K.chart(parent, w, h)
    local f = K.card(parent, w, h, C.deep)
    f.w, f.h = w, h
    f.padL, f.padR, f.padT, f.padB = 64, 12, 12, 22
    f.pool, f.used = {line = {}, dot = {}, bar = {}, hit = {}}, {}
    f.grid, f.gridT = {}, {}
    for i = 1, 4 do
      local g = K.tex(f, "BORDER", {1, 1, 1}, 0.06); g:SetHeight(1)
      local t = K.text(f, 9, C.mute); t:SetJustifyH("RIGHT"); t:SetWidth(f.padL - 8)
      f.grid[i], f.gridT[i] = g, t
    end
    f.left = K.text(f, 9, C.mute); f.left:SetPoint("BOTTOMLEFT", f.padL, 5)
    f.right = K.text(f, 9, C.mute); f.right:SetPoint("BOTTOMRIGHT", -f.padR, 5); f.right:SetJustifyH("RIGHT")
    f.empty = K.text(f, 12, C.mute); f.empty:SetPoint("CENTER"); f.empty:SetJustifyH("CENTER")
    f.mark = K.tex(f, "OVERLAY", {1, 1, 1}, 0.25); f.mark:SetWidth(1); f.mark:Hide()
    local function get(kind, make)
      f.used[kind] = (f.used[kind] or 0) + 1
      local x = f.pool[kind][f.used[kind]]
      if not x then x = make(); f.pool[kind][f.used[kind]] = x end
      if not x then f.used[kind] = f.used[kind] - 1; return nil end
      x:Show()
      return x
    end
    function f:Plot(series, opt)
      opt = opt or {}
      for kind, list in pairs(self.pool) do for _, x in ipairs(list) do x:Hide() end end
      self.used = {}
      self.series, self.opt = series, opt
      local n = 0
      local lo, hi = math.huge, -math.huge
      local barHi = 0
      -- a series has holes (days without a scan), so its length is its highest day, or opt.n (# can't be trusted)
      for _, s in ipairs(series) do
        for i in pairs(s.values) do if type(i) == "number" and i > n then n = i end end
      end
      n = opt.n or (opt.labels and #opt.labels) or n
      for _, s in ipairs(series) do
        for i = 1, n do
          local v = s.values[i]
          if v then
            if s.bar and not opt.bars then barHi = math.max(barHi, v) else lo, hi = math.min(lo, v), math.max(hi, v) end
          end
        end
      end
      self.n = n
      local any = hi >= lo
      self.empty:SetText(any and "" or (opt.empty or SK.T("Nothing to chart yet.")))
      if opt.zero and any then lo = 0 end
      if any and hi == lo then lo, hi = lo * 0.9, hi * 1.1 + 1 end
      if any then local pad = (hi - lo) * 0.08; hi = hi + pad; if not opt.zero then lo = math.max(0, lo - pad) end end
      local W2, H2 = self.w - self.padL - self.padR, self.h - self.padT - self.padB
      self.W2, self.H2, self.lo, self.hi = W2, H2, lo, hi
      local fmt = opt.fmt or function(v) return tostring(math.floor(v + 0.5)) end
      for i = 1, 4 do
        local y = self.padB + H2 * (i - 1) / 3
        local g, t = self.grid[i], self.gridT[i]
        g:ClearAllPoints(); g:SetPoint("BOTTOMLEFT", self.padL, y); g:SetPoint("BOTTOMRIGHT", -self.padR, y)
        t:ClearAllPoints(); t:SetPoint("RIGHT", self, "BOTTOMLEFT", self.padL - 6, y)
        g:SetShown(any); t:SetText(any and fmt(lo + (hi - lo) * (i - 1) / 3) or "")
      end
      self.left:SetText(any and (opt.left or "") or ""); self.right:SetText(any and (opt.right or "") or "")
      if not any or n == 0 then return end
      local function X(i) return self.padL + (n == 1 and W2 / 2 or W2 * (i - 1) / (n - 1)) end
      local function Y(v) return self.padB + H2 * (v - lo) / (hi - lo) end
      local bw = math.max(1, math.min(14, W2 / math.max(n, 1) - 2))
      -- (2.9.0) opt.bars: bars on the full scale, side by side (one per bar series), for amounts like gold
      local nb, bk = 0, {}
      if opt.bars then
        for _, s in ipairs(series) do if s.bar then nb = nb + 1; bk[s] = nb end end
        bw = math.max(2, math.min(16, (W2 / math.max(n, 1) - 4) / math.max(nb, 1)))
      end
      for _, s in ipairs(series) do
        local c = s.color or C.line
        local prevX, prevY
        for i = 1, n do
          local v = s.values[i]
          if v and s.bar and opt.bars then
            if v > 0 then
              local b = get("bar", function() return K.tex(self, "BORDER", c) end)
              if b then
                b:SetColorTexture(c[1], c[2], c[3], 0.85)
                b:ClearAllPoints()
                b:SetPoint("BOTTOM", self, "BOTTOMLEFT", X(i) + (bk[s] - (nb + 1) / 2) * (bw + 1), self.padB)
                b:SetSize(bw, math.max(1, Y(v) - self.padB))
              end
            end
          elseif v and s.bar then
            if barHi > 0 then
              local b = get("bar", function() return K.tex(self, "BORDER", c) end)
              if b then
                b:SetColorTexture(c[1], c[2], c[3], 0.35)
                b:ClearAllPoints(); b:SetPoint("BOTTOM", self, "BOTTOMLEFT", X(i), self.padB)
                b:SetSize(bw, math.max(1, H2 * 0.25 * v / barHi))
              end
            end
          elseif v then
            local x, y = X(i), Y(v)
            if prevX and self.CreateLine then
              local l = get("line", function() local l = self:CreateLine(nil, "ARTWORK"); return l end)
              if l then
                l:SetThickness(2)
                l:SetColorTexture(c[1], c[2], c[3], 1)
                l:SetStartPoint("BOTTOMLEFT", prevX, prevY); l:SetEndPoint("BOTTOMLEFT", x, y)
              end
            end
            local d = get("dot", function() return K.tex(self, "OVERLAY", c) end)
            if d then
            d:SetColorTexture(c[1], c[2], c[3], 1)
            d:ClearAllPoints(); d:SetPoint("CENTER", self, "BOTTOMLEFT", x, y); d:SetSize(n > 40 and 2 or 4, n > 40 and 2 or 4)
            end
            prevX, prevY = x, y
          else prevX, prevY = nil, nil end
        end
      end
      -- a strip per day to rest the mouse on: its numbers in a tooltip and a line down the chart
      local stripW = W2 / math.max(1, n)
      for i = 1, n do
        local hb = get("hit", function()
          local b = CreateFrame("Button", nil, self)
          b:SetScript("OnEnter", function(me)
            local ch = me.chart
            ch.mark:ClearAllPoints(); ch.mark:SetPoint("TOP", ch, "BOTTOMLEFT", me.x, ch.h - ch.padT)
            ch.mark:SetHeight(ch.H2); ch.mark:Show()
            if not GameTooltip then return end
            GameTooltip:SetOwner(me, "ANCHOR_RIGHT")
            GameTooltip:AddLine((ch.opt.labels and ch.opt.labels[me.i]) or ("Day " .. me.i))
            local fm = ch.opt.fmt or tostring
            for _, s in ipairs(ch.series) do
              local v = s.values[me.i]
              local c = s.color or C.line
              GameTooltip:AddDoubleLine(s.name or "", v and (s.fmt or fm)(v) or "-", c[1], c[2], c[3], 1, 1, 1)
            end
            -- (2.9.0) more lines for that day (what was sold and bought)
            local more = ch.opt.extra and ch.opt.extra(me.i)
            if more and #more > 0 then
              GameTooltip:AddLine(" ")
              for _, l in ipairs(more) do
                local c = l[3] or {1, 1, 1}
                GameTooltip:AddDoubleLine(l[1], l[2], c[1], c[2], c[3], 1, 1, 1)
              end
            end
            GameTooltip:Show()
          end)
          b:SetScript("OnLeave", function(me) me.chart.mark:Hide(); if GameTooltip then GameTooltip:Hide() end end)
          return b
        end)
        hb.chart, hb.i, hb.x = self, i, X(i)
        hb:ClearAllPoints(); hb:SetPoint("BOTTOMLEFT", self.padL + (i - 1) * stripW, self.padB); hb:SetSize(math.max(1, stripW), H2)
      end
    end
    return f
  end
  -- (2.3.0) a tiny chart in a list row: the last values as small bars, in the accent
  function K.spark(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.bars = {}
    function f:Set(values)
      for _, b in ipairs(self.bars) do b:Hide() end
      values = values or {}
      local n, lo, hi = self.n or 0, math.huge, -math.huge
      for i in pairs(values) do if type(i) == "number" and i > n then n = i end end
      for i = 1, n do local v = values[i]; if v then lo, hi = math.min(lo, v), math.max(hi, v) end end
      if hi < lo then return end
      local bw = math.max(1, math.floor(w / math.max(n, 1)) - 1)
      for i = 1, n do
        local v = values[i]
        if v then
          local b = self.bars[i]
          if not b then b = K.tex(self, "ARTWORK", C.line); self.bars[i] = b end
          local frac = hi > lo and (v - lo) / (hi - lo) or 0.5
          b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", (i - 1) * (bw + 1), 0)
          b:SetSize(bw, math.max(2, h * (0.2 + 0.8 * frac)))
          b:Show()
        end
      end
    end
    return f
  end

  -- ---------------------------------------------------------------- (LeonKit 1) widgets Beautiful UI added
  -- a slider: a slate track, the accent fill and a round knob; get() and set(v), v from lo to hi in steps of step.
  -- fmt(v) -> the value's text on the right
  function K.slider(parent, w, lo, hi, step, get, set, fmt)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 20)
    local s = CreateFrame("Slider", nil, f)
    s:SetPoint("LEFT"); s:SetSize(w - 56, 16)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s.track = SK.shape(s, "BACKGROUND", C.deep, 1, 4, nil, nil, {0, -5, 0, 5})
    s.trackEdge = SK.shape(s, "BORDER", C.edge, 1, 4, true, nil, {0, -5, 0, 5})
    s.fill = K.tex(s, "ARTWORK", C.line)
    s.fill:SetPoint("LEFT", 1, 0); s.fill:SetHeight(4)
    s.knob = s:CreateTexture(nil, "OVERLAY")
    s.knob:SetSize(14, 14)
    if SK.square or s.knob:SetTexture(SK.media .. "r8") == false then s.knob:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    else s.knob:SetVertexColor(C.line[1], C.line[2], C.line[3], 1) end
    s:SetThumbTexture(s.knob)
    f.value = K.text(f, 12, C.text, BOLD)
    f.value:SetPoint("RIGHT"); f.value:SetWidth(50); f.value:SetJustifyH("RIGHT")
    f.slider, f.lo, f.hi, f.step, f.syncing = s, lo, hi, step, false
    local function show(v)
      f.value:SetText(fmt and fmt(v) or tostring(v))
      local frac = (hi > lo) and (v - lo) / (hi - lo) or 0
      s.fill:SetWidth(math.max(0.01, (w - 58) * frac))
    end
    s:SetScript("OnValueChanged", function(self, v, user)
      v = math.floor((v - lo) / step + 0.5) * step + lo
      show(v)
      if f.syncing then return end
      if v ~= get() then set(v) end
    end)
    function f:Sync()
      local v = get() or lo
      self.syncing = true
      s:SetValue(v)
      self.syncing = false
      show(v)
    end
    f:Sync()
    return f
  end
  -- a dropdown of plain choices: opts = {{value, label, tip}, ...}; get() and set(v). One menu shared by all of an
  -- addon's dropdowns; a click outside it closes it.
  function K.dropdown(parent, w, opts, get, set)
    local b = K.button(parent, "", w, 24)
    b.t:SetFont(FONT, 12, "")
    b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 10, 0); b.t:SetPoint("RIGHT", -22, 0)
    b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b.arrow = b:CreateTexture(nil, "OVERLAY"); b.arrow:SetSize(14, 14); b.arrow:SetPoint("RIGHT", -4, 0)
    b.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"); b.arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
    b.opts = opts
    function b:Sync()
      local v = get()
      for _, o in ipairs(self.opts) do if o[1] == v then self:SetLabel(o[2]); return end end
      self:SetLabel(tostring(v or ""))
    end
    b:SetScript("OnClick", function(self) K.menu(self, self.opts, get(), function(v) set(v); self:Sync() end) end)
    b:Sync()
    return b
  end
  -- the shared plain menu under anchor: one row per choice, the current one lit
  function K.menu(anchor, opts, cur, pick)
    local M = K.plainMenu
    local top = anchor:GetParent() or UIParent
    while top.GetParent and top:GetParent() and top:GetParent() ~= UIParent do top = top:GetParent() end
    if not M then
      M = K.card(UIParent, 200, 100, C.card)
      M.solid = true
      -- above everything, so it also opens over move-frames mode's cards
      M:SetFrameStrata("FULLSCREEN_DIALOG"); M:EnableMouse(true); M:SetClampedToScreen(true)
      M.rows = {}
      M.catch = CreateFrame("Button", nil, UIParent)
      M.catch:SetAllPoints(UIParent); M.catch:SetFrameStrata("FULLSCREEN_DIALOG"); M.catch:Hide()
      M.catch:SetScript("OnClick", function() M:Hide() end)
      M:SetScript("OnHide", function() M.catch:Hide() end)
      K.plainMenu = M
    end
    if M:IsShown() and M.anchor == anchor then M:Hide(); return end
    M.anchor = anchor
    local w = math.max(160, anchor:GetWidth() or 160)
    for _, r in ipairs(M.rows) do r:Hide() end
    for i, o in ipairs(opts) do
      local r = M.rows[i]
      if not r then
        r = K.button(M, "", w - 12, 24)
        r.t:SetFont(FONT, 12, ""); r.t:ClearAllPoints(); r.t:SetPoint("LEFT", 10, 0); r.t:SetJustifyH("LEFT")
        r:SetScript("OnClick", function(self) M:Hide(); if self.pick then self.pick(self.value) end end)
        M.rows[i] = r
      end
      r:SetSize(w - 12, 24)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 26)
      r.value, r.pick, r.tip = o[1], pick, o[3]
      r:SetLabel(o[2]); r:SetOn(o[1] == cur); r:Show()
    end
    M:SetSize(w, #opts * 26 + 10)
    M:ClearAllPoints(); M:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    M:SetFrameLevel((anchor:GetFrameLevel() or 1) + 30)
    M.catch:SetFrameLevel(M:GetFrameLevel() - 1)
    M.catch:Show(); M:Show()
    return M
  end
  -- a one-line text box in a slate inset; onEnter(text) when Enter is pressed
  function K.edit(parent, w, onEnter)
    local h = CreateFrame("Frame", nil, parent)
    h:SetSize(w, 24)
    K.dress(h, C.deep, 1, C.edge, 8)
    local e = CreateFrame("EditBox", nil, h)
    e:SetPoint("TOPLEFT", 8, -2); e:SetPoint("BOTTOMRIGHT", -8, 2)
    e:SetAutoFocus(false)
    e:SetFont(FONT, 12, "")
    e:SetTextColor(C.text[1], C.text[2], C.text[3])
    e:SetMaxLetters(40)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if onEnter then onEnter(self:GetText() or "") end end)
    h.box = e
    function h:GetText() return self.box:GetText() or "" end
    function h:SetText(t) self.box:SetText(t or "") end
    return h
  end
  -- a heading in the theme's colour with an optional note under it; returns the y under them
  function K.heading(parent, text, note, w, x, y)
    x, y = x or 14, y or -12
    local t = K.text(parent, 14, C.line, BOLD)
    t:SetPoint("TOPLEFT", x, y); t:SetText(text)
    if not note or note == "" then return y - 26, t end
    local n = K.text(parent, 11, C.mute)
    n:SetPoint("TOPLEFT", x, y - 20); n:SetWidth(w or 300); n:SetWordWrap(true); n:SetText(note)
    return y - 20 - K.textH(n) - 10, t, n
  end
  -- (MINOR 2) the height a font string's text takes once wrapped at its width: the game's measure, or (before the font
  -- is ready, or outside the game) an estimate from its length. Cards size themselves from it, so a note that wraps to
  -- three lines pushes what's under it down instead of running into it.
  function K.textH(fs)
    local size = fs.lkSize or 12
    local line = math.ceil(size * 1.25)
    local h = fs.GetStringHeight and fs:GetStringHeight()
    if type(h) == "number" and h > 0 then return math.max(line, math.ceil(h)) end
    local w, sw = fs:GetWidth(), fs:GetStringWidth()
    local lines = 1
    if fs.CanWordWrap and fs:CanWordWrap() == false then return line end
    if type(w) == "number" and w > 0 and type(sw) == "number" then lines = math.max(1, math.ceil(sw / w)) end
    return lines * line
  end
  return K
end
