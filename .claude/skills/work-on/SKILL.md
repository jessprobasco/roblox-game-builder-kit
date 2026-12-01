---
name: work-on
description: Pick up an existing game to continue, add features, fix bugs, test, or go back to an older released version. Loads the game's context, gets it running in Roblox Studio, and asks what to do next. Use when the user says "work on <game>", "continue <game>", "add X to <game>", "go back to v2 of <game>", or picks a game from /games.
---

# Work on a game

Argument: the game name (folder under `games/`), optionally with a version ("MiniArmyTD v1.0.0"). If none is given, run `python3 tools/games.py list` and ask which one.

## 1. Load context (cheap)
- `python3 tools/games.py info <Name>`: version, releases, recent commits, status.
- Read `games/<Name>/CLAUDE.md` (design, systems map, status, backlog, **Next up**), the top of `games/<Name>/CHANGELOG.md`, and skim `docs/LESSONS.md` (known tooling gotchas). Don't read the whole `src/` up front. Read only the files the task touches.

## 2. Pick the right version
- **Latest work (default):** stay on the current branch. Run `git status` and tell the user if there are uncommitted changes.
- **An older released version** (to test it, or hotfix what's live):
  - Released versions are git tags `<Name>/v<version>` (`git tag --list '<Name>/v*'`).
  - To only look or test: build it into a separate folder without touching the working tree: `git worktree add ../<Name>-v<version> <Name>/v<version>`, then build there.
  - To hotfix a live version: `git switch -c hotfix/<Name>-<version> <Name>/v<version>`, fix, then `/release-game <Name> patch` from that branch. Merge the fix back into main afterwards.
  - Ask before switching branches if there are uncommitted changes.

## 3. Get it running in Studio
- Build: delegate to the `build-runner` agent (Haiku). It runs `python3 tools/build_place.py games/<Name>` + selene and gives a short report.
- Open it: ask the user to open `games/<Name>/build/<Name>-v<version>.rbxlx` (File → Open from File) unless it's already open. Close other places first so the Studio MCP targets the right one.
- Live sync: first check nothing else holds Rojo's port (`lsof -nP -iTCP:34872 -sTCP:LISTEN`; if an old `rojo serve` is running from a finished session, stop it). Then run `rojo serve games/<Name>/default.project.json` in the background (`~/.rokit/bin/rojo` if not on PATH). Ask the user to click Plugins → Rojo → **Connect** and then **Accept**.
- Check with `list_roblox_studios` that the right place is open. If the `mcp__Roblox_Studio__*` tools aren't loaded in this session, use `python3 tools/studio_mcp.py` (same tools over stdio).

## 4. Ask what's next, then route the work
Offer the game's top backlog items and unverified status items as choices. Then follow the routing table in the root `CLAUDE.md`:
- design and specs: director
- code: `luau-implementer` (Sonnet)
- checks: `build-runner` (Haiku)
- testing: `roblox-playtester` (Sonnet)
- docs: `docs-keeper` (Haiku).

Add every user-visible change under `## [Unreleased]` in `CHANGELOG.md` as you go. When a batch of work is done and tested, suggest `/release-game <Name>`. Before the session ends, run `/session-wrap-up`.
