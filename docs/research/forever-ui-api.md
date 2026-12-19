# What Beautiful UI assumes about Forever's client

WoW: Forever runs a modern client (`## Interface: 16001`) with classic-era content. Everything below is what 1.0.0
to 1.4 rely on. "Assumed" means it's how the modern client works and nothing on Forever has confirmed it yet: the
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
| 20 | `C_UnitAuras.GetAuraDataByIndex(unit, i, filter)` gives `icon`, `applications`, `dispelName`, `duration`, `expirationTime`, `auraInstanceID`; `UnitAura` is the fallback. Filters `HARMFUL`, `HARMFUL\|RAID` (removable by you), `HELPFUL`, `HELPFUL\|PLAYER` | Party buffs and debuffs (1.2) | Assumed (check `auras` lists which calls exist) |
| 21 | Aura values may be hidden in combat: the picture still goes to `SetTexture`; a hidden timer goes to `Cooldown:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(...))` where both exist, else no swipe | Party buffs and debuffs | Unknown (check `auras`) |
| 22 | The game's action buttons are `ActionButton1`-`12`, `MultiBarBottomLeftButton`, `MultiBarBottomRightButton`, `MultiBarRightButton`, `MultiBarLeftButton` (1-12), `StanceButton1`-`10`, `PetActionButton1`-`10`, and keep working (actions, keybinds, cooldowns, main-bar paging) after `SetParent` into our bar out of combat | Action bars (1.2) | Assumed (check `actionbars` counts the buttons found and any the game moved back) |
| 23 | Their old bars are `MainActionBar` or `MainMenuBar`, `MultiBarBottomLeft`, `MultiBarBottomRight`, `MultiBarRight`, `MultiBarLeft`, `StanceBar` or `StanceBarFrame`, `PetActionBar` or `PetActionBarFrame`. With `MicroMenuContainer`, `MicroMenu` or `BagsBar` present the whole main bar is hidden; without, only its art (`MainMenuBarTexture0`-`3`, end caps, page number) and page arrows go, because the micro menu and bags still sit on it | Action bars | **Unknown**: check `actionbars` says which kind of client and lists what was hidden |
| 24 | A button's keybind text is rewritten by its `UpdateHotkeys` method (modern) or `ActionButton_UpdateHotkeys` / `PetActionButton_SetHotkeys` (older); we shorten it after | Action bars | Assumed (check `actionbars` says which hook took) |
| 25 | `RegisterStateDriver(bar, "visibility", "[pet] show; hide")` shows the pet bar only with a pet; a modern client's bars call `UpdateGridLayout` when they lay their buttons out again (hooked to put ours back) | Action bars | Assumed |
| 26 | `MouseIsOver(frame)` and `UnitAffectingCombat("player")` for Show; `SetAlpha` on secure frames works in combat | Show (1.2) | Assumed |
| 27 | `raid1`-`raid40` secure unit buttons with `RegisterUnitWatch` show raid members; `GetRaidRosterInfo(i)` gives the subgroup third; `RegisterStateDriver(holder, "visibility", "[group:raid] show; hide")` | Raid frames (1.3) | Assumed (check `raid` counts members in the roster) |
| 28 | The game's raid frames are `CompactRaidFrameContainer` (hidden); `CompactRaidFrameManager` (raid tools) is left alone | Raid frames | Unknown: check `raid` lists the ones found |
| 29 | Talent specs: `GetNumSpecializations` / `GetSpecialization` / `GetSpecializationInfo` (modern), else `GetNumTalentGroups` / `GetActiveTalentGroup` (dual spec); `PLAYER_SPECIALIZATION_CHANGED` or `ACTIVE_TALENT_GROUP_CHANGED` fire on a change | Profiles > Talent specs (1.3) | **Unknown**: check `specs` says which calls this client has |
| 30 | The game's tooltips (`GameTooltip`, `ItemRefTooltip`, `ShoppingTooltip1`-`2`, ...) draw their border with a `NineSlice` child we can fade; a child frame one level under the tooltip draws behind its text | Tooltips (1.4) | Assumed (check `tooltips` lists which were restyled) |
| 31 | Tooltip contents: `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item/Unit, fn)` (modern), else `OnTooltipSetItem` / `OnTooltipSetUnit`; `GameTooltip:GetItem()`, `GetUnit()`; `GameTooltip_SetDefaultAnchor` can be post-hooked to move the tooltip | Tooltips | Unknown: check `tooltips` says which way it reads them |
| 32 | Chat windows are `ChatFrame1`-`NUM_CHAT_WINDOWS` with art named `ChatFrame1Background` and so on, tabs `ChatFrame1Tab` (`Left`, `Middle`, `Right`, ...), typing boxes `ChatFrame1EditBox` (`ChatFrame1EditBoxLeft`, ...); `SetFading`, `SetFont`, `GetNumMessages`, `GetMessageInfo` | Chat (1.4) | Assumed (check `chat` counts the art faded and the lines it can read) |
| 33 | `ChatFrame_AddMessageEventFilter` can rewrite a line; a link `\|Haddon:BeautifulUI:url:...\|h` reaches us through `EventRegistry`'s `SetItemRef` callback (modern) or a post-hook of `SetItemRef` without the game erroring on it | Chat links | **Unknown**: check `chat` says how clicks are heard; click a link in game |

The self-check also saves every Lua error that mentions the addon's folder while you play.
