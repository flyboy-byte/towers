#!/usr/bin/env sh
# Build the game and start the war room. Needs node, npm and Python 3.11+.
# ./play.sh         this machine only
# ./play.sh --lan   friends on your network can join
set -e
cd "$(dirname "$0")"
[ -d node_modules ] || npm ci --ignore-scripts
npx vite build
cd ..
[ -x .venv/bin/python ] || python3 -m venv .venv
.venv/bin/python -c 'import mcp, uvicorn' 2>/dev/null || .venv/bin/pip install -q -e '.[network]'
exec .venv/bin/python -m arena.warroom "$@"
