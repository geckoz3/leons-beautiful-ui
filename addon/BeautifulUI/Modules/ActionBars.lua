-- Leon's Beautiful UI: action bars (coming in 1.2). Action bars with paging, fading and keybind text; one Show choice per module; the setup wizard.
-- In the addon list from 1.0.0 so the release that fills it needs only Reload UI (new files need a full restart).
local _, NS = ...
NS = NS or {}
NS.module("actionbars", {name = "Action bars", order = 5, since = "1.2"})
