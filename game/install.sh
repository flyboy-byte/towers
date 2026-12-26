#!/usr/bin/env sh
# Set up Towers as an app in your menu. Needs node, npm, Python 3.11+ and electron
# (Arch: sudo pacman -S nodejs npm python electron). Nothing is installed system-wide.
set -e
cd "$(dirname "$(readlink -f "$0")")"
GAME=$(pwd)
command -v electron >/dev/null || { echo "Install electron first (Arch: sudo pacman -S electron)"; exit 1; }
npm ci --ignore-scripts
npx --no-install vite build
[ -x ../.venv/bin/python ] || python3 -m venv ../.venv
../.venv/bin/pip install -q -e '..[network]'
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$APPS"
cat > "$APPS/towers.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Towers
Comment=Medieval battles between AI generals
Exec="$GAME/towers-app.sh"
Icon=$GAME/desktop/towers.svg
Categories=Game;StrategyGame;
Terminal=false
DESKTOP
echo "Done. Towers is in your app menu."
