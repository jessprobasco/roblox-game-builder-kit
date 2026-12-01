# Lessons learned

Things learned the hard way while building games here. Read this before debugging tooling problems. `/session-wrap-up` adds to it at the end of each working session (newest first within each section).

## Studio MCP & testing
- **Use the Studio MCP, not screen control.** Driving Studio through screenshots and clicks was slow and fragile: command-bar autocomplete mangled typed code, the Claude window stole focus mid-typing, and one stuck action cost 8 minutes while a wave destroyed every HQ. MCP tool calls (`execute_luau`, `start_stop_play`, `get_console_output`, `user_mouse_input`) did the same work quickly and reliably.
- **MCP servers load only at session start.** After `claude mcp add`, start a new session. If you're stuck in a session without the tools, `tools/studio_mcp.py` talks to StudioMCP over stdio directly (list studios, run Luau, start/stop play, read Output).
- **Check the visible parts, not just the hidden pivot.** A unit test passed while barrels were stuck in place, because it measured the invisible `Aim` part. When testing movement or rotation, sample the visible parts (`Barrel`, `Muzzle` attachment position).
- **Close StudioMCP gracefully.** Killing the proxy process left Studio holding the old connection, so every other run saw no Studio windows. `tools/studio_mcp.py` closes stdin and waits, and retries `list_roblox_studios` while the proxy attaches.
- **`execute_luau` blocks Studio until it yields.** One long call timed out. Use short calls and poll state instead of waiting inside Luau.
- **Known Output noise:** `rbxassetid://203785492 … Asset type does not match requested type` comes from Studio itself, not our code. Ignore it.
- **Automated Shift+click** through screen control didn't register the modifier. Through the MCP (`user_keyboard_input` + `user_mouse_input`) it worked. Don't trust screen-control results for modifier keys.

## Rojo & tooling
- **Rojo needs two clicks in Studio:** Plugins → Rojo → **Connect**, then **Accept**. Forgetting Accept looks exactly like a broken sync.
- **Only one `rojo serve` per port (34872).** Stop the old session's server (or close that session) before starting a new one.
- **Rokit can't prompt without a terminal:** run `rokit trust <owner/tool>` first, then `rokit add`.
- **`selene generate-roblox-std`** writes `roblox.yml` (gitignored). Rerun it on a new machine before linting.
- **Verify Rojo builds before trusting them:** `rojo build` and `tools/build_place.py` produced identical scripts and properties for MiniArmyTD; Rojo stores Source as `string`, our builder as `ProtectedString` (both fine).

## Luau bugs worth remembering
- **Watch argument positions in helper functions.** `Builder.Part(model, anchor, name, size, offset, color, material, shape, static)`: passing a rotation as a 9th argument silently made parts **anchored and unrotated**. selene's `mismatched_arg_count` caught the tank case; the rest were the same mistake. Fold rotations into the offset CFrame: `CF(x, y, z) * zcyl()`.
- **Cylinders point along local X.** `CFrame.Angles(0, rad(90), 0)` turns +X to −Z (forward), so muzzle offsets on rotated cylinders are `+X`, not `−X`.
- **UIListLayout defaults to sorting by Name** when every LayoutOrder is 0. Set `SortOrder = LayoutOrder` and give each item a LayoutOrder.

## Process
- **Keep `src/` as the single source of truth.** Edits made only inside Studio get lost. Sub-sessions working in another folder must hand back a list of changed files; diff before syncing.
- **Auto mode blocks self-granted permissions.** Writing `.claude/settings.json` allow-rules needs the user's explicit OK first.
- **Cheaper model routing:** Sonnet is enough to drive day-to-day work (`/work-on`, features from a clear spec, playtests). Switch the session to Opus for one turn for big design work or a bug Sonnet gets stuck on.
