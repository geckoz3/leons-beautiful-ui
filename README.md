# Leon's Beautiful UI

A clean, modern UI suite for **WoW: Forever**, in the Soft Slate look of
[Leon's Academy](https://github.com/geckoz3/bulwark-leons-theory-crafting-academy) and
[Leon's Loot Goblin](https://github.com/geckoz3/leon-s-loot-goblin): fewer settings, good defaults, and every frame
moved by dragging it.

`/bui` opens the settings; `/bui move` moves frames; `/bui help` lists the commands.

## In 1.0.0

| Part | What it does |
|---|---|
| Unit frames | Player, target and target of target in place of the game's, with power bars, your cast bar and the target's |
| Minimap | The game's map square in a card or round, three sizes, the zone's name, wheel zoom, addon buttons gathered |
| Info bar | Time, gold, your lowest durability, frame rate and latency, and your addons' buttons, under the map or at the top |
| Move frames | Drag, snap to a grid, nudge with the arrow keys, click a frame for its settings beside it |
| Layouts | Centred, Classic and Compact: every frame's place and size in one click |
| Profiles | One shared layout, or one per character |
| Look | Your class's theme by default (or any of 20), rounded or square edges, Inter or the game's font |

Party, action bars, raid, tooltips, chat, nameplates, the game's windows, bags, the quest tracker and buff reminders
follow, one part a release (see the Guide page in game).

While you build your UI, Beautiful UI runs beside another full UI addon: each part stays off while the other addon's
matching part is loaded.

## Develop

- Read `AGENTS.md` (layout, the rules that bite, shipping) and `GLOSSARY.md`.
- Tests: `pip install lupa`, then `python tests/test_addon.py` (must end with `all passed`).
- LeonKit, the code all three of Leon's addons share, lives in `leonkit/`; `python tools/sync_leonkit.py` copies it
  into the addon (and, with `--to`, into the others).
