# Changelog

Leon's Beautiful UI. Newest first. Version numbers: MAJOR for something new, MINOR for new or updated features, PATCH
for fixes and restyles.

## 1.74.0 (2026-12-29)
Comment and Report issue buttons, and a one-time feedback window. Reload UI is enough.

- **Comment** and **Report issue** (new) sit under the header of the settings window, at the right. Each opens a small
  box with the address of Beautiful UI's CurseForge or GitHub page selected: press Ctrl+C, then paste it into your web
  browser.
- **Feedback window** (new): comes up once by itself, out of combat and outside instances, with the same two buttons and
  a link to Leon's Academy and Leon's Loot Goblin if you don't have them. New installs see it after three days.
  **Remind me later** brings it back in a week; closing it means it won't come up by itself again.
- **/bui feedback** (new) opens that window any time.

## 1.73.0 (2026-12-26)
You can see target markers on enemies again. Reload UI is enough.

- **Unit frames** (player, target, focus, bosses, party and raid) now show the unit's target marker on their top edge.
- **Fixed:** enemies marked in dungeons and raids showed no marker on their nameplate, so marking looked broken. The game
  hides an enemy's marker number from addons there, and Beautiful UI took that as no marker.

## 1.72.1 (2026-12-26)
Raid tools without the blocked action warning. Reload UI is enough.

- **Fixed:** clicking a target marker in Raid tools gave "BeautifulUI has been blocked from an action only available to
  the Blizzard UI" and set no marker. WoW no longer lets addon code call SetRaidTarget. The target markers, Clear marks,
  Ready check and Pull in 10 now go through the game's own secure buttons, like the floor markers.
- **Clear marks** takes every target marker off, including those on enemies you aren't targeting.
- **Pull in 10**: right-click cancels the countdown. Before, a second click did.

## 1.72.0 (2026-12-26)
Floor markers in Raid tools. Reload UI is enough.

- **Raid tools > Floor markers** (new): a second row with the same eight markers. Click one, then click the ground, and
  it goes where your cursor is for the whole group to see. Right-click a marker to take it off the floor. In a raid you
  need lead or assist, like the target markers.
- **Clear floor** (new) takes them all off at once. It sits beside Clear marks, and Pull in 10 now has its own row.
- **In combat** the Raid tools panel still opens and closes, and floor markers work. If you join or leave a group during
  a fight, the Raid tools tab now appears or goes away when the fight ends.

## 1.71.0 (2026-12-25)
Debuffs from mobs and bosses on your group's nameplates. Reload UI is enough.

- **Nameplates > Group members**, with Name and bar: a member's plate shows up to four debuffs with their timers, above
  the name or under the bar (**Aura place**). Debuffs known to come from players, like Forbearance, are left out.
- **In dungeons and raids** WoW draws the icons on its own plates: debuffs above the name, and a larger icon beside the
  plate for stuns, fears and other loss of control. WoW can't leave out debuffs from players there.

## 1.70.0 (2026-12-25)
Your group has styled nameplates again. Reload UI is enough.

- **Nameplates > Group members**: your party and raid show a name and a slim health bar in class colour, styled like
  your enemies' plates and sized by **Size**. This is the default again. **Name only** still hides the bar.
- **In dungeons and raids** WoW draws your group's plates and lets no addon touch them. There you now get WoW's thin,
  small bar in class colour, about as long as ours, with Beautiful UI's font and no buff icons. WoW's level box stays.
  Your own WoW nameplate options come back when you leave.
- **Fixed:** the Nameplates page showed WoW friendly plates as Unknown.

## 1.69.0 (2026-12-24)
Clean names over your party and raid. Reload UI is enough.

- **Nameplates > Group members** (new, Name): your party and raid show just their name in class colour, with no bar,
  level or icons. Health bar shows a slim bar under the name instead. Enemy plates look the same as before.
- **Friendly plates** stack instead of covering each other.
- In dungeons and raids WoW draws your group's plates itself, so Beautiful UI now sets WoW's own nameplate options to
  match. With Health bar, you see WoW's bar and level there. Turning Nameplates off puts those options back.
- **Fixed:** group members in raids showed WoW's large plates with two icons and a level box. Addons can't restyle those
  plates, so earlier changes to Beautiful UI's own plates never reached them.

## 1.68.0 (2026-12-24)
- **Raid frames** recover buff and debuff icons when the first combat scan returns nothing.
- **Nameplates** turn blue on another tank and red on a healer or damage dealer. Your own secure tank threat stays green.
- **Group members** keep full overhead bars when the game exposes their raid membership.
- New or reused nameplates wait until combat ends to connect the fallback debuff row. Normal debuff icons still update in combat.
- BeautifulUI saves the latest blocked action and available call stack for troubleshooting.

## 1.67.1 (2026-12-21)
- **Nameplates** include personal effects visible only on plates and use a game-rendered row when combat scans are empty. Chat identifies blocked actions when WoW supplies details.
- **Action bars** 4 and 5 stack buttons vertically by default. Use Fill down columns on each bar to change the order without moving keybinds.

## 1.67.0 (2026-12-21)
- **Action bars** 4 and 5 fill down columns by default. Toggle Fill down columns on each bar to choose its order without changing keybinds.

## 1.66.10 (2026-12-21)
- **Nameplates** use matching target and focus updates for your debuffs and enemy casts. Cast bars are taller.
- **Chat** has a dotted handle for moving the window outside combat. General includes conversations from dedicated tabs. Click the count at the end of the tab row to see the rest.
- **Nameplates** refresh when your party changes and mark elite and rare enemies. The Nameplates page shows whether WoW has friendly plates enabled.
- **Buffs and debuffs** use the game's combat display when available. Dimmed unit frame icons show the last known effects.
- **Bags and menus** use secure clicks for food, drinks and menu shortcuts. Quick now opens directly to Layout and Modules.
- **Action bars and minimap** have improved selection outlines, experience bar replacement and map marker tooltips.

## 1.66.9 (2026-12-21)
- **Chat** has a dotted grip to move the dock outside combat. Quick now opens directly to Layout and Modules.

## 1.66.8 (2026-12-21)
- **Options** show WoW’s friendly nameplate setting and explain recent changes to chat, bags, combat meters and buffs.

## 1.66.7 (2026-12-21)
- **Nameplates** keep full party health bars when other friendly plates are off and refresh when the group changes.

## 1.66.6 (2026-12-21)
- **Game menu** buttons now forward clicks through WoW’s secure controls to prevent blocked actions.

## 1.66.5 (2026-12-21)
- **Bags** use a secure right click for food and drinks outside combat.

## 1.66.4 (2026-12-21)
- **Minimap and windows** hide the floating sun, clear invisible mouse targets and inset close buttons. Enemy plates show names with a gold + for elites and a silver * for rares.

## 1.66.3 (2026-12-21)
- **Unit frames** use the game’s aura display for the player, target and focus in combat when available.

## 1.66.2 (2026-12-21)
- **Action bars** replace the game's experience and reputation bars, including while moving frames.

## 1.66.1 (2026-12-21)
- **Buffs and debuffs** use the game's own rows during combat with Always or In combat selected. Unit frames retain dimmed pictures through a blank full refresh.

## 1.66.0 (2026-12-21)
- **Chat** keeps a single row of tabs. Click the final count to open the remaining conversations. General includes the channels shown in dedicated tabs.

## 1.65.3 (2026-12-21)
- **Combat** keeps last known aura pictures dimmed when all lookups go blank. Mining nodes keep their game markers.

## 1.65.2 (2026-12-21)
- **Action bars** use a fitted outline when a skill is selected, pressed or highlighted.

## 1.65.1 (2026-12-21)
- **Buffs and debuffs** now retry missing combat icons in the top-right rows and on player, target and focus frames. A confirmed active effect can keep its picture when its timer and stacks are unavailable.

## 1.65.0 (2026-12-21)
- **Chat** shows extra tabs above the main row when the window gets narrow. The + count keeps any tabs that cannot fit on screen.

## 1.64.1 (2026-12-21)
- **Chat tabs** keep the same small lettering at every width. Bags, bank and meters use fine gold icons for sorting, changing layout and locking.

## 1.64.0 (2026-12-21)
- **Combat meters** let you select saved fights, confirm a full reset and click a player after combat for spell totals. Paste rates from comparable logs to see a sample percentile.

## 1.63.4 (2026-12-21)
- **Chat** shows hidden tabs in the + menu and fits labels to the available width. Friends now covers the new Social window. Minimap zoom controls sit above the calendar. Bags and bank use clearer header icons.

## 1.63.3 (2026-12-20)
- **Combat meters** scale bars to the game’s session maximum and return to the top of Current when a fight starts. Threat flags incomplete readings.

## 1.63.2 (2026-12-20)
- **Combat meters and auras** use the game’s own bars for restricted readings and listen for buff and debuff details sent during fights.

## 1.63.1 (2026-12-20)
- **Player, target and focus frames** now refresh their buff and debuff rows throughout combat.

## 1.63.0 (2026-12-20)
- **Combat meters** have a padlock for dragging the heading. Hide quests with the minus button and restore them with /bui tracker.

## 1.62.1 (2026-12-20)
- **Player buffs and debuffs** can recover incomplete rows in combat even when only one icon or a weapon enchant remains.

## 1.62.0 (2026-12-20)
- **Ready checks** show a question mark, green check or red X in the centre of each party and raid frame.

## 1.61.3 (2026-12-20)
- **Buffs and debuffs** refresh in combat, with a read-only backup when the game leaves the player’s aura buttons empty.

## 1.61.2 (2026-12-20)
- **Overall damage and healing** keep their last complete readings across pulls. Threat ranks by points and compares everyone with the unit holding aggro.

## 1.61.1 (2026-12-20)
- **Chat tabs** now show the selected name in dark lettering on a bright theme colour. Other tabs have brighter text.

## 1.61.0 (2026-12-20)
- **Combat meters** show damage, healing and target threat in one movable window.

## 1.60.6 (2026-12-21)
- **Fixed: chat tabs drew on top of each other** when there were more than fit. Tabs the game slides out of the row no
  longer leave their tile behind (`CH.inDock`); the game's more button shows as a tile with how many are hidden (+3),
  in your theme's colour when one of them has new lines.
- **Fixed: the Combat Log tab was an empty tile**: a tab without text now shows its window's name (`CH.tabName`).

## 1.60.5 (2026-12-20)
- **Mail and Merchant** get the same look as the Social windows: no bronze border, portrait or parchment, slate
  buttons with white words (Open All, Send, Reply...), slate tabs and dark text boxes. The game menu's buttons too.
- **Fixed:** the friends list kept its bronze border and red buttons. Its border and portrait are now hidden as well as
  faded and stay hidden each time it opens, and a dressing that fails tries again when the window opens.

## 1.60.4 (2026-12-20)
- **Chat tabs** are outlined tiles now, the chosen one edged in your theme's colour and a hovered one a little lighter,
  and the chat card has a bit more room above them.

## 1.60.3 (2026-12-20)
- **Guild & Communities** now matches the friends list: no bronze frame or portrait, slate side tabs with the open one
  marked, a slate Invite Member button and dark drop-downs. Game windows > Friends covers it.

## 1.60.2 (2026-12-20)
- **Chat** lines now sit on a darker well inside the card, so the text reads more easily against the game world.

## 1.60.1 (2026-12-20)
- **Friends list and Chat Channels** now match the rest of the UI: the bronze frame, round portrait and red buttons are
  gone for a slate card, slate buttons with white words, slate tabs with the open one underlined, slim scroll bars and
  dark text boxes. Who, Guild, Raid, the ignore list and the channel headers get the same look.

## 1.60.0 (2026-12-20)
- **Buffs and debuffs** are now part of Beautiful UI: your buffs and debuffs sit in two slate frames of their own in place
  of the game's icons by the minimap, with the time left under each icon (2 h, 60 m, 45 s) and debuffs edged in their kind's colour.
- **Right-click a buff** to cancel it, in a fight too. Weapon oils and poisons come first among your buffs.
- **Move frames** has a Buffs and a Debuffs box: drag each, and click it for its Scale, icon size, icons per row and
  which way rows fill. The rest is on the settings page, now called **Buffs and reminders** (/bui auras).

## 1.59.0 (2026-12-20)
- **Equipment sets in bags:** gear saved in one of your equipment sets has a coloured strip along the bottom of its
  slot, each set its own colour (an item in two sets shows both). Its tooltip names the set in that colour. Bags >
  Slots > Equipment sets turns it off.

## 1.58.0 (2026-12-20)
- **Chat tabs, one per type:** on your next login the chat splits into tabs: Whispers, Group (party, raid, instance and
  battleground together), Guild, and one for each channel you're in (Trade, Zone for the zone's General channel,
  Defense, Services and so on). General keeps say, yell, emotes, the game's own lines and whispers. A tab you close
  isn't made again; the + menu's **One tab per type** adds tabs for channels you join later.
- **Unread tabs:** a tab you aren't looking at shows its name in your theme's colour with a small dot when new lines
  arrive.

## 1.57.0 (2026-12-20)
- **Player nameplates** now show first and last names with the guild underneath when available.

## 1.56.1 (2026-12-20)
- **Fixed:** Equipped trinkets keep a single green outline that follows the action button at any scale.

## 1.56.0 (2026-12-20)
- **Chat tabs** now have a + button for Guild, Trade or a custom tab. Right-click a tab to adjust its channels.

## 1.55.1 (2026-12-20)
- **Chat** uses a thin hover underline and themed side buttons. It skips the extra copy button when another supported addon provides one.

## 1.55.0 (2026-12-20)
- **Character window** now has icon tabs along the bottom. An underline marks the open tab.

## 1.54.0 (2026-12-20)
- **Action bars** now use Scale on each bar. The old Button size control is gone and existing layouts keep their sizes.

## 1.53.0 (2026-12-20)
- **Player and focus frames** now show buffs and debuffs in separate rows like your target. Hover over an icon for details.

## 1.52.1 (2026-12-20)
- **Fixed:** In combat now waits for a fight even with a target selected. Mouse over can reveal fully faded action bars.

## 1.52.0 (2026-12-20)
- **Also hide** now covers the minimap, quest tracker and buff reminders. Hidden unit frames take their 3D portraits with them.

## 1.51.1 (2026-12-20)
- **My own** now shows six colour squares under Health colour. Editing a square applies your colours immediately.

## 1.51.0 (2026-12-20)
- **Compact bags** hide search, empty slots and the keyring. The header shows free slots over capacity, with reagents in blue.
- **Bag controls** now use icons in the top row. Hover for help or click the plus icon to restore Full view.

## 1.50.0 (2026-12-20)
- **Chat** can dim after 15 quiet seconds and play a sound for incoming whispers. Both options are under More.
- **Fixed:** General, Combat Log and the side buttons now draw above the chat background.
- **Fixed:** Drag the larger bottom right grip outside combat to resize the chat window.

## 1.49.0 (2026-12-20)
- **Target frame** shows debuffs and buffs in separate rows. Hover over an icon for details.
- **Party and raid frames** show a compact selection of effects. Hover over a member to see all effects the game provides.

## 1.48.2 (2026-12-20)
- **Fixed:** The durability highlight now stays inside the info bar under the minimap, even with a long gold amount.

## 1.48.1 (2026-12-20)

Reload UI is enough.

- **Info bar:** its tooltips now hang from the strip's edge, lined up with it, and grow toward the middle of the screen.
  Under the minimap that means the Durability tooltip's right edge lines up with the strip's and it no longer runs off
  the right side of the screen.

## 1.48.0 (2026-12-20)

Reload UI is enough.

- **Bags:** drag the new grip at the bag or bank window's bottom right to make it wider or narrower. The slots across
  follow as you drag and are kept; the height fits what's in the window. **Slots across** now goes from 6 to 24.
- **Compact** (was **Small**): smaller slots packed closer, slimmer section titles and less space between sections.
  The compact view keeps its own width, apart from the full view's.

## 1.47.0 (2026-12-20)

Reload UI is enough.

- **Move frames:** clicking a frame now shows that frame's own settings only: a **Scale** slider (50% to 200%, on top
  of Quick > Scale) that resizes just that frame, an action bar's buttons, rows and columns, and its pin. The settings
  its whole part shares (like the action bars' Button size, which showed on the bag buttons) are behind
  **All settings**, which opens its page. The slider changes the frame when you let go.
- **Each bar:** the Match / Small / Medium / Large buttons are replaced by the same Scale slider for the picked bar.
  A bigger bar at the bottom pushes the bars above it up.

## 1.46.0 (2026-12-20)

Reload UI is enough.

- **Bags:** quest items now have a thicker yellow edge, like the game's quest-item border, in your bags, the bank and
  other characters' bags. An item that starts a quest you haven't taken yet also shows the game's yellow "!" mark.

## 1.45.3 (2026-12-20)

Reload UI is enough.

- **Fixed:** The info bar's **Durability** tooltip ran its percentages past the tooltip's right edge. The game measures
  item names short, so the tooltip now widens itself to fit both columns with room at the edges (`IB.fitTip` in
  InfoBar.lua).

## 1.45.2 (2026-12-20)

Reload UI is enough.

- **Side buttons** (Chat card): the friends, channels and chat menu buttons now stand in a column inside the chat's
  left edge, smaller, instead of sticking out beside it. Off hides them as before.
- **Fixed:** a second card could sit over the chat's tabs (a second copy button showed under the first), so the tabs
  were hard to read. A window is now counted as docked from the game's own record too (`Chat.lua`, `CH.docked`), and
  our tabs are kept one layer above the chat every time the game re-levels it. Unchosen tabs are a little brighter.
- **Fixed:** an error in the chat's watcher stopped it for the rest of the session; it now keeps running and the
  self-check shows the error.

## 1.45.1 (2026-12-20)

Reload UI is enough.

- **Fixed:** Game windows showed "Couldn't start" and the character window kept the game's gold look. Forever's round
  tabs beside the character window can't take a click hook, and hooking one stopped the whole part (`S.charTab` in
  Skins.lua). Hooks now go only where the object has that script.

## 1.45.0 (2026-12-20)

Reload UI is enough.

- **Move frames:** shows what's really on your screen. Your action bars, player and target, group, minimap and quest
  tracker stay as they are inside an outline, instead of a sample drawn over them. A frame that isn't there right now
  (no target, focus or pet, no group, no cast, the tooltip's spot, or one faded by its Show choice) still gets a
  sample, so you can place it.
- **Action bars page:** goes by bar now. Bottom bars (1/2/3), Side bars, Extra bars and Pet and stance bars are gone
  from the Action bars card; each bar's **Show this bar** on the Each bar card turns it on or off. The Action bars card
  keeps the on switch, Button size (what Match follows), Menu and bag bars and Experience bar. Each bar now sits
  next to it, above Buttons. Your current bars stay as they are.
- **Buttons > More:** Side bars on mouse over is now **Bars 4 and 5 on mouse over**.

## 1.44.1 (2026-12-20)

Reload UI is enough.

- **Each bar:** the button size choice "As all" is now called **Match**: the bar matches the Button size on the Action
  bars card. Its tooltip says so.

## 1.44.0 (2026-12-20)

Reload UI is enough.

- **Fixed:** Trade, General and your other channels didn't show in chat. Short channel names rewrote a channel's name
  before the game checked which windows have that channel, so the game dropped the line. Short channel names is gone
  (`Chat.lua`, `CH.filter`); every channel shows again.
- **Chat tabs:** General, Combat Log and your other tabs are drawn by Beautiful UI on top of the game's own, always
  readable, the chosen one white and underlined in your theme's colour. The game's tabs still sit underneath and take
  your clicks, so right-click menus and dragging a tab out work as before.
- **Chat card:** one card holds the tabs, the lines and the typing box. The game's scroll bar, jump-to-bottom button,
  dark window art and the button column on the left are hidden (Side buttons gives the buttons back).
- **Scrolling:** a slim bar inside the card's right edge shows where you are while you scroll up, and an arrow at the
  bottom takes you back to the newest line.
- **Resize:** drag the grip at the chat's bottom right corner. The size is kept and comes back at login.
- **Keep chat after reload** (new, Chat card, on): each window's last 200 lines of player chat come back after Reload UI
  or logging in again, for a day. Chat the game hides from addons, like chat in a boss fight, isn't kept.

## 1.43.0 (2026-12-20)

Reload UI is enough.

- **Character window:** now dressed all the way on WoW: Forever. The bronze frame round both panes, the brown race
  backdrop behind your model and the slots' gold corners go; the slots and model sit in a dark slate well.
- **Character window tabs:** the round gold tabs beside the window are slate tiles with your theme's bar on the open
  one, and Character, Equipment and Titles over the stats are words underlined in your theme's colour, like Leon's
  Academy's tabs.
- **Character window buttons:** the camera buttons, the fold arrow and the close button are small slate squares that
  edge in your theme's colour on hover.

## 1.42.1 (2026-12-20)

Reload UI is enough.

- **Fixed:** an action button's lit look (mouse over), checked look (an active seal or aura), pressed look and flash
  were drawn at the game's bigger button size from the top left corner, so on our buttons they stuck out past the
  bottom and right edges, next to the green outline of an equipped trinket. They now sit exactly on the button's edges
  and shrink or grow with it (`ActionBars.lua`, `AB.fit`). The cooldown sweep sits on the icon too.

## 1.42.0 (2026-12-20)

Reload UI is enough.

- **Action bars:** the bars are now named like the game's own, Action bar 1 to 8 (they were Main bar, Bottom left
  bar, Right bar, Extra bar 1 and so on). The stance and pet bars keep their names.
- **Each bar:** a row of tabs (1 to 8, then Stance bar and Pet bar) replaces the dropdown, and the bar you're on is
  named under them, so it's clear which bar the settings change.
- **Move frames:** clicking a bar's box now shows that bar's settings only (shown or not, button size, buttons, rows,
  columns) and its pin controls, not every action bar setting mixed in.
- **Fixed:** in Move frames, a bar's picture stayed one long row whatever its rows and columns, so the icons looked
  like they never moved. It now draws the bar in its real shape.
- **Fixed:** dragging the Buttons, Rows or Columns slider made the screen flicker: every step rebuilt the bars and
  pulled the slider back under the mouse. The bar now changes when you let go (or after a short pause), and the
  slider stays where you drag it.

## 1.41.0 (2026-12-20)

Reload UI is enough.

- **New:** the theme's picture now shows behind your bags, your bank and the game's windows (character, spellbook,
  talents, mail, merchant, friends, game menu), not just the settings window. It follows Look > Game art at once, under
  a thicker shade than the settings window so text stays easy to read. Look > More > Other windows turns it off there.
  The quest tracker, tooltips and chat stay as they were.

## 1.40.6 (2026-12-20)

Reload UI is enough.

- **Fixed:** in Move frames, the Preview "40" button and the Grid "Off" button touched, so they read as one. Grid now
  sits a clear gap after Preview, and the bar is a little wider so Undo keeps its room (`Mover.lua`, the Grid label
  and buttons follow the Preview buttons instead of a fixed spot).

## 1.40.5 (2026-12-20)

Reload UI is enough.

- **Minimap:** one addon button instead of two. The "+" button at the bottom left is gone; the game's addon menu (the
  counter button that lists your addons) now sits inside the map, beside the calendar, and other addons' minimap
  buttons stay tidied away into it. Beautiful UI's own gem button moves to the bottom-left corner.

## 1.40.4 (2026-12-20)

V turns nameplates off and on again. Reload UI is enough.

- **Fixed:** pressing V (the game's nameplate key) left Beautiful UI's plates on screen, most of all your group's.
  Now V hides every Beautiful UI plate, friends' included, and brings them all back (`NP.allowed` reads the
  `nameplateShowEnemies` setting the key flips, and `CVAR_UPDATE` shows or hides the plates on screen).

## 1.40.3 (2026-12-20)

Reload UI is enough.

- **Fixed:** the "An aura" buff reminder stayed on screen with a paladin aura up. The reminder only looked for the
  aura's buff by name, which can miss on Forever. It now also counts the aura as on when it's lit on your stance bar
  (`R.formOn`) or when a buff on you has the spell id of any aura rank. The self-check now lists the buffs on you and
  whether a stance is on, in case it still shows.

## 1.40.2 (2026-12-20)

Beautiful UI's plates for your group in dungeons and raids too, with one name each. Reload UI is enough.

- **Friendly plates:** in a dungeon or raid your group gets Beautiful UI's slim plate again, not the game's big one with
  the level badge. 1.39.1 handed them back to the game to stop the double names; this fixes the double names instead.
- **Fixed:** the game's plate showed through under ours (two names, two bars). Only its main part was faded before; now
  every part of the game's plate fades and stays faded (`NP.fadeGame` fades each child but ours). The self-check lists
  a plate's parts in case one still shows.

## 1.40.1 (2026-12-20)

Reload UI is enough.

- **Fixed:** the target of target frame showed only its bar, with no name, in a fight. The game hides some names in
  combat, and we threw those away; now a hidden name goes straight to the frame's text, so it shows (the target
  frame's name too). The target of target and pet frames also show the health percent on the right.
  (`UF.update` and `UF.layout` in UnitFrames.lua.)

## 1.40.0 (2026-12-20)

Threat you can read at a glance on enemy plates. Reload UI is enough.

- **Threat colours** (Nameplates, Threat and casts card): as a tank, two new colours join green (you hold it), orange
  (you're losing it) and red (it's on someone else): **yellow** when it's coming back to you and **blue** when another
  tank has it, so a co-tank's pack no longer looks like a loose one.
- **Threat flash:** a plate flashes red for a moment when you lose a creature as a tank, or pull one as damage or a
  healer, so you see which one to grab.
- **By your spec** now also picks tank colours from your tank stance, Righteous Fury or bear form when the game gives
  no spec role.
- **Fixed:** plates could keep an old threat colour until something else changed, because the game tells you about
  your threat on your own unit, not the creature's. Plates now repaint on it and when a creature changes target.

## 1.39.1 (2026-12-20)

One name per plate again. Reload UI is enough.

- **Fixed:** in a dungeon or raid, your group's plates showed two names and two bars on top of each other (ours with
  the short name, the game's with the full name and level). Inside a dungeon or raid, friendly plates are now left to
  the game, as the guide already said; enemies keep ours. Elsewhere the game's own look can no longer come back under
  ours when it resets its alpha (`NP.fadeGame` keeps it at 0, `NP.gameKeeps` skips friends in an instance).

## 1.39.0 (2026-12-20)

Every action bar can have its own settings. Reload UI is enough.

- **Action bars, Each bar card** (was Bar shape): pick a bar, then turn it on or off, give it its own button size
  (or As all) and set its Buttons, Rows and Columns. The Action bars card's choices still go for every bar you leave
  as it is, and Reset gives every bar back to them.
- **Extra bars 1 to 3** can now be turned on here even when the game had them hidden, so all eight bars are yours.
- The bottom bars and extra bars stay together in one stack: a bar you turn off leaves no gap, and the bars above a
  bigger or taller one move up.

## 1.38.4 (2026-12-20)

Two action bar fixes from your screenshots. Reload UI is enough.

- **Fixed:** changing a bar's Buttons, Rows or Columns on the Bar shape card resized the bar's outline but left the
  buttons in one long row. The game put each button back in its old spot inside our bar, and that wasn't caught: now
  any button that isn't where its shape puts it goes back on the next frame, and the bars are checked again just
  after every change. (`AB.offSpot`, `AB.fixSoon` and `AB.drifted` in ActionBars.lua; the self-check's Action bars
  line now counts buttons out of place.)
- **Fixed:** the green border on an equipped item (a trinket) glowed off to one side of the button. The game's border
  is drawn for its own button art; it's faded now, and a crisp green outline goes round our square instead.

## 1.38.3 (2026-12-20)

Reload UI is enough.

- **Fixed:** the Raid tools tab couldn't be dragged. Drag the tab now to move it anywhere, and its place is saved
  with your profile; a plain click still opens the panel. (Drag handlers on the tab in Raid.lua, saved through the
  move-frames store.)

## 1.38.2 (2026-12-20)

Nameplates for your group are back. Reload UI is enough.

- **Friendly plates:** your party and raid members get their whole plate again (bar, health and debuffs). Only friends
  outside your group, like a busy city, show just their name.
- **Fixed:** a name-only plate also showed its health numbers squeezed against the name ("Theone3,887 100%"). The
  health text now hides with the bar (`NP.layout`), and a plate whose hostility the game hides keeps its bar
  (`NP.nameOnly` asks `UnitIsFriend` instead of "can't attack").

## 1.38.1 (2026-12-20)

Reload UI is enough.

- **Fixed:** a second copy of your map coordinates showed through the info strip under the minimap, behind the time,
  gold and durability. Beautiful UI already shows your coordinates under the zone name at the top of the map; the
  game's own copy now stays hidden even when it sits on an unnamed frame inside the minimap. (`MM.hideGameCoords` in
  Minimap.lua looked only at frames whose name starts with Minimap.)

## 1.38.0 (2026-12-20)

Raid tools for everyone in a group, as a pop-out, in place of the game's raid manager. Reload UI is enough.

- **Raid tools:** a small Raid tools tab now shows whenever you're in a group, not only while you lead. Click it and
  a panel pops out under it (above it when the tab sits low on the screen) with the eight target markers, Ready
  check, **Role check** (new), Pull in 10, Clear marks and **Leave group** (new). Click the tab again to close it.
- Ready check, Role check and Pull in 10 need raid lead or assist and grey out without it. Target markers work for
  anyone in a party and need lead or assist in a raid, like the game's.
- **The game's raid manager** (the panel at the left edge with the groups and Leave Party) now hides while the raid
  tools are on. Turn Raid tools off on the Raid card to get it back.

## 1.37.2 (2026-12-20)

Raid frames you can read. Reload UI is enough.

- **Raid frames** are bigger: Medium is now 104 by 46 (was 86 by 34), Small 84 by 38, Large 128 by 54.
- **Fixed:** names and health numbers ran into each other and were cut off. The name now has the top line to itself,
  cut to fit (10 letters on Medium), the health text has the bottom line, and the power bar stays thin with no
  numbers on it. Debuffs inside a frame are at most 16 pixels, so they leave the health text room.
  (`afterLayout` and `R.SIZE` in Raid.lua, `UF.cut` in UnitFrames.lua.)

## 1.37.1 (2026-12-20)

Reload UI is enough.

- **Fixed:** the game's own quest list ("All Objectives") could come back and sit under Beautiful UI's quest tracker,
  for example after changing zone. The game was putting its tracker back on screen; now any game frame Beautiful UI
  hides goes straight back out of sight when that happens. (A post-hook on `SetParent` in `NS.hideGame`, Core.lua.)

## 1.37.0 (2026-12-20)

You can now choose how many buttons each action bar shows and in how many rows and columns. Reload UI is enough.

- **Action bars, new Bar shape card:** pick a bar (main, bottom left, bottom right, the two side bars, the extra bars,
  stance or pet), then set its Buttons, Rows and Columns. Rows and columns follow each other: 12 buttons in 2 rows
  makes 6 columns. Buttons you leave out are hidden, so a bar with empty slots can show only the ones you use.
- The bars above a taller bar move up to make room, and the second side bar moves left when the first gets wider.
  A bar you've moved yourself stays where you put it.
- Out of the box nothing changes: every bar shows all its buttons in one row, the side bars in one column. The card's
  Reset gives every bar that back, and a bar's shape goes with a shared profile.

## 1.36.2 (2026-12-20)

More fixes from the design critique (items 5 and 7). Reload UI is enough.

- **Action bars:** an empty slot is now only a faint outline instead of a dark square that looked like a broken
  button. Every slot comes back to full while you drag a spell or an item, so you can see where to drop it.
- **Fixed:** chat tab names could stay faint. With Tabs always shown, the names now stay at full strength even when
  the game fades the words apart from the tab, the other tabs are a lighter grey, and the names have a shadow.
  (`CH.tabLook` and a post-hook on the tab text's `SetAlpha` in Chat.lua.)

## 1.36.1 (2026-12-20)

Fixes from the design critique of your screenshot (items 2 to 4). Reload UI is enough.

- **Fixed:** in the bag window's sidebar, the picked rows (Sections, All items) showed as solid green bars with no
  words. The pick is now a faint wash of your theme's colour with its words in the text colour. (`B.sideSync` set
  the words in the theme's colour and relied on the fill's alpha, which a theme refresh could make solid.)
- **Nameplates:** friendly players and creatures now get just their name (players in their class colour), no bar,
  so a city isn't a wall of health bars. Enemies keep the whole plate. Health numbers hide at full health on every
  plate and come back when it drops.
- **Tooltips:** while the bag or bank window is open over the tooltip spot, tooltips sit just left of the window
  instead of covering its search box.

## 1.36.0 (2026-12-19)

The small things: board 12, the last of the redesign's round 2. Reload UI is enough.

- **Cursor ring** (new, Off by default, Reminders page): a ring in your theme's colour round the pointer, In combat
  or Always. With Show global cooldown (on) it fills as your global cooldown runs.
- **Game windows > Friends** (new, on): the friends list gets the slate card, and each friend's name is in their
  class colour with a dot: green online, yellow away, red busy. The game's list and buttons work as before.
- **Raid tools bar** (new, on, Party and raid page): while you lead or assist a group, a bar with the eight raid
  markers (click: on your target; right-click: off it), Ready check, Pull in 10 and Clear marks. Pull in 10 uses the
  game's own countdown where it has one, otherwise counts down in group chat (10, then 5 to 1, Pull!); click again to
  cancel. Move it in move-frames mode.

## 1.35.0 (2026-12-19)

Your colours, your progress, your pet: board 11 of the redesign (round 2). Reload UI is enough.

- **Unit frames > Health colour > My own** (new choice): health, mana and cast bars run from one colour to another,
  left to right. Pick both ends of each under More (My own colours): click a swatch for the game's colour picker.
  Saved in the profile and shared with it. Class and Theme work as before.
- **Experience bar** (new, on, Action bars card): a slim purple strip over the bars, your rested part in soft blue
  past it and a tick every tenth. Point at it for your level, percent, rested and how much to go.
- **Reputation bar** (new, on, under More): the faction you watch, in its standing's colour, over the experience
  strip. At the top level it takes the experience strip's place. Both move on their own in move-frames mode and
  follow the action bars' Show and Also hide; the bars above them (pet, stance, cast bar) make room.
- **Hunter pet**: the pet frame says Happy, Content or Unhappy with its damage (125%, 100%, 75%), and glows red when
  it's unhappy, like other alerts.

## 1.34.0 (2026-12-19)

Frames that hold together, and show when you want them: board 10 of the redesign (round 2). Reload UI is enough.

- **Move frames > Pin to** (new): click a frame in move-frames mode and pin it to another frame, on its left, right,
  top or bottom. It follows when that frame moves or grows. The arrow keys then move the gap (1, or 10 with Shift),
  and the card shows it. Dragging a pinned frame unpins it. Pins are saved in the profile and go with a shared one.
- **Move frames > Match** (new, unit frames): a pinned unit frame takes the width or height of the frame it's pinned
  to in one click. Undo puts it back.
- **Also hide** (new, under More beside Show, on unit frames, party and raid, action bars and the info bar): hide
  that part when mounted or on a flight, when resting, when not in a group, or outside dungeons and raids. Tick any
  mix. Mouse over still brings it back, and it fades by alpha like Show, so it still works in a fight.
- The action bars and the info bar now hide when mounted, out of the box. Untick Mounted to keep them.

## 1.33.2 (2026-12-19)

- **Fixed:** the Character tab's stats column could stay empty. Since 1.26.0 the character window's restyle faded its
  pieces by name, and on Forever some of those names may be frames, which hides everything inside them. It now fades
  only pictures, and the self-check lists any named piece it left alone. (`S.fadeTex` in Skins.lua.)

## 1.33.1 (2026-12-19)

- **Fixed:** the minimap's zone name never showed: it was drawn under the map. It now sits on its own layer over the
  map's top, on a dark strip, with your coordinates under it. (`MM.build` in Minimap.lua.)
- **Fixed:** the game's coordinate text sat over the time and gold strip under the minimap. Beautiful UI shows the
  coordinates under the zone name instead and hides the game's (`MM.hideGameCoords`).
- **Action bars > Side bars on mouse over** is now off by default, so the side bars show all the time. They were hidden
  until you moved the mouse over them, which looked like they had disappeared. Turn it on under Buttons > More.

## 1.33.0 (2026-12-19)

Nameplates that sort the pack, board 9 of the redesign (round 2). Reload UI is enough.

- **Nameplates > Target size** (new, 125%): your target's plate is a quarter bigger than the rest, and drawn over its
  neighbours. 100%, 115% or 140% too.
- **Nameplates > Grow while casting** (new, on): a plate grows 15% and comes forward while its unit casts, so the one
  to interrupt stands out in a pack.
- **Threat and casts > Buffs you can purge** (new, on): for priests, shamans, warlocks and mages, an enemy's magic (or
  stealable) buff shows right of its plate and the plate glows light blue.
- **Threat and casts > Refresh warning** (new, 30%): one of your debuffs pulses in gold when 30% of its time is left
  (or 20% or 50%, or Off), so you know to put it back up.
- **Threat and casts > Aura place** (new, Above): your debuffs above the name, or under the plate.
- **Threat and casts > Casters and elites** (new, on): creatures with mana have violet names and elites a gold edge.
  Threat colours still colour the bar; your target keeps your theme's edge.

## 1.32.0 (2026-12-19)

Incoming heals, shields and boss frames, board 8 of the redesign (round 2). Reload UI is enough.

- **Unit frames > Incoming heals and shields** (new, on, Bars card): every health bar, party and raid too, shows heals
  on their way in soft green right after the health, then shields (Power Word: Shield and the like) in a light band.
  Heal the one with nothing coming. Amounts the game hides in a fight still draw.
- **Boss frames** (new, on, Boss frames card): up to five boss frames stacked in one block, each with the boss's
  level, name, Boss tag, health and its cast under it. They show only while a boss is in an encounter. Move the block
  in move-frames mode; Size makes them small, medium or large.

## 1.31.0 (2026-12-19)

The quest tracker by zone, board 7 of the redesign (round 2). Reload UI is enough.

- **Quest tracker > Group by zone** (new, on): your quests sit under their zone's header. The zone you're in is open
  and the others are folded, with a dot per quest in its level's colour; click a zone to open or fold it. Entering a
  new zone folds the others again. Quests ready to hand in come first, marked Turn in.
- **Quest tracker > Level colours** (new, on): each quest's level sits before its name in the game's difficulty
  colours: red too hard, orange hard, yellow even, green easy, grey no experience.
- **Quest tracker > Finished steps** (new, Dim): steps you've done are ticked and dimmed so the open ones lead, or
  left out with Hide. A step under way (1/3) has a thin bar under it.
- **Quest tracker > clicks**: click a quest to open it in the quest log; shift-click links it in chat.
- Turn Group by zone off (then Reload UI) for the game's own tracker on the card, as before. A client whose quest log
  can't be read keeps the game's tracker, and the self-check says so.

## 1.30.3 (2026-12-19)

- **Fixed:** the character window's restyle (1.30.1) could fade whole parts of a pane, not just its borders, and it
  also reached into the Character tab's stats. `S.pane` (Skins.lua) now fades only pictures and borders, and leaves the
  Character tab's own panes (stats included) to the 1.26 restyle.

## 1.30.2 (2026-12-19)

- **Fixed:** the chat tab names were still dark and hard to read. The tabs sat in a lower drawing layer than the chat's
  card, so raising them inside their layer did nothing. `CH.tabLook` (Chat.lua) now moves them into the card's layer
  first.
- **Fixed:** the self-check's "Fonts and corner pictures" could fail on fonts that load fine. It now fails only when the
  game really didn't take the font, and names which font file it couldn't find.

## 1.30.1 (2026-12-19)

- **Game windows > Character**: the tab buttons beside the window are now slate squares with their icons cropped, the
  chosen tab marked with a bar in your theme's colour, instead of the game's round red frames. The Reputation, Skills,
  Honor and Currency panes lose their own borders and backgrounds so the window's card shows through, and
  Reputation's detail pane gets a card of its own.
- **Fixed:** the tabs couldn't be clicked while Reputation's detail pane was open, because the pane sat over them.
  `S.tabState` (Skins.lua) now raises the tabs above the panes beside the window; their place doesn't change.

## 1.30.0 (2026-12-19)

- **Look > Example**: the Look page now shows a small example beside the options (a unit frame, a bar and a card) that
  redraws with each choice, so you can see Edges, Font, Bars, Cards and Depth before you Reload UI.
- **Unit frames > Bars > Power text**: the player, target and focus power bars now show their mana, rage or energy
  number on the right (Value by default; Percent, Both or None). The power bar grows a little so the number is
  readable.

## 1.29.0 (2026-12-19)

- **Action bars > Menu and bag bars**: Beautiful UI's own buttons now replace the game's ornate menu and bag buttons
  (they were only put on a card in 1.24.0). Each is a flat slate square with a grey icon that lights up in colour
  under the mouse, with its name in the tooltip; the backpack shows how many slots are free. Each button does what the
  game's did (the game's buttons are hidden, and ours click them). A bag button opens your bags; right-click does what
  the game's bag button does. Reload UI is enough.

## 1.28.1 (2026-12-19)

- **Fixed:** a card's Reset button covered the end of its note (Bags, Slots and others). Reset is now smaller and
  quieter (it lights up under the mouse), and the note stops short of it (`O.cardsPage` in Options.lua). Reset stays:
  it puts the whole card back to its defaults in one click, where Undo takes back one change at a time. Reload UI is
  enough.

## 1.28.0 (2026-12-19)

From your 11:24 screenshots of the settings window. Reload UI is enough.

- **Quick > Setup**: each answer now sets your layout the moment you click it (there was a Set up my layout button to
  press, so the answers looked like they did nothing), and your answers stay in your profile after a reload. Your
  role also sets the nameplates' threat colours: Tank for a tank, Damage for a healer or damage. Undo takes a click
  back.
- **Profile button** (new, in the settings window's header): shows the profile in use; click it for a list of your
  profiles and switch in one click.
- **Fixed:** "Damage or healer" ran over the buttons beside it under Nameplates > Threat colours. The choice is now
  called Damage (its tip says it's for healers too), and any choice wider than its button now steps its text down a
  size (`K.seg` in LeonKit's Widgets.lua).
- **Fixed:** the chat tabs could still fade out of sight: the game fades them a step at a time, and each step is now
  undone while Tabs always shown is on (`CH.dress` in Chat.lua).

## 1.27.1 (2026-12-19)

- **Move-frames mode**: the bags no longer show there (their preview covered the middle of the screen). The bag window
  moves by dragging its title, as before (unlock it with the lock in its header). Reload UI is enough.

## 1.27.0 (2026-12-19)

The glass look of Leon's Academy on your frames, and chat tabs you can read, from your 11:01 screenshot. Reload UI is
enough.

- **Look > Cards** (new, Glass by default): frames out in the world (unit, party and raid frames, the minimap, chat,
  the quest tracker, bags, tooltips, action and menu buttons, the game's windows) get a darker, deeper fill and a faint
  sheen over their top half, the look of Leon's Academy's cards over its picture. Text stands out on any ground.
  Slate keeps the lighter 1.26 fill. The settings window's own cards are unchanged.
- **Fixed:** the chat's tab names couldn't be read: the tabs sat under the new chat card. They now sit over it, the
  chosen tab white and underlined, the others light grey with a dark shadow (`CH.tabLook` in Chat.lua).

## 1.26.1 (2026-12-19)

- **Fixed:** the quest tracker's count (37/40) sat on top of the game's "All Objectives" header. The card now has a
  title row of its own above the header, "Quests" at the left and the count at the right, and the tracker sits 20
  lower in every layout so the card clears the minimap (`Q.dress` in QuestTracker.lua put the count inside the
  header's row). Reload UI is enough.

## 1.26.0 (2026-12-19)

The character window, all the way in the slate look, from your 10:45 screenshot ("This window does not blend well at
all"). Reload UI is enough.

- **Game windows > Character**: the portrait, the model's backdrop and its frame and the gold frames round each item
  slot now fade too. Each slot sits in a slate square with its icon cropped, and the tabs under the window (Character,
  Reputation, Skills...) are slate cards. With Leon's Academy's panel beside it, the two read as one window.

## 1.25.0 (2026-12-19)

A cleaner chat, from your 10:45 screenshot. Reload UI is enough.

- **Chat > one card**: each chat window's tabs, lines and typing box sit in one card. The tabs are on a strip at its
  top with a line under them; the chosen tab is white and underlined in your theme's colour, the others muted. The
  typing box opens inside the card's bottom (the card grows to hold it) instead of in a strip of its own.
- **Chat > tabs**: names fit again (they were cut to "Gene..." and "Combat L..."), and **Tabs always shown** (new, on)
  keeps them readable instead of fading out.
- **Chat > Short channel names** (new, on): "[2. Trade - English 54]" shows as "[T]", General as "[G]", Looking for
  group as "[LFG]". Your own channels keep their names.
- **Chat > Side buttons** (new, off): the game's chat menu, channel, voice and scroll buttons beside the chat are
  hidden, so nothing hangs off the card. Turn it on to bring them back.

## 1.24.0 (2026-12-19)

From your 10:45 screenshot: the menu bars, the minimap button and the player's health text. Reload UI is enough.

- **Action bars > Menu and bag bars** (new, on by default): the game's menu buttons and bag buttons sit in slate cards
  of their own at the bottom right, with the same shadow as the other frames. The bag buttons are dressed like the
  action buttons. Move them in move-frames mode (Game menu, Bag buttons); turn it off to give them back to the game.
- **Minimap > Beautiful UI button**: right-click opens move-frames mode; left-click still opens the settings.
- **Fixed:** the player's health text was cut off ("5,721 10...") when the name sits on the header line. With a
  header, the text now has the whole bar (`UF.layout` in UnitFrames.lua gave it under half the bar's width).

## 1.23.0 (2026-12-19)

- **Bags, Small**: a new button in the bag and bank windows' header shrinks both windows: smaller slots, closer
  together, and no sidebar. Click it again (it says Full) for the full window. Remembered for your account. Reload UI
  is enough.

## 1.22.0 (2026-12-19)

- **Bags, moving**: drag the bag window to move it, any time out of a fight; the bank window follows it. A padlock in
  the header locks it in place (click again to unlock). Its place is saved like move-frames mode's. Reload UI is enough.

## 1.21.0 (2026-12-19)

Depth: gradients and shadows across every frame (board 6 of the redesign, everything on it). Reload UI is enough, no
restart: it's all drawn with the corner pictures the addon already has.

- **Look > Depth**: a new choice, Soft by default. Deep makes every effect below stronger; Flat turns them all off and
  gives you the 1.20 look.
- **Shadows**: a soft dark shadow under every card and frame: unit frames, raid tiles, action buttons, the minimap,
  chat, tooltips, the bag window, the quest tracker and the settings window.
- **Light top edge**: a faint 1px light line along the top of each card and button, as if lit from above.
- **Shaded bars**: health, power and cast bars are lighter at the top and darker at the bottom, and the colour deepens
  toward the left, so a full bar reads as a gradient rather than a block.
- **Look > Bars > Gloss**: a new bar choice beside Smooth and Flat, with a glassy top half like polished stone.
- **Theme-coloured headers**: the quest tracker, the bag window and the settings window's header have a strip of your
  theme's colour at the top that fades out downward.
- **Portrait glow**: a soft glow in the unit's colour round the portrait, and a shade at the bottom of the face.
- **Alert glow**: aggro and a debuff you can remove now glow softly round the frame in their colour, as well as
  colouring its edge, so they're easier to catch in a fight.
- **Target in a fight**: your target's frame glows in your theme's colour with a slow pulse while it's in combat.
- **Action bars**: a button's icon turns red while your target is out of range, blue when you lack the mana and grey
  when it can't be used.
- **Tooltips**: an item's quality now shows as a coloured strip down the tooltip's left side; the outline stays slate.

## 1.20.1 (2026-12-19)

- **Keyring**: moved to the bottom, last in the sidebar and below the free slots in the bag window. Reload UI is enough.

## 1.20.0 (2026-12-19)

The keyring in the bag window. Reload UI is enough.

- **Keyring**: your keys have their own section in the bag window, after Quest items, and their own row in the
  sidebar. The keyring's slots show there (in One grid, under their own Keyring title), and its empty slots don't count
  as free bag slots. Keys you keep in the bank go in the same section there.

## 1.19.0 (2026-12-19)

Two minimap changes from your screenshot. Reload UI is enough.

- **Minimap > calendar**: the calendar button moved to the map's bottom right corner (it was at the right edge, by the
  tracking button). The battleground and dungeon queue buttons take its old place at the right edge.
- **Minimap > settings button**: a new gem button at the bottom left, beside the addon buttons, opens Beautiful UI's
  settings (the same as /bui). Point at it for a reminder.

## 1.18.0 (2026-12-19)

The last step of the redesign: action buttons, the quest tracker and the Centred layout. Reload UI is enough.

- **Action bars**: each button's icon has a fine dark line round it, and the keybind is smaller and softer, so the
  icon leads.
- **Quest tracker**: the card shows how many quests you have of the most you can hold (37/40) at its top right.
- **Layout > Centred**: the player and target frames sit closer to the middle (190 either side instead of 260), with
  the target of target, focus and pet following. Frames you haven't moved yourself go there after Reload UI; frames
  you moved stay put until you pick Centred again under Quick > Layout.

## 1.17.0 (2026-12-19)

Lining frames up in move-frames mode: the fourth step of the redesign. Reload UI is enough.

- **Move frames > lining up**: while you drag a frame, a line in your theme's colour runs across the screen when its
  left edge, middle or right edge (or top, middle or bottom) lines up with another frame's. With Grid off, letting go
  there puts it exactly in line; with a grid on, the grid places it as before.

## 1.16.0 (2026-12-19)

Calmer party and raid frames, and alerts on the frames: the third step of the redesign. Reload UI is enough.

- **Party and raid > Bar style** (Health and range card): Dark by default, so a full raid reads as one calm block:
  slate bars, the class colour on a strip and on the name, and lost health in deep red. Class gives the softened
  class colour instead. The raid follows the party's choice.
- **Party and raid > Health text**: a new choice, **Missing**, shows how much health a member has lost (-2.1k).
- **Alerts on frames** (Unit frames, under More, on by default): a frame's edge turns red while that unit has the
  enemy's attention, or blue, purple, green or brown for a debuff you can remove. Party, raid, player and target.
- **Roles**: tanks and healers carry a small T or H at the top right of their party or raid frame.
- **Raid frames**: a small Group label tops each column that has someone in it, names and numbers have the dark
  outline, and medium frames are a little smaller (86 by 34), so a 40-player raid takes less room.
- **Move frames**: the party and raid previews follow the party's Bar style.

## 1.15.0 (2026-12-19)

Bag window polish from the redesign proposal (P7). Reload UI is enough.

- **One grid**: each bag gets its own title with its used and total slots ("BACKPACK  14/16", the bank, the reagent
  bag and each bag by name), instead of one unbroken grid.
- **Footer**: the currencies you show on your backpack (up to three, the game's list) sit on the right of the bag
  window's footer. At a merchant, Sell junk takes their place.
- Quality edges on slots were already in since 1.12, with their own switch on the Bags page.

## 1.14.0 (2026-12-19)

New unit frames, the second step of the redesign. Reload UI is enough.

- **Unit frames > header**: the player, target and focus frames have a line over their bars with the level (coloured
  by how hard the unit is for you, gold for yourself), the name in its class or friend-or-foe colour, and the class
  or kind at the right (Elite, Rare, Boss or the creature type). The bar keeps the health numbers.
- **Unit frames > Portrait** (Bars card): a 3D face beside the player, target and focus bars, edged in the unit's
  colour; the target's sits on the right. Flat shows the game's picture instead, Off gives the bars the room.
- **Unit frames > Bar style** (Bars card): Class softens the colour a little toward the slate. Dark is new: slate
  bars, the class or friend-or-foe colour on a strip and on the name, and lost health in deep red. Party and raid
  frames follow it for now.
- **Bars**: every health and power bar has a fine dark edge inside it, and power bars are thinner.
- **Cast bar**: the spell's icon sits inside the bar at its left, the bar is grey when the cast can't be interrupted,
  and a red mark at the end of your own casts shows your latency.
- **Move frames**: the previews show the new header, portrait and Bar style.
- **Fixed:** the dark outline from 1.12.2 was dropped from unit frame names whenever the frames were laid out again
  (`UF.layout` set their font without it).

## 1.13.0 (2026-12-19)

A sidebar in the bag and bank windows. Reload UI is enough.

- **Sidebar**: down the left of the bag and bank windows. **View** picks Sections or One grid (the switch that was in
  the header moved here). **Show** picks All items or one section alone (New items, Gear, Consumables, Trade goods,
  Quest items, Junk, Other), each with how many you have. Empty sections show faded.
- **Self-check**: the Bags line counts the sidebar's rows.

## 1.12.2 (2026-12-19)

Fixes from the move-frames screenshot, the first step of the redesign. Reload UI is enough.

- **Move frames**: each frame now shows once. While you move frames, the real frame fades out behind its preview (the
  quest tracker, the target of target, the tooltip and the bag window too) and comes back on Done.
- **Move frames > Preview**: a new switch on the bar picks which group's frames show: Party, Raid 10, 25 or 40. The
  party and raid previews no longer draw on top of each other.
- **Move frames**: the grid is fainter, the two middle lines are softer, and boxes without a preview (the minimap,
  buff reminders) sit on slate instead of a bright theme-coloured fill. The box you pick is outlined in your theme's
  colour.
- **Bags preview**: shows your own items, in order, under a Bags title, instead of a screen of repeated sample icons.
- **Fixed:** names and numbers on unit, party and raid frames were hard or impossible to read on pale class colours
  (Priest, Paladin, Rogue). The text now has a thin dark outline (`NS.unitText` in UnitFrames.lua).

## 1.12.1 (2026-12-19)

Fixes from the first look at the new bag window in game. Reload UI is enough.

- **Fixed: free slots** counted the reagent bag's slots with the rest (24 free where the game said 10). The header now
  matches the game's backpack button and gives the reagent bag apart ("10 of 76 free, reagents 14"); in sections the
  reagent bag's free slots have their own tile.
- **Fixed: the bank** showed a bag that isn't in your bank (a 48-slot one). It now shows exactly the bags in the bank's
  bag slots, asked of the game (`B.bankList` guessed them as the bag ids right after your own bags), and never the
  reagent bag.
- **Item glow**: the game's bright blue glow over items is gone; new items get a faint gold glow instead.
- **Self-check**: the Bags line also says which bags count as the bank's, the reagent bag's free slots and which of
  the game's glows were hidden.

## 1.12.0 (2026-12-19)

A bag window of Beautiful UI's own, in place of the game's restyled one-bag window. After installing, Reload UI is
enough: no new files.

- **Sections or one grid**: your items in sections (new items, gear, consumables, trade goods, quest items, junk and
  other), each folding when you click its title, or every slot in one big grid. Switch in the window's header or on
  the Bags page (**View**). In sections, one empty slot stands for all of them with how many are free: drop an item
  on it to put it in your bags.
- **Slots**: the item level in the corner of gear, a green arrow on gear with a higher item level than what you wear
  there (only gear you can wear; where Leon's Academy marks an item, its mark shows instead), each slot edged in its
  item's quality colour, and grey junk faded. Each has its own switch on the Bags page.
- **Header**: search by name, section or quality (what doesn't match fades); Sort (the game tidies your bags); the
  view switch; your equipped bags (hover one to light its slots, drag a bag on or off); how many slots are free.
- **Footer**: your gold (hover it for every character's and the total), what your junk is worth, and **Sell junk** at
  a merchant.
- **Bank**: opens in a window of the same kind beside your bags, with its own Sort. Away from a banker, the **Bank**
  button shows it as you last left it.
- **Your other characters**: the menu at the top of the window shows any character's bags and bank as you last saw
  them, with their gold; **Forget** drops a character you deleted.
- **Counts in tooltips**: item tooltips say how many each of your characters has, in their bags and their bank.
- The item buttons on your own bags are the game's own, so clicking, using, moving and selling items work as before,
  and Leon's Academy's bag marks show on them. On a client that can't make them, the 1.7 bags (the game's one-bag
  window restyled) stay, and the self-check says so.
- **Bags page**: View, Slots across, Bank, Counts in tooltips, Item level, Upgrade arrows, Quality edges and Fade junk.
  One bag, Where and Free slots are gone: the window is always one window at its own spot (move-frames mode moves
  it), with free slots in its header.
- **Self-check**: which item buttons this client made, which of the game's windows were hidden, how new items and the
  tooltip counts work here, and how many characters are remembered.
- **Guide**: the Bags area rewritten for the new window.
## 1.11.0 (2026-12-19)

Move-frames mode shows what you're moving. Reload UI after installing is enough.

- **Previews in move-frames mode**: each frame's box now shows a preview of the real thing instead of a plain box
  with a name: your player, target, target of target, focus and pet frames with names and health (the real unit's
  when there is one, a sample otherwise), the party and raid frames filled with sample members, every action bar
  filled (each button's own picture, or a sample), your cast bar mid-cast, a sample tooltip, the quest tracker with
  sample quests, and the bags with their slots, at their real size. The minimap and the info bar show themselves, and
  the buff reminders show every reminder that's on, as samples. Done hides them all again.
- **Frame names on a tag**: a frame's name now sits on a small tag just outside its box, shown while you point at the
  frame or have it selected, so it never covers the frame (the info bar's name was drawn over the info bar's own
  text).
- **Bags, the quest tracker and tooltips clear of the side bars**: while the side bars are on, these three sit to
  their left, so their boxes no longer overlap the second right bar. Frames you moved yourself stay where you put
  them.
- **Real sizes**: the bags' and the quest tracker's boxes take their window's real size once it has been shown.
- **Guide**: a new Previews entry under Move frames.

## 1.10.0 (2026-12-19)

Every one of the game's action bars is now taken over. After installing, Reload UI is enough.

- **Extra bars** (on by default, a new setting on the Action bars card): the game's bars 6, 7 and 8 used to stay in the
  middle of the screen in the game's own look. They're now Beautiful UI bars like the others: the ones the game
  showed stack above the bottom bars (your pet, stance and cast bars move up above them), each moves on its own in
  move-frames mode, and their buttons, keybinds and cooldowns stay the game's own. Turn them off to hide them.
- **No game bar comes back**: the game's right-hand bars could show again at the right edge, beside your own. A game
  bar the game shows or moves again goes straight back under Beautiful UI's hidden frame, and a button it takes back
  or lays out on its own bar goes back into yours (after the fight, if you're in one).
- **Self-check**: the Action bars check now fails if any of the game's action bars is still on screen, naming it
  (including any bar it doesn't know yet), and lists which extra bars the game showed and how often the game tried to
  take a bar or button back.
- **Guide**: a new Extra bars line under Action bars.

## 1.9.1 (2026-12-19)

The settings window keeps every card and every line of text inside it. Reload UI is enough after installing.

- **Cards fit their text**: each card now grows to fit its note however many lines it wraps to, so the first choice no
  longer sits on the note's last line (Quick > Modules), and headings like "Where do you look in a fight?" have room
  under the note (Quick > Setup).
- **A taller window**: the settings window is 80 taller, so the Quick page fits without running past the bottom, and
  the background picture stays behind the cards.
- **Pages scroll**: a page taller than the window, such as one with a card's More open, scrolls with the mouse wheel
  and shows a slim bar on the right, instead of running out of the window.
- **The guide** sizes each feature's description to its text, so long descriptions are no longer cut short and an area
  with many features shows them all.
- **A wider sidebar**: page names like "Minimap and info bar" and "Windows and quests" no longer touch the sidebar's
  edge; a name that's still too long steps down a size. A long setting name stays inside its card too.
- **Module states** on the Quick page stay on one line between the module's name and its switch.
- **Self-check**: a new check measures the settings window with the game's own fonts and reports any card whose text
  runs past it, and which pages scroll.

## 1.9.0 (2026-12-19)

Buff reminders, on a new **Reminders** page (`/bui reminders`): the last part of the plan. After installing, Reload UI
is enough for the addon itself; only the AddOns list's short description of it waits for a full restart.

- **Buff reminders**: a short row of icons in the middle of the screen for what's missing from you, each named under
  it and drawn with the spell's own picture. The row moves in move-frames mode (each layout places it) and comes in
  three sizes. It takes no clicks, so it never gets in your way.
- **Your class's buffs** (on by default): your own buffs that you know: a paladin's aura and blessing, a priest's
  fortitude and Inner Fire, a mage's intellect and armour, a druid's Mark of the Wild, a warlock's demon armour, a
  hunter's aspect. Any one of a kind fills it (any aura, any blessing).
- **Weapon buffs** (on by default): rogues and shamans get a reminder when their main-hand weapon has no poison or
  imbue.
- **Well Fed** (off by default): in dungeons and raids, a reminder to eat.
- **When**: always (the default), only in a group, or only in dungeons and raids. Reminders always hide in a fight,
  when the game can hide buffs from addons.
- **Coming next** in the guide now says every part of the plan is in; a damage meter and a cooldown viewer are kept
  for later, and the threat meter, flight timer and zone levels go in Leon's Academy.
- **Self-check**: the buffs it knows for your class and what's missing now; and a new check that looks for the
  game's cooldown viewer, so we know whether the Cooldown viewer part can be built.
- **Guide**: a new Buff reminders area; `/bui reminders` under Commands.

## 1.8.0 (2026-12-19)

The quest tracker in Beautiful UI's look, on the page now called **Windows and quests** (`/bui quests` or
`/bui windows`). After installing, Reload UI is enough (no full restart): every file was already in the addon from 1.0.0.

- **Quest tracker**: the game's list of quests you follow sits on a Soft Slate card, and its own background fades.
  Its quests, objectives, clicks and collapse button stay the game's and work as before. **Card behind it** turns the
  card off if you prefer the quests floating on the screen.
- **Where**: at its own spot under the minimap, which moves in move-frames mode like any frame (each layout places
  it), or **The game's place**. When the game moves the tracker again it goes straight back to its spot; in a fight
  it waits until the fight ends.
- **In a fight**: **Fade** (the default) makes it faint until the fight ends, **Hide** hides it, **Show** leaves it.
- The Game windows page is now **Windows and quests**, with a Quest tracker card under the windows'.
- The whole part turns off under Quick > Modules (after Reload UI) and the game's tracker is left alone. Beside
  another UI addon's quest tracker, ours stays off. A client without the tracker gets a note that the part couldn't
  start, and nothing else is affected.
- **Guide**: a new Quest tracker area; `/bui quests` under Commands; 1.8 taken off Coming next.
- **Self-check**: which tracker the client has, whether its art was faded and whether it sits at its spot.

## 1.7.0 (2026-12-19)

Bags in Beautiful UI's look, on a new **Bags** page (`/bui bags`). After installing, Reload UI is enough (no full
restart): every file was already in the addon from 1.0.0.

- **One bag**: all your bags in one window, using the game's own one-bag setting (Beautiful UI turns it on for you;
  turn One bag off for a window per bag). The window sits on a Soft Slate card with the game's frame art faded.
- **Slots**: each slot is a slate square edged in its item's quality colour, from green up (**Quality edges**), and
  grey junk shows faded and colourless so what's left to sell stands out (**Fade junk**).
- **Free slots and Sort**: a strip under your bags says how many slots are free (for example "5 of 16 free") beside a
  **Sort** button that has the game tidy your bags. Sorting waits until you're out of a fight.
- **Where**: the one-bag window opens at its own spot, bottom right, which moves in move-frames mode like any frame;
  or pick **The game's place**. Each layout places it.
- **The game's buttons**: the item buttons stay the game's, so using, moving, selling and dragging items work as
  before, and marks other addons put on them (Leon's Academy's among them) stay.
- **Bank**: the bank gets the same card, quality edges and its own Sort button.
- Each choice applies at once; the whole part turns off under Quick > Modules (after Reload UI), leaving the game's
  bags and its one-bag setting alone. Beside another UI addon's bags, ours stay off.
- **Guide**: a new Bags area; `/bui bags` under Commands; 1.7 taken off Coming next.
- **Self-check**: which bag windows were found, the one-bag setting, how many slots were dressed, how the game fills
  them, your free slots, and whether the sort calls exist.

## 1.6.0 (2026-12-19)

Six of the game's windows in Beautiful UI's look, on a new **Game windows** page (`/bui windows`). After installing,
Reload UI is enough (no full restart): every file was already in the addon from 1.0.0.

- **Game windows**: the character window, spellbook, talents, mail (the mailbox, an opened letter and the send page),
  merchant and the game menu (Escape) each get a Soft Slate card behind them, edged in your theme, with a thin
  theme-coloured line under the title. The windows' own frame art fades out.
- **Nothing moves**: every button, tab, item slot and list stays the game's, where the game put it, so the windows
  work exactly as before and other addons' additions to them stay.
- **One at a time**: each window has its own switch on the Game windows card and changes at once, no reload; off
  gives that window the game's look back. The whole part turns off under Quick > Modules (after Reload UI).
- **Later windows**: the spellbook and talents, which the game can load only when you first open them, get the look
  as soon as they load.
- Beside another UI addon that restyles the game's windows, ours stay off.
- **Guide**: a new Game windows area; `/bui windows` under Commands; 1.6 taken off Coming next.
- **Self-check**: which windows were found and restyled, how much art was faded on each, and which weren't found
  yet.

## 1.5.0 (2026-12-19)

Nameplates in Beautiful UI's look, on a new **Nameplates** page (`/bui plates`). After installing, Reload UI is enough
(no full restart): every file was already in the addon from 1.0.0.

- **Nameplates**: a slim plate in the Soft Slate look sits over each of the game's nameplates: a health bar in
  friend-or-foe colours, the name above it and the health as a percent. The game's own plate stays underneath and
  still takes your clicks; only its look fades out, and it comes back when the part is off.
- **Size**: small, medium or large. **Health text**: percent (the default), health, both or none; small plates
  leave it out.
- **Threat colours**: in a fight, a creature's bar shows your threat on it. As a tank: green while you hold it,
  orange when you're losing it, red when it's on someone else. As damage or a healer: orange when you're close to
  pulling it, red when it's on you. **By your spec** (the default) picks tank colours on a tank spec; Tank, Damage or
  healer, and Off are there too.
- **Class colours** (on by default): players' plates and names in their class colour.
- **Cast bars** (on by default): a thin bar under a plate while that unit casts, with the spell's name; red when it's
  interrupted.
- **Your debuffs** (on by default): up to four of your own debuffs above an enemy's plate, with their timers.
- **Your target**: its plate is edged in your theme's colour, and the others fade a little while you have one
  (**Fade the others**, under More). A unit's **raid marker** shows beside its plate.
- **Friendly plates** (on by default): friendly players and creatures get the look too; turn it off to leave them to
  the game. In dungeons the game keeps friendly plates to itself, so those stay the game's. Your own plate (the
  game's personal resource display) is left alone.
- Beside another UI addon's nameplates, ours stay off.
- **Guide**: a new Nameplates area; `/bui plates` under Commands; 1.5 taken off Coming next.
- **Self-check**: plates made and on screen, how many had the game's look faded, and whether this client has the
  threat and spec-role calls the threat colours use.

## 1.4.0 (2026-12-19)

Tooltips and a slim chat, both in Beautiful UI's look, on a new **Tooltips and chat** page (`/bui tips` or
`/bui chat`). After installing, Reload UI is enough (no full restart): every file was already in the addon from 1.0.0.

- **Tooltips**: the game's tooltips get a Soft Slate card behind them; their own border fades out. An item's tooltip
  is edged in its quality's colour (green and up), a player's in their class colour (their name too), a creature's in
  friend-or-foe colour. Nothing in the tooltip is replaced, so lines other addons add (prices, notes) stay.
- **Where**: tooltips that would sit in the game's corner go to **Their own spot**, bottom right, which moves in
  move-frames mode like any frame, or **At the mouse**.
- **In a fight**: **Show** (the default), **With Shift** (only while you hold Shift) or **Hide**.
- **Health bar** (on by default): a thin bar under a player's or creature's tooltip, in their colour. **Target line**
  (on by default): who they're targeting, or You.
- **Chat**: a card behind each chat window and its typing box, flat tabs, your look's font at **Text size** small,
  medium or large. Docking, tabs, channels and the game's own chat settings are untouched.
- **Web links** (on by default): web addresses in chat become links; clicking one opens a box with the address
  selected for Ctrl+C (the game can't open web pages itself). The game's own links are left alone.
- **Copy button** (on by default): a faint button at each window's top right puts its last 300 lines in a box to copy
  from, as plain text.
- **Fade old lines** (on by default, as the game does): turn it off to keep lines until they scroll away.
- Each part can be turned off on its own (Quick > Modules, then Reload UI) and the game's own look comes back; beside
  another UI addon's tooltips or chat, ours stay off.
- **Guide**: new Tooltips and Chat areas; `/bui chat` under Commands; 1.4 taken off Coming next.
- **Self-check**: which tooltips were restyled and how their contents are read; chat windows found, art faded, how
  link clicks are heard and whether lines can be read for copying.

## 1.3.0 (2026-12-19)

Raid frames, and a profile for each talent spec. After installing, Reload UI is enough (no full restart): every file
was already in the addon from 1.0.0.

- **Raid frames** (new Raid card on the page now called **Party and raid**, `/bui raid`): your raid's frames in place
  of the game's, in one block you move as one in move-frames mode. Each raid group gets a column (**Groups: Side by
  side**, the default) or a row (**Stacked**), members in roster order. **Size**: small, medium or large. Click a
  member to target them; right-click for their menu. The block shows only in a raid; the game's raid tools (ready
  check, markers) stay where they were. Names sit at the top of each frame and the health text at the bottom right.
- **Like the party**: the raid frames follow the party's **Health text**, **Power bars**, **Fade out of range** and
  **Show**, and its **Debuffs** choice, with up to two debuffs inside each frame (edged in their kind's colour). Raid
  frames leave buffs off. These choices' tips now say they cover both.
- **Group changes in a fight**: a member who changes group keeps their spot until the fight ends (frames can't move in
  combat), and their frame always shows the right person.
- **Talent specs** (new card on Profiles): pick a profile for each of this character's specs. Changing spec switches
  to it, with a line in chat, and logging in on that spec starts on it. **Don't switch** (the default) leaves the
  profile alone. Deleting a profile takes it off the specs.
- **Switching profile applies at once**: every setting that differs between the two profiles takes effect straight
  away, as if you'd picked it. Only a new theme, edges, font or a part turned on or off still waits for Reload UI.
- **Layouts**: each places the raid block (Classic puts it where the party sits; Compact makes it small).
- **Guide**: new Raid frames area; Talent specs and the new Switch wording under Profiles; `/bui raid` under
  Commands; 1.3 taken off Coming next.
- **Self-check**: checks the raid frames (buttons, the game's raid frames found and hidden, the roster call) and which
  talent calls this client has.

## 1.2.0 (2026-12-19)

Buffs and debuffs on party frames, action bars, a Show choice for each part, three setup questions, and profile
sharing. After installing, Reload UI is enough (no full restart): every file was already in the addon from 1.0.0.

- **Party buffs and debuffs** (new card on the Party frames page): up to three debuffs beside each member, edged in
  their kind's colour (blue magic, purple curse, green poison, brown disease), with stacks and a timer swipe, then up
  to three smaller buffs. **Debuffs**: All, **You can remove** (only the ones your spells can take off) or None.
  **Buffs**: **Yours** (the default), All or None. They sit to the right of each member, or under them when the block
  runs across. Hover one for its tooltip.
- **Action bars** (new page, `/bui bars`): your action bars in Beautiful UI's places and look. They are the game's own
  buttons moved into Beautiful UI's bars, so what's on them, your keybinds, cooldowns and the main bar's paging
  (stances, forms, stealth) work as before. Each button gets a slate square behind it, a cropped picture and its
  keybind shortened (S for Shift, C for Ctrl, A for Alt, M4 for mouse button 4). **Bottom bars** (1, 2 or 3 stacked at
  the bottom; 2 by default), **Side bars** (the game's two right-hand bars standing up at the right edge, on mouse over
  by default), **Pet and stance bars** (above the bottom bars; the pet bar only while you have a pet), **Button size**,
  **Keybind text** and **Macro names**. Each bar moves on its own in move-frames mode; until you move one, it follows
  the button size and how many bars stack. The game's own bars are emptied and hidden, and come back when the part is
  off. Beside another UI addon's action bars, ours stay off.
- **Show**, for the unit frames (player and pet), the party block, the action bars and the info bar: **Always** (the
  default), **In combat** (shows in a fight, with a target, or under the mouse), **Out of combat** (fades out in a fight
  unless the mouse is over it) or **Mouse over**. Faded frames still work, and move-frames mode shows everything. It
  sits under the first card's More on each page, and on the Buttons card for the action bars.
- **Setup** (new card at the top of Quick, `/bui setup`): three questions (where you look in a fight, how much on
  screen, your role) and **Set up my layout** picks Centred, Classic or Compact for you; a healer's party block moves
  near the middle. One step to undo. A fresh install opens on it once; an install from 1.0 or 1.1 doesn't.
- **Share a profile** (new card on Profiles, `/bui export`): **Copy this profile** puts the profile in use in the box
  as one line of text, selected for Ctrl+C. Paste someone's string and **Use a pasted string**: it becomes a new
  profile (named after theirs) and this character switches to it. A cut or changed string is refused with a reason,
  and only settings and frame places this version knows are taken.
- **Your cast bar** sits above the action bars while they're on.
- **Layouts**: Compact also picks small action buttons.
- **Guide**: new Action bars and Show areas; Buffs and debuffs under Party frames; Share under Profiles; the setup
  questions as Getting started's step 2; `/bui setup`, `/bui bars` and `/bui export` under Commands; 1.2 taken off
  Coming next.
- **Self-check**: checks the action bars (buttons found per bar, which game bits were hidden, which kind of client)
  and which aura calls this client has.

## 1.1.0 (2026-12-19)

Party frames, focus and pet frames, and Undo. After installing, Reload UI is enough (no full restart): every file was
already in the addon from 1.0.0.

- **Party frames** (new page in the settings window): your group's frames in place of the game's, in one block you
  move as one in move-frames mode. Click a member to target them; right-click for their menu. **Size** (small, medium
  or large), **Direction** (down or across), **Include yourself** (your own frame first), **Health text** (percent by
  default), **Power bars** and **Fade out of range** (members too far for your spells fade). The group leader gets a
  small crown, and an offline member says so. The block shows in a group; under **More**, **Hide in a raid** (on by
  default) hides it in a raid until raid frames arrive.
- **Focus frame**: your focus, with a thin bar under it while it casts. **Pet frame**: a small frame for your pet, with
  its power bar. Each has a switch on the Unit frames page; turned off, the game's own frame comes back.
- **Target and focus casts** (was Target's casts, under the Bars card's More) now covers the bar under the focus too.
- **Undo**, in the settings window's header, on move-frames mode's bar, or `/bui undo`: takes back your last change,
  and again to go further back (up to 30 steps this session). A setting, a slider drag, a card's **Reset**, a
  **Layout**, a frame you dragged, a frame's arrow-key nudges in a row, and **Reset this profile** are one step each.
  Its tip names the step, and the line under the header says what it undid. Switching or making a profile starts
  Undo afresh.
- **Layouts** place the focus, pet and party frames too; **Compact** makes the party small.
- **Guide**: new Party frames area; Undo under Settings window, Move frames and Profiles; Focus and pet under Unit
  frames; `/bui undo` under Commands; 1.1 taken off Coming next.
- **Self-check**: checks the focus, pet and party frames, and lists which of the game's party frames this client has.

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
