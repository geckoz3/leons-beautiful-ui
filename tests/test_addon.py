"""Tests for Leon's Beautiful UI, outside the game.

Loads the addon's files (in the TOC's order) into a Lua 5.1 runtime with a mock of the WoW API (mock_frames.lua:
frames; mock_wow.lua: a paladin with a target, a focus, a pet and a party of two, the game's unit frames, party frames
and minimap, gear, gold, a launcher library and the addon list) and walks through login, every page and command, the
settings budgets, every word in the text table, the layouts, move-frames mode, undo, profiles, each module, running beside another UI addon, LeonKit's copy and the
self-check. The mock answers unknown methods with nil, so it catches load and logic errors, not layout: layout needs
a screenshot from the game.

    pip install lupa
    python tests/test_addon.py
"""
import filecmp
import os
import re
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon", "BeautifulUI")
TESTS = os.path.join(ROOT, "tests")
TOC = open(os.path.join(ADDON, "BeautifulUI.toc"), encoding="utf-8").read()
FILES = [l.strip() for l in TOC.splitlines() if l.strip().endswith(".lua")]
TOC_VER = re.search(r"^## Version: (\S+)", TOC, re.M).group(1)
FAILS = []


def check(name, ok, detail=""):
    print(("ok    " if ok else "FAIL  ") + name + (("  " + str(detail)) if detail and not ok else ""))
    if not ok:
        FAILS.append(name)


def boot(saved=None, before=""):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(TESTS, "mock_frames.lua"), encoding="utf-8").read())
    L.execute(open(os.path.join(TESTS, "mock_wow.lua"), encoding="utf-8").read())
    L.execute("__msgs = {}; DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(__msgs, m) end}; __tocVersion = '%s'" % TOC_VER)
    if saved:
        L.execute("BeautifulUIDB = " + saved)
    if before:
        L.execute(before)
    ns = L.eval("{}")
    for f in FILES:
        path = os.path.join(ADDON, *f.split("\\"))
        L.execute("local src, ns = ...; local f = assert(loadstring(src, '" + f.replace("\\", "/") + "')); f('BeautifulUI', ns)",
                  open(path, encoding="utf-8").read(), ns)
    L.execute("__fire('ADDON_LOADED', 'BeautifulUI'); __fire('PLAYER_LOGIN'); __runTimers()")
    return L, ns


def lua(L, code, ns):
    return L.execute("local NS = ...\n" + code, ns)


def chat(L):
    return " | ".join(str(m) for m in L.eval("__msgs").values())


# ---------------------------------------------------------------- 1. files, TOC, LeonKit's copy
on_disk = sorted(os.path.relpath(os.path.join(dp, f), ADDON).replace(os.sep, "\\")
                 for dp, _, fs in os.walk(ADDON) for f in fs if f.endswith(".lua"))
check("every .lua file is in the TOC, and every TOC file exists", sorted(FILES) == on_disk, f"TOC {sorted(FILES)} vs folder {on_disk}")
log = open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8").read()
top = re.search(r"^## (\S+)", log, re.M)
check("CHANGELOG's top section is the TOC's version", top and top.group(1) == TOC_VER, f"{top and top.group(1)} vs {TOC_VER}")
diff = []
for sub, dst, ext in (("", "LeonKit", ".lua"), ("Fonts", "Fonts", None), ("Media", "Media", ".tga")):
    src = os.path.join(ROOT, "leonkit", sub)
    for n in os.listdir(src):
        p = os.path.join(src, n)
        if os.path.isfile(p) and (not ext or n.endswith(ext)):
            q = os.path.join(ADDON, dst, n)
            if not (os.path.exists(q) and filecmp.cmp(p, q, shallow=False)):
                diff.append(os.path.join(dst, n))
check("the addon's LeonKit copy matches leonkit/ (tools/sync_leonkit.py)", not diff, diff)
check("LeonKit files load first in the TOC", FILES[:4] == ["LeonKit\\LeonKit.lua", "LeonKit\\Skin.lua", "LeonKit\\Widgets.lua", "LeonKit\\Window.lua"], FILES[:4])

# ---------------------------------------------------------------- 2. login, pages, commands
L, ns = boot()
states = {k: v for k, v in lua(L, "local o = {}; for k, m in pairs(NS.modules) do o[k] = m.state end; return o", ns).items()}
check("unit frames, party frames, minimap and info bar start at login", all(states.get(k) == "on" for k in ("unitframes", "party", "minimap", "infobar")), states)
later = [k for k, v in states.items() if v == "later"]
check("the later modules are placeholders (11 of them)", len(later) == 11, later)
check("no errors at login", ns.lastError is None and "error" not in chat(L).lower(), (ns.lastError, chat(L)[-300:]))
res = lua(L, '''local out = {}
for _, k in ipairs(NS.ui.order) do local ok, e = pcall(NS.ui.open, k); if not ok or NS.ui.pages[k].failed then
  table.insert(out, k .. ": " .. tostring(e or NS.ui.pages[k].failed)) end end
for _, c in ipairs({"", "", "quick", "look", "unitframes", "party", "minimap", "profiles", "guide", "help", "reset", "preset classic", "preset bogus", "undo", "undo", "selftest", "move", "move", "bogus"}) do
  local ok, e = pcall(SlashCmdList.BEAUTIFULUI, c); if not ok then table.insert(out, "/bui " .. c .. ": " .. tostring(e)) end end
return table.concat(out, "; ")''', ns)
check("every page opens and every slash command runs", res == "", res)
order = list(lua(L, "return NS.ui.order", ns).values())
check("sidebar order", order == ["quick", "look", "unitframes", "party", "minimap", "profiles", "guide"], order)
check("still no errors after every page and command", ns.lastError is None, ns.lastError)
check("the window is named for the game (Escape closes it)", lua(L, "for _, n in ipairs(UISpecialFrames) do if n == 'BeautifulUIFrame' then return true end end return false", ns))

# ---------------------------------------------------------------- 3. settings: budgets, storage
counts = dict(lua(L, "return NS.countSettings()", ns).items())
budget = dict(lua(L, "return NS.BUDGET", ns).items())
over = {g: (n, budget.get(g)) for g, n in counts.items() if n > (budget.get(g) or 0)}
check("every module's settings fit its budget", not over, over)
total = sum(counts.values())
check("about 135 settings at most in the finished suite: 1.1 has under 50", total < 50, total)
groups = set(lua(L, "local o = {}; for _, k in ipairs(NS.moduleOrder) do o[#o+1] = NS.groupOf(k) end; return o", ns).values())
check("every module has a budget", all(g in budget for g in groups), [g for g in groups if g not in budget])
r = lua(L, "NS.set('unitframes', 'healthText', 'percent'); local a = NS.mods('unitframes').healthText; NS.set('unitframes', 'healthText', 'both'); return a, NS.mods('unitframes').healthText, NS.get('unitframes', 'healthText')", ns)
check("a changed setting is stored; set back to its default it isn't", r == ("percent", None, "both"), r)
r = lua(L, "local d = NS.SETTING['quick.preset']; local n = 0; for _, x in ipairs(NS.SETTINGS) do if not (x.label and x.tip and x.card) then n = n + 1 end end; return n", ns)
check("every setting has a label, a tip and a card", r == 0, r)
r = lua(L, "local n = {}; for _, d in ipairs(NS.SETTINGS) do local k = d.mod .. d.card; if not d.more then n[k] = (n[k] or 0) + 1 end end; local m = 0; for _, v in pairs(n) do if v > m then m = v end end; return m", ns)
check("no card shows more than 8 choices before More", r <= 8, r)

# ---------------------------------------------------------------- 4. the text table
lua_files = [os.path.join(dp, f) for dp, _, fs in os.walk(ADDON) for f in fs if f.endswith(".lua") and f != "Locale.lua"]
used = set()
for p in lua_files:
    s = open(p, encoding="utf-8").read()
    used |= set(re.findall(r'L\["((?:[^"\\]|\\.)*)"\]', s))
    used |= set(re.findall(r'(?:SK\.T|[^.\w]T)\("((?:[^"\\]|\\.)*)"\)', s))
dyn = lua(L, '''local o = {}
local function add(s) if s then o[#o + 1] = s end end
for _, d in ipairs(NS.SETTINGS) do add(d.label); add(d.tip); add(d.card); for _, c in ipairs(d.choices or {}) do add(c[2]); add(c[3]) end end
for k, v in pairs(NS.options.NOTES) do add(k); add(v) end
for _, m in pairs(NS.modules) do add(m.name) end
for _, h in ipairs(NS.HELP) do add(h[2]) end
for _, p in pairs(NS.PRESETS) do add(p.name) end
for _, b in ipairs(NS.ui.opts.buttons) do add(b[1]); add(b[2]) end
add(NS.ui.opts.hint)
for _, e in ipairs(NS.mover.list) do end
return o''', ns)
used |= set(dyn.values())
listed = set(lua(L, "local o = {}; for k in pairs(NS.L) do if type(k) == 'string' and k ~= 'GUIDE' then o[#o + 1] = k end end; return o", ns).values())
missing = sorted(k for k in used if k not in listed and not k.isdigit())
check("every word the addon shows is in the text table (Locale.lua)", not missing, missing)
guide = lua(L, "local n, big = 0, 0; for _, a in ipairs(NS.L.GUIDE) do n = n + 1; if #a[3] > 8 then big = big + 1 end end; return n, big", ns)
check("the guide has its areas, at most 8 features each", guide[0] >= 8 and guide[1] == 0, guide)

# ---------------------------------------------------------------- 5. no other addon names in what the player reads
OTHERS = ["EllesmereUI", "Ellesmere", "OneForAll", "Pawn", "LibDataBroker", "ElvUI", "Bartender", "Details!", "WeakAuras",
          "Auctionator", "TradeSkillMaster", "Shadowed", "SexyMap", "Titan Panel", "ChocolateBar"]
texts = {"Locale.lua": open(os.path.join(ADDON, "Locale.lua"), encoding="utf-8").read()}
for d in ("README.md", "CHANGELOG.md", os.path.join("docs", "curseforge-description.md"), os.path.join("docs", "curseforge-summary.txt")):
    texts[d] = open(os.path.join(ROOT, d), encoding="utf-8").read()
named = [(f, o) for f, t in texts.items() for o in OTHERS if o.lower() in t.lower()]
check("no other addon names in the text table, README, changelog or store page", not named, named)

# ---------------------------------------------------------------- 6. pictures: corner sizes 4, 8, 12 only
media = sorted(k for k in L.eval("__texfiles").keys() if "\\Media\\" in str(k))
bad = [m for m in media if not re.search(r"\\Media\\r(4|8|12)e?$", str(m))]
check("every corner picture asked for is r4, r8 or r12 (other sizes draw nothing in game)", media and not bad, bad or "none asked for")
check("and those files exist", all(os.path.exists(os.path.join(ADDON, "Media", str(m).split("\\")[-1] + ".tga")) for m in media))
check("the fonts are in the addon folder", all(os.path.exists(os.path.join(ADDON, "Fonts", f)) for f in ("Inter-Regular.ttf", "Inter-SemiBold.ttf", "GreatVibes-Regular.ttf")))

# ---------------------------------------------------------------- 7. unit frames
r = lua(L, "local f = NS.uf.frames.player; return f:GetAttribute('unit'), f:GetAttribute('*type1'), f:GetAttribute('*type2'), rawget(f, '_template')", ns)
check("player frame: a secure unit button (click targets, right-click opens the menu)", r == ("player", "target", "togglemenu", "SecureUnitButtonTemplate"), r)
r = lua(L, "return PlayerFrame:GetParent() == NS.hidden, TargetFrame:GetParent() == NS.hidden, PlayerCastingBarFrame:GetParent() == NS.hidden", ns)
check("the game's player, target and cast bar frames are hidden (moved under a hidden frame)", r == (True, True, True), r)
r = lua(L, "local f = NS.uf.frames.player; return f.health:GetValue(), f.health._max, f.htext:GetText(), f.name:GetText(), f.level:GetText()", ns)
check("player frame shows health 4200 of 5000, 84%, name and level", r == (4200, 5000, "4200  |cffaaaaaa84%|r", "Leon", "60"), r)
r = lua(L, "local f = NS.uf.frames.target; return f.health.rgba ~= nil, f.name:GetText(), rawget(f.health, '_val')", ns)
check("target frame: Hogger at 300 health", r[1:] == ("Hogger", 300), r)
r = lua(L, "return __watched[NS.uf.frames.target] == true, __watched[NS.uf.frames.tot] == true, __watched[NS.uf.frames.player] == nil", ns)
check("target and target of target show only when they exist (the game's unit watch); the player always", r == (True, True, True), r)
L.execute("__units.player.hp = __secret(4100); __units.player.hpMax = __secret(5000)")
r = lua(L, "__fire('UNIT_HEALTH', 'player'); local f = NS.uf.frames.player; return issecretvalue(f.health:GetValue()), f.htext:GetText(), __formattedSecret == nil", ns)
check("hidden health goes straight into the bar and through the game's formatting, never our maths", r == (True, "12.3K", True), r)
check("no error from hidden health", ns.lastError is None, ns.lastError)
L.execute("__units.player.hp = 4200; __units.player.hpMax = 5000")
r = lua(L, "NS.set('unitframes', 'healthText', 'percent'); return NS.uf.frames.player.htext:GetText()", ns)
check("Health text: Percent", r == "84%", r)
lua(L, "NS.set('unitframes', 'healthText', 'both')", ns)
r = lua(L, "NS.set('unitframes', 'playerSize', 'L'); local w = NS.uf.frames.player:GetWidth(); NS.set('unitframes', 'playerSize', 'M'); return w, NS.uf.frames.player:GetWidth()", ns)
check("player size large is 260 wide, medium 220", r == (260, 220), r)
r = lua(L, "NS.set('unitframes', 'power', false); local a = NS.uf.frames.player.power.shown; NS.set('unitframes', 'power', true); return a, NS.uf.frames.player.power.shown", ns)
check("power bars turn off and on at once", r == (False, True), r)
L.execute("__cast = {'Holy Light', 'Holy Light', 135920, 999000, 1001500}")
r = lua(L, "__fire('UNIT_SPELLCAST_START', 'player'); local c = NS.uf.cast; c.scripts.OnUpdate(c, 0.1); return c.shown, c.spell:GetText(), c.time:GetText()", ns)
check("your cast bar shows the spell and the time left", r == (True, "Holy Light", "1.5"), r)
r = lua(L, "__cast = nil; __fire('UNIT_SPELLCAST_STOP', 'player'); local c = NS.uf.cast; for i = 1, 20 do c.scripts.OnUpdate(c, 0.05) end; return c.shown", ns)
check("it fades out when the cast ends", r is False, r)
r = lua(L, "return NS.uf.tcast.shown or false, NS.uf.tcast:GetParent() == NS.uf.frames.target", ns)
check("the target's cast bar sits under the target frame, hidden while it isn't casting", r == (False, True), r)
r = lua(L, "NS.set('unitframes', 'tot', false); local a = __watched[NS.uf.frames.tot]; NS.set('unitframes', 'tot', true); return a == nil, __watched[NS.uf.frames.tot]", ns)
check("target of target turns off and on", r == (True, True), r)
L.execute("__combat = true")
r = lua(L, "NS.set('unitframes', 'targetSize', 'S'); local w = NS.uf.frames.target:GetWidth(); __combat = false; NS.LK.flush(); return w, NS.uf.frames.target:GetWidth()", ns)
check("a resize in combat waits for the end of combat", r == (220, 180), r)
lua(L, "NS.set('unitframes', 'targetSize', 'M')", ns)

# ---------------------------------------------------------------- 7b. focus and pet frames
r = lua(L, "local f = NS.uf.frames.focus; return f:GetAttribute('unit'), f.name:GetText(), f.health:GetValue(), f.htext:GetText(), __watched[f] == true", ns)
check("focus frame: a secure button for the focus, Defias Mage at 450 (90%), shown with its unit", r == ("focus", "Defias Mage", 450, "450  |cffaaaaaa90%|r", True), r)
r = lua(L, "local f = NS.uf.frames.pet; return f:GetAttribute('unit'), f.name:GetText(), f.htext.shown, f.power.shown, f:GetWidth(), __watched[f] == true", ns)
check("pet frame: small (no health text), with its power bar, 140 wide", r == ("pet", "Wolf", False, True, 140, True), r)
r = lua(L, "return FocusFrame:GetParent() == NS.hidden, PetFrame:GetParent() == NS.hidden", ns)
check("the game's focus and pet frames are hidden", r == (True, True), r)
r = lua(L, "NS.set('unitframes', 'focus', false); local f = NS.uf.frames.focus; return FocusFrame:GetParent() == UIParent, __watched[f] == nil, f.shown, NS.uf.fcast.off", ns)
check("Focus frame off: ours hides, the game's comes back, its cast bar stays off", r == (True, True, False, True), r)
r = lua(L, "NS.set('unitframes', 'focus', true); return FocusFrame:GetParent() == NS.hidden, __watched[NS.uf.frames.focus], NS.uf.fcast.off", ns)
check("and on again", r == (True, True, False), r)
r = lua(L, "NS.set('unitframes', 'pet', false); local a = PetFrame:GetParent() == UIParent; NS.set('unitframes', 'pet', true); return a, PetFrame:GetParent() == NS.hidden", ns)
check("Pet frame off gives the game's back; on hides it again", r == (True, True), r)
L.execute("__castUnit = 'focus'; __cast = {'Frostbolt', 'Frostbolt', 135846, 999500, 1002000}")
r = lua(L, "__fire('UNIT_SPELLCAST_START', 'focus'); local c = NS.uf.fcast; return c.shown, c.spell:GetText(), c:GetParent() == NS.uf.frames.focus", ns)
check("the focus's casts show on a thin bar under the focus frame", r == (True, "Frostbolt", True), r)
L.execute("__cast = nil; __castUnit = 'player'")
lua(L, "__fire('UNIT_SPELLCAST_STOP', 'focus')", ns)
r = lua(L, "return NS.mover.byId.focus ~= nil, NS.mover.byId.pet ~= nil, NS.uf.frames.focus.points[1][4], NS.uf.frames.pet.points[1][4]", ns)
check("focus and pet are in move-frames mode, placed by the layout (Classic, from /bui preset classic)", r == (True, True, 268, 24), r)

# ---------------------------------------------------------------- 7c. party frames
r = lua(L, "local P = NS.party; local f = P.frames.party1; return f:GetAttribute('unit'), f:GetAttribute('*type1'), f:GetParent() == P.holder, f.name:GetText(), f.htext:GetText(), f.level.shown", ns)
check("party frames: secure buttons in one block; Mira at 75% (percent by default, no level)", r == ("party1", "target", True, "Mira", "75%", False), r)
r = lua(L, "local P = NS.party; local o = {}; for i = 1, 4 do o[i] = __watched[P.frames['party' .. i]] == true end; return o[1] and o[2] and o[3] and o[4], __watched[P.frames.partyplayer] == nil, P.frames.partyplayer.shown", ns)
check("each member shows with its unit; your own frame is off by default", r == (True, True, False), r)
r = lua(L, "return __drivers[NS.party.holder]", ns)
check("the block shows in a group and hides in a raid", r == "[group:raid] hide; [group] show; hide", r)
r = lua(L, "return PartyFrame:GetParent() == NS.hidden, NS.taken.PartyMemberFrame1 == nil", ns)
check("the game's party frame is hidden; ones this client lacks are skipped", r == (True, True), r)
r = lua(L, "local P = NS.party; return P.frames.party1.lead.shown, P.frames.party2.lead.shown", ns)
check("the group leader gets a crown", r == (True, False), r)
L.execute("__units.party2.offline = true")
r = lua(L, "local f = NS.party.frames.party2; NS.uf.update(f); return f.htext:GetText()", ns)
check("an offline member says so", r == "Offline", r)
L.execute("__units.party2.offline = nil")
r = lua(L, "local P = NS.party; P.frames.party1:Show(); P.frames.party2:Show(); P.rangeTick(); return P.frames.party1:GetAlpha(), P.frames.party2:GetAlpha()", ns)
check("a member out of range fades", r == (1, 0.45), r)
r = lua(L, "local P = NS.party; NS.set('party', 'range', false); local a = P.frames.party2:GetAlpha(); NS.set('party', 'range', true); return a, P.frames.party2:GetAlpha()", ns)
check("Fade out of range off: everyone at full strength; on: the far one fades again", r == (1, 0.45), r)
r = lua(L, "local P = NS.party; return P.holder:GetWidth(), P.holder:GetHeight(), P.frames.party2.points[1][5]", ns)
check("medium: 180 wide, four members down (178 tall), 46 apart", r == (180, 178, -46), r)
r = lua(L, "local P = NS.party; NS.set('party', 'size', 'L'); local w, h = P.frames.party1:GetWidth(), P.holder:GetHeight(); NS.set('party', 'grow', 'across'); local w2, h2, x = P.holder:GetWidth(), P.holder:GetHeight(), P.frames.party2.points[1][4]; NS.set('party', 'grow', 'down'); NS.set('party', 'size', 'M'); return w, h, w2, h2, x", ns)
check("large and across: 210 wide members, the block 858 wide and 48 tall", r == (210, 210, 858, 48, 216), r)
r = lua(L, "local P = NS.party; NS.set('party', 'player', true); local s, y1, y2, h = P.frames.partyplayer.shown, P.frames.partyplayer.points[1][5], P.frames.party1.points[1][5], P.holder:GetHeight(); NS.set('party', 'player', false); return s, y1, y2, h, P.frames.partyplayer.shown", ns)
check("Include yourself: your frame first, the party under it", r == (True, 0, -46, 224, False), r)
r = lua(L, "NS.set('party', 'hideInRaid', false); local d = __drivers[NS.party.holder]; NS.set('party', 'hideInRaid', true); return d", ns)
check("Hide in a raid off: it shows in any group", r == "[group] show; hide", r)
r = lua(L, "local p = NS.party.holder.points[1]; return p[1], p[3], p[4], p[5], NS.mover.byId.party ~= nil", ns)
check("the block is placed by the layout (Classic) and moves in move-frames mode", r == ("TOPLEFT", "TOPLEFT", 24, -140, True), r)
L.execute("__combat = true")
r = lua(L, "NS.set('party', 'size', 'S'); local w = NS.party.frames.party1:GetWidth(); __combat = false; NS.LK.flush(); return w, NS.party.frames.party1:GetWidth()", ns)
check("a party resize in combat waits for the end of combat", r == (180, 150), r)
lua(L, "NS.set('party', 'size', 'M')", ns)

# ---------------------------------------------------------------- 8. minimap and info bar
r = lua(L, "local MM = NS.minimap; return Minimap:GetParent() == MM.holder, Minimap:GetWidth(), __mask, MinimapBorder:GetAlpha(), MinimapCluster.BorderTop:GetAlpha()", ns)
check("the map sits in Beautiful UI's card, square, 190 wide, the game's border hidden", r == (True, 190, "Interface\\Buttons\\WHITE8X8", 0, 0), r)
r = lua(L, "return MiniMapTracking:GetParent() == NS.minimap.holder, MiniMapMailFrame:GetParent() == NS.minimap.holder", ns)
check("the game's tracking and mail buttons move onto the map's corners", r == (True, True), r)
r = lua(L, "return #NS.minimap.gathered, __addonBtn.shown", ns)
check("another addon's minimap button is gathered (and hidden until the corner button opens)", r == (1, False), r)
r = lua(L, "NS.minimap.gatherBtn.scripts.OnClick(NS.minimap.gatherBtn); return __addonBtn.shown, __addonBtn:GetParent() == NS.minimap.fly", ns)
check("the corner button shows the gathered buttons", r == (True, True), r)
r = lua(L, "NS.set('minimap', 'collect', false); return __addonBtn:GetParent() == Minimap, __addonBtn.shown, #NS.minimap.gathered", ns)
check("Gather addon buttons off: the button goes back where its addon put it", r == (True, True, 0), r)
lua(L, "NS.set('minimap', 'collect', true)", ns)
r = lua(L, "NS.set('minimap', 'shape', 'round'); local m = __mask; NS.set('minimap', 'size', 'L'); local w = Minimap:GetWidth(); NS.set('minimap', 'shape', 'square'); NS.set('minimap', 'size', 'M'); return m, w", ns)
check("round and large", r == ("Interface\\CharacterFrame\\TempPortraitAlphaMask", 230), r)
r = lua(L, "local z = __zoom; Minimap.scripts.OnMouseWheel(Minimap, 1); return __zoom - z", ns)
check("the mouse wheel zooms the map", r == 1, r)
r = lua(L, "return NS.minimap.holder.zone:GetText()", ns)
check("the zone's name across the map", r == "Elwynn Forest", r)
r = lua(L, "local IB = NS.infobar; IB.frame:Show(); IB.update(); return IB.cells.gold.t:GetText(), IB.cells.dura.t:GetText(), IB.cells.clock.t:GetText() ~= ''", ns)
check("info bar: gold and the lowest durability (25%)", r == (lua(L, "return NS.money(1234567)", ns), "25%", True), r)
r = lua(L, "local IB = NS.infobar; local p = IB.frame.points[1]; return p[2] == NS.minimap.holder, p[1], #IB.icons, IB.icons[1].name", ns)
check("it sits under the map with one launcher (the data source isn't a button)", r == (True, "TOP", 1, "Academy"), r)
r = lua(L, "local b = NS.infobar.icons[1]; b.scripts.OnClick(b, 'LeftButton'); return __clicked", ns)
check("a launcher's click reaches its addon", r == "LeftButton", r)
r = lua(L, "NS.set('infobar', 'place', 'top'); local IB = NS.infobar; local p = IB.frame.points[1]; local w = IB.frame:GetWidth(); NS.set('infobar', 'place', 'minimap'); return p[1], p[2] == UIParent, w", ns)
check("at the top of the screen it's placed by move-frames mode, 560 wide", r == ("TOP", True, 560), r)

# ---------------------------------------------------------------- 9. layouts and move-frames mode
r = lua(L, "NS.applyPreset('compact'); return NS.get('unitframes', 'playerSize'), NS.get('minimap', 'size'), NS.uf.frames.player.points[1][4], NS.minimap.holder:GetWidth(), NS.get('party', 'size')", ns)
check("the compact layout: small frames, player at -150, small map, small party", r == ("S", "S", -150, 158, "S"), r)
r = lua(L, "NS.applyPreset('classic'); local p = NS.uf.frames.player.points[1]; return p[1], p[3], p[4], p[5], NS.get('unitframes', 'playerSize')", ns)
check("the classic layout: player at the top left, medium", r == ("TOPLEFT", "TOPLEFT", 24, -24, "M"), r)
lua(L, "NS.applyPreset('centred')", ns)
r = lua(L, "local p = NS.party.holder.points[1]; return NS.uf.frames.focus.points[1][4], NS.uf.frames.pet.points[1][4], p[1], p[4], p[5]", ns)
check("the centred layout places focus, pet and the party block", r == (260, -300, "LEFT", 30, 80), r)
r = lua(L, "NS.set('quick', 'scale', 1.2); local p = NS.uf.frames.player.points[1]; local s = NS.uf.frames.player:GetScale(); NS.set('quick', 'scale', 1); return s, p[4]", ns)
check("Scale 120%: frames grow and keep their place on screen", r[0] == 1.2 and abs(r[1] - (-260 / 1.2)) < 0.01, r)
r = lua(L, "return NS.mover.on, NS.mover.frame and NS.mover.frame.shown", ns)
check("move-frames mode is closed after /bui move twice", r == (False, False), r)
r = lua(L, '''NS.mover.unlock(); local e = NS.mover.byId.player; local b = e.box
b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", -203, -119)
b.scripts.OnDragStop(b); return NS.profile().pos.player[3], NS.profile().pos.player[4], NS.uf.frames.player.points[1][4]''', ns)
check("a drop snaps to the 8-point grid and moves the frame", r == (-200, -120, -200), r)
r = lua(L, '''local b = NS.mover.byId.player.box; b.scripts.OnKeyDown(b, "RIGHT"); __shift = true; b.scripts.OnKeyDown(b, "UP"); __shift = false
return NS.profile().pos.player[3], NS.profile().pos.player[4]''', ns)
check("arrow keys nudge 1, Shift 10, without snapping", r == (-199, -110), r)
r = lua(L, "local e = NS.mover.byId.player; e.box.scripts.OnClick(e.box); return NS.mover.card.shown, NS.mover.selected == e", ns)
check("a click opens the frame's settings beside it", r == (True, True), r)
r = lua(L, "NS.mover.reset('player'); return NS.profile().pos.player, NS.uf.frames.player.points[1][4]", ns)
check("Reset position: back to the layout's place", r == (None, -260), r)
r = lua(L, "return NS.mover.byId.infobar.box:GetAlpha(), NS.mover.locked(NS.mover.byId.infobar)", ns)
check("the info bar under the map can't be dragged on its own (it follows the map)", r == (0.5, True), r)
r = lua(L, "__fire('PLAYER_REGEN_DISABLED'); return NS.mover.on", ns)
check("combat closes move-frames mode", r is False, r)
r = lua(L, "__combat = true; local ok = NS.mover.unlock(); __combat = false; return ok, NS.mover.on", ns)
check("and it won't open in combat", r == (False, False), r)

# ---------------------------------------------------------------- 9b. undo
lua(L, "NS.undo.clear(); NS.applyPreset('centred'); NS.undo.clear()", ns)
r = lua(L, "NS.set('unitframes', 'healthText', 'percent'); local a = NS.uf.frames.player.htext:GetText(); local what = NS.undo.undo(); return a, what, NS.get('unitframes', 'healthText'), NS.uf.frames.player.htext:GetText(), NS.undo.can()", ns)
check("Undo takes back a setting, and the frame shows it at once", r == ("84%", "Health text", "both", "4200  |cffaaaaaa84%|r", False), r)
r = lua(L, "NS.set('quick', 'scale', 1.1); NS.set('quick', 'scale', 1.2); NS.set('quick', 'scale', 1.3); local n = #NS.undo.stack; NS.undo.undo(); return n, NS.get('quick', 'scale'), NS.uf.frames.player:GetScale()", ns)
check("a slider drag is one step", r == (1, 1, 1), r)
r = lua(L, "NS.set('unitframes', 'playerSize', 'L'); NS.set('unitframes', 'tot', false); NS.resetCard('unitframes', 'Frames'); local a, b = NS.get('unitframes', 'playerSize'), NS.get('unitframes', 'tot'); local what = NS.undo.undo(); return a, b, what, NS.get('unitframes', 'playerSize'), NS.get('unitframes', 'tot')", ns)
check("a card's Reset is one step back", r == ("M", True, "Frames reset", "L", False), r)
lua(L, "NS.undo.undo(); NS.undo.undo()", ns)
r = lua(L, """NS.mover.unlock(); local b = NS.mover.byId.player.box
b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", -300, -100); b.scripts.OnDragStop(b)
NS.applyPreset('classic'); local p = NS.uf.frames.player.points[1][1]; local what = NS.undo.undo()
return p, what, NS.get('quick', 'preset'), NS.profile().pos.player[3], NS.uf.frames.player.points[1][4]""", ns)
check("a layout is one step back: the old layout and your moved frame come back", r == ("TOPLEFT", "Layout", "centred", -296, -296), r)
r = lua(L, """local b = NS.mover.byId.player.box; b.scripts.OnKeyDown(b, "RIGHT"); b.scripts.OnKeyDown(b, "RIGHT"); b.scripts.OnKeyDown(b, "UP")
local n = #NS.undo.stack; local what = NS.undo.undo(); local x = NS.profile().pos.player[3]; NS.undo.undo()
return n, what, x, NS.profile().pos.player, NS.uf.frames.player.points[1][4]""", ns)
check("nudges in a row are one step; then the drag; then the layout's place", r == (2, "Player moved", -296, None, -260), r)
r = lua(L, "NS.mover.lock(); return NS.mover.undoBtn:IsEnabled()", ns)
check("move-frames mode's Undo can't be clicked with nothing to undo", r is False, r)
r = lua(L, "NS.set('unitframes', 'power', false); return NS.mover.undoBtn:IsEnabled(), NS.mover.undoBtn.tip", ns)
check("and can once there is, its tip naming the step", r == (True, "Undo: Power bars"), r)
r = lua(L, "NS.ui.open('quick'); local b = NS.ui.headBtns[3]; local a = b:IsEnabled(); b.scripts.OnClick(b); return a, b:IsEnabled(), NS.get('unitframes', 'power'), NS.ui.statusText:GetText()", ns)
check("the settings window's Undo takes it back and says what it undid", r[:3] == (True, False, True) and str(r[3]).startswith("Undone: Power bars"), r)
r = lua(L, "NS.set('unitframes', 'healthText', 'none'); NS.profiles.reset(); local a = NS.get('unitframes', 'healthText'); local what = NS.undo.undo(); return a, what, NS.get('unitframes', 'healthText')", ns)
check("Reset this profile can be undone", r == ("both", "Reset this profile", "none"), r)
r = lua(L, "NS.set('unitframes', 'healthText', 'both'); NS.profiles.new('Undo test'); local n = #NS.undo.stack; NS.profiles.use('Default'); NS.profiles.delete('Undo test'); return n, NS.undo.undo()", ns)
check("switching or making a profile clears Undo (its steps belong to the old one)", r == (0, None), r)
r = lua(L, "for i = 1, 40 do NS.set('unitframes', 'level', i % 2 == 0) end; local n = #NS.undo.stack; NS.undo.clear(); NS.set('unitframes', 'level', true); return n", ns)
check("Undo keeps the last 30 steps", r == 30, r)
L.execute("__msgs = {}")
lua(L, "NS.undo.clear(); SlashCmdList.BEAUTIFULUI('undo')", ns)
check("/bui undo with nothing to undo says so", "Nothing to undo." in chat(L), chat(L))
check("no errors from undo", ns.lastError is None, ns.lastError)

# ---------------------------------------------------------------- 10. profiles
r = lua(L, "return NS.profileName(), NS.DB().chars['Player-1-0000AAAA'].profile", ns)
check("a new character starts on the shared profile, keyed by its GUID", r == ("Default", "Default"), r)
r = lua(L, '''NS.set('unitframes', 'healthText', 'value'); local ok = NS.profiles.new('Tank')
local a = NS.profileName(); local v = NS.get('unitframes', 'healthText'); NS.set('unitframes', 'healthText', 'none')
NS.profiles.use('Default'); return ok, a, v, NS.get('unitframes', 'healthText')''', ns)
check("a new profile copies the one in use; each keeps its own settings", r == (True, "Tank", "value", "value"), r)
r = lua(L, "return NS.profiles.new('Tank'), select(2, NS.profiles.new('')), NS.profiles.delete('Default')", ns)
check("no duplicate or empty names; Default can't be deleted", r[0] is False and r[1] and r[2] is False, r)
r = lua(L, "NS.profiles.use('Tank'); NS.profiles.delete('Tank'); return NS.profileName(), NS.DB().profiles.Tank", ns)
check("deleting the profile in use puts the character back on Default", r == ("Default", None), r)
r = lua(L, "NS.profiles.reset(); return next(NS.profile().mods.unitframes or {}), NS.reloadWanted", ns)
check("Reset this profile clears it and asks for a reload", r == (None, True), r)

# ---------------------------------------------------------------- 11. look and the public API
r = lua(L, "return BeautifulUI.API.v1.GetLook('test').theme, BeautifulUI.API.v1.GetLook('test').edges, BeautifulUI.API.v1.IsModuleOn('test', 'minimap')", ns)
check("public API: the theme is the class you log in on (paladin), rounded edges, minimap on", r == ("paladin", "round", True), r)
r = lua(L, "NS.look().theme = 'mage'; local t = BeautifulUI.API.v1.GetLook('test').theme; NS.look().theme = 'class'; return t", ns)
check("a picked theme wins over the class", r == "mage", r)
r = lua(L, '''local opened; local orig = NS.skin.menuOpen; NS.skin.menuOpen = function(a, cols) opened = cols; return orig(a, cols) end
NS.skin.openThemeMenu(NS.ui.frame); NS.skin.menuOpen = orig; return opened[1].rows[1].label, opened[1].rows[1].on''', ns)
check("the theme menu offers Your class first, picked", r == ("Your class (Paladin)", True), r)

# ---------------------------------------------------------------- 12. the self-check
r = lua(L, "local run = NS.selfCheck.run(); local bad = {}; for _, c in ipairs(run.checks) do if c.status == 'fail' then bad[#bad+1] = c.id .. ': ' .. tostring(c.detail) end end; return table.concat(bad, '; '), run.counts.pass", ns)
check("the self-check passes in the mock world", r[0] == "" and r[1] >= 10, r)
check("its results go into BeautifulUICheckDB", L.eval("#BeautifulUICheckDB.runs") >= 1)

# ---------------------------------------------------------------- 13. beside another UI addon, modules off, a fresh install
L2, ns2 = boot(before="__addons = {'BeautifulUI', 'EllesmereUI', 'EllesmereUIMinimap'}")
r = lua(L2, "return NS.modules.minimap.state, NS.modules.unitframes.state, Minimap:GetParent() == MinimapCluster, NS.modules.minimap.besideOf", ns2)
check("beside another UI addon's minimap: ours stays off and the map isn't touched; the unit frames still start", r == ("beside", "on", True, "EllesmereUIMinimap"), r)
r = lua(L2, "NS.ui.open('quick'); local out = {}; for _, x in ipairs(NS.options.modRows) do if x[1] == 'minimap' then out[1] = x[2]:GetText() end end; return out[1]", ns2)
check("the Quick page says why", r and "another UI addon" in r, r)
L7, ns7 = boot(before="__addons = {'BeautifulUI', 'EllesmereUI', 'EllesmereUIRaidFrames'}")
r = lua(L7, "return NS.modules.party.state, PartyFrame:GetParent() == UIParent, BeautifulUI_Party == nil, NS.modules.unitframes.state", ns7)
check("beside another UI addon's group frames: our party frames stay off and the game's party frame isn't touched", r == ("beside", True, True, "on"), r)
L3, ns3 = boot(saved="{schema = 1, profiles = {Default = {mods = {unitframes = {enabled = false}, minimap = {enabled = false}, infobar = {enabled = false}}, pos = {}}}}")
r = lua(L3, "return NS.modules.unitframes.state, PlayerFrame:GetParent() == UIParent, Minimap:GetParent() == MinimapCluster, BeautifulUI_player == nil", ns3)
check("modules turned off: the game's own frames stay exactly as they are, nothing is built", r == ("off", True, True, True), r)
r = lua(L3, "NS.ui.open('quick'); return NS.ui.pages.quick.failed", ns3)
check("the settings window still works with every module off", r is None, r)
L4, ns4 = boot(before="BeautifulUIDB = nil")
check("a fresh install builds with no saved data", ns4.lastError is None and lua(L4, "return BeautifulUIDB.schema", ns4) == 1)
L5, ns5 = boot(saved="{newChars = 'own'}")
r = lua(L5, "return NS.profileName(), NS.DB().profiles['Leon - Forever'] ~= nil", ns5)
check("New characters: Their own gives a new character a profile of its own", r == ("Leon - Forever", True), r)
L6, ns6 = boot(saved="{profiles = {Default = {mods = {look = {edges = 'square', theme = 'warlock'}}, pos = {}}}}")
r = lua(L6, "for _, k in ipairs(NS.ui.order) do NS.ui.open(k) end; return NS.skin.square, NS.kit.theme[1], NS.lastError", ns6)
check("square edges and another theme build every page", r == (True, "warlock", None), r)

# ---------------------------------------------------------------- 14. LeonKit: one library for every addon
r = L.eval("LeonKit['LeonKit-1'].minor")
check("LeonKit registers itself once, with its version", r == 1, r)
L.execute("local LK = LeonKit['LeonKit-1']; LK.copyTest = 1; local src = ...; local f = loadstring(src); LeonKit.loading = nil; f('Other', {})",
          open(os.path.join(ROOT, "leonkit", "LeonKit.lua"), encoding="utf-8").read())
check("a second copy of the same version defines nothing (the first stays in charge)", L.eval("LeonKit['LeonKit-1'].copyTest") == 1 and L.eval("LeonKit.loading") is None)
r = lua(L, "local LK = NS.LK; __combat = true; local ran = 0; LK.safe('x', function() ran = ran + 1 end); LK.safe('x', function() ran = ran + 10 end); local before = ran; __combat = false; LK.flush(); return before, ran", ns)
check("the combat queue waits for the end of combat and keeps only the newest job per key", r == (0, 10), r)
check("money: 12g 34s 56c, and no copper on 100g or more", lua(L, "return NS.money(123456, true), NS.money(1234567, true)", ns) == ("12g 34s 56c", "123g 45s"))

print()
if FAILS:
    print("%d failed: %s" % (len(FAILS), ", ".join(FAILS)))
    sys.exit(1)
print("all passed")
