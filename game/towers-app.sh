#!/usr/bin/env sh
# Start the Towers desktop app. Rebuilds first, so it is current after a git pull.
set -e
cd "$(dirname "$(readlink -f "$0")")"
[ -d node_modules ] || { echo "Run game/install.sh first"; exit 1; }
npx --no-install vite build >/dev/null
exec electron desktop "$@"
