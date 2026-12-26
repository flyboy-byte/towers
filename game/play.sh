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
# open the game in its own window (no tabs or address bar) once the server is up
for b in google-chrome-stable google-chrome chromium brave; do
  command -v "$b" >/dev/null || continue
  (sleep 2; "$b" --app=http://127.0.0.1:8000 --start-maximized >/dev/null 2>&1) &
  break
done
exec .venv/bin/python -m arena.warroom "$@"
