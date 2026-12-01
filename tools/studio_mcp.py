#!/usr/bin/env python3
"""Fallback client for Roblox's StudioMCP, for sessions where the mcp__Roblox_Studio__* tools didn't load
(e.g. the MCP was registered after the session started). Prefer the real MCP tools when you have them.

  python3 tools/studio_mcp.py studios                       # list open Studio windows
  python3 tools/studio_mcp.py luau Edit 'return #game.Workspace:GetChildren()'
  python3 tools/studio_mcp.py luau Server 'return game.Players:GetPlayers()[1].Name'
  python3 tools/studio_mcp.py play start|stop
  python3 tools/studio_mcp.py output                        # Studio Output log
  python3 tools/studio_mcp.py tools                         # list tool names
  python3 tools/studio_mcp.py call <tool> '<json args>'     # anything else (studio_id added automatically)

Uses the only open Studio window, or the one whose file name contains $STUDIO_MATCH.
The StudioMCP program is looked up at the Mac install path. Set $STUDIO_MCP_BIN to use another path.
"""
import json
import os
import select
import subprocess
import sys
import time

BIN = os.environ.get("STUDIO_MCP_BIN", "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP")


class Client:
    def __init__(self):
        self.p = subprocess.Popen([BIN], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.DEVNULL, text=True, bufsize=1)
        self.i = 0
        self.req("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                                "clientInfo": {"name": "studio_mcp.py", "version": "1"}})
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        time.sleep(1.5)

    def send(self, m):
        self.p.stdin.write(json.dumps(m) + "\n")
        self.p.stdin.flush()

    def req(self, method, params, timeout=90):
        self.i += 1
        self.send({"jsonrpc": "2.0", "id": self.i, "method": method, "params": params})
        end = time.time() + timeout
        while time.time() < end:
            r, _, _ = select.select([self.p.stdout], [], [], 0.5)
            if not r:
                continue
            line = self.p.stdout.readline()
            if not line:
                break
            try:
                m = json.loads(line)
            except ValueError:
                continue
            if m.get("id") == self.i:
                if "error" in m:
                    raise RuntimeError(m["error"])
                return m["result"]
        raise TimeoutError(f"{method} timed out after {timeout}s")

    def call(self, tool, args):
        res = self.req("tools/call", {"name": tool, "arguments": args})
        text = "\n".join(c.get("text", f"<{c.get('type')}>") for c in res.get("content", []))
        if res.get("isError"):
            raise RuntimeError(text)
        return text

    def studio_id(self):
        want = os.environ.get("STUDIO_MATCH")
        studios = []
        for _ in range(20):  # the proxy can take several seconds to attach to Studio
            studios = json.loads(self.call("list_roblox_studios", {}), strict=False)["studios"]
            if want:
                studios = [s for s in studios if want in s.get("file", "")]
            if studios:
                break
            time.sleep(1)
        if len(studios) != 1:
            names = [s.get("file") for s in studios]
            sys.exit(f"Need exactly one matching Studio window, found {len(studios)}: {names}. Set STUDIO_MATCH.")
        return studios[0]["id"]

    def close(self):
        # Close stdin so the proxy shuts its Studio connection down cleanly; a hard kill can leave
        # Studio holding the old connection, and the next run then sees no Studio windows.
        try:
            self.p.stdin.close()
            self.p.wait(timeout=5)
        except Exception:  # noqa: BLE001
            self.p.kill()


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return
    if not os.path.isfile(BIN):
        sys.exit(f"StudioMCP not found at {BIN}. Install Roblox Studio, or set STUDIO_MCP_BIN to its StudioMCP program.")
    c = Client()
    try:
        cmd = argv[0]
        if cmd == "studios":
            print(c.call("list_roblox_studios", {}))
        elif cmd == "tools":
            print("\n".join(t["name"] for t in c.req("tools/list", {})["tools"]))
        elif cmd == "luau" and len(argv) == 3:
            print(c.call("execute_luau", {"studio_id": c.studio_id(), "datamodel_type": argv[1], "code": argv[2]}))
        elif cmd == "play" and len(argv) == 2:
            print(c.call("start_stop_play", {"studio_id": c.studio_id(), "is_start": argv[1] == "start"}))
        elif cmd == "output":
            print(c.call("get_console_output", {"studio_id": c.studio_id()}))
        elif cmd == "call" and len(argv) == 3:
            args = json.loads(argv[2])
            args.setdefault("studio_id", c.studio_id())
            print(c.call(argv[1], args))
        else:
            print(__doc__)
            sys.exit(1)
    finally:
        c.close()


if __name__ == "__main__":
    main(sys.argv[1:])
