#!/usr/bin/env sh
# Play the fight (needs Godot 4; Arch: sudo pacman -S godot).
#   ./run.sh                  start screen; AI agents can take either side
#   ./run.sh --lan            agents on your network can too (plain HTTP)
#   ./run.sh --realm 4        a whole war between 2 to 4 lords
#   ./run.sh a.json b.json    straight into a battle between two army files
cd "$(dirname "$(readlink -f "$0")")"
lan= realm= mode=--fight
while true; do case "$1" in
  --lan) lan=--lan; shift ;;
  --realm) case "$2" in [234]) n=$2; shift ;; *) n=4 ;; esac; mode="--realm $n"; realm=--realm; shift ;;
  *) break ;;
esac; done
godot --headless --path . --import >/dev/null 2>&1
if [ $# -gt 0 ]; then exec godot --path . -- "$@"; fi
py=../.venv/bin/python
[ -x $py ] || python3 -m venv ../.venv
$py -c 'import mcp, uvicorn' 2>/dev/null || $py -m pip install -q -e '..[network]' || py=
if [ -z "$py" ]; then echo "No war room (Python packages missing): playing without AI seats."; exec godot --path .; fi
port=${TOWERS_PORT:-8020}
(cd .. && exec .venv/bin/python -m arena.warroom $mode --port "$port" $lan) & room=$!
trap 'kill $room 2>/dev/null' EXIT INT TERM
godot --path . -- --war=http://127.0.0.1:$port $realm
