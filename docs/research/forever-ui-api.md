# What Beautiful UI assumes about Forever's client

WoW: Forever runs a modern client (`## Interface: 16001`) with classic-era content. Everything below is what 1.0.0
and 1.1 rely on. "Assumed" means it's how the modern client works and nothing on Forever has confirmed it yet: the
self-check (`/bui selftest`, then `tools/read_selfcheck.py`) reports each one. Update this file in the pull request
that settles one.

| # | What | Used by | Status |
|---|---|---|---|
| 1 | `SecureUnitButtonTemplate` with `unit`, `*type1 = target`, `*type2 = togglemenu` gives click-to-target and the unit menu | Unit frames | Assumed (check `unitframes`) |
| 2 | `RegisterUnitWatch` shows and hides target and target-of-target frames with their unit, in combat too | Unit frames | Assumed |
| 3 | Moving `PlayerFrame`, `TargetFrame` and `PlayerCastingBarFrame` (or `CastingBarFrame`) under a hidden frame hides them without taint, and moving them back restores them | Unit frames | Assumed (check `unitframes` lists the ones hidden) |
| 4 | `issecretvalue` exists; health and power can be hidden in combat; hidden values may go into `StatusBar:SetValue`, `SetFormattedText` and `AbbreviateLargeNumbers` | Unit frames | Assumed (check `api` and the hidden-value count) |
| 5 | `UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)` gives a percent even when health is hidden | Unit frames | Unknown; without it the percent is left out while hidden |
| 6 | `UnitCastingInfo` / `UnitChannelInfo` give name, text, texture, start and end in milliseconds; the target's may be hidden in combat (then its bar stays hidden) | Cast bars | Assumed |
| 7 | `Minimap` can be moved into our frame, resized, and masked with `SetMaskTexture` (square: a white texture; round: `TempPortraitAlphaMask`) | Minimap | Assumed (check `minimap`) |
| 8 | The names of the map's decorations and buttons (`MinimapBorder`, `MinimapCluster.BorderTop`, `MiniMapTracking`, `MiniMapMailFrame`, `GameTimeFrame`, ...) | Minimap | Unknown: the self-check counts the decorations hidden and lists the buttons found; adjust `MM.DECOR` and `MM.KEEP` |
| 9 | Other addons' minimap buttons are children of `Minimap` named `LibDBIcon10_*` or `*MinimapButton` | Minimap | Assumed (check counts the buttons gathered) |
| 10 | `C_AddOns.GetNumAddOns`, `GetAddOnInfo`, `IsAddOnLoaded` list loaded addons | Running beside | Assumed |
| 11 | The other UI suite's part folders contain `Minimap`, `UnitFrame`, `DataBar` or `DataText` in their names (`NS.OTHER` words in Core.lua) | Running beside | **Guess**: check `beside` lists the loaded folder names; fix the words in the module definitions |
| 12 | `GetInventoryItemDurability`, `GetMoney`, `GetNetStats`, `GetFramerate`, `GetGameTime` | Info bar | Assumed |
| 13 | `ToggleCalendar` opens the calendar; `ToggleCharacter("PaperDollFrame")` the character window | Info bar | Assumed |
| 14 | Fonts and `.tga` files in the addon folder load after a full restart (they did for Leon's Academy and Loot Goblin) | Everything | Confirmed for the other two addons (check `files`) |
| 15 | `FocusFrame` and `PetFrame` exist and hide the same way as the player frame; `PLAYER_FOCUS_CHANGED` and `UNIT_PET` fire. If Forever has no focus, the focus frame simply never shows | Unit frames (1.1) | Assumed (check `unitframes` lists the frames hidden) |
| 16 | The game's party frames are `PartyFrame` (modern) or `PartyMemberFrame1`-`4` (older), plus `CompactPartyFrame` with raid-style party frames on; whichever exist are hidden | Party frames | Unknown: check `party` lists the ones found |
| 17 | `RegisterStateDriver(frame, "visibility", "[group:raid] hide; [group] show; hide")` shows the party block only in a group, in combat too | Party frames | Assumed (check `party`) |
| 18 | `UnitInRange` gives (in range, checked) for party members; a range it can't tell counts as near | Party frames | Assumed (check `party`) |
| 19 | The other UI suite's group-frames folder contains `Raid` or `Party` in its name | Running beside | **Guess**, like row 11 |

The self-check also saves every Lua error that mentions the addon's folder while you play.
