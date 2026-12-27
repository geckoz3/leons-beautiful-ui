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
check("unit frames, party and raid frames, action bars, minimap and info bar start at login", all(states.get(k) == "on" for k in ("unitframes", "party", "raid", "actionbars", "minimap", "infobar")), states)
later = [k for k, v in states.items() if v == "later"]
check("only the cooldown viewer stays a placeholder", sorted(later) == ["cooldowns"], later)
r = lua(L, """local m = NS.meter
local old, oldEnum, oldThreat, oldAttack = C_DamageMeter, Enum, UnitDetailedThreatSituation, UnitCanAttack
Enum = {DamageMeterSessionType={Current=1, Overall=0}, DamageMeterType={DamageDone=0, HealingDone=2}}
C_DamageMeter = {GetCombatSessionFromType=function(scope, kind)
 local rows = {{name='B', totalAmount=30}, {name=kind==0 and 'D' or 'H', totalAmount=scope==0 and 200 or 100, amountPerSecond=12}}
 for i=1,6 do rows[#rows+1]={name='P'..i,totalAmount=i} end
 return {combatSources=rows}
end}
m.select('DamageDone')
local d = m.rows[1].name:GetText()
m.frame:GetScript('OnMouseWheel')(m.frame,-1)
local scroll = m.rows[1].name:GetText()
m.tabs.HealingDone:GetScript('OnClick')()
m.scopeButton:GetScript('OnClick')(); m.menu.items[2]:GetScript('OnClick')()
local h, rate = m.rows[1].name:GetText(), m.rows[1].total:GetText()
m.scope='Current'; m.refresh()
local secret = NS.issecret
NS.issecret = function(v) return v == 100 or secret(v) end
m.refresh()
local filtered = m.rows[2].name:GetText()
local opaque = m.rows[2].total:GetText()
NS.issecret = secret
__fire('DAMAGE_METER_RESET')
C_DamageMeter = nil; m.refresh()
local missing = m.empty:GetText()
UnitCanAttack=function() return true end
UnitDetailedThreatSituation=function(u) if u=='player' then return true,3,100,0,600 end end
m.select('Threat')
local tank = m.rows[1].total:GetText()
UnitCanAttack=function() return false end
__fire('PLAYER_TARGET_CHANGED')
local cleared = not m.rows[1]:IsShown()
C_DamageMeter, Enum, UnitDetailedThreatSituation, UnitCanAttack = old, oldEnum, oldThreat, oldAttack
m.scope='Current'; m.select('DamageDone')
return d,scroll,h,rate,tank,cleared,filtered,opaque,missing""", ns)
check("Meters rank and scroll sessions, switch to overall healing and clear target threat", r == ("1. D","2. B","1. H","200   12/s","* 600   100%",True,"2. H","100   12/s","Combat sessions unavailable"), r)
Lseg, nsseg = boot()
r = lua(Lseg, """local m = NS.meter
Enum={DamageMeterSessionType={Current=1,Overall=0},DamageMeterType={DamageDone=0,HealingDone=2}}
local calls = 0
C_DamageMeter={
 GetAvailableCombatSessions=function()
   local sessions={}
   for i=1,8 do sessions[i]={sessionID=i,name='Boss',durationSeconds=65} end
   return sessions
 end,
 GetCombatSessionFromID=function(id,kind)
   return {combatSources={{name='Tester',sourceGUID='test',totalAmount=id*100+kind,amountPerSecond=50}}}
 end,
 GetCombatSessionSourceFromID=function(id,kind,guid)
   assert(id==8 and kind==2 and guid=='test')
   return {totalAmount=200,combatSpells={{spellID=1,totalAmount=50},{spellID=2,totalAmount=150}}}
 end,
 ResetAllCombatSessions=function() calls=calls+1; __fire('DAMAGE_METER_RESET') end}
local function click(b) b:GetScript('OnClick')(b) end
click(m.scopeButton)
m.menu:GetScript('OnMouseWheel')(m.menu,-5)
click(m.menu.items[6])
m.select('HealingDone')
local total=m.rows[1].total:GetText()
m.rows[1]:GetScript('OnMouseUp')(m.rows[1],'LeftButton')
local share=m.detail.lines[1].total:GetText()
local rank=m.percentile(50,'20 50 80')
local invalid=m.percentile(50,'10 2,000')
click(m.clear);click(m.confirm.no)
local kept=m.scope==8 and calls==0
click(m.clear); __combat=true; click(m.confirm.yes); __combat=false
local guarded=calls==0
click(m.clear);click(m.confirm.yes)
return total,share,rank,invalid,kept,guarded,calls,m.scope""",nsseg)
check("Segments, spell shares, sample midranks, cancel and combat reset guard",r==("802   50/s","150  75.0%",50,None,True,True,1,"Current"),r)
r = lua(L, """local m = NS.meter
local old, enums = C_DamageMeter, Enum
Enum = {DamageMeterSessionType={Current=1, Overall=0}, DamageMeterType={DamageDone=0, HealingDone=2}}
local n = 500
C_DamageMeter = {GetCombatSessionFromType=function(scope,kind)
 if n == 0 or scope == 1 then return {combatSources={}} end
 return {combatSources={{name='Raid',totalAmount=n+kind}}}
end}
__fire('PLAYER_REGEN_ENABLED')
n=0; __fire('PLAYER_REGEN_DISABLED')
m.scope='Overall'; m.select('DamageDone')
local damage, saved = m.rows[1].total:GetText(), m.caption:GetText()
m.select('HealingDone'); local healing = m.rows[1].total:GetText()
n=10; m.refresh(); local partial = m.rows[1].total:GetText()
n=800; m.refresh(); local live = m.rows[1].total:GetText()
m.scope='Current'; m.refresh(); local separate = not m.rows[1]:IsShown()
n=0; __fire('DAMAGE_METER_RESET'); m.scope='Overall'; m.refresh()
local cleared = not m.rows[1]:IsShown()
C_DamageMeter, Enum = old, enums; m.scope='Current'; m.select('DamageDone')
return damage,saved,healing,partial,live,separate,cleared""",ns)
check("Both overall sessions survive the next pull, recover and respect reset", r == ("500","Last known","502","502","802",True,True), r)
r = lua(L, """local m = NS.meter
local a,b,c,d,e = UnitName, UnitCanAttack, UnitDetailedThreatSituation, GetNumSubgroupMembers, IsInRaid
UnitName=function(u) return u end; UnitCanAttack=function() return true end
IsInRaid=function() return false end; GetNumSubgroupMembers=function() return 1 end
UnitDetailedThreatSituation=function(u)
 if u=='player' then return true,3,100,0,500 end
 if u=='party1' then return false,1,83,nil,550 end
end
m.select('Threat')
local top,second = m.rows[1].total:GetText(), m.rows[2].total:GetText()
UnitName, UnitCanAttack, UnitDetailedThreatSituation, GetNumSubgroupMembers, IsInRaid = a,b,c,d,e
m.select('DamageDone')
return top,second""",ns)
check("Threat sorts by points and uses the aggro holder as 100 percent", r == ("550   110%","* 500   100%"), r)
r = lua(L, """local m=NS.meter; local grip=m.grip
local start,stop=grip.scripts.OnDragStart,grip.scripts.OnDragStop
start(); local locked=not m.dragging
m.lock.scripts.OnClick(); __combat=true; start(); local safe=not m.dragging; __combat=false
start(); local moved=m.dragging
m.frame:ClearAllPoints(); m.frame:SetPoint('CENTER',UIParent,'CENTER',43,-11); stop()
local pos=NS.profile().pos.meter
m.lock.scripts.OnClick(); start()
local result={locked,safe,moved,pos[3],pos[4],NS.get('meter','locked'),not m.dragging}
NS.mover.reset('meter')
return unpack(result)""",ns)
check("Meter unlock, drag, save, relock and combat guard", r == (True,True,True,43,-11,True,True),r)
Lboss, nsboss = boot(saved="{schema=2, setupDone=true}")
r = lua(Lboss, """local m=NS.meter
Enum={DamageMeterSessionType={Current=1,Overall=0},DamageMeterType={DamageDone=0,HealingDone=2}}
local hidden=__secret(3400)
C_DamageMeter={GetCombatSessionFromType=function(scope,kind)
 return {combatSources={{name='First', totalAmount=hidden, amountPerSecond=__secret(170)},
 {name=__secret('Second'),totalAmount=__secret(2400),amountPerSecond=__secret(120)}}}
end}
__combat=true; m.select('DamageDone')
local live=m.rows[1]:IsShown() and m.rows[2]:IsShown() and m.empty:GetText()==''
local bar=issecretvalue(m.rows[1]._val) and issecretvalue(m.rows[2]._max)
m.select('HealingDone')
local result=m.rows[1].total:GetText()
local liveAPI=C_DamageMeter.GetCombatSessionFromType
m.scope='Overall'
C_DamageMeter.GetCombatSessionFromType=function() return {combatSources={{name='First',totalAmount=600}}} end
m.refresh()
C_DamageMeter.GetCombatSessionFromType=liveAPI; m.refresh()
C_DamageMeter.GetCombatSessionFromType=function() return {combatSources={}} end; m.refresh()
local saved=m.rows[1].total:GetText()=='600' and m.caption:GetText()=='Last known'
local A,F=NS.auras,NS.uf.frames.player
local added={auraInstanceID=33,icon=__secret(136071),isHarmful=true,applications=__secret(2)}
__fire('UNIT_AURA','player',{addedAuras={added}}); A.update()
local active=F.auraCount==1 and #A.shownOf('debuffs')==1
__fire('UNIT_AURA','player',{removedAuraInstanceIDs={33}}); A.update()
local gone=F.auraCount==0 and #A.shownOf('debuffs')==0
C_UnitAuras.GetUnitAuras=function(unit,filter)
 if unit=='player' and filter=='HELPFUL' then return {{icon=88,auraInstanceID=123}} end
end
A.update(); NS.uf.auraUpdate(F)
return live,bar,result,saved,active,gone,F.auraCount,#A.shownOf('buffs'),NS.uf.combatScans.playerHELPFUL""",nsboss)
check("Boss combat passes restricted data to native bars and refreshes auras from events and lists",r==(True,True,"12.3K   12.3K/s",True,True,True,1,1,1),r)
Laudit,nsaudit=boot(saved="{schema=2, setupDone=true}")
r=lua(Laudit,"""local m=NS.meter
Enum={DamageMeterSessionType={Current=1,Overall=0},DamageMeterType={DamageDone=0,HealingDone=2}}
local peak, calls = __secret(900), 0
C_DamageMeter={GetCombatSessionFromType=function(scope,kind)
 calls=calls+1
 local rows={}
 for i=1,10 do rows[i]={name='Source'..i,totalAmount=__secret(i),amountPerSecond=__secret(4)} end
 return {maxAmount=peak,combatSources=rows}
end}
m.offset=3; __fire('DAMAGE_METER_COMBAT_SESSION_UPDATED',2,0)
__fire('DAMAGE_METER_COMBAT_SESSION_UPDATED',0,42)
__fire('DAMAGE_METER_COMBAT_SESSION_UPDATED',0,0)
local scale=rawequal(m.rows[1]._max,peak) and m.offset==3 and calls==1
__fire('DAMAGE_METER_CURRENT_SESSION_UPDATED')
local reset=m.offset==0 and calls==2
m.scope='Overall';m.offset=2;__fire('DAMAGE_METER_CURRENT_SESSION_UPDATED')
local keep=m.offset==2 and calls==2
UnitCanAttack=function() return true end
UnitDetailedThreatSituation=function() return false,0,0,0,__secret(200) end
m.select('Threat')
local restricted=m.empty:GetText()
GetNumSubgroupMembers=function() return 1 end; IsInRaid=function() return false end
UnitDetailedThreatSituation=function(u)
 if u=='player' then return true,3,100,100,800 end
 return false,0,0,0,__secret(200)
end
m.refresh()
return scale,reset,keep,restricted,m.caption:GetText(),m.rows[1].total:GetText()""",nsaudit)
check("Forever session maximum, paired update events, scope scrolling and restricted threat",r==(True,True,True,"Threat restricted by the game","Partial threat","* 800   100%"),r)
check("no errors at login", ns.lastError is None and "error" not in chat(L).lower(), (ns.lastError, chat(L)[-300:]))
res = lua(L, '''local out = {}
for _, k in ipairs(NS.ui.order) do local ok, e = pcall(NS.ui.open, k); if not ok or NS.ui.pages[k].failed then
  table.insert(out, k .. ": " .. tostring(e or NS.ui.pages[k].failed)) end end
for _, c in ipairs({"", "", "quick", "look", "unitframes", "party", "minimap", "chat", "raid", "profiles", "guide", "help", "reset", "preset classic", "preset bogus", "undo", "undo", "selftest", "move", "move", "bars", "setup", "export", "bogus"}) do
  local ok, e = pcall(SlashCmdList.BEAUTIFULUI, c); if not ok then table.insert(out, "/bui " .. c .. ": " .. tostring(e)) end end
return table.concat(out, "; ")''', ns)
check("every page opens and every slash command runs", res == "", res)
order = list(lua(L, "return NS.ui.order", ns).values())
check("sidebar order", order == ["quick", "look", "unitframes", "party", "actionbars", "minimap", "tooltips", "nameplates", "skins", "bags", "meter", "reminders", "profiles", "guide"], order)
check("still no errors after every page and command", ns.lastError is None, ns.lastError)
# every page's cards and text stay inside the window: a card is as tall as its wrapped text, no two lines of text in a
# card run into each other, and a page taller than the window's body scrolls (the mock measures 6 per letter)
r = lua(L, '''local UI, K, out = NS.ui, NS.kit, {}
local function bad(s) out[#out + 1] = s end
for _, key in ipairs(UI.order) do
  UI.open(key)
  local p = UI.pages[key]
  local pf, sc = p.page, p.scroll
  local cards = rawget(pf, "cards") or {}
  local bottom = 0
  for ci, c in ipairs(cards) do
    local pt = c.points and c.points[1]
    local top = pt and -pt[5] or 0
    local ch = c:GetHeight()
    if top + ch > bottom then bottom = top + ch end
    local lines = {}
    for _, fs in ipairs(__fonts) do
      local q = fs.points and fs.points[1]
      if fs:GetParent() == c and q and q[1] == "TOPLEFT" and q[2] == nil and (fs.text or "") ~= "" then
        local h = K.textH(fs)
        local w = math.min(fs:GetWidth() or 1e9, fs:GetStringWidth())
        if -q[5] + h > ch + 2 then bad(key .. " card " .. ci .. ": text runs past the card's bottom: " .. fs.text:sub(1, 30)) end
        for _, o in ipairs(lines) do
          if q[4] < o[1] + o[3] and o[1] < q[4] + w and -q[5] < o[2] + o[4] and o[2] < -q[5] + h then
            bad(key .. " card " .. ci .. ": " .. fs.text:sub(1, 30) .. " runs into " .. o[5]:sub(1, 30))
          end
        end
        lines[#lines + 1] = {q[4], -q[5], w, h, fs.text}
      end
    end
  end
  if #cards > 0 then
    if bottom > pf:GetHeight() + 0.5 then bad(key .. ": cards end at " .. bottom .. ", the page is " .. pf:GetHeight()) end
    if (bottom > UI.BH + 0.5) ~= (sc.max > 0) then bad(key .. ": scroll " .. sc.max .. " for cards " .. bottom .. " in " .. UI.BH) end
  end
end
for key, b in pairs(UI.nav) do
  local q = b.t.points and b.t.points[2]
  if not (q and q[1] == "RIGHT") then bad(key .. ": the sidebar name isn't held inside its button") end
end
return table.concat(out, "; ")''', ns)
check("every page's cards fit their wrapped text, no text runs into other text, and a tall page scrolls", r == "", r)
r = lua(L, "NS.ui.open('quick'); local p = NS.ui.pages.quick; local sc = p.scroll; NS.ui.fit(p.page, NS.ui.BH + 200); sc.scripts.OnMouseWheel(sc, -1); local a = sc:GetVerticalScroll(); sc.scripts.OnMouseWheel(sc, -100); return sc.max > 0, a > 0, sc:GetVerticalScroll() == sc.max, sc.bar.shown, sc.max", ns)
check("a page taller than the window scrolls with the mouse wheel, no further than its end, and shows its bar", r == (True, True, True, True, 200), r)
check("the window is named for the game (Escape closes it)", lua(L, "for _, n in ipairs(UISpecialFrames) do if n == 'BeautifulUIFrame' then return true end end return false", ns))

# ---------------------------------------------------------------- 3. settings: budgets, storage
counts = dict(lua(L, "return NS.countSettings()", ns).items())
budget = dict(lua(L, "return NS.BUDGET", ns).items())
over = {g: (n, budget.get(g)) for g, n in counts.items() if n > (budget.get(g) or 0)}
check("every module's settings fit its budget", not over, over)
total = sum(counts.values())
# round 2 of the redesign (1.31-1.36) added its boards on top of the plan's 135: 1.50 adds two optional chat controls
# (1.60) buffs and debuffs: a part of their own, 7 more
check("settings ceiling including tracker visibility and meter lock", total <= 160, total)
groups = set(lua(L, "local o = {}; for _, k in ipairs(NS.moduleOrder) do o[#o+1] = NS.groupOf(k) end; return o", ns).values())
check("every module has a budget", all(g in budget for g in groups), [g for g in groups if g not in budget])
r = lua(L, "NS.set('unitframes', 'healthText', 'percent'); local a = NS.mods('unitframes').healthText; NS.set('unitframes', 'healthText', 'both'); return a, NS.mods('unitframes').healthText, NS.get('unitframes', 'healthText')", ns)
check("a changed setting is stored; set back to its default it isn't", r == ("percent", None, "both"), r)
r = lua(L, "local d = NS.SETTING['quick.preset']; local n = 0; for _, x in ipairs(NS.SETTINGS) do if not (x.label and x.tip and (x.card or x.hidden)) then n = n + 1 end end; return n", ns)
check("every setting has a label, a tip and a card (or is hidden: 1.45.0)", r == 0, r)
r = lua(L, "local n = {}; for _, d in ipairs(NS.SETTINGS) do local k = d.mod .. tostring(d.card); if not d.more and d.card then n[k] = (n[k] or 0) + 1 end end; local m = 0; for _, v in pairs(n) do if v > m then m = v end end; return m", ns)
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

for _, d in ipairs(NS.bars.DEF) do add(d.label) end
return o''', ns)
used |= set(dyn.values())
listed = set(lua(L, "local o = {}; for k in pairs(NS.L) do if type(k) == 'string' and k ~= 'GUIDE' then o[#o + 1] = k end end; return o", ns).values())
missing = sorted(k for k in used if k not in listed and not k.isdigit())
if os.environ.get("BUI_MISSING"):
    open(os.path.join(ROOT, ".missing_words"), "w", encoding="utf-8").write("\n".join(missing))
    guide_words = set(lua(L, "local o = {}; for _, a in ipairs(NS.L.GUIDE) do o[#o+1] = a[1]; o[#o+1] = a[2]; for _, f in ipairs(a[3]) do o[#o+1] = f[1]; o[#o+1] = f[2] end end; return o", ns).values())
    open(os.path.join(ROOT, ".unused_words"), "w", encoding="utf-8").write("\n".join(sorted(k for k in listed if k not in used and k not in guide_words)))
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
r = lua(L, "local f = NS.uf.frames.pet; NS.uf.update(f); return f:GetAttribute('unit'), f.name:GetText(), f.htext.shown, f.htext:GetText(), f.power.shown, f:GetWidth(), __watched[f] == true", ns)
check("pet frame: small (health percent only), with its power bar, 140 wide", r == ("pet", "Wolf", True, "75%", True, 140, True), r)
r = lua(L, """local f = NS.uf.frames.tot; local u = __units.targettarget; local old = u.name; u.name = __secret(1)
NS.uf.update(f); local t = f.name:GetText(); u.name = old; NS.uf.update(f)
return issecretvalue(t), f.name:GetText(), f.htext.shown, f.htext:GetText()""", ns)
check("(1.40.1) target of target: a name the game hides in a fight still shows (straight to the text); its health percent shows", r == (True, "Leon", True, "84%"), r)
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
check("the block shows in a group and hides in a raid (the raid frames take over)", r == "[group:raid] hide; [group] show; hide", r)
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
r = lua(L, """Minimap.ZoomIn = CreateFrame("Button",nil,Minimap)
Minimap.ZoomOut = CreateFrame("Button",nil,Minimap)
Minimap.ZoomHitArea = CreateFrame("Frame",nil,Minimap)
NS.set("minimap","size","L"); NS.set("minimap","size","M")
return Minimap.ZoomIn.points[1][5], Minimap.ZoomOut.points[1][5], Minimap.ZoomHitArea.points[1][5]""", ns)
check("Zoom controls clear the calendar", r == (52,37,34), r)
r = lua(L, "return NS.minimap.holder.zone:GetText()", ns)
check("the zone's name across the map", r == "Elwynn Forest", r)
r = lua(L, "local IB = NS.infobar; IB.frame:Show(); IB.update(); return IB.cells.gold.t:GetText(), IB.cells.dura.t:GetText(), IB.cells.clock.t:GetText() ~= ''", ns)
check("info bar: gold and the lowest durability (25%)", r == (lua(L, "return NS.money(1234567)", ns), "25%", True), r)
r = lua(L, """local ib = NS.infobar
local f, cells = ib.frame, ib.cells
local old = f:GetWidth()
f:SetWidth(140)
cells.gold.t:SetText("12345g 67s 89c")
ib.layout()
local sum = 16
for _, key in ipairs({"clock","gold","dura"}) do sum = sum + cells[key]:GetWidth() end
f:SetWidth(old)
ib.update()
return sum""", ns)
check("Durability hover fits inside a narrow bar with both margins", r <= 140.001, r)
r = lua(L, """local tt = GameTooltip; local n0, mw0 = rawget(tt, 'NumLines'), rawget(tt, 'SetMinimumWidth')
local nm = rawget(tt, 'name'); rawset(tt, 'name', 'GameTooltip'); tt.NumLines = function() return 1 end; tt.SetMinimumWidth = nil
local l, rt = tt:CreateFontString(), tt:CreateFontString(); l:SetText(string.rep('x', 30)); rt:SetText('85%'); l:Show(); rt:Show()
GameTooltipTextRight1 = rt; local old = GameTooltipTextLeft1; GameTooltipTextLeft1 = l
tt:SetWidth(120); NS.infobar.fitTip(tt); local w = tt:GetWidth(); tt:SetWidth(400); NS.infobar.fitTip(tt); local w2 = tt:GetWidth()
GameTooltipTextLeft1 = old; GameTooltipTextRight1 = nil; tt.NumLines = n0; tt.SetMinimumWidth = mw0; rawset(tt, 'name', nm)
return w, w2""", ns)
check("a tooltip too narrow for its two columns is widened to fit them, a wide one is left alone", r == (180 + 16 + 18 + 24, 400), r)
r = lua(L, """local IB, tt = NS.infobar, GameTooltip; local f = IB.frame
f.GetCenter = function() return 1800, 1000 end; IB.anchorTip(tt, IB.cells.dura); local a = tt.points[1]
f.GetCenter = function() return 200, 100 end; IB.anchorTip(tt, IB.cells.dura); local b = tt.points[1]
f.GetCenter = nil
return a[1], a[2] == f, a[3], b[1], b[3], tt._owner[2]""", ns)
check("info bar tooltips line up with the strip's edge and open inward (top right: under it, growing left)", r == ("TOPRIGHT", True, "BOTTOMRIGHT", "BOTTOMLEFT", "TOPLEFT", "ANCHOR_NONE"), r)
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
check("the centred layout places focus, pet and the party block", r == (190, -230, "LEFT", 30, 80), r)
r = lua(L, "NS.set('quick', 'scale', 1.2); local p = NS.uf.frames.player.points[1]; local s = NS.uf.frames.player:GetScale(); NS.set('quick', 'scale', 1); return s, p[4]", ns)
check("Scale 120%: frames grow and keep their place on screen", r[0] == 1.2 and abs(r[1] - (-190 / 1.2)) < 0.01, r)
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
check("Reset position: back to the layout's place", r == (None, -190), r)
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
check("nudges in a row are one step; then the drag; then the layout's place", r == (2, "Player moved", -296, None, -190), r)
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
check("a fresh install builds with no saved data", ns4.lastError is None and lua(L4, "return BeautifulUIDB.schema", ns4) == 2)
L5, ns5 = boot(saved="{newChars = 'own'}")
r = lua(L5, "return NS.profileName(), NS.DB().profiles['Leon - Forever'] ~= nil", ns5)
check("New characters: Their own gives a new character a profile of its own", r == ("Leon - Forever", True), r)
L6, ns6 = boot(saved="{profiles = {Default = {mods = {look = {edges = 'square', theme = 'warlock'}}, pos = {}}}}")
r = lua(L6, "for _, k in ipairs(NS.ui.order) do NS.ui.open(k) end; return NS.skin.square, NS.kit.theme[1], NS.lastError", ns6)
check("square edges and another theme build every page", r == (True, "warlock", None), r)

Lready, nsready = boot(saved="{schema = 2, setupDone = true}")
r = lua(Lready, """local p,r = NS.party.frames.party1.readyIcon,NS.raid.frames[1].readyIcon
__units.party1, __units.raid1 = __units.player, __units.player
local answers = {raid1='ready'}
GetReadyCheckStatus = function(u) return answers[u] end
local off = not p:IsShown() and not r:IsShown()
__fire('READY_CHECK')
local waiting = p:IsShown() and p.file:find('ReadyCheck-Waiting',1,true) ~= nil
local ready = r:IsShown() and r.file:find('ReadyCheck-Ready',1,true) ~= nil
answers.party1 = 'notready'; __fire('READY_CHECK_CONFIRM','party1',false)
local no = p.file:find('ReadyCheck-NotReady',1,true) ~= nil
__fire('READY_CHECK_FINISHED')
local held = p:IsShown()
answers.party1='ready'; __fire('READY_CHECK'); __runTimers()
local nextCheck = p:IsShown() and p.file:find('ReadyCheck-Ready',1,true) ~= nil
__units.raid1=nil; __fire('GROUP_ROSTER_UPDATE')
local gone = not r:IsShown()
__fire('READY_CHECK_FINISHED'); __runTimers()
return off,waiting,ready,no,held,nextCheck,gone,not p:IsShown(),p.points[1][1],r.points[1][1],p:GetWidth()>0,r:GetWidth()>0""", nsready)
check("Centred party and raid ready icons follow replies, roster changes, finish and consecutive checks", r == (True,)*8+("CENTER","CENTER",True,True), r)

Lnative, nsnative = boot(saved="{schema=2, setupDone=true}",before="""
local original=CreateFrame
function CreateFrame(kind,name,parent,template)
 local row=original(kind,name,parent,template)
 if kind=="AuraContainer" then
  assert(template=="TargetFrameAuraContainerTemplate")
  function row:SetUnit(u) self.token=u end
  function row:GetUnit() return self.token end
  function row:GetNumVisibleFlowLayoutLines() return self.num end
  function row:UpdateAllAuras() self.num=2 end
 end
 return row
end
""")
r=lua(Lnative,"""local F=NS.uf.frames
for _,unit in ipairs({"player","target","focus"}) do
 __units[unit]=__units.player
 __auras[unit]={HELPFUL={{auraInstanceID=7,icon=123}},HARMFUL={}}
 local f=F[unit]; f:Show(); NS.uf.auraUpdate(f)
 local a=f.combatAuras
 assert(a:GetUnit()==unit and a:GetParent():GetParent()==f and f.auraRow:IsShown())
 assert(__drivers[a:GetParent()]=="[combat] show; hide")
end
__combat=true; __fire("PLAYER_REGEN_DISABLED")
local active=not F.player.auraRow:IsShown() and not F.target.auraRow:IsShown() and not F.focus.auraRow:IsShown()
F.target.combatAuras.num=0; NS.LK.ticks["bui-unit-auras"].fn()
local fallback=F.target.auraRow:IsShown() and not F.player.auraRow:IsShown()
__fire("PLAYER_TARGET_CHANGED")
assert(F.target.combatAuras.num==2 and not F.target.auraRow:IsShown())
F.focus.combatAuras.num=0
__fire("PLAYER_FOCUS_CHANGED")
assert(F.focus.combatAuras.num==2)
__combat=false; __fire("PLAYER_REGEN_ENABLED")
return active,fallback,F.player.auraRow:IsShown(),F.focus.auraRow:IsShown()""",nsnative)
check("Combat aura containers bind independently, fall back when empty and hand back after combat",r==(True,)*4,r)
Lgrid, nsgrid = boot(saved="{schema=2, setupDone=true}")
r = lua(Lgrid, """local F,api = NS.uf.frames,C_UnitAuras
local base = {player=100,target=200,focus=300}
for unit in pairs(base) do __units[unit]=__units.player; F[unit]:Show() end
api.GetAuraDataByIndex=function() return nil end
api.GetUnitAuraInstanceIDs=function(u,filter)
 if not base[u] then return {} end
 if filter=='HARMFUL' then return {1} end
 return {2,3}
end
api.GetAuraDataByAuraInstanceID=function(u,id)
 if id==2 or not base[u] then return nil end
 return {icon=base[u]+id,applications=__secret(2),duration=__secret(30)}
end
__combat=true; __fire('PLAYER_REGEN_DISABLED')
local function correct(u)
 local f=F[u]
 return f.auraCount==2 and f.auraIcons[1].icon.file==base[u]+1 and f.auraIcons[2].icon.file==base[u]+3
end
local initial=correct('player') and correct('target') and correct('focus')
api.GetUnitAuraInstanceIDs=nil
__fire('UNIT_AURA','target',{removedAuraInstanceIDs={1},addedAuras={{auraInstanceID=4,isHelpful=true}}})
local changed=F.target.auraCount==2 and not F.target.auraIcons[1].harm and F.focus.auraIcons[1].harm
__fire('PLAYER_TARGET_CHANGED')
local target=F.target.auraCount==0 and not F.target.auraRow:IsShown() and correct('focus')
__fire('PLAYER_FOCUS_CHANGED')
local focus=F.focus.auraCount==0 and correct('player')
__fire('UNIT_AURA','focus',{addedAuras={{auraInstanceID=5,isHarmful=true}}})
local fresh=F.focus.auraIcons[1].icon.file==305 and F.focus.auraCount==1
base.focus=nil
NS.LK.ticks['bui-unit-auras'].fn()
local cleared=not F.focus.auraRow:IsShown() and correct('player')
__combat=false; __fire('PLAYER_REGEN_ENABLED')
return initial,changed,target,focus,fresh,cleared,F.player.auraCount""",nsgrid)
check("Combat grids follow player, target and focus independently through missing index reads, swaps and missed events", r==(True,)*6+(0,),r)

# ---------------------------------------------------------------- 15. 1.2: party buffs and debuffs
L5, ns5 = boot(saved="{schema = 1}")
lua(L5, "NS.party.frames.party1:Show(); NS.party.frames.party2:Show()", ns5)  # the game's unit watch shows them in a group
r = lua(L5, """local F = NS.uf.frames
local old, focus = __units.target, __units.focus
__units.target, __units.focus = __units.player, __units.player
local bar = NS.bars.bars.stancebar.holder
local rect, shown = bar.GetRect, bar.IsVisible
bar.IsVisible = function() return true end
bar.GetRect = function() return 100,160,180,30 end
F.player.GetRect = function() return 100,100,200,58 end
for _, id in ipairs({"player","target","focus"}) do
  __auras[id] = __auras.party1
  __fire("UNIT_AURA",id)
end
local a,b,c = F.player.auraCount,F.target.auraCount,F.focus.auraCount
local gap = F.player.auraRow.points[1][5]
bar.GetRect,bar.IsVisible,F.player.GetRect = rect,shown,nil
__auras.player,__auras.target,__auras.focus = nil,nil,nil
__units.target,__units.focus = old,focus
__fire("UNIT_AURA","player")
return a,b,c,gap,F.player.auraRow:IsShown()""",ns5)
check("Self-target, player and focus grids update independently and clear the stance bar",r == (3,3,3,36,False),r)
r = lua(L5, """local t = NS.uf.frames.target
__units.target = __units.party1
local a = {HARMFUL = {}, HELPFUL = {}}
for i = 1, 43 do a.HELPFUL[i] = {icon = i} end
a.HARMFUL[1] = {icon = 999}
__auras.target = a
NS.uf.auraUpdate(t)
local n = t.auraCount
local wrap = t.auraIcons[2].points[1][5] < t.auraIcons[1].points[1][5]
__auras.target = nil
NS.uf.auraUpdate(t)
local p = NS.party.frames.party1
NS.uf.inspect(p)
local total = NS.uf.detail.total
NS.uf.closeInspect(p)
return n, wrap, t.auraIcons[44]:IsShown(), total, NS.uf.detail:IsShown()""", ns5)
check("All target effects wrap, clear on swap, and group inspection includes other casters", r == (44, True, False, 3, False), r)

r = lua(L5, """local f = NS.party.frames.party1; local d, b = f.auraIcons[1], f.auraIcons[2]
return f.auraCount, d:IsShown(), d.edge.rgba[3], d.count:GetText(), d.cd._cd[1], d.cd._cd[2], b:IsShown(), b:GetWidth() < d:GetWidth(), f.auraIcons[3]:IsShown()""", ns5)
check("party: Mira's magic debuff (blue edge, 2 stacks, its timer) and both buffs, smaller", r == (3, True, 1, "2", 995, 10, True, True, True), r)
r = lua(L5, "local f = NS.party.frames.party1; local p = f.auraIcons[1].points[1]; return p[1], p[2] == f, p[3]", ns5)
check("the icons sit to the right of the member", r == ("TOPLEFT", True, "TOPRIGHT"), r)
r = lua(L5, "NS.set('party', 'buffs', 'all'); local a = NS.party.frames.party1.auraCount; NS.set('party', 'debuffs', 'none'); local b = NS.party.frames.party1.auraCount; NS.set('party', 'buffs', 'none'); return a, b, NS.party.frames.party1.auraCount", ns5)
check("Buffs: All shows both buffs; Debuffs: None and Buffs: None leave the row empty", r == (3, 2, 0), r)
r = lua(L5, "NS.set('party', 'buffs', 'mine'); NS.set('party', 'debuffs', 'dispel'); NS.set('party', 'grow', 'across'); local f = NS.party.frames.party1; local p = f.auraIcons[1].points[1]; NS.set('party', 'grow', 'down'); NS.set('party', 'debuffs', 'all'); return f.auraCount, p[3]", ns5)
check("You can remove keeps the magic debuff; across, the icons go under the member", r == (2, "BOTTOMLEFT"), r)
r = lua(L5, """__auras.party1.HARMFUL[1].duration = __secret(10); __auras.party1.HARMFUL[1].applications = __secret(2); __auras.party1.HARMFUL[1].dispelName = __secret('Magic')
__fire('UNIT_AURA', 'party1'); local d = NS.party.frames.party1.auraIcons[1]; return d:IsShown(), d.count:GetText(), d.edge.rgba[1], d.cd._cd""", ns5)
check("hidden aura values: the picture still shows; count, kind and timer are left out", r == (True, "", 0.8, False), r)
check("no error from hidden auras", ns5.lastError is None, ns5.lastError)
L5.execute("__auras.party1.HARMFUL = {}")
r = lua(L5, "__fire('UNIT_AURA', 'party1'); __fire('UNIT_AURA', 'party2'); return NS.party.frames.party1.auraCount, NS.party.frames.party2.auraCount", ns5)
check("a debuff that ends goes at once (the unit's aura event)", r == (1, 0), r)

# ---------------------------------------------------------------- 16. 1.2: action bars
r = lua(L5, "local b = ActionButton1; return b:GetParent() == NS.bars.bars.bar1.holder, b:GetWidth(), b.points[1][4], ActionButton12.points[1][4], NS.bars.bars.bar1.holder:GetWidth()", ns5)
check("the game's main bar buttons move into Beautiful UI's bar: 36 wide, 40 apart, the bar 476 wide", r == (True, 36, 0, 440, 476), r)
r = lua(L5, "local b = ActionButton1; return b.HotKey:GetText(), ActionButton2.HotKey:GetText(), ActionButton3.HotKey:GetText(), b.NormalTexture:GetAlpha(), b.SlotBackground:GetAlpha(), b.buiBack ~= nil", ns5)
check("keybinds shortened (S1, M4; the range dot stays), the game's square art faded, a slate square behind", r == ("S1", "M4", "●", 0, 0, True), r)
r = lua(L5, "return NS.taken.MainMenuBar ~= nil, NS.taken.MultiBarBottomLeft ~= nil, NS.taken.PetActionBar ~= nil, MainMenuBar:GetParent() == NS.hidden", ns5)
check("the emptied game bars are hidden (modern client: the micro menu has its own frame)", r == (True, True, True, True), r)
r = lua(L5, """local B = NS.bars.bars
return B.bar2.holder:IsShown(), B.bar3.holder:IsShown(), B.bar4.holder:IsShown(), B.bar4.holder:GetHeight(), B.petbar.shownBy, NS.mover.byId.bar1 ~= nil, NS.mover.byId.petbar ~= nil""", ns5)
check("defaults: two bottom bars, the side bars standing up (476 tall), the pet bar only with a pet, every bar in move-frames mode", r == (True, False, True, 476, "[pet] show; hide", True, True), r)
r = lua(L5, "local B = NS.bars.bars; return B.bar1.holder.points[1][1], B.bar1.holder.points[1][5], B.bar2.holder.points[1][5], B.stancebar.holder.points[1][1], B.stancebar.holder.points[1][4]", ns5)
check("placed by rule: main bar at the bottom, the next 40 above, stance bar above them at the main bar's left end", r == ("BOTTOM", 18, 58, "BOTTOMLEFT", -238), r)
r = lua(L5, "local p = NS.uf.cast.points[1]; return p[1], p[5]", ns5)
check("your cast bar sits above the bars (two bottom, two extra) and the pet and stance bars", r == ("BOTTOM", 229), r)
r = lua(L5, """NS.set('actionbars', 'rows', 3); local a = NS.bars.bars.bar3.holder:IsShown()
NS.set('actionbars', 'rows', 1); local b, c = NS.bars.bars.bar2.holder:IsShown(), NS.bars.bars.bar3.holder:IsShown()
NS.set('actionbars', 'rows', 2); return a, b, c""", ns5)
check("Bottom bars: 3 shows the third, 1 hides the other two", r == (True, False, False), r)
r = lua(L5, "NS.set('actionbars', 'size', 'L'); local w, bw = NS.bars.bars.bar1.holder:GetWidth(), ActionButton1:GetWidth(); local ps = PetActionButton1:GetWidth(); NS.set('actionbars', 'size', 'M'); return w, bw, ps", ns5)
check("large buttons: 42 wide, the main bar 548; pet buttons smaller (34)", r == (548, 42, 34), r)
r = lua(L5, "NS.set('actionbars', 'keybinds', false); local a = ActionButton1.HotKey:GetAlpha(); NS.set('actionbars', 'keybinds', true); NS.set('actionbars', 'macros', false); local m = ActionButton1.Name:GetAlpha(); NS.set('actionbars', 'macros', true); return a, ActionButton1.HotKey:GetAlpha(), m, ActionButton1.Name:GetAlpha()", ns5)
check("Keybind text and Macro names turn off and on", r == (0, 1, 0, 1), r)
r = lua(L5, "NS.set('actionbars', 'petStance', false); local a, b = NS.bars.bars.petbar.shownBy, NS.bars.bars.stancebar.holder:IsShown(); NS.set('actionbars', 'petStance', true); return a, b, NS.bars.bars.petbar.shownBy", ns5)
check("Pet and stance bars off hides both; on brings the pet bar's condition back", r == (False, False, "[pet] show; hide"), r)
r = lua(L5, "MultiBarBottomLeft:UpdateGridLayout(); local b = MultiBarBottomLeftButton2; return b.points[1][2] == NS.bars.bars.bar2.holder, b.points[1][4]", ns5)
check("when the game lays its bar out again, our buttons go back in place", r == (True, 40), r)
r = lua(L5, "__combat = true; NS.set('actionbars', 'size', 'S'); local w = ActionButton1:GetWidth(); __combat = false; NS.LK.flush(); local w2 = ActionButton1:GetWidth(); NS.set('actionbars', 'size', 'M'); return w, w2", ns5)
check("a resize in combat waits for the end of combat", r == (36, 30), r)
r = lua(L5, "NS.applyPreset('compact'); local s = ActionButton1:GetWidth(); NS.applyPreset('centred'); return s, ActionButton1:GetWidth()", ns5)
check("the compact layout uses small buttons, the others medium", r == (30, 36), r)
r = lua(L5, """local B = NS.bars
return MultiBar5Button1:GetParent() == B.bars.bar6.holder, B.bars.bar6.holder:IsShown(), B.bars.bar7.holder:IsShown(), B.bars.bar8.holder:IsShown(),
  B.bars.bar6.holder.points[1][5], B.bars.bar7.holder.points[1][5], MultiBar5:GetParent() == NS.hidden, MultiBar7:GetParent() == NS.hidden, NS.mover.byId.bar6 ~= nil""", ns5)
check("Extra bars: the game's bars 6-8 are taken over; those it showed (6, 7) stack above the bottom bars, 8 stays hidden", r == (True, True, True, False, 98, 138, True, True, True), r)
r = lua(L5, "NS.set('actionbars', 'extra', false); local a, p = NS.bars.bars.bar6.holder:IsShown(), NS.uf.cast.points[1][5]; NS.set('actionbars', 'extra', true); return a, p, NS.uf.cast.points[1][5]", ns5)
check("Extra bars off hides them and the cast bar comes down 80", r[0] is False and r[2] - r[1] == 80, r)
r = lua(L5, "MultiBarRight:SetParent(UIParent); MultiBar6:SetParent(UIParent); return MultiBarRight:GetParent() == NS.hidden, MultiBar6:GetParent() == NS.hidden, #NS.bars.stillShown()", ns5)
check("a game bar the game moves back out is hidden again; none is left on screen", r == (True, True, 0), r)
r = lua(L5, """MultiBarRightButton3:SetParent(MultiBarRight); MultiBarRightButton3:SetPoint('LEFT', MultiBarRight, 'LEFT', 100, 0)
local b = MultiBarRightButton3; return b:GetParent() == NS.bars.bars.bar4.holder, b.points[1][2] == NS.bars.bars.bar4.holder, b.points[1][5]""", ns5)
check("a button the game takes back or anchors to its own bar goes back into ours", r == (True, True, -80), r)
check("no errors from the action bars", ns5.lastError is None, ns5.lastError)
L6, ns6 = boot(saved="{schema = 1}", before="MicroMenuContainer = nil; MainMenuBarLeftEndCap = UIParent:CreateTexture(); ActionBarUpButton = CreateFrame('Button', 'ActionBarUpButton', MainMenuBar)")
r = lua(L6, "return NS.taken.MainMenuBar == nil, MainMenuBarLeftEndCap:GetAlpha(), NS.taken.ActionBarUpButton ~= nil, NS.bars.bars.bar1.holder.points[1][5]", ns6)
check("older client (micro menu on the main bar): the main bar stays, only its art and page arrows go, the bars sit higher", r == (True, 0, True, 48), r)

# ---------------------------------------------------------------- 17. 1.2: Show
r = lua(L5, """NS.set('actionbars', 'show', 'hover'); for i = 1, 6 do NS.fader.tick() end
local a = NS.bars.bars.bar1.holder:GetAlpha(); __mouseOver[NS.bars.bars.bar1.holder] = true; for i = 1, 6 do NS.fader.tick() end
local b = NS.bars.bars.bar1.holder:GetAlpha(); __mouseOver = {}; NS.set('actionbars', 'show', 'always'); return a, b, NS.bars.bars.bar1.holder:GetAlpha()""", ns5)
check("Show: Mouse over fades the bars out, the mouse brings them back; Always puts them back to full", r == (0, 1, 1), r)
r = lua(L5, "for i = 1, 6 do NS.fader.tick() end return NS.bars.bars.bar4.holder:GetAlpha(), NS.bars.bars.bar1.holder:GetAlpha()", ns5)
check("(1.33.1) the side bars show all the time by default (mouse over is a choice); the main bar stays", r == (1, 1), r)
r = lua(L5, """NS.set('unitframes', 'show', 'ooc'); __combat = true; for i = 1, 6 do NS.fader.tick() end local a = NS.uf.frames.player:GetAlpha()
__combat = false; for i = 1, 6 do NS.fader.tick() end local b = NS.uf.frames.player:GetAlpha()
NS.set('unitframes', 'show', 'combat'); for i = 1, 6 do NS.fader.tick() end local c = NS.uf.frames.player:GetAlpha()
NS.set('unitframes', 'show', 'always'); return a, b, c""", ns5)
check("Out of combat: the player frame fades in a fight; In combat: a target alone leaves it hidden", r == (0, 1, 0), r)
r = lua(L5, """local f, FD = NS.bars.bars.bar1.holder, NS.fader
local old, cursor = MouseIsOver, __cursor
MouseIsOver = nil
f.GetRect = function() return 100, 50, 300, 40 end
f.GetEffectiveScale = function() return 1.5 end
local function check(mode, fight, x)
  __cursor, __combat = {x,90}, fight
  NS.set("actionbars","show",mode)
  for i=1,6 do FD.tick() end
  return f:GetAlpha()
end
local a,b = check("combat",false,0),check("combat",true,0)
local c,d = check("ooc",true,0),check("ooc",false,0)
local e,g,h = check("hover",false,0),check("hover",false,180),check("hover",false,0)
MouseIsOver, __cursor, f.GetRect, f.GetEffectiveScale = old,cursor,nil,nil
NS.set("actionbars","show","always")
return a,b,c,d,e,g,h""",ns5)
check("Buttons follow combat both ways and detect the cursor on a scaled transparent holder",r == (0,1,0,1,0,1,0),r)
r = lua(L5, "NS.set('infobar', 'show', 'hover'); NS.set('party', 'show', 'hover'); NS.mover.unlock(); for i = 1, 6 do NS.fader.tick() end local a, b = NS.infobar.frame:GetAlpha(), NS.party.holder:GetAlpha(); NS.mover.lock(); NS.set('infobar', 'show', 'always'); NS.set('party', 'show', 'always'); return a, b", ns5)
check("move-frames mode shows the info bar whatever Show says; the party fades behind its preview", r == (1, 0), r)
r = lua(L5, "NS.set('actionbars', 'sideHover', true); NS.set('actionbars', 'sideHover', false); NS.set('actionbars', 'hide', 0); NS.set('infobar', 'hide', 0); local t = NS.LK.ticks['bui-fade']; NS.set('actionbars', 'hide', 1); NS.set('infobar', 'hide', 1); return t == nil", ns5)
check("with every part on Always and no hide rules, nothing ticks", r is True, r)

# ---------------------------------------------------------------- 18. 1.2: the setup questions
r = lua(L5, "return NS.DB().setupDone, NS.ui.frame == nil or not NS.ui.frame:IsShown()", ns5)
check("an install from 1.0 or 1.1 counts as set up: the questions don't open by themselves", r == (True, True), r)
L7, ns7 = boot()
r = lua(L7, "return NS.DB().setupDone, NS.ui.frame ~= nil and NS.ui.frame:IsShown(), NS.ui.current", ns7)
check("a fresh install opens Quick once without setup questions", r == (True, True, "quick"), r)
check("welcome points to layout", "Choose a layout" in chat(L7), chat(L7)[-200:])

# ---------------------------------------------------------------- 19. 1.2: sharing a profile
r = lua(L7, """NS.set('party', 'healthText', 'both'); NS.profile().pos.player = {'CENTER', 'CENTER', -300, -180}
NS.profile().mods.party.bogus = 5; NS.profile().mods.minimap = NS.profile().mods.minimap or {}; NS.profile().mods.minimap.size = 'XXL'
NS.profile().pos.junk = {'NOWHERE', 'CENTER', 1, 2}
local s = NS.profiles.export(); local ok, msg, name = NS.profiles.import(s)
local p = NS.profile()
return s:sub(1, 5), s:find('[^%w%-_:]') == nil, ok, name, NS.profileName(), p.mods.party.healthText, p.pos.player[3], p.mods.party.bogus, p.mods.minimap and p.mods.minimap.size, p.pos.junk""", ns7)
check("a profile goes out as a plain string and comes back as a new profile with its settings and places", r[:7] == ("BUI1:", True, True, "Default 2", "Default 2", "both", -300), r)
check("an import keeps only settings and places this version knows", r[7:] == (None, None, None), r[7:])
r = lua(L7, """local s = NS.profiles.export(); local a = select(2, NS.profiles.import(s:sub(1, #s - 3)))
local b = select(2, NS.profiles.import('hello')); local c = select(2, NS.profiles.import(''))
local mid = math.floor(#s / 2); local ch = s:sub(mid, mid) == 'A' and 'B' or 'A'
local d = select(2, NS.profiles.import(s:sub(1, mid - 1) .. ch .. s:sub(mid + 1)))
return a, b, c, d""", ns7)
check("a cut, changed or wrong string is refused with a reason", r == ("That string is cut short or changed. Copy all of it again.", "That isn't a Beautiful UI profile string.", "Paste a profile string first.", "That string is cut short or changed. Copy all of it again."), r)
r = lua(L7, """local PR = NS.profiles; local out = {}; PR.write({a = 'x:y', b = {1, 2, true}, c = -1.5}, out, 0); local t = PR.read(table.concat(out), 1, 0)
return t.a, t.b[2], t.b[3], t.c""", ns7)
check("the reader reads back strings with colons, lists, true and decimals", r == ("x:y", 2, True, -1.5), r)
r = lua(L7, "NS.ui.open('profiles'); NS.options.export(); return NS.options.shareBox:GetText():sub(1, 5), NS.options.shareBox.box:HasFocus()", ns7)
check("Copy this profile puts the string in the box, selected", r == ("BUI1:", True), r)
check("no errors from setup or sharing", ns7.lastError is None, ns7.lastError)

# ---------------------------------------------------------------- 20. 1.3: raid frames
L8, ns8 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L8, """local R = NS.raid; local f = R.frames[1]
return #R.frames, f:GetAttribute('unit'), f:GetAttribute('*type1'), f:GetParent() == R.holder, __watched[R.frames[40]] == true, __drivers[R.holder], CompactRaidFrameContainer:GetParent() == NS.hidden, CompactRaidFrameManager:GetParent() == NS.hidden""", ns8)
check("raid frames: 40 secure buttons in one block, each shown with its member, the block only in a raid; the game's raid frames and raid manager hidden", r == (40, "raid1", "target", True, True, "[group:raid] show; hide", True, True), r)
r = lua(L8, "local R = NS.raid; return R.holder:GetWidth(), R.holder:GetHeight(), R.frames[1]:GetWidth()", ns8)
check("medium: eight groups side by side, 860 by 246; each member 104 wide", r == (860, 246, 104), r)
L8.execute("""__raid = {{'Leon', 2, 1}, {'Mira', 0, 2}, {'Tobin', 0, 1}}
__units.raid1 = __units.player; __units.raid2 = __units.party1; __units.raid3 = __units.party2
__auras.raid2 = __auras.party1; __range.raid1 = true; __range.raid2 = true; __range.raid3 = false""")
r = lua(L8, """__fire('GROUP_ROSTER_UPDATE'); local F = NS.raid.frames
return F[1].points[1][4], F[1].points[1][5], F[2].points[1][4], F[2].points[1][5], F[3].points[1][4], F[3].points[1][5]""", ns8)
check("each member sits in their raid group's column, in roster order (Leon and Tobin in group 1, Mira in group 2)", r == (0, 0, 108, 0, 0, -50), r)
r = lua(L8, "local F = NS.raid.frames; for i = 1, 3 do F[i]:Show() end; return F[1].name:GetText(), F[2].htext:GetText(), F[2].level.shown, F[1].name.points[1][1]", ns8)
check("names at the top, health text from the party's choice (percent), no level", r == ("Leon", "75%", False, "TOPLEFT"), r)
r = lua(L8, """local f = NS.raid.frames[2]; NS.uf.inspect(f)
local n = NS.uf.detail.total; NS.uf.closeInspect(f); return n""", ns8)
check("Raid hover shows all three effects even when only two fit", r == 3, r)
r = lua(L8, "local f = NS.raid.frames[2]; NS.uf.auraUpdate(f); local d = f.auraIcons[1]; local p = d.points[1]; return f.auraCount, p[1], p[2] == f.health, d:GetWidth()", ns8)
check("debuffs inside the frame at the bottom left, small; one buff fits beside it", r == (2, "BOTTOMLEFT", True, 16), r)
r = lua(L8, """local f = NS.raid.frames[2]
local before, guid = __auras.raid2, UnitGUID
local owner = "A"
UnitGUID = function(u) if u == "raid2" then return owner end return guid(u) end
__auras.raid2 = {HARMFUL={{icon=710, auraInstanceID=41}}, HELPFUL={{icon=720, mine=true, auraInstanceID=42}}}
NS.uf.auraUpdate(f)
__combat = true; __auras.raid2 = nil
NS.uf.auraUpdate(f)
local a = f.auraCount
NS.uf.onEvent(f, "UNIT_AURA", "raid2", {removedAuraInstanceIDs={41}})
local b = f.auraCount
owner = "B"; NS.uf.auraUpdate(f)
local c = f.auraCount
local old = C_UnitAuras.GetUnitAuras
C_UnitAuras.GetUnitAuras = function(u, filter) if u == "raid2" then return {{icon=730,auraInstanceID=43}} end end
NS.uf.auraUpdate(f)
local d = f.auraCount
C_UnitAuras.GetUnitAuras = old
__combat = false; __auras.raid2 = before; UnitGUID = guid
NS.uf.auraUpdate(f)
return a,b,c,d""",ns8)
check("raid icons recover blank combat scans, clear removals and reset on slot reuse",r == (2,1,0,2),r)
r = lua(L8, "NS.raid.rangeTick(); local F = NS.raid.frames; return F[1]:GetAlpha(), F[3]:GetAlpha()", ns8)
check("a raid member out of range fades (the party's Fade out of range)", r == (1, 0.45), r)
r = lua(L8, "NS.set('party', 'healthText', 'none'); local a = NS.raid.frames[2].htext:GetText(); NS.set('party', 'healthText', 'percent'); return a", ns8)
check("the party's Health text reaches the raid frames at once", r == "", r)
r = lua(L8, "NS.set('raid', 'grow', 'rows'); local R = NS.raid; local w, h, x, y = R.holder:GetWidth(), R.holder:GetHeight(), R.frames[2].points[1][4], R.frames[2].points[1][5]; NS.set('raid', 'grow', 'columns'); return w, h, x, y", ns8)
check("Groups: Stacked puts each group in a row (536 by 396), Mira in the second", r == (536, 396, 0, -50), r)
r = lua(L8, "NS.set('raid', 'size', 'L'); local w = NS.raid.frames[1]:GetWidth(); NS.set('raid', 'size', 'M'); return w", ns8)
check("large raid frames are 128 wide", r == 128, r)
r = lua(L8, "__combat = true; __raid[2][3] = 3; __fire('GROUP_ROSTER_UPDATE'); local x = NS.raid.frames[2].points[1][4]; __combat = false; NS.LK.flush(); return x, NS.raid.frames[2].points[1][4]", ns8)
check("a roster change in combat moves frames only when the fight ends", r == (108, 216), r)
r = lua(L8, "NS.applyPreset('classic'); local p = NS.raid.holder.points[1]; NS.applyPreset('compact'); local s = NS.get('raid', 'size'); NS.applyPreset('centred'); return p[1], p[4], p[5], s, NS.mover.byId.raid ~= nil", ns8)
check("layouts place the raid block (Classic: where the party sits) and Compact makes it small; it moves in move-frames mode", r == ("TOPLEFT", 24, -140, "S", True), r)
r = lua(L8, "local f = NS.raid.frames[1]; local n = NS.uf.cut('Wintermourne', 10); __units.raid1.name = 'Wintermourne'; NS.uf.update(f); local t = f.name:GetText(); __units.raid1.name = 'Leon'; return n, t, f.ptext.shown, NS.uf.cut('Ætherwynd', 3)", ns8)
check("raid names are cut to fit (10 letters on medium, UTF-8 safe) and raid frames show no power numbers", r == ("Wintermour", "Wintermour", False, "Æth"), r)
check("no errors from the raid frames", ns8.lastError is None, ns8.lastError)
L9, ns9 = boot(before="__addons = {'BeautifulUI', 'EllesmereUI', 'EllesmereUIRaidFrames'}")
r = lua(L9, "return NS.modules.raid.state, CompactRaidFrameContainer:GetParent() == UIParent, BeautifulUI_Raid == nil", ns9)
check("beside another UI addon's group frames: our raid frames stay off and the game's aren't touched", r == ("beside", True, True), r)

# ---------------------------------------------------------------- 21. 1.3: a profile per talent spec
r = lua(L8, "local s = NS.profiles.specs(); return #s, s[1][1], s[1][2], s[3][2], NS.profiles.activeSpec()", ns8)
check("this character's three specs, Holy in use", r == (3, "spec1", "Holy", "Retribution", "spec1"), r)
r = lua(L8, """NS.party.frames.party1:Show(); local PR = NS.profiles; PR.new('Tank'); NS.set('party', 'healthText', 'none'); PR.use('Default')
local a = NS.party.frames.party1.htext:GetText(); NS.reloadWanted = false
PR.use('Tank'); local b = NS.party.frames.party1.htext:GetText(); local rw = NS.reloadWanted; PR.use('Default')
return a, b, rw""", ns8)
check("switching profile applies its settings at once, with no reload when nothing needs one", r == ("75%", "", False), r)
L8.execute("__msgs = {}")
r = lua(L8, """local PR = NS.profiles; PR.setSpec('spec2', 'Tank'); local a = NS.profileName()
__spec = 2; __fire('PLAYER_SPECIALIZATION_CHANGED', 'player'); local b = NS.profileName()
__spec = 1; __fire('PLAYER_SPECIALIZATION_CHANGED', 'player'); return a, b, NS.profileName(), NS.char().specs.spec2""", ns8)
check("naming a profile for Protection: changing to it switches profile; back to Holy (no profile named) leaves it", r == ("Default", "Tank", "Tank", "Tank"), r)
check("and says so in chat", "Tank profile for Protection" in chat(L8), chat(L8)[-200:])
r = lua(L8, "local PR = NS.profiles; PR.setSpec('spec1', 'Default'); local a = NS.profileName(); PR.setSpec('spec1', nil); return a, NS.char().specs.spec1", ns8)
check("naming one for the spec in use switches at once; Don't switch clears it", r == ("Default", None), r)
r = lua(L8, "NS.ui.open('profiles'); local d = NS.options.specDrops; return #d, d[2].opts[1][2], d[2].t:GetText()", ns8)
check("Profiles > Talent specs: a menu per spec, Don't switch first, Protection showing Tank", r == (3, "Don't switch", "Tank"), r)
r = lua(L8, "NS.profiles.use('Tank'); NS.profiles.delete('Tank'); return NS.char().specs.spec2, NS.profileName()", ns8)
check("deleting a profile takes it off the specs too", r == (None, "Default"), r)
check("no errors from talent specs", ns8.lastError is None, ns8.lastError)
L10, ns10 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {}, pos = {}}, Heals = {mods = {party = {healthText = 'value'}}, pos = {}}}, chars = {['Player-1-0000AAAA'] = {profile = 'Default', specs = {spec2 = 'Heals'}}}}", before="__spec = 2")
r = lua(L10, "return NS.profileName(), NS.party.frames.party1.hmode()", ns10)
check("at login the spec's profile takes over before anything is built", r == ("Heals", "value"), r)
L11, ns11 = boot(before="GetNumSpecializations = nil; GetSpecialization = nil; function GetNumTalentGroups() return 2 end; function GetActiveTalentGroup() return 2 end")
r = lua(L11, "local s = NS.profiles.specs(); return #s, s[1][2], s[2][2], NS.profiles.activeSpec()", ns11)
check("an older client's two talent groups count as two specs", r == (2, "Main talents", "Second talents", "group2"), r)
L12, ns12 = boot(before="GetNumSpecializations = nil; GetSpecialization = nil")
r = lua(L12, "NS.ui.open('profiles'); return #NS.profiles.specs(), NS.profiles.activeSpec(), #NS.options.specDrops, NS.lastError", ns12)
check("one set of talents: nothing to switch, and the page says so", r == (0, None, 0, None), r)

# ---------------------------------------------------------------- 22. 1.4: tooltips
r = lua(L8, "local T = NS.tooltips; local c = T.cards.GameTooltip; return NS.modules.tooltips.state, GameTooltip.NineSlice:GetAlpha(), c:GetParent() == GameTooltip, c.bg ~= nil, T.cards.ItemRefTooltip ~= nil, T.how", ns8)
check("tooltips: the game's border fades and a card sits behind GameTooltip and ItemRefTooltip (older client: script hooks)", r == ("on", 0, True, True, True, "script hooks"), r)
r = lua(L8, "__ttLink = 'item:19019'; GameTooltip.scripts.OnTooltipSetItem(GameTooltip); local c = NS.tooltips.cards.GameTooltip; local e = c.edge.rgba; local s = c.strip.rgba; return c.strip:IsShown(), s[1], s[2], s[3], e[1] == NS.kit.C.edge[1]", ns8)
check("(1.21) a legendary item's tooltip has a strip of its quality colour down the left; the outline stays slate", r == (True, 1, 0.5, 0, True), r)
r = lua(L8, "GameTooltip.scripts.OnTooltipCleared(GameTooltip); __ttLink = 'item:2589'; GameTooltip.scripts.OnTooltipSetItem(GameTooltip); local e = NS.tooltips.cards.GameTooltip.edge.rgba; local c = NS.kit.C.edge; __ttLink = nil; return e[1] == c[1] and e[2] == c[2]", ns8)
check("a common item keeps the theme's edge", r is True, r)
r = lua(L8, """GameTooltip.lines = nil; __ttUnit = 'party1'; __units.party1target = __units.target
GameTooltip.scripts.OnTooltipSetUnit(GameTooltip); local e = NS.tooltips.cards.GameTooltip.edge.rgba; local c = GameTooltipTextLeft1.color
return e[1], c[1], GameTooltip.lines and GameTooltip.lines[1], GameTooltipStatusBar:GetAlpha(), GameTooltipStatusBar:GetHeight()""", ns8)
check("Mira's tooltip: edged and named in her class colour, a Target line for Hogger, a thin health bar", r == (0.96, 0.96, "Target: Hogger", 1, 4), r)
r = lua(L8, "__units.party1target = __units.player; GameTooltip.lines = nil; GameTooltip.scripts.OnTooltipSetUnit(GameTooltip); local a = GameTooltip.lines[1]; NS.set('tooltips', 'target', false); GameTooltip.lines = nil; GameTooltip.scripts.OnTooltipSetUnit(GameTooltip); NS.set('tooltips', 'target', true); __units.party1target = nil; __ttUnit = nil; return a, GameTooltip.lines", ns8)
check("targeting you says You; Target line off leaves it out", r == ("Target: You", None), r)
r = lua(L8, "NS.set('tooltips', 'health', false); local a = GameTooltipStatusBar:GetAlpha(); NS.set('tooltips', 'health', true); return a, GameTooltipStatusBar:GetAlpha()", ns8)
check("Health bar turns off and on", r == (0, 1), r)
r = lua(L8, "GameTooltip_SetDefaultAnchor(GameTooltip, UIParent); local p = GameTooltip.points[1]; return p[1], p[2] == NS.tooltips.anchor, NS.mover.byId.tooltip ~= nil, NS.tooltips.anchor.points[1][1]", ns8)
check("tooltips at the game's default place go to their own spot (bottom right, moved in move-frames mode)", r == ("BOTTOMRIGHT", True, True, "BOTTOMRIGHT"), r)
r = lua(L8, "NS.set('tooltips', 'anchor', 'cursor'); GameTooltip_SetDefaultAnchor(GameTooltip, UIParent); local o = GameTooltip._owner; NS.set('tooltips', 'anchor', 'spot'); return o[2]", ns8)
check("At the mouse: they follow the cursor", r == "ANCHOR_CURSOR_RIGHT", r)
r = lua(L8, """NS.set('tooltips', 'combat', 'shift'); __combat = true; GameTooltip:Show(); local a = GameTooltip.shown
__shift = true; GameTooltip:Show(); local b = GameTooltip.shown; __shift = false
NS.set('tooltips', 'combat', 'show'); GameTooltip:Show(); local c = GameTooltip.shown; __combat = false; return a, b, c""", ns8)
check("In a fight: With Shift hides tooltips unless Shift is held; Show leaves them", r == (False, True, True), r)
check("no errors from tooltips", ns8.lastError is None, ns8.lastError)

# ---------------------------------------------------------------- 23. 1.4: chat
r = lua(L8, "local CH = NS.chat; return NS.modules.chat.state, ChatFrame1Background:GetAlpha(), GeneralDockManager:GetAlpha(), ChatFrame2EditBoxLeft:GetAlpha(), CH.cards[1]:GetParent() == ChatFrame1, CH.cards[2] ~= nil, ChatFrame1._fade", ns8)
check("chat: the game's window and typing-box art fades, the game's tab strip goes invisible, a card behind each window, old lines fade as before", r == ("on", 0, 0, 0, True, True, True), r)
r = lua(L8, "local f = ChatFrame1:GetFont(); NS.set('chat', 'size', 'L'); local a = select(1, ChatFrame1:GetFont()); NS.set('chat', 'fade', false); local b = ChatFrame1._fade; NS.set('chat', 'fade', true); NS.set('chat', 'size', 'M'); return f == NS.kit.FONT, a == NS.kit.FONT, b", ns8)
check("the look's font at the chosen size; Fade old lines turns off", r == (True, True, False), r)
r = lua(L8, """local f = __chatFilters.CHAT_MSG_GUILD
local _, a = f(nil, 'CHAT_MSG_GUILD', 'see https://example.com/a?b=1 now')
local _, b = f(nil, 'CHAT_MSG_GUILD', 'www.example.org and |Hitem:1|h[www.not.this]|h')
local c = select(2, f(nil, 'CHAT_MSG_GUILD', 'no links here'))
local d = select(2, f(nil, 'CHAT_MSG_GUILD', __secret(1)))
return a, b, c, d""", ns8)
check("web addresses become links; the game's own links and hidden lines are left alone", r == (
    "see |cff8fb8ff|Haddon:BeautifulUI:url:https://example.com/a?b=1|h[https://example.com/a?b=1]|h|r now",
    "|cff8fb8ff|Haddon:BeautifulUI:url:www.example.org|h[www.example.org]|h|r and |Hitem:1|h[www.not.this]|h", None, None), r)
r = lua(L8, "__itemRefCallbacks.SetItemRef(nil, 'addon:BeautifulUI:url:https://example.com'); local B = NS.chat.boxFrame; return B.shown, B.edit:GetText(), B.title:GetText(), B.edit:HasFocus(), NS.chat.how", ns8)
check("clicking one opens the copy box with the address selected", r == (True, "https://example.com", "Copy the link", True, "addon links + SetItemRef"), r)
r = lua(L8, "NS.set('chat', 'links', false); local a = select(2, __chatFilters.CHAT_MSG_SAY(nil, 'x', 'https://a.b')); NS.set('chat', 'links', true); return a", ns8)
check("Web links off: addresses stay plain text", r is None, r)
r = lua(L8, """local CH = NS.chat
OneForAllDB = {qol={copyChat=true}}
CH.update()
local hidden = not CH.cards[1].copyBtn:IsShown() and not CH.cards[2].copyBtn:IsShown()
OneForAllDB = nil
ChatFrameChannelButton:Show()
NS.set("chat","buttons",true); CH.update()
local face = CH.faces[ChatFrameChannelButton]
local shown = face and face:IsShown()
NS.set("chat","buttons",false)
return hidden,CH.cards[1].copyBtn:IsShown(),shown,face and face:IsShown(),CH.ghosts[1].hover:GetHeight()""",ns8)
check("A single copy provider, reversible sidebar styling and contained tab underline",r == (True,True,True,False,2),r)
r = lua(L8, "local b = NS.chat.cards[1].copyBtn; b.scripts.OnClick(b); return NS.chat.boxFrame.edit:GetText(), NS.chat.boxFrame.title:GetText()", ns8)
check("the copy button puts the window's lines in the box as plain text", r == ("[Guild] Mira: hi\n[Thunderfury] for sale\nplain line", "Copy this chat"), r)
r = lua(L8, "NS.set('chat', 'copy', false); local a = NS.chat.cards[1].copyBtn.shown; NS.set('chat', 'copy', true); return a, NS.chat.cards[1].copyBtn.shown", ns8)
check("Copy button turns off and on", r == (False, True), r)
check("no errors from chat", ns8.lastError is None, ns8.lastError)
L13, ns13 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {tooltips = {enabled = false}, chat = {enabled = false}}, pos = {}}}}")
r = lua(L13, "return NS.modules.tooltips.state, NS.modules.chat.state, GameTooltip.NineSlice:GetAlpha(), ChatFrame1Background:GetAlpha(), NS.tooltips.cards.GameTooltip", ns13)
check("tooltips and chat off: the game's own look stays untouched", r == ("off", "off", 1, 1, None), r)

# ---------------------------------------------------------------- 24. 1.5: nameplates
L14, ns14 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L14, """local NP = NS.plates; local f1, f2 = NP.byUnit.nameplate1, NP.byUnit.nameplate2
return NS.modules.nameplates.state, NP.count, f1 ~= nil and f1:GetParent() == NamePlate1, NamePlate1.UnitFrame:GetAlpha(), f2 ~= nil, NamePlate2.UnitFrame:GetAlpha()""", ns14)
check("nameplates: a plate of ours on each of the game's plates on screen; the game's own look fades", r == ("on", 2, True, 0, True, 0), r)
r = lua(L14, """local f = NS.plates.byUnit.nameplate1
return f.name:GetText(), f.htext:GetText(), f.mark.shown, f.debuffs[1].shown, f.debuffs[2].shown, f.auraCount""", ns14)
check("the enemy's plate: its name, 70%, the skull marker and your one debuff", r == ("Defias Thug", "70%", True, True, False, 1), r)
r = lua(L14, "local f = NS.plates.byUnit.nameplate2; local c = f.name.color; return c[1], c[2], c[3], f.debuffs[1].shown", ns14)
check("a friendly player's plate: named in their class colour, no debuffs shown", r == (0.96, 0.55, 0.73, False), r)
r = lua(L14, """local NP = NS.plates; local out = {}
local function col() local r = {NP.colour('nameplate1')}; return string.format('%.2f %.2f %.2f', r[1], r[2], r[3]) end
out[1] = col()
__threat.nameplate1 = 3; out[2] = col()
__threat.nameplate1 = 1; out[3] = col()
__role = 'TANK'; __threat.nameplate1 = 3; out[4] = col()
__threat.nameplate1 = 2; out[5] = col()
__threat.nameplate1 = 0; __combat = true; out[6] = col(); __combat = false
NS.set('nameplates', 'threat', 'off'); __threat.nameplate1 = 3; out[7] = col()
NS.set('nameplates', 'threat', 'auto'); __role = 'DAMAGER'; __threat.nameplate1 = nil
return table.concat(out, ' | ')""", ns14)
check("threat colours: friend or foe out of a fight; damage red on you, orange close; a tank (by spec) green, orange losing it, red when it's on someone else; Off ignores threat",
      r == "0.85 0.20 0.20 | 0.90 0.20 0.20 | 1.00 0.55 0.10 | 0.25 0.80 0.35 | 1.00 0.55 0.10 | 0.90 0.20 0.20 | 0.85 0.20 0.20", r)
r = lua(L14, """local NP = NS.plates; local f = NP.byUnit.nameplate1; local out = {}
local function col() local r = {NP.colour('nameplate1')}; return string.format('%.2f %.2f %.2f', r[1], r[2], r[3]) end
__role = 'TANK'; __threat.nameplate1 = 1; out[1] = col()
__threat.nameplate1 = 0; __combat = true; __units.nameplate1target = {name = 'Bob', level = 60, hp = 1, hpMax = 1, pp = 0, ppMax = 0, player = true}
UnitGroupRolesAssigned = function(u) return u == 'nameplate1target' and 'TANK' or 'NONE' end; out[2] = col()
UnitGroupRolesAssigned = nil; out[3] = col()
__threat.nameplate1 = 3; NP.paint(f); local quiet = f.flashUntil
__threat.nameplate1 = 0; __fire('UNIT_THREAT_SITUATION_UPDATE', 'player'); local fl = f.flashUntil
NP.refreshTick(); local shown = f.alarm.shown
local gt = GetTime; GetTime = function() return 1002 end; NP.refreshTick(); local gone = f.alarm.shown; GetTime = gt
__combat = false; __units.nameplate1target = nil; __threat.nameplate1 = nil
__role = nil; C_UnitAuras.GetPlayerAuraBySpellID = function(id) return id == 25780 and {} or nil end; local r1 = NP.role()
C_UnitAuras.GetPlayerAuraBySpellID = nil; local r2 = NP.role(); __role = 'DAMAGER'
return table.concat(out, ' | '), quiet, fl, shown, gone, r1, r2""", ns14)
check("(1.40) tank threat: yellow coming back, blue on another tank, red on anyone else; losing it flashes the plate for a moment (from your own threat event); Righteous Fury means tank colours",
      r == ("1.00 0.85 0.20 | 0.35 0.60 1.00 | 0.90 0.20 0.20", False, 1001.5, True, False, "tank", "dps"), r)
r = lua(L14, """local NP = NS.plates
local saved, party, old = UnitGroupRolesAssigned, __units.party1, __units.nameplate1target
local role = "TANK"
__units.party1 = {name="Frontline", player=true, hp=10, hpMax=10}
__units.nameplate1target = __units.party1
UnitGroupRolesAssigned = function(u) return u == "party1" and role or "NONE" end
__combat = true
local f = NP.byUnit.nameplate1
__fire("UNIT_TARGET","nameplate1")
local tank = f.threat
role = "HEALER"; __fire("PLAYER_ROLES_ASSIGNED")
local heal = f.threat
role = "DAMAGER"; local dps = NP.threatState("nameplate1")
__units.nameplate1target = __units.player
local self = NP.threatState("nameplate1")
local savedThreat = UnitThreatSituation
__units.nameplate1target = nil
role = "TANK"
UnitThreatSituation = function(u) return u == "party1" and 3 or nil end
assert(NP.threatState("nameplate1") == "cotank")
UnitThreatSituation = savedThreat
__combat = false
UnitGroupRolesAssigned, __units.party1, __units.nameplate1target = saved, party, old
NP.paint(f)
return tank,heal,dps,self""", ns14)
check("roster roles distinguish a tank from healer and DPS without player threat", r == ("cotank","lost","lost","aggro"),r)
r = lua(L14, """local old = __units.target; __units.target = __units.nameplate1; __fire('PLAYER_TARGET_CHANGED')
local f1, f2 = NS.plates.byUnit.nameplate1, NS.plates.byUnit.nameplate2; local L = NS.kit.C.line; local e = f1.body.edge.rgba
local a = {f1:GetAlpha(), f2:GetAlpha(), e[1] == L[1] and e[2] == L[2]}
NS.set('nameplates', 'fade', false); local b = f2:GetAlpha(); NS.set('nameplates', 'fade', true)
__units.target = old; __fire('PLAYER_TARGET_CHANGED'); return a[1], a[2], a[3], b""", ns14)
check("your target's plate is edged in your theme's colour and the others fade (Fade the others off: they don't)", r == (1, 0.6, True, 1), r)
r = lua(L14, """__castUnit = 'nameplate1'; __cast = {'Fireball', 'Fireball', 135812, 999000, 1002000}; __fire('UNIT_SPELLCAST_START', 'nameplate1')
local cb = NS.plates.byUnit.nameplate1.cast; local a = cb.shown and cb.spell:GetText()
NS.set('nameplates', 'cast', false); local b = cb.shown; NS.set('nameplates', 'cast', true)
__cast = nil; __castUnit = 'player'; return a, b""", ns14)
check("a plate's cast bar shows what the unit casts; Cast bars off hides it", r == ("Fireball", False), r)
r = lua(L14, """local f = NS.plates.byUnit.nameplate1
local old, a, list = __units.target, __auras.target, __auras.nameplate1
__units.target = __units.nameplate1
__auras.nameplate1 = nil
__auras.target = {HARMFUL={{icon=111,sourceUnit="party1"},{icon=222,sourceUnit="player"}}}
__fire("UNIT_AURA", "target")
local count, icon = f.auraCount, f.debuffs[1].icon.file
__castUnit = "target"; __cast = {"Bolt","Bolt",123,999000,1002000}
__fire("UNIT_SPELLCAST_START","target")
local spell = f.cast.casting and f.cast.spell:GetText()
__cast = nil; __fire("UNIT_SPELLCAST_STOP","target")
local stopped = not f.cast.casting
local channel = UnitChannelInfo
UnitChannelInfo = function(u) if u == "target" then return "Drain","Drain",123,999000,1002000 end end
__fire("UNIT_SPELLCAST_CHANNEL_START","target")
local drain = f.cast.casting and f.cast.channel and f.cast.spell:GetText()
UnitChannelInfo = channel
__fire("UNIT_SPELLCAST_CHANNEL_STOP","target")
__castUnit = "player"; __units.target, __auras.target, __auras.nameplate1 = old, a, list
__fire("UNIT_AURA", "nameplate1")
return count,icon,spell,stopped,drain,not f.cast.casting""", ns14)
check("target events supply only my debuff and the matching plate cast", r == (1,222,"Bolt",True,"Drain",True), r)
r = lua(L14, """local f = NS.plates.byUnit.nameplate1
f.personalRow, f.rowUnit = nil, false
local prev, list = __auras.nameplate1, C_UnitAuras.GetUnitAuras
__combat = true
__auras.nameplate1 = nil
C_UnitAuras.GetUnitAuras = function(u, filter)
  if u == "nameplate1" and filter == "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY" then
    return {{icon=555, auraInstanceID=171, applications=2}}
  end
end
__fire("UNIT_AURA","nameplate1")
local count, icon = f.auraCount, f.debuffs[1].icon.file
C_UnitAuras.GetUnitAuras = list
__fire("UNIT_AURA","nameplate1")
assert(not f.rowUnit and (not rawget(f, "personalRow") or not f.personalRow:IsShown()))
__combat = false
__fire("PLAYER_REGEN_ENABLED")
local native = f.personalRow and f.personalRow:IsShown()
__combat = true
NS.plates.removed("nameplate1")
assert(not f.personalRow:IsShown() and not f.rowUnit)
NS.plates.added("nameplate1")
assert(not f.rowUnit and not f.personalRow:IsShown())
__combat = false
__fire("PLAYER_REGEN_ENABLED")
assert(f.rowUnit == "nameplate1" and f.personalRow:IsShown())
__combat = false
__auras.nameplate1 = prev
__fire("PLAYER_REGEN_ENABLED")
local oldStack = debugstack
debugstack = function() return "test stack" end
__fire("ADDON_ACTION_BLOCKED",NS.ADDON,"UNKNOWN()")
assert(NS.DB().lastBlocked.stack == "test stack")
debugstack = oldStack
__fire("ADDON_ACTION_BLOCKED","Example","ExampleAction")
return count,icon,native,not f.personalRow:IsShown(),NS.lastBlocked.action""", ns14)
check("combat plate list, native fallback, recovery and blocked action reporting", r == (1,555,True,True,"ExampleAction"), r)
r = lua(L14, """__units.nameplate1.hp = 250; __fire('UNIT_HEALTH', 'nameplate1'); local f = NS.plates.byUnit.nameplate1; local t = f.htext:GetText(); local v = f.health:GetValue()
NS.set('nameplates', 'size', 'S'); local small = f.htext.shown; NS.set('nameplates', 'size', 'M'); __units.nameplate1.hp = 700
return t, v, small, f.body:GetWidth()""", ns14)
check("health follows the unit; small plates leave the health text out", r == ("25%", 250, False, 140), r)
r = lua(L14, """NS.set('nameplates', 'friendly', false); local NP = NS.plates; local a = NP.byUnit.nameplate2 == nil and NamePlate2.UnitFrame:GetAlpha()
NS.set('nameplates', 'friendly', true); local b = NP.byUnit.nameplate2 ~= nil and NamePlate2.UnitFrame:GetAlpha()
__fire('NAME_PLATE_UNIT_REMOVED', 'nameplate1'); local c = NP.byUnit.nameplate1 == nil; __fire('NAME_PLATE_UNIT_ADDED', 'nameplate1')
return a, b, c, NP.byUnit.nameplate1 ~= nil, NP.count""", ns14)
check("Friendly plates off gives friendly plates back to the game; a plate leaving and coming back is reused", r == (1, 0, True, True, 2), r)
r = lua(L14, "__units.nameplate1.hp = __secret(1); __fire('UNIT_HEALTH', 'nameplate1'); __units.nameplate1.hp = 700; return NS.lastError", ns14)
check("a hidden health value goes to the bar without errors", r is None, r)
r = lua(L14, "NS.ui.open('nameplates'); return NS.ui.pages.nameplates.failed, NS.selfCheck.run().counts.fail", ns14)
check("the Nameplates page builds and the self-check passes", r == (None, 0), r)
check("no errors from nameplates", ns14.lastError is None, ns14.lastError)
L15, ns15 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {nameplates = {enabled = false}}, pos = {}}}}")
r = lua(L15, "return NS.modules.nameplates.state, NamePlate1.UnitFrame:GetAlpha(), NS.plates.count", ns15)
check("nameplates off: the game's plates stay as they are, nothing is built", r == ("off", 1, 0), r)
L16, ns16 = boot(before="__addons = {'BeautifulUI', 'EllesmereUI', 'EllesmereUINameplates'}")
r = lua(L16, "return NS.modules.nameplates.state, NamePlate1.UnitFrame:GetAlpha()", ns16)
check("beside another UI addon's nameplates: ours stay off", r == ("beside", 1), r)

# ---------------------------------------------------------------- 25. 1.6: game windows
L17, ns17 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L17, """local S = NS.skins; local d = S.done.CharacterFrame
return NS.modules.skins.state, CharacterFrame.NineSlice:GetAlpha(), CharacterFrame.Bg:GetAlpha(), CharacterFrame.Inset.NineSlice:GetAlpha(), CharacterFrame.Inset.Bg:GetAlpha(),
  CharacterFrame.title:GetAlpha(), d.card:GetParent() == CharacterFrame, d.faded""", ns17)
check("game windows: the character window's frame art and its inset fade, its own artwork stays, a card behind it", r == ("on", 0, 0, 0, 0, 1, True, 4), r)
r = lua(L17, "return __merchantArt[1]:GetAlpha(), __merchantArt[2]:GetAlpha(), __merchantArt[3]:GetAlpha(), GameMenuFrame.Border:GetAlpha(), GameMenuFrame.Header:GetAlpha(), MailFrame.NineSlice:GetAlpha(), SpellBookFrame.NineSlice:GetAlpha()", ns17)
check("older-style art (background and border textures) fades on the merchant; the game menu, mail and spellbook too", r == (0, 0, 1, 0, 0, 0, 0), r)
r = lua(L17, """NS.set('skins', 'character', false); local d = NS.skins.done.CharacterFrame; local a = {CharacterFrame.NineSlice:GetAlpha(), CharacterFrame.Inset.Bg:GetAlpha(), d.card.shown}
NS.set('skins', 'character', true); return a[1], a[2], a[3], CharacterFrame.NineSlice:GetAlpha(), CharacterFrame.Inset.Bg:GetAlpha(), d.card.shown""", ns17)
check("a window turned off gets its art back at once; on again, faded again with the same card", r == (1, 1, False, 0, 0, True), r)
r = lua(L17, """PlayerTalentFrame = CreateFrame('Frame', 'PlayerTalentFrame', UIParent); PlayerTalentFrame.NineSlice = CreateFrame('Frame', nil, PlayerTalentFrame)
__fire('ADDON_LOADED', 'Blizzard_TalentUI'); return PlayerTalentFrame.NineSlice:GetAlpha(), NS.skins.done.PlayerTalentFrame ~= nil""", ns17)
check("the talent window, loaded later by the game, is dressed when it loads", r == (0, True), r)
r = lua(L17, "NS.ui.open('skins'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'skins' then return NS.ui.pages.skins.failed, c.status end end", ns17)
check("the Game windows page builds and its self-check passes", r == (None, "pass"), r)
check("no errors from game windows", ns17.lastError is None, ns17.lastError)
L18, ns18 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {skins = {enabled = false}}, pos = {}}}}")
r = lua(L18, "return NS.modules.skins.state, CharacterFrame.NineSlice:GetAlpha(), next(NS.skins.done)", ns18)
check("game windows off: every window stays the game's", r == ("off", 1, None), r)
L19, ns19 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {skins = {merchant = false}}, pos = {}}}}")
r = lua(L19, "return __merchantArt[1]:GetAlpha(), NS.skins.done.MerchantFrame, CharacterFrame.NineSlice:GetAlpha()", ns19)
check("one window off from the start: that one is left alone, the others restyled", r == (1, None, 0), r)
r = lua(L17, """local c = NS.skins.done.CharacterFrame.card; local b = c.backArt; local SK = NS.skin
c:SetSize(380, 420); SK.drawBacks()
local on = {b ~= nil, b.art:IsShown(), b.shade:IsShown()}
NS.set('look', 'artAll', false); local off = {b.art:IsShown(), b.shade:IsShown()}
NS.set('look', 'artAll', true); NS.set('look', 'artLevel', 0); local lv0 = b.art:IsShown()
NS.set('look', 'artLevel', 3); local _, _, _, a = b.shade:GetVertexColor()
return on[1], on[2], on[3], off[1], off[2], lv0, b.art:IsShown(), #SK.backs >= 1""", ns17)
check("(1.41) the theme's picture behind a game window: off with Other windows off or Game art Off, back at Strong", r == (True, True, True, False, False, False, True, True), r)

# ---------------------------------------------------------------- 26. 1.7 and 1.12: bags
L20, ns20 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L20, """local B = NS.bags; return NS.modules.bags.state, B.mode, ContainerFrameCombinedBags:GetParent() == NS.hidden, BankFrame:GetParent() == NS.hidden,
  __cvars.combinedBags, B.win.bags:IsShown()""", ns20)
check("bags: our own window takes over; the game's bag window and bank wait under a hidden frame, its one-bag setting untouched", r == ("on", "window", True, True, "0", False), r)
r = lua(L20, """OpenAllBags(); local B = NS.bags; local b = B.btns[0][1]
return B.win.bags:IsShown(), rawget(b, '_template'), b:GetParent():GetID(), b:GetID(), b:GetBagID(), b:GetParent() ~= B.win.bags""", ns20)
check("opening the bags (the game's own call) shows our window; each slot is the game's item button, on a frame whose ID is its bag",
      r == (True, "ContainerFrameItemButtonTemplate", 0, 1, 0, True), r)
r = lua(L20, """local B = NS.bags; local b = B.btns[0][1]
local old = b.item
b.item = {class=0, sub=5}
function b:GetLeft() return 25 end
function b:GetBottom() return 30 end
b:GetScript("OnEnter")(b)
local u = B.useButton
local shown = u:IsShown()
b:GetScript("OnLeave")(b)
B.atMerchant = true
B.useHover(b)
B.atMerchant = false
assert(not u:IsShown())
__combat = true
B.useHover(b)
__combat = false
assert(not u:IsShown())
local previous = IsModifierKeyDown
IsModifierKeyDown = function() return true end
B.useHover(b)
IsModifierKeyDown = previous
assert(not u:IsShown())
B.useHover(b)
assert(u:IsShown())
b:GetScript("OnHide")(b)
b.item = old
return shown, u._template, u:GetAttribute("type2"), u:GetAttribute("item2"), u:IsShown(), u:GetParent() == UIParent""", ns20)
check("bags: plain right click uses the exact drink slot securely and steps aside for vendors",
      r == (True, "SecureActionButtonTemplate", "item", "0 1", False, True), r)
r = lua(L20, """local w = NS.bags.win.bags; local o = {}; for _, h in ipairs(w.heads) do if h:IsShown() then o[#o+1] = h.t:GetText() end end; return table.concat(o, ' | ')""", ns20)
check("sections: gear, consumables, quest items, junk, then the free slots", r == "-  GEAR  (2) | -  CONSUMABLES  (1) | -  QUEST ITEMS  (1) | -  JUNK  (1) | FREE SLOTS  (11)", r)
r = lua(L20, """local B = NS.bags; local chest, fang, robe = B.btns[0][1], B.btns[0][2], B.btns[0][6]
return chest.bui.edge.rgba[1], chest.bui.ilvl:GetText(), chest.bui.up:IsShown(), robe.bui.ilvl:GetText(), robe.bui.up:IsShown(),
  __desat[fang], fang.bui.icon:GetAlpha(), __desat[chest], chest.bui.icon:GetTexture()""", ns20)
check("slots: the epic chest edged purple with item level 70 and an upgrade arrow (it beats the 60 you wear); the cloth robe has no arrow; junk greyed through the game's call",
      r == (0.64, "70", True, "80", False, True, 0.5, False, 132000), r)
r = lua(L20, """local B = NS.bags; local qb = B.btns[0][5]; local e1 = qb.bui.edge.rgba[1] == 1 and qb.bui.edge.rgba[2] == 0.82; local s1 = qb.bui.bang:IsShown()
local old = C_Container.GetContainerItemQuestInfo; C_Container.GetContainerItemQuestInfo = function(b, s) if b == 0 and s == 5 then return {isQuestItem = false, questID = 99, isActive = false} end return old(b, s) end
B.draw(B.win.bags); local s2 = qb.bui.bang:IsShown(); C_Container.GetContainerItemQuestInfo = old; B.draw(B.win.bags)
return e1, s1, s2, qb.bui.bang:IsShown(), B.btns[0][1].bui.edge.rgba[1] == 1""", ns20)
check("quest items: a yellow edge like the game's; the game's '!' only on an item that starts a quest you haven't taken", r == (True, False, True, False, False), r)
r = lua(L20, """local B = NS.bags
C_EquipmentSet = {GetEquipmentSetIDs = function() return {7, 9} end,
  GetEquipmentSetInfo = function(id) return id == 7 and "Tank" or "Heal" end,
  GetItemIDs = function(id) if id == 7 then return {[5] = 1001, [16] = 1005, [1] = -1} end return {[5] = 1001} end}
local n = B.readSets(); B.draw(B.win.bags)
local chest, robe, fang = B.btns[0][1].bui, B.btns[0][6].bui, B.btns[0][2].bui
local c1, a, b, rn, fn = chest.setCount, chest.sets[1].rgba[1], chest.sets[2].rgba[1], robe.setCount, fang.setCount
local lines = {}; local tt = {AddLine = function(_, t) lines[#lines+1] = t end}
B.setTip(tt, 1001)
NS.set('bags', 'sets', false); B.draw(B.win.bags); local off = chest.sets[1]:IsShown(); NS.set('bags', 'sets', true)
C_EquipmentSet = nil; B.readSets(); B.draw(B.win.bags)
return n, c1, a, b, rn, fn, lines[1]:find("Tank") ~= nil and lines[1]:find("Heal") ~= nil, off, chest.setCount""", ns20)
check("(1.59.0) equipment sets: each set its own colour strip on its pieces (the chest in two sets, the robe in one), the names in the tooltip; off hides them; no sets API, no strips",
      r == (2, 2, 0.25, 1, 1, 0, True, False, 0), r)
r = lua(L20, """local B = NS.bags; local chest = B.btns[0][1]; chest.leonsMark = chest:CreateTexture(); chest.leonsMark:Show(); B.draw(B.win.bags)
local a = chest.bui.up:IsShown(); chest.leonsMark:Hide(); B.draw(B.win.bags); return a, chest.bui.up:IsShown()""", ns20)
check("where Leon's Academy has put its mark, our arrow stands aside", r == (False, True), r)
r = lua(L20, """local w = NS.bags.win.bags; w.search.box:SetText('potion'); w.search.box:GetScript('OnTextChanged')(w.search.box)
local B = NS.bags; local a, b = B.btns[0][4]:GetAlpha(), B.btns[0][1]:GetAlpha(); w.search.box:SetText(''); w.search.box:GetScript('OnTextChanged')(w.search.box)
return a, b, B.btns[0][1]:GetAlpha()""", ns20)
check("search: what doesn't match fades, and comes back when the box is empty", r == (1, 0.2, 1), r)
r = lua(L20, """local w = NS.bags.win.bags; local B = NS.bags; w.heads[1].scripts.OnClick(w.heads[1]); local hidden = not B.btns[0][1]:IsShown()
local f = NS.DB().bagFold.gear; local t = w.heads[1].t:GetText(); w.heads[1].scripts.OnClick(w.heads[1]); return hidden, f, t, B.btns[0][1]:IsShown()""", ns20)
check("a section folds when you click its title (remembered), and opens again", r == (True, True, "+  GEAR  (2)", True), r)
r = lua(L20, """local B = NS.bags; NS.set('bags', 'view', 'grid'); local w = B.win.bags; local n = 0; for b in pairs(w.used) do n = n + 1 end
local heads = {}; for _, h in ipairs(w.heads) do if h:IsShown() then heads[#heads+1] = h.t:GetText() end end; NS.set('bags', 'view', 'sections'); return n, table.concat(heads, ' | ')""", ns20)
check("one big grid: every slot, no sections; each bag titled with its used and total slots", r == (16, "BACKPACK  5/16"), r)
r = lua(L20, """C_CurrencyInfo = C_CurrencyInfo or {}; C_CurrencyInfo.GetBackpackCurrencyInfo = function(i) if i == 1 then return {quantity = 25, iconFileID = 123} end end
local B = NS.bags; B.draw(B.win.bags); local t = B.win.bags.cur:GetText(); C_CurrencyInfo.GetBackpackCurrencyInfo = nil; return t""", ns20)
check("the footer shows the currencies you track on your backpack", r == "|T123:12:12:0:0|t 25", r)
r = lua(L20, """__bagItems[0][3] = {hyperlink = __links[1006], itemID = 1006, iconFileID = 137000, stackCount = 1, quality = 2}; __fire('BAG_UPDATE_DELAYED'); __runTimers()
local w = NS.bags.win.bags; local first = w.heads[1].t:GetText(); w:Hide(); w.scripts.OnHide(w); local closed = ContainerFrameCombinedBags:IsShown()
OpenAllBags(); local again = w.heads[1].t:GetText(); return first, closed, w:IsShown(), again""", ns20)
check("a new item has its own section at the top until you close your bags (closing ours closes the game's too)", r == ("-  NEW ITEMS  (1)", False, True, "-  GEAR  (3)"), r)
r = lua(L20, """local w = NS.bags.win.bags; return w.free:GetText(), w.junk:GetText(), w.gold:GetText() ~= '', w.sell:IsShown()""", ns20)
check("header and footer: 5 of 16 free, the junk's worth (3 fangs, 1s 50c), gold; no Sell junk away from a merchant",
      r == ("5 of 16 free", "Junk: 1|cffc7c7cfs|r 50|cffeda55fc|r", True, False), r)
r = lua(L20, """__fire('MERCHANT_SHOW'); __runTimers(); local w = NS.bags.win.bags; local shown = w.sell:IsShown(); w.sell.scripts.OnClick(w.sell)
return shown, table.concat(__used, ','), __msgs[#__msgs]:find('Sold 1 junk items', 1, true) ~= nil""", ns20)
check("at a merchant, Sell junk sells the grey items", r == (True, "0:2", True), r)
r = lua(L20, """local s = NS.bags.win.bags.sort; s.scripts.OnClick(s); local a = __sorted; __combat = true; s.scripts.OnClick(s); __combat = false; return a, __sorted""", ns20)
check("Sort tidies the bags, but not in a fight", r == (1, 1), r)
r = lua(L20, """local B = NS.bags; local b = B.btns[0][4]; b.Cooldown = CreateFrame('Cooldown', nil, b); b.bui.cd = b.Cooldown; __cds = {}
function CooldownFrame_Set(cd, s, d, e) __cds[cd] = {s, d} end; C_Container.GetContainerItemCooldown = function(bag, slot) if slot == 4 then return 100, 120, 1 end return 0, 0, 1 end
__fire('BAG_UPDATE_COOLDOWN'); local c = __cds[b.Cooldown]; CooldownFrame_Set = nil; C_Container.GetContainerItemCooldown = nil; return c[1], c[2]""", ns20)
check("a potion's cooldown shows on its slot", r == (100, 120), r)
r = lua(L20, """local w = NS.bags.win.bags; local bb = w.bagBtns[2]; bb.scripts.OnEnter(bb); local a, b = NS.bags.btns[0][1]:GetAlpha(), w.bagBtns[2]:IsShown()
bb.scripts.OnLeave(bb); return a, b, NS.bags.btns[0][1]:GetAlpha(), #w.bagBtns""", ns20)
check("the bag bar: the backpack and four bag slots; hovering one lights its slots only (the backpack's fade)", r == (0.2, True, 1, 5), r)
r = lua(L20, """__fire('BANKFRAME_OPENED'); local B = NS.bags; local w = B.win.bank; local ring = B.btns[-1][1]; local s = w.sort; s.scripts.OnClick(s)
local e = NS.DB().inv['Leon - Forever']; return w:IsShown(), w.live, rawget(ring, '_template'), ring.bui.edge.rgba[2], __bankSorted, e.bank[-1][1][1] == __links[1006], w.points[1][2] == B.win.bags""", ns20)
check("the bank opens in a window of the same kind beside the bags, live, with Sort; what's in it is remembered",
      r == (True, True, "BankItemButtonGenericTemplate", 1, 1, True, True), r)
r = lua(L20, """__fire('BANKFRAME_CLOSED'); local B = NS.bags; local w = B.win.bank; local gone = not w:IsShown(); B.win.bags.bank.scripts.OnClick(B.win.bags.bank)
return gone, w:IsShown(), w.live, w.pics[1]:IsShown(), w.pics[1].bui.ilvl:GetText(), w.free:GetText(), w.sort:IsEnabled()""", ns20)
check("away from the bank, the Bank button shows it as you left it (pictures of the items, not sortable)", r == (True, True, False, True, "58", "Seen just now", False), r)
r = lua(L20, """local B = NS.bags; local w = B.win.bags; B.draw(w); local rows = {}; for _, r in ipairs(w.sideRows) do rows[r.key] = r end
local all, gear = rows.all.n:GetText(), rows.gear.n:GetText(); rows.gear.scripts.OnClick(rows.gear)
local heads = {}; for _, h in ipairs(w.heads) do if h:IsShown() then heads[#heads+1] = h.t:GetText() end end
local n = 0; for b in pairs(w.used) do n = n + 1 end; local on = rows.gear.edge:IsShown()
rows.grid.scripts.OnClick(rows.grid); local grid = NS.get('bags', 'view'); rows.sections.scripts.OnClick(rows.sections)
rows.all.scripts.OnClick(rows.all); local back = 0; for b in pairs(w.used) do back = back + 1 end
return all, gear, table.concat(heads, ' | '), n, on, grid, w.content.points[1][4] == B.PAD + B.SIDE, back > n""", ns20)
check("the sidebar: counts per section, Gear alone shows only gear (no free slots), the view switch lives there, All items brings everything back",
      r == ("6", "3", "-  GEAR  (3)", 3, True, "grid", True, True), r)
r = lua(L20, """local B = NS.bags; local w = B.win.bags; __bagSlots[-2] = 4; __bagItems[-2] = {[1] = __bagItems[0][1]}
B.draw(w); local heads = {}; for _, h in ipairs(w.heads) do if h:IsShown() then heads[#heads+1] = h.t:GetText() end end
local rows = {}; for _, r in ipairs(w.sideRows) do rows[r.key] = r end; local n = rows.key.n:GetText(); local free = w.free:GetText()
local list = table.concat(B.withKeys(), ','); __bagSlots[-2] = nil; __bagItems[-2] = nil; B.draw(w)
return table.concat(heads, " | "):match("KEYRING  %(%d+%)"), n, free, list""", ns20)
check("the keyring (bag -2) is its own section and sidebar row, after your bags; its empty slots aren't free bag slots",
      r == ("KEYRING  (1)", "1", "5 of 16 free", "0,1,2,3,4,-2"), r)
r = lua(L20, """local B = NS.bags; local w = B.win.bags; B.setLocked(false); w.scripts.OnDragStart(w); local moving = B.dragging; w.scripts.OnDragStop(w)
local saved = NS.profile().pos.bags ~= nil; NS.profile().pos.bags = nil; w.lock.scripts.OnClick(w.lock); local locked = B.locked()
w.scripts.OnDragStart(w); local blocked = not B.dragging; w.lock.scripts.OnClick(w.lock)
__combat = true; w.scripts.OnDragStart(w); local fight = not B.dragging; __combat = false
return moving, saved, locked, blocked, B.locked(), fight""", ns20)
check("the bag window drags to a new place (saved) while unlocked; the padlock stops it; never in a fight", r == (True, True, True, True, False, True), r)
r = lua(L20, """local B = NS.bags; local w = B.win.bags; B.draw(w); local bigW = w:GetWidth(); local b = B.btns[0][1]
w.smallBtn.scripts.OnClick(w.smallBtn); local sw, side, size, label = w:GetWidth(), w.side:IsShown(), b:GetWidth(), w.smallBtn.t:GetText()
w.smallBtn.scripts.OnClick(w.smallBtn); return sw < bigW, side, size, label, w.side:IsShown(), b:GetWidth(), NS.DB().bagSmall""", ns20)
check("Compact shrinks the window: smaller slots, no sidebar, the tooltip says Full; Full brings it all back",
      r == (True, False, 26, "Full", True, 37, None), r)
r = lua(L20, """local B = NS.bags; local w = B.win.bags; OpenAllBags(); B.draw(w); local label = w.smallBtn.t:GetText(); local w12 = w:GetWidth()
w.GetLeft = function() return 100 end; __combat = true; w.grip.scripts.OnMouseDown(w.grip); local fight = B.sizing == nil; __combat = false
w.grip.scripts.OnMouseDown(w.grip); B.sizeTo(100 + 2 * B.PAD + B.SIDE + 16 * (B.SLOT + B.GAP)); local c16, w16 = NS.get('bags', 'columns'), w:GetWidth()
B.sizeTo(100); local cmin = NS.get('bags', 'columns'); w.grip.scripts.OnMouseUp(w.grip)
B.setSmall(true); w.grip.scripts.OnMouseDown(w.grip); B.sizeTo(100 + 2 * B.PAD + 10 * (B.SMALL_SLOT + B.SMALL_GAP)); w.grip.scripts.OnMouseUp(w.grip)
local compact, full = NS.DB().bagCompactCols, NS.get('bags', 'columns'); B.setSmall(false); NS.set('bags', 'columns', 12); NS.DB().bagCompactCols = nil; B.draw(w)
return label, fight, c16, w16 > w12, cmin, compact, full, B.sizing""", ns20)
check("resize: the grip sets slots across (16 wider, down to 6), never in a fight; the compact view keeps its own count; the tooltip says Compact",
      r == ("Compact", True, 16, True, 6, 10, 6, None), r)
r = lua(L20, """local B, w = NS.bags, NS.bags.win.bags
__bagSlots[-2] = 4; __bagItems[-2] = {[1] = __bagItems[0][1]}
B.filter.bags = "gear"
B.setSmall(true)
B.setCols(6)
local ok = not w.search:IsShown() and not w.freeTile and not w.reagTile and w.pick == "all"
assert(w.smallBtn.mark == "expand" and w.sort.mark == "sort")
local lock = w.lock
local old = B.locked()
B.setLocked(false)
local shackle = lock.strokes[11]
local x = shackle.toPoint[3]
B.setLocked(true)
assert(lock.strokes[11] == shackle and x ~= shackle.toPoint[3])
B.setLocked(old)
local labels = w.free:GetText()
local width = w:GetWidth()
for _, button in ipairs({w.smallBtn,w.sort,w.bank}) do
  ok = ok and not button.t:IsShown() and ((button == w.bank and button.icon:GetTexture() ~= nil) or (button ~= w.bank and #button.strokes >= 3)) and button.tip ~= nil and button.points[1][1] == "TOPRIGHT"
end
for _, mode in ipairs({"grid","sections"}) do
  NS.set("bags","view",mode); B.draw(w)
  for _, slot in ipairs(w.shown) do
    if not slot.e.it or slot.e.bag == -2 then ok = false end
  end
end
B.filter.bags = nil; __bagSlots[-2] = nil; __bagItems[-2] = nil
B.setSmall(false); NS.DB().bagCompactCols = nil
return ok, labels, width, w.search:IsShown(), w.freeTile ~= false""", ns20)
check("Compact hides keys and empty slots in both layouts, uses icon tools, and restores Full", r == (True,"5/16",242,True,True),r)
r = lua(L20, """local B = NS.bags; local rb = B.reagentBag(); NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4, 5; __bagSlots[5] = 14
local nf = C_Container.GetContainerNumFreeSlots; C_Container.GetContainerNumFreeSlots = function(bag) if bag == 5 then return 14 end return nf(bag) end
B.draw(B.win.bags); B.header(B.win.bags); local t = B.win.bags.free:GetText(); local o = {}
for _, h in ipairs(B.win.bags.heads) do if h:IsShown() then o[#o+1] = h.t:GetText() end end
local list = table.concat(B.bankList(), ',')
C_Container.GetContainerNumFreeSlots = nf; __bagSlots[5] = nil; NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS = nil, nil; B.draw(B.win.bags)
return rb, t, o[#o - 1], o[#o], list""", ns20)
check("the reagent bag (bag 5) counts apart: free slots leave it out like the game's backpack button, it has its own free tile, and the bank never takes it",
      r == (None, "5 of 16 free, reagents 14", "FREE SLOTS  (10)", "FREE IN THE REAGENT BAG  (14)", "-1,6,7,8,9,10,11"), r)
r = lua(L20, """local B = NS.bags; NUM_BANKBAGSLOTS = 3; C_Container.ContainerIDToInventoryID = function(b) return 100 + b end
BankButtonIDToInvSlotID = function(i, isBag) return 107 + i end
local a = table.concat(B.bankList(), ','); local how = B.bankHow; BankButtonIDToInvSlotID = nil; NUM_BANKBAGSLOTS = nil
return a, how""", ns20)
check("the bank's bags are the ones the game puts in the bank's bag slots (here 8 to 10), not a guess after your bags", r == ("-1,8,9,10", "the bank's bag slots"), r)
r = lua(L20, """local B = NS.bags; local b = CreateFrame('Button'); b.BattlepayItemTexture = b:CreateTexture(); b.NewItemTexture = b:CreateTexture()
b.BattlepayItemTexture:Show(); B.quiet(b); b.NewItemTexture:Show(); local d = B.decorate(b)
B.fill(b, {quality = 3, new = true, count = 1}, false); local g = d.glow:IsShown(); B.fill(b, {quality = 3, count = 1}, false)
return b.BattlepayItemTexture:IsShown(), b.NewItemTexture:IsShown(), g, d.glow:IsShown(), d.glow.rgba[4]""", ns20)
check("the game's bright item glows stay hidden; a new item gets a faint gold glow instead", r == (False, False, True, False, 0.12), r)
r = lua(L20, """BeautifulUIDB.inv['Mira - Forever'] = {name = 'Mira', realm = 'Forever', class = 'PALADIN', money = 50000, t = 1797000000 - 3 * 86400,
  bags = {[0] = {size = 4, [1] = {__links[1006], 2}, [3] = {__links[1003], 4}}}}
local B = NS.bags; local w = B.win.bags; local opts = {}; B.draw(w); for _, o in ipairs(w.who.opts) do opts[#opts+1] = o[2] end
w.who.scripts.OnClick(w.who); NS.kit.plainMenu.rows[2].scripts.OnClick(NS.kit.plainMenu.rows[2])
local n = 0; for b in pairs(w.used) do n = n + 1 end
return table.concat(opts, ','), rawget(w, 'char'), w.live, n, w.free:GetText(), w.forget:IsShown(), w.gold:GetText(), B.btns[0][1]:IsShown()""", ns20)
check("the menu shows another character's bags as last seen (pictures), their gold, and Forget",
      r == ("Leon,Mira", "Mira - Forever", False, 3, "Seen 3 days ago", True, "5|cffffd35ag|r", False), r)
r = lua(L20, """GameTooltip.lines = nil; NS.bags.onTip(GameTooltip, {id = 1006}); return table.concat(GameTooltip.lines, ' / ')""", ns20)
check("tooltips count an item on every character, bags and bank", r == "  / Leon || 2 (bags 1, bank 1) / Mira || 2 (bags 2) / Total || 4", r)
r = lua(L20, """local w = NS.bags.win.bags; w.forget.scripts.OnClick(w.forget); return BeautifulUIDB.inv['Mira - Forever'], rawget(w, 'char'), w.live""", ns20)
check("Forget drops a character, and the window goes back to yours", r == (None, None, True), r)
r = lua(L20, "NS.ui.open('bags'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'bags' then return NS.ui.pages.bags.failed, c.status, c.msg end end", ns20)
check("the Bags page builds and its self-check passes", r[:2] == (None, "pass"), r)
check("no errors from bags", ns20.lastError is None, ns20.lastError)
L20b, ns20b = boot(saved="{schema = 2, setupDone = true}", before="__noItemButtons = true")
r = lua(L20b, """ContainerFrameCombinedBags:Show(); local B = NS.bags; local s1, s2 = B.slots[__bagButtons[1]], B.slots[__bagButtons[2]]
return B.mode, __cvars.combinedBags, ContainerFrameCombinedBags:GetParent() == NS.hidden, s1.edge.rgba[1], __bagButtons[2].icon:GetAlpha(), B.foot.free:GetText()""", ns20b)
check("a client without the game's item buttons keeps the 1.7 way: the game's one-bag window restyled", r == ("restyle", "1", False, 0.64, 0.45, "5 of 16 free"), r)
r = lua(L20b, "local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'bags' then return c.status end end", ns20b)
check("and the self-check says so (a warning)", r == "warn", r)
check("no errors from the 1.7 way", ns20b.lastError is None, ns20b.lastError)
L21, ns21 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {bags = {enabled = false}}, pos = {}}}}")
r = lua(L21, "ContainerFrameCombinedBags:Show(); return NS.modules.bags.state, __cvars.combinedBags, ContainerFrameCombinedBags.NineSlice:GetAlpha(), next(NS.bags.slots)", ns21)
check("bags off: the game's bags and its one-bag setting are left alone", r == ("off", "0", 1, None), r)

# ---------------------------------------------------------------- 27. 1.8: quest tracker
L22, ns22 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L22, """local Q = NS.quests; local p = ObjectiveTrackerFrame.points[1]
return NS.modules.questtracker.state, ObjectiveTrackerFrame.NineSlice:GetAlpha(), ObjectiveTrackerFrame.Header.Background:GetAlpha(), Q.card:GetParent() == ObjectiveTrackerFrame,
  p[1], p[2] == Q.spot, NS.mover.byId.quests ~= nil, Q.spot.points[1][1], #ObjectiveTrackerFrame.points""", ns22)
check("quest tracker: its art fades, a card behind it, at its own spot (moved in move-frames mode)", r == ("on", 0, 0, True, "TOPRIGHT", True, True, "TOPRIGHT", 1), r)
r = lua(L22, "__gameLayout(); local p = ObjectiveTrackerFrame.points[1]; return p[2] == NS.quests.spot, #ObjectiveTrackerFrame.points", ns22)
check("when the game places the tracker again, it goes back to its spot", r == (True, 1), r)
r = lua(L22, """__combat = true; __gameLayout(); local inFight = ObjectiveTrackerFrame.points[1][2] == UIParent; __combat = false; NS.LK.flush()
return inFight, ObjectiveTrackerFrame.points[1][2] == NS.quests.spot""", ns22)
check("in a fight it waits: the game's place until the fight ends, then its spot", r == (True, True), r)
r = lua(L22, """NS.slash('tracker'); local hidden=ObjectiveTrackerFrame:GetParent()==NS.hidden
NS.slash('tracker'); return hidden,ObjectiveTrackerFrame:GetParent()~=NS.hidden""",ns22)
check("Tracker command hides and restores the game tracker",r==(True,True),r)
r = lua(L22, """__fire('PLAYER_REGEN_DISABLED'); local a = ObjectiveTrackerFrame:GetAlpha(); NS.set('questtracker', 'combat', 'hide'); local b = ObjectiveTrackerFrame:GetAlpha()
NS.set('questtracker', 'combat', 'show'); local c = ObjectiveTrackerFrame:GetAlpha(); NS.set('questtracker', 'combat', 'fade'); __fire('PLAYER_REGEN_ENABLED'); return a, b, c, ObjectiveTrackerFrame:GetAlpha()""", ns22)
check("In a fight: Fade (the default) makes it faint, Hide hides it, Show leaves it; back after the fight", r == (0.3, 0, 1, 1), r)
r = lua(L22, """NS.set('questtracker', 'card', false); local a = NS.quests.card.shown; NS.set('questtracker', 'card', true)
NS.set('questtracker', 'place', 'game'); __gameLayout(); local b = ObjectiveTrackerFrame.points[1][2] == UIParent; NS.set('questtracker', 'place', 'spot')
return a, b, ObjectiveTrackerFrame.points[1][2] == NS.quests.spot""", ns22)
check("Card behind it turns off; The game's place leaves it to the game; back to its spot at once", r == (False, True, True), r)
r = lua(L22, "NS.ui.open('skins'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'questtracker' then return NS.ui.pages.skins.failed, c.status end end", ns22)
check("the Windows and quests page builds and the quest tracker's self-check passes", r == (None, "pass"), r)
check("no errors from the quest tracker", ns22.lastError is None, ns22.lastError)
L23, ns23 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {questtracker = {enabled = false}}, pos = {}}}}")
r = lua(L23, "return NS.modules.questtracker.state, ObjectiveTrackerFrame.NineSlice:GetAlpha(), ObjectiveTrackerFrame.points[1][2] == UIParent", ns23)
check("quest tracker off: the game's tracker is left alone", r == ("off", 1, True), r)
L24, ns24 = boot(before="ObjectiveTrackerFrame = nil")
r = lua(L24, "return NS.modules.questtracker.state, NS.lastError ~= nil", ns24)
check("no tracker on this client: the part says it couldn't start, nothing else breaks", r == ("failed", True), r)

# ---------------------------------------------------------------- 28. 1.9: buff reminders
L25, ns25 = boot(saved="{schema = 2, setupDone = true}", before="__auras.player = {HELPFUL = {}, HARMFUL = {}}")
def shown(Lr, nsr):
    return lua(Lr, "local o = {}; for _, m in ipairs(NS.reminders.shown) do o[#o+1] = m[1] end; return table.concat(o, ', ')", nsr)
r = lua(L25, "local R = NS.reminders; return NS.modules.reminders.state, NS.mover.byId.reminders ~= nil, R.icons[1].shown, R.icons[1].label:GetText(), R.icons[1].tex.file, R.icons[3] == nil", ns25)
check("buff reminders: a paladin with no aura or blessing on sees both, with the spell's picture and a label", r == ("on", True, True, "An aura", 135893, True), r)
check("the row lists exactly what's missing", shown(L25, ns25) == "An aura, A blessing", shown(L25, ns25))
lua(L25, "GetNumShapeshiftForms = function() return 1 end; GetShapeshiftFormInfo = function() return 135893, true end; NS.reminders.update()", ns25)
check("an aura shown only as an active stance (its buff name not matched) clears the aura reminder", shown(L25, ns25) == "A blessing", shown(L25, ns25))
lua(L25, "GetShapeshiftFormInfo = function() return 135893, false end; table.insert(__auras.player.HELPFUL, {name = 'Some other name', spellId = 10293}); NS.reminders.update()", ns25)
check("an aura matched by its spell id (any rank) clears the aura reminder", shown(L25, ns25) == "A blessing", shown(L25, ns25))
lua(L25, "table.remove(__auras.player.HELPFUL); GetNumShapeshiftForms = nil; GetShapeshiftFormInfo = nil; NS.reminders.update()", ns25)
check("no aura, no stance: the aura reminder comes back", shown(L25, ns25) == "An aura, A blessing", shown(L25, ns25))
lua(L25, "table.insert(__auras.player.HELPFUL, {name = 'Devotion Aura', icon = 135893}); __fire('UNIT_AURA', 'player')", ns25)
check("an aura on: only the blessing is left", shown(L25, ns25) == "A blessing", shown(L25, ns25))
lua(L25, "__fire('PLAYER_REGEN_DISABLED')", ns25)
a = shown(L25, ns25)
lua(L25, "__fire('PLAYER_REGEN_ENABLED')", ns25)
check("the row hides in a fight and comes back after", (a, shown(L25, ns25)) == ("", "A blessing"), (a, shown(L25, ns25)))
r = lua(L25, """table.insert(__auras.player.HELPFUL, {name = __secret(1)}); __fire('UNIT_AURA', 'player'); local a = NS.lastError
NS.set('reminders', 'class', false); local b = #NS.reminders.shown; NS.set('reminders', 'class', true); return a, b""", ns25)
check("a buff whose name the game hides raises no error; Your class's buffs off empties the row", r == (None, 0), r)
lua(L25, "NS.set('reminders', 'food', true); __instance = 'party'; __fire('PLAYER_ENTERING_WORLD')", ns25)
a = shown(L25, ns25)
lua(L25, "NS.set('reminders', 'when', 'instance'); __instance = nil; __fire('PLAYER_ENTERING_WORLD')", ns25)
b = shown(L25, ns25)
lua(L25, "NS.set('reminders', 'when', 'always'); NS.set('reminders', 'food', false)", ns25)
check("Well Fed in a dungeon; When: Dungeons and raids shows nothing outside one", (a, b) == ("A blessing, Well Fed", ""), (a, b))
r = lua(L25, "NS.set('reminders', 'size', 'L'); local w = NS.reminders.icons[1]:GetWidth(); NS.set('reminders', 'size', 'M'); return w", ns25)
check("Size makes the icons larger", r == 46, r)
r = lua(L25, "NS.ui.open('reminders'); local run = NS.selfCheck.run(); local st = {}; for _, c in ipairs(run.checks) do st[c.id] = c.status end; return NS.ui.pages.reminders.failed, st.reminders, st.cooldownviewer", ns25)
check("the Reminders page builds, its self-check passes, and the cooldown viewer probe skips on a client without one", r == (None, "pass", "skip"), r)
check("no errors from buff reminders", ns25.lastError is None, ns25.lastError)
L26, ns26 = boot(saved="{schema = 2, setupDone = true}", before="""__auras.player = {HELPFUL = {}, HARMFUL = {}}; __units.player.class = {'Rogue', 'ROGUE'}
GetInventoryItemLink = function(u, s) if s == 16 then return 'item:1' end end""")
check("a rogue without a poison on their weapon gets a Weapon buff reminder", shown(L26, ns26) == "A weapon buff", shown(L26, ns26))
lua(L26, "__mainEnchant = true; NS.reminders.update(); __mainEnchant = false", ns26)
check("with one on, nothing", shown(L26, ns26) == "", shown(L26, ns26))
L27, ns27 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {reminders = {enabled = false}}, pos = {}}}}")
r = lua(L27, "return NS.modules.reminders.state, BeautifulUI_Reminders == nil", ns27)
check("buff reminders off: nothing is built", r == ("off", True), r)

# ---------------------------------------------------------------- 29. 1.10: previews in move-frames mode
L28, ns28 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L28, "return NS.bags.spot.points[1][4], NS.quests.spot.points[1][4], NS.tooltips.anchor.points[1][4]", ns28)
check("with the side bars on, the bags, the quest tracker and the tooltip spot sit left of them", r == (-100, -104, -100), r)
r = lua(L28, "NS.set('actionbars', 'side', false); local a, b = NS.bags.spot.points[1][4], NS.quests.spot.points[1][4]; NS.set('actionbars', 'side', true); return a, b", ns28)
check("with the side bars off, at the layout's own place", r == (-20, -24), r)
r = lua(L28, "OpenAllBags(); local w = NS.bags.win.bags; ObjectiveTrackerFrame:SetSize(240, 2000); __gameLayout(); return NS.bags.spot:GetWidth() == w:GetWidth(), NS.bags.spot:GetHeight() == w:GetHeight(), w:GetWidth() > 400, NS.quests.spot:GetWidth(), NS.quests.spot:GetHeight()", ns28)
check("the bags and quest tracker spots take their window's real size (the tracker's height capped)", r == (True, True, True, 240, 560), r)
r = lua(L28, """NS.mover.unlock(); local M = NS.mover; local real, pv = {}, {}
for _, id in ipairs({'player', 'target', 'tot', 'focus', 'pet', 'party', 'bar1', 'bar4', 'tooltip', 'quests', 'minimap'}) do
  local e = M.byId[id]; if e and e.box and e.box.pv and e.box.pv.shown ~= false then pv[#pv+1] = id else real[#real+1] = id end
end
return table.concat(real, ','), table.concat(pv, ','), M.byId.minimap.box.fill:GetAlpha(), M.byId.player.box.fill:GetAlpha(),
  M.byId.player.frame:GetAlpha(), M.byId.bar1.frame:GetAlpha(), M.byId.bags.box.shown""", ns28)
check("(1.45.0) move-frames mode shows the frames that are there (player, target, group, bars, quests, minimap) as themselves, in an outline box; the tooltip's place gets its sample; no bags box",
      r == ("player,target,tot,focus,pet,bar1,bar4,quests,minimap", "party,tooltip", 0, 0, 1, 1, False), r)
r = lua(L28, """local M = NS.mover; local keep = {}
for _, u in ipairs({'target', 'targettarget', 'focus', 'pet', 'party1', 'party2'}) do keep[u] = __units[u]; __units[u] = nil end
M.syncBoxes(); local out = {}
for _, id in ipairs({'player', 'target', 'tot', 'focus', 'pet', 'party'}) do local b = M.byId[id].box; out[#out+1] = (b.pv and b.pv.shown ~= false) and 'pv' or 'real' end
local a1, a2 = M.byId.target.frame:GetAlpha(), M.byId.player.frame:GetAlpha()
M.lock(); local c1 = M.byId.target.frame:GetAlpha()
for u, v in pairs(keep) do __units[u] = v end
return table.concat(out, ','), a1, a2, c1""", ns28)
check("(1.45.0) with no target, focus, pet or group, those get a sample (their real frame faded behind it); Done gives every frame back",
      r == ("real,pv,pv,pv,pv,pv", 0, 1, 1), r)
r = lua(L28, """local M = NS.mover; M.unlock()
local a3, a4 = M.byId.raid.box:IsShown(), M.byId.party.box:IsShown()
M.group = 'raid25'; M.syncBoxes()
local b1, b2 = M.byId.raid.box:IsShown(), M.byId.party.box:IsShown()
M.lock(); M.group = 'party'
return a3, a4, b1, b2""", ns28)
check("(1.12.1) one group shows at a time in move-frames mode", r == (False, True, True, False), r)
r = lua(L28, """local M = NS.mover; local keep = __units.target; __units.target = nil; M.unlock()
local function texts(f, out) for _, t in ipairs(__fonts) do local p = t:GetParent(); while p do if p == f then out[#out+1] = t:GetText(); break end; p = p:GetParent() end end; return out end
local tg = table.concat(texts(M.byId.target.box.pv, {}), '|'); local tip = table.concat(texts(M.byId.tooltip.box.pv, {}), '|')
local pv = M.byId.target.box.pv; M.syncBoxes(); local same = M.byId.target.box.pv == pv
__units.target = keep; M.syncBoxes(); local gone = M.byId.target.box.pv == false
return tg:find('Defias Bandit') ~= nil, tip ~= '', same, gone""", ns28)
check("(1.45.0) a sample target while you have none, drawn once; it gives way to the real frame when you pick one", r == (True, True, True, True), r)
r = lua(L28, """local b = NS.mover.byId.infobar.box; local a = b.tag.shown; b.scripts.OnEnter(b); local h = b.tag.shown; local up = b.tag.points[1][1]
b.cy = 380; UIParent:SetSize(1366, 768); NS.mover.syncTag(b); local p = b.tag.points[1]
b.scripts.OnLeave(b); return a, h, up, p[1], p[2] == b, p[3], b.tag.shown""", ns28)
check("a frame's name is on a tag outside its box, shown while pointed at (under it at the top of the screen)", r == (False, True, "BOTTOMLEFT", "TOPLEFT", True, "BOTTOMLEFT", False), r)
r = lua(L28, "local M = NS.mover; local keep = __units.player; __units.player = nil; M.syncBoxes(); local pv = M.byId.player.box.pv; M.syncBoxes(); local same = M.byId.player.box.pv == pv; NS.set('unitframes', 'playerSize', 'L'); local again = M.byId.player.box.pv ~= pv; NS.set('unitframes', 'playerSize', 'M'); __units.player = keep; M.syncBoxes(); return same, again", ns28)
check("a preview is drawn again only when its frame's size or settings change", r == (True, True), r)
r = lua(L28, '''NS.set("mover", "grid", 0); local M = NS.mover; local b = M.byId.player.box; local t = M.byId.target.box
local tx, ty = M.centreOf(t)
b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", -150, ty + 3)
b.dragging = true; b.scripts.OnUpdate(b); local guide = M.hline.shown; b.dragging = nil
local _, ay = M.align(b, M.centreOf(b))
b.scripts.OnDragStop(b); local y = NS.profile().pos.player[4] == ay and ay ~= ty + 3; ty = true; NS.set("mover", "grid", 8); NS.undo.clear()
return guide, y == ty, M.hline.shown''', ns28)
check("(1.17) dragging a frame in line with another shows a guide, and with Grid off it lands exactly in line", r == (True, True, False), r)
r = lua(L28, "NS.mover.lock(); return NS.mover.byId.player.box.shown, NS.mover.byId.bags.box.shown", ns28)
check("Done hides the boxes and their previews", r == (False, False), r)
check("no errors from the previews", ns28.lastError is None, ns28.lastError)
r = lua(L25, "NS.set('reminders', 'food', true); table.insert(__auras.player.HELPFUL, {name = 'Blessing of Might'}); NS.reminders.update(); NS.mover.unlock(); local o = {}; for _, m in ipairs(NS.reminders.shown) do o[#o+1] = m[1] end; NS.mover.lock(); NS.set('reminders', 'food', false); return table.concat(o, ', '), #NS.reminders.shown", ns25)
check("buff reminders in move-frames mode: every reminder that's on, as samples; gone on Done", r == ("An aura, A blessing, Well Fed", 0), r)

# ---------------------------------------------------------------- 30. 1.13: the unit frames' header, Bar style, portraits, cast bar
r = lua(L, """local f, t = NS.uf.frames.player, NS.uf.frames.target
return f:GetHeight(), f.info:GetText(), f.name.points[1][2] == f.level, f.port:IsShown(), f.portKind, t.port.points[1][1],
  NS.uf.frames.tot.header(), NS.uf.frames.tot.port, NS.party.order()[1].header()""", ns)
check("player, target and focus get a header (level, name, class) and a portrait (the target's on the right); target of target and party don't",
      r == (61, "Paladin", True, True, "3d", "TOPRIGHT", False, False, False), r)
r = lua(L, """local f = NS.uf.frames.player
NS.set('unitframes', 'portrait', 'off'); local a, x = f.port:IsShown(), f.health.points[1][4]
NS.set('unitframes', 'portrait', '2d'); local b, k = f.port:IsShown(), f.portKind
NS.set('unitframes', 'portrait', '3d'); return a, x, b, k, f.health.points[1][4] > x""", ns)
check("Portrait: Off gives the bars the room, Flat shows the game's picture, 3D the model", r == (False, 3, True, "2d", True), r)
r = lua(L, """local f = NS.uf.frames.player
local dark = 0; local pd = f.health.PaintDark; f.health.PaintDark = function(b) dark = dark + 1; return pd(b) end
NS.set('unitframes', 'style', 'dark'); local a = f.strip:IsShown()
NS.set('unitframes', 'style', 'class'); f.health.PaintDark = pd; return a, dark > 0, f.strip:IsShown()""", ns)
check("Bar style: Dark paints the slate over deep red and shows the class strip; Class hides the strip", r == (True, True, False), r)
r = lua(L, """__castUnit, __cast = 'player', {'Holy Light', 'Holy Light', 135920, 1000, 3500}; NS.uf.castEvent(NS.uf.cast, 'UNIT_SPELLCAST_START')
local c = NS.uf.cast; local a, b, d = c.lat.shown, c.icon.points[1][1], c.bar.points[1][2] == c.icon; __cast = nil; return a, b, d""", ns)
check("your cast bar has its icon inside at the left and a latency mark at the end", r == (True, "LEFT", True), r)
r = lua(L, """local f = NS.party.frames.party1
local strip = f.strip:IsShown(); NS.uf.update(f); local k1 = f.alertKind
local uts = UnitThreatSituation; UnitThreatSituation = function(u) return u == 'party1' and 3 or nil end
NS.uf.alert(f); local k2 = f.alertKind; UnitThreatSituation = uts
NS.set('unitframes', 'alerts', false); local k3 = f.alertKind; NS.set('unitframes', 'alerts', true)
UnitGroupRolesAssigned = function(u) return u == 'party1' and 'HEALER' or 'NONE' end; NS.uf.update(f)
local role = f.role.shown and f.role:GetText(); UnitGroupRolesAssigned = nil
return strip, k1, k2, k3, role""", ns)
check("(1.15) party frames are Dark by default; the edge shows a debuff you can remove (Mira's magic), red for aggro, nothing with Alerts off; healers get an H",
      r == (True, "Magic", "aggro", False, "H"), r)
r = lua(L, """__units.party1.health = 3000; NS.set('party', 'healthText', 'missing'); local f = NS.party.frames.party1; NS.uf.update(f)
local t = f.htext:GetText(); NS.set('party', 'healthText', 'percent'); return t""", ns)
check("(1.15) Health text: Missing shows what the member has lost", type(r) == str and r.startswith("-"), r)
r = lua(L, """local old = C_QuestLog; C_QuestLog = {GetNumQuestLogEntries = function() return 45, 37 end, GetMaxNumQuestsCanAccept = function() return 40 end}
NS.quests.count(); local t = NS.quests.card.count:GetText(); C_QuestLog = old; return t""", ns)
check("(1.18) the quest tracker's card shows how many quests you have of the most you can hold", r == "37/40", r)
check("no errors from the 1.13 unit frames", ns.lastError is None and lua(L, "return NS.LK.lastError", ns) is None, (ns.lastError, lua(L, "return NS.LK.lastError", ns)))

# ---------------------------------------------------------------- 31. 1.19: the calendar's corner, the /bui button
L31, ns31 = boot(saved="{schema = 2, setupDone = true}", before="CreateFrame('Button', 'GameTimeFrame', UIParent)")
r = lua(L31, """local b = NS.minimap.buiBtn; local p = GameTimeFrame.points[1]
local shown = NS.ui.frame and NS.ui.frame:IsShown() or false; b.scripts.OnClick(b); local after = NS.ui.frame and NS.ui.frame:IsShown()
return p[1], p[2] == NS.minimap.holder, b.points[1][2] == NS.minimap.gatherBtn, shown, after""", ns31)
check("(1.19) the calendar sits at the minimap's bottom right; a button of its own beside the + opens the settings", r == ("BOTTOMRIGHT", True, True, False, True), r)
check("no errors from the minimap button", ns31.lastError is None, ns31.lastError)

# ---------------------------------------------------------------- 14. LeonKit: one library for every addon
r = L.eval("LeonKit['LeonKit-1'].minor")
kit_minor = int(re.search(r'MINOR = "LeonKit-1", (\d+)', open(os.path.join(ROOT, "leonkit", "LeonKit.lua"), encoding="utf-8").read()).group(1))
check("LeonKit registers itself once, with its version", r == kit_minor, (r, kit_minor))
L.execute("local LK = LeonKit['LeonKit-1']; LK.copyTest = 1; local src = ...; local f = loadstring(src); LeonKit.loading = nil; f('Other', {})",
          open(os.path.join(ROOT, "leonkit", "LeonKit.lua"), encoding="utf-8").read())
check("a second copy of the same version defines nothing (the first stays in charge)", L.eval("LeonKit['LeonKit-1'].copyTest") == 1 and L.eval("LeonKit.loading") is None)
r = lua(L, "local LK = NS.LK; __combat = true; local ran = 0; LK.safe('x', function() ran = ran + 1 end); LK.safe('x', function() ran = ran + 10 end); local before = ran; __combat = false; LK.flush(); return before, ran", ns)
check("the combat queue waits for the end of combat and keeps only the newest job per key", r == (0, 10), r)
check("money: 12g 34s 56c, and no copper on 100g or more", lua(L, "return NS.money(123456, true), NS.money(1234567, true)", ns) == ("12g 34s 56c", "123g 45s"))

# ---------------------------------------------------------------- 32. 1.21: Depth (shadows, light edge, shaded bars, glows)
L32, ns32 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L32, """local SK = NS.skin; local f = NS.uf.frames.player
local card = NS.kit.card(UIParent, 200, 100); local b = NS.kit.button(UIParent, 'x', 60, 24)
local lift = rawget(f, 'lift') and f.lift.near ~= nil and f.lift.far ~= nil and f.lift.top ~= nil
return SK.depth, lift, rawget(card, 'lift') ~= nil, rawget(b, 'lift') ~= nil, rawget(f.health, 'shade') ~= nil, rawget(f.health, 'deepen') ~= nil, NS.quests.card and rawget(NS.quests.card, 'headStrip') ~= nil""", ns32)
check("(1.21) Depth Soft by default: frames, cards and buttons have a shadow and a light top edge; bars are shaded and deepen; the quest card has a theme strip",
      r == (1, True, True, True, True, True, True), r)
r = lua(L32, """local f = NS.party.frames.party1; f.alertKind = nil
local uts = UnitThreatSituation; UnitThreatSituation = function(u) return u == 'party1' and 3 or nil end
NS.uf.alert(f); local on, a = f.glow.shown ~= false, f.glow.rgba and f.glow.rgba[1]; UnitThreatSituation = uts
NS.uf.alert(f); local magic = f.glow.rgba[1]
NS.set('unitframes', 'alerts', false); NS.uf.alert(f); local off = f.glow.shown; NS.set('unitframes', 'alerts', true)
return on, a, magic, off""", ns32)
check("(1.21) an alert glows round the frame in its colour (red for aggro, blue for magic) and the glow goes with Alerts off", r == (True, 0.95, 0.2, False), r)
r = lua(L32, """local f = NS.uf.frames.target; local ue = UnitExists; UnitExists = function() return true end
__combat = true; f.alertKind = nil; NS.uf.alert(f); local p = NS.uf.pulsing[f] == true
NS.LK.onTick(1); local lit = f.glow.shown ~= false
__combat = false; NS.uf.alert(f); UnitExists = ue
return p, lit, NS.uf.pulsing[f], f.glow.shown""", ns32)
check("(1.21) your target glows with a slow pulse while it's in a fight, and stops after", r == (True, True, None, False), r)
r = lua(L32, """local AB = NS.bars; local b = next(AB.mine); if not b then return 'no buttons' end
local icon = rawget(b, 'icon') or AB.part(b, 'Icon'); rawset(b, 'action', 7)
local h, ir, iu = HasAction, IsActionInRange, IsUsableAction
HasAction = function() return true end; IsActionInRange = function() return false end; IsUsableAction = function() return true, false end
AB.tintAll(); local r1 = icon.rgba[1]
IsActionInRange = function() return true end; IsUsableAction = function() return false, true end
AB.tintAll(); local b2 = icon.rgba[3]
IsUsableAction = function() return true, false end; AB.tintAll(); local w = icon.rgba[2]
HasAction, IsActionInRange, IsUsableAction = h, ir, iu
return r1, b2, w""", ns32)
check("(1.21) an action button's icon turns red out of range, blue without mana, white when ready", r == (0.95, 1, 1), r)
L32b, ns32b = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {look = {depth = 'flat', bars = 'gloss'}}, pos = {}}}}")
r = lua(L32b, """local f = NS.uf.frames.player; local card = NS.kit.card(UIParent, 200, 100)
return NS.skin.depth, rawget(f, 'lift'), rawget(card, 'lift'), rawget(f.health, 'shade'), rawget(f.health, 'shine') ~= nil, NS.lastError""", ns32b)
check("(1.21) Depth Flat draws no shadows or shading (the 1.x shine stays)", r == (0, None, None, None, True, None), r)
L32c, ns32c = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {look = {depth = 'deep', bars = 'gloss'}}, pos = {}}}}")
r = lua(L32c, """local f = NS.uf.frames.player; local s = f.health.shine.rgba
return NS.skin.depth, s and s[4], f.lift.near.rgba[4], NS.lastError""", ns32c)
check("(1.21) Depth Deep with Gloss bars: a glassy top half and a darker shadow", r == (2, 0.2, 0.34, None), r)

# ---------------------------------------------------------------- 33. 1.24/1.29: menu and bag bars (our own buttons), right-click to move
L33, ns33 = boot(saved="{schema = 2, setupDone = true}", before="""MicroMenuContainer = CreateFrame('Frame', 'MicroMenuContainer', UIParent)
CharacterMicroButton = CreateFrame('Button', 'CharacterMicroButton', MicroMenuContainer); function CharacterMicroButton:Click(b) __microClicked = b or 'LeftButton' end
MainMenuMicroButton = CreateFrame('Button', 'MainMenuMicroButton', MicroMenuContainer); function MainMenuMicroButton:Click() end
BagsBar = CreateFrame('Frame', 'BagsBar', UIParent)
MainMenuBarBackpackButton = CreateFrame('Button', 'MainMenuBarBackpackButton', BagsBar); function MainMenuBarBackpackButton:Click() end
CharacterBag0Slot = CreateFrame('Button', 'CharacterBag0Slot', BagsBar); function CharacterBag0Slot:Click() __bagClicked = true end""")
r = lua(L33, """local AB = NS.bars; local m, b = AB.menus.micro, AB.menus.bagbar
local hidden = MicroMenuContainer:GetParent() == NS.hidden and BagsBar:GetParent() == NS.hidden
local nm, nb = #m.buttons, #b.buttons
local clicked = true
for _, button in ipairs(m.buttons) do
  clicked = clicked and button._template == 'SecureActionButtonTemplate' and not button.scripts.OnClick
    and button:GetAttribute('useOnKeyDown') == false and button:GetAttribute('type') == 'click'
    and button:GetAttribute('clickbutton') == button.game
end
clicked = clicked and m.buttons[2].game == MainMenuMicroButton
b.buttons[2].scripts.OnClick(b.buttons[2], 'RightButton'); local bagRight = __bagClicked
local moved = NS.mover.byId.micro ~= nil and NS.mover.byId.bagbar ~= nil
local quiet = m.buttons[1].icon.rgba and m.buttons[1].icon.rgba[1]
NS.set('actionbars', 'menus', false); local given = MicroMenuContainer:GetParent() == UIParent and AB.menus.micro == nil
return hidden, nm, nb, clicked, bagRight, moved, quiet, given, NS.lastError""", ns33)
check("(1.29) our own menu and bag buttons replace the game's (hidden): each clicks the game's own, greyed until the mouse is over it; off gives the game's back",
      r == (True, 2, 2, True, True, True, 0.78, True, None), r)
r = lua(L33, """local b = NS.minimap.buiBtn; local was = NS.mover.on and true or false
b.scripts.OnClick(b, 'RightButton'); local on = NS.mover.on; NS.mover.toggle()
return was, on, NS.ui.frame and NS.ui.frame:IsShown() or false""", ns33)
check("(1.24) right-clicking the minimap's Beautiful UI button opens move-frames mode (left-click still opens the settings)", r == (False, True, False), r)

# ---------------------------------------------------------------- 34. 1.25: chat, cleaner
L34, ns34 = boot(saved="{schema = 2, setupDone = true}", before="ChatFrameMenuButton = CreateFrame('Button', 'ChatFrameMenuButton', UIParent)")
r = lua(L34, """local CH = NS.chat; local f = __chatFilters.CHAT_MSG_CHANNEL
local a = {f(ChatFrame1, 'CHAT_MSG_CHANNEL', 'WTS portal', 'Cay', '', '2. Trade - English 54', '', '', 0, 2, 'Trade')}
return a[1], a[2], #a""", ns34)
check("(1.44) a channel's line is never rewritten (a shortened channel name made the game drop Trade and General lines)", r == (False, None, 1), r)
r = lua(L34, """local CH = NS.chat; local hidden = ChatFrameMenuButton:GetAlpha() == 0 and ChatFrameChannelButton:GetAlpha() == 0
local parent = ChatFrameMenuButton:GetParent() == UIParent
NS.set('chat', 'buttons', true); local back = ChatFrameMenuButton:GetAlpha() == 1 and ChatFrameChannelButton:GetAlpha() == 1; NS.set('chat', 'buttons', false)
local eb, card = ChatFrame1EditBox, CH.cards[1]
eb:Show(); CH.update(); local open = card.points[2][2] == eb
eb:Hide(); CH.update(); local shut = card.points[2][2] == ChatFrame1
return hidden, parent, back, open, shut, card.points[1][5], rawget(ChatFrame1Tab, 'buiLine'), NS.lastError""", ns34)
check("(1.25, 1.44) the chat's side buttons fade without being moved (Side buttons gives them back); one card holds the tabs, the lines and the typing box while it's open",
      r == (True, True, True, True, True, 38, None, None), r)

# ---------------------------------------------------------------- 35. 1.26: the character window, all the way
L35, ns35 = boot(saved="{schema = 2, setupDone = true}", before="""CharacterHeadSlot = CreateFrame('Button', 'CharacterHeadSlot', CharacterFrame)
CharacterHeadSlot.icon = CharacterHeadSlot:CreateTexture(); CharacterHeadSlotFrame = CharacterFrame:CreateTexture()
CharacterModelFrameBackgroundTopLeft = CharacterFrame:CreateTexture(); CharacterFramePortrait = CharacterFrame:CreateTexture()
CharacterFrameTab1 = CreateFrame('Button', 'CharacterFrameTab1', CharacterFrame); CharacterFrameTab1.Left = CharacterFrameTab1:CreateTexture()""")
r = lua(L35, """local d = NS.skins.done.CharacterFrame
local a = {CharacterHeadSlotFrame:GetAlpha(), CharacterModelFrameBackgroundTopLeft:GetAlpha(), CharacterFramePortrait:GetAlpha(), CharacterFrameTab1.Left:GetAlpha(),
  rawget(CharacterHeadSlot, 'buiBack') ~= nil, rawget(CharacterFrameTab1, 'buiCard') ~= nil}
NS.set('skins', 'character', false)
return a[1], a[2], a[3], a[4], a[5], a[6], CharacterHeadSlotFrame:GetAlpha(), CharacterHeadSlot.buiBack.shown, NS.lastError""", ns35)
check("(1.26) the character window: the slots' gold frames, the model's backdrop, the portrait and the tabs' art fade; slots and tabs get slate; off gives it all back",
      r == (0, 0, 0, 0, True, True, 1, False, None), r)

# ---------------------------------------------------------------- 36. 1.26.1: the quest card's own title row
r = lua(L8, """local c = NS.quests.card; return c.points[1][5], c.title:GetText(), c.count.points[1][5]""", ns8)
check("(1.26.1) the quest card has a title row of its own above the game's header (Quests at the left, the count at the right)", r == (28, "Quests", -8), r)

# ---------------------------------------------------------------- 37. 1.27: glass cards, readable chat tabs
L37, ns37 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L37, """local f = NS.uf.frames.player; local C = NS.kit.C; local c = NS.kit.card(UIParent, 100, 60)
local bg = f.bg.rgba; local q = NS.quests.card
return NS.skin.glassOn, bg[1] == C.bg[1], bg[4], rawget(f, 'glassy') ~= nil, rawget(q, 'glassy') ~= nil, rawget(c, 'glassy')""", ns37)
check("(1.27) Look > Cards Glass by default: frames out in the world get the deep fill and a sheen; the settings window's cards don't", r == (True, True, 0.86, True, True, None), r)
r = lua(L37, """local CH = NS.chat; CH.update(); local g1, g2 = CH.ghosts[1], CH.ghosts[2]
g1:SetScale(.65); g2:SetScale(1.25); CH.update()
assert(g1.text.fontSize == 11 and g2.text.fontSize == 11)
g1:SetScale(1); g2:SetScale(1); CH.update()
local over = CH.stripFrame:GetFrameLevel() > CH.cards[1]:GetFrameLevel()
local a = {g1.text:GetText(), g2.text:GetText(), g1.line.shown, g2.line.shown, g1.points[1][2] == ChatFrame1Tab, over, CH.cards[2].shown}
__chatSel = ChatFrame2; CH.update(); __chatSel = nil
return a[1], a[2], a[3], a[4], a[5], a[6], a[7], g2.line.shown, CH.cards[2].shown, CH.cards[1].shown""", ns37)
check("(1.27, 1.44) our chat tabs sit over the card on the game's tabs, named as they are, the chosen one underlined; only the chosen docked window's card shows",
      r == ("General", "Combat Log", True, False, True, True, False, True, True, False), r)
r = lua(L37, """local CH = NS.chat
NS.set("chat", "buttons", true)
local layer = ChatFrameChannelButton:GetFrameStrata()
NS.set("chat", "buttons", false)
NS.set("chat", "idle", true)
CH.lastActive = GetTime()-16
CH.idle(false)
local dim = ChatFrame1:GetAlpha()
CH.idle(true)
NS.set("chat", "idle", false)
local old, sounds = PlaySound, {}
PlaySound = function(id) table.insert(sounds, id) end
__fire("CHAT_MSG_WHISPER")
NS.set("chat","whisper","bell"); __fire("CHAT_MSG_WHISPER")
NS.set("chat","whisper","chime"); __fire("CHAT_MSG_BN_WHISPER")
NS.set("chat","whisper","off"); PlaySound = old
return CH.stripFrame:GetFrameStrata(), layer, dim < 0.4, ChatFrame1:GetAlpha(), #sounds, sounds[1] ~= sounds[2]""", ns37)
check("Chat controls above LOW, idle dim and restore, optional incoming whisper sounds", r == ("MEDIUM","MEDIUM",True,1,2,True),r)
r = lua(L37, """local CH = NS.chat
local created, custom, selected = 0, false, false
local channel, group
FCF_OpenNewWindow = function(name,empty)
  assert(empty)
  created = created + 1
  local n = created+2
  local cf = CreateFrame("Frame", "ChatFrame"..n, UIParent)
  cf.isDocked = 1
  local tab = CreateFrame("Button","ChatFrame"..n.."Tab",GeneralDockManager)
  tab.Text = tab:CreateFontString(); tab.Text:SetText(name); tab:Show()
  function cf:AddMessageGroup(g) group = g end
  function cf:AddChannel(c) channel = c end
  CH.frames[n] = cf
  return cf
end
FCF_NewChatWindow = function() custom = true end
FCFDock_SelectWindow = function(d,f) selected = f == ChatFrame3 end
local update = CH.update; CH.update = function() end
local plus = CH.plus
plus.scripts.OnClick(plus)
local guild = plus.menu.items.guild
guild.scripts.OnClick(guild)
CH.newTab("guild")
CH.newTab("custom")
GetChannelList = function() return 1,"General",false end
CH.newTab("trade")
__combat = true; CH.newTab("trade"); __combat = false
GetChannelList = function() return 1,"Trade - Services",false,2,"Trade - English 54",false end
CH.newTab("trade")
CH.update = update
CH.frames[3],CH.frames[4] = nil,nil
return created,group,channel,custom,selected,plus.menu:IsShown()""",ns37)
check("New chat tabs route Guild and joined Trade, reuse existing tabs and offer custom names",r == (2,"GUILD","Trade - English 54",True,True,False),r)
L37b, ns37b = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {look = {cards = 'slate'}}, pos = {}}}}")
r = lua(L37b, "local f = NS.uf.frames.player; return NS.skin.glassOn, rawget(f, 'glassy'), f.bg.rgba[1] == NS.kit.C.card[1]", ns37b)
check("(1.27) Cards: Slate keeps the lighter fill and no sheen", r == (False, None, True), r)

# ---------------------------------------------------------------- 38. 1.28: setup answers apply and stay, profile switch, labels fit
L38, ns38 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {}, pos = {}}, Raid = {mods = {}, pos = {}}}}")
r = lua(L38, """NS.ui.open('quick'); local b = NS.ui.headBtns[4]; local label = b.t:GetText()
b.scripts.OnClick(b); local M = NS.kit.plainMenu; local row
for _, x in ipairs(M.rows) do if x.value == 'Raid' then row = x end end
row.scripts.OnClick(row); return label, NS.profileName(), NS.ui.headBtns[4].t:GetText()""", ns38)
check("(1.28) the Profile button in the header lists your profiles and switches with one click", r == ("Default  v", "Raid", "Raid  v"), r)

# ---------------------------------------------------------------- 39. 1.28.1: Reset doesn't cover the card's note
r = lua(L38, """NS.ui.open('bags'); local pf = CreateFrame('Frame', nil, UIParent); pf.lkScroll = false; local c = NS.options.cardsPage(pf, NS.kit, {{'Bags', NS.options.defsOf('bags', 'Bags')}})[1]; local note, rs
note = rawget(c, 'noteFS')
rs = rawget(c, 'resetBtn')
local cw = c:GetWidth(); return note and note:GetWidth() + 14 <= cw - 10 - rs:GetWidth(), rs:GetWidth(), rs:GetHeight()""", ns38)
check("(1.28.1) a card's Reset is small, and its note stops short of it", r == (True, 48, 18), r)

r = lua(L38, """__cvars.nameplateShowFriends = '0'
NS.ui.open('nameplates')
local t = NS.options.friendlyStatus
local before = t:GetText()
__cvars.nameplateShowFriends = '1'
__fire('CVAR_UPDATE', 'nameplateShowFriends')
return before, t:GetText(), __cvars.nameplateShowEnemies""", ns38)
check("Nameplates shows WoW's friendly setting and follows Shift+V without changing enemy plates",
      r == ("WoW friendly plates: Off", "WoW friendly plates: On", None), r)

# ---------------------------------------------------------------- 40. 1.30: the Look page's example
r = lua(L38, """NS.ui.open('look'); local O = NS.options; local first = O.lookBox
local sq = NS.skin.square; NS.set('look', 'edges', 'square'); local second = O.lookBox
local after = NS.skin.square; NS.set('look', 'edges', 'round')
return first ~= nil, second ~= first, first.shown, after == sq, NS.lastError""", ns38)
check("(1.30) the Look page shows an example that's drawn again with each choice, and the kit's own edges stay as they are until Reload UI", r == (True, True, False, True, None), r)

# ---------------------------------------------------------------- 41. 1.30: power numbers
r = lua(L38, """local f = NS.uf.frames.player; NS.uf.update(f); local shown, txt = f.ptext:IsShown(), f.ptext:GetText()
local h = f.power and f.power:GetHeight() or 0
NS.set('unitframes', 'powerText', 'none'); local off = f.ptext:IsShown()
NS.set('unitframes', 'powerText', 'value')
return shown, txt ~= nil and txt ~= '', h >= 11, off, NS.lastError""", ns38)
check("(1.30) the player's power bar shows its number, tall enough to read; None hides it", r == (True, True, True, False, None), r)

# ---------------------------------------------------------------- 42. 1.30.1: Forever's icon tabs and the Reputation panes
L42, ns42 = boot(saved="{schema = 2, setupDone = true}", before="""CharacterFrame:SetFrameLevel(5)
CharacterFrameTab2 = CreateFrame('Button', 'CharacterFrameTab2', CharacterFrame); CharacterFrameTab2:SetSize(40, 40); CharacterFrameTab2:SetFrameLevel(6)
__rim = CharacterFrameTab2:CreateTexture(nil, 'OVERLAY'); __back = CharacterFrameTab2:CreateTexture(nil, 'BACKGROUND')
__icon = CharacterFrameTab2:CreateTexture(nil, 'ARTWORK'); __hl = CharacterFrameTab2:CreateTexture(nil, 'HIGHLIGHT')
CharacterFrame.selectedTab = 2
ReputationFrame = CreateFrame('Frame', 'ReputationFrame', CharacterFrame); __repArt = ReputationFrame:CreateTexture(nil, 'BORDER')
ReputationDetailFrame = CreateFrame('Frame', 'ReputationDetailFrame', ReputationFrame); ReputationDetailFrame:SetFrameLevel(12)
ReputationDetailFrame.NineSlice = CreateFrame('Frame', nil, ReputationDetailFrame)""")
r = lua(L42, """local t = CharacterFrameTab2; local c = rawget(t, 'buiCard')
return __rim:GetAlpha(), __back:GetAlpha(), __icon:GetAlpha(), __hl:GetAlpha(), c ~= nil and c.square, c and c.sel.shown,
  t:GetFrameLevel() > ReputationDetailFrame:GetFrameLevel(), __repArt:GetAlpha(), ReputationDetailFrame.NineSlice:GetAlpha(),
  rawget(ReputationDetailFrame, 'buiCard') ~= nil, NS.lastError""", ns42)
check("(1.30.1) Forever's round tabs: rim and back fade, icon and hover stay, slate square with the chosen one marked, raised over Reputation's detail pane; the panes' art fades and the detail pane gets a card",
      r == (0, 0, 1, 1, True, True, True, 0, 0, True, None), r)

# ---------------------------------------------------------------- 43. 1.44: the chat rebuilt (scroll bar, resize, kept after reload)
r = lua(L37, """local CH = NS.chat; local c = CH.cards[1]; c.track._h = 200
local a = {ChatFrame1.ScrollBar.Track:GetAlpha(), ChatFrame1.ScrollToBottomButton.Flash:GetAlpha(), rawget(ChatFrame1ButtonFrame.Background, "file"), c.newest.shown}
__scrollMax, __scroll = 40, 10; CH.update(); local up, bar = c.newest.shown, c.track.shown
c.newest.scripts.OnClick(c.newest)
return a[1], a[2], a[3], a[4], up, bar, __scroll, c.newest.shown""", ns37)
check("(1.44) the game's scroll bar, jump button and side column art are hidden; ours shows when you scroll up, and the arrow goes back to the newest line",
      r == (0, 0, None, False, True, True, 0, False), r)
r = lua(L37, """local CH = NS.chat; local g = CH.cards[1].grip
g.scripts.OnDragStart(g); __cursor = {520, 80}; g.scripts.OnUpdate(g); g.scripts.OnDragStop(g)
local p = ChatFrame1.points
local a = {p[1][1], p[1][4], p[1][5], g:GetFrameStrata(), ChatFrame1:GetWidth(), ChatFrame1:GetHeight(), BeautifulUIDB.chatSize.w, BeautifulUIDB.chatSize.h}
__cursor = {30, 290}; g.scripts.OnMouseDown(g); g.scripts.OnUpdate(g); g.scripts.OnMouseUp(g)
return a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], BeautifulUIDB.chatSize.w, BeautifulUIDB.chatSize.h""", ns37)
check("(1.44) the grip resizes the chat by pinning its top left and setting its dimensions; kept for the account, with a smallest size",
      r == ("TOPLEFT", 20, 300, "MEDIUM", 500, 220, 500, 220, 260, 100), r)
r = lua(L37, """local CH = NS.chat; local b = CH.cards[1].moveGrip
__cursor = {40, 250}; b.scripts.OnDragStart(b)
__cursor = {140, 300}; b.scripts.OnUpdate(b); b.scripts.OnDragStop(b)
CH.applySize()
local p = ChatFrame1.points[1]
__combat = true; b.scripts.OnDragStart(b); __combat = false
return p[4], p[5], ChatFrame1:GetWidth(), ChatFrame1:GetHeight(), CH.sizing == nil""", ns37)
check("chat move saves and restores the dock without resizing, and respects combat", r == (120,350,260,100,True), r)
r = lua(L37, """local CH = NS.chat; local f = __chatFilters.CHAT_MSG_GUILD
f(ChatFrame1, 'CHAT_MSG_GUILD', 'hello'); ChatFrame1:AddMessage('[Guild] [Mira]: hello', 0.2, 1, 0.2)
ChatFrame1:AddMessage('You receive loot: [Linen Cloth]')
f(ChatFrame1, 'CHAT_MSG_GUILD', 'x'); ChatFrame1:AddMessage(__secret('hidden'))
local log = CH.log()
return #log[1], log[1][1][1], log[1][1][2]""", ns37)
check("(1.44) player chat is kept as the game wrote it; the game's own lines and hidden lines aren't", r == (1, "[Guild] [Mira]: hello", 0.2), r)
saved = lua(L37, "return BeautifulUIDB.chatLog['Player-1-0000AAAA'][1][1][1]", ns37)
L43, ns43 = boot(saved="{schema = 2, setupDone = true, chatLog = {['Player-1-0000AAAA'] = {[1] = {{'[Guild] [Mira]: hello', 0.2, 1, 0.2, 1797000000 - 60}, {'old', 1, 1, 1, 1797000000 - 90000}}}}}")
r = lua(L43, "return __added[1] and __added[1][1], __added[1] and #__added[1], #NS.chat.log()[1]", ns43)
check("(1.44) after Reload UI the kept lines come back into their window (older than a day dropped)", r == ("[Guild] [Mira]: hello", 1, 1), r)
r = lua(L43, "NS.set('chat', 'history', false); return BeautifulUIDB.chatLog['Player-1-0000AAAA']", ns43)
check("(1.44) Keep chat after reload off forgets what was kept", r is None, r)
r = lua(L37, """local CH = NS.chat; ChatFrameChannelButton:Show(); ChatFrameChannelButton:SetPoint('TOPLEFT', ChatFrame1ButtonFrame, 'TOPLEFT', 1, 2)
NS.set('chat', 'buttons', true); CH.update()
local b = ChatFrameChannelButton; local p = b.points[1]
local a = {b:GetAlpha(), p[1], p[2] == ChatFrame1, p[3], b:GetScale(), CH.cards[1].points[1][4]}
NS.set('chat', 'buttons', false); CH.update()
local q = b.points[1]
return a[1], a[2], a[3], a[4], a[5], a[6], b:GetAlpha(), q[1], q[2] == ChatFrame1ButtonFrame, q[4], b:GetScale(), CH.cards[1].points[1][4]""", ns37)
check("(1.44.2) Side buttons on: the game's buttons stand in a column inside the card's left edge (the card grows to hold it); off hides them and puts their places back",
      r == (1, "TOP", True, "TOPLEFT", 0.8, -36, 0, "TOPLEFT", True, 1, 1, -6), r)
r = lua(L37, """local CH = NS.chat; ChatFrame2.isDocked = nil; local a = CH.docked(2)
function GetChatWindowInfo(i) return 'w', 12, 1, 1, 1, 1, true, false, i == 2 and 1 or nil end
local b = CH.docked(2); GetChatWindowInfo = nil; ChatFrame2.isDocked = 1; return a, b, CH.err""", ns37)
check("(1.44.2) a window the game lists as docked counts as docked even without the field; the chat's ticker had no error", r == (False, True, None), r)
r = lua(L37, """local CH = NS.chat; __grp, __chn, __made = {}, {}, {}
function GetChannelList() return 1, 'General', false, 2, 'Trade', false end
function ChatFrame_AddMessageGroup(f, g) table.insert(__grp, '+' .. (f == ChatFrame1 and 1 or f._n) .. g) end
function ChatFrame_RemoveMessageGroup(f, g) table.insert(__grp, '-' .. (f == ChatFrame1 and 1 or f._n) .. g) end
function ChatFrame_AddChannel(f, c) table.insert(__chn, '+' .. (f == ChatFrame1 and 1 or f._n) .. c) end
function ChatFrame_RemoveChannel(f, c) table.insert(__chn, '-' .. (f == ChatFrame1 and 1 or f._n) .. c) end
__next = 3
function FCF_OpenNewWindow(name)
  local n = __next; __next = n + 1
  local f = CreateFrame('ScrollingMessageFrame', 'ChatFrame' .. n, UIParent); f._n = n; f.isDocked = 1; f:Show()
  local tab = CreateFrame('Button', 'ChatFrame' .. n .. 'Tab', GeneralDockManager); tab.Text = tab:CreateFontString(); tab.Text:SetText(name); tab:Show()
  CH.dress(n); table.insert(__made, name); return f
end
CH.split()
local a = table.concat(__made, ","); local g = table.concat(__grp, " "); local c = table.concat(__chn, " ")
__made = {}; CH.split(); local again = #__made
__chn = {}
function GetChannelList() return 3, 'Services', false end
__fire('CHAT_MSG_CHANNEL_NOTICE','YOU_JOINED')
assert(table.concat(__chn, " ")=="+1Services" and #__made==0)
ChatFrame4:AddMessage('[Party] hi'); CH.update()
return a, g:find('+4PARTY', 1, true) ~= nil, g:find('+1PARTY', 1, true) ~= nil, g:find('-1WHISPER', 1, true) ~= nil, c, again, BeautifulUIDB.chatSplit,
  CH.unread[4], CH.dots[4].shown, CH.ghosts[4].text:GetText()""", ns37)
check("(1.58.0) one tab per chat type: Whispers, Group, Guild and one per channel (General's is Zone); General keeps groups, channels and whispers; made once; a tab with new lines gets a dot",
      r == ("Whispers,Group,Guild,Zone,Trade", True, True, False, "+1General +1Trade +6General +7Trade", 0, True, True, True, "Group"), r)
r = lua(L37, """local CH = NS.chat; CH.update(); local C = NS.kit.C; local t1, t2 = CH.ghosts[1].tile, CH.ghosts[2].tile
return t1.edge.rgba[1] == C.line[1], t2.edge.rgba[1] == C.edge[1], t1.bg ~= nil, CH.cards[1].points[1][5]""", ns37)
check("(1.60.4) chat tabs are outlined tiles, the chosen one edged in the theme's colour; the card has more room above them", r == (True, True, True, 38), r)
r = lua(L37, """local CH = NS.chat; local a,b = CH.ghosts[1],CH.ghosts[2]
local old = CH.selected
local bright = a.tile.bg.rgba[2] > .42 and b.tile.bg.rgba[2] < .42
CH.selected = function() return ChatFrame2 end; CH.update()
local switched = b.tile.bg.rgba[2] > .42 and a.tile.bg.rgba[2] < .42
CH.selected = old; CH.update()
return a.text:GetParent()==a.tile, CH.dots[4]:GetParent()==CH.ghosts[4].tile, bright, switched""", ns37)
check("Chat labels and unread dots draw above the fill and the bright tile follows selection", r == (True, True, True, True), r)
r = lua(L37, """local CH = NS.chat
local sf = CreateFrame('ScrollFrame', nil, GeneralDockManager); GeneralDockManager.scrollFrame = sf; sf.child = CreateFrame('Frame', nil, sf)
function sf:GetLeft() return 100 end; function sf:GetRight() return 300 end
GeneralDockManager.overflowButton = CreateFrame('Button', nil, GeneralDockManager); GeneralDockManager.overflowButton:Show()
for i = 5, 6 do
  local f = CreateFrame('ScrollingMessageFrame', 'ChatFrame' .. i, UIParent); f.isDocked = 1; f:Show()
  local tab = CreateFrame('Button', 'ChatFrame' .. i .. 'Tab', sf.child); tab.Text = tab:CreateFontString(); tab.Text:SetText('T' .. i); tab:Show()
  local x = i == 5 and 120 or 290
  tab.GetLeft = function() return x end; tab.GetRight = function() return x + 60 end
  tab.GetParent = function() return sf.child end
  CH.dress(i)
end
ChatFrame2Tab.Text:SetText(''); CH.update()
local badge = CH.moreTile
function sf:GetRight() return 150 end
CH.update()
assert(badge.t:GetText()=="+2" and badge.menu.hiddenTabs[1].index==5 and badge.menu.hiddenTabs[2].index==6)
function sf:GetRight() return 300 end
CH.update()
assert(not badge.menu.hiddenTabs[2]:IsShown())
assert(badge:IsShown() and badge.t:GetText()=="+1" and CH.plus:IsShown())
badge:GetScript("OnClick")()
assert(badge.menu:IsShown() and not CH.plus.menu:IsShown())
local extra = badge.menu.hiddenTabs[1]
assert(extra:IsShown() and extra.index == 6 and extra.t:GetText() == "T6")
local oldDock, oldSelect = GENERAL_CHAT_DOCK, FCFDock_SelectWindow
GENERAL_CHAT_DOCK = {}
FCFDock_SelectWindow = function(_,f) __chatSel = f end
extra:GetScript("OnClick")(extra, "LeftButton")
assert(__chatSel == CH.frames[6] and extra.on and not badge.menu:IsShown())
GENERAL_CHAT_DOCK,FCFDock_SelectWindow,__chatSel = oldDock,oldSelect,nil
function sf:GetRight() return 400 end
CH.update()
assert(not extra:IsShown() and CH.ghosts[6].shown)
function sf:GetRight() return 300 end
local top, ceiling = ChatFrame1.GetTop, UIParent.GetTop
function ChatFrame1:GetTop() return 960 end
function UIParent:GetTop() return 1000 end
CH.update()
ChatFrame1.GetTop,UIParent.GetTop = top,ceiling
local item = CH.moreTile.menu.hiddenTabs[1]
assert(item.index == 6 and item.t:GetText() == "T6")
local r = {CH.ghosts[5].shown, CH.ghosts[6].shown, CH.moreTile.shown, CH.moreTile.t:GetText(), CH.ghosts[2].text:GetText()}
GeneralDockManager.scrollFrame, GeneralDockManager.overflowButton = nil, nil; ChatFrame2Tab.Text:SetText('Combat Log')
return unpack(r)""", ns37)
check("Extra chat tabs open from the final count and return to the dock on resize. The count stays available near the screen edge.",
      r == (True, False, True, "+1", "Combat log"), r)
check("no errors from the rebuilt chat", ns37.lastError is None and ns43.lastError is None, (ns37.lastError, ns43.lastError))

# ---------------------------------------------------------------- 44. 1.30.3: the Character tab's stats are never faded
L44, ns44 = boot(saved="{schema = 2, setupDone = true}", before="""PaperDollFrame = CreateFrame('Frame', 'PaperDollFrame', CharacterFrame)
CharacterStatsPane = CreateFrame('Frame', 'CharacterStatsPane', CharacterFrame); CharacterStatsPane.Header = CreateFrame('Frame', nil, CharacterStatsPane)
ReputationFrame = CreateFrame('Frame', 'ReputationFrame', CharacterFrame); __rowHost = CreateFrame('Frame', nil, ReputationFrame)
ReputationFrame.Header = CreateFrame('Frame', nil, ReputationFrame); ReputationFrame.Bg = ReputationFrame:CreateTexture(nil, 'BACKGROUND')""")
r = lua(L44, "return CharacterStatsPane.Header:GetAlpha(), PaperDollFrame:GetAlpha(), ReputationFrame.Header:GetAlpha(), ReputationFrame.Bg:GetAlpha(), NS.lastError", ns44)
check("(1.30.3) the Character tab's stats pane is left alone, and a pane's frames (only its pictures) never fade", r == (1, 1, 1, 0, None), r)

# ---------------------------------------------------------------- 45. 1.31: the quest tracker by zone
QUESTLOG = """__ql = {
  {'Elwynn Forest', nil, nil, true}, {'A Threat Within', 2, nil, false, false, 1, nil, 783}, {'Wolves Across the Border', 6, nil, false, false, nil, nil, 33},
  {'Westfall', nil, nil, true}, {'The Defias Brotherhood', 18, nil, false, false, nil, nil, 65}, {'Westfall Stew', 15, nil, false, false, nil, nil, 36},
  {'Duskwood', nil, nil, true}, {'The Legend of Stalvan', 25, nil, false, false, nil, nil, 67},
}
__steps = {[3] = {{'Diseased Young Wolf slain: 3/8', 'monster', false}}, [5] = {{'Defias Messenger slain: 0/1', 'monster', false}},
  [6] = {{'Stringy Vulture Meat: 3/3', 'item', true}, {'Goretusk Snout: 1/3', 'item', false}}, [8] = {{'Talk to Clerk Daltry', 'event', false}}}
function GetNumQuestLogEntries() return #__ql, 5 end
function GetQuestLogTitle(i) return unpack(__ql[i] or {}) end
function GetNumQuestLeaderBoards(i) return __steps[i] and #__steps[i] or 0 end
function GetQuestLogLeaderBoard(j, i) return unpack(__steps[i][j]) end
function GetRealZoneText() return 'Elwynn Forest' end
function GetQuestLink(id) return '|cffffff00|Hquest:' .. id .. '|h[q]|h|r' end
__links = {}; function ChatEdit_InsertLink(l) table.insert(__links, l) end
__opened = {}; function QuestLog_OpenToQuest(i) table.insert(__opened, i) end"""
L45, ns45 = boot(saved="{schema = 2, setupDone = true}", before=QUESTLOG)
def qrows(Lr, nsr):
    return lua(Lr, """local out = {}; for i = 1, NS.quests.shownRows do local r = NS.quests.rows[i]
  local t = r.t:GetText() or ''; if r.kind == 'quest' then t = r.lvl:GetText() .. ' ' .. t end
  if (r.right:GetText() or '') ~= '' then t = t .. ' [' .. r.right:GetText() .. ']' end
  table.insert(out, r.kind .. ':' .. t) end return table.concat(out, ' | ')""", nsr)
r = lua(L45, """local Q=NS.quests; Q.card.collapse.scripts.OnClick()
__fire('QUEST_LOG_UPDATE'); __fire('PLAYER_REGEN_ENABLED')
local hidden=not Q.list:IsShown(); NS.slash('tracker')
return hidden,Q.list:IsShown(),ObjectiveTrackerFrame:GetParent()==NS.hidden""",ns45)
check("Tracker minus hides the grouped list across updates and the command restores only that list",r==(True,True,True),r)
r = lua(L45, """local Q = NS.quests; return Q.mode, Q.src, ObjectiveTrackerFrame:GetParent() == NS.hidden, Q.list.points[1][2] == Q.spot, Q.card:GetParent() == Q.list, NS.lastError""", ns45)
check("(1.31) Group by zone: our own list from the quest log at the tracker's spot, on its card; the game's tracker hidden", r == ("ours", "GetQuestLogTitle", True, True, True, None), r)
r = lua(L45, """ObjectiveTrackerFrame:SetParent(UIParent); local a = ObjectiveTrackerFrame:GetParent() == NS.hidden
PlayerFrame:SetParent(UIParent); return a, PlayerFrame:GetParent() == NS.hidden, NS.rehid.ObjectiveTrackerFrame""", ns45)
check("(1.37.1) the game putting its quest tracker (or any frame we hid) back on screen sends it straight back under the hidden frame", r == (True, True, 1), r)
r = qrows(L45, ns45)
check("(1.31) the zone you're in is open, the others folded; the quest ready to hand in first, marked Turn in; steps with their counts",
      r == "zone:-  ELWYNN FOREST [2] | quest:2 A Threat Within [Turn in] | quest:6 Wolves Across the Border | step:Diseased Young Wolf slain [3/8] | zone:+  WESTFALL [2] | zone:+  DUSKWOOD [1]", r)
r = lua(L45, """local Q = NS.quests; local c = {}
for i = 1, Q.shownRows do local r = Q.rows[i]; if r.kind == 'quest' then local k = rawget(r.lvl, 'color'); table.insert(c, string.format('%.2f,%.2f,%.2f', k[1], k[2], k[3])) end end
local z = Q.rows[5]; local dots = 0; for _, t in ipairs(z.dots) do if t:IsShown() then dots = dots + 1 end end
return table.concat(c, ' '), dots, z.dots[1].rgba[1], z.dots[2].rgba[1]""", ns45)
check("(1.31) level colours for a level 60: both Elwynn quests grey; a folded zone keeps a dot per quest in its level's colour", r == ("0.62,0.62,0.62 0.62,0.62,0.62", 2, 0.62, 0.62), r)
r = lua(L45, """__units.player.level = 16; local Q = NS.quests; Q.fold = {}; Q.draw(); local z = Q.rows[5]; local a = rawget(Q.rows[2].lvl, 'color')[1]
return a, z.dots[1].rgba[1], z.dots[1].rgba[2], z.dots[2].rgba[2]""", ns45)
check("(1.31) at level 16: a level 2 quest is grey, a level 18 quest yellow, a level 15 quest yellow", r == (0.62, 1, 0.82, 0.82), r)
r = lua(L45, """local Q = NS.quests; Q.click(Q.rows[5]); local a = Q.rows[5].t:GetText(); Q.click(Q.rows[1])
local out = {}; for i = 1, Q.shownRows do table.insert(out, Q.rows[i].kind) end return a, table.concat(out, ',')""", ns45)
check("(1.31) clicking a zone opens it; clicking the open one folds it", r == ("-  WESTFALL", "zone,zone,quest,step,quest,step,step,zone"), r)
r = qrows(L45, ns45)
check("(1.31) Westfall open: the finished step ticked and dimmed, the one under way with its count",
      r == "zone:+  ELWYNN FOREST [2] | zone:-  WESTFALL [2] | quest:18 The Defias Brotherhood | step:Defias Messenger slain [0/1] | quest:15 Westfall Stew | step:Stringy Vulture Meat [3/3] | step:Goretusk Snout [1/3] | zone:+  DUSKWOOD [1]", r)
r = lua(L45, """local Q = NS.quests; local done, part = Q.rows[6], Q.rows[7]
return done.tick:IsShown(), done.box:IsShown(), rawget(done.t, 'color')[4] < 1, part.bar:IsShown(), part.box:IsShown()""", ns45)
check("(1.31) a finished step: tick, dimmed; a step under way: an empty box and a thin bar", r == (True, False, True, True, True), r)
r = lua(L45, """NS.set('questtracker', 'steps', 'hide'); local Q = NS.quests; local n = Q.shownRows; NS.set('questtracker', 'steps', 'dim')
NS.set('questtracker', 'levels', false); local a = rawget(Q.rows[3].lvl, 'color')[1]; NS.set('questtracker', 'levels', true)
return n, Q.shownRows, a == NS.kit.C.mute[1]""", ns45)
check("(1.31) Finished steps: Hide leaves the done step out; Level colours off greys the levels", r == (7, 8, True), r)
r = lua(L45, """local Q = NS.quests; Q.click(Q.rows[3]); __shift = true; Q.click(Q.rows[3]); __shift = false
return __opened[1], __links[1]""", ns45)
check("(1.31) clicking a quest opens it in the quest log; shift-click links it in chat", r == (5, "|cffffff00|Hquest:65|h[q]|h|r"), r)
r = lua(L45, """__fire('ZONE_CHANGED_NEW_AREA'); local Q = NS.quests; return Q.rows[1].t:GetText(), Q.rows[Q.shownRows].kind""", ns45)
check("(1.31) entering a new zone goes back to only the zone you're in open", r == ("-  ELWYNN FOREST", "zone"), r)
r = lua(L45, """__fire('PLAYER_REGEN_DISABLED'); local a = NS.quests.list:GetAlpha(); __fire('PLAYER_REGEN_ENABLED'); return a, NS.quests.list:GetAlpha(), NS.mover.realOf(NS.mover.byId.quests)[1] == NS.quests.list""", ns45)
check("(1.31) in a fight the list fades, back after; move-frames mode fades the list behind its preview", r == (0.3, 1, True), r)
r = lua(L45, "NS.ui.open('skins'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'questtracker' then return c.status, c.detail end end", ns45)
check("(1.31) the self-check passes and says the list is ours, from which calls", r[0] == "pass" and "by zone" in r[1] and "GetQuestLogTitle" in r[1], r)
L45b, ns45b = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {questtracker = {grouped = false}}, pos = {}}}}", before=QUESTLOG)
r = lua(L45b, "return NS.quests.mode, ObjectiveTrackerFrame:GetParent() == NS.hidden, ObjectiveTrackerFrame.points[1][2] == NS.quests.spot", ns45b)
check("(1.31) Group by zone off: the game's tracker on its card, as before", r == ("game", False, True), r)
r = lua(L22, "return NS.quests.mode, NS.quests.src", ns22)
check("(1.31) a client without a quest log to read keeps the game's tracker", r == ("game", False), r)
check("no errors from the quest tracker by zone", ns45.lastError is None and ns45b.lastError is None, (ns45.lastError, ns45b.lastError))

# ---------------------------------------------------------------- 46. 1.32: incoming heals, shields and boss frames
L46, ns46 = boot(saved="{schema = 2, setupDone = true}", before="""__inc = {player = 1200, party1 = 800}; __abs = {player = 500}
function UnitGetIncomingHeals(u) return __inc[u] end
function UnitGetTotalAbsorbs(u) return __abs[u] end
function UnitClassification(u) return __units[u] and __units[u].classification or 'normal' end""")
r = lua(L46, """local f = NS.uf.frames.player; __fire('UNIT_HEAL_PREDICTION', 'player')
local h, s = f.heal, f.shield
return rawget(h, '_val'), rawget(h, '_max'), rawget(s, '_val'), h.points[1][2] == f.health:GetStatusBarTexture(), s.points[1][2] == h:GetStatusBarTexture(), h:IsShown(), NS.lastError""", ns46)
check("(1.32) incoming heals and shields on the player's bar: right after the health, then after the heal, at the bar's own scale", r == (1200, 5000, 500, True, True, True, None), r)
r = lua(L46, """local p = NS.party.frames.party1; UF = NS.uf; NS.uf.predict(p); local a = rawget(p.heal, '_val'); local t = NS.uf.frames.target; NS.uf.predict(t)
return a, rawget(p.shield, '_val'), rawget(t.heal, '_val')""", ns46)
check("(1.32) party frames show them too; nothing incoming draws nothing", r == (800, 0, 0), r)
r = lua(L46, """__inc.player = __secret(900); local f = NS.uf.frames.player; __fire('UNIT_HEAL_PREDICTION', 'player'); local v = rawget(f.heal, '_val')
return issecretvalue(v), NS.lastError""", ns46)
check("(1.32) a heal amount the game hides in a fight still goes straight to the bar", r == (True, None), r)
r = lua(L46, """NS.set('unitframes', 'heals', false); local f = NS.uf.frames.player; local a, b = f.heal:IsShown(), f.shield:IsShown(); NS.set('unitframes', 'heals', true)
return a, b, f.heal:IsShown()""", ns46)
check("(1.32) Incoming heals and shields off hides both bands", r == (False, False, True), r)
r = lua(L46, """local U = NS.uf; local n = 0; for _ in ipairs(U.bossFrames) do n = n + 1 end
local f = U.bossFrames[1]; local p2 = U.bossFrames[2].points[1]
return n, NS.mover.byId.bosses ~= nil, __watched[f] == true, f.bcast ~= nil, p2[2] == U.bossHolder, p2[5] < -36, U.bossHolder.points ~= nil""", ns46)
check("(1.32) five boss frames in one block that moves as one, shown by the game's unit watch, each with a cast bar", r == (5, True, True, True, True, True, True), r)
r = lua(L46, """__units.boss1 = {name = 'Bandalar, Summit Guardian', level = -1, hp = 630000, hpMax = 1000000, pp = 0, ppMax = 0, reaction = 2, classification = 'worldboss'}
__fire('INSTANCE_ENCOUNTER_ENGAGE_UNIT'); local f = NS.uf.bossFrames[1]; return f.name:GetText(), f.info:GetText(), rawget(f.health, '_val'), f.power:IsShown()""", ns46)
check("(1.32) a boss in an encounter: its name, Boss and its health on the first frame", r == ("Bandalar, Summit Guardian", "Boss", 630000, False), r)
r = lua(L46, """local U = NS.uf; local w = U.bossFrames[1]:GetWidth(); NS.set('unitframes', 'bossSize', 'L'); local w2 = U.bossFrames[1]:GetWidth()
NS.set('unitframes', 'bosses', false); local off = __watched[U.bossFrames[1]]; NS.set('unitframes', 'bosses', true)
return w, w2, off ~= true, __watched[U.bossFrames[1]] == true, NS.lastError""", ns46)
check("(1.32) Size makes them bigger; Boss frames off stops them showing", r == (210, 240, True, True, None), r)
r = lua(L46, "local out = {}; for k, p in pairs(NS.PRESETS) do table.insert(out, p.pos.bosses and 'y' or 'n') end return table.concat(out)", ns46)
check("(1.32) every layout has a place for the boss frames", r == "yyy", r)
check("no errors from heals, shields and boss frames", ns46.lastError is None, ns46.lastError)

# ---------------------------------------------------------------- 47. 1.33: nameplates that sort the pack
L47, ns47 = boot(saved="{schema = 2, setupDone = true}", before="""function UnitClassification(u) return __units[u] and __units[u].classification or 'normal' end""")
r = lua(L47, """local NP = NS.plates; local f = NP.byUnit.nameplate1; local a = f:GetScale()
local old = __units.target; __units.target = __units.nameplate1; __fire('PLAYER_TARGET_CHANGED'); local b = f:GetScale()
NS.set('nameplates', 'targetSize', 140); local c = f:GetScale(); NS.set('nameplates', 'targetSize', 125); __units.target = old; __fire('PLAYER_TARGET_CHANGED')
return a, b, c, f:GetScale()""", ns47)
check("(1.33) your target's plate is 25% bigger by default; Target size changes it; back to normal when it isn't your target", r == (1, 1.25, 1.4, 1), r)
r = lua(L47, """__castUnit = 'nameplate1'; __cast = {'Fireball', 'Fireball', 135812, 999000, 1002000}; __fire('UNIT_SPELLCAST_START', 'nameplate1')
local f = NS.plates.byUnit.nameplate1; local a, lv = f:GetScale(), f:GetFrameLevel() - f.level
__cast = nil; __fire('UNIT_SPELLCAST_STOP', 'nameplate1'); local b = f:GetScale()
NS.set('nameplates', 'growCast', false); __cast = {'Fireball', 'Fireball', 135812, 999000, 1002000}; __fire('UNIT_SPELLCAST_START', 'nameplate1'); local c = f:GetScale()
__cast = nil; __fire('UNIT_SPELLCAST_STOP', 'nameplate1'); NS.set('nameplates', 'growCast', true)
return a, lv, b, c""", ns47)
check("(1.33) a casting plate grows 15% and comes forward; back when the cast ends; Grow while casting off keeps it still", r == (1.15, 10, 1, 1), r)
r = lua(L47, """__units.player.class = {'Priest', 'PRIEST'}; __auras.nameplate1.HELPFUL = {{icon = 135987, applications = 0, dispelName = 'Magic', duration = 30, expirationTime = 1020, auraInstanceID = 31}}
__fire('UNIT_AURA', 'nameplate1'); local f = NS.plates.byUnit.nameplate1; local a, g = f.purge.shown, f.glow.shown
NS.set('nameplates', 'purge', false); local b = f.purge.shown; NS.set('nameplates', 'purge', true)
__units.player.class = {'Warrior', 'WARRIOR'}; __fire('UNIT_AURA', 'nameplate1'); local c = f.purge.shown
__auras.nameplate1.HELPFUL = {}; __fire('UNIT_AURA', 'nameplate1')
return a, g, b, c, f.glow.shown""", ns47)
check("(1.33) a magic buff a priest can purge shows beside the plate and the plate glows; off, or a class that can't, shows nothing", r == (True, True, False, False, False), r)
r = lua(L47, """local a1 = __auras.nameplate1.HARMFUL[1]; a1.expirationTime = 1003; __fire('UNIT_AURA', 'nameplate1')
local f = NS.plates.byUnit.nameplate1; local b = f.debuffs[1]; local G = NS.kit.C.gold or {1, 0.82, 0}; local e = b.edge.rgba
local warn = b.warn and math.abs(e[1] - G[1]) < 0.01
NS.set('nameplates', 'refresh', 20); local off20 = b.warn; NS.set('nameplates', 'refresh', 30); a1.expirationTime = 1010; __fire('UNIT_AURA', 'nameplate1')
return warn, off20, b.warn""", ns47)
check("(1.33) a debuff with 25% left pulses in gold at 30%, not at 20%; renewed, it stops", r == (True, False, False), r)
r = lua(L47, """local f = NS.plates.byUnit.nameplate1; local b = f.debuffs[1]; local up = b.points[1][1]
NS.set('nameplates', 'auraPlace', 'below'); local dn = b.points[1][1]; NS.set('nameplates', 'auraPlace', 'above')
return up, dn""", ns47)
check("(1.33) Aura place puts your debuffs above the name or under the plate", r == ("BOTTOMLEFT", "TOPLEFT"), r)
r = lua(L47, """local u = __units.nameplate1; u.ppMax = 2000; u.classification = 'elite'; __fire('UNIT_CLASSIFICATION_CHANGED', 'nameplate1')
local f = NS.plates.byUnit.nameplate1; local c = f.name.color; local e = f.body.edge.rgba; local G = NS.kit.C.gold or {1, 0.82, 0}
local a = string.format('%.2f %.2f %.2f', c[1], c[2], c[3]); local eg = math.abs(e[1] - G[1]) < 0.01 and math.abs(e[2] - G[2]) < 0.01
NS.set('nameplates', 'kinds', false); local c2 = f.name.color; local b = c2[1] == 1 and c2[3] == 1; NS.set('nameplates', 'kinds', true)
u.ppMax = 0; u.classification = nil; __fire('UNIT_CLASSIFICATION_CHANGED', 'nameplate1')
return a, eg, b""", ns47)
check("(1.33) a creature with mana gets a violet name, an elite a gold edge; Casters and elites off puts both back", r == ("0.72 0.55 1.00", True, True), r)
r = lua(L47, "__auras.nameplate1.HELPFUL = {{icon = 1, dispelName = __secret('Magic'), duration = __secret(5), expirationTime = __secret(9), auraInstanceID = 41}}; __units.player.class = {'Priest', 'PRIEST'}; __fire('UNIT_AURA', 'nameplate1'); __auras.nameplate1.HELPFUL = {}; return NS.lastError", ns47)
check("(1.33) a buff whose kind the game hides in a fight is skipped without errors", r is None, r)
check("no errors from the nameplates' new looks", ns47.lastError is None, ns47.lastError)

# ---------------------------------------------------------------- 45. 1.33.1: the zone name over the map, coordinates
r = lua(L5, """local MM = NS.minimap; local h = MM.holder; Minimap:SetFrameLevel(4); MM.apply()
local fs = UIParent:CreateFontString(); fs:SetText("51.2, 65.6")
local ok = MM.looksLikeCoords("51.2, 65.6"), MM.looksLikeCoords("Orgrimmar")
return h.top:GetFrameLevel() > Minimap:GetFrameLevel(), h.zone:GetParent() == h.top, ok, NS.LK.ticks['bui minimap coords'] ~= nil, NS.lastError""", ns5)
check("(1.33.1) the minimap's zone name sits on a layer over the map, coordinates update, and only coordinate-like text is taken for the game's", r == (True, True, True, True, None), r)

# ---------------------------------------------------------------- 46. 1.33.2: the character window fades pictures only
L46, ns46 = boot(saved="{schema = 2, setupDone = true}", before="""CharacterFrameInsetRightBg = CreateFrame('Frame', 'CharacterFrameInsetRightBg', CharacterFrame)
CharacterFramePortrait = CharacterFrame:CreateTexture()""")
r = lua(L46, "return CharacterFrameInsetRightBg:GetAlpha(), CharacterFramePortrait:GetAlpha(), NS.lastError", ns46)
check("(1.33.2) a named piece of the character window that's a frame (it may hold the stats) is never faded; pictures still are", r == (1, 0, None), r)

# ---------------------------------------------------------------- 48. 1.34: pinning frames and hide rules
L48, ns48 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L48, """local MV = NS.mover; local ok = MV.pin('target', 'player', 'RIGHT'); local t, pl = NS.uf.frames.target, NS.uf.frames.player
local pt = t.points[1]; local p = NS.profile().pos.target
return ok, p.to, p.side, pt[1], pt[2] == pl, pt[3], pt[4]""", ns48)
check("(1.34) Pin to hangs the target frame on the player frame's right, a small gap apart", r == (True, "player", "RIGHT", "LEFT", True, "RIGHT", 6), r)
r = lua(L48, """local MV = NS.mover; MV.save('player', -200, -100); local t, pl = NS.uf.frames.target, NS.uf.frames.player
local a = t.points[1][2] == pl; local loop = MV.pin('player', 'target', 'LEFT'); local p = NS.profile().pos.player
return a, loop, p.to == nil""", ns48)
check("(1.34) moving the player frame leaves the target pinned to it; pinning back the other way (a loop) is refused", r == (True, False, True), r)
r = lua(L48, """local MV = NS.mover; MV.unlock(); local b = MV.byId.target.box; MV.select(MV.byId.target)
local txt = MV.card.nudge and true or false
local key = b:GetScript('OnKeyDown'); key(b, 'RIGHT'); key(b, 'UP'); local p = NS.profile().pos.target
local t = NS.uf.frames.target.points[1]
return txt, p.to, p[3], p[4], t[4], t[5]""", ns48)
check("(1.34) its card shows the pin; the arrow keys move the gap and keep the pin", r == (True, "player", 7, 1, 7, 1), r)
r = lua(L48, """local MV = NS.mover; MV.pin('tot', 'target', 'BOTTOM'); local tw = NS.uf.frames.target:GetWidth(); local a = NS.uf.frames.tot:GetWidth()
MV.match('tot', 'w'); local b = NS.uf.frames.tot:GetWidth(); NS.undo.undo(); local c = NS.uf.frames.tot:GetWidth()
return a ~= tw, b == tw, c == a""", ns48)
check("(1.34) Match makes the target of target as wide as the frame it's pinned to; Undo puts it back", r == (True, True, True), r)
r = lua(L48, """local s = NS.profiles.export(); local ok = NS.profiles.import(s); local p = NS.profile().pos
return ok, p.target and p.target.to, p.tot and p.tot.side""", ns48)
check("(1.34) a shared profile keeps its pins", r == (True, "player", "BOTTOM"), r)
r = lua(L48, """local MV = NS.mover; MV.save('target', 50, 60); local p = NS.profile().pos.target; local t = NS.uf.frames.target.points[1]
NS.profile().pos.focus = {'LEFT', 'RIGHT', 6, 0, to = 'nothing', side = 'RIGHT'}; MV.place('focus'); local f = NS.uf.frames.focus.points[1]
MV.lock(); return p.to, t[2] == UIParent, f[2] == UIParent, NS.lastError""", ns48)
check("(1.34) dragging a pinned frame unpins it; a pin to a frame that isn't there falls back to the layout", r == (None, True, True, None), r)
r = lua(L48, """local FD = NS.fader; local bar; for _, e in ipairs(FD.list) do if e.frame == NS.bars.bars.bar1.holder then bar = e end end
local a = FD.want(bar); IsMounted = function() return true end; local b = FD.want(bar); local tk = NS.LK.ticks['bui-fade'] ~= nil
__mouseOver[bar.frame] = true; local c = FD.want(bar); __mouseOver[bar.frame] = nil
NS.set('actionbars', 'hide', 0); local d = FD.want(bar); NS.set('actionbars', 'hide', 1); IsMounted = nil
return a, b, tk, c, d""", ns48)
check("(1.34) the action bars hide when mounted out of the box; mouse over brings them back; Also hide off keeps them", r == (1, 0, True, 1, 1), r)
r = lua(L48, """local FD = NS.fader; local pe; for _, e in ipairs(FD.list) do if e.frame == NS.uf.frames.player then pe = e end end
NS.set('unitframes', 'hide', 2 + 8); IsResting = function() return true end; local a = FD.want(pe); IsResting = nil
__instance = nil; local b = FD.want(pe); __instance = 'party'; local c = FD.want(pe); __instance = nil; NS.set('unitframes', 'hide', 0)
return a, b, c""", ns48)
check("(1.34) Resting and Outside instances hide the player frame together; inside a dungeon it shows", r == (0, 0, 1), r)
r = lua(L48, """local FD, f = NS.fader, NS.uf.frames.player
local old = IsMounted
IsMounted = function() return true end
local mods = {"unitframes","party","minimap","questtracker","reminders"}
for _, mod in ipairs(mods) do NS.set(mod,"hide",1) end
FD.snap()
NS.uf.portraitUpdate(f)
local a = {f:GetAlpha(), f.port.model:IsShown(), NS.uf.frames.target:GetAlpha(),
 NS.minimap.holder:GetAlpha(), NS.quests.shown():GetAlpha(), NS.reminders.frame:GetAlpha()}
__mouseOver[f] = true; FD.snap(); local back = f.port.model:IsShown()
__mouseOver[f] = nil
NS.set("unitframes","portrait","2d")
for _, mod in ipairs(mods) do NS.set(mod,"hide",0) end
FD.snap(); IsMounted = old
return a[1],a[2],a[3],a[4],a[5],a[6],back,f.port.model:IsShown(),NS.quests.shown():GetAlpha()""",ns48)
check("Mounted hides the 3D model through portrait refresh and reveals it only in 3D mode",r == (0,False,0,0,0,0,True,False,1),r)
r = lua(L48, """NS.ui.open('actionbars'); local fail = NS.ui.pages.actionbars.failed
local ok1 = NS.profiles.fits and true; return fail, NS.selfCheck.run().counts.fail""", ns48)
check("(1.34) the pages with Also hide build and the self-check passes", r == (None, 0), r)
check("no errors from pinning and hide rules", ns48.lastError is None, ns48.lastError)

# ---------------------------------------------------------------- 49. 1.35: my own bar colours, experience and reputation, the Hunter's pet
L49, ns49 = boot(saved="{schema = 2, setupDone = true}", before="""__xp = {cur = 6200, max = 10000, rest = 1800}
function UnitXP() return __xp.cur end
function UnitXPMax() return __xp.max end
function GetXPExhaustion() return __xp.rest end
__fac = {'Cenarion Circle', 5, 3000, 9000, 5640}
function GetWatchedFactionInfo() if __fac then return unpack(__fac) end end
FACTION_STANDING_LABEL5 = 'Friendly'
FACTION_BAR_COLORS = {[5] = {r = 0, g = 0.6, b = 0.1}}
__happy = 3
function GetPetHappiness() return __happy, ({75, 100, 125})[__happy] end
function UnitClassification(u) return 'normal' end
__units.player.level = 42""")
r = lua(L49, """local f = NS.uf.frames.player; NS.set('unitframes', 'color', 'own'); local h = f.health:GetStatusBarTexture()
local g = rawget(h, 'grad') or rawget(h, '_grad'); local own = NS.uf.swatch('health')
local p = f.power:GetStatusBarTexture(); local pg = rawget(p, 'grad') or rawget(p, '_grad')
NS.set('unitframes', 'color', 'class'); return g ~= nil, pg ~= nil, own[1], NS.lastError""", ns49)
check("(1.35) My own: health and mana bars run from one swatch to the other", r == (True, True, 0.36, None), r)
r = lua(L49, """local all = {health = {1, 0, 0, 0, 0, 1}}; NS.set('unitframes', 'swatches', all); local a = NS.uf.swatch('health'); local b = NS.uf.swatch('mana')
local s = NS.profiles.export(); local ok = NS.profiles.import(s); local c = NS.get('unitframes', 'swatches')
return a[1], a[6], b[1], ok, c and c.health and c.health[1]""", ns49)
check("(1.35) a swatch picked is saved per bar (the others keep theirs) and goes with a shared profile", r == (1, 1, 0.35, True, 1), r)
r = lua(L49, """NS.ui.open('unitframes'); local fail = NS.ui.pages.unitframes.failed
local picked; ColorPickerFrame = {SetupColorPickerAndShow = function(self, info) picked = info end, GetColorRGB = function() return 0.2, 0.4, 0.6 end}
NS.options.pickColour(1, 1, 1, function(r, g, b) picked.got = {r, g, b} end); picked.swatchFunc()
return fail, picked.r, picked.got[2]""", ns49)
check("(1.35) the Unit frames page builds with the swatches; a swatch opens the game's colour picker and follows it", r == (None, 1, 0.4), r)
r = lua(L49, """local d = NS.SETTING["unitframes.swatches"]
local _, c = NS.options.control(UIParent, NS.kit, d, 0, 0, 300)
local old = ColorPickerFrame
ColorPickerFrame = {SetupColorPickerAndShow = function(self, info) info.swatchFunc() end,
 GetColorRGB = function() return 0.25, 0.5, 0.75 end}
NS.set("unitframes","color","class")
c.parts[2].scripts.OnClick(c.parts[2])
ColorPickerFrame = old
return not d.more, #c.parts, NS.uf.own(), NS.uf.swatch("health")[6]""", ns49)
check("Six visible swatches activate My own and edit the selected end", r == (True,6,True,0.75),r)
r=lua(L14, """local NP=NS.plates
local f=NP.byUnit.nameplate1
local old=UnitName
local hidden=__secret("Enemy")
UnitName=function() return hidden end
NP.identity(f)
local passed=f.name:GetText()==hidden
UnitName=old
function UnitClassification(u) return __units[u].classification end
local ranks={}
for _,kind in ipairs({"elite","rare","rareelite","normal"}) do
 __units.nameplate1.classification=kind
 NP.kind(f)
 table.insert(ranks,f.rank:GetText())
end
return passed,table.concat(ranks,","),f.rank:IsShown()""",ns14)
check("Restricted enemy names go to the label and rank symbols clear on reuse",r==(True,"+,*,*+,",False),r)
r=lua(L31, """local m=NS.minimap
local sun=CreateFrame("Frame",nil,MinimapCluster)
MinimapCluster.DielFrame=sun
local wrapper=CreateFrame("Frame",nil,MinimapCluster)
MinimapCluster.MinimapContainer=wrapper
function wrapper:IsMouseEnabled() return true end
function wrapper:EnableMouse(v) self.mouse=v end
local pin=CreateFrame("Button",nil,Minimap)
pin:SetScript("OnEnter",function() return "quest" end)
function sun:IsMouseEnabled() return true end
function sun:EnableMouse(v) self.click=v end
m.clearOverlay()
assert(wrapper.mouse==false and pin:GetScript("OnEnter")()=="quest")
return sun:GetAlpha(),sun.click,GameTimeFrame:GetParent()==m.holder""",ns31)
check("Late day/night indicator yields hover and keeps the calendar",r==(0,False,True),r)
r=lua(L17, """local b=CreateFrame("Button",nil,CharacterFrame)
b:SetSize(32,32)
NS.skins.miniButton({backs={}},b,"testClose","x")
return b.buiCard:GetWidth(),b.buiCard:GetHeight(),b:GetWidth(),b.buiCard.glyph.points[1][2]==b.buiCard""",ns17)
check("Close glyph centred in its inset square with original click area",r==(20,20,32,True),r)
Ltrack, nstrack = boot(saved="{schema=2,setupDone=true}",before="""
StatusTrackingBarInfo={BarsEnum={Experience=4, Reputation=1, Honor=2}}
StatusTrackingBarManager=CreateFrame("Frame",nil,UIParent)
function makeTracking(name, index)
 local f=CreateFrame("Frame",name,StatusTrackingBarManager)
 f.shownBarIndex=index
 function f:UpdateShownState() self:SetShown(self.shownBarIndex~=0) end
 f:UpdateShownState()
 return f
end
MainStatusTrackingBarContainer=makeTracking("MainStatusTrackingBarContainer",4)
__units.player.level=1
""")
r = lua(Ltrack, """local X=NS.bars.xp
local first=MainStatusTrackingBarContainer
local initial=not first:IsShown() and X.frames.xp:IsShown() and first:GetParent()==StatusTrackingBarManager
SecondaryStatusTrackingBarContainer=makeTracking("SecondaryStatusTrackingBarContainer",1)
local second=SecondaryStatusTrackingBarContainer
__fire("ADDON_LOADED","Blizzard_StatusTrackingBar")
local joined=not second:IsShown()
NS.mover.unlock(); first:UpdateShownState(); local moving=not first:IsShown(); NS.mover.lock()
first.shownBarIndex=2; first:UpdateShownState()
local honor=first:IsShown()
second.shownBarIndex=4; second:UpdateShownState(); __fire("PLAYER_LEVEL_UP",2)
local swapped=not second:IsShown()
NS.set("actionbars","xp",false); second:UpdateShownState()
local off=not second:IsShown() and not X.frames.xp:IsShown()
NS.modules.actionbars.disable()
return initial,joined,moving,honor,swapped,off,second:IsShown()""",nstrack)
check("One XP strip at login, in move mode and after slot changes. Honor and module restoration work.",r==(True,)*7,r)
r = lua(L49, """local X = NS.bars.xp; local f, rp = X.frames.xp, X.frames.rep; X.update()
f:GetScript('OnEnter')(f); local t = f.text:GetText() .. ' | ' .. f.right:GetText(); local tipShown = f.tip.shown; f:GetScript('OnLeave')(f)
return f.shown, f.kind, rawget(f.bar, '_val'), rawget(f.rested, '_val'), t, tipShown, f.tip.shown, f:GetWidth() == NS.bars.width(NS.bars.byId.bar1)""", ns49)
check("(1.35) the experience strip: 62% with 18% rested past it, its words only under the mouse, the main bar's width", r == (True, "xp", 6200, 8000, "Level 42 | 62% · 18% rested · 3800 to go", True, False, True), r)
r = lua(L49, """local X = NS.bars.xp; local rp = X.frames.rep; X.update(); local t = rp.text:GetText(); local v = rawget(rp.bar, '_val'); local mx = rawget(rp.bar, '_max')
local c = rp.bar:GetStatusBarTexture(); return rp.shown, rp.kind, t, v, mx""", ns49)
check("(1.35) the reputation strip: the faction you watch, its standing, how far through it", r == (True, "rep", "Cenarion Circle, Friendly", 2640, 6000), r)
r = lua(L49, """local X = NS.bars.xp; local x, rp = X.frames.xp, X.frames.rep
local y1 = NS.presetPos('rep')[4]; local top1 = NS.bars.top()
GetMaxPlayerLevel = function() return 60 end; __units.player.level = 60; X.update(); local a, b = x.kind, rp.shown
__units.player.level = 42; GetMaxPlayerLevel = function() return 70 end; X.update()
NS.set('actionbars', 'xp', false); local y2 = NS.presetPos('rep')[4]; local c = x.shown; NS.set('actionbars', 'xp', true)
return a, b, c, y2 < y1, top1 > NS.bars.barsTop()""", ns49)
check("(1.35) at the top level reputation takes the experience strip's place; Experience bar off moves reputation down; the bars above make room", r == ("rep", False, False, True, True), r)
r = lua(L49, """__units.player.class = {'Hunter', 'HUNTER'}; __units.pet = {name = 'Broken Tooth', level = 58, hp = 900, hpMax = 1000, pp = 80, ppMax = 100}
local f = NS.uf.frames.pet; NS.uf.update(f); local a = f.happy.shown and f.happy:GetText()
__happy = 1; __fire('UNIT_HAPPINESS', 'pet'); local b = f.happy:GetText(); local k = f.alertKind
__happy = 3; __fire('UNIT_HAPPINESS', 'pet'); local k2 = f.alertKind
__units.player.class = {'Paladin', 'PALADIN'}; NS.uf.update(f)
return a, b, k, k2, f.happy.shown""", ns49)
check("(1.35) a Hunter's pet frame says how the pet feels and its damage; unhappy glows like an alert; other classes show nothing", r == ("Happy  125%", "Unhappy  75%", "unhappy", False, False), r)
check("no errors from bar colours, experience and the pet", ns49.lastError is None, ns49.lastError)

# ---------------------------------------------------------------- 50. 1.36: cursor ring, friends list, raid tools
L50, ns50 = boot(saved="{schema = 2, setupDone = true}", before="""__cursor = {400, 300}
function GetCursorPosition() return __cursor[1], __cursor[2] end
__gcd = {startTime = 999.5, duration = 1.5}
C_Spell = C_Spell or {}; C_Spell.GetSpellCooldown = function(id) if id == 61304 then return __gcd end end
__lead = true
function UnitIsGroupLeader(u) return u == 'player' and __lead end
function UnitIsGroupAssistant(u) return false end
__said = {}
function SendChatMessage(msg, ch) table.insert(__said, ch .. ':' .. msg) end
__marked = {}
function SetRaidTarget(u, i) __marked[u] = i end
__ready = 0
function DoReadyCheck() __ready = __ready + 1 end
__friends = {{className = 'Mage', connected = true, afk = false, dnd = false}, {className = 'Rogue', connected = true, dnd = true}}
C_FriendList = {GetFriendInfoByIndex = function(i) return __friends[i] end}
LOCALIZED_CLASS_NAMES_MALE = {MAGE = 'Mage', ROGUE = 'Rogue'}
RAID_CLASS_COLORS.MAGE = {r = 0.25, g = 0.78, b = 0.92}; RAID_CLASS_COLORS.ROGUE = {r = 1, g = 0.96, b = 0.41}
function FriendsFrame_UpdateFriendButton(b) end
FriendsFrame = CreateFrame('Frame', 'FriendsFrame', UIParent)""")
r = lua(L50, """local R = NS.reminders; local a = R.ring == nil or not R.ring.shown
NS.set('reminders', 'cursor', 'always'); local f = R.ring; local p = f.points[1]
__fire('SPELL_UPDATE_COOLDOWN'); local cd = rawget(f.cd, '_cd')
NS.set('reminders', 'cursor', 'combat'); local b = f.shown; __combat = true; __fire('PLAYER_REGEN_DISABLED'); local c = f.shown; __combat = false; __fire('PLAYER_REGEN_ENABLED')
NS.set('reminders', 'cursor', 'off')
return a, p[2] == UIParent, p[4], p[5], cd and cd[2], b, c, f.shown""", ns50)
check("(1.36) the cursor ring: off by default; Always follows the pointer and fills with the global cooldown; In combat shows only in a fight", r == (True, True, 400, 300, 1.5, False, True, False), r)
r = lua(L50, """local R = NS.raid; local t = R.tools; local a = t.shown
__click(t.marks[8], 'LeftButton'); local m = __marked.target
__click(t.marks[8], 'RightButton'); local m2 = __marked.target
t.ready:GetScript('OnClick')(t.ready)
__lead = false; __fire('GROUP_ROSTER_UPDATE'); local b = t.shown; __lead = true; __fire('GROUP_ROSTER_UPDATE')
NS.set('raid', 'tools', false); local c = t.shown; local gm = CompactRaidFrameManager:GetParent() == UIParent; NS.set('raid', 'tools', true)
return a, m, m2, __ready, b, c, gm, NS.mover.byId.raidtools ~= nil""", ns50)
check("(1.38) the raid tools show in any group: a marker click marks your target, right-click clears it; Ready check; off gives the game's raid manager back", r == (True, 8, 0, 1, True, False, True, True), r)
r = lua(L50, """local R = NS.raid; local t = R.tools; local a = t.panel.shown
__click(t); local b = t.panel.shown; local arrow = t.arrow:GetText()
__polls = 0; function InitiateRolePoll() __polls = __polls + 1 end; R.toolsState(); t.role:GetScript('OnClick')(t.role)
__lead = false; __fire('GROUP_ROSTER_UPDATE'); local ra, en = t.ready:GetAlpha(), t.marks[1]:GetAlpha(); __lead = true; __fire('GROUP_ROSTER_UPDATE')
__left = 0; C_PartyInfo = C_PartyInfo or {}; local old = C_PartyInfo.LeaveParty; C_PartyInfo.LeaveParty = function() __left = __left + 1 end
t.leave:GetScript('OnClick')(t.leave); C_PartyInfo.LeaveParty = old
__click(t)
return a, b, arrow, __polls, ra, en, __left, t.panel.shown""", ns50)
check("(1.38) the Raid tools tab pops the panel out and back; Role check; checks grey out when you don't lead (markers stay in a party); Leave group", r == (False, True, "-", 1, 0.45, 1, 1, False), r)
r = lua(L50, """local R = NS.raid; R.pull(); local a = __said[1]; for i = 1, 10 do NS.LK.ticks['bui pull'].fn() end
local last = __said[#__said]; local n = #__said
R.pull(); R.pull(); local cancel = __said[#__said]
return a, last, n, cancel, R.counting""", ns50)
check("(1.36) Pull in 10 counts down in group chat (10, then 5 to 1, Pull!); a second click cancels", r == ("PARTY:Pull in 10", "PARTY:Pull!", 7, "PARTY:Pull cancelled", False), r)
r = lua(L50, """local S = NS.skins; local hooked = S.friendsHooked
local b = CreateFrame('Button', nil, FriendsFrame); b.id = 1; b.name = b:CreateFontString(); S.friendRow(b)
local c = b.name.color; local d = b.buiDot.rgba
local b2 = CreateFrame('Button', nil, FriendsFrame); b2.id = 2; b2.name = b2:CreateFontString(); S.friendRow(b2)
return hooked, string.format('%.2f', c[1]), d[1], b2.buiDot.rgba[1], S.done.FriendsFrame ~= nil""", ns50)
check("(1.36) the friends list gets its card; a friend's name in their class colour with a green dot, red when busy", r == (True, "0.25", 0.35, 0.95, True), r)
r = lua(L50, """local t = NS.raid.tools; t:GetScript('OnDragStart')(t); t:ClearAllPoints(); t:SetPoint('CENTER', UIParent, 'CENTER', 200, -100)
t:GetScript('OnDragStop')(t); local p = NS.profile().pos.raidtools; local open = t.panel.shown
__click(t); local after = t.panel.shown; __click(t); local again = t.panel.shown; __click(t)
return p[1], p[3], p[4], open, after, again""", ns50)
check("(1.38.3) drag the Raid tools tab to move it: its place is saved; the click that ends a drag doesn't open the panel", r == ("CENTER", 200, -100, False, False, True), r)
r = lua(L50, """local R = NS.raid; local t = R.tools; __cleared = 0; function RemoveRaidTargets() __cleared = __cleared + 1 end
__click(t.clear); local secure = t.clear._template
for i, b in ipairs(t.marks) do if b._template ~= 'SecureActionButtonTemplate' or b:GetScript('OnClick') or b:GetAttribute('marker') ~= i then secure = i end end
local rc, cd = 0, 0
local a = CreateFrame('Button', 'CompactRaidFrameManagerDisplayFrameInitiateReadyCheck', UIParent); a:SetScript('OnClick', function() rc = rc + 1 end)
local c = CreateFrame('Button', 'CompactRaidFrameManagerDisplayFrameCountdown', UIParent); c:SetScript('OnClick', function() cd = cd + 1 end)
local n = R.makeTools(); R.toolsState(); __click(n.ready); __click(n.pull); __click(n.pull, 'RightButton')
local own = n.ready:GetScript('OnClick') == nil and n.pull:GetScript('OnClick') == nil
R.tools = t; NS.mover.byId.raidtools.frame = t
return __cleared, secure, rc, cd, __macro, own""", ns50)
check("(1.72.1) no blocked calls: target markers and Clear marks are secure buttons; Ready check and Pull in 10 click the game's own buttons, right-click cancels the pull", r == (1, "SecureActionButtonTemplate", 1, 1, "/countdown 0", True), r)
r = lua(L50, """function PlaceRaidMarker() end
local R = NS.raid; local t = R.tools; R.toolsState(); local out = {}
for i, b in ipairs(t.floor) do out[i] = b:GetAttribute('marker') end
local b, c = t.floor[8], t.clearFloor
return table.concat(out, ' '), b._template, b:GetAttribute('*type*'), b:GetAttribute('*action1'), b:GetAttribute('*action2'), c:GetAttribute('*action*'), c:GetAttribute('marker'), b:IsEnabled(), c:IsEnabled()""", ns50)
check("(1.72) floor markers: secure buttons in the target markers' order with the game's floor numbers; click places, right-click takes off; Clear floor clears all", r == ("5 6 3 2 7 1 4 8", "SecureActionButtonTemplate", "worldmarker", "set", "clear", "clear", None, True, True), r)
r = lua(L50, """local R = NS.raid; local t = R.tools; local old = IsInRaid; IsInRaid = function() return true end
__lead = false; R.toolsState(); local a, why = t.floor[1]:IsEnabled(), t.floor[1].why
__lead = true; R.toolsState(); local b = t.floor[1]:IsEnabled(); IsInRaid = old
local place = PlaceRaidMarker; PlaceRaidMarker = nil; R.toolsState(); local c = t.floor[1]:IsEnabled(); PlaceRaidMarker = place; R.toolsState()
return a, why, b, c""", ns50)
check("(1.72) floor markers grey out in a raid without lead or assist, and on a client without them", r == (False, "Needs raid lead or assist", True, False), r)
r = lua(L50, """local R = NS.raid; local t = R.tools; local was = t.panel.shown
t:GetScript('OnDragStart')(t); __fire('PLAYER_REGEN_DISABLED'); local moving = t._moving; __combat = true; __runTimers()
__click(t); local open, arrow = t.panel.shown, t.arrow:GetText(); __lead = false; __fire('GROUP_ROSTER_UPDATE'); local kept = t.floor[1]:IsEnabled()
NS.set('raid', 'tools', false); local still = t.shown
__combat = false; __fire('PLAYER_REGEN_ENABLED'); local gone = t.shown; NS.set('raid', 'tools', true); __lead = true; __fire('GROUP_ROSTER_UPDATE')
return was, moving, open, arrow, kept, still, gone, t.shown, t.panel.shown""", ns50)
check("(1.72) a fight ends a drag; the panel still opens in combat; the tab and the floor buttons change only once it ends", r == (False, False, True, "-", True, True, False, True, False), r)
r = lua(L50, """local f = NS.uf.frames.target; local cell
f:Show(); __marks.target = 8; __fire('RAID_TARGET_UPDATE'); local a = f.mark:IsShown()
__marks.target = nil; __fire('RAID_TARGET_UPDATE'); local b = f.mark:IsShown()
__marks.target = __secret(8); __fire('RAID_TARGET_UPDATE'); local c = f.mark:IsShown(); cell = f.mark:GetText():match('Icon_%d')
__marks.target = nil; NS.uf.update(f); local d = f.mark:IsShown()
local p = {unit = 'target', mark = f.mark, mate = false, nameOnly = false}
__marks.target = __secret(8); NS.plates.marker(p); local e = f.mark:IsShown(); __marks.target = nil; NS.uf.update(f)
return a, b, c, cell, d, e""", ns50)
check("(1.73) a unit's target marker shows on its frame and plate, also when the game hides the marker's number; no marker hides it", r == (True, False, True, "Icon_8", False, True), r)
check("no errors from the cursor ring, raid tools and friends list", ns50.lastError is None, ns50.lastError)

# ---------------------------------------------------------------- 51. 1.36.1: critique fixes (bag sidebar, city plates, tooltip beside the bags)
L51, ns51 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L51, """OpenAllBags(); local w = NS.bags.win.bags; NS.bags.sideSync(w); local r1 = w.sideRows[1]; local t = NS.kit.C.text; local L = NS.kit.C.line
local c = r1.t.color; local bg = r1.bg.rgba or {}
return r1.bg.shown, math.abs(c[1] - t[1]) < 0.01 and math.abs(c[2] - t[2]) < 0.01, bg[4], math.abs((bg[1] or 0) - L[1]) < 0.01""", ns51)
check("(1.36.1) the bag sidebar's pick: a faint wash of the theme's colour with its words in the text colour, so they always read", r == (True, True, 0.2, True), r)
r = lua(L51, """local NP = NS.plates; local e, f = NP.byUnit.nameplate1, NP.byUnit.nameplate2
return f.nameOnly, f.body.shown, f.name:GetText(), e.nameOnly, e.body.shown""", ns51)
check("(1.36.1) a friendly player's plate is just the name, no bar; an enemy keeps its whole plate", r == (True, False, "Nora", False, True), r)
r = lua(L51, """local NP = NS.plates; local f = NP.byUnit.nameplate2
local oldName, oldGuild, oldPlayer = UnitName, GetGuildInfo, UnitIsPlayer
UnitName = function() return "Baliwood", "Haomarush" end
GetGuildInfo = function() return "Dragonforce" end
UnitIsPlayer = function() return true end
NP.onUnit("UNIT_NAME_UPDATE", "nameplate2")
local name, guild, visible = f.name:GetText(), f.guild:GetText(), f.guild:IsShown()
UnitIsPlayer = function() return false end
NP.identity(f)
local npc, hidden = f.name:GetText(), not f.guild:IsShown()
UnitName, GetGuildInfo, UnitIsPlayer = oldName, oldGuild, oldPlayer
NP.identity(f)
return name, guild, visible, npc, hidden, f.name:GetText()""", ns51)
check("Player plates show surnames and guilds and clear them on reuse", r == ("Baliwood Haomarush", "<Dragonforce>", True, "Baliwood", True, "Nora"), r)
r = lua(L51, """local NP = NS.plates; local f = NP.byUnit.nameplate2; local h = f.htext:IsShown()
NS.set('nameplates', 'group', 'bar')
__units.nameplate2.group = true; __fire('GROUP_ROSTER_UPDATE'); local g = {f.nameOnly, f.body.shown, f.htext:IsShown()}
NS.set('nameplates', 'friendly', false)
assert(NP.byUnit.nameplate2 == f and f.body.shown and NamePlate2.UnitFrame:GetAlpha() == 0)
__units.nameplate2.group = nil; __fire('GROUP_ROSTER_UPDATE')
assert(not NP.byUnit.nameplate2 and NamePlate2.UnitFrame:GetAlpha() == 1)
local savedParty, savedRaid = __units.party1, UnitInRaid
__units.party1 = __units.nameplate2
__fire('GROUP_ROSTER_UPDATE')
assert(NP.byUnit.nameplate2 == f and f.body.shown and not f.nameOnly)
__units.party1 = savedParty
UnitInRaid = function(u) if u == 'nameplate2' then return 8 end end
__fire('GROUP_ROSTER_UPDATE')
assert(NP.byUnit.nameplate2 == f and f.body.shown and not f.nameOnly)
UnitInRaid = savedRaid
local original = UnitGUID
UnitGUID = function(u) if u == 'party1' or u == 'nameplate2' then return 'Player-1-1234' end return original(u) end
__fire('GROUP_ROSTER_UPDATE')
assert(NP.byUnit.nameplate2 == f and not f.nameOnly)
UnitGUID = original
NS.set('nameplates', 'friendly', true); NS.set('nameplates', 'group', 'name')
return h, g[1], g[2], g[3], f.nameOnly""", ns51)
check("(1.69) Group members on Health bar: your party or raid gets a bar without numbers", r == (False, False, True, False, True), r)
r = lua(L51, """local NP = NS.plates; local e, f = NP.byUnit.nameplate1, NP.byUnit.nameplate2
local u, guild = __units.nameplate2, GetGuildInfo
GetGuildInfo = function() return 'Dragonforce' end
u.group = true; __marks.nameplate2 = 3; __fire('GROUP_ROSTER_UPDATE'); __fire('RAID_TARGET_UPDATE')
local c = f.name.color
local name = f.nameOnly and f.mate and not f.body.shown and not f.htext.shown and not f.mark.shown and not f.guild.shown
  and f.name:GetText() == 'Nora' and c[1] == 0.96
local ew, eh = e.body:GetWidth(), e.body:GetHeight()
NS.set('nameplates', 'group', 'bar')
local bar = f.body.shown and f.body:GetWidth() == 110 and f.body:GetHeight() == 8 and not f.htext.shown and not f.guild.shown and f.mark.shown
local enemy = e.body.shown and e.body:GetWidth() == ew and e.body:GetHeight() == eh and ew == 140 and eh == 11 and not e.mate
NS.set('nameplates', 'group', 'name')
local attack = UnitCanAttack; UnitCanAttack = function() return true end; NP.added('nameplate2')
local foe = f.body.shown and not f.nameOnly and f.body:GetWidth() == 140
UnitCanAttack = attack; u.group = nil; __marks.nameplate2 = nil; __fire('GROUP_ROSTER_UPDATE')
local stranger = f.guild.shown and not f.mate
GetGuildInfo = guild; __fire('GROUP_ROSTER_UPDATE')
return name, bar, enemy, foe, stranger""", ns51)
check("(1.69) a group member is just a class-coloured name; Health bar gives a slim bar; enemies and attackable members keep the whole plate", r == (True, True, True, True, True), r)
r = lua(L51, """local c, b = __cvars, __bits; local only = 'nameplateShowOnlyNameForFriendlyPlayerUnits'
local a = c[only] == '1' and c.nameplateUseClassColorForFriendlyPlayerUnitNames == '1' and b.nameplateStackingTypes[2] == true
  and b.nameplateStackingTypes[1] == true and not b.nameplateFriendlyPlayerAuraDisplay[1] and not b.nameplateFriendlyPlayerAuraDisplay[2]
__combat = true; NS.set('nameplates', 'group', 'bar'); local waits = c[only]; __combat = false; NS.LK.flush(); local after = c[only]
NS.set('nameplates', 'group', 'name'); local again = c[only]
local keep = BeautifulUIDB.plateCVars
local kept = keep[only .. ':0'] == false and keep['nameplateStackingTypes:2'] == false and keep['nameplateStackingTypes:1'] == nil
NS.plates.on = false; NS.emit('BUI_MODULES')
local back = c[only] == '0' and b.nameplateStackingTypes[2] == false and b.nameplateStackingTypes[1] == true
  and b.nameplateFriendlyPlayerAuraDisplay[1] and b.nameplateFriendlyPlayerAuraDisplay[2] and BeautifulUIDB.plateCVars == nil
NS.plates.on = true; NS.plates.gameSet()
return a, waits, after, again, kept, back""", ns51)
check("(1.69) the game's own group plates follow Group members (after combat), stack, and go back when nameplates are off", r == (True, "1", "0", "1", True, True), r)
r = lua(L51, """local NP, c = NS.plates, __cvars
c.nameplateSize, c.nameplateStyle = '3', '0'
local size = {237, 85}
C_NamePlate.GetNamePlateSize = function() return size[1], size[2] end
C_NamePlate.SetNamePlateSize = function(w, h) if __combat then error('blocked in combat') end; size = {w, h} end
local hits = {}
for i = 1, 2 do local p = __plates['nameplate' .. i]
  p.CanChangeHitTestPoints = function() return true end
  p.SetHitTestPoints = function(_, t) hits[i] = t end end
NS.set('nameplates', 'group', 'bar')
local outside = c.nameplateSize == '3' and size[1] == 237 and not hits[1]
__instance = 'raid'; __units.nameplate2.group = true; __fire('PLAYER_ENTERING_WORLD')
local inside = c.nameplateSize == '1' and c.nameplateStyle == '1' and size[1] == 155 and size[2] == 85
local click = hits[1] and hits[1][1].relativeTo == NP.byUnit.nameplate1 and not hits[2]
size = {142, 53}; __fire('PLAYER_ENTERING_WORLD'); local again = size[1] == 155 and size[2] == 85
__combat = true; NS.set('nameplates', 'group', 'name'); local waits = c.nameplateSize == '1' and size[1] == 155
__combat = false; NS.LK.flush(); local name = c.nameplateSize == '3' and size[1] == 237 and size[2] == 85
NS.set('nameplates', 'group', 'bar'); __instance = nil; __fire('PLAYER_ENTERING_WORLD')
local left = c.nameplateSize == '3' and c.nameplateStyle == '0' and size[1] == 237 and size[2] == 85 and BeautifulUIDB.plateSize == nil
__instance = 'raid'; __fire('PLAYER_ENTERING_WORLD'); NP.on = false; NS.emit('BUI_MODULES')
local off = c.nameplateSize == '3' and size[1] == 237 and BeautifulUIDB.plateCVars == nil and BeautifulUIDB.plateSize == nil
NP.on = true; __instance = nil; __units.nameplate2.group = nil; NS.set('nameplates', 'group', 'name'); NP.gameSet(); NP.rebind()
return outside, inside, click, again, waits, name, left, off""", ns51)
check("(1.70) in an instance the game's group bars go thin and small, enemies keep their height and clicks, and all of it goes back on leaving, on Name only and when off", r == (True,) * 8, r)
r = lua(L51, """local function font() local o = CreateFrame('Frame'); o.GetFont = function() return 'Fonts/FRIZQT__.TTF', 9, 'SLUG' end
  o.SetFont = function(self, f, s, fl) rawset(self, 'got', {f, s, fl}) end; return o end
local roman, fam = font(), font(); fam.GetFontObjectForAlphabet = function(_, a) return a == 'roman' and roman end
SystemFont_NamePlate = fam; NS.plates.gameFonts(); SystemFont_NamePlate = nil
local g = rawget(roman, 'got'); return g[1] == NS.kit.BOLD, g[2], g[3], rawget(fam, 'got') == nil""", ns51)
check("(1.70) the game's own plates write names in our font, at their size, and other alphabets keep theirs", r == (True, 9, "SLUG, OUTLINE", True), r)
L70, ns70 = boot()
r = lua(L51, """local NP, a, b, c = NS.plates, __auras, __bits.nameplateFriendlyPlayerAuraDisplay, __cvars
local f = NP.byUnit.nameplate2; local u = __units.nameplate2
local function au(id, src) return {icon = id, applications = 0, duration = 12, expirationTime = 1001, auraInstanceID = id, sourceUnit = src} end
u.group = true; NS.set('nameplates', 'group', 'bar')
a.nameplate2 = {HARMFUL = {au(101, 'nameplate1'), au(102, 'player'), au(103)}, HELPFUL = {}}
__units.player.player = true
__fire('UNIT_AURA', 'nameplate2')
local shown = f.auraCount == 2 and f.debuffs[1].aid == 101 and f.debuffs[2].aid == 103 and not f.debuffs[3].shown
local calm = f.debuffs[1].dur == false
NS.set('nameplates', 'auraPlace', 'below'); local under = f.debuffs[1].points[1][5] == -4; NS.set('nameplates', 'auraPlace', 'above')
local many = {}; for i = 1, 7 do many[i] = au(200 + i) end
a.nameplate2.HARMFUL = many; __fire('UNIT_AURA', 'nameplate2'); local cap = f.auraCount == 4
a.nameplate2.HARMFUL = {au(101)}
c.nameplateShowAllPersonalAuras = '0'
local outside = b[2] == true and b[3] == true and b[1] == false and c.nameplateShowAllPersonalAuras == '0'
__instance = 'raid'; __fire('PLAYER_ENTERING_WORLD'); local inside = c.nameplateShowAllPersonalAuras == '1'
__instance = nil; __fire('PLAYER_ENTERING_WORLD'); local left = c.nameplateShowAllPersonalAuras == '0'
NS.set('nameplates', 'group', 'name'); local none = f.auraCount == 0 and not f.debuffs[1].shown and b[2] == false and b[3] == false
u.group = nil; a.nameplate2 = nil; NP.rebind()
return shown, calm, under, cap, outside, inside, left, none""", ns51)
check("(1.71) group plates show up to four debuffs from mobs, not from players; in a raid the game's plates show them all; Name only shows none", r == (True,) * 8, r)
r = lua(L51, """local NP, make = NS.plates, CreateFrame
local f, u = NP.byUnit.nameplate2, __units.nameplate2; local filters = {}
if f.personalRow then f.personalRow:Hide() end; f.personalRow, f.rows, f.rowFilter, f.rowUnit, f.rowBelow = nil, nil, nil, false, nil
CreateFrame = function(kind, ...) local o = make(kind, ...)
  if kind == 'AuraContainer' then o.AddAuraGroup = function(_, _, filter) table.insert(filters, filter) end; o.SetUnit = function(self, t) rawset(self, 'on', t) end end
  return o end
u.group = true; NS.set('nameplates', 'group', 'bar'); __fire('UNIT_AURA', 'nameplate2')
local row = f.personalRow; local got = row and row:IsShown() and rawget(row, 'on') == 'nameplate2'
u.reaction = 2; u.group = nil; NP.added('nameplate2')
local other = f.personalRow ~= row and not row:IsShown()
u.reaction = nil; NS.set('nameplates', 'group', 'name'); NP.added('nameplate2'); CreateFrame = make
return got, other, filters[1], filters[2]""", ns51)
check("(1.71) when debuffs are hidden from addons the game draws them on group plates; a plate reused for an enemy goes back to your own", r == (True, True, "HARMFUL|INCLUDE_NAME_PLATE_ONLY", "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY"), r)
check("(1.70) name and bar is how your group shows unless you choose Name only", lua(L70, "return NS.get('nameplates', 'group')", ns70) == "bar")
r = lua(L51, """local NP = NS.plates; NamePlate1.UnitFrame:SetAlpha(1); local a = NamePlate1.UnitFrame:GetAlpha()
local extra = CreateFrame('Frame', nil, NamePlate2); extra:SetAlpha(1)
rawset(NamePlate2, '_kids', {NamePlate2.UnitFrame, extra, NP.plates[NamePlate2]})
__instance = 'raid'; NP.added('nameplate2'); local f2 = NP.byUnit.nameplate2
local b, c, mine = NamePlate2.UnitFrame:GetAlpha(), extra:GetAlpha(), f2 and f2:GetAlpha()
extra:SetAlpha(1); local d = extra:GetAlpha(); __instance = nil
return a, f2 ~= nil, b, c, d, mine > 0""", ns51)
check("(1.40.2) the game can't bring its plate's look back under ours; in a raid your group gets ours too, and every other part of the game's plate fades (one name)", r == (0, True, 0, 0, 0, True), r)
r = lua(L51, """local NP = NS.plates; local f = NP.byUnit.nameplate1
__cvars.nameplateShowEnemies = '0'; __fire('CVAR_UPDATE', 'nameplateShowEnemies'); local off = {f.shown, NP.byUnit.nameplate2.shown}
NP.added('nameplate1'); local still = f.shown
__cvars.nameplateShowEnemies = '1'; __fire('CVAR_UPDATE', 'nameplateShowEnemies')
return off[1], off[2], still, f.shown, NP.byUnit.nameplate2.shown""", ns51)
check("(1.40.4) the game's nameplate key (V) hides our plates, friends' too, and brings them back", r == (False, False, False, True, True), r)
r = lua(L51, """local f = NS.plates.byUnit.nameplate1; __units.nameplate1.hp = 1000; __fire('UNIT_HEALTH', 'nameplate1'); local a = f.htext:GetText()
__units.nameplate1.hp = 700; __fire('UNIT_HEALTH', 'nameplate1'); return a, f.htext:GetText()""", ns51)
check("(1.36.1) no health numbers on a plate at full health; they come back when it drops", r == ("", "70%"), r)
r = lua(L51, """local T = NS.tooltips; local w = NS.bags.win.bags; OpenAllBags()
local ap = T.anchor.points[1]; w:ClearAllPoints(); w:SetPoint(ap[1], UIParent, ap[3], ap[4], ap[5]); local over = T.bagsOver()
GameTooltip:ClearAllPoints(); T.anchorTip(GameTooltip, UIParent); local p = GameTooltip.points[1]
w:Hide(); GameTooltip:ClearAllPoints(); T.anchorTip(GameTooltip, UIParent); local q = GameTooltip.points[1]
return over == w, p[2] == w, p[3], q[2] == T.anchor""", ns51)
check("(1.36.1) with the bag window over the tooltip spot, tooltips sit beside the bags; closed, back at the spot", r == (True, True, "BOTTOMLEFT", True), r)
check("no errors from the critique fixes", ns51.lastError is None, ns51.lastError)

# ---------------------------------------------------------------- 52. 1.36.2: critique fixes (empty action slots, chat tab words)
L52, ns52 = boot(saved="{schema = 2, setupDone = true}", before="""__has = {[1] = true}
function HasAction(a) return __has[a] == true end
__cur = nil
function GetCursorInfo() return __cur end""")
r = lua(L52, """local AB = NS.bars; local b1, b2 = _G.ActionButton1, _G.ActionButton2; b1.action, b2.action = 1, 2
AB.tintAll(); local a, b = rawget(b1, 'buiBack'):GetAlpha(), rawget(b2, 'buiBack'):GetAlpha()
__cur = 'spell'; AB.tintAll(); local c = rawget(b2, 'buiBack'):GetAlpha(); __cur = nil; AB.tintAll()
return a, b, c, rawget(b2, 'buiBack'):GetAlpha()""", ns52)
check("(1.36.2) an empty action slot is a faint outline; it comes back while you drag something to drop", r == (1, 0.25, 1, 0.25), r)
r = lua(L52, """local CH = NS.chat; NS.set('chat', 'tabs', false); CH.update(); local a = CH.stripFrame:GetAlpha()
NS.set('chat', 'tabs', true); return a, CH.stripFrame:GetAlpha()""", ns52)
check("(1.36.2, 1.44) Tabs always shown off: our tabs show only while the mouse is over the chat", r == (0, 1), r)
check("no errors from the 1.36.2 fixes", ns52.lastError is None, ns52.lastError)

# ---------------------------------------------------------------- 1.37: each action bar's buttons, rows and columns
L53, ns53 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L53, """local B = NS.bars.bars; NS.set('actionbars', 'shapes', {bar1 = {8, 4}})
local h = B.bar1.holder; local p5 = ActionButton5.points[1]
return h:GetWidth(), h:GetHeight(), p5[4], p5[5], ActionButton9:GetParent() == B.bar1.spare, ActionButton9:IsVisible(),
  B.bar2.holder.points[1][5], NS.bars.stillShown()[1]""", ns53)
check("(1.37) a bar of 8 in 4 columns: 2 rows (156 x 76), the 4 left out hidden, the next bar stacks above it", r == (156, 76, 0, -40, True, False, 98, None), r)
r = lua(L53, """local B = NS.bars.bars; NS.set('actionbars', 'shapes', {bar4 = {12, 2}})
local a, b = B.bar4.holder:GetWidth(), B.bar4.holder:GetHeight(); local x5 = NS.posFor.bar5()[3]
NS.undo.undo(); local c = ActionButton9:GetParent() == B.bar1.holder and B.bar1.holder:GetWidth()
NS.set('actionbars', 'shapes', nil); return a, b, x5, c, B.bar1.holder:GetWidth(), B.bar4.holder:GetWidth()""", ns53)
check("(1.37) a side bar in 2 columns pushes the second one left; undo (one step for the card) and reset give every bar its full row back", r == (76, 236, -88, 476, 476, 36), r)
r = lua(L53, """NS.set('actionbars', 'shapes', {bar2 = {6, 3}}); local s = NS.profiles.export(); NS.set('actionbars', 'shapes', nil)
local ok = NS.profiles.import(s); local v = NS.get('actionbars', 'shapes'); NS.set('actionbars', 'shapes', nil)
return ok, v and v.bar2 and v.bar2[1], v and v.bar2 and v.bar2[2], NS.profiles.fits(NS.SETTING['actionbars.shapes'], {bar2 = {20, 1}})""", ns53)
check("(1.37) a bar's shape goes with a shared profile; one out of range is left out", r == (True, 6, 3, False), r)
r = lua(L53, """NS.ui.open('actionbars'); local fail = NS.ui.pages.actionbars.failed; local c
for _, x in ipairs(NS.options.live) do if rawget(x, 'rows') and rawget(x, 'pick') then c = x end end
c.rows[1][3](10); c.rows[2][3](2); local v = NS.get('actionbars', 'shapes').bar1
local a, b = v[1], v[2]; c.rows[3][3](10); local r2 = c.rows[2][2](); NS.set('actionbars', 'shapes', nil)
return fail, a, b, r2, c.rows[1][2]()""", ns53)
check("(1.37) the Each bar card: Buttons 10, then Rows 2 makes 5 columns; Columns 10 makes 1 row", r == (None, 10, 5, 1, 12), r)
r = lua(L53, """local AB = NS.bars
NS.set("actionbars","shapes",{bar4={12,3},bar5={12,3}})
for _, id in ipairs({"bar4","bar5"}) do
  for i, button in ipairs(AB.bars[id].buttons) do
    local p = button.points[1]
    assert(p[4] == math.floor((i-1)/4)*40 and p[5] == -((i-1)%4)*40)
  end
end
for n=1,12 do for cols=1,n do
  local used = {}
  for i=0,n-1 do
    local x,y = AB.cell(i,n,cols,true)
    assert(x >= 0 and x < cols and y >= 0 and y < math.ceil(n/cols) and not used[y*cols+x])
    used[y*cols+x] = true
  end
end end
NS.set("actionbars","shapes",{bar4={12,3,nil,nil,false},bar1={12,3,nil,nil,true}})
local s = NS.profiles.export()
NS.set("actionbars","shapes",nil)
assert(NS.profiles.import(s))
return AB.downFirst(AB.byId.bar4), AB.downFirst(AB.byId.bar1)""", ns53)
check("side bars stack vertically, partial grids fit and per-bar overrides survive sharing", r == (False, True), r)
check("no errors from the 1.37 bar shapes", ns53.lastError is None, ns53.lastError)
L54, ns54 = boot(saved="{schema = 2, setupDone = true}", before="""function IsEquippedAction(a) return a == 3 end""")
r = lua(L54, """local B = NS.bars.bars; NS.set('actionbars', 'shapes', {bar2 = {12, 3}}); __runTimers()
local b = MultiBarBottomLeftButton5; local h = B.bar2.holder
b:ClearAllPoints(); b:SetPoint('TOPLEFT', h, 'TOPLEFT', 160, 0); local moved = b.points[1][4]; __runTimers()
local p = b.points[1]; NS.set('actionbars', 'shapes', nil); __runTimers()
return moved, p[2] == h, p[4], p[5], NS.bars.drifted(B.bar2), NS.LK.lastError""", ns54)
check("(1.37.1) a button the game puts back in its old row inside our bar goes to its place in the new shape", r == (160, True, 40, -40, 0, None), r)
r = lua(L54, """local AB = NS.bars; ActionButton3.action, ActionButton4.action = 3, 4; AB.tintAll()
return ActionButton3.buiEquip:IsShown(), ActionButton4.buiEquip:IsShown(), rawget(ActionButton3, 'Border') and rawget(ActionButton3, 'Border'):GetAlpha()""", ns54)
check("(1.37.1) an equipped item gets our green outline round the square; the game's own border is faded", r[0] is True and r[1] is False and r[2] in (0, None), r)
r = lua(L54, """local AB = NS.bars
local first, second = MultiBarBottomLeftButton7, MultiBarBottomLeftButton8
local old = C_ActionBar
C_ActionBar = {IsEquippedAction = function(a) return a == 67 or a == 68 end}
first.action, second.action = 67, 68
first:GetParent():SetScale(1.2)
for _, b in ipairs({first,second}) do
  for _, key in ipairs({"Border","BorderShadow"}) do
    local t = b:CreateTexture(); t:SetSize(48,48); t:SetPoint("TOPLEFT",b,"TOPLEFT",5,-5)
    t:Show(); b[key] = t
  end
  AB.fit(b)
end
AB.tintAll()
local ok = true
for _, b in ipairs({first,second}) do
  ok = ok and b.buiEquip:IsShown() and b.buiEquip._all == b and AB.misfit(b) == 0
  b.Border:SetAlpha(1); b.BorderShadow:SetAlpha(1)
end
second.action = 69
AB.tintAll()
C_ActionBar = old
return ok,first.Border:GetAlpha(),first.BorderShadow:GetAlpha(),second.Border:GetAlpha(),
  second.BorderShadow:GetAlpha(),first.buiEquip:IsShown(),second.buiEquip:IsShown()""",ns54)
check("Adjacent trinkets at 120% keep one fitted outline after border refresh and unequip",r == (True,0,0,0,0,True,False),r)

check("no errors from the 1.37.1 fixes", ns54.lastError is None, ns54.lastError)

# ---------------------------------------------------------------- 1.39: each action bar's own settings
L55, ns55 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L55, """local B = NS.bars.bars; local was = B.bar8.holder:IsShown()
NS.set('actionbars', 'shapes', {bar8 = {12, 12, true}, bar2 = {12, 12, false}, bar1 = {12, 12, nil, 'L'}}); __runTimers()
return was, B.bar8.holder:IsShown(), B.bar2.holder:IsShown(), ActionButton1:GetWidth(), MultiBar5Button1:GetWidth(),
  B.bar6.holder.points[1][5], NS.mover.byId.bar8 ~= nil""", ns55)
check("(1.39) a bar's own settings: an extra bar the game hid shows, the bottom left one hides; the stack closes up (1.47.0: a bar's old Large is left out, its scale does that now)", r == (False, True, False, 36, 36, 58, True), r)
r = lua(L55, """NS.set('actionbars', 'shapes', nil); NS.ui.open('actionbars'); local fail = NS.ui.pages.actionbars.failed; local c
for _, x in ipairs(NS.options.live) do if rawget(x, 'show') and rawget(x, 'pick') then c = x end end
c.pick = 'bar3'; c:Sync(); local before = c.show.get and c.show.get() or NS.bars.wanted(NS.bars.byId.bar3)
c.show:GetScript('OnClick')(c.show); local on = NS.bars.bars.bar3.holder:IsShown()
local v = NS.get('actionbars', 'shapes').bar3; NS.set('actionbars', 'shapes', nil)
return fail, before, on, v[3], NS.bars.bars.bar3.holder:IsShown()""", ns55)
check("(1.39) the Each bar card turns one bar on (Bottom right, off with 2 bottom bars); Reset gives it back to the Action bars card", r == (None, False, True, True, False), r)
r = lua(L55, "return NS.profiles.fits(NS.SETTING['actionbars.shapes'], {bar1 = {12, 12, true, 'L'}}), NS.profiles.fits(NS.SETTING['actionbars.shapes'], {bar1 = {12, 12, 'yes'}})", ns55)
check("(1.39) a bar's own settings go with a shared profile; a wrong one is left out", r == (True, False), r)
check("no errors from the 1.39 bar settings", ns55.lastError is None, ns55.lastError)

# ---------------------------------------------------------------- 1.42: Forever's own character window
L90, ns90 = boot(saved="{schema = 2, setupDone = true}", before="""CharacterFrame.LeftPaneHost = CreateFrame('Frame', nil, CharacterFrame); __left = CharacterFrame.LeftPaneHost:CreateTexture(nil, 'BACKGROUND')
CharacterFrame.RightPaneHost = CreateFrame('Frame', nil, CharacterFrame); CharacterFrame.RightPaneHost.StoneBg = CharacterFrame.RightPaneHost:CreateTexture(nil, 'BACKGROUND')
CharacterStatsPaneScrollBox = CreateFrame('Frame', 'CharacterStatsPaneScrollBox', CharacterFrame.RightPaneHost); __rowArt = CharacterStatsPaneScrollBox:CreateTexture(nil, 'BACKGROUND')
__chrome = CreateFrame('Frame', nil, CharacterFrame.RightPaneHost); __chromeArt = __chrome:CreateTexture(nil, 'BORDER')
rawset(CharacterFrame.RightPaneHost, '_kids', {CharacterStatsPaneScrollBox, __chrome})
PaperDollFrame = CreateFrame('Frame', 'PaperDollFrame', CharacterFrame)
CharacterModelScene = CreateFrame('Frame', 'CharacterModelScene', CharacterFrame); CharacterModelScene.BackgroundTopLeft = CharacterModelScene:CreateTexture(nil, 'BACKGROUND')
CharacterModelScene.ControlFrame = CreateFrame('Frame', nil, CharacterModelScene); local zb = CreateFrame('Button', nil, CharacterModelScene.ControlFrame)
CharacterModelScene.ControlFrame.zoomInButton = zb; __zRing = zb:CreateTexture(nil, 'BACKGROUND'); zb.Icon = zb:CreateTexture(nil, 'ARTWORK')
CharacterHeadSlot = CreateFrame('Button', 'CharacterHeadSlot', CharacterFrame); CharacterHeadSlot.icon = CharacterHeadSlot:CreateTexture(nil, 'ARTWORK')
CharacterHeadSlot.BorderFrame = CreateFrame('Frame', nil, CharacterHeadSlot); __bronze = CharacterHeadSlot.BorderFrame:CreateTexture(nil, 'OVERLAY')
CharacterHeadSlotNormalTexture = CharacterHeadSlot:CreateTexture(nil, 'BORDER'); CharacterHeadSlotNormalTexture:Show()
CharacterFrame.ModeTabs = CreateFrame('Frame', nil, CharacterFrame); local mt = CreateFrame('Button', nil, CharacterFrame.ModeTabs); mt:SetSize(40, 40)
mt.Background = mt:CreateTexture(nil, 'BACKGROUND'); mt.SelectedTexture = mt:CreateTexture(nil, 'OVERLAY'); mt.SelectedTexture:Show()
mt.Icon = mt:CreateTexture(nil, 'ARTWORK'); mt.Mask = {}; CharacterFrame.ModeTabs.Tabs = {mt}
mt.HasScript = function(self, e) return e ~= 'OnClick' end
mt:SetPoint("LEFT", CharacterFrame, "RIGHT", 0, 0)
CharacterFrame:SetWidth(380)
for i=2,6 do
  local b = CreateFrame("Frame", nil, CharacterFrame.ModeTabs)
  b:SetSize(48,48); b:SetPoint("LEFT",CharacterFrame,"RIGHT",0,-i*50); b:Show()
  CharacterFrame.ModeTabs.Tabs[i] = b
end
local hk = mt.HookScript; mt.HookScript = function(self, e, fn) if e == 'OnClick' then error("Cannot assign script handler for 'onclick'") end; return hk(self, e, fn) end
PaperDollSidebarTabs = CreateFrame('Frame', 'PaperDollSidebarTabs', CharacterFrame)
PaperDollSidebarTab1 = CreateFrame('Button', 'PaperDollSidebarTab1', PaperDollSidebarTabs); __sideArt = PaperDollSidebarTab1:CreateTexture(nil, 'BACKGROUND'); PaperDollSidebarTab1:Show()
PaperDollSidebarTab1.Hider = PaperDollSidebarTab1:CreateTexture(nil, 'OVERLAY'); PaperDollSidebarTab1.Hider:Hide()
CharacterFrame.CloseButton = CreateFrame('Button', nil, CharacterFrame); __closeArt = CharacterFrame.CloseButton:CreateTexture(nil, 'ARTWORK')""")
r = lua(L90, """local d = NS.skins.done.CharacterFrame; local mt = CharacterFrame.ModeTabs.Tabs[1]; local c = rawget(mt, 'buiCard')
local lab = rawget(PaperDollSidebarTab1, 'buiLabel')
return __left:GetAlpha(), CharacterFrame.RightPaneHost.StoneBg:GetAlpha(), __chromeArt:GetAlpha(), __rowArt:GetAlpha(),
  CharacterModelScene.BackgroundTopLeft.shown, __zRing:GetAlpha(), zb and 1 or 1, __bronze:GetAlpha(), CharacterHeadSlotNormalTexture.shown,
  mt.Background:GetAlpha(), c ~= nil and c.sel.shown, __sideArt:GetAlpha(), lab and lab:GetText(), PaperDollSidebarTab1.buiLine.shown,
  __closeArt:GetAlpha(), d.well ~= nil, NS.lastError""", ns90)
check("(1.42, 1.44.2: round tabs without OnClick) Forever's character window: pane art, model backdrop, slot bronze, round tabs' art and close art go; stats lists keep theirs; slate tabs with words and a well",
      r == (0, 0, 0, 0, False, 0, 1, 0, False, 0, True, 0, "Character", True, 0, True, None), r)
r = lua(L90, """local tabs = CharacterFrame.ModeTabs.Tabs
local right = 0
for _, t in ipairs(tabs) do
  local p,f,edge,x,y = t:GetPoint()
  if p ~= "TOPLEFT" or f ~= CharacterFrame or edge ~= "BOTTOMLEFT" or y >= 0 or x*t:GetScale() <= right then return false end
  right = (x + t:GetWidth()) * t:GetScale()
end
NS.set("skins","character",false)
local orig = tabs[1]:GetPoint()
NS.set("skins","character",true)
return right <= 230, orig, tabs[1]:GetPoint() == "TOPLEFT", NS.LK.lastError""",ns90)
check("Six character tabs fit beside Academy and restore on skin toggle",r == (True,"LEFT",True,None),r)
r = lua(L90, """NS.set('skins', 'character', false); local d = NS.skins.done.CharacterFrame
local a = {__left:GetAlpha(), CharacterModelScene.BackgroundTopLeft.shown, CharacterHeadSlotNormalTexture.shown, d.well.shown, rawget(PaperDollSidebarTab1, 'buiLabel').shown}
NS.set('skins', 'character', true)
return a[1], a[2], a[3], a[4], a[5], __left:GetAlpha(), CharacterModelScene.BackgroundTopLeft.shown, NS.lastError""", ns90)
check("(1.42) off gives Forever's character window back (art, backdrop, slot art; our well and words hide); on again dresses it", r == (1, True, True, False, False, 0, False, None), r)
r = lua(L90, "local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'skins' then return c.status, (c.detail:find('character parts: pane art') ~= nil) end end", ns90)
check("(1.42) the self-check lists the character window's parts", r == ("pass", True), r)
# ---------------------------------------------------------------- 1.41.1: bars named 1-8, each bar's own card, live re-grid
L56, ns56 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L56, """local AB = NS.bars; local out = {}
for i = 1, 8 do out[i] = AB.DEF[i].label end; return table.concat(out, ',')""", ns56)
check("(1.41.1) the bars are named like the game's: Action bar 1 to 8", r == ",".join("Action bar %d" % i for i in range(1, 9)), r)
r = lua(L56, """local MV = NS.mover; MV.unlock(); MV.select(MV.byId.bar6); local c, n = nil, 0
for _, x in ipairs(NS.options.live) do if rawget(x, 'pick') then c = x end end
for _, x in ipairs(NS.options.live) do n = n + 1 end
return c and c.pick, c and rawget(c, 'title') == false, MV.byId.bar6.box.pv ~= nil""", ns56)
check("(1.41.1) a bar's box in move-frames mode opens that bar's own settings, with no tabs", r == ("bar6", True, True), r)
r = lua(L56, """local MV = NS.mover; local c; for _, x in ipairs(NS.options.live) do if rawget(x, 'pick') == 'bar6' then c = x end end
local cards = 0; for _, x in ipairs(NS.options.live) do if rawget(x, 'pick') == nil and x.GetParent and x:GetParent() == MV.card.body then cards = cards + 1 end end
local sl = c.parts[#c.parts]; local inner = sl.slider
inner.scripts.OnMouseDown(inner); inner:SetValue(2); local during = NS.get('actionbars', 'shapes'); inner:SetValue(3); __runTimers()
local still = NS.get('actionbars', 'shapes'); inner.scripts.OnMouseUp(inner)
local v = NS.get('actionbars', 'shapes').bar6; MV.syncBoxes()
return cards, during, still, v[1], v[2], NS.bars.bars.bar6.holder:GetWidth() < 150, NS.LK.lastError""", ns56)
check("(1.41.1) only that bar's settings; dragging Columns changes the bar when the drag ends, not at every step", r == (0, None, None, 12, 3, True, None), r)
r = lua(L56, """NS.set('actionbars', 'shapes', nil); local c; for _, x in ipairs(NS.options.live) do if rawget(x, 'pick') == 'bar6' then c = x end end
local sl = c.parts[#c.parts]; sl.slider:SetValue(4); local now = NS.get('actionbars', 'shapes'); __runTimers()
local v = NS.get('actionbars', 'shapes'); NS.set('actionbars', 'shapes', nil); return now, v and v.bar6 and v.bar6[2]""", ns56)
check("(1.41.1) a slider moved without a drag applies a moment later", r == (None, 4), r)
r = lua(L56, """NS.mover.lock(); NS.ui.open('actionbars'); local c
for _, x in ipairs(NS.options.live) do if rawget(x, 'title') and rawget(x, 'pick') then c = x end end
local tabs = c.parts[1]; tabs.btns[6]:GetScript('OnClick')(tabs.btns[6]); return c.pick, c.title:GetText(), #tabs.btns, #c.parts[2].btns""", ns56)
check("(1.41.1) the Each bar card has a tab for each bar (1-8, then stance and pet)", r == ("bar6", "Action bar 6", 8, 2), r)
check("no errors from 1.41.1", ns56.lastError is None, ns56.lastError)

# ---------------------------------------------------------------- 1.42.1: lit and checked looks fit the square
L57, ns57 = boot(saved="{schema = 2, setupDone = true}", before="""
local function tex(b) local t = b:CreateTexture(); t:SetSize(46, 45); t:SetPoint('TOPLEFT', b, 'TOPLEFT', 0, 0); return t end
local f = ActionButton7; local ck, hl = tex(f), tex(f); rawset(f, '__ck', ck); rawset(f, '__hl', hl)
rawset(f, 'GetCheckedTexture', function() return ck end); rawset(f, 'GetHighlightTexture', function() return hl end)
rawset(f, 'Flash', tex(f)); rawset(f, 'PushedTexture', tex(f)); rawset(f, 'SpellHighlightTexture', tex(f))""")
r = lua(L57, """local b = ActionButton7; local ck, hl, fl = rawget(b, '__ck'), rawget(b, '__hl'), rawget(b, 'Flash')
if not ck then return 'no mock' end
for _, size in ipairs({28,36,44}) do
  b:SetSize(size,size); NS.bars.fit(b)
  for _, t in ipairs({ck,hl,b.PushedTexture,b.SpellHighlightTexture}) do
    assert(t.file==NS.skin.media.."r4e" and t:GetWidth()==size and t:GetHeight()==size)
    assert(t.points[1][4]==0 and t.points[2][5]==0)
  end
end
local p1, p2 = ck.points[1], ck.points[2]
return #ck.points, p1[1], p1[2] == b, p2[1], p2[2] == b, #hl.points, #fl.points, NS.bars.misfit(b)""", ns57)
check("(1.42.1) the checked, lit and flash looks are pinned to the button's edges, so they shrink with it", r == (2, "TOPLEFT", True, "BOTTOMRIGHT", True, 2, 2, 0), r)

# ---------------------------------------------------------------- 1.45.0: the Action bars page goes by bar
r = lua(L57, """local out = {}; for _, d in ipairs(NS.options.defsOf('actionbars', 'Action bars')) do if not d.more then out[#out+1] = d.label end end
return table.concat(out, ',')""", ns57)
check("(1.45.0) the Action bars card no longer has Button size, Bottom bars, Side bars, Extra bars or Pet and stance bars (each bar has Show this bar)",
      r == "Action bars,Menu and bag bars,Experience bar", r)

# ---------------------------------------------------------------- 1.47.0: each frame's own scale
L58, ns58 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L58, """local MV = NS.mover; MV.unlock(); local e = MV.byId.bags; if not e then e = MV.byId.menubags or MV.byId.bagbar end
local id; for _, x in ipairs(MV.list) do if x.mod == 'actionbars' and not NS.bars.byId[x.id] then id = x.id; break end end
local m = MV.byId[id]; MV.select(m); local card = MV.card
local sl = card.scale; local inner = sl.slider; local s0 = m.frame:GetScale()
inner.scripts.OnMouseDown(inner); inner:SetValue(150); __runTimers(); local during = m.frame:GetScale()
inner.scripts.OnMouseUp(inner); local after = m.frame:GetScale(); local bar1 = NS.bars.bars.bar1.holder:GetScale()
local labels = {}; for _, x in ipairs(NS.options.live) do if x.GetParent and x:GetParent() == card.body and rawget(x, 'pick') == nil then labels[#labels+1] = 'x' end end
NS.undo.undo(); local undone = m.frame:GetScale()
return id ~= nil, s0, during, after, bar1, #labels, undone, card.all ~= nil""", ns58)
check("(1.47.0) a frame's card in move-frames mode scales that frame alone (applied when the slider is let go), with no part-wide settings; undo puts it back",
      r == (True, 1, 1, 1.5, 1, 0, 1, True), r)
r = lua(L58, """NS.mover.scaleSet('bar1', 1.5); local y2 = NS.posFor.bar2()[4]; local s = NS.bars.bars.bar1.holder:GetScale()
NS.mover.scaleSet('bar1', 1); return s, y2, NS.posFor.bar2()[4], NS.profiles.fits(NS.SETTING['mover.frames'], {bar1 = 1.5}), NS.profiles.fits(NS.SETTING['mover.frames'], {bar1 = 5})""", ns58)
check("(1.47.0) a bigger Action bar 1 pushes the bar above it up; a frame's scale goes with a shared profile, one out of range doesn't",
      r[0] == 1.5 and r[1] > r[2] and r[3] is True and r[4] is False, r)
r = lua(L58, """NS.mover.lock(); NS.ui.open('actionbars'); local c
for _, x in ipairs(NS.options.live) do if rawget(x, 'title') and rawget(x, 'pick') then c = x end end
c.pick = 'bar6'; c:Sync(); local sl = c.sizes; sl.slider:SetValue(80); __runTimers()
local v = NS.ownScale('bar6'); NS.mover.scaleSet('bar6', 1); return v, NS.bars.bars.bar6.holder:GetScale()""", ns58)
check("(1.47.0) the Each bar card's Scale slider sets the picked bar's scale", r == (0.8, 1), r)
check("no errors from 1.47.0", ns58.lastError is None, ns58.lastError)

# ---------------------------------------------------------------- (1.60) your buffs and debuffs
AURAS = """BuffFrame = CreateFrame('Frame', 'BuffFrame', UIParent); DebuffFrame = CreateFrame('Frame', 'DebuffFrame', UIParent)
__mainEnchant = true; GetInventoryItemTexture = function(u, slot) return 135225 end
__auras.player = {HELPFUL = {{icon = 135987, applications = 0, duration = 3600, expirationTime = 4000, auraInstanceID = 31},
  {icon = 135932, applications = 0, duration = 0, expirationTime = 0, auraInstanceID = 32}},
  HARMFUL = {{icon = 136071, applications = 3, dispelName = 'Poison', duration = 10, expirationTime = 1005, auraInstanceID = 33}}}"""
L60, ns60 = boot(saved="{schema = 2, setupDone = true}", before=AURAS)
r = lua(L60, """local A = NS.auras; local b = A.frames.buffs.kids; local d = A.frames.debuffs.kids[1]
return NS.modules.auras.state, A.secure, NS.taken.BuffFrame ~= nil, NS.taken.DebuffFrame ~= nil, #A.shownOf('buffs'), b[1].aSlot, b[1].icon.file,
  b[2].time:GetText(), b[3].time:GetText(), d.count:GetText(), d.time:GetText(), NS.mover.byId.buffs ~= nil, NS.mover.byId.debuffs ~= nil""", ns60)
check("(1.60) buffs and debuffs: the game's icons hidden; weapon buff first, then buffs with their time left (none for a lasting one); a debuff's stacks and time",
      r == ("on", False, True, True, 3, 16, 135225, "50 m", "", "3", "5 s", True, True), r)
r = lua(L60, """local A = NS.auras; local d = A.frames.debuffs.kids[1]; local e = d.edge
return A.fmt(7200), A.fmt(3599), A.fmt(61), A.fmt(44.6), A.fmt(0)""", ns60)
check("(1.60) time left as the game writes it", r == ("2 h", "60 m", "2 m", "45 s", ""), r)
r = lua(L60, """local A = NS.auras; local h = A.frames.buffs
NS.set('auras', 'perRow', 2); NS.set('auras', 'grow', 'right'); local b3 = h.kids[3]; local p = b3.points[1]
local w = h:GetWidth(); local pt = h.point
NS.set('auras', 'perRow', 12); NS.set('auras', 'grow', 'left')
return pt, p[1], p[4], p[5], w, h.point, h:GetWidth()""", ns60)
check("(1.60) two per row, growing rightward: the third buff starts the next row at the left; the frame fits its rows; back to leftward",
      r == ("TOPLEFT", "TOPLEFT", 0, -48, 68, "TOPRIGHT", 428), r)
r = lua(L60, """local A = NS.auras; NS.set('auras', 'weapons', false); local n = #A.shownOf('buffs'); NS.set('auras', 'weapons', true)
NS.set('auras', 'timers', false); local t = A.frames.buffs.kids[2].time:GetText(); NS.set('auras', 'timers', true)
return n, t, #A.shownOf('buffs')""", ns60)
check("(1.60) Weapon buffs off leaves the weapon out; Time left off clears the times", r == (2, "", 3), r)
r = lua(L60, """__auras.player.HARMFUL[1].duration = __secret(10); __auras.player.HARMFUL[1].applications = __secret(3); __auras.player.HARMFUL[1].dispelName = __secret('Poison')
NS.auras.update(); local d = NS.auras.frames.debuffs.kids[1]
return d:IsShown(), d.time:GetText(), NS.lastError""", ns60)
check("(1.60) a hidden debuff timer and stacks: the icon still shows, no maths on hidden values", r == (True, "", None), r)
r = lua(L60, """__auras.player.HARMFUL = {}; NS.auras.update(); NS.mover.unlock(); local MV = NS.mover; local e = MV.byId.debuffs; local real = MV.hasReal(e)
MV.select(e); local n = 0; for _, x in ipairs(NS.options.live) do if x.GetParent and x:GetParent() == MV.card.body then n = n + 1 end end
local hasPv = e.box and e.box.pv and true or false
MV.lock(); return real, n, hasPv, MV.card.all ~= nil""", ns60)
check("(1.60) move-frames mode: no debuffs on you shows samples; the frame's card has its icon size, per row, grow and time left with All settings",
      r == (False, 4, True, True), r)
r = lua(L60, "NS.ui.open('reminders'); local run = NS.selfCheck.run(); local st = {}; for _, c in ipairs(run.checks) do st[c.id] = c.status end; return NS.ui.pages.reminders.failed, st.playerauras", ns60)
check("(1.60) the Buffs and reminders page builds and the self-check passes", r == (None, "pass"), r)
check("no errors from 1.60 (plain icons)", ns60.lastError is None, ns60.lastError)
L61, ns61 = boot(saved="{schema = 2, setupDone = true}", before=AURAS + "\nSecureAuraHeader_Update = function() end")
r = lua(L61, """local A = NS.auras; local h = A.frames.buffs; local b = h.kids[2]
b.scripts.OnAttributeChanged(b, 'index', 1); b.scripts.OnAttributeChanged(b, 'filter', 'HELPFUL'); b:Show()
local w = h.kids[33]; w.scripts.OnAttributeChanged(w, 'target-slot', 16); w:Show()
A.tick(); local dk = A.frames.debuffs.kids[1]
return A.secure, h._template, #h.kids, b.icon.file, b.time:GetText(), w.icon.file, #A.shownOf('buffs'), b:GetAttribute('type2'), dk:GetAttribute('type2'),
  h:GetAttribute('child1') == h.kids[1], h:GetAttribute('wrapAfter'), h:GetAttribute('point'), h:GetAttribute('includeWeapons')""", ns61)
check("(1.60) with the game's secure header: our children (buffs right-click to cancel, debuffs don't), dressed and filled from the aura it gives them (and a weapon slot); its rows from the settings",
      r == (True, "SecureAuraHeaderTemplate", 34, 135987, "50 m", 135225, 2, "cancelaura", None, True, 12, "TOPRIGHT", 1), r)
r = lua(L61, """local A = NS.auras; local h,d = A.frames.buffs,A.frames.debuffs
local b = h.kids[2]; b:Hide(); h.kids[33]:Hide(); h:SetScale(1.2)
local api = C_UnitAuras; local get = api.GetAuraDataByIndex
api.GetBuffDataByIndex = function(u,i) return get(u,i,'HELPFUL') end
api.GetDebuffDataByIndex = function(u,i) return get(u,i,'HARMFUL') end
api.GetAuraDataByIndex = function() return nil end
__combat=true; __fire('PLAYER_REGEN_DISABLED'); A.tick()
local buffs, debuffs = #A.shownOf('buffs'), #A.shownOf('debuffs')
local first = h.display.kids[2].icon.file
h:SetAlpha(.4); A.tick(); local matches = h.display:GetAlpha()==.4 and h.display:GetScale()==1.2; h:SetAlpha(1)
local dot = d.display.kids[1].icon.file
local f = NS.uf.frames.player
NS.uf.auraUpdate(f); local count = f.auraCount
__auras.player.HARMFUL = {}; A.tick()
local gone = not d.display:IsShown()
b:Show(); A.tick(); local partial = h.display:IsShown()
h.kids[1]:SetAttribute('index',2); h.kids[1]:Show(); h.kids[33]:Show()
A.tick(); local restored = partial and not h.display:IsShown() and b:IsShown()
h.kids[1]:Hide(); h.kids[33]:Hide()
b:Hide(); A.tick(); __combat=false; __fire('PLAYER_REGEN_ENABLED')
api.GetAuraDataByIndex=get; api.GetBuffDataByIndex=nil; api.GetDebuffDataByIndex=nil
return buffs,debuffs,first,dot,count,gone,restored,h.display:IsShown(),matches""", ns61)
check("Combat rows recover missing secure icons, track removals and hand back to secure buttons", r == (3,1,135987,136071,3,True,True,False,True), r)
r = lua(L61, """local f=NS.uf.frames.player; local a=__auras.player.HELPFUL[1]
a.icon=nil; NS.uf.auraUpdate(f)
return f.auraCount, f.auraRow.pool[1].icon.file, f.auraRow.pool[2].icon.file""", ns61)
check("A missing texture does not hide later buffs", r == (2,134400,135932), r)
r = lua(L61, """local A,api=NS.auras,C_UnitAuras
local h,d=A.frames.buffs,A.frames.debuffs
local get=api.GetAuraDataByIndex
api.GetAuraDataByIndex=function() return nil end
api.GetUnitAuraInstanceIDs=function(u,filter)
 if filter=='HELPFUL' then return {31,32} else return {33} end
end
api.GetAuraDataByAuraInstanceID=function(u,id)
 if id==31 then return nil end
 return {icon=id+100,auraInstanceID=id,applications=__secret(2)}
end
__combat=true; A.tick()
-- Weapon enchant, recovered first buff, then the second live buff.
assert(h.display.kids[2].icon.file==135987)
local buff, debuff=h.display.kids[3].icon.file,d.display.kids[1].icon.file
api.GetUnitAuraInstanceIDs=nil
__fire('UNIT_AURA','player',{removedAuraInstanceIDs={33},addedAuras={{isHelpful=true,auraInstanceID=34}}})
A.tick()
local changed = h.display.count==3 and not d.display:IsShown()
local original=A.tick
A.tick=function() error('transient test error') end
NS.LK.onTick(1); A.tick=original; NS.LK.onTick(1)
local running=NS.LK.ticks['bui-auras']~=nil
api.GetAuraDataByIndex=get; api.GetAuraDataByAuraInstanceID=nil
__combat=false; A.update()
return buff,debuff,changed,running""", ns61)
check("Combat player rows use live instance IDs, skip holes, follow removals and survive a failed tick", r == (132,133,True,True),r)
check("no errors from 1.60 (secure header)", ns61.lastError is None, ns61.lastError)
r = lua(L14, """local np,orig=NS.plates,UnitGUID
UnitGUID=function(u) if u=="nameplate1" then return "GameObject-1-2" end return orig(u) end
np.added("nameplate1")
local skipped=not np.byUnit.nameplate1 and NamePlate1.UnitFrame:GetAlpha()==1
UnitGUID=orig; np.added("nameplate1")
return skipped and np.byUnit.nameplate1~=nil""",ns14)
check("Mining objects keep native markers and their plate can return to a creature",r,r)
Lsingle, nssingle = boot(saved="{schema=2, setupDone=true}",before=AURAS+"\nDebuffFrame=nil")
r = lua(Lsingle, """local A=NS.auras
return A.nativeCombat and BuffFrame:GetParent()==A.native and A.frames.buffs:GetParent()==A.custom and A.frames.debuffs:GetParent()==UIParent""",nssingle)
check("A missing native debuff frame leaves custom debuffs available alongside native combat buffs",r,r)
Lblank, nsblank = boot(saved="{schema=2, setupDone=true}",before=AURAS)
r = lua(Lblank, """local A,F=NS.auras,NS.uf.frames
__mainEnchant=false
for _,u in ipairs({"player","target","focus"}) do
 __units[u]=__units.player; __auras[u]=__auras.player; F[u]:Show(); NS.uf.auraUpdate(F[u])
end
A.update()
C_UnitAuras.GetAuraDataByIndex=function() end
C_UnitAuras.GetUnitAuraInstanceIDs=function() return {} end
__combat=true; __fire("PLAYER_REGEN_DISABLED"); A.tick()
for _,u in ipairs({"player","target","focus"}) do __fire("UNIT_AURA",u,{isFullUpdate=true}) end
A.tick()
local held=F.player.auraCount==3 and F.target.auraCount==3 and F.focus.auraCount==3 and #A.shownOf("buffs")==2 and #A.shownOf("debuffs")==1
__fire("PLAYER_TARGET_CHANGED")
__fire("UNIT_AURA","player",{addedAuras={{auraInstanceID=34,icon=777,isHelpful=true}}})
A.tick()
assert(F.player.auraCount==4 and #A.shownOf("buffs")==3)
GetTime=function() return 1010 end
__fire("UNIT_AURA","player",{removedAuraInstanceIDs={31,34}})
A.tick()
return held,F.target.auraCount,F.player.auraCount,#A.shownOf("buffs"),#A.shownOf("debuffs")""",nsblank)
check("Blank combat scans keep dimmed pictures through repeated ticks until swap, expiry or removal",r==(True,0,1,1,0),r)
Lslots, nsslots = boot(saved="{schema=2, setupDone=true}",before=AURAS)
r = lua(Lslots, """local api,A,F = C_UnitAuras,NS.auras,NS.uf.frames
__mainEnchant=false
for _,u in ipairs({"player","target","focus"}) do
  __units[u]=__units.player; __auras[u]=__auras.player
  F[u]:Show(); NS.uf.auraUpdate(F[u])
end
A.update()
api.GetAuraDataByIndex=function() return nil end
api.GetUnitAuraInstanceIDs=function(u,filter) return filter=="HELPFUL" and {31,32} or {33} end
api.GetAuraDataByAuraInstanceID=function() return __secret(1) end
__combat=true; __fire("PLAYER_REGEN_DISABLED"); A.update()
local function count() return #A.shownOf("buffs")==2 and #A.shownOf("debuffs")==1 and
 F.player.auraCount==3 and F.target.auraCount==3 and F.focus.auraCount==3 end
local cached=count() and F.player.auraIcons[1].icon.file==136071
__fire("UNIT_AURA","player",{updatedAuraInstanceIDs={31}})
A.update()
local refreshed=count()
__fire("PLAYER_TARGET_CHANGED")
local swapped=F.target.auraCount==0 and F.focus.auraCount==3
api.GetUnitAuras=function(u,filter) if filter=="HARMFUL" then return {{auraInstanceID=33,icon=933}} end end
api.GetAuraSlots=function(u,filter,max,token)
 if filter=="HARMFUL" then return end
 if not token then return 4, 1 end
 return nil,2
end
api.GetAuraDataBySlot=function(u,slot) return {auraInstanceID=30+slot,icon=930+slot} end
A.tick(); NS.LK.ticks["bui-unit-auras"].fn()
local slots=count() and F.target.auraIcons[1].icon.file==933 and F.target.auraIcons[3].icon.file==932
 and A.shownOf("buffs")[1].icon.file==931
api.GetAuraDataByAuraInstanceID=function(u,id) if id==32 then return {icon=932} end end
A.tick(); NS.LK.ticks["bui-unit-auras"].fn()
assert(F.target.auraIcons[2].icon.file==931 and F.target.auraIcons[3].icon.file==932)
api.GetUnitAuras=nil;api.GetAuraSlots=nil;api.GetUnitAuraInstanceIDs=function() return {} end
__fire("UNIT_AURA","player",{removedAuraInstanceIDs={31,32,33}}); A.tick()
local gone=F.player.auraCount==0 and #A.shownOf("buffs")==0 and #A.shownOf("debuffs")==0
return cached,refreshed,swapped,slots,gone""",nsslots)
check("Both combat rows handle missing details, target swaps, packed debuffs, paged slots and removals",r==(True,)*5,r)
r = lua(L61, """local A=NS.auras
local game,custom=A.native,A.custom
local attached=BuffFrame:GetParent()==game and DebuffFrame:GetParent()==game and
 A.frames.buffs:GetParent()==custom and A.frames.debuffs.display:GetParent()==custom
BuffFrame:SetParent(UIParent)
local kept=BuffFrame:GetParent()==game
NS.set('auras','show','ooc')
local off=not __drivers[game] and not __drivers[custom] and not game:IsShown() and custom:IsShown()
NS.set('auras','show','combat')
return attached,kept,off,__drivers[game],__drivers[custom]""",ns61)
check("Native combat rows and custom rows have opposite visibility and respect Show",r==(True,True,True,"[combat] show; hide","[combat] hide; show"),r)
L62, ns62 = boot(saved="{schema = 2, setupDone = true, profiles = {Default = {mods = {auras = {enabled = false}}, pos = {}}}}", before=AURAS)
r = lua(L62, "return NS.modules.auras.state, BeautifulUI_Buffs == nil, NS.taken.BuffFrame == nil", ns62)
check("(1.60) buffs and debuffs off: nothing is built and the game's icons stay", r == ("off", True, True), r)
# ---------------------------------------------------------------- 1.58.0: the Social windows (friends list, Chat Channels)
L59, ns59 = boot(saved="{schema = 2, setupDone = true}", before="""
local function kids(f, ...) rawset(f, '_kids', {...}) end
local function btn(name, parent) local b = CreateFrame('Button', name, parent); rawset(b, 'GetObjectType', function() return 'Button' end)
  b.Left = b:CreateTexture(nil, 'BACKGROUND'); b.Middle = b:CreateTexture(nil, 'BACKGROUND'); b.Right = b:CreateTexture(nil, 'BACKGROUND')
  b.fs = b:CreateFontString(); function b:GetFontString() return self.fs end; return b end
FriendsFrame = CreateFrame('Frame', 'FriendsFrame', UIParent)
FriendsFrame.NineSlice = CreateFrame('Frame', nil, FriendsFrame); FriendsFrame.NineSlice.TopEdge = FriendsFrame.NineSlice:CreateTexture(nil, 'BORDER')
FriendsFrame.PortraitContainer = CreateFrame('Frame', nil, FriendsFrame); __ring = FriendsFrame.PortraitContainer:CreateTexture(nil, 'OVERLAY')
FriendsFrame.Inset = CreateFrame('Frame', nil, FriendsFrame); FriendsFrame.Inset.Bg = FriendsFrame.Inset:CreateTexture(nil, 'BACKGROUND')
FriendsFrame.CloseButton = CreateFrame('Button', nil, FriendsFrame); __x = FriendsFrame.CloseButton:CreateTexture(nil, 'ARTWORK')
FriendsFrameAddFriendButton = btn('FriendsFrameAddFriendButton', FriendsFrame)
__list = CreateFrame('Frame', 'FriendsListFrame', FriendsFrame)
__sb = CreateFrame('Frame', nil, __list); __sb.Track = CreateFrame('Frame', nil, __sb); __sb.Back = CreateFrame('Button', nil, __sb)
__sb.Track.Thumb = CreateFrame('Frame', nil, __sb.Track); __thumb = __sb.Track.Thumb:CreateTexture(nil, 'ARTWORK')
__late = btn(nil, __list)
kids(FriendsFrame, FriendsFrame.NineSlice, FriendsFrame.Inset, __list); kids(__list, __sb)
FriendsFrameTab1 = CreateFrame('Button', 'FriendsFrameTab1', FriendsFrame); FriendsFrameTab1:SetSize(40, 40)
FriendsFrameTab1.Background = FriendsFrameTab1:CreateTexture(nil, 'BACKGROUND'); FriendsFrame.selectedTab = 1
function FriendsFrame_UpdateFriendButton(b) end""")
r = lua(L59, """SocialUIFrame = CreateFrame("Frame","SocialUIFrame",UIParent)
SocialUIFrame.NineSlice = CreateFrame("Frame",nil,SocialUIFrame)
local row=CreateFrame("Button",nil,SocialUIFrame)
row.Background=row:CreateTexture();row.TextHolder={};row.PresenceHolder={}
function SocialUIFrame:GetChildren() return row end
__fire("ADDON_LOADED","Blizzard_SocialUI")
local d=NS.skins.done.SocialUIFrame
return d and d.socialOk, row.Background:GetAlpha()""",ns59)
check("Late Forever social window and friend cards use the Friends skin",r==(True,0),r)
r = lua(L59, """local d = NS.skins.done.FriendsFrame
local a = {FriendsFrame.NineSlice:GetAlpha(), FriendsFrame.NineSlice.TopEdge:GetAlpha(), __ring:GetAlpha(), FriendsFrame.Inset.Bg:GetAlpha(),
  FriendsFrameAddFriendButton.Left:GetAlpha(), rawget(FriendsFrameAddFriendButton, 'buiCard') ~= nil, FriendsFrameAddFriendButton.fs.color[1] == NS.kit.C.text[1],
  __thumb:GetAlpha(), rawget(FriendsFrameTab1, 'buiCard') ~= nil, rawget(FriendsFrameTab1, 'buiCard').sel.shown, rawget(FriendsFrame.CloseButton, 'buiCard') ~= nil}
return d ~= nil, unpack(a)""", ns59)
check("(1.60.1) the friends list: its border, portrait and inset fade; red buttons, the scroll bar, the tabs and the close button are dressed",
      r == (True, 0, 0, 0, 0, 0, True, True, 0, True, True, True), r)
r = lua(L59, """local d = NS.skins.done.FriendsFrame
FriendsFrame.NineSlice.TopEdge:SetAlpha(1); rawset(__list, '_kids', {__sb, __late}); FriendsFrame:GetScript('OnShow')
for _, f in pairs(FriendsFrame.hooks or {}) do end
NS.skins.socialRefresh(d)
local a = FriendsFrame.NineSlice.TopEdge:GetAlpha(); local late = rawget(__late, 'buiCard') ~= nil
NS.set('skins', 'friends', false); local off = {FriendsFrame.NineSlice:GetAlpha(), __ring:GetAlpha(), rawget(FriendsFrameAddFriendButton, 'buiCard').shown}
NS.set('skins', 'friends', true)
return a, late, off[1], off[2], off[3], FriendsFrame.NineSlice:GetAlpha(), NS.skins.err""", ns59)
check("(1.60.1) opening the friends list again fades the border the game drew back and dresses buttons made since; off gives the art back",
      r == (0, True, 1, 1, False, 0, None), r)
r = lua(L59, """ChannelFrame = CreateFrame('Frame', 'ChannelFrame', UIParent); ChannelFrame.NineSlice = CreateFrame('Frame', nil, ChannelFrame)
ChannelFrame.LeftInset = CreateFrame('Frame', nil, ChannelFrame); ChannelFrame.LeftInset.Bg = ChannelFrame.LeftInset:CreateTexture(nil, 'BACKGROUND')
ChannelFrame.NewButton = CreateFrame('Button', nil, ChannelFrame); ChannelFrame.NewButton.Left = ChannelFrame.NewButton:CreateTexture(nil, 'BACKGROUND')
ChannelFrame.ChannelList = CreateFrame('Frame', nil, ChannelFrame); local box = CreateFrame('Frame', nil, ChannelFrame.ChannelList); ChannelFrame.ChannelList.ScrollBox = box
__head = CreateFrame('Button', nil, box); __head.Left = __head:CreateTexture(nil, 'BACKGROUND')
function box:ForEachFrame(fn) fn(__head) end
__fire('ADDON_LOADED', 'Blizzard_Channels')
local d = NS.skins.done.ChannelFrame
return d ~= nil, ChannelFrame.NineSlice:GetAlpha(), ChannelFrame.LeftInset.Bg:GetAlpha(), ChannelFrame.NewButton.Left:GetAlpha(), rawget(ChannelFrame.NewButton, 'buiCard') ~= nil,
  __head.Left:GetAlpha(), rawget(__head, 'buiRow'), NS.skins.err""", ns59)
check("(1.60.1) Chat Channels dresses when the game loads it: border and insets fade, New and Settings buttons and the channel headers get slate",
      r == (True, 0, 0, 0, True, 0, True, None), r)
r = lua(L59, "NS.ui.open('skins'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'skins' then return c.status, c.detail end end", ns59)
check("(1.60.1) the self-check lists the Social windows' parts and the friends list as it is now", r[0] == "pass" and "FriendsFrame parts: border" in r[1] and "ChannelFrame parts" in r[1] and "friends now: dressed true, same frame true" in r[1], r)
check("no errors from 1.58.0", ns59.lastError is None, ns59.lastError)

# ---------------------------------------------------------------- 1.60.2: a darker well behind the chat lines
L60, ns60 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L60, """local card = NS.chat.cards[1]; local w = card and card.well
if not w then return false end
local p = w.points or {}; return p[1] and p[1][1], p[1] and p[1][2] == NS.chat.base(1), p[2] and p[2][1], w:GetParent() == card, w:GetFrameLevel() == card:GetFrameLevel()""", ns60)
check("(1.60.2) the chat card has a darker well behind its lines, the size of the chat window, under the text", r == ("TOPLEFT", True, "BOTTOMRIGHT", True, True), r)
check("no errors from 1.60.2", ns60.lastError is None, ns60.lastError)

# ---------------------------------------------------------------- 1.60.3: Guild & Communities
L61, ns61 = boot(saved="{schema = 2, setupDone = true}")
r = lua(L61, """CommunitiesFrame = CreateFrame('Frame', 'CommunitiesFrame', UIParent); CommunitiesFrame.NineSlice = CreateFrame('Frame', nil, CommunitiesFrame)
CommunitiesFrame.PortraitOverlay = CreateFrame('Frame', nil, CommunitiesFrame)
CommunitiesFrame.ChatTab = CreateFrame('Button', nil, CommunitiesFrame); CommunitiesFrame.ChatTab:SetSize(40, 40)
local ck = true; function CommunitiesFrame.ChatTab:GetChecked() return ck end
CommunitiesFrame.InviteButton = CreateFrame('Button', nil, CommunitiesFrame); CommunitiesFrame.InviteButton.Left = CommunitiesFrame.InviteButton:CreateTexture(nil, 'BACKGROUND')
CommunitiesFrame.StreamDropdown = CreateFrame('Frame', nil, CommunitiesFrame); CommunitiesFrame.StreamDropdown.Background = CommunitiesFrame.StreamDropdown:CreateTexture(nil, 'BACKGROUND')
__fire('ADDON_LOADED', 'Blizzard_Communities')
local c = rawget(CommunitiesFrame.ChatTab, 'buiCard')
return NS.skins.done.CommunitiesFrame ~= nil, CommunitiesFrame.NineSlice:GetAlpha(), CommunitiesFrame.PortraitOverlay:GetAlpha(), c ~= nil and c.sel.shown,
  CommunitiesFrame.InviteButton.Left:GetAlpha(), CommunitiesFrame.StreamDropdown.Background:GetAlpha(), NS.skins.err""", ns61)
check("(1.60.3) Guild & Communities dresses when the game loads it: border, portrait, side tabs (chosen one marked), Invite Member and the channel drop-down",
      r == (True, 0, 0, True, 0, 0, None), r)
check("no errors from 1.60.3", ns61.lastError is None, ns61.lastError)

# ---------------------------------------------------------------- 1.60.5: mail and the merchant get the full dressing
L62, ns62 = boot(saved="{schema = 2, setupDone = true}", before="""
InboxFrameBg = MailFrame:CreateTexture(nil, 'BACKGROUND'); MailFrame.NineSlice = CreateFrame('Frame', nil, MailFrame)
MailFrame.PortraitContainer = CreateFrame('Frame', nil, MailFrame)
OpenAllMail = CreateFrame('Button', 'OpenAllMail', MailFrame); OpenAllMail.Left = OpenAllMail:CreateTexture(nil, 'BACKGROUND'); OpenAllMail.Right = OpenAllMail:CreateTexture(nil, 'BACKGROUND')
MailFrameTab1 = CreateFrame('Button', 'MailFrameTab1', MailFrame); MailFrameTab1.Left = MailFrameTab1:CreateTexture(nil, 'BACKGROUND')""")
r = lua(L62, """local d = NS.skins.done.MailFrame
local a = {d ~= nil and d.socialOk, InboxFrameBg:GetAlpha(), MailFrame.NineSlice.shown, MailFrame.PortraitContainer.shown, OpenAllMail.Left:GetAlpha(),
  rawget(OpenAllMail, 'buiCard') ~= nil, rawget(MailFrameTab1, 'buiCard') ~= nil}
NS.set('skins', 'mail', false); local b = {InboxFrameBg:GetAlpha(), MailFrame.NineSlice.shown}; NS.set('skins', 'mail', true)
return a[1], a[2], a[3], a[4], a[5], a[6], a[7], b[1], b[2], NS.skins.errs == nil""", ns62)
check("(1.60.5) the mailbox: parchment, border and portrait go, Open All and the tabs are slate; off gives them back",
      r == (True, 0, False, False, 0, True, True, 1, True, True), r)
r = lua(L62, "NS.ui.open('skins'); local run = NS.selfCheck.run(); for _, c in ipairs(run.checks) do if c.id == 'skins' then return c.status, c.detail end end", ns62)
check("(1.60.5) the self-check lists the mailbox parts", r[0] == "pass" and "MailFrame parts" in r[1], r)
check("no errors from 1.60.5", ns62.lastError is None, ns62.lastError)

print()
if FAILS:
    print("%d failed: %s" % (len(FAILS), ", ".join(FAILS)))
    sys.exit(1)
print("all passed")
