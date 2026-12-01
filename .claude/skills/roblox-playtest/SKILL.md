---
name: roblox-playtest
description: Build a game from games/<Name> and playtest it in Roblox Studio through the Roblox Studio MCP. Checks the Output log for errors and runs scripted checks on server/client state. Use after changing a game's code, when the user asks to test/run/try a game, or to verify a bug fix.
---

# Playtest a Roblox game through the Studio MCP

> **Token routing:** the director should not run this itself. Send the build/lint step to the `build-runner` agent (Haiku), and steps 1 and 3–4 to the `roblox-playtester` agent (Sonnet) with a precise list of what to check. The director only reads their reports. Run the steps directly only when the agents aren't available.

Argument: the game folder name (e.g. `MiniArmyTD`). If none is given and only one game exists under `games/`, use that one.

## 1. Check tools and Studio
- Confirm `mcp__Roblox_Studio__*` tools are available. If they aren't, tell the user: start a new Claude Code session with Studio open, and make sure "Enable Studio as MCP server" is on (Studio → Assistant → … → Manage MCP Servers). Stop there.
- Call `list_roblox_studios`. Pick the Studio window whose place is this game (the place name or file path matches). If none matches, go to step 2. Never act on an unrelated place.

## 2. Get the latest code into Studio
Pick the first option that applies:
- **Rojo is serving** (`rojo serve` is running and the user has connected the plugin): changes already synced. Confirm with `script_grep` for a string you just added.
- **Place already open, small change:** apply the same edit with `multi_edit` to the matching script. The file in `src/` must also have the edit.
- **Otherwise:** run `python3 tools/build_place.py games/<Name>`, then ask the user to open `games/<Name>/build/<Name>.rbxlx` in Studio (File → Open from File). Use screen control for the Open dialog only if the user agrees.

## 3. Run it
1. `get_studio_state`. If a playtest is already running, stop it first with `start_stop_play(false)`.
2. `start_stop_play(true)`, then poll `get_studio_state` until it's running.
3. `get_console_output`. Any red error or `Session update error` is a failure. Note the script and line number.
4. Use `execute_luau` with `datamodel_type = "Server"` to check state or speed up testing:
   - give test money, e.g. `for _, p in game.Players:GetPlayers() do p.Match.Money.Value = 5000 end`
   - start the game the way a player would (fire the same server code paths, e.g. `PlayGame`)
   - read values and `print("[TEST] ...")` them, then read them back with `get_console_output`.
5. Use `execute_luau` with `datamodel_type = "Client"` and `screen_capture` to check UI and visuals.
6. `start_stop_play(false)` when done.

Keep `execute_luau` snippets short. They block Studio until they yield, so use `task.wait()` inside loops.

## 4. Report
List what you checked, pass or fail with evidence (Output lines, `[TEST]` values, screenshots), the bugs you fixed (file + what changed), and anything still unverified. Update the "Status" section of `games/<Name>/CLAUDE.md`.

## Don't
- Don't `save_place` unless the user asked (src/ is the source of truth).
- Don't call `insert_asset`, `generate_*`, `open_cloud_invoke` or `submit_feedback` without the user's OK.
