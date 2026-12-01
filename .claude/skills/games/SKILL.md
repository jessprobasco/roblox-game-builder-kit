---
name: games
description: List every game in this workspace (the inventory) with version, status, last change and released versions. Use when the user asks what games exist, "list my games", "what have we built", or before picking a game to work on.
---

# Game inventory

1. Run `python3 tools/games.py list`. It's plain Python + git and costs almost no tokens. Don't read every game's files yourself.
2. Show the table to the user as-is (a markdown table is fine), then add one line per game only if something stands out: unreleased commits waiting, or a status of `published` with newer changes.
3. Offer the next step in one line: `/work-on <Name>` to continue a game, `/roblox-new-game` to start a new one.

For more detail on one game: `python3 tools/games.py info <Name>`.
