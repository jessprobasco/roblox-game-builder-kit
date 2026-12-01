# AI tooling for iterating on Mini Army TD

> **Read this first.** These are the original research notes from the day the kit was built. They describe one Mac on one day, so the "current state" tables are a snapshot, not instructions. For setup, follow the README. Keep this file as background on why the kit uses the Studio MCP, Rojo and the lint tools.

*Research date: 2026-11-29. Studio version on this Mac: 0.748.0.7481526. StudioMCP: 1.0.0 (1bee6fb).*

## TL;DR

**Yes, there's a better way than screen control, and it's already installed.** Roblox Studio ships its own MCP server (`StudioMCP`). It can run Luau in Studio, start and stop playtests, read the Output log, take screenshots, send keyboard and mouse input to the game, edit scripts and save the place, all as tool calls. **Update 2026-11-29: it's now registered for Claude Code** (user scope, name `Roblox_Studio`). `claude mcp list` shows `✔ Connected`.

Recommended setup, most important first:

1. ✅ **Official Studio MCP registered for Claude Code.** This replaces almost all of the screenshot/click work. §3a covers what to do with it.
2. **Add Rojo** so `src/*.lua` on disk syncs live into the open place. No more rebuilding the `.rbxlx` and reopening it after every edit. The files on disk stay the source of truth, which is good for git.
3. **Add static checks** (`luau-lsp analyze`, `selene`, `StyLua`) so Claude catches type and lint errors before touching Studio.
4. **Skip Open Cloud for now.** It only helps once the game is published, and its headless Luau runs have no physics and don't run your scripts.
5. **Keep screen control only as a fallback** for things no API covers: the first "Save As" dialog, clicking Rojo's **Connect** button, Studio settings toggles.

---

## 1. Current state on this Mac (checked read-only)

| What | Finding |
|---|---|
| `StudioMCP --help` | `MCP proxy for Roblox Studio`. Options: `-v/--verbose`, `-s/--stdio` ("No-opt for now"). No arguments needed. |
| Claude desktop config | `~/Library/Application Support/Claude/claude_desktop_config.json` → `"Roblox_Studio": {"transport":"stdio","command":"/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"}` |
| `~/.claude.json` | At first check: no `mcpServers` entries, which is why Claude Code didn't see it. **Since fixed** by another session with `claude mcp add -s user --transport stdio Roblox_Studio -- "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"`. `claude mcp list` now reports `Roblox_Studio … ✔ Connected`. |
| `~/.claude/settings.json` | 4 hooks (PostToolUse, PostToolUseFailure, Stop, UserPromptSubmit). They run `StudioMCP roblox-data-access claude_code tool/stop/prompt` and two of them match `mcp__Roblox_Studio__.*`. They look like they were written by Studio's Quick connect for Claude Code. They exit 0 and discard stdin, so they're harmless. Their purpose (probably usage signalling back to Studio) isn't documented, so this is my inference. **Name the server `Roblox_Studio` so these matchers line up.** |
| Live tool list | I ran the binary over stdio and sent `initialize` and `tools/list` (read-only). It returned **40 tools** (listed below). Running it logged `WS host connection error: Connection refused`, which most likely means the "Enable Studio as MCP server" toggle is off in the running Studio. Check it (step A2 below). |
| Studio processes | **Five** Studio windows are open: `MiniArmyTD.rbxlx`, `MiniArmyTD_v2.rbxlx`, `MiniArmyTD_v3.rbxlx`, a copy in a temp folder, and a launcher. Close the extras. With one place open, `list_roblox_studios` has only one target and there's no ambiguity. |
| Rojo / Rokit / Lune / selene / StyLua / luau-lsp / Wally | None installed. |

### Tools the built-in Studio MCP exposes (from the live `tools/list`)

| Area | Tools |
|---|---|
| **Run code** | `execute_luau`, with `datamodel_type` = `Edit`, `Server` or `Client`. During a playtest you can inspect the live server or client. |
| **Playtest** | `get_studio_state`, `start_stop_play`, `get_console_output` (the Output log), `screen_capture`, `video_capture`, `character_navigation`, `user_keyboard_input`, `user_mouse_input` |
| **Scripts** | `script_read`, `multi_edit` (atomic find/replace edits, can create scripts), `script_search`, `script_grep` |
| **Explorer** | `search_game_tree`, `inspect_instance` |
| **Place** | `save_place` (like Ctrl+S, never publishes; a `.rbxlx` opened from disk is written back to that file), `list_roblox_studios` |
| **Assets / AI generation** | `search_asset`, `insert_asset`, `upload_image`, `store_image`, `generate_procedural_model`, `generate_mesh`, `generate_material`, `generate_texture`, `segment_mesh`, `generate_scene`, `generate_animation`, `generate_avatar`, `auto_setup_avatar`, `wait_job_finished` |
| **Studio UI** | `list_plugin_actions`, `open_plugin` (built-in plugins only) |
| **Cloud / docs** | `open_cloud_invoke` (Open Cloud without an API key; needs a published game), `http_get` |
| **Skills / other** | `list_roblox_skills`, `get_roblox_skill`, `create_skill`, `edit_skill`, `subagent` (explore / playtest), `submit_feedback` (sends feedback to Roblox) |

Every call takes a `studio_id` from `list_roblox_studios`. Sources: the live `tools/list` output; [Roblox docs: Connect to the Studio MCP server](https://create.roblox.com/docs/studio/mcp).

---

## 2. Comparison

| Option | What it enables | Setup effort | Limitations |
|---|---|---|---|
| **Screen control** (current) | Anything a human can click | None | Slow, fragile: focus stealing, file dialogs, command-bar autocomplete. Every check needs a screenshot. Errors are read from pixels. |
| **Official Studio MCP** (built in) | Run Luau in Edit/Server/Client, start/stop playtest, read Output, screenshots/video, simulated input, edit scripts, explorer, save place | **Low**: one toggle in Studio + one `claude mcp add` (or Quick connect) | Studio must be open with the place loaded. `execute_luau` blocks Studio's main thread until it yields. The first save of a never-saved place needs a dialog. Script edits made through MCP live only in Studio until saved, and Rojo can overwrite them (see §4). [docs](https://create.roblox.com/docs/studio/mcp) |
| **Rojo** (file → Studio live sync) | Edit `src/*.lua` on disk → changes appear in the open place; `rojo build` replaces `build_place.py` | **Medium**: install Rokit + Rojo, install the Studio plugin, add `default.project.json`, click Connect once per Studio session | Community tool. Some properties can't live-sync (Terrain, CSG, MeshId…). Two-way sync is experimental. Changes go to the Edit DataModel, so restart the playtest to pick them up. [docs](https://rojo.space/docs/v7/sync-details/), [Roblox guide](https://create.roblox.com/docs/projects/rojo) |
| **luau-lsp analyze / selene / StyLua** | Type checks, lint, formatting from the CLI, before Studio | Low (via Rokit) | Static only. Catches typos, nil misuse and wrong API names, not gameplay bugs. [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp), [selene](https://github.com/Kampfkarren/selene), [StyLua](https://github.com/JohnnyMorganz/StyLua) |
| **Jest-Lua** (+ Wally) | Unit tests for pure modules (Config math, damage, economy) | Medium | Runs **only inside Roblox** (via `execute_luau` or Open Cloud). Not under Lune yet. [jest-lua](https://github.com/jsdotlua/jest-lua) |
| **TestEZ** | Older BDD test framework | n/a | **Archived** Sep 2024. [repo](https://github.com/Roblox/testez) |
| **Lune** | Standalone Luau runtime; can read/write place/model files | Low | Doesn't run Roblox games. "Running full Roblox games outside of Roblox" is a stated non-goal. [repo](https://github.com/lune-org/lune) |
| **run-in-roblox** | Launches Studio with a place + script, pipes Output to stdout | Low | Old (27 commits); macOS support not stated. Superseded by Studio MCP for this use. [repo](https://github.com/rojo-rbx/run-in-roblox) |
| **Open Cloud Luau Execution** | Run a Luau script headlessly against a **published** place; read results/logs | Medium-high: publish the game, create an API key | No physics. Server/local scripts in the place **don't run**. DataModel changes aren't persisted. 5 min / 4 MB per script, 5 task creates/min. [docs](https://create.roblox.com/docs/cloud/reference/features/luau-execution.md) |
| **Open Cloud place publishing** | Upload `.rbxl/.rbxlx` as a Saved or Published version | Medium | Needs a published experience + key with `universe-places:write`. **Publishing goes live to players.** [docs](https://create.roblox.com/docs/cloud/reference/features/places.md) |
| **Community MCP: Chrrxs/robloxstudio-mcp** | Runtime server/client eval, solo + multiplayer playtests, profilers, breakpoints-as-logs, screenshots | Low (npx) | Needs "Allow HTTP Requests" in the place. Unpinned `npx …@latest`. Auto-installs a plugin. Unauthenticated localhost bridge. [README](https://raw.githubusercontent.com/Chrrxs/robloxstudio-mcp/main/README.md) |
| **Community MCP: boshyxd/robloxstudio-mcp** | 43 tools, read/edit scripts, output log | n/a | **Archived** Jun 2026 (owner lost npm access; points to the Chrrxs fork). [repo](https://github.com/boshyxd/robloxstudio-mcp) |
| **Community MCP: drgost1/robloxstudio-mcp** | 51 tools incl. `execute_luau`, playtest start/stop | Low | 7 stars, small. Uses the same unscoped npm name as boshyxd. HTTP bridge on :58741 with no auth described. [repo](https://github.com/drgost1/robloxstudio-mcp) |
| **Roblox/studio-rust-mcp-server** | The original official open-source MCP | n/a | **Archived** Apr 2026; replaced by the built-in server. [repo](https://github.com/Roblox/studio-rust-mcp-server) |

### Community MCP servers: verdict

Not needed. The built-in server covers run code, playtest, Output, screenshots, input and script editing. It's maintained by Roblox and needs no npm package or HTTP setting. Community servers add real safety costs:

- They require **Allow HTTP Requests** in the place, which also changes what your game can do.
- They install unpinned `npx …@latest` packages. The boshyxd npm account is now out of its owner's control, so whoever controls that unscoped package name decides what runs.
- They run a localhost bridge that any local process can talk to.

The only thing worth revisiting is Chrrxs's **multiplayer playtest** and profiler tools, if you later need to test 2+ players. If you do, pin a version (`@chrrxs/robloxstudio-mcp@<version>`) and prefer its read-only "inspector" edition.

---

## 3. Recommendation

**Use the official Studio MCP + Rojo + CLI static checks.** Keep screen control as a rare fallback.

The loop Claude Code would run for each change:

1. Edit `src/*.lua` on disk (normal Edit tool, in git).
2. `selene src` and `luau-lsp analyze …`, then fix anything reported.
3. Rojo pushes the change into the open place automatically.
4. `start_stop_play(true)` → `get_studio_state`.
5. `execute_luau(datamodel_type="Server")` to inspect state (money, wave, units) or trigger things (e.g. fire `StartWave` logic).
6. `get_console_output` for errors and warnings. `screen_capture` for a visual check.
7. `start_stop_play(false)`.
8. `save_place` only when you want the `.rbxlx` updated. With Rojo, disk is the source of truth, so this is rarely needed.

### 3a. Using the Studio MCP with Rojo: who owns what

| Job | Use | Why |
|---|---|---|
| Change script source | **Edit files on disk** (Rojo syncs them) | Stays in git. Static checks run on it. Rojo won't clobber it. |
| Change script source **without** Rojo running | `multi_edit` (+ `save_place`) | Fine as a stopgap, but you then must copy the change back to `src/` or it's lost on the next `build_place.py`/`rojo build`. |
| Read what's actually in the place | `script_read`, `script_grep`, `search_game_tree`, `inspect_instance` | Confirms Rojo synced (e.g. grep for a string you just added). |
| Build or tweak scenery and parts in Edit mode | `execute_luau(Edit)` | Anything not described in `default.project.json` is ignored by Rojo, so it survives syncs. To keep it, add it to the project file or `save_place`. |
| Run the game | `start_stop_play(true/false)`, `get_studio_state` | Restart the playtest after a sync. Rojo edits the Edit DataModel, not the running one. |
| Observe server state | `execute_luau(Server)` | E.g. read a player's money, current wave, unit count, HQ health; call server functions to skip intermission or spawn a wave. |
| Observe the client / UI | `execute_luau(Client)`, `screen_capture` | E.g. check that `PlayerGui` frames exist and are visible. Screenshots for layout. |
| Drive the UI like a player | `user_mouse_input`, `user_keyboard_input`, `character_navigation` | Replaces clicking the real screen. Input goes into the game, not the macOS desktop. |
| Read errors | `get_console_output` | Real Output text instead of reading pixels. Look for `ServerScriptService.GameServer:<line>` stack traces. |
| Motion / timing bugs | `video_capture` (sparingly) | Screenshots are cheaper. |

A typical Claude Code turn: edit `src/GameServer.server.lua` → `selene src` → `script_grep` to confirm the sync landed → `start_stop_play(true)` → `execute_luau(Server)` to fast-forward to wave 3 → `get_console_output` + `screen_capture` → `start_stop_play(false)`.

### 3b. Remaining gaps (even with MCP + Rojo)

- **Rojo Connect is a manual click** each time Studio opens the place. `open_plugin` only toggles built-in plugins, so screen control (or you) is still needed for this one click.
- **Studio must be running with the place open.** There's no headless local mode. Opening or switching places still needs screen control or you.
- **Multiplayer:** the built-in tools start a solo playtest only. Testing 2+ players (e.g. separate arenas per player, `Config.ArenaSpacing`) needs Studio's Test → Clients and Servers by hand, or the Chrrxs community MCP's `multiplayer_playtest`.
- **`execute_luau` freezes Studio until the code yields.** Long loops need `task.wait()`, or the MCP connection can drop.
- **Output is a log dump.** `get_console_output` returns the whole log, so tagged prints (e.g. `print("[TEST] …")`) make results easy to find.
- **Saving:** a place that was never saved returns `NeedsUserAction` from `save_place`. Saving during a playtest returns `Busy`. With Rojo, saving is rarely needed anyway.
- **No automated test runner yet.** Jest-Lua would run inside Studio via `execute_luau(Edit/Server)`. That's a later step, not set up.
- **Feedback telemetry:** `submit_feedback` sends text to Roblox. It's harmless, but you may prefer Claude not to call it unprompted.
- **Asset and AI generation tools** (`generate_mesh`, `insert_asset`, …) create real assets on your account. Ask before using them.

This project fits Rojo well: `GameServer` builds the map at runtime with `ModelBuilder`, so the place itself is just 4 scripts + a SpawnLocation + 2 properties. All of that maps cleanly to a project file.

---

## 4. Setup steps

Legend: 👤 = **you must do this yourself** (Studio UI, installers, account settings). 🤖 = Claude Code can run it once you approve.

### A. Official Studio MCP for Claude Code (do this first)

**A1. 👤 Close the extra Studio windows.** Keep only `MiniArmyTD.rbxlx` open.

**A2. 👤 Enable the server in Studio:** open **Assistant** → **…** → **Manage MCP Servers**, then turn on **Enable Studio as MCP server**. ([docs](https://create.roblox.com/docs/studio/mcp))

**A3. ✅ Done (2026-11-29).** Registered at user scope as `Roblox_Studio`. Kept here for reference. "Connected" only means the proxy started. If `list_roblox_studios` comes back empty, A2 is still off. The original options were:

- 👤 **Option 1, Quick connect:** in **Assistant Settings → MCP Servers → Quick connect**, turn on **Claude Code**. If Claude Code isn't listed, restart Studio. ([docs](https://create.roblox.com/docs/studio/mcp))
- 🤖/👤 **Option 2, manual** (user scope, so every project sees it; name chosen to match your existing hooks):

```bash
claude mcp add --scope user Roblox_Studio -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP
```

**A4. Verify:**

```bash
claude mcp list
```

**A5. 👤 Start a new Claude Code session.** MCP servers load at session start. Then ask Claude to call `list_roblox_studios`.

**A6. (Optional) 👤 MCP permissions.** Only matters once the game is published. **Assistant → … → Settings → MCP Permissions** sets Open Cloud access for `open_cloud_invoke` (Safe / Balanced / Full / Custom). Keep it at Safe or Balanced. DataStore access through `execute_luau` also needs **Game Settings → Security → Enable Studio Access to API Services**, and **writes hit live player data**. ([docs](https://create.roblox.com/docs/studio/mcp-open-cloud.md))

> Security note from Roblox: "MCP clients can read and modify content in your open Roblox places. Make sure to only connect clients you trust."

### B. Rojo live sync

**B1. 👤 Install Rokit**, the toolchain manager that pins Rojo and friends per project. This pipes a script from GitHub into bash, so read it first if you like. ([rokit](https://github.com/rojo-rbx/rokit))

```bash
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
```

**B2. 🤖 Add the tools to the project** (creates `rokit.toml`; the Roblox guide pins `rojo-rbx/rojo@7.6.1`):

```bash
cd path/to/your/game
```

```bash
rokit init
```

```bash
rokit add rojo-rbx/rojo
```

```bash
rokit add Kampfkarren/selene
```

```bash
rokit add JohnnyMorganz/StyLua
```

```bash
rokit add JohnnyMorganz/luau-lsp
```

**B3. 🤖 Install the Rojo Studio plugin**, then 👤 restart Studio:

```bash
rojo plugin install
```

**B4. 🤖 Create `default.project.json`.** It maps the exact layout `build_place.py` produces today:

```json
{
  "name": "MiniArmyTD",
  "servePlaceIds": null,
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "Config":       { "$path": "src/Config.lua" },
      "ModelBuilder": { "$path": "src/ModelBuilder.lua" }
    },
    "ServerScriptService": {
      "GameServer": { "$path": "src/GameServer.server.lua" }
    },
    "StarterPlayer": {
      "$properties": { "CameraMaxZoomDistance": 300 },
      "StarterPlayerScripts": {
        "ClientUI": { "$path": "src/ClientUI.client.lua" }
      }
    },
    "Workspace": {
      "$properties": { "StreamingEnabled": false },
      "SpawnLocation": {
        "$className": "SpawnLocation",
        "$properties": {
          "Anchored": true,
          "Size": [8, 1, 8],
          "CFrame": { "CFrame": { "position": [0, 0.5, 0], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]] } },
          "Color": [1, 0.7843, 0.2353],
          "Material": "Concrete",
          "TopSurface": "Smooth",
          "BottomSurface": "Smooth"
        }
      }
    }
  }
}
```

Notes:

- Rojo's naming rules match your files already: `*.server.lua` → Script, `*.client.lua` → LocalScript, other `*.lua` → ModuleScript ([sync details](https://rojo.space/docs/v7/sync-details/)). No renames needed.
- Services without a `$path` default to `$ignoreUnknownInstances: true`, so Rojo won't delete Studio's Camera, Terrain etc. ([project format](https://rojo.space/docs/v7/project-format/))
- I haven't run `rojo build` on this file (nothing was installed). The property value formats (`CFrame`, `Color`, enums) are the part most likely to need a tweak. B5 checks them.
- Once the game is published, set `servePlaceIds` to its place ID so Rojo refuses to sync into the wrong game.

**B5. 🤖 Build once** (replaces `build_place.py`; keep the old script until this is confirmed), then 👤 open the result in Studio:

```bash
rojo build default.project.json -o MiniArmyTD.rbxlx
```

**B6. 🤖 Start the sync server.** Leave it running in the background:

```bash
rojo serve
```

**B7. 👤 In Studio: Plugins → Rojo → Connect.** Do this once per Studio session. It's the one click with no API.

**Rule while Rojo is connected:** Claude edits files on disk, **not** through `multi_edit`. Rojo sync is one-way here. An edit made in Studio is lost the next time that file changes on disk, and it never reaches git.

### C. Static checks (catch errors before Studio)

🤖 Config files Claude can create: `selene.toml` containing `std = "roblox"`, and optionally `stylua.toml`.

```bash
selene src
```

```bash
stylua --check src
```

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

```bash
luau-lsp analyze --sourcemap=sourcemap.json src
```

luau-lsp's README documents `analyze` and Rojo sourcemaps. The exact flags for loading Roblox type definitions in standalone mode weren't on the page, so check with `luau-lsp analyze --help`. ([luau-lsp](https://github.com/JohnnyMorganz/luau-lsp))

### D. Later / optional: Open Cloud

Only useful after you **publish** the experience. The local `.rbxlx` has no universe or place ID.

- 👤 **Create an API key** in the Creator Dashboard: **Credentials → API Keys → Create API Key**. Restrict it to this experience, add only the scopes you need, and set an expiry. Unused keys auto-expire after 60 days. ([docs](https://create.roblox.com/docs/cloud/auth/api-keys))
- **Luau Execution:** `POST https://apis.roblox.com/cloud/v2/universes/{universeId}/places/{placeId}[/versions/{versionId}]/luau-execution-session-tasks` with scope `universe.place.luau-execution-session:write` (plus `:read` to poll and read logs). Poll the returned task's `state`; prints come from `…/logs`. For Mini Army TD this only suits **pure-logic module tests** (e.g. `require(Config)` sanity checks, economy math). Waves, pathing and combat won't run, because there's no physics and `GameServer` won't start. ([docs](https://create.roblox.com/docs/cloud/reference/features/luau-execution.md))
- **Place publishing:** `POST https://apis.roblox.com/universes/v1/{universeId}/places/{placeId}/versions?versionType=Saved|Published` with the `.rbxl/.rbxlx` as the body; scope `universe-places:write`. Use `Saved` unless you mean to go live. ([docs](https://create.roblox.com/docs/cloud/reference/features/places.md))
- **DataStores:** `…/cloud/v2/universes/{universe}/data-stores/{dataStore}/entries` with `universe-datastores.objects:*` scopes. These touch real player data. ([docs](https://create.roblox.com/docs/cloud/guides/data-stores))
- **Key-less alternative:** once published, Studio MCP's `open_cloud_invoke` calls the same APIs under the per-game MCP Permissions you set in A6. No key is ever exposed to Claude. ([docs](https://create.roblox.com/docs/studio/mcp-open-cloud.md))
- Reference CI pipeline (Rojo build → Luau Execution tests → deploy): [Roblox/place-ci-cd-demo](https://github.com/Roblox/place-ci-cd-demo). It's archived and its scope names and limits are out of date.

### What still needs screen control (or you)

- Turning on "Enable Studio as MCP server" and Quick connect (A2/A3)
- Rojo **Connect** click (B7)
- First-time **Save As** for a never-saved place (`save_place` returns `NeedsUserAction`)
- Publishing, Game Settings toggles, plugin installs from the Creator Store

---

## Sources

- Live `StudioMCP` `tools/list` output (run locally, read-only), `StudioMCP --help/--version`, `~/.claude.json`, `~/.claude/settings.json`, `claude_desktop_config.json`
- Roblox: [Studio MCP server](https://create.roblox.com/docs/studio/mcp) · [Studio MCP + Open Cloud permissions](https://create.roblox.com/docs/studio/mcp-open-cloud.md) · [Rojo guide](https://create.roblox.com/docs/projects/rojo) · [Luau Execution API](https://create.roblox.com/docs/cloud/reference/features/luau-execution.md) · [Places API](https://create.roblox.com/docs/cloud/reference/features/places.md) · [API keys](https://create.roblox.com/docs/cloud/auth/api-keys) · [Open Cloud data stores](https://create.roblox.com/docs/cloud/guides/data-stores) · [Luau Execution beta thread](https://devforum.roblox.com/t/beta-open-cloud-engine-api-for-executing-luau/3172185)
- Rojo: [project format](https://rojo.space/docs/v7/project-format/) · [sync details](https://rojo.space/docs/v7/sync-details/) · [installation](https://rojo.space/docs/v7/getting-started/installation/) · [rojo repo](https://github.com/rojo-rbx/rojo) · [rokit](https://github.com/rojo-rbx/rokit) · [run-in-roblox](https://github.com/rojo-rbx/run-in-roblox)
- Tools: [Lune](https://github.com/lune-org/lune) · [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) · [selene](https://github.com/Kampfkarren/selene) · [StyLua](https://github.com/JohnnyMorganz/StyLua) · [jest-lua](https://github.com/jsdotlua/jest-lua) · [TestEZ (archived)](https://github.com/Roblox/testez)
- MCP servers: [Roblox/studio-rust-mcp-server (archived)](https://github.com/Roblox/studio-rust-mcp-server) · [boshyxd/robloxstudio-mcp (archived)](https://github.com/boshyxd/robloxstudio-mcp) · [Chrrxs/robloxstudio-mcp](https://raw.githubusercontent.com/Chrrxs/robloxstudio-mcp/main/README.md) · [drgost1/robloxstudio-mcp](https://github.com/drgost1/robloxstudio-mcp) · [Place CI/CD demo (archived)](https://github.com/Roblox/place-ci-cd-demo)
