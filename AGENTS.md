# Working on Leon's Beautiful UI

A full UI suite for WoW: Forever, the player's own take on a big UI suite: fewer modules, about 135 settings in the
finished suite, good defaults, every frame placed by dragging it. Sister project of Leon's Academy (`D:\git\bulwark`)
and Leon's Loot Goblin (`D:\git\leon-s-loot-goblin`): same author, same look (Soft Slate), same way of working.
The plan, with the player's answers to its ten questions, is the Claude Doc "Leon's Beautiful UI: rebuild plan".

Read `GLOSSARY.md` first: use its words in code, commits and conversation. What we know about Forever's client for UI
work, and what's still a guess: `docs/research/forever-ui-api.md`. The shared skills (`wow-forever-api`,
`new-leons-addon`, `grill-me`) live in the workspace repo one folder up (`D:\git`).

## Decisions that shape the code (the player's, 18-19 December 2026)

- Code name **BeautifulUI** (folder, saved variables: never renamed), slash command **/bui**. Forever only
  (`## Interface: 16001`), one code path.
- **Runs beside another full UI addon while you build your UI**: each module stays off while that addon's matching part
  is loaded (`NS.other`, Core.lua). The other addon is all rights reserved: a feature reference only. Copy none of its
  code, art or wording, and don't name it in the addon's own text or docs (integration code, `THIRD_PARTY.md` and
  `docs/research/` may).
- **LeonKit** is the shared core of all three addons. Its source is `leonkit/` in this repo; `tools/sync_leonkit.py`
  copies it into each addon's folder (an embedded library, so the three stay fully separate installs). Moving Leon's
  Academy and Leon's Loot Goblin onto it is their own pull requests, in their repos.
- Default theme: the class you log in on (`look.theme = "class"`). Leon's Academy and Leon's Loot Goblin will offer a
  "Match Beautiful UI" theme through `BeautifulUI.API.v1.GetLook`.
- **Move-frames mode is our own** (from /bui or the settings window), no tie-in to the game's Edit Mode.
- **English, ready for translations**: every word the addon shows is in `Locale.lua` (`NS.L`, the guide in
  `NS.L.GUIDE`); a test fails on a word missing from it.
- Layouts (presets) by layout: Centred, Classic, Compact.
- Quality-of-life tools (threat meter, flight timer, zone levels and the like) go in **Leon's Academy**, not here.
  Damage meter and cooldown viewer: kept for a later release.

## Layout and flow

- `leonkit/`: LeonKit's source. `LeonKit.lua` (the library table and how copies share it, safe calls `V`/`raw`/`api`,
  each addon's event bus, the shared ticker, the combat queue `LK.safe`, money and time), `Skin.lua` (themes, the
  Soft Slate skin `SK`, square edges, the theme art, the theme and picture menus), `Widgets.lua` (the kit: card,
  button, seg, toggle, slider, dropdown, edit, list, chart, bar...), `Window.lua` (the window with header, sidebar and
  pages, the guide page, the self-check runner). Fonts and Media are copied with it.
- `addon/BeautifulUI/` load order (TOC): `LeonKit\*` (copied, never edited here), `Locale.lua` (`NS.L`), `Core.lua`
  (saved data and profiles, modules, `NS.hideGame`/`NS.giveBack`, scale, login, `/bui`, `BeautifulUI.API.v1`),
  `Settings.lua` (every setting, budgets, layouts), `Profiles.lua`, `Mover.lua` (move-frames mode), `Modules\*`
  (UnitFrames, Minimap, InfoBar, Party, ActionBars, Raid, Tooltips, Chat, Nameplates, Skins (game windows), Bags, QuestTracker, Reminders, then the placeholders of later releases), `Options.lua` (the settings
  window's pages, built from the settings list, the setup questions and the Share card), `SelfCheck.lua`.
- **Show** (`NS.fader`, Core.lua): a part's Show choice fades its frames by alpha only (never Show/Hide), so it works in
  combat and faded frames stay clickable. A frame joins with `NS.fader.add(frame, get)`.
- **Action bars** move the game's own buttons into our bars (`AB.take`) and dress them; they're never copied, so the
  game keeps doing actions, keybinds, cooldowns and paging. Bars placed by rule (they stack by size and count) give
  their place through `NS.posFor[id]` (Settings.lua's `NS.presetPos` asks it first).
- **Sharing a profile** (`NS.profiles.export` / `import`, Profiles.lua): our own writer and reader (never `loadstring`),
  and an import keeps only settings and places this version knows (`PR.clean`).
- Saved data: `BeautifulUIDB` = `{schema, profiles = {[name] = {mods = {[module] = {[key] = value}}, pos = {[frame] =
  {point, relPoint, x, y}}}}, chars = {[GUID] = {profile, name}}, newChars, win, setupDone, inv, bagFold, invite = {at, done}}`. Only changed settings are stored
  (`NS.set` drops a default), so new defaults reach everyone. A schema change adds `NS.MIGRATIONS[n]`.
- **Undo** (`NS.undo`, end of Settings.lua): `NS.set` records each change; anything else that changes the profile
  (positions, the theme and picture menus, Reset this profile) pushes its own step. Several changes made by one click
  go between `NS.undo.begin(label)` and `NS.undo.finish()`. Steps live for the session only and are cleared when the
  profile changes.
- **Settings are declared once** (`NS.opt` in Settings.lua) and the pages, the click-to-edit cards and the tests read
  that list. A card shows at most 8 before More. Each group has a budget (`NS.BUDGET`); a test fails over it.
- **Modules** register with `NS.module(key, {name, order, enable, disable, other, since})`. A module with `since` is a
  placeholder for a later release. Turning one on or off applies after Reload UI: an off module builds nothing and never
  touches the game's frame. Each frame a module draws calls `NS.scaleFrame` and `NS.mover.add`.
- **Bags** (1.12, Bags.lua) draw our own window, but every slot of your own bags is the game's item button
  (`ContainerFrameItemButtonTemplate` on a frame whose ID is the bag), so clicks, selling and other addons' marks keep
  working; the game's bag windows and bank stay under `NS.hidden` and our windows follow their opening and closing.
  Every character's bags and bank are saved for the whole account in `BeautifulUIDB.inv` (folded sections in
  `bagFold`), outside the profiles. A client that can't make the buttons keeps the 1.7 restyle (`B.mode`).
- **Unit buttons** are built once (`NS.uf.button` in UnitFrames.lua) and read their size, power bar, level and health
  text through their own functions (`f.dims`, `f.showPower`, `f.showLevel`, `f.hmode`), so party and raid frames
  reuse them with their own settings. Raid frames follow the party's health, range, debuff and Show choices.
- **Switching profile** (`NS.profiles.use`) emits `BUI_SET` for every setting that differs, so a module's own BUI_SET
  handler is all it needs to follow a switch (or a talent spec's profile, `PR.matchSpec`).

## Rules that bite

- **New files and TOC changes need a full game restart**; edits and version bumps need only Reload UI. Every module
  file of later releases is already in the TOC: put new code in them. Fonts and Media are in from 1.0.0.
- **Combat:** secure frames (the unit frames) can't be moved, resized, shown, hidden or reparented in combat. Do all of
  that through `NS.LK.safe(key, fn)`, which waits for the end of combat. Move-frames mode closes when combat starts.
- **Hidden values:** in combat the game can hide health, power and more. `NS.V` turns hidden values into nil (for our
  maths); `NS.raw` keeps them, only to hand straight to a widget (`StatusBar:SetValue`) or the game's own formatting
  (`SetFormattedText`, `AbbreviateLargeNumbers`). Never compare, add or divide one.
- **Restyling the game's windows** (tooltips, chat): a card in a child frame one level under the window, the
  window's own art faded with `NS.hideBit` (key prefix per module, so `NS.showBits(prefix)` gives it back), and
  post-hooks only. Read a game frame's fields with `rawget` (the mock answers unknown fields with functions).
- **The game's frames:** hide them by moving them under `NS.hidden` (`NS.hideGame`) and decorations with
  `NS.hideBit`; everything changed is remembered so it can go back. Never rewrite the game's frames or another addon's.
- **Corner pictures are 4, 8 and 12 only** (`SK.snap`); a test fails on any other. Square edges (`SK.square`) draw flat
  fills and `SK.lines` outlines: anything new must look right in both.
- **Lua 5.1 limits:** 200 locals, 60 upvalues per function. Keep state in module tables (`UF`, `MM`, `IB`, `MV`).
- **The mock's unknown fields are functions**: set every field the code tests (`f.casting = false`) when you make a
  frame, or a test passes for the wrong reason.
- **LeonKit:** change `leonkit/`, bump `MINOR` in `leonkit/LeonKit.lua`, run `tools/sync_leonkit.py`. A test fails when
  the addon's copy differs. Never edit `addon/BeautifulUI/LeonKit/`.
- **Words:** every word shown goes through `L["..."]` and is listed in `Locale.lua`. No other addon names there.
- **The public API** `BeautifulUI.API.v1` (GetLook, IsModuleOn): keep its answers stable, or add a v2.
- The repo uses SHA-256 commit ids: workflows check out with `git init --object-format=sha256`, not actions/checkout.

## Shipping

Every change is a pull request with a detailed description (the template's headings), then installed in the player's
AddOns folder (`F:\World of Warcraft\_forever_\Interface\AddOns\BeautifulUI`) once the player says it's time: the
`ship-addon` skill. One request, one pull request, one version. MAJOR for something new, MINOR for new or updated
features, PATCH for fixes and restyles; doc-only pull requests don't bump. Changelog and pull request text describe
what the player sees, in plain words; code names only in a fix's details. Each feature change updates its entry in
`NS.L.GUIDE`.

## Feedback loop

1. `python tests/test_addon.py` after every change. It must print `all passed`.
2. In game: `/bui selftest`, Reload UI, then `python tools/read_selfcheck.py` on the player's PC. A new module gets a
   check in `SelfCheck.lua`, guarded with `need()`.
3. Layout: a screenshot, in rounded and square edges, next to Leon's Academy and Leon's Loot Goblin.
