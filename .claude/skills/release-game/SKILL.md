---
name: release-game
description: Cut a new version of a game. Bumps the version (major/minor/patch), finalizes the changelog, builds the versioned place file, commits, tags <Name>/v<version>, and pushes when the folder is connected to GitHub. Use when a batch of work on a game is done and tested, or the user says "release", "new version", "ship v4".
---

# Release a new version of a game

Arguments: game name and bump type: `patch` (fixes and balance), `minor` (new units or features; the default), or `major` (big redesign). Example: `/release-game MiniArmyTD minor`.

1. **Check it's ready.**
   - `## [Unreleased]` in `games/<Name>/CHANGELOG.md` lists the changes. If it's empty, write entries from `git log <Name>/v<last>..HEAD -- games/<Name>` and confirm them with the user.
   - The latest playtest passed with no errors in Output. If unsure, run `/roblox-playtest <Name>` through the `roblox-playtester` agent.
   - If the game is or will be published on Roblox, run `/roblox-release-check <Name>` first.
2. **Bump:** `python3 tools/games.py bump <Name> <part>`. This updates `game.json` and moves the Unreleased entries under the new version heading.
3. **Build:** delegate to `build-runner` (Haiku). It produces `games/<Name>/build/<Name>-v<version>.rbxlx` and lints. Stop on lint **errors**.
4. **Commit and tag:**
   - `git add games/<Name>` (plus any shared files that changed)
   - `git commit -m "<Title> v<version>"`
   - `git tag -a <Name>/v<version> -m "<Title> v<version>"`
5. **Push, only if this folder has a git remote** (`git remote -v` prints something): `git push && git push origin <Name>/v<version>`. With no remote, skip this step and tell the user the release is saved on this computer only. If the folder is not a git repository at all, skip steps 4 and 5, say so, and suggest `git init` so versions can be saved.
6. **Tell the user:**
   - the new version and a summary of its changes
   - the place file path to open in Studio
   - if they want it live: Studio → File → **Publish to Roblox** (their action; never publish for them). After the first publish, write the place/universe IDs into `games/<Name>/game.json` → `roblox`, and set `"status": "published"`.

To go back to any released version later, use `/work-on <Name> v<version>`. It uses the git tag.
