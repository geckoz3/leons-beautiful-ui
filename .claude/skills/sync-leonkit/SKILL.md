---
name: sync-leonkit
description: Model-invoked. Change LeonKit (the shared core of Leon's Beautiful UI, Leon's Academy and Leon's Loot Goblin) and copy it into the addons.
---

# Change and copy LeonKit

LeonKit's only source is `leonkit/` in this repo: `LeonKit.lua`, `Skin.lua`, `Widgets.lua`, `Window.lua`, plus
`Fonts/` and `Media/` (`tools/build_media.py` draws Media). Each addon carries a copy (an embedded library); at load
the copy with the highest MINOR defines the library for all of them.

1. Change `leonkit/`, never a copy inside an addon. Bump `MINOR` in `leonkit/LeonKit.lua` with every change that
   reaches players, so the newest copy wins in game whichever addon loads first.
2. Keep old callers working: a function's name and arguments stay; add new ones beside them. An addon that loads an
   older copy runs the newest one's functions.
3. `python tools/sync_leonkit.py` copies it into `addon/BeautifulUI/`; the tests fail while the copy differs.
4. Another addon: `python tools/sync_leonkit.py --to <that repo>/addon/<Code>`, in a pull request in that repo, with
   its own tests. Its TOC lists `LeonKit\LeonKit.lua`, `Skin.lua`, `Widgets.lua`, `Window.lua` first, and it calls
   `LeonKit["LeonKit-1"].attach(NS, {name, prefix, look, themeKey})`. A new file in its folder needs a full restart.
5. Words LeonKit shows go through the addon's `NS.L` when it has one (`SK.T`); list them in that addon's text table.
