# {{GAME_NAME}}

{{PITCH}}

## Game loop
1. ...

## Systems map

| File | Owns |
|---|---|
| `src/Config.lua` (ReplicatedStorage) | Tuning, prices, asset ids, Robux pass ids |
| `src/GameServer.server.lua` (ServerScriptService) | Authoritative logic, player data, remotes |
| `src/ClientUI.client.lua` (StarterPlayerScripts) | UI, input, effects |

## Before publishing
- Run `/roblox-release-check`.

## Status
- [ ] First playable build verified in Studio

## Backlog
-
