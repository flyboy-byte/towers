#!/usr/bin/env sh
# Run the fight trial (needs godot 4; Arch: sudo pacman -S godot)
cd "$(dirname "$(readlink -f "$0")")"
[ -d .godot ] || godot --headless --path . --import >/dev/null 2>&1
exec godot --path . "$@"
