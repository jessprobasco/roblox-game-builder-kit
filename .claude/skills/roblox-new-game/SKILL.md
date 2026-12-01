---
name: roblox-new-game
description: Scaffold a new Roblox game in this workspace from templates/game-template (Rojo project file, Config, server and client scripts, game CLAUDE.md). Use when the user wants to start a new game.
---

# Start a new Roblox game

1. **Get the idea.** Ask only what you can't infer: the core loop, the genre, and the art style (cartoon by default).
2. **Pick a name.** PascalCase with no spaces, e.g. `MiniArmyTD`. Check that `games/<Name>` doesn't already exist.
3. **Create it:** `python3 tools/games.py new <Name> "<Title>"`. This copies the template and fills in the name, title and date. The game starts at v0.1.0.
4. **Fill in the details.**
   - In `games/<Name>/game.json`, write the `pitch` and `genre`.
   - In `games/<Name>/CLAUDE.md`, replace `{{PITCH}}`, then write the game loop and planned systems.
   - In `src/Config.lua`, put all tuning numbers there from the start.
5. **Build the first version.** Keep the template's split:
   - `src/Config.lua`: data and tuning (ModuleScript, ReplicatedStorage)
   - `src/GameServer.server.lua`: authoritative logic and remotes (ServerScriptService)
   - `src/ClientUI.client.lua`: UI, input and effects (StarterPlayerScripts)
   - extra shared modules go next to them, each with an entry in `default.project.json`.
   Follow the rules in the root `CLAUDE.md` (server-authoritative, no outside IP, Robux IDs in Config).
   The director designs the game and writes the specs. Hand the mechanical code-writing to `luau-implementer` (Sonnet), one system per call, running independent systems in parallel.
6. **Build and test** with `build-runner` (Haiku) and `roblox-playtester` (Sonnet): `python3 tools/build_place.py games/<Name>`, then follow `/roblox-playtest <Name>`.
7. **Wrap up.** Commit the first version, then cut v1.0.0 with `/release-game <Name> major` once it's playable. The game shows up in `/games` automatically.
