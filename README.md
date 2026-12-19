# Leon's Beautiful UI

A clean, modern UI suite for **WoW: Forever**, in the Soft Slate look of
[Leon's Academy](https://github.com/geckoz3/bulwark-leons-theory-crafting-academy) and
[Leon's Loot Goblin](https://github.com/geckoz3/leon-s-loot-goblin): fewer settings, good defaults, and every frame
moved by dragging it.

`/bui` opens the settings; `/bui move` moves frames; `/bui help` lists the commands.

## In 1.11

| Part | What it does |
|---|---|
| Unit frames | Player, target, target of target, focus and pet in place of the game's, with power bars, your cast bar and thin cast bars under the target and the focus |
| Party frames | Your group in one block: down or across, three sizes, health as a percent, range fade, the leader's crown, buffs and debuffs beside each member, optionally your own frame first |
| Raid frames | Your raid group by group in one block: groups side by side or stacked, three sizes, debuffs inside each frame, the party's health text, range fade and Show |
| Action bars | The game's own buttons in Beautiful UI's bars: 1 to 3 at the bottom, two side bars, pet and stance bars, three sizes, short keybind text |
| Minimap | The game's map square in a card or round, three sizes, the zone's name, wheel zoom, addon buttons gathered |
| Info bar | Time, gold, your lowest durability, frame rate and latency, and your addons' buttons, under the map or at the top |
| Tooltips | The game's tooltips in the Soft Slate look, edged by item quality or unit colour, at their own spot or the mouse, with a health bar and a target line |
| Chat | A card behind each chat window, flat tabs, three text sizes, clickable web links to copy, a copy button |
| Nameplates | Slim plates over the game's nameplates: health in friend-or-foe, class or threat colours, health text, cast bars, your debuffs, raid markers, your target edged in your theme |
| Game windows | Character, spellbook, talents, mail, merchant and the game menu on a Soft Slate card with their frame art faded, each on or off at once |
| Bags | Our own bag window: sections (new items, gear, consumables, trade goods, quest items, junk, other) or one grid, item level and upgrade arrows, quality edges, search, Sort, bag bar, free slots, gold, Sell junk; the bank in the same kind of window; every character's bags and bank, and item counts in tooltips |
| Quest tracker | The game's quest tracker on a card at its own spot under the minimap, faint or hidden in a fight |
| Buff reminders | Icons in the middle of the screen for your class's missing buffs, a weapon poison or imbue, and Well Fed in dungeons, out of a fight |
| Move frames | Each frame shows a preview of itself (sample unit frames, filled bars, a cast, a tooltip, quests and bags at their real size); drag, snap to a grid, nudge with the arrow keys, click a frame for its settings beside it |
| Layouts | Centred, Classic and Compact: every frame's place and size in one click, or three setup questions that pick one |
| Show | Always, in combat, out of combat or on mouse over, for the unit frames, party, action bars and info bar |
| Profiles | One shared layout, or one per character or per talent spec, shared with others as a line of text |
| Undo | Takes back your last change: a setting, a layout, a frame move, a card's Reset or a profile reset |
| Look | Your class's theme by default (or any of 20), rounded or square edges, Inter or the game's font |

Every part of the plan is in. A damage meter and a cooldown viewer are kept for a later release (the cooldown
viewer only if the game turns out to have one to restyle; the self-check looks for it).

While you build your UI, Beautiful UI runs beside another full UI addon: each part stays off while the other addon's
matching part is loaded.

## Develop

- Read `AGENTS.md` (layout, the rules that bite, shipping) and `GLOSSARY.md`.
- Tests: `pip install lupa`, then `python tests/test_addon.py` (must end with `all passed`).
- LeonKit, the code all three of Leon's addons share, lives in `leonkit/`; `python tools/sync_leonkit.py` copies it
  into the addon (and, with `--to`, into the others).
