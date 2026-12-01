#!/usr/bin/env python3
"""Inventory and versioning for the games in this workspace. Uses no AI tokens; plain Python + git.

  python3 tools/games.py list                      # every game: version, status, last change, releases
  python3 tools/games.py info MiniArmyTD           # details, released versions, recent commits, status
  python3 tools/games.py new  SkyRace "Sky Race"   # create games/SkyRace from the template
  python3 tools/games.py bump MiniArmyTD minor     # 3.0.0 -> 3.1.0 in game.json + CHANGELOG (no git changes)

Release = bump, commit, then tag `<Name>/v<version>` (the /release-game skill does all of it).
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAMES = os.path.join(ROOT, "games")
TEMPLATE = os.path.join(ROOT, "templates", "game-template")


def git(*args):
    try:
        out = subprocess.run(["git", "-C", ROOT, *args], capture_output=True, text=True, check=True)
        return out.stdout.strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def load(name):
    path = os.path.join(GAMES, name, "game.json")
    if not os.path.isfile(path):
        sys.exit(f"No game named {name!r} (missing games/{name}/game.json). Run `list` to see games.")
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def save(name, data):
    with open(os.path.join(GAMES, name, "game.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def all_games():
    if not os.path.isdir(GAMES):
        return []
    return sorted(d for d in os.listdir(GAMES) if os.path.isfile(os.path.join(GAMES, d, "game.json")))


def releases(name):
    tags = git("tag", "--list", f"{name}/v*", "--sort=-v:refname")
    return [t.split("/v", 1)[1] for t in tags.splitlines() if t]


def last_change(name):
    return git("log", "-1", "--format=%cs %s", "--", f"games/{name}") or "not committed yet"


def unreleased_commits(name):
    rel = releases(name)
    rng = f"{name}/v{rel[0]}..HEAD" if rel else "HEAD"
    out = git("rev-list", "--count", rng, "--", f"games/{name}")
    return int(out) if out.isdigit() else 0


def cmd_list():
    games = all_games()
    if not games:
        print("No games yet. Create one with: python3 tools/games.py new <Name> \"<Title>\"")
        return
    rows = [("GAME", "TITLE", "VERSION", "STATUS", "RELEASED", "UNRELEASED COMMITS", "LAST CHANGE")]
    for g in games:
        d = load(g)
        rel = releases(g)
        rows.append((g, d.get("title", ""), d.get("version", "?"), d.get("status", "?"),
                     rel[0] if rel else "-", str(unreleased_commits(g)), last_change(g)[:50]))
    widths = [max(len(r[i]) for r in rows) for i in range(len(rows[0]))]
    for i, r in enumerate(rows):
        print("  ".join(c.ljust(widths[j]) for j, c in enumerate(r)))
        if i == 0:
            print("  ".join("-" * w for w in widths))


def cmd_info(name):
    d = load(name)
    print(f"{d.get('title', name)}  ({name})  v{d.get('version')}  [{d.get('status')}]")
    if d.get("pitch"):
        print(d["pitch"])
    rb = d.get("roblox") or {}
    print(f"Roblox: placeId={rb.get('placeId')} universeId={rb.get('universeId')} url={rb.get('url')}")
    rel = releases(name)
    print("Released versions (git tags):", ", ".join(rel) if rel else "none yet")
    print(f"Commits since last release: {unreleased_commits(name)}")
    log = git("log", "-8", "--format=  %cs %h %s", "--", f"games/{name}")
    print("Recent changes:\n" + (log or "  (no commits yet)"))
    claude_md = os.path.join(GAMES, name, "CLAUDE.md")
    if os.path.isfile(claude_md):
        text = open(claude_md, encoding="utf-8").read()
        m = re.search(r"^## Status.*?(?=^## |\Z)", text, re.S | re.M)
        if m:
            print("\n" + m.group(0).strip())


def cmd_new(name, title):
    if not re.fullmatch(r"[A-Z][A-Za-z0-9]+", name):
        sys.exit("Name must be PascalCase letters/digits, e.g. SkyRace")
    dest = os.path.join(GAMES, name)
    if os.path.exists(dest):
        sys.exit(f"games/{name} already exists")
    shutil.copytree(TEMPLATE, dest)
    today = datetime.date.today().isoformat()
    for fname in ("game.json", "default.project.json", "CLAUDE.md", "CHANGELOG.md"):
        p = os.path.join(dest, fname)
        s = open(p, encoding="utf-8").read()
        s = (s.replace("NewGame", name).replace("New Game", title).replace("YYYY-MM-DD", today)
             .replace("{{GAME_NAME}}", title).replace("{{GAME_TITLE}}", title))
        open(p, "w", encoding="utf-8").write(s)
    print(f"Created games/{name} (v0.1.0). Next: fill in games/{name}/CLAUDE.md and build the first version.")


def cmd_bump(name, part):
    d = load(name)
    major, minor, patch = (int(x) for x in d["version"].split("."))
    if part == "major":
        major, minor, patch = major + 1, 0, 0
    elif part == "minor":
        minor, patch = minor + 1, 0
    elif part == "patch":
        patch += 1
    else:
        sys.exit("bump part must be major, minor or patch")
    new = f"{major}.{minor}.{patch}"
    old = d["version"]
    d["version"] = new
    save(name, d)
    cl = os.path.join(GAMES, name, "CHANGELOG.md")
    if os.path.isfile(cl):
        s = open(cl, encoding="utf-8").read()
        today = datetime.date.today().isoformat()
        s = s.replace("## [Unreleased]", f"## [Unreleased]\n\n## {new} ({today})", 1)
        open(cl, "w", encoding="utf-8").write(s)
    print(f"{name}: {old} -> {new}. Next: commit, then `git tag {name}/v{new}`.")


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return
    cmd, rest = argv[0], argv[1:]
    if cmd == "list":
        cmd_list()
    elif cmd == "info" and len(rest) == 1:
        cmd_info(rest[0])
    elif cmd == "new" and len(rest) == 2:
        cmd_new(rest[0], rest[1])
    elif cmd == "bump" and len(rest) == 2:
        cmd_bump(rest[0], rest[1])
    else:
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[1:])
