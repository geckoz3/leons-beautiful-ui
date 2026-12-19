# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

Not a web page: a World of Warcraft addon for WoW: Forever (client 1.60.x, `## Interface: 16001`), written in Lua and
drawn with the game's frame API. `web` is the closest value Impeccable accepts. Apply its principles to the game's
frames. There is no browser to screenshot, so check layout with in-game screenshots from the player.

## Users

Everyone who plays WoW: Forever and wants a cleaner screen, with no one role put first: levelling players, dungeon
and raid healers, tanks and damage dealers alike. That means Matthew, the author, who plays it every day, and the
players who install it from CurseForge. They use it in play, often mid-fight, and set it up once in the settings
window (`/bui`) and move-frames mode.

## Product Purpose

A full UI suite that replaces the game's own frames (unit, party and raid frames, action bars, minimap, chat,
tooltips, nameplates, bags, quest tracker, game windows) with one calm, consistent look. Success means it looks right
straight after install, a player can place every frame by dragging it, and nothing in the game stops working.

## Positioning

It is Matthew's own picture of how the game's screen should look and work, rather than a general toolkit. It shares
its look and way of working with his other addons, Leon's Academy and Leon's Loot Goblin, through LeonKit, so the
three read as one family. It has fewer modules and settings than the big suites (about 135 settings when finished,
with a budget per group that the tests enforce), with good defaults so it looks right before anyone touches a setting.

## Operating Context

- Played on a Windows PC. Installed into `F:\World of Warcraft\_forever_\Interface\AddOns\BeautifulUI`.
- Can run beside another full UI addon while a player builds their UI: each module stays off while that addon's
  matching part is loaded.
- Tested offline (`tests/test_addon.py`) and in game (`/bui selftest`, Reload UI, `tools/read_selfcheck.py`).
- Released on CurseForge (`docs/curseforge-description.md`).

## Capabilities and Constraints

- Forever only, one code path. Code name BeautifulUI and slash command `/bui`; neither is ever renamed.
- In combat the game blocks changes to secure frames and hides some values, so anything shown in a fight must work
  within those limits (see `AGENTS.md`, Rules that bite).
- Every word the addon shows goes through `Locale.lua`. English for now, ready for translations.
- Quality-of-life tools (threat meter, flight timer and the like) belong in Leon's Academy, not here. The damage meter
  and cooldown viewer are kept for a later release.
- The suite it runs beside is a feature reference only: none of its code, art or wording is copied, and the addon's
  own text never names it.
- Words: `GLOSSARY.md`.

## Brand Commitments

- Name: Leon's Beautiful UI. Family: Leon's Academy and Leon's Loot Goblin.
- The Soft Slate look, shared through LeonKit. Its visual detail is the code's (`leonkit/Skin.lua`,
  `leonkit/Widgets.lua`), not this file's.
- Voice: plain, short, friendly English that tells the player what something does and what they will see.

## Evidence on Hand

- The redesign proposal and round-2 boards (Design canvas, "Beautiful UI redesign proposal").
- The plan with Matthew's answers (Claude Doc "Leon's Beautiful UI: rebuild plan").
- `CHANGELOG.md` for what has shipped. There are no user testimonials, download figures or reviews: don't invent any.

## Product Principles

1. Matthew's picture of the screen decides. When a reference addon does it differently, his way wins.
2. Right after install: defaults that look finished, with setup questions that pick a layout.
3. Fewer, better settings. Each group has a budget, and a new setting has to earn its place.
4. Never break the game. Our frames hold the game's own buttons and behaviour, and everything works in a fight.
5. One family with Leon's Academy and Leon's Loot Goblin, through LeonKit.

## Accessibility & Inclusion

No specific needs set yet (Matthew, 19 December 2026). Text keeps a dark outline so it reads on any bar colour.
