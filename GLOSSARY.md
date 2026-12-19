# Glossary

The words the addon, its code, commits and our conversations use. Use these; don't invent synonyms.

- **Module**: one part of the screen Beautiful UI draws (Unit frames, Minimap, Info bar...), one file in `Modules\`.
  **On** (running), **Off** (the game's own frame), **later** (a placeholder for a later release), **beside** (off
  because another UI addon's matching part is loaded), **failed** (it errored at start; see the self-check).
- **Settings window**: the window `/bui` opens. **Page**: one entry of its sidebar. **Card**: a box of choices on a
  page, with a heading, a note, at most 8 choices, **More** for the rest and **Reset**.
- **Setting**: one choice, declared once in `Settings.lua` (`NS.opt`). **Budget**: how many settings a group may have.
- **Quick**: the first page: layout, scale, modules.
- **Look**: theme, picture, game art, edges, font, bars. Shared by every module (and, through the API, by Leon's
  other addons).
- **Theme**: the colour through everything. **Your class**: the theme of the class you log in on (the default).
- **Edges**: Rounded (the Soft Slate look) or Square.
- **Layout** (code: preset): Centred, Classic or Compact: every frame's place and size.
- **Move frames** (code: mover, unlock): the mode where frames get **boxes** to drag, **nudge** and click. **Grid**:
  the snap size. **Click to edit**: a frame's settings card beside its box.
- **Profile**: a whole layout: settings and positions. **Default** is the shared one.
- **Unit frames**: the player, target, **target of target** (ToT), **focus** and **pet** frames. **Cast bar**: yours;
  **target and focus casts**: the thin bars under those frames.
- **Party frames** (code: party): the group's frames. **Block** (code: holder): all of them together, moved as one.
  **Include yourself**: your own frame first in the block.
- **Undo**: takes back the newest **step** (one change, or several made together such as a layout or a card's Reset).
- **Info bar**: the strip under the map (or at the top) with **cells** (time, gold, durability, speed) and
  **launchers** (other addons' buttons).
- **Gathered buttons**: other addons' minimap buttons, collected into the button at the map's corner.
- **Beside**: running next to another full UI addon, each module off while its match is loaded.
- **Hidden value** (code: secret value): a number the game hides from addons in combat.
- **LeonKit**: the shared core of Leon's three addons, source in `leonkit/`, copied into each.
