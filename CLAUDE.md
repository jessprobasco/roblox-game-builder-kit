# Roblox Games Workspace

Roblox games built with Claude Code. Each game lives in `games/<Name>/`; shared tooling, templates and docs live at the top level.

## Layout

```
games/<Name>/
  game.json              id card: title, version, status, Roblox place/universe ids
  CHANGELOG.md           what changed in each version ([Unreleased] at the top)
  CLAUDE.md              game design, systems map, status, backlog (read it before working on that game)
  default.project.json   Rojo project file = the single description of the place
  src/                   Luau source: THE SOURCE OF TRUTH
  build/                 generated .rbxlx (gitignored)
templates/game-template/ starting point for a new game (/roblox-new-game)
tools/build_place.py     builds games/<Name>/build/<Name>-v<version>.rbxlx from default.project.json (no Rojo needed)
tools/games.py           inventory and versioning: list | info <Name> | new <Name> "<Title>" | bump <Name> major|minor|patch
docs/                    LESSONS.md (gotchas learned the hard way; read when tooling misbehaves), AI_TOOLING_RESEARCH.md
tools/studio_mcp.py      fallback Studio MCP client over stdio, for sessions where the MCP tools didn't load (Mac path by default; set STUDIO_MCP_BIN elsewhere)
.claude/skills/          /games, /work-on, /release-game, /session-wrap-up, /roblox-new-game, /roblox-playtest, /roblox-release-check
.claude/agents/          build-runner + docs-keeper (Haiku), luau-implementer + roblox-playtester + luau-reviewer (Sonnet)
```

## Games and versions

- **Inventory:** `python3 tools/games.py list`, or the `/games` skill. Never scan folders by hand to find games.
- **Versions:** each game's version lives in `game.json` (`MAJOR.MINOR.PATCH`). Each release is a git tag `<Name>/v<version>` plus a `CHANGELOG.md` entry. `/release-game` does the bump, build, commit, tag and push.
- **Going back:** `/work-on <Name> v<version>` uses the tag. Use `git worktree add` to only look or test, or a `hotfix/` branch to patch a live version.
- While working, add every user-visible change under `## [Unreleased]` in that game's CHANGELOG.

## Source files

- File suffix decides script type (same rule as Rojo): `*.server.lua` = Script, `*.client.lua` = LocalScript, other `*.lua` = ModuleScript.
- `default.project.json` maps each file to its place in the game tree (ReplicatedStorage, ServerScriptService, StarterPlayerScripts…).
- Never leave a change only inside Studio. If you edit a script through the Studio MCP (`multi_edit`), write the same change to `src/` before you finish.

## Build & iterate loop

1. Edit `games/<Name>/src/*.lua`.
2. Get it into Studio, using either:
   - **Build** (always works): `python3 tools/build_place.py games/<Name>`, which writes `games/<Name>/build/<Name>.rbxlx`. Then open that file in Studio.
   - **Rojo live sync** (preferred): `rojo serve games/<Name>/default.project.json` (run it in the background). The user clicks Plugins → Rojo → Connect once per Studio session. While connected, edit files on disk only; edits made in Studio get overwritten.
   - Also: `rojo build games/<Name>/default.project.json -o games/<Name>/build/<Name>.rbxlx`.
3. Lint before testing: `selene games/<Name>/src`. Errors such as `mismatched_arg_count` are real bugs; fix them.
4. Playtest through the **Roblox Studio MCP** (`mcp__Roblox_Studio__*`). The `/roblox-playtest` skill has the full procedure.

Tools come from Rokit (`rokit.toml`). If `rojo`/`selene` aren't on PATH in a shell, use `~/.rokit/bin/<tool>`.

## Model routing: delegate to the cheapest capable agent

The main session is the **director** (the top model, e.g. Opus). It plans, designs, makes judgment calls, debugs hard problems, and checks agents' results. Everything routine goes to a subagent pinned to a cheaper model. Its output stays out of the director's context, which saves tokens twice.

| Task | Send to | Model |
|---|---|---|
| Build, lint, format check; summarize long command output | `build-runner` | Haiku |
| Update a game's CLAUDE.md status/tables, README games list | `docs-keeper` | Haiku |
| Find files, symbols, "where is X handled?" | built-in `Explore` | Haiku/Sonnet |
| Implement a clearly specified change (new unit, UI panel, balance tweak, described bug fix) | `luau-implementer` | Sonnet |
| Run a playtest scenario through the Studio MCP and report pass/fail | `roblox-playtester` | Sonnet |
| Review changed Luau for bugs/exploits | `luau-reviewer` | Sonnet |
| Game design, architecture, multi-system features, unclear bugs, deciding what to build, final check of agent work | director (main session) | Opus |

How to route:
- **Default to delegating.** Before doing a task yourself, ask: can I write a precise spec for it? If yes, send it to the cheapest agent in the table. Do it yourself only when it needs design judgment, spans several systems in ways that are hard to spec, or an agent already failed at it once.
- **Write tight specs.** Include the game name, exact files/functions, the expected result, and how to verify it. A vague spec makes a cheap model waste more tokens than it saves.
- **Run independent agents in parallel.** For example, `luau-implementer` on two separate features, or `build-runner` while `docs-keeper` updates docs.
- **Typical feature loop:** director writes the spec → `luau-implementer` → `build-runner` → `roblox-playtester` → director reviews the reports → `docs-keeper`.
- **Escalate, don't repeat.** If a Sonnet agent fails the same task twice, take it over in the director (or re-run that agent with `model: opus` for that one call) instead of looping.
- **Don't delegate tiny edits.** Fixing a one-line typo yourself is cheaper than briefing an agent.
- **Don't send the director's model to an agent for routine work.** Only override an agent's model upward when the task really needs it.

## Roblox Studio MCP: how to use it

- It's registered for Claude Code at user scope as `Roblox_Studio`, and loads at session start. If the tools are missing, Studio's "Enable Studio as MCP server" setting (Assistant → … → Manage MCP Servers) is probably off. Ask the user.
- Call `list_roblox_studios` first. Every call needs that `studio_id`. If several Studio windows are open, pick the one whose place matches the game, and never act on a place you weren't asked to touch.
- `execute_luau` with `datamodel_type`: `Edit` (before Play), `Server` / `Client` (during a playtest). Code blocks Studio until it yields, so keep loops short or use `task.wait()`.
- `start_stop_play`, `get_studio_state`, `get_console_output` (the full Output log; prefix your own prints with `[TEST]`), `screen_capture`.
- Don't call these without the user's OK: `insert_asset` and the `generate_*` tools (they create real assets on the user's account), `open_cloud_invoke` (touches live/published data), `submit_feedback` (sends text to Roblox), `save_place` on a place the user didn't ask to save.
- Screen control (computer use) is a last resort, only for what the MCP can't do: file Open/Save dialogs, Studio settings toggles, the Rojo Connect click. When typing in Studio's command bar, autocomplete can mangle input, and the Claude window can steal focus.

## Roblox rules for every game

- **Server-authoritative.** Clients only ask, through RemoteEvents/RemoteFunctions. The server checks every argument (type, ownership, money, range) and never trusts client values.
- **No other companies' IP:** no Marvel/DC/Disney/Nintendo characters, brand names or logos. Roblox moderates and removes these. Make original look-alikes with original names (e.g. "Super Soldier", "Stealth Bomber").
- **Robux:** game passes and developer products need IDs created on the Creator Dashboard after publishing. Keep IDs in the game's Config. Studio-only test unlocks must be gated by `RunService:IsStudio()`.
- **DataStores:** wrap calls in `pcall`. In Studio they only work when Game Settings → Security → "Enable Studio Access to API Services" is on, and then they write to the real game's data.
- **Never publish** a place or change live game settings without asking the user.
- **Sounds:** `rbxasset://sounds/...` files ship with Studio and always load. Creator Store `rbxassetid://` sounds may be private or removed, so check them before relying on them.
- **Keep tuning in `Config.lua`** (costs, HP, waves, sounds) so balancing is a one-file change.

## Ending a session

Before a session that changed anything ends, run `/session-wrap-up`. It syncs Studio-only edits back to `src/`, builds and lints, records changes and lessons (CHANGELOG, game status, `docs/LESSONS.md`, skill fixes), stops `rojo serve`, commits, and (when the folder is connected to GitHub) pushes and checks the push landed. Never leave work only in Studio. A Stop hook (`tools/hooks/unsaved_work_warning.sh`, set in `.claude/settings.json`) warns at the end of any turn while there are uncommitted files, unpushed commits or unpushed tags. It only warns; it never commits. It stays silent when the folder is not a git repository.

## Conventions

- Luau: 4-space-wide tabs, `local` everything, services fetched at the top, one responsibility per module.
- Cartoon art style by default: `SmoothPlastic`, saturated colors, rounded shapes (`Ball`/`Cylinder` parts), FredokaOne UI font.
- After a meaningful change, update the game's `CLAUDE.md` "Status" section: what's verified, what isn't.
