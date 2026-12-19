---
name: test-addon
description: Model-invoked. Run and extend Leon's Beautiful UI's offline tests after any change under addon/, leonkit/ or tests/.
---

# Test the addon

1. `pip install lupa` (once), then `python tests/test_addon.py`. It must end with `all passed`.
2. A failure names the step. Fix the addon, not the test, unless the test is wrong about the game.
3. New behaviour gets a check in `tests/test_addon.py`. New game API calls get a mock in `tests/mock_wow.lua` (the
   units, the game's frames and minimap, gear, gold, the addon list, the launcher library); frames live in
   `tests/mock_frames.lua` (shared with Leon's Academy and Leon's Loot Goblin).
4. The mock's events fire at once (`__fire`); a unit event reaches only frames registered for that unit. Timers wait
   until `__runTimers()`. `__combat = true` puts the player in combat; `NS.LK.flush()` runs what waited for it.
   `__secret(n)` makes a hidden value: issecretvalue says so, and maths on it errors, like the game.
5. Unknown methods return nil; **unknown fields are functions**, so set every field the code tests when it makes a
   frame (`f.casting = false`), or a check passes for the wrong reason.
6. The suite also checks: every file is in the TOC, LeonKit's copy matches `leonkit/`, every settings group fits its
   budget, every word shown is in `Locale.lua`, no other addon names in what the player reads, corner pictures are
   r4, r8 or r12, and the self-check passes in the mock world.
7. In game, the player runs `/bui selftest` then Reload UI; `python tools/read_selfcheck.py` on their PC prints it. A
   new module gets a check in `addon/BeautifulUI/SelfCheck.lua`, guarded with `need()`.
8. The tests can't see layout. For anything visual, ask for an in-game screenshot in rounded and square edges.
