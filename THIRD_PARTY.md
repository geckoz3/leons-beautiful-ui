# Third-party code and art

Leon's Beautiful UI is licensed under the GNU General Public License version 3 (`LICENSE`), like Leon's Academy and
Leon's Loot Goblin. Everything below is compatible with it.

- **Leon's Academy** (https://github.com/geckoz3/bulwark-leons-theory-crafting-academy, GPL-3.0, same author) and
  **Leon's Loot Goblin** (https://github.com/geckoz3/leon-s-loot-goblin, GPL-3.0, same author): LeonKit's skin, themes,
  theme art list, widgets and window (`leonkit/`, from Loot Goblin 2.16.0's `Kit.lua`, `Core.lua` and `UI.lua`),
  `tools/build_media.py`, `tools/ship.py`, `tools/read_selfcheck.py`, the release workflow and the test harness
  (`tests/mock_frames.lua`).
- **Great Vibes** (https://github.com/googlefonts/great-vibes) by Robert Leuschke, SIL Open Font License 1.1: the
  window title's script font, `leonkit/Fonts/GreatVibes-Regular.ttf` (copied to `addon/BeautifulUI/Fonts/`), license
  in `GreatVibes-OFL.txt` beside it.
- **Inter** (https://github.com/rsms/inter, release 4.1) by Rasmus Andersson and the Inter project authors, SIL Open
  Font License 1.1: the text, `leonkit/Fonts/Inter-Regular.ttf` and `Inter-SemiBold.ttf`, license in `Inter-OFL.txt`.
- **Media** (`leonkit/Media/r*.tga`): our own rounded shapes, drawn by `tools/build_media.py`.
- **EllesmereUI** (all rights reserved) is the feature reference the plan was made from: which parts a full UI suite
  has. No code, art, data or wording from it is used. Beautiful UI only reads the game's addon list to stay off beside
  its parts (`NS.other` in `Core.lua`).
- The info bar reads other addons' launchers through the **LibDataBroker-1.1** library when another addon has loaded
  it; Beautiful UI ships no copy of it and registers nothing there.

The addon sends nothing anywhere.
