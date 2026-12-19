# Changelog

Leon's Beautiful UI. Newest first. Version numbers: MAJOR for something new, MINOR for new or updated features, PATCH
for fixes and restyles.

## 1.0.0 (2026-12-19)

The first release: Beautiful UI's settings window, move-frames mode, layouts, profiles, the minimap, the info bar and
the player, target and target-of-target frames. Nothing else of the game's UI changes yet.

- **Settings window** (`/bui`, or the game's addon menu by the minimap): Quick, Look, Unit frames, Minimap and info
  bar, Profiles and Guide. Each page is a few cards; each card shows at most 8 choices, keeps rarer ones behind
  **More**, and has a **Reset**. Hover a choice's name for what it does. **Reload UI** and **Move frames** sit in the
  header, and the line under it says when a change is waiting for a reload.
- **Quick**: **Layout** (Centred, Classic or Compact) moves every frame to that layout's place and size; **Scale**
  sizes every frame Beautiful UI draws (70% to 140%), without touching the game's own UI scale; **Modules** shows each
  part's state (on, off, coming in a later release, or off beside another UI addon) with its on/off switch.
- **Look**: **Theme** starts as **Your class** (the class you log in on) and offers the 20 themes of Leon's other
  addons; **Picture behind the settings window** and **Game art** (Off, Soft, Medium, Strong) for the loading screen
  behind the window; **Edges** (Rounded or Square), **Font** (Inter or the game's) and **Bars** (Smooth or Flat).
- **Move frames** (`/bui move`): every frame gets a box you drag; it snaps to a **Grid** of 8, 16 or 32 points (or
  Off), the arrow keys nudge the frame you clicked by 1 point (10 with Shift), and clicking a frame opens its settings
  beside it with **Reset position**. It closes when combat starts. Moves are saved in the profile.
- **Profiles**: every character shares **Default** until you make a **New profile** (a copy of the one in use).
  Switch profiles per character, **Reset this profile** and **Delete this profile** (two clicks each; Default can't be
  deleted). **New characters** start on the shared profile or get one of their own.
- **Unit frames**: player, target and target-of-target frames in place of the game's: click to target, right-click
  for the menu. Small, medium or large; **Health text** (both, health, percent or none); **Health colour** (class and
  friend-or-foe colours, or your theme's); **Power bars**; your **Cast bar** on its own; the **Target's casts** under
  the target frame; the **Level** beside the name. In fights where the game hides exact health from addons, the bars
  still move and the numbers come from the game.
- **Minimap**: the game's map, square in a card or round, in three sizes, with the **Zone name** across its top
  (coloured friendly, hostile or contested) and mouse-wheel zoom. Mail, tracking and the calendar move onto its
  corners. **Gather addon buttons** puts other addons' minimap buttons into one button at its corner.
- **Info bar**: time (hover for the server's, click for the calendar), gold, your most worn gear's durability (orange
  under 50%, red under 25%; click for your character), optionally frame rate and latency, and buttons for your other
  addons that offer one. **Under the map** (it follows the map) or at the **Top of the screen**.
- **Beside another UI addon**: while another full UI addon is loaded, each Beautiful UI part whose match it loads stays
  off, and the game's frame is left to it.
- **Guide**: every feature in a line or two, and what's coming in each release.
- **Self-check**: `/bui selftest`, then Reload UI, saves what works in this client for `tools/read_selfcheck.py`.
- Every later part (party, action bars, raid, tooltips, chat, nameplates, the game's windows, bags, quest tracker,
  buff reminders, cooldown viewer, damage meter) is already in the addon's file list, so the releases that bring them
  need only Reload UI, never a full restart.
