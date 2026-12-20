-- LeonKit: the look. Soft Slate (from Leon's Academy 3.0): solid slate cards with rounded corners, the Inter font, and
-- the theme's colour as the accent and through the slate. One white rounded rectangle per corner size (Media\r4, r8,
-- r12 and their 1px outlines r4e, r8e, r12e, drawn by tools/build_media.py) is tinted per use and stretched by
-- 9-slice. New files in an addon folder need a full game restart: until then SetTexture and SetFont say false, and the
-- window falls back to square cards and the game's own font.
-- LK.installSkin(NS) runs from LK.attach: it gives the addon NS.THEMES, NS.themeOf, NS.skin (SK), NS.themeArt and
-- NS.makeKit. The addon supplies NS.look() (its saved theme, edges, artLevel, artPick) and, optionally,
-- NS.themeKey() (the theme in use, when the saved value is something like "class") and NS.classTheme().
-- The kit is built once, after saved data loads (the theme decides the colours); a theme change shows after Reload UI.
local LK = LeonKit and LeonKit.loading
if not LK then return end

function LK.installSkin(NS)
  NS = NS or {}

  -- ---------------------------------------------------------------- themes (the same list as Leon's Academy)
  -- {key, name, accent, dark tint}
  NS.THEMES = {
    {"undermine", "Undermine", {0.35, 0.90, 0.55}, {0.05, 0.09, 0.06}},
    {"paladin", "Paladin", {0.96, 0.55, 0.73}, {0.13, 0.06, 0.11}},
    {"warrior", "Warrior", {0.78, 0.61, 0.43}, {0.12, 0.09, 0.06}},
    {"druid", "Druid", {1.00, 0.49, 0.04}, {0.12, 0.07, 0.03}},
    {"hunter", "Hunter", {0.67, 0.83, 0.45}, {0.07, 0.10, 0.05}},
    {"mage", "Mage", {0.25, 0.78, 0.92}, {0.04, 0.09, 0.12}},
    {"priest", "Priest", {0.95, 0.95, 0.95}, {0.09, 0.09, 0.10}},
    {"rogue", "Rogue", {1.00, 0.96, 0.41}, {0.10, 0.10, 0.05}},
    {"shaman", "Shaman", {0.00, 0.44, 0.87}, {0.03, 0.06, 0.12}},
    {"warlock", "Warlock", {0.53, 0.53, 0.93}, {0.07, 0.06, 0.13}},
    {"lightshope", "Light's Hope", {1.00, 0.83, 0.35}, {0.12, 0.10, 0.05}},
    {"scourge", "Forsaken", {0.55, 0.85, 0.35}, {0.05, 0.08, 0.05}},
    {"blackrock", "Blackrock", {1.00, 0.45, 0.15}, {0.11, 0.06, 0.04}},
    {"naxxramas", "Naxxramas", {0.55, 0.80, 1.00}, {0.04, 0.07, 0.10}},
    {"scarlet", "Scarlet Crusade", {0.90, 0.15, 0.20}, {0.11, 0.03, 0.04}},
    {"ahnqiraj", "Ahn'Qiraj", {0.95, 0.76, 0.36}, {0.12, 0.09, 0.04}},
    {"zulgurub", "Zul'Gurub", {0.35, 0.85, 0.55}, {0.05, 0.10, 0.07}},
    {"emerald", "Emerald Dream", {0.45, 0.95, 0.65}, {0.04, 0.10, 0.08}},
    {"winterspring", "Winterspring", {0.70, 0.88, 1.00}, {0.06, 0.08, 0.12}},
    {"darkmoon", "Darkmoon Faire", {0.82, 0.48, 0.96}, {0.09, 0.05, 0.12}},
  }
  function NS.themeOf(key)
    for _, t in ipairs(NS.THEMES) do if t[1] == key then return t end end
    return NS.THEMES[1]
  end

  -- ---------------------------------------------------------------- the skin
  local SK = {media = "Interface\\AddOns\\" .. (NS.ADDON or "LeonKit") .. "\\Media\\", fonts = "Interface\\AddOns\\" .. (NS.ADDON or "LeonKit") .. "\\Fonts\\"}
  NS.skin = SK
  SK.slate = {bg = {0.055, 0.075, 0.090}, card = {0.090, 0.125, 0.153}, raised = {0.114, 0.157, 0.192}, inset = {0.043, 0.063, 0.078},
    edge = {0.149, 0.196, 0.235}, text = {0.914, 0.933, 0.949}, mute = {0.620, 0.671, 0.714}}
  SK.TINT = 0.85 -- how far the slate leans toward the theme's colour (Leon's Academy 3.15.3)
  -- a font from the addon's Fonts folder, or the fallback when the file isn't there yet
  function SK.font(file, fallback)
    if SK.probeFS == nil then SK.probeFS = (UIParent and UIParent.CreateFontString) and UIParent:CreateFontString(nil, "OVERLAY") or false end
    local path = SK.fonts .. file
    -- (MINOR 6) a false answer counts only when the font string didn't take the file either, and the file is named
    if SK.probeFS and SK.probeFS:SetFont(path, 12, "") == false then
      local got = SK.probeFS.GetFont and SK.probeFS:GetFont()
      if type(got) ~= "string" or got:lower() ~= path:lower() then
        SK.fontMissing = SK.fontMissing or {}
        if type(SK.fontMissing) == "table" then SK.fontMissing[file] = true end
        return fallback
      end
    end
    return path
  end
  -- the corner sizes Media has a picture for. Any other size found no file and drew nothing in game (Leon's Academy
  -- 3.14.5), so every request snaps to one of these
  function SK.snap(r)
    r = r or 12
    if r >= 10 then return 12 elseif r >= 6 then return 8 end
    return 4
  end
  -- the corner size for a height: r12 for cards, r8 for buttons and short cards, r4 under 20 high
  function SK.radius(r, h)
    if h and h < 20 then return 4 end
    if h and h < 32 and r > 8 then return 8 end
    return r
  end
  function SK.place(t, pad)
    if pad then t:SetPoint("TOPLEFT", pad[1], pad[2]); t:SetPoint("BOTTOMRIGHT", pad[3], pad[4]) else t:SetAllPoints() end
  end
  function SK.tint(t, r, g, b, a) t:SetVertexColor(r, g, b, a or 1) end
  -- (1.1.0) Square edges (Settings > Look > Edges): every shape is a flat fill and every outline four 1px lines, so the
  -- whole window is square. Set once when the kit is built, like the theme: a change shows after Reload UI.
  -- The outline's lines answer to the same calls as one texture (colour, show, hide), so callers don't care which.
  function SK.lines(parent, layer, c, a, pad)
    local L = {}
    local x1, y1, x2, y2 = 0, 0, 0, 0
    if pad then x1, y1, x2, y2 = pad[1], pad[2], pad[3], pad[4] end
    for i, p in ipairs({{"TOPLEFT", x1, y1, "TOPRIGHT", x2, y1, "h"}, {"BOTTOMLEFT", x1, y2, "BOTTOMRIGHT", x2, y2, "h"},
        {"TOPLEFT", x1, y1, "BOTTOMLEFT", x1, y2, "v"}, {"TOPRIGHT", x2, y1, "BOTTOMRIGHT", x2, y2, "v"}}) do
      local t = parent:CreateTexture(nil, layer or "BORDER")
      t:SetColorTexture(c[1], c[2], c[3], a or 1)
      t:SetPoint(p[1], p[2], p[3]); t:SetPoint(p[4], p[5], p[6])
      if p[7] == "h" then t:SetHeight(1) else t:SetWidth(1) end
      L[i] = t
    end
    local proxy = {lines = L, square = true}
    function proxy:SetColorTexture(r, g, b, al) for _, t in ipairs(self.lines) do t:SetColorTexture(r, g, b, al or 1) end end
    proxy.SetVertexColor = proxy.SetColorTexture
    function proxy:SetAlpha(al) for _, t in ipairs(self.lines) do t:SetAlpha(al) end end
    function proxy:Show() for _, t in ipairs(self.lines) do t:Show() end end
    function proxy:Hide() for _, t in ipairs(self.lines) do t:Hide() end end
    function proxy:SetShown(on) if on then self:Show() else self:Hide() end end
    return proxy
  end
  -- a rounded shape on parent, tinted c at alpha a; edge: the outline only (nil when the files aren't there yet)
  function SK.shape(parent, layer, c, a, r, edge, sub, pad)
    r = SK.snap(r)
    if SK.square then
      if edge then return SK.lines(parent, layer, c, a or c[4] or 1, pad) end
      local f = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
      f:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
      SK.place(f, pad)
      return f
    end
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    local file = SK.media .. "r" .. r .. (edge and "e" or "")
    if SK.flat or t:SetTexture(file) == false then
      SK.flat = true
      if edge then t:Hide(); return nil end
      t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
      SK.place(t, pad)
      return t, true
    end
    local m = r + 2
    if t.SetTextureSliceMargins then
      t:SetTextureSliceMargins(m, m, m, m)
      if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end
    end
    SK.place(t, pad)
    t.SetColorTexture = SK.tint
    t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
    return t
  end
  -- (LeonKit 3) Depth: 0 flat, 1 soft, 2 deep. Set by the kit from the addon's NS.depth() (nil: flat), like the edges,
  -- so a change shows after Reload UI. Everything depth draws is a tinted corner picture or a plain fill, so it needs
  -- no new file and looks right with square edges.
  SK.depth = 0
  local WHITE = "Interface\\Buttons\\WHITE8X8"
  -- a gradient on texture t: orient "VERTICAL" (c1 bottom, c2 top) or "HORIZONTAL" (c1 left, c2 right); {r, g, b, a}
  function SK.grad(t, orient, c1, c2)
    local ok = CreateColor and pcall(t.SetGradient, t, orient, CreateColor(c1[1], c1[2], c1[3], c1[4]), CreateColor(c2[1], c2[2], c2[3], c2[4]))
    if not ok and t.SetGradientAlpha then ok = pcall(t.SetGradientAlpha, t, orient, c1[1], c1[2], c1[3], c1[4], c2[1], c2[2], c2[3], c2[4]) end
    if not ok then t:SetColorTexture(c2[1], c2[2], c2[3], (c1[4] + c2[4]) / 2) end
    return t
  end
  -- a plain white texture to put a gradient on
  function SK.wash(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer or "OVERLAY", nil, sub)
    t:SetTexture(WHITE)
    return t
  end
  -- D1 and D2: a soft shadow under f (two dark shapes, offset down, the wider one fainter) and a 1px light line along
  -- its top edge, as if lit from above. r: f's corner size. Nothing at depth 0; drawn once (f.lift).
  -- (LeonKit 4) glass: a frame out in the world (world = true) gets a darker, deeper fill, so text stands out on any
  -- ground, and a faint sheen over its top half, the look of Leon's Academy's cards over its picture. SK.glassOn
  -- comes from the addon's NS.glass() (nil: off).
  SK.glassOn = false
  function SK.glass(f, r)
    if not (SK.glassOn and f) or rawget(f, "glassy") then return end
    local C = SK.C
    local bg = rawget(f, "bg")
    if bg and C then bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], SK.glassA or 0.86) end
    local sh = SK.shape(f, "BORDER", {1, 1, 1}, 1, r or 8, false, 1)
    if sh then
      sh:ClearAllPoints(); sh:SetPoint("TOPLEFT", 1, -1); sh:SetPoint("TOPRIGHT", -1, -1); sh:SetPoint("BOTTOM", f, "CENTER", 0, 0)
      SK.grad(sh, "VERTICAL", {1, 1, 1, 0}, {1, 1, 1, 0.07})
    end
    f.glassy = sh or true
  end
  function SK.lift(f, r, world)
    if world then SK.glass(f, r) end
    if SK.depth <= 0 or not f or rawget(f, "lift") then return f and rawget(f, "lift") end
    local d = SK.depth
    r = SK.snap(r or 8)
    local k = {0, 0, 0}
    local near = SK.shape(f, "BACKGROUND", k, d >= 2 and 0.34 or 0.24, r, false, -8, {-2, 0, 2, -3})
    local far = SK.shape(f, "BACKGROUND", k, d >= 2 and 0.18 or 0.10, 12, false, -8, {-5, 2, 5, -7})
    local top = f:CreateTexture(nil, "BORDER", nil, 2)
    top:SetColorTexture(1, 1, 1, d >= 2 and 0.10 or 0.07)
    local inset = SK.square and 1 or math.max(2, r - 2)
    top:SetPoint("TOPLEFT", inset, -1); top:SetPoint("TOPRIGHT", -inset, -1); top:SetHeight(1)
    f.lift = {near = near, far = far, top = top}
    return f.lift
  end
  -- D5: a strip of colour c (the theme's accent) at the top of a card, h high, fading out downward
  function SK.header(f, h, c, r)
    if SK.depth <= 0 or not f then return nil end
    local a = SK.depth >= 2 and 0.26 or 0.18
    local t = SK.shape(f, "BACKGROUND", {1, 1, 1}, 1, r or 12, false, 1, {1, -1, -1, 0})
    if not t then return nil end
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", 1, -1); t:SetPoint("TOPRIGHT", -1, -1); t:SetHeight(h or 24)
    SK.grad(t, "VERTICAL", {c[1], c[2], c[3], 0}, {c[1], c[2], c[3], a})
    f.headStrip = t
    return t
  end
  -- D6 and D8: a glow of shape r round f, spread px out, hidden until SK.glowOn(g, colour)
  function SK.glow(f, r, spread)
    local s = spread or 4
    local g = SK.shape(f, "BACKGROUND", {1, 1, 1}, 0, r or 12, false, -7, {-s, s, s, -s})
    if g then g:Hide() end
    return g
  end
  function SK.glowOn(g, c, a)
    if not g then return end
    if c then g:SetColorTexture(c[1], c[2], c[3], a or (SK.depth >= 2 and 0.6 or 0.45)); g:Show() else g:Hide() end
  end
  local function lum(c) return c[1] * 0.299 + c[2] * 0.587 + c[3] * 0.114 end
  -- c moved SK.TINT of the way toward the accent, the accent first brought to c's brightness (the hue moves, not the light)
  function SK.themed(c, acc, k)
    k = k or SK.TINT
    local la = lum(acc)
    if la <= 0 then return {c[1], c[2], c[3], 1} end
    local f = lum(c) / la
    local out = {}
    for i = 1, 3 do out[i] = math.max(0, math.min(1, c[i] * (1 - k) + acc[i] * f * k)) end
    out[4] = 1
    return out
  end
  local function hex(c) return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end


  -- ---------------------------------------------------------------- (2.2.0) glass: the theme's art behind the window
  -- Ported from Leon's Academy 3.15 (UI.lua's theme art, Themes.lua's dropdowns and strength), so both addons look and
  -- pick themes the same way. The theme's loading screen fills the window; a slate shade sits over it, and the cards
  -- let a little of it through. How strongly it shows is Settings > Look > Game art: Off, Soft, Medium (the default),
  -- Strong. The picture and the strength change at once; the theme (its colours) after Reload UI.
  -- The themes in two groups, each A to Z: the nine classes, then places from the world.
  NS.THEME_CLASS = {druid = true, hunter = true, mage = true, paladin = true, priest = true, rogue = true, shaman = true,
    warlock = true, warrior = true}
  function NS.themeGroups()
    local g = {{name = "Classes", list = {}}, {name = "Places", list = {}}}
    for _, t in ipairs(NS.THEMES) do table.insert(g[NS.THEME_CLASS[t[1]] and 1 or 2].list, t) end
    for _, x in ipairs(g) do table.sort(x.list, function(a, b) return a[2] < b[2] end) end
    return g
  end
  function NS.themeOrder()
    local out = {}
    for _, g in ipairs(NS.themeGroups()) do for _, t in ipairs(g.list) do table.insert(out, {t, g.name}) end end
    return out
  end
  -- (2.14.0) Theme art: each theme's loading screens from the game. (3.11.0) The Theme art page is gone: the header's
  -- art dropdown and Settings > Look pick the picture, with a large preview on hover. The pictures are the game's own
  -- files, shown by file ID (and path, where the game has one); nothing is copied into the addon. A theme whose picture this client doesn't have gets a plain backdrop.
  local ART = {}
  NS.themeArt = ART
  local LSP = "Interface\\Glues\\LoadingScreens\\"
  -- {file ID, path (nil when the game's name for it isn't known), name, wide (16:9; the old ones are 4:3)}
  ART.screens = {
    strat = {131871, LSP .. "LoadScreenStrathome", "Stratholme"},
    scholo = {131868, LSP .. "LoadScreenScholomance", "Scholomance"},
    wsg = {131883, LSP .. "LoadScreenWarsongGulch", "Warsong Gulch"},
    av = {131861, LSP .. "LoadScreenPvPBattleground", "Alterac Valley"},
    ab = {131820, LSP .. "LoadScreenArathiBasin", "Arathi Basin"},
    maraudon = {131850, LSP .. "LoadScreenMaraudon", "Maraudon"},
    kalimdor = {131848, LSP .. "LoadScreenKalimdor", "Kalimdor"},
    ek = {131839, LSP .. "LoadScreenEasternKingdom", "Eastern Kingdoms"},
    wc = {131882, LSP .. "LoadScreenWailingCaverns", "Wailing Caverns"},
    rfk = {131865, LSP .. "LoadScreenRazorfenKraul", "Razorfen Kraul"},
    dm = {131835, LSP .. "LoadScreenDireMaul", "Dire Maul"},
    st = {131872, LSP .. "LoadScreenSunkenTemple", "Sunken Temple"},
    uld = {131876, LSP .. "LoadScreenUldaman", "Uldaman"},
    vc = {131833, LSP .. "LoadScreenDeadmines", "The Deadmines"},
    stocks = {131870, LSP .. "LoadScreenStormwindStockade", "The Stockade"},
    rfc = {131862, LSP .. "LoadScreenRagefireChasm", "Ragefire Chasm"},
    rfd = {131864, LSP .. "LoadScreenRazorfenDowns", "Razorfen Downs"},
    sfk = {131869, LSP .. "LoadScreenShadowfangKeep", "Shadowfang Keep"},
    brs = {131825, LSP .. "LoadScreenBlackrockSpire", "Blackrock Spire"},
    brd = {131824, LSP .. "LoadScreenBlackrockDepths", "Blackrock Depths"},
    mc = {131851, LSP .. "LoadScreenMoltenCore", "Molten Core"},
    bwl = {131827, LSP .. "LoadScreenBlackwingLair", "Blackwing Lair"},
    naxx = {131854, LSP .. "LoadScreenNaxxramas", "Naxxramas"},
    sm = {131852, LSP .. "LoadScreenMonastery", "Scarlet Monastery"},
    gnomer = {131841, LSP .. "LoadScreenGnomeregan", "Gnomeregan"},
    aq40 = {131819, LSP .. "LoadScreenAhnQiraj40man", "Temple of Ahn'Qiraj"},
    aq20 = {131818, LSP .. "LoadScreenAhnQiraj20man", "Ruins of Ahn'Qiraj"},
    zg = {131886, LSP .. "LoadScreenZulGurub", "Zul'Gurub"},
    zf = {131885, LSP .. "LoadScreenZulFarrak", "Zul'Farrak"},
    -- WoW: Forever's own (their file names aren't known, so by file ID)
    hyjal = {7963778, nil, "Hyjal Summit", true},
    barrow = {7963774, nil, "The Barrow Deeps", true},
    alcaz = {7963734, nil, "Alcaz Prison", true},
    drowned = {7963741, nil, "The Drowned City", true},
    kroldok = {7963780, nil, "Krol'dok Stronghold", true},
    shaper = {7963783, nil, "The Shaper's Terrace", true},
    blackmaw = {7963784, nil, "Blackmaw Hold", true},
    darkspear = {8423398, nil, "Darkspear Islands", true},
    fkalimdor = {7963779, nil, "Kalimdor (Forever)", true},
    fek = {7963776, nil, "Eastern Kingdoms (Forever)", true},
    fdalaran = {7963775, nil, "Dalaran (Forever)", true},
    fironforge = {7963781, nil, "Old Ironforge (Forever)", true},
    flordaeron = {7963782, nil, "Ruins of Lordaeron (Forever)", true},
    fexcavation = {7963777, nil, "Excavation Site (Forever)", true},
    fzephras = {7950679, nil, "Zephras Isle (Forever)", true},
    -- newer ones that may or may not be in this client
    lighthope = {1272375, LSP .. "LoadingScreen_LightHopesChapel", "Light's Hope Chapel", true},
    scarletraid = {6422642, LSP .. "LoadScreen_Classic_ScarletRaid", "Scarlet Enclave", true},
    greendragon = {6730949, LSP .. "LoadScreen_Classic_GreenDragonRaid", "Emerald Dream (green dragons)", true},
    crystalvale = {6650900, LSP .. "LoadScreen_Classic_CrystalVale", "Crystal Vale", true},
    demonfall = {6213069, LSP .. "LoadScreen_Classic_Demon_Fall_Canyon", "Demon Fall Canyon", true},
    stormcliffs = {6213070, LSP .. "LoadScreen_Classic_Storm_Cliffs", "Storm Cliffs", true},
    kzcrypts = {6514589, LSP .. "LoadScreen_Classic_KarazhanCrypts", "Karazhan Crypts", true},
    dmf = {2821800, LSP .. "LoadScreenDarkmoonIsland_ClassicLogo", "Darkmoon Island"},
    dmf2 = {534166, LSP .. "LoadScreenDarkmoonIsland", "Darkmoon Island (later)"},
    undermine = {6392587, LSP .. "Expansion10\\Main\\LoadScreen_Zone_Undermine", "Undermine", true},
    casino = {6404488, LSP .. "Expansion10\\Main\\LoadScreen_Raid_Casino", "Liberation of Undermine", true},
  }
  -- (3.3.0) the five 3.0 ideas are themes now (NS.THEMES); nothing is left here only to try
  ART.ideas = {}
  -- each theme's pictures, best fit first; "ej:<instance>" is that instance's picture in the Encounter Journal
  ART.pick = {
    paladin = {"strat", "lighthope", "scholo", "ej:Stratholme"},
    warrior = {"wsg", "av", "ab", "kroldok"},
    druid = {"hyjal", "maraudon", "greendragon", "kalimdor"},
    hunter = {"fkalimdor", "wc", "rfk", "fzephras", "kalimdor"},
    mage = {"fdalaran", "dm", "crystalvale", "ej:Dire Maul"},
    priest = {"shaper", "fironforge", "st", "ek"},
    rogue = {"alcaz", "vc", "stocks", "ej:The Deadmines"},
    shaman = {"darkspear", "drowned", "rfc", "stormcliffs"},
    warlock = {"scholo", "dm", "demonfall", "kzcrypts"},
    lightshope = {"lighthope", "fek", "ek", "strat"},
    scourge = {"flordaeron", "sfk", "strat", "rfd"},
    blackrock = {"brs", "brd", "mc", "bwl", "ej:Blackrock Spire"},
    naxxramas = {"naxx", "ej:Naxxramas", "flordaeron", "ek"},
    scarlet = {"sm", "scarletraid", "ej:Scarlet Monastery"},
    undermine = {"undermine", "casino", "gnomer", "fexcavation"},
    ahnqiraj = {"aq40", "aq20", "uld", "ej:Ahn'Qiraj"},
    zulgurub = {"zg", "zf", "st", "ej:Zul'Gurub"},
    emerald = {"greendragon", "hyjal", "barrow", "maraudon"},
    winterspring = {"blackmaw", "barrow", "kalimdor"},
    darkmoon = {"dmf", "dmf2", "ek", "kalimdor"},
  }
  -- every theme in order (3.3.0: classes, then places, each A to Z)
  function ART.themes()
    local out = {}
    for _, e in ipairs(NS.themeOrder()) do local t = e[1]; table.insert(out, {key = t[1], name = t[2], accent = t[3], tint = t[4], group = e[2]}) end
    return out
  end
  -- a theme's pictures: {key, name, id or art, path, wide, ej}
  function ART.pictures(key)
    local out = {}
    for _, k in ipairs(ART.pick[key] or {}) do
      local ej = k:match("^ej:(.+)$")
      if ej then table.insert(out, {key = k, name = ej .. " (Encounter Journal)", ej = ej})
      else
        local s = ART.screens[k]
        if s then table.insert(out, {key = k, id = s[1], path = s[2], name = s[3], wide = s[4] and true or false,
          frame = not s[4] and not ART.noFrame[k]}) end
      end
    end
    return out
  end
  -- is this picture in the client? "yes" (the game knows the file), "no" (it doesn't) or "maybe" (shown by file ID and
  -- the game took it, but nothing can confirm the file is there). tex, when given, gets the picture.
  ART.seen = {}
  function ART.probe(p, tex)
    local st, val
    if p.ej then
      st, val = "no", nil -- no Encounter Journal pictures: only the loading screens
    else
      val = p.id
      if p.path and GetFileIDFromPath then
        local f = GetFileIDFromPath(p.path) or GetFileIDFromPath(p.path .. ".blp")
        st = f and "yes" or "no"
        if f then val = f end
      end
    end
    if tex and val then
      local ok = tex:SetTexture(val)
      if not st then st = (ok == false and "no") or (ok and "maybe") or "maybe" end
    end
    st = st or "maybe"
    ART.seen[p.key] = st
    return st, val
  end
  -- every picture's status, for the self-check: {key, name, status}
  function ART.report(tex)
    local out, done = {}, {}
    for _, t in ipairs(ART.themes()) do
      for _, p in ipairs(ART.pictures(t.key)) do
        if not done[p.key] then done[p.key] = true; table.insert(out, {p.key, p.name, (ART.probe(p, tex))}) end
      end
    end
    return out
  end

  -- (3.0.0) the pictures a theme can use: the ones this client has (or may have), in order; "no" ones are left out
  function ART.usable(key, tex)
    local out = {}
    for _, p in ipairs(ART.pictures(key)) do
      local st, val = ART.probe(p, tex)
      if st ~= "no" and val then table.insert(out, p) end
    end
    return out
  end
  -- (3.14.6) The old 4:3 loading screens carry the game's frame: a brown band across the top with the World of Warcraft
  -- logo hanging below it, and a brown band across the bottom. Only the art between them is used: from 26% down (the
  -- logo ends at about 24%) to 80%. The bottom band's top differs by screen: 85% on Shadowfang Keep, 81% on Stratholme
  -- and Scholomance (3.15.2: 84% left a strip of it), so the cut takes the highest. The 16:9 ones, the Forever ones and
  -- the Encounter Journal pictures have no frame. ART.noFrame lists 4:3 ones without it.
  ART.FRAME = {0.26, 0.80}
  ART.noFrame = {dmf2 = true}
  -- the part of a picture that's shown: left, right, top, bottom (texture coordinates) and its width over its height
  function ART.box(p)
    local sa = p.ej and 2 or (p.wide and 16 / 9 or 4 / 3)
    if p.frame then
      local v0, v1 = ART.FRAME[1], ART.FRAME[2]
      return 0, 1, v0, v1, sa / (v1 - v0)
    end
    return 0, 1, 0, 1, sa
  end
  -- (3.0.0) fit a picture to a w x h box: fill crops it, otherwise all of it shows with bars at the sides
  function ART.fit(t, p, w, h, fill)
    t:ClearAllPoints(); t:SetPoint("CENTER")
    local u0, u1, v0, v1, sa = ART.box(p)
    local pa = w / h
    if fill then
      t:SetSize(w, h)
      if sa > pa then local f, du = pa / sa, u1 - u0; t:SetTexCoord(u0 + du * (1 - f) / 2, u1 - du * (1 - f) / 2, v0, v1)
      else local f, dv = sa / pa, v1 - v0; t:SetTexCoord(u0, u1, v0 + dv * (1 - f) / 2, v1 - dv * (1 - f) / 2) end
    else
      t:SetTexCoord(u0, u1, v0, v1)
      if sa > pa then t:SetSize(w, w / sa) else t:SetSize(h * sa, h) end
    end
  end


  local function cfg() return NS.look() end
  SK.cards = {}
  -- how strongly the art shows: 0 Off, 1 Soft, 2 Medium (the default), 3 Strong: the shade over it thins, and the cards
  -- let a little through
  SK.LEVEL = {
    name = {"Soft", "Medium", "Strong"},
    shade = {0.55, 0.34, 0.16},
    card = {1, 0.9, 0.8},
    note = {
      [0] = "Plain slate, no picture.",
      "A thick slate over the picture.",
      "The picture shows through the slate, and a little through the cards.",
      "The picture at its brightest; the cards let more of it through.",
    },
  }
  function SK.level()
    local v = tonumber(cfg().artLevel)
    if v then return math.max(0, math.min(3, math.floor(v))) end
    return 2
  end
  -- every card's fill and the shade, for the level (only while a picture is on show); menus stay solid
  function SK.applyLevel()
    local lv = SK.level()
    local on = SK.pic and lv > 0
    SK.cardA = on and SK.LEVEL.card[lv] or 1
    local C = SK.C
    if SK.shade and C then SK.shade:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], on and SK.LEVEL.shade[lv] or 0.97) end
    for _, e in ipairs(SK.cards) do
      local f, t, c = e[1], e[2], e[3]
      local a = f.solid and 1 or SK.cardA
      if t and t.SetColorTexture then t:SetColorTexture(c[1], c[2], c[3], a) end
    end
  end
  -- a theme's picture: the one you picked when this client has it, else the first it has; tex gets it when given
  function SK.picFor(key, tex)
    local A = NS.themeArt
    local want = (cfg().artPick or {})[key]
    local first, fval, got, gval
    for _, q in ipairs(A.pictures(key)) do
      local st, val = A.probe(q, tex)
      if st ~= "no" and val then
        if not first then first, fval = q, val end
        if q.key == want then got, gval = q, val end
      end
    end
    local p = got or first
    if p and tex then A.probe(p, tex) end
    return p
  end
  -- the window's picture: called when the window is built, and again when the picture or the strength changes
  function SK.drawArt()
    if not (SK.art and SK.win) then return SK.drawBacks and SK.drawBacks() end
    local p
    if SK.level() > 0 then
      p = SK.picFor(SK.theme, SK.art)
    end
    SK.pic = p
    if p then NS.themeArt.fit(SK.art, p, SK.win:GetWidth() - 4, SK.win:GetHeight() - 4, true) end
    SK.art:SetShown(p and true or false)
    SK.applyLevel()
    SK.drawBacks()
  end
  -- (LeonKit 7) the picture behind other windows too (bags, bank, the game's windows): SK.backdrop(f, r) puts the
  -- theme's picture inside f's card, under a shade thicker than the settings window's, since text there sits straight
  -- on it with no cards between. It follows Game art at once; the addon's look says whether it's on (artAll, nil: on).
  -- f's own fill moves down to sublevel -6 so the picture (-5) and shade (-4) sit over it and under everything else.
  SK.backs = {}
  SK.LEVEL.wshade = {0.80, 0.66, 0.50}
  function SK.backsOn() return SK.level() > 0 and cfg().artAll ~= false end
  local function drawBack(f)
    local b = rawget(f, "backArt")
    if not b then return end
    local p = SK.backsOn() and SK.picFor(SK.theme, b.art) or nil
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    if p and w > 2 * b.inset and h > 2 * b.inset then
      NS.themeArt.fit(b.art, p, w - 2 * b.inset, h - 2 * b.inset, true)
      local C = SK.C
      if C then b.shade:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], SK.LEVEL.wshade[SK.level()]) end
      b.art:Show(); b.shade:Show()
    else
      b.art:Hide(); b.shade:Hide()
    end
  end
  function SK.drawBacks() for _, f in ipairs(SK.backs) do drawBack(f) end end
  function SK.backdrop(f, r)
    if not f or rawget(f, "backArt") then return end
    local bg = rawget(f, "bg")
    if bg and bg.SetDrawLayer then bg:SetDrawLayer("BACKGROUND", -6) end
    -- inside the rounded corners: a corner of radius r keeps a point 0.3r in from both edges
    local inset = SK.square and 1 or math.max(2, math.ceil((r or 12) * 0.3))
    local b = {inset = inset}
    b.art = f:CreateTexture(nil, "BACKGROUND", nil, -5)
    b.art:Hide()
    b.shade = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    b.shade:SetPoint("TOPLEFT", inset, -inset); b.shade:SetPoint("BOTTOMRIGHT", -inset, inset)
    b.shade:Hide()
    f.backArt = b
    table.insert(SK.backs, f)
    if f.HookScript then
      f:HookScript("OnSizeChanged", function() drawBack(f) end)
      f:HookScript("OnShow", function() drawBack(f) end)
    end
    drawBack(f)
    return b
  end

  -- a small picture in a box (cropped to fill it), or the theme's tint when it has none
  local function thumb(t, key, p, w, h, tint)
    t:SetSize(w, h)
    if p then
      NS.themeArt.probe(p, t)
      NS.themeArt.fit(t, p, w, h, true)
      t:SetSize(w, h)
    else
      t:SetTexCoord(0, 1, 0, 1)
      local c = tint or {0.1, 0.1, 0.1}
      t:SetColorTexture(math.min(1, c[1] * 2.5), math.min(1, c[2] * 2.5), math.min(1, c[3] * 2.5), 1)
    end
  end
  -- a dropdown button: a colour swatch (or the picture), the name, and an arrow
  function SK.dropBtn(parent, w, h)
    local b = NS.kit.button(parent, "", w, h or 26)
    b.t:SetFont(NS.kit.FONT, 12, "")
    b.sw = b:CreateTexture(nil, "ARTWORK"); b.sw:SetSize(10, 10); b.sw:SetPoint("LEFT", 8, 0); b.sw:SetColorTexture(1, 1, 1, 1)
    b.thumb = b:CreateTexture(nil, "ARTWORK"); b.thumb:Hide()
    b.arrow = b:CreateTexture(nil, "OVERLAY"); b.arrow:SetSize(14, 14); b.arrow:SetPoint("RIGHT", -4, 0)
    b.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"); b.arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
    local function at(self, x)
      self.t:ClearAllPoints(); self.t:SetPoint("LEFT", x, 0); self.t:SetPoint("RIGHT", -20, 0)
      self.t:SetJustifyH("LEFT"); self.t:SetWordWrap(false)
    end
    -- a theme: its colour and name
    function b:Pick(t)
      self.thumb:Hide(); self.sw:Show()
      self.sw:SetColorTexture(t[3][1], t[3][2], t[3][3], 1)
      at(self, 24)
      self:SetLabel(t[2])
      self.t:SetTextColor(t[3][1], t[3][2], t[3][3])
      self.key = t[1]
    end
    -- a theme's picture: a small copy of it and its name
    function b:PickArt(key)
      local p = SK.picFor(key, self.thumb)
      self.sw:Hide()
      self.thumb:Show()
      thumb(self.thumb, key, p, 30, 17, NS.themeOf(key)[4])
      self.thumb:ClearAllPoints(); self.thumb:SetPoint("LEFT", 5, 0)
      at(self, 42)
      self:SetLabel(p and p.name or "No picture in this client")
      local C = SK.C
      self.t:SetTextColor(C.text[1], C.text[2], C.text[3])
      self.pic = p
    end
    at(b, 24)
    return b
  end
  -- the menu: columns of rows, each with a small picture, a name and (for themes) the theme's colour. One menu, shared;
  -- a click anywhere else in the window closes it. cols: {{title, rows = {{label, on, fn, key, pic, accent, tint}}}}
  local RW, RH = 236, 34
  function SK.menuOpen(anchor, cols)
    local K, C = NS.kit, SK.C
    local M = SK.menu
    if not M then
      M = K.card(SK.win, RW, 100, C.card)
      M.solid = true
      M:SetFrameStrata("DIALOG"); M:EnableMouse(true); M:SetClampedToScreen(true)
      M.rows, M.heads = {}, {}
      M.catch = CreateFrame("Button", nil, SK.win)
      M.catch:SetAllPoints(SK.win); M.catch:SetFrameStrata("DIALOG"); M.catch:Hide()
      M.catch:SetScript("OnClick", function() M:Hide() end)
      M:SetScript("OnHide", function() M.catch:Hide(); if SK.prev then SK.prev:Hide() end end)
      SK.win:HookScript("OnHide", function() M:Hide() end)
      SK.menu = M
    end
    if M:IsShown() and M.anchor == anchor then M:Hide(); return end
    M.anchor = anchor
    for _, b in ipairs(M.rows) do b:Hide() end
    for _, h in ipairs(M.heads) do h:Hide() end
    local n, tall = 0, 0
    for ci, col in ipairs(cols) do
      local x, y = 8 + (ci - 1) * (RW + 6), -10
      local h = M.heads[ci]
      if not h then h = K.text(M, 10, C.mute, K.BOLD); M.heads[ci] = h end
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", x + 4, y); h:SetText(string.upper(col.title or "")); h:Show()
      y = y - 18
      for _, r in ipairs(col.rows) do
        n = n + 1
        local b = M.rows[n]
        if not b then
          b = K.button(M, "", RW, RH - 2)
          b.t:SetFont(K.FONT, 12, ""); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 66, 0); b.t:SetPoint("RIGHT", -24, 0)
          b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
          b.thumb = b:CreateTexture(nil, "ARTWORK")
          b.sw = b:CreateTexture(nil, "ARTWORK"); b.sw:SetSize(10, 10); b.sw:SetPoint("RIGHT", -10, 0)
          b:SetScript("OnClick", function(self) M:Hide(); if self.row.fn then self.row.fn() end end)
          b:SetScript("OnEnter", function(self) SK.preview(M, self) end)
          b:SetScript("OnLeave", function() if SK.prev then SK.prev:Hide() end end)
          M.rows[n] = b
        end
        b.row = r
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, y)
        b:SetLabel(r.label)
        b:SetOn(r.on and true or false)
        local p = r.pic
        if r.key and not p then p = SK.picFor(r.key) end
        b.pic = p
        thumb(b.thumb, r.key, p, 52, 26, r.tint)
        b.thumb:ClearAllPoints(); b.thumb:SetPoint("LEFT", 5, 0)
        if r.accent then
          b.sw:Show(); b.sw:SetColorTexture(r.accent[1], r.accent[2], r.accent[3], 1)
          if not r.on then b.t:SetTextColor(r.accent[1], r.accent[2], r.accent[3]) end
        else b.sw:Hide() end
        b:Show()
        y = y - RH
      end
      tall = math.max(tall, -y)
    end
    M:SetSize(#cols * (RW + 6) + 10, tall + 8)
    M:ClearAllPoints(); M:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    M:SetFrameLevel((anchor:GetFrameLevel() or 1) + 30)
    M.catch:SetFrameLevel(M:GetFrameLevel() - 1)
    M.catch:Show(); M:Show()
    return M
  end
  -- a large copy of a menu row's picture beside the menu while the mouse is on the row
  local PVW = 360
  function SK.preview(M, row)
    local p = row.pic
    local V = SK.prev
    if not p then if V then V:Hide() end; return end
    local C = SK.C
    if not V then
      V = NS.kit.card(SK.win, PVW + 16, 100, C.card)
      V.solid = true
      V:SetFrameStrata("DIALOG"); V:SetClampedToScreen(true)
      V.pic = V:CreateTexture(nil, "ARTWORK"); V.pic:SetPoint("TOP", 0, -8)
      V.name = NS.kit.text(V, 12, C.text); V.name:SetPoint("BOTTOMLEFT", 10, 8); V.name:SetPoint("BOTTOMRIGHT", -10, 8)
      SK.prev = V
    end
    local sa = select(5, NS.themeArt.box(p))
    local ph = math.floor(PVW / sa + 0.5)
    NS.themeArt.probe(p, V.pic)
    NS.themeArt.fit(V.pic, p, PVW, ph, true)
    V.pic:ClearAllPoints(); V.pic:SetPoint("TOP", 0, -8)
    V.name:SetText(p.name)
    V:SetSize(PVW + 16, ph + 38)
    V:ClearAllPoints(); V:SetPoint("TOPLEFT", M, "TOPRIGHT", 6, 0)
    V:SetFrameLevel((M:GetFrameLevel() or 1) + 2)
    V:Show()
    return V
  end
  -- the themes: Classes and Places side by side, each A to Z. Picking one saves it; after(), then a reload applies it
  function SK.openThemeMenu(anchor, after)
    local cur, cols = cfg().theme or "undermine", {}
    for gi, g in ipairs(NS.themeGroups()) do
      local rows = {}
      -- an addon that offers "the class you log in on" (NS.classTheme returns that class's theme key)
      if gi == 1 and NS.classTheme then
        local ct = NS.themeOf(NS.classTheme())
        table.insert(rows, {label = SK.T("Your class") .. " (" .. ct[2] .. ")", key = ct[1], accent = ct[3], tint = ct[4],
          on = cur == "class", fn = function() cfg().theme = "class"; if after then after() end end})
      end
      for _, t in ipairs(g.list) do
        local k = t[1]
        table.insert(rows, {label = t[2], key = k, accent = t[3], tint = t[4], on = k == cur,
          fn = function() cfg().theme = k; if after then after() end end})
      end
      table.insert(cols, {title = g.name, rows = rows})
    end
    return SK.menuOpen(anchor, cols)
  end
  -- a theme's pictures (the ones this client has): the one picked goes behind the window at once
  function SK.openPicMenu(anchor, key, after)
    local bg = SK.picFor(key)
    local rows = {}
    for _, q in ipairs(NS.themeArt.usable(key)) do
      local k = q.key
      table.insert(rows, {label = q.name, pic = q, tint = NS.themeOf(key)[4], on = bg and bg.key == k,
        fn = function()
          local c = cfg(); c.artPick = c.artPick or {}
          c.artPick[key] = k
          if key == SK.theme then SK.drawArt() end
          if after then after() end
        end})
    end
    if #rows == 0 then rows[1] = {label = "No picture in this client", tint = NS.themeOf(key)[4]} end
    return SK.menuOpen(anchor, {{title = "Pictures for " .. NS.themeOf(key)[2], rows = rows}})
  end

  -- ---------------------------------------------------------------- the kit

  -- text through the addon's text table when it has one (all words in one table, ready for translations)
  function SK.T(s) return (NS.L and NS.L[s]) or s end
  SK.lum, SK.hex = lum, hex
  function NS.makeKit() return LK.makeKit(NS) end
  return SK
end
