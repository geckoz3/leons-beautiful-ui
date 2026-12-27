-- Leon's Beautiful UI: every setting, declared once. The settings pages (Options.lua) and the click-to-edit cards in
-- move-frames mode (Mover.lua) are built from this list, and the offline tests count it: each module has a settings
-- budget (NS.BUDGET), and a module over its budget fails the tests. Adding a setting means removing one or raising
-- the budget on purpose.
-- A setting: {mod, key, kind, default, label, tip, card, choices = {{value, label, tip}}, lo, hi, step, fmt,
--   more = true (behind the card's More), reload = true (applies after Reload UI), account = true (saved for the
--   whole account, not per profile)}
-- kinds: toggle, choice (buttons for up to 4, a dropdown for more), slider, theme, picture, shapes (the action bars'
--   buttons, rows and columns, one bar at a time)
local _, NS = ...
NS = NS or {}
local L = NS.L

NS.SETTINGS, NS.SETTING = {}, {}
-- the budget per group (a module's group is its own key unless NS.GROUP says otherwise)
NS.BUDGET = {quick = 11, unitframes = 22, minimap = 14, profiles = 15, party = 17, actionbars = 15, nameplates = 16,
  chat = 10, bags = 10, skins = 31, auras = 7, meter = 4}
NS.GROUP = {look = "quick", infobar = "minimap", mover = "profiles", raid = "party", tooltips = "skins",
  questtracker = "skins", reminders = "skins", cooldowns = "skins"}
function NS.groupOf(mod) return NS.GROUP[mod] or mod end
local SIZES = {{"S", "Small"}, {"M", "Medium"}, {"L", "Large"}}
-- the Show choice every part with frames on screen has (NS.fader in Core.lua): faded out, never hidden, so it works in
-- combat and the frames stay clickable
local SHOW = {{"always", "Always"}, {"combat", "In combat", "Shows in combat or under the mouse. Selecting a target alone keeps it hidden."},
  {"ooc", "Out of combat", "Fades out in a fight unless the mouse is over it."},
  {"hover", "Mouse over", "Shows only while the mouse is over it."}}
NS.SHOW = SHOW
-- (1.34) and also hide it: a sum of these rules (kind "flags"), mouse over still brings it back
local HIDE = {{1, "Mounted", "When mounted or on a flight."}, {2, "Resting", "When resting in a city or an inn."},
  {4, "Not in a group"}, {8, "Outside instances", "Outside dungeons and raids."}}
NS.HIDE = HIDE
local function opt(def)
  def.id = def.mod .. "." .. def.key
  table.insert(NS.SETTINGS, def)
  NS.SETTING[def.id] = def
  return def
end
NS.opt = opt

-- ---------------------------------------------------------------- Quick and Look
opt({mod = "quick", key = "preset", kind = "choice", default = "centred", card = "Layout", label = "Layout",
  tip = "Where your frames sit. Picking one moves every frame to that layout's place and size; move-frames mode fine-tunes it.",
  choices = {{"centred", "Centred", "Player and target under your character, where your eyes are in a fight."},
    {"classic", "Classic", "Player and target at the top left, like the game's own frames."},
    {"compact", "Compact", "Small frames close together under your character."}},
  apply = function(v) NS.applyPreset(v) end})
opt({mod = "quick", key = "scale", kind = "slider", default = 1, lo = 0.7, hi = 1.4, step = 0.05, card = "Layout", label = "Scale",
  tip = "The size of every frame Beautiful UI draws. The game's own UI scale stays as it is.",
  fmt = function(v) return math.floor(v * 100 + 0.5) .. "%" end})
opt({mod = "look", key = "theme", kind = "theme", default = "class", card = "Look", label = "Theme", reload = true,
  tip = "The colour through every frame and window. Your class: the class you log in on."})
opt({mod = "look", key = "artPick", kind = "picture", default = nil, card = "Look", label = "Picture behind windows",
  tip = "One of the theme's loading screens from the game, behind the settings window and (with Other windows on) your bags, bank and the game's windows."})
opt({mod = "look", key = "artLevel", kind = "choice", default = 2, card = "Look", label = "Game art",
  tip = "How strongly the picture shows behind the windows. Other windows get a thicker shade, so their text stays easy to read.",
  choices = {{0, "Off"}, {1, "Soft"}, {2, "Medium"}, {3, "Strong"}}})
opt({mod = "look", key = "artAll", kind = "toggle", default = true, card = "Look", label = "Other windows", more = true,
  tip = "The picture also shows behind your bags, bank and the game's windows (character, spellbook, mail and the rest). Off: only behind the settings window."})
opt({mod = "look", key = "edges", kind = "choice", default = "round", card = "Look", label = "Edges", reload = true,
  tip = "Rounded corners (the Soft Slate look) or square corners with 1px outlines, everywhere.",
  choices = {{"round", "Rounded"}, {"square", "Square"}}})
opt({mod = "look", key = "font", kind = "choice", default = "inter", card = "Look", label = "Font", reload = true,
  tip = "The font on your frames and the info bar.", choices = {{"inter", "Inter"}, {"game", "Game font"}}})
opt({mod = "look", key = "bars", kind = "choice", default = "smooth", card = "Look", label = "Bars", reload = true,
  tip = "Health, power and cast bars: shaded top to bottom, glossy like polished stone, or one flat colour.",
  choices = {{"smooth", "Smooth"}, {"gloss", "Gloss"}, {"flat", "Flat"}}})
opt({mod = "look", key = "cards", kind = "choice", default = "glass", card = "Look", label = "Cards", reload = true,
  tip = "Your frames' fill: Glass, darker with a faint sheen so text reads on any ground (Leon's Academy's look), or the lighter Slate.",
  choices = {{"glass", "Glass"}, {"slate", "Slate"}}})
opt({mod = "look", key = "depth", kind = "choice", default = "soft", card = "Look", label = "Depth", reload = true,
  tip = "Shadows under frames, a light top edge, shaded bars and soft glows. Flat turns them all off.",
  choices = {{"flat", "Flat"}, {"soft", "Soft"}, {"deep", "Deep"}}})

-- ---------------------------------------------------------------- Unit frames
opt({mod = "unitframes", key = "enabled", kind = "toggle", default = true, card = "Frames", label = "Player and target frames", reload = true,
  tip = "Beautiful UI's player, target, target-of-target, focus and pet frames in place of the game's."})
opt({mod = "unitframes", key = "playerSize", kind = "choice", default = "M", card = "Frames", label = "Player size", choices = SIZES,
  tip = "Small, medium or large. Move-frames mode places it."})
opt({mod = "unitframes", key = "targetSize", kind = "choice", default = "M", card = "Frames", label = "Target size", choices = SIZES,
  tip = "Small, medium or large."})
opt({mod = "unitframes", key = "tot", kind = "toggle", default = true, card = "Frames", label = "Target of target",
  tip = "A small frame for whoever your target is targeting."})
opt({mod = "unitframes", key = "focus", kind = "toggle", default = true, card = "Frames", label = "Focus frame",
  tip = "A frame for your focus, with a thin bar under it while it casts. Off: the game's own focus frame."})
opt({mod = "unitframes", key = "pet", kind = "toggle", default = true, card = "Frames", label = "Pet frame",
  tip = "A small frame for your pet, with its power bar. Off: the game's own pet frame."})
opt({mod = "unitframes", key = "healthText", kind = "choice", default = "both", card = "Bars", label = "Health text",
  tip = "What the health bar says.", choices = {{"both", "Both"}, {"value", "Health"}, {"percent", "Percent"}, {"none", "None"}}})
opt({mod = "unitframes", key = "powerText", kind = "choice", default = "value", card = "Bars", label = "Power text",
  tip = "Numbers on the power bar of your player, target and focus frames (the bar grows to hold them).",
  choices = {{"both", "Both"}, {"value", "Power"}, {"percent", "Percent"}, {"none", "None"}}})
opt({mod = "unitframes", key = "color", kind = "choice", default = "class", card = "Bars", label = "Health colour",
  tip = "Class colours for players and friend-or-foe colours for creatures, your theme's colour for everyone, or your own colours.",
  choices = {{"class", "Class"}, {"theme", "Theme"}, {"own", "My own", "Pick the two colours for each bar directly below."}}})
opt({mod = "unitframes", key = "swatches", kind = "swatches", default = nil, card = "Bars", label = "My own colours",
  tip = "With Health colour on My own: each bar's colour runs from the left swatch to the right one. Click a swatch for the game's colour picker.",
  choices = {{"health", "Health"}, {"mana", "Mana"}, {"cast", "Cast bar"}}})
opt({mod = "unitframes", key = "style", kind = "choice", default = "class", card = "Bars", label = "Bar style",
  tip = "Class: health in your class or the creature's colour, softened. Dark: slate bars, the colour on a strip and the name, lost health in deep red.",
  choices = {{"class", "Class"}, {"dark", "Dark"}}})
opt({mod = "unitframes", key = "portrait", kind = "choice", default = "3d", card = "Bars", label = "Portrait",
  tip = "A picture of the unit beside the player, target and focus bars: its 3D face, the game's flat portrait, or none.",
  choices = {{"3d", "3D"}, {"2d", "Flat"}, {"off", "Off"}}})
opt({mod = "unitframes", key = "power", kind = "toggle", default = true, card = "Bars", label = "Power bars",
  tip = "Mana, rage or energy under the health bar."})
opt({mod = "unitframes", key = "cast", kind = "toggle", default = true, card = "Bars", label = "Cast bar",
  tip = "Your casts on a bar of their own; move-frames mode places it."})
opt({mod = "unitframes", key = "targetCast", kind = "toggle", default = true, card = "Bars", label = "Target and focus casts", more = true,
  tip = "A thin bar under the target and focus frames while they cast."})
opt({mod = "unitframes", key = "heals", kind = "toggle", default = true, card = "Bars", label = "Incoming heals and shields", more = true,
  tip = "On every health bar (party and raid too): heals on their way in soft green after the health, then shields in a light band, so you can see who is already being looked after."})
opt({mod = "unitframes", key = "bosses", kind = "toggle", default = true, card = "Boss frames", label = "Boss frames",
  tip = "Up to five boss frames, stacked in one block, with each boss's health and cast. They show only in an encounter; move them in move-frames mode."})
opt({mod = "unitframes", key = "bossSize", kind = "choice", default = "M", card = "Boss frames", label = "Size", choices = SIZES,
  tip = "The boss frames' size."})
opt({mod = "unitframes", key = "show", kind = "choice", default = "always", card = "Frames", label = "Show", choices = SHOW, more = true,
  tip = "Choose when unit frames and their cast bars appear."})
opt({mod = "unitframes", key = "hide", kind = "flags", default = 0, card = "Frames", label = "Also hide", choices = HIDE, more = true,
  tip = "Hide unit frames and cast bars at these times. Mouse over to reveal them."})
opt({mod = "unitframes", key = "alerts", kind = "toggle", default = true, card = "Bars", label = "Alerts on frames", more = true,
  tip = "A frame's edge turns red when that unit has the enemy's attention, or the colour of a debuff you can remove (blue magic, purple curse, green poison, brown disease). Party, raid, player and target."})
opt({mod = "unitframes", key = "level", kind = "toggle", default = true, card = "Frames", label = "Level", more = true,
  tip = "The level beside the name."})

-- ---------------------------------------------------------------- Party frames
opt({mod = "party", key = "enabled", kind = "toggle", default = true, card = "Party", label = "Party frames", reload = true,
  tip = "Beautiful UI's party frames in place of the game's: one block you move as one in move-frames mode."})
opt({mod = "party", key = "size", kind = "choice", default = "M", card = "Party", label = "Size", choices = SIZES,
  tip = "Small, medium or large, for every member."})
opt({mod = "party", key = "grow", kind = "choice", default = "down", card = "Party", label = "Direction",
  tip = "Members one under another, or side by side.", choices = {{"down", "Down"}, {"across", "Across"}}})
opt({mod = "party", key = "player", kind = "toggle", default = false, card = "Party", label = "Include yourself",
  tip = "Your own frame first in the block, while you're in a group."})
opt({mod = "party", key = "hideInRaid", kind = "toggle", default = true, card = "Party", label = "Hide in a raid", more = true,
  tip = "The party block hides while you're in a raid, where the raid frames show everyone. Off: it shows your own raid group too."})
opt({mod = "party", key = "healthText", kind = "choice", default = "percent", card = "Health and range", label = "Health text",
  tip = "What each party and raid member's health bar says. Missing: how much health they've lost, the number a healer needs.",
  choices = {{"both", "Both"}, {"value", "Health"}, {"percent", "Percent"}, {"missing", "Missing"}, {"none", "None"}}})
opt({mod = "party", key = "style", kind = "choice", default = "dark", card = "Health and range", label = "Bar style",
  tip = "For party and raid frames. Dark: slate bars, the class colour on a strip and the name, lost health in deep red, so trouble stands out. Class: the class colour, softened.",
  choices = {{"dark", "Dark"}, {"class", "Class"}}})
opt({mod = "party", key = "power", kind = "toggle", default = true, card = "Health and range", label = "Power bars",
  tip = "A thin mana, rage or energy bar under each party and raid member's health."})
opt({mod = "party", key = "range", kind = "toggle", default = true, card = "Health and range", label = "Fade out of range",
  tip = "Party and raid members too far away for your spells fade."})
opt({mod = "party", key = "debuffs", kind = "choice", default = "all", card = "Buffs and debuffs", label = "Debuffs",
  tip = "Up to three debuffs beside each party member (two inside each raid frame), edged in their kind's colour (magic, curse, poison, disease).",
  choices = {{"all", "All"}, {"dispel", "You can remove", "Only the ones your spells can take off."}, {"none", "None"}}})
opt({mod = "party", key = "buffs", kind = "choice", default = "all", card = "Buffs and debuffs", label = "Buffs",
  tip = "Choose which buffs appear in the compact party and raid rows. Hover over a member to see all effects.",
  choices = {{"mine", "Yours", "Only buffs you cast on them."}, {"all", "All"}, {"none", "None"}}})
opt({mod = "party", key = "show", kind = "choice", default = "always", card = "Party", label = "Show", choices = SHOW, more = true,
  tip = "When the party and raid frames show while you're in a group."})
opt({mod = "party", key = "hide", kind = "flags", default = 0, card = "Party", label = "Also hide", choices = HIDE, more = true,
  tip = "Hide the party and raid frames at these times too, whatever Show says. Mouse over still brings them back."})

-- ---------------------------------------------------------------- Raid frames (1.3): health, range, debuffs and Show follow the party's
opt({mod = "raid", key = "enabled", kind = "toggle", default = true, card = "Raid", label = "Raid frames", reload = true,
  tip = "Beautiful UI's raid frames in place of the game's: one block of up to eight groups you move as one in move-frames mode."})
opt({mod = "raid", key = "size", kind = "choice", default = "M", card = "Raid", label = "Size", choices = SIZES,
  tip = "Small, medium or large, for every raid member."})
opt({mod = "raid", key = "tools", kind = "toggle", default = true, card = "Raid tools", label = "Raid tools",
  tip = "A Raid tools tab while you're in a group, in place of the game's raid manager. Click it for the target markers (click puts one on your target, right-click takes it off), the floor markers (click one, then the ground), Ready check, Role check, Pull in 10, Clear marks, Clear floor and Leave group. Move it in move-frames mode."})
opt({mod = "raid", key = "grow", kind = "choice", default = "columns", card = "Raid", label = "Groups",
  tip = "Each raid group in a column of its own, side by side, or each in a row, one under another.",
  choices = {{"columns", "Side by side"}, {"rows", "Stacked"}}})

-- ---------------------------------------------------------------- Action bars
-- (1.45.0) which bars show is set one bar at a time (Each bar, Show this bar). Bottom bars, Side bars, Extra bars and
-- Pet and stance bars stay as hidden settings: the layouts set them, and a bar left as it is follows them.
opt({mod = "actionbars", key = "enabled", kind = "toggle", default = true, card = "Action bars", label = "Action bars", reload = true,
  tip = "Beautiful UI's action bars in place of the game's. Your buttons, keybinds and paging stay the game's own."})
opt({mod = "actionbars", key = "rows", kind = "choice", default = 2, card = false, hidden = true, label = "Bottom bars",
  tip = "How many bars stack at the bottom: the main bar, then the game's bottom left and bottom right bars.",
  choices = {{1, "1"}, {2, "2"}, {3, "3"}}})
opt({mod = "actionbars", key = "side", kind = "toggle", default = true, card = false, hidden = true, label = "Side bars",
  tip = "The game's two right-hand bars, standing up at the right edge."})
opt({mod = "actionbars", key = "extra", kind = "toggle", default = true, card = false, hidden = true, label = "Extra bars",
  tip = "The game's bars 6, 7 and 8 (those it showed), stacked above the bottom bars."})
opt({mod = "actionbars", key = "petStance", kind = "toggle", default = true, card = false, hidden = true, label = "Pet and stance bars",
  tip = "Your pet's buttons (while you have a pet) and your stances, forms or auras, above the bottom bars."})
opt({mod = "actionbars", key = "size", kind = "choice", default = "M", card = false, hidden = true, label = "Button size", choices = SIZES,
  tip = "Small, medium or large buttons on every bar."})
opt({mod = "actionbars", key = "menus", kind = "toggle", default = true, card = "Action bars", label = "Menu and bag bars",
  tip = "The game's menu buttons and bag buttons in slate cards of their own, placed in move-frames mode. Off gives them back to the game."})
opt({mod = "actionbars", key = "shapes", kind = "shapes", default = nil, card = "Each bar", label = "Each bar",
  tip = "Pick a bar, then its own settings: whether it shows, its scale, how many of its buttons show and how many rows or columns they make. The buttons you leave out stay the game's, just hidden."})
opt({mod = "actionbars", key = "keybinds", kind = "toggle", default = true, card = "Buttons", label = "Keybind text",
  tip = "The key for each button, shortened (S for Shift, C for Ctrl, A for Alt, M4 for mouse button 4)."})
opt({mod = "actionbars", key = "macros", kind = "toggle", default = true, card = "Buttons", label = "Macro names",
  tip = "A macro's name along the bottom of its button."})
opt({mod = "actionbars", key = "xp", kind = "toggle", default = true, card = "Action bars", label = "Experience bar",
  tip = "A slim experience strip over the bars, your rested part in soft blue past it. Its numbers show under the mouse. Hidden at the top level."})
opt({mod = "actionbars", key = "rep", kind = "toggle", default = true, card = "Action bars", label = "Reputation bar", more = true,
  tip = "The faction you watch, in its standing's colour, over the bars. At the top level it takes the experience bar's place."})
opt({mod = "actionbars", key = "show", kind = "choice", default = "always", card = "Buttons", label = "Show", choices = SHOW,
  tip = "When the bars show. Faded bars still work: their keys and clicks go through."})
opt({mod = "actionbars", key = "sideHover", kind = "toggle", default = false, card = "Buttons", label = "Bars 4 and 5 on mouse over", more = true,
  tip = "Action bars 4 and 5 (the side bars) show only while the mouse is over them, whatever Show says."})
opt({mod = "actionbars", key = "hide", kind = "flags", default = 1, card = "Buttons", label = "Also hide", choices = HIDE, more = true,
  tip = "Hide the bars at these times too, whatever Show says: when mounted, out of the box. Mouse over still brings them back."})

-- ---------------------------------------------------------------- Minimap and info bar
opt({mod = "minimap", key = "enabled", kind = "toggle", default = true, card = "Minimap", label = "Minimap", reload = true,
  tip = "Beautiful UI's minimap: square or round, in a card, with the addon buttons tidied away."})
-- Quest combat behaviour and reminder timing stay independent of these extra conditions.
for _, pair in ipairs({{"minimap", "Minimap"}, {"questtracker", "Quest tracker"}, {"reminders", "Buff reminders"}, {"meter", "Combat meters"}}) do
  opt({mod = pair[1], key = "hide", kind = "flags", default = 0, card = pair[2], label = "Also hide", choices = HIDE, more = true,
    tip = "Hide this frame in the selected situations. Mouse over to reveal it."})
end
opt({mod = "minimap", key = "show", kind = "choice", default = "always", card = "Minimap", label = "Show", choices = SHOW, more = true,
  tip = "Choose when the minimap appears. Its info bar has separate settings."})
opt({mod = "minimap", key = "shape", kind = "choice", default = "square", card = "Minimap", label = "Shape",
  choices = {{"square", "Square"}, {"round", "Round"}}, tip = "A square map in a card, or a round one."})
opt({mod = "minimap", key = "size", kind = "choice", default = "M", card = "Minimap", label = "Size", choices = SIZES,
  tip = "Small, medium or large."})
opt({mod = "minimap", key = "collect", kind = "toggle", default = true, card = "Minimap", label = "Gather addon buttons",
  tip = "Other addons' minimap buttons are tidied away into the game's addon menu (the counter at the map's corner)."})
opt({mod = "minimap", key = "zone", kind = "toggle", default = true, card = "Minimap", label = "Zone name",
  tip = "The zone's name and your coordinates across the top of the map."})
opt({mod = "infobar", key = "enabled", kind = "toggle", default = true, card = "Info bar", label = "Info bar", reload = true,
  tip = "A strip with the time, your gold, your gear's durability and your addons' buttons."})
opt({mod = "infobar", key = "place", kind = "choice", default = "minimap", card = "Info bar", label = "Where",
  choices = {{"minimap", "Under the map"}, {"top", "Top of the screen"}},
  tip = "Under the minimap (it follows the map), or across the top of the screen (move-frames mode places it)."})
opt({mod = "infobar", key = "clock24", kind = "toggle", default = false, card = "Info bar", label = "24-hour clock",
  tip = "14:05 rather than 2:05 PM."})
opt({mod = "infobar", key = "launchers", kind = "toggle", default = true, card = "Info bar", label = "Addon buttons",
  tip = "Buttons for your other addons that offer one, at the end of the bar."})
opt({mod = "infobar", key = "show", kind = "choice", default = "always", card = "Info bar", label = "Show", choices = SHOW, more = true,
  tip = "When the info bar shows."})
opt({mod = "infobar", key = "hide", kind = "flags", default = 1, card = "Info bar", label = "Also hide", choices = HIDE, more = true,
  tip = "Hide the info bar at these times too, whatever Show says: when mounted, out of the box. Mouse over still brings it back."})
opt({mod = "infobar", key = "speed", kind = "toggle", default = false, card = "Info bar", label = "Frame rate and latency", more = true,
  tip = "Frames per second and your connection's delay."})

-- ---------------------------------------------------------------- Tooltips and chat (1.4)
opt({mod = "tooltips", key = "enabled", kind = "toggle", default = true, card = "Tooltips", label = "Tooltips", reload = true,
  tip = "The game's tooltips in Beautiful UI's look, edged in the item's quality or the unit's colour. Lines other addons add stay."})
opt({mod = "tooltips", key = "anchor", kind = "choice", default = "spot", card = "Tooltips", label = "Where",
  tip = "Tooltips that would go to the game's corner sit at their own spot (move-frames mode places it), or follow the mouse.",
  choices = {{"spot", "Their own spot"}, {"cursor", "At the mouse"}}})
opt({mod = "tooltips", key = "combat", kind = "choice", default = "show", card = "Tooltips", label = "In a fight",
  tip = "Tooltips as usual in a fight, only while you hold Shift, or not at all.",
  choices = {{"show", "Show"}, {"shift", "With Shift"}, {"hide", "Hide"}}})
opt({mod = "tooltips", key = "health", kind = "toggle", default = true, card = "Tooltips", label = "Health bar",
  tip = "A thin health bar under a player's or creature's tooltip, in their colour."})
opt({mod = "tooltips", key = "target", kind = "toggle", default = true, card = "Tooltips", label = "Target line",
  tip = "A line saying who the player or creature is targeting."})
opt({mod = "chat", key = "enabled", kind = "toggle", default = true, card = "Chat", label = "Chat", reload = true,
  tip = "General includes conversations from the dedicated tabs. Resize the window to fit more tabs or click the final count to see the rest."})
opt({mod = "chat", key = "size", kind = "choice", default = "M", card = "Chat", label = "Text size",
  tip = "Small, medium or large chat text, in your look's font.", choices = SIZES})
opt({mod = "chat", key = "links", kind = "toggle", default = true, card = "Chat", label = "Web links",
  tip = "Web addresses in chat become links: click one to copy it."})
opt({mod = "chat", key = "copy", kind = "toggle", default = true, card = "Chat", label = "Copy button",
  tip = "A small button at each window's top right puts its recent lines in a box to copy from."})
opt({mod = "chat", key = "history", kind = "toggle", default = true, card = "Chat", label = "Keep chat after reload",
  tip = "Each window's last 200 lines of player chat come back after Reload UI or logging in again, for a day. Lines the game hides from addons, like chat in a boss fight, aren't kept."})
opt({mod = "chat", key = "buttons", kind = "toggle", default = false, card = "Chat", label = "Side buttons",
  tip = "The game's buttons for friends, channels, voice and the chat menu, in a column inside the chat's left edge. Off hides them."})
opt({mod = "chat", key = "tabs", kind = "toggle", default = true, card = "Chat", label = "Tabs always shown",
  tip = "The tabs stay readable instead of fading out when the mouse leaves the chat."})
opt({mod = "chat", key = "fade", kind = "toggle", default = true, card = "Chat", label = "Fade old lines",
  tip = "Lines fade out of the window after a while, as the game does. Off: they stay until they scroll away."})

opt({mod = "chat", key = "idle", kind = "toggle", default = false, more = true, card = "Chat", label = "Fade idle chat",
  tip = "Dim chat after 15 quiet seconds. Hover, type or receive a message to bring it back."})
opt({mod = "chat", key = "whisper", kind = "choice", default = "off", more = true, card = "Chat", label = "Whisper sound",
  tip = "Play an extra sound for incoming whispers.", choices = {{"off", "Off"}, {"bell", "Bell"}, {"chime", "Chime"}}})

-- ---------------------------------------------------------------- Nameplates (1.5)
opt({mod = "nameplates", key = "enabled", kind = "toggle", default = true, card = "Nameplates", label = "Nameplates", reload = true,
  tip = "Slim plates in Beautiful UI's look over the game's nameplates. The game's own plates stay underneath: they still take your clicks."})
opt({mod = "nameplates", key = "size", kind = "choice", default = "M", card = "Nameplates", label = "Size", choices = SIZES,
  tip = "Small, medium or large plates."})
opt({mod = "nameplates", key = "healthText", kind = "choice", default = "percent", card = "Nameplates", label = "Health text",
  tip = "What a plate's health bar says. Small plates leave it out.",
  choices = {{"percent", "Percent"}, {"value", "Health"}, {"both", "Both"}, {"none", "None"}}})
opt({mod = "nameplates", key = "friendly", kind = "toggle", default = true, card = "Nameplates", label = "Friendly plates",
  tip = "Shift+V toggles friendly plates in WoW. This switch shows friends outside your group with their name and guild. Your party and raid follow Group members."})
opt({mod = "nameplates", key = "group", kind = "choice", default = "bar", card = "Nameplates", label = "Group members",
  tip = "How your party and raid show overhead. Name and bar: a slim plate in class colour, with debuffs from mobs and bosses. Name only: no bar or debuffs. WoW draws these itself in dungeons and raids, so its own thin bar and level box show there.",
  choices = {{"bar", "Name and bar"}, {"name", "Name only"}}})
opt({mod = "nameplates", key = "targetSize", kind = "choice", default = 125, card = "Nameplates", label = "Target size",
  tip = "How much bigger your target's plate is than the others.",
  choices = {{100, "100%"}, {115, "115%"}, {125, "125%"}, {140, "140%"}}})
opt({mod = "nameplates", key = "growCast", kind = "toggle", default = true, card = "Nameplates", label = "Grow while casting",
  tip = "A plate grows a little and comes forward while that unit casts, so you see which one to interrupt."})
opt({mod = "nameplates", key = "fade", kind = "toggle", default = true, card = "Nameplates", label = "Fade the others", more = true,
  tip = "While you have a target, the other plates fade a little. Your target's plate is edged in your theme's colour."})
opt({mod = "nameplates", key = "threat", kind = "choice", default = "auto", card = "Threat and casts", label = "Threat colours",
  tip = "In a fight a creature's bar shows your threat on it. Tank: green while you hold it, orange when you're losing it, yellow when it's coming back to you, blue when another tank has it, red when it's on someone else. Damage or healer: orange when you're close to pulling it, red when it's on you. The plate flashes red the moment you lose it (or, as damage, pull it).",
  choices = {{"auto", "By your spec", "Tank colours on a tank spec, otherwise damage or healer."}, {"tank", "Tank"}, {"dps", "Damage", "Damage or healer: orange when you're close to pulling it, red when it's on you."}, {"off", "Off"}}})
opt({mod = "nameplates", key = "classColours", kind = "toggle", default = true, card = "Threat and casts", label = "Class colours",
  tip = "Players' plates in their class colour. Off: friend-or-foe colours for everyone."})
opt({mod = "nameplates", key = "cast", kind = "toggle", default = true, card = "Threat and casts", label = "Cast bars",
  tip = "A thin bar under a plate while that unit casts, with the spell's name."})
opt({mod = "nameplates", key = "debuffs", kind = "toggle", default = true, card = "Threat and casts", label = "Your debuffs",
  tip = "Up to four of your own debuffs above an enemy's plate, with their timers."})
opt({mod = "nameplates", key = "purge", kind = "toggle", default = true, card = "Threat and casts", label = "Buffs you can purge",
  tip = "An enemy's buff you can dispel or steal shows beside its plate, and the plate glows. Only for classes that can remove it."})
opt({mod = "nameplates", key = "refresh", kind = "choice", default = 30, card = "Threat and casts", label = "Refresh warning",
  tip = "One of your debuffs pulses in gold when this much of its time is left, so you know to put it back up.",
  choices = {{0, "Off"}, {20, "20%"}, {30, "30%"}, {50, "50%"}}})
opt({mod = "nameplates", key = "auraPlace", kind = "choice", default = "above", card = "Threat and casts", label = "Aura place",
  tip = "Your debuffs above the name or under the plate.", choices = {{"above", "Above"}, {"below", "Below"}}})
opt({mod = "nameplates", key = "kinds", kind = "toggle", default = true, card = "Threat and casts", label = "Casters, elites and rares",
  tip = "Casters have violet names. A gold + marks elites, a silver * marks rares and *+ marks rare elites."})

-- ---------------------------------------------------------------- Game windows (1.6): each window on or off at once
opt({mod = "skins", key = "enabled", kind = "toggle", default = true, card = "Game windows", label = "Game windows", reload = true,
  tip = "Seven of the game's windows in Beautiful UI's look: a card behind each, its frame art faded. The windows work as before."})
opt({mod = "skins", key = "character", kind = "toggle", default = true, card = "Game windows", label = "Character",
  tip = "Your character window, with its reputation and skills tabs."})
opt({mod = "skins", key = "spellbook", kind = "toggle", default = true, card = "Game windows", label = "Spellbook",
  tip = "The spellbook and its tabs."})
opt({mod = "skins", key = "talents", kind = "toggle", default = true, card = "Game windows", label = "Talents",
  tip = "The talent window."})
opt({mod = "skins", key = "mail", kind = "toggle", default = true, card = "Game windows", label = "Mail",
  tip = "The mailbox, the letter you open and the send page."})
opt({mod = "skins", key = "merchant", kind = "toggle", default = true, card = "Game windows", label = "Merchant",
  tip = "A vendor's window, and its buyback page."})
opt({mod = "skins", key = "friends", kind = "toggle", default = true, card = "Game windows", label = "Friends",
  tip = "The friends list (with Who, Guild, Raid and the ignore list) and Chat Channels: a card behind them, slate buttons, tabs and scroll bars, and each friend's name in their class colour with a dot for online, away or busy. They work as before."})
opt({mod = "skins", key = "menu", kind = "toggle", default = true, card = "Game windows", label = "Game menu",
  tip = "The menu Escape opens."})

-- ---------------------------------------------------------------- Quest tracker (1.8)
opt({mod = "questtracker", key = "enabled", kind = "toggle", default = true, card = "Quest tracker", label = "Quest tracker", reload = true,
  tip = "Your quests on a card in Beautiful UI's look, at a spot of its own: by zone, or the game's own tracker."})
opt({mod = "questtracker", key = "visible", kind = "toggle", default = true, card = "Quest tracker", label = "Show quest tracker",
  tip = "Hide or restore the tracker without changing watched quests. You can also type /bui tracker."})
opt({mod = "questtracker", key = "place", kind = "choice", default = "spot", card = "Quest tracker", label = "Where",
  tip = "At its own spot under the minimap (move-frames mode moves it), or where the game puts it (from the game's next layout change, or after Reload UI).",
  choices = {{"spot", "Its own spot"}, {"game", "The game's place"}}})
opt({mod = "questtracker", key = "combat", kind = "choice", default = "fade", card = "Quest tracker", label = "In a fight",
  tip = "The tracker as usual in a fight, faint until it ends, or hidden until it ends.",
  choices = {{"show", "Show"}, {"fade", "Fade"}, {"hide", "Hide"}}})
opt({mod = "questtracker", key = "card", kind = "toggle", default = true, card = "Quest tracker", label = "Card behind it",
  tip = "A slate card behind the tracker. Off: the quests float on the screen as the game draws them."})
opt({mod = "questtracker", key = "grouped", kind = "toggle", default = true, card = "Quest tracker", label = "Group by zone", reload = true,
  tip = "Your quests under their zone, the zone you're in open and the others folded (click a zone to open or fold it). Off: the game's own tracker."})
opt({mod = "questtracker", key = "levels", kind = "toggle", default = true, card = "Quest tracker", label = "Level colours",
  tip = "Each quest's level in the game's difficulty colours: red too hard, orange hard, yellow even, green easy, grey no experience."})
opt({mod = "questtracker", key = "steps", kind = "choice", default = "dim", card = "Quest tracker", label = "Finished steps",
  tip = "Steps you've done, ticked and dimmed so the open ones lead, or hidden.", choices = {{"dim", "Dim"}, {"hide", "Hide"}}})

opt({mod = "meter", key = "enabled", kind = "toggle", default = true, card = "Combat meters", label = "Combat meters", reload = true,
  tip = "Select Current, Overall or a past fight. After combat, click a player to inspect spells or compare DPS or HPS with values you paste."})
opt({mod = "meter", key = "locked", kind = "toggle", default = true, card = "Combat meters", label = "Lock meters",
  tip = "Unlock to drag the meter by its heading outside combat. Move frames still works when locked."})
opt({mod = "meter", key = "show", kind = "choice", default = "always", card = "Combat meters", label = "Show", choices = SHOW,
  tip = "Choose when the combat meters appear."})

-- ---------------------------------------------------------------- Buff reminders (1.9)
opt({mod = "reminders", key = "enabled", kind = "toggle", default = true, card = "Buff reminders", label = "Buff reminders", reload = true,
  tip = "A short row of icons in the middle of the screen for what's missing from you. It hides in a fight."})
opt({mod = "reminders", key = "class", kind = "toggle", default = true, card = "Buff reminders", label = "Your class's buffs",
  tip = "Your own buffs that you know: an aura and a blessing, armour, intellect, fortitude, an aspect and the like."})
opt({mod = "reminders", key = "weapon", kind = "toggle", default = true, card = "Buff reminders", label = "Weapon buffs",
  tip = "For rogues and shamans: a poison or imbue on your main-hand weapon."})
opt({mod = "reminders", key = "food", kind = "toggle", default = false, card = "Buff reminders", label = "Well Fed",
  tip = "In dungeons and raids: eat for the Well Fed buff."})
opt({mod = "reminders", key = "when", kind = "choice", default = "always", card = "Buff reminders", label = "When",
  tip = "Reminders at any time out of a fight, only in a group, or only in dungeons and raids.",
  choices = {{"always", "Always"}, {"group", "In a group"}, {"instance", "Dungeons and raids"}}})
opt({mod = "reminders", key = "cursor", kind = "choice", default = "off", card = "Cursor ring", label = "Cursor ring",
  tip = "A ring in your theme's colour round the pointer, so you find it in a busy fight.",
  choices = {{"off", "Off"}, {"combat", "In combat"}, {"always", "Always"}}})
opt({mod = "reminders", key = "gcd", kind = "toggle", default = true, card = "Cursor ring", label = "Show global cooldown",
  tip = "The ring fills as your global cooldown runs, a timer where your eyes already are."})
opt({mod = "reminders", key = "size", kind = "choice", default = "M", card = "Buff reminders", label = "Size", choices = SIZES,
  tip = "Small, medium or large icons. Move-frames mode places the row."})

-- ---------------------------------------------------------------- (1.60) Buffs and debuffs
-- frames = the Move frames boxes whose card shows the setting (beside Scale and the pin)
local AURA_FRAMES = {buffs = true, debuffs = true}
opt({mod = "auras", key = "enabled", kind = "toggle", default = true, card = "Buffs and debuffs", label = "Buffs and debuffs", reload = true,
  tip = "Move each row separately in Move frames. With Always or In combat selected, WoW displays its own rows during combat."})
opt({mod = "auras", key = "size", kind = "slider", default = 32, lo = 20, hi = 48, step = 2, card = "Buffs and debuffs", label = "Icon size",
  tip = "How big each icon is, buffs and debuffs both. Each frame's Scale in move-frames mode sizes one on its own.", frames = AURA_FRAMES,
  fmt = function(v) return tostring(v) end})
opt({mod = "auras", key = "perRow", kind = "slider", default = 12, lo = 4, hi = 20, step = 1, card = "Buffs and debuffs", label = "Icons per row",
  tip = "How many icons in a row before the next row starts under it.", frames = AURA_FRAMES, fmt = function(v) return tostring(v) end})
opt({mod = "auras", key = "grow", kind = "choice", default = "left", card = "Buffs and debuffs", label = "Grow",
  tip = "Which way a row fills: leftward from the frame's right edge (beside the minimap), or rightward from its left edge.",
  choices = {{"left", "Leftward"}, {"right", "Rightward"}}, frames = AURA_FRAMES})
opt({mod = "auras", key = "timers", kind = "toggle", default = true, card = "Buffs and debuffs", label = "Time left",
  tip = "The time left under each icon: 2 h, 60 m, 45 s. Under a minute it turns bright.", frames = AURA_FRAMES})
opt({mod = "auras", key = "weapons", kind = "toggle", default = true, card = "Buffs and debuffs", label = "Weapon buffs",
  tip = "Oils, poisons, sharpening stones and imbues on your weapons, first among your buffs."})
opt({mod = "auras", key = "show", kind = "choice", default = "always", card = "Buffs and debuffs", label = "Show", choices = SHOW, more = true,
  tip = "When your buffs and debuffs show."})

-- ---------------------------------------------------------------- Bags (1.7, our own window from 1.12)
opt({mod = "bags", key = "enabled", kind = "toggle", default = true, card = "Bags", label = "Bags", reload = true,
  tip = "Right-click food or drinks outside combat. At a merchant, right-click sells the item."})
opt({mod = "bags", key = "view", kind = "choice", default = "sections", card = "Bags", label = "View",
  tip = "Your items in sections (new items, gear, consumables, trade goods, quest items, junk, other), or every slot in one big grid. The switch in the bag window's header does the same.",
  choices = {{"sections", "Sections"}, {"grid", "One grid"}}})
opt({mod = "bags", key = "columns", kind = "slider", default = 12, lo = 6, hi = 24, step = 1, card = "Bags", label = "Slots across",
  tip = "How many slots wide the bag and bank windows are. Dragging the grip at a window's bottom right sets it too."})
opt({mod = "bags", key = "bank", kind = "toggle", default = true, card = "Bags", label = "Bank",
  tip = "The bank in a window of the same kind, beside your bags. Off: the game's own bank window."})
opt({mod = "bags", key = "counts", kind = "toggle", default = true, card = "Bags", label = "Counts in tooltips",
  tip = "Item tooltips say how many each of your characters has, in their bags and bank."})
opt({mod = "bags", key = "ilvl", kind = "toggle", default = true, card = "Slots", label = "Item level",
  tip = "The item level in the corner of gear, in its quality colour."})
opt({mod = "bags", key = "upgrade", kind = "toggle", default = true, card = "Slots", label = "Upgrade arrows",
  tip = "A green arrow on gear with a higher item level than what you wear in that place, when you can wear it. Where Leon's Academy marks an item, its mark shows instead."})
opt({mod = "bags", key = "quality", kind = "toggle", default = true, card = "Slots", label = "Quality edges",
  tip = "Each slot edged in its item's quality colour, from green up."})
opt({mod = "bags", key = "junk", kind = "toggle", default = true, card = "Slots", label = "Fade junk",
  tip = "Grey items show faded and colourless, so what's left to sell stands out."})
opt({mod = "bags", key = "sets", kind = "toggle", default = true, card = "Slots", label = "Equipment sets",
  tip = "Gear saved in one of your equipment sets gets a strip along its bottom in that set's colour, and the set's name in its tooltip."})

-- ---------------------------------------------------------------- Profiles and move-frames mode
-- (1.47.0) each frame's own scale, set on its box in move-frames mode: {[frame id] = 0.5 to 2}, on top of Quick > Scale
opt({mod = "mover", key = "frames", kind = "scales", default = nil, card = false, hidden = true, label = "Frame scale",
  tip = "Each frame's own scale, on top of Quick > Scale: click a frame's box in move-frames mode."})
opt({mod = "mover", key = "grid", kind = "choice", default = 8, card = "Move frames", label = "Grid",
  tip = "Frames snap to this grid as you drag them. Off: no snapping.",
  choices = {{0, "Off"}, {8, "8"}, {16, "16"}, {32, "32"}}})
opt({mod = "profiles", key = "newChars", kind = "choice", default = "shared", card = "Profiles", label = "New characters", account = true,
  tip = "A character you haven't played since installing starts on the shared profile, or gets a profile of its own (a copy of the shared one).",
  choices = {{"shared", "Shared profile"}, {"own", "Their own"}}})

-- ---------------------------------------------------------------- reading and writing
function NS.default(mod, key)
  local d = NS.SETTING[mod .. "." .. key]
  return d and d.default
end
function NS.get(mod, key)
  local d = NS.SETTING[mod .. "." .. key]
  if d and d.account then
    local v = NS.DB()[key]
    if v == nil then return d.default end
    return v
  end
  if mod == "look" then
    local v = NS.look()[key]
    if v == nil and d then return d.default end
    return v
  end
  local v = NS.mods(mod)[key]
  if v == nil and d then return d.default end
  return v
end
-- set a setting; tells the module (BUI_SET) so it can apply it at once, unless it applies after Reload UI. Each
-- change can be undone (NS.undo, below).
function NS.set(mod, key, v)
  local d = NS.SETTING[mod .. "." .. key]
  if d then
    local old = NS.get(mod, key)
    if old ~= v then NS.undo.push({kind = "set", mod = mod, key = key, old = old, label = L[d.label], merge = (d.kind == "slider" or d.kind == "swatches" or d.kind == "shapes") and d.id or nil}) end
  end
  if d and d.account then NS.DB()[key] = v
  elseif mod == "look" then NS.look()[key] = v
  else
    if d and v == d.default then v = nil end -- defaults aren't stored, so a new default reaches everyone
    NS.mods(mod)[key] = v
  end
  if d and d.reload then NS.reloadWanted = true end
  NS.emit("BUI_SET", mod, key, NS.get(mod, key))
end
-- put a card's settings back to their defaults (one step to undo)
function NS.resetCard(mod, card)
  NS.undo.begin(string.format(L["%s reset"], L[card]))
  for _, d in ipairs(NS.SETTINGS) do
    if d.card == card and (d.mod == mod or NS.groupOf(d.mod) == NS.groupOf(mod)) and not d.account then
      if d.kind == "picture" then NS.undo.lookChanged("artPick", NS.look().artPick, L[d.label]); NS.look().artPick = {}
      else NS.set(d.mod, d.key, d.default) end
    end
  end
  NS.undo.finish()
end
-- settings of a group, in order
function NS.settingsOf(group)
  local out = {}
  for _, d in ipairs(NS.SETTINGS) do if NS.groupOf(d.mod) == group then table.insert(out, d) end end
  return out
end
function NS.countSettings()
  local n = {}
  for _, d in ipairs(NS.SETTINGS) do local g = NS.groupOf(d.mod); n[g] = (n[g] or 0) + 1 end
  return n
end

-- ---------------------------------------------------------------- layouts (presets)
-- Each layout places every frame (point, relative point, x, y in the screen's own units at scale 100%) and picks the
-- sizes. Picking one in Quick > Layout (or /bui preset) moves everything there; your own moves are saved per profile.
NS.PRESETS = {
  centred = {name = "Centred", sizes = {playerSize = "M", targetSize = "M", minimap = "M", party = "M", bars = "M", raid = "M"}, pos = {
    player = {"CENTER", "CENTER", -190, -200}, target = {"CENTER", "CENTER", 190, -200}, tot = {"CENTER", "CENTER", 370, -200},
    focus = {"CENTER", "CENTER", 190, -120}, pet = {"CENTER", "CENTER", -230, -252}, party = {"LEFT", "LEFT", 30, 80}, raid = {"TOPLEFT", "TOPLEFT", 20, -240},
    meter = {"BOTTOMRIGHT", "BOTTOMRIGHT", -24, 252}, castbar = {"CENTER", "CENTER", 0, -270}, bags = {"BOTTOMRIGHT", "BOTTOMRIGHT", -20, 110}, bosses = {"RIGHT", "RIGHT", -300, 120}, quests = {"TOPRIGHT", "TOPRIGHT", -24, -270}, reminders = {"CENTER", "CENTER", 0, 140}, buffs = {"TOPRIGHT", "TOPRIGHT", -222, -18}, debuffs = {"TOPRIGHT", "TOPRIGHT", -222, -168}, raidtools = {"TOP", "TOP", 0, -70}, tooltip = {"BOTTOMRIGHT", "BOTTOMRIGHT", -20, 220}, minimap = {"TOPRIGHT", "TOPRIGHT", -18, -18}, infobar = {"TOP", "TOP", 0, -2}}},
  classic = {name = "Classic", sizes = {playerSize = "M", targetSize = "M", minimap = "M", party = "M", bars = "M", raid = "M"}, pos = {
    player = {"TOPLEFT", "TOPLEFT", 24, -24}, target = {"TOPLEFT", "TOPLEFT", 268, -24}, tot = {"TOPLEFT", "TOPLEFT", 512, -34},
    focus = {"TOPLEFT", "TOPLEFT", 268, -104}, pet = {"TOPLEFT", "TOPLEFT", 24, -80}, party = {"TOPLEFT", "TOPLEFT", 24, -140}, raid = {"TOPLEFT", "TOPLEFT", 24, -140},
    meter = {"BOTTOMRIGHT", "BOTTOMRIGHT", -24, 252}, castbar = {"BOTTOM", "BOTTOM", 0, 190}, bags = {"BOTTOMRIGHT", "BOTTOMRIGHT", -20, 110}, bosses = {"RIGHT", "RIGHT", -300, 120}, quests = {"TOPRIGHT", "TOPRIGHT", -24, -270}, reminders = {"CENTER", "CENTER", 0, 140}, buffs = {"TOPRIGHT", "TOPRIGHT", -222, -18}, debuffs = {"TOPRIGHT", "TOPRIGHT", -222, -168}, raidtools = {"TOP", "TOP", 0, -70}, tooltip = {"BOTTOMRIGHT", "BOTTOMRIGHT", -20, 220}, minimap = {"TOPRIGHT", "TOPRIGHT", -18, -18}, infobar = {"TOP", "TOP", 0, -2}}},
  compact = {name = "Compact", sizes = {playerSize = "S", targetSize = "S", minimap = "S", party = "S", bars = "S", raid = "S"}, pos = {
    player = {"CENTER", "CENTER", -150, -170}, target = {"CENTER", "CENTER", 150, -170}, tot = {"CENTER", "CENTER", 296, -170},
    focus = {"CENTER", "CENTER", 150, -116}, pet = {"CENTER", "CENTER", -200, -210}, party = {"LEFT", "LEFT", 24, 40}, raid = {"TOPLEFT", "TOPLEFT", 20, -300},
    meter = {"BOTTOMRIGHT", "BOTTOMRIGHT", -24, 252}, castbar = {"CENTER", "CENTER", 0, -222}, bags = {"BOTTOMRIGHT", "BOTTOMRIGHT", -16, 96}, bosses = {"RIGHT", "RIGHT", -280, 80}, quests = {"TOPRIGHT", "TOPRIGHT", -20, -230}, reminders = {"CENTER", "CENTER", 0, 110}, buffs = {"TOPRIGHT", "TOPRIGHT", -178, -14}, debuffs = {"TOPRIGHT", "TOPRIGHT", -178, -164}, raidtools = {"TOP", "TOP", 0, -60}, tooltip = {"BOTTOMRIGHT", "BOTTOMRIGHT", -20, 220}, minimap = {"TOPRIGHT", "TOPRIGHT", -14, -14}, infobar = {"TOP", "TOP", 0, -2}}},
}
-- frames that modules place by rule rather than by a fixed spot (the action bars stack by their size and count)
NS.posFor = {}
function NS.presetPos(id)
  local key = NS.get("quick", "preset")
  local p = NS.PRESETS[key] or NS.PRESETS.centred
  if NS.posFor[id] then
    local v = NS.posFor[id](key, p.pos[id])
    if v then return v end
  end
  return p.pos[id]
end
-- one step to undo: the layout, the sizes and every frame's place come back together
function NS.applyPreset(key)
  local p = NS.PRESETS[key]
  if not p then return false end
  NS.undo.begin(L["Layout"])
  NS.set("quick", "preset", key)
  NS.undo.push({kind = "allpos", old = NS.LK.copy(NS.profile().pos)})
  NS.profile().pos = {}
  NS.set("unitframes", "playerSize", p.sizes.playerSize)
  NS.set("unitframes", "targetSize", p.sizes.targetSize)
  NS.set("minimap", "size", p.sizes.minimap)
  NS.set("party", "size", p.sizes.party)
  if p.sizes.bars then NS.set("actionbars", "size", p.sizes.bars) end
  if p.sizes.raid then NS.set("raid", "size", p.sizes.raid) end
  NS.undo.finish()
  if NS.mover then NS.mover.placeAll() end
  NS.emit("BUI_PRESET", key)
  return true
end
NS.on("BUI_SET", function(mod, key)
  if mod == "quick" and key == "scale" then NS.applyScale() end
end)

-- ---------------------------------------------------------------- undo
-- Undo (in the settings window's header, move-frames mode's bar, or /bui undo) steps back through this session's
-- changes, newest first: settings, a card's Reset, a layout, frame moves and Reset this profile. A step is a list of
-- changes (ops) put back together, newest first:
--   {kind = "set", mod, key, old}: a setting (NS.set again, so the module applies it)
--   {kind = "look", key, old}: the theme or the picture, written by the theme and picture menus
--   {kind = "pos", id, old} / {kind = "allpos", old}: one frame's place / every frame's places in the profile
--   {kind = "profile", mods, pos}: the whole profile, before Reset this profile
-- Steps belong to the profile they were made in: switching, making or deleting a profile clears them. Nothing is
-- saved: the steps end with the session (Reload UI).
local U = {stack = {}, batch = false, applying = false, msg = false}
NS.undo = U
U.MAX = 30
local function now() return (GetTime and GetTime()) or 0 end
-- add one change: to the open batch, or as a step of its own. Slider drags and arrow-key nudges of the same thing in a
-- row (a few seconds apart at most) join the step before, so one undo takes back the whole drag or every nudge.
function U.push(op)
  if U.applying then return end
  U.msg = false
  if U.batch then table.insert(U.batch.ops, op); return end
  local top = U.stack[#U.stack]
  if op.merge and top and top.merge == op.merge and #top.ops == 1 and now() - (top.t or 0) < 3 then top.t = now(); return end
  table.insert(U.stack, {label = op.label, ops = {op}, merge = op.merge, profile = NS.profileName(), t = now()})
  while #U.stack > U.MAX do table.remove(U.stack, 1) end
  NS.emit("BUI_UNDO")
end
-- several changes as one step (batches can nest: the outermost names the step)
function U.begin(label)
  if U.applying then return end
  if U.batch then U.batch.depth = U.batch.depth + 1; return end
  U.batch = {label = label, ops = {}, depth = 1}
end
function U.finish()
  local b = U.batch
  if not b or U.applying then return end
  b.depth = b.depth - 1
  if b.depth > 0 then return end
  U.batch = false
  if #b.ops == 0 then return end
  table.insert(U.stack, {label = b.label, ops = b.ops, profile = NS.profileName(), t = now()})
  while #U.stack > U.MAX do table.remove(U.stack, 1) end
  NS.emit("BUI_UNDO")
end
-- the theme and picture menus write the look themselves: they report what was there before
function U.lookChanged(key, old, label)
  U.push({kind = "look", key = key, old = type(old) == "table" and NS.LK.copy(old) or old, label = label})
end
function U.clear()
  U.stack, U.batch, U.msg = {}, false, false
  NS.emit("BUI_UNDO")
end
function U.top() return U.stack[#U.stack] end
function U.can() return #U.stack > 0 end
local function apply(op)
  if op.kind == "set" then NS.set(op.mod, op.key, op.old)
  elseif op.kind == "look" then
    NS.look()[op.key] = op.old
    local d = NS.SETTING["look." .. op.key]
    if d and d.reload then NS.reloadWanted = true end
    NS.emit("BUI_SET", "look", op.key, op.old)
  elseif op.kind == "pos" then
    NS.profile().pos[op.id] = op.old
    if NS.mover then NS.mover.place(op.id); if NS.mover.on then NS.mover.syncBoxes() end end
  elseif op.kind == "allpos" then
    NS.profile().pos = op.old
    if NS.mover then NS.mover.placeAll() end
  elseif op.kind == "profile" then
    local p = NS.profile()
    p.mods, p.pos = op.mods, op.pos
    NS.reloadWanted = true
    if NS.mover then NS.mover.placeAll() end
    NS.applyScale()
    NS.emit("BUI_PROFILE", NS.profileName())
  end
end
-- take back the newest step; returns its name, or nil when there's nothing to undo
function U.undo()
  local step = table.remove(U.stack)
  if not step then return nil end
  if step.profile ~= NS.profileName() then U.clear(); return nil end
  U.applying = true
  for i = #step.ops, 1, -1 do
    local ok, err = pcall(apply, step.ops[i])
    if not ok then NS.lastError = tostring(err) end
  end
  U.applying = false
  U.msg = step.label
  NS.emit("BUI_UNDO")
  return step.label
end
