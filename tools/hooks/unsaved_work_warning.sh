#!/bin/bash
# Stop hook: warn (never block, never commit) when this workspace has uncommitted or unpushed work.
# Does nothing when the folder is not a git repository.
cat > /dev/null  # ignore hook input
cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
changed=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
ahead=$(git rev-list --count '@{upstream}..HEAD' 2>/dev/null || echo 0)
unpushed_tags=$(git push --tags --dry-run --porcelain 2>/dev/null | grep -c '^\*' || true)
msg=""
[ "$changed" -gt 0 ] && msg="$changed uncommitted file(s)"
[ "$ahead" -gt 0 ] && msg="${msg:+$msg, }$ahead unpushed commit(s)"
[ "${unpushed_tags:-0}" -gt 0 ] && msg="${msg:+$msg, }$unpushed_tags unpushed tag(s)"
[ -z "$msg" ] && exit 0
printf '{"systemMessage": "This workspace has %s. Run /session-wrap-up before closing this session so nothing is lost."}\n' "$msg"
