#!/usr/bin/env bash
# Reopen the DA Workflow Claude Code session (full chat history) with the same protection as `mannjal-work claude`:
# the Odyssey repository and Claude/Codex settings are mounted read-only.
# Usage: ./resume-da-session.sh   (or double-click → "Run in terminal")
set -euo pipefail

# Started by double-click or an app launcher (no terminal attached): reopen in a kitty window.
if [ ! -t 0 ] || [ ! -t 1 ]; then
  exec kitty --title "DA Workflow – Claude" --hold "$0"
fi

SESSION_ID="12bad5dd-2fa5-4e9a-8077-1ad04f6e4db2"
PROJECT_DIR="/home/mannjal/Mannjal Zenden/DA Workflow"   # sessions are stored per folder, so resume from here
ORG="/home/mannjal/odyssey-v2"

cd "$PROJECT_DIR"
mannjal-work refresh || echo "Odyssey refresh skipped (launcher unavailable); continuing."

prefix=(bwrap --unshare-user --unshare-pid --die-with-parent --bind / /)
[ -d "$ORG" ] && prefix+=(--ro-bind "$ORG" "$ORG")
prefix+=(--proc /proc --dev-bind /dev /dev --cap-drop ALL)
for cfg in "$HOME/.codex/config.toml" "$HOME/.claude/settings.json"; do
  [ -f "$cfg" ] && prefix+=(--ro-bind "$cfg" "$cfg")
done

exec "${prefix[@]}" -- claude --resume "$SESSION_ID" --add-dir "$HOME/Mannjal-Knowledge"
