# Mini Army TD

Cartoon "little green army men" tower defense. There's no path: red-uniform enemies pour out of a forest ring from every direction toward 4 HQ towers. Players earn Cash in matches, research new units in the lobby, and can buy hero units with Robux.

## Game loop

1. **Lobby:** a floating island at the world origin, with a Research Lab, Robux Store, unit display pedestals and a PLAY portal. Cash is saved with DataStore.
2. **Play:** the server builds a **private arena** for that player, `Config.ArenaSpacing` (1500) studs × slot away. Each player gets their own.
3. **Match:** start with $500 (+War Bonds). 20 waves. Place units inside `BuildRadius`. Enemies target the nearest HQ and shoot units in range. You lose when all 4 HQs fall.
4. **Earn:** every kill and wave bonus adds to match Money **and** lobby Cash (2× with the 2x Cash pass). Victory gives a $2000 bonus.
5. **Back to Lobby:** spend Cash on research.

## Systems map

| File | Owns |
|---|---|
| `src/Config.lua` (ReplicatedStorage) | All tuning: units (cost, damage, range, leash, unlock type), enemies, waves (`GetWave`), research costs, upgrades, Robux passes, sounds |
| `src/ModelBuilder.lua` (ReplicatedStorage) | Every model built from parts: soldiers, vehicles, HQ, trees, scenery. Root part at ground level facing −Z; turrets and aircraft rotate a separate anchored `Aim` part |
| `src/GameServer.server.lua` (ServerScriptService) | Player data/DataStore, game passes, lobby world, per-player sessions (`sessions[player]`), arena generation, combat loop (Heartbeat), unit movement (leash/wander/chase), waves, remotes |
| `src/ClientUI.client.lua` (StarterPlayerScripts) | Lobby UI (Research/Store windows), match HUD, shop, placement ghost and checks, unit info/upgrade/sell, tactical camera, all visual effects and sounds |

**Remotes** (ReplicatedStorage.Remotes): `PlaceUnit`, `UpgradeUnit`, `SellUnit`, `Research` (RemoteFunctions); `StartWave`, `PlayGame`, `LeaveGame`, `TestBuyPass`, `Notify`, `Effect` (RemoteEvents).

**Per-player replicated state:** `player.leaderstats.Cash`, `player.Data.{Unlocked,Upgrades,Passes}`, `player.Match.{Money,Wave,EnemiesLeft,Status,Countdown,Kills,Earned}`, and the attributes `Arena`/`ArenaOrigin`. `Status` is one of `Lobby | Loading | Intermission | Wave | GameOver | Victory`.

## Units

| # | Unit | Cost | Unlock | Notes |
|---|---|---|---|---|
| 1 | Foot Soldier | $100 | Free | Patrols 12 studs |
| 2 | Sniper | $250 | Research $300 | Static |
| 3 | Rocket Soldier | $350 | Research $700 | Splash |
| 4 | MG Turret | $400 | Research $1000 | Static |
| 5 | Humvee | $600 | Research $1500 | Drives 20 studs, roof gunner |
| 6 | Tank | $800 | Research $3000 | Drives 8 studs, splash |
| 7 | Fighter Jet | $1500 | Research $6000 | Orbits, can't be hit |
| 8 | Super Soldier | $1000 | Robux pass | Bouncing shield ×3, regen |
| 9 | Stealth Bomber | $2500 | Robux pass | Orbits, 4-bomb drops |

Enemies: Rifleman, Runner, Bazooka, Heavy Gunner, Enemy Tank (waves 5/10/15/20).

## Before publishing

- Create the 3 game passes (Super Soldier R$199, Stealth Bomber R$299, 2x Cash R$249) and put their IDs in `Config.Passes[*].GamePassId`. While an ID is 0, the Store gives the item free **in Studio only**.
- Turn on Studio API access to test saving.
- Run `/roblox-release-check`.

## Status (2026-11-29)

Verified live in Studio:
- lobby UI, Research window, Store test unlocks
- Play → arena (forest, HQs)
- defeat screen → Back to Lobby → Play again
- foot soldier patrolling
- no errors in Output.

Verified through the Studio MCP (2026-11-29):
- [x] Cash carries over from a match to the lobby (kept after defeat → lobby → play again)
- [x] Rocket / Turret / Humvee / Tank / Jet / Super / Bomber place and fight; Super Soldier regenerates; no errors in Output over waves 1–3
- [x] Barrels follow their turning gun mounts; Tank/Turret/Humvee shots leave from their barrels; tank barrels point forward (screenshot)
- [x] Shift+click places several units in a row; a plain click places one and exits
- [x] Fresh-session check (2026-11-29): `/work-on MiniArmyTD` in a new session loaded the skills, agents and Studio MCP, built and linted clean, synced through Rojo, and passed a playtest (lobby → Play → place Foot Soldier → wave 1, no errors)
- [ ] Jet missile launch point (jet moves too fast to check automatically)
- [ ] Wave 1 holdable with only $500 of foot soldiers (balance check)

**Next up:** check wave 1 can be held with $500 of foot soldiers (balance), check the jet's missile launch point, then pick backlog items.

## Backlog ideas

- Real gunshot/explosion sounds from the Creator Store (check they're public)
- Leg-swing walk animation instead of a bob
- Co-op mode (two players in one arena)
- Daily rewards, more enemy types, boss on wave 20
- Mobile controls (tap to place, on-screen tactical toggle)
