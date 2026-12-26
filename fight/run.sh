#!/usr/bin/env sh
# Play the fight (needs Godot 4; Arch: sudo pacman -S godot).
#   ./run.sh                  start screen; AI agents can take either side
#   ./run.sh --lan            agents on your network can too (plain HTTP)
#   ./run.sh a.json b.json    straight into a battle between two army files
cd "$(dirname "$(readlink -f "$0")")"
lan=
[ "$1" = --lan ] && { lan=--lan; shift; }
godot --headless --path . --import >/dev/null 2>&1
if [ $# -gt 0 ]; then exec godot --path . -- "$@"; fi
py=../.venv/bin/python
[ -x $py ] || python3 -m venv ../.venv
$py -c 'import mcp, uvicorn' 2>/dev/null || $py -m pip install -q -e '..[network]' || py=
if [ -z "$py" ]; then echo "No war room (Python packages missing): playing without AI seats."; exec godot --path .; fi
port=${TOWERS_PORT:-8020}
(cd .. && exec .venv/bin/python -m arena.warroom --fight --port "$port" $lan) & room=$!
trap 'kill $room 2>/dev/null' EXIT INT TERM
godot --path . -- --war=http://127.0.0.1:$port
