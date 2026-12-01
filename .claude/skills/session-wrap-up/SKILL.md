---
name: session-wrap-up
description: End-of-session checklist. Syncs any Studio-only edits back to src/, builds and lints, records what changed and what was learned (changelog, game status, lessons, skill fixes), stops background servers, commits, pushes when the folder is connected to GitHub, verifies the push, and wraps up sub-sessions. Use whenever the user says they're done, "wrap up", "close out", "save everything", or before ending any session that changed files.
---

# Session wrap-up

Goal: when this session closes, everything learned or built is saved in git (and on GitHub, if this folder is connected to it), and the next session can pick up with `/work-on <Name>` without this conversation.

If this folder is not a git repository, do steps 1 to 4, skip step 5, and tell the user their work is saved as files on this computer only. Suggest `git init` plus a **private** GitHub repository as the backup.

Route cheap steps to cheap agents: `build-runner` (Haiku) for build/lint, `docs-keeper` (Haiku) for doc edits from a list of facts. The director only writes the facts and checks the results.

## 1. Collect what happened
- `git status --short` and `git diff --stat`: every changed file and which game it belongs to.
- **Studio drift:** if a game was open in Studio and Rojo was *not* connected, any `multi_edit` changes live only in Studio. Compare each script's size/content in Studio (MCP `script_read`, or `python3 tools/studio_mcp.py luau Edit ...`) with `src/` and copy any differences back to `src/`.
- **Sub-sessions:** list linked sessions (`list_sessions` with `linked: true`). For each one that worked in another folder or on another branch, read its final report. Sync its changed files into the workspace (diff first), or note its branch.
- Write a short list of facts for each game: features added, bugs fixed, what was verified (with how), what's still unverified, and what's next.

## 2. Build and check (`build-runner`)
For each game that changed: build it and run `selene games/<Name>/src`. Lint **errors** must be fixed or reported to the user before committing. Warnings are fine.

## 3. Record it (`docs-keeper` + director)
- **`games/<Name>/CHANGELOG.md`:** add each user-visible change under `## [Unreleased]`.
- **`games/<Name>/CLAUDE.md`:** update the Status checklist (tick what was verified, with the date) and the Backlog. Add or refresh a short **Next up** line at the end of Status so `/work-on` can offer it.
- **`docs/LESSONS.md`:** add anything learned the hard way. Tooling surprises, debugging dead ends and Roblox gotchas go in the right section, newest first, one or two lines each, with the fix.
- **Skills and agents:** if a skill's steps were wrong, missing or out of order this session (a command that failed, a step the user had to correct), fix that `SKILL.md` or agent file now. If you repeated the same multi-step procedure twice, suggest turning it into a new skill.
- **Root `CLAUDE.md`:** only for new workspace-wide rules or conventions.
- Don't record secrets, Robux pass IDs you haven't been given, or anything the user said is private.

## 4. Clean up running things
- Stop background servers this session started (`rojo serve`, any watchers) so the next session can use the port.
- If a playtest is running in Studio, stop it (`start_stop_play(false)`).
- Delete scratch files you created outside the repo only if they hold nothing worth keeping. Never delete user files.

## 5. Commit and push
- Group commits sensibly, e.g. one per game plus one for workspace tooling and docs. Write messages that say what changed and why.
- Don't commit `build/`, `roblox.yml`, `sourcemap.json`, `.lock` files or secrets (`.gitignore` covers them; check `git status`).
- If the folder has a git remote (`git remote -v` prints something): `git push`. If a release was cut this session (`/release-game`), also push its tag: `git push origin <Name>/v<version>`. With no remote, skip the push and say the work is committed on this computer only.
- Never make a repository public or change its visibility. That is the user's decision.
- **Verify:** `git status --short` is empty. With a remote, `git status -sb` also shows `## main...origin/main` with nothing ahead. If the push failed, tell the user and don't claim it's saved.
- Releases are **not** automatic. Mention it if a batch of tested work looks ready (`/release-game <Name> minor`), but don't cut one unasked.

## 6. Close out
- Archive linked sub-sessions that are finished, **after the user agrees**. Never archive one that's still working.
- Tell the user, briefly:
  - what was committed (short hashes) and pushed
  - what was learned and recorded
  - what's still unverified
  - how to resume next time: open a Claude Code session in this folder, choose **Sonnet** for routine work, run `/work-on <Name>`, then Plugins → Rojo → **Connect** and **Accept** in Studio.
