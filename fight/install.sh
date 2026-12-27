#!/usr/bin/env bash
# Install the Godot fight for this user, using this checkout for the game files.
set -eu
checkout=$(cd -- "$(dirname "$(readlink -f -- "$0")")/.." && pwd)
data_home=${XDG_DATA_HOME:-"$HOME/.local/share"}
bin=$HOME/.local/bin/towers
entry=$data_home/applications/towers-fight.desktop
icon=$data_home/icons/hicolor/scalable/apps/towers-fight.svg
venv=$data_home/towers-fight
marker='Installed by fight/install.sh (Towers)'

fail() { printf 'Towers: %s\n' "$1" >&2; exit 1; }
owned_file() { [[ -f $1 && ! -L $1 ]] && grep -Fxq -- "$2" "$1"; }
owned_venv() { [[ -d $venv && ! -L $venv && -f $venv/.towers-fight ]]; }

case "${1-}" in
    --remove)
        [[ $# == 1 ]] || fail 'Usage: fight/install.sh [--remove]'
        if owned_file "$bin" "# $marker"; then rm -- "$bin"; fi
        if owned_file "$entry" "# $marker"; then rm -- "$entry"; fi
        if owned_file "$icon" "<!-- $marker -->"; then rm -- "$icon"; fi
        if owned_venv; then rm -rf -- "$venv"; fi
        printf '%s\n' 'Removed the managed Towers menu entry, command, icon and Python environment.'
        exit 0 ;;
    --help|-h) printf '%s\n' 'Usage: fight/install.sh [--remove]'; exit 0 ;;
    '') ;;
    *) fail 'Usage: fight/install.sh [--remove]' ;;
esac

for path in "$bin" "$entry" "$icon" "$venv"; do
    if [[ ! -e $path && ! -L $path ]]; then continue; fi
    case "$path" in
        "$icon") owned_file "$path" "<!-- $marker -->" || fail "Already exists: $path. Move it aside to install Towers." ;;
        "$venv") owned_venv || fail "Already exists: $path. Move it aside to install Towers." ;;
        *) owned_file "$path" "# $marker" || fail "Already exists: $path. Move it aside to install Towers." ;;
    esac
done

if [[ ! -d $venv ]]; then
    mkdir -p -- "$data_home"
    mkdir -- "$venv"
    touch -- "$venv/.towers-fight"
fi
TOWERS_CHECKOUT=$checkout TOWERS_VENV=$venv "$checkout/fight/run.sh" --prepare

mkdir -p -- "$(dirname -- "$bin")" "$(dirname -- "$entry")" "$(dirname -- "$icon")"
# Keep the launcher available to explain startup errors even if the checkout is moved.
staged_bin=$(mktemp -- "$bin.XXXXXX")
trap 'rm -f -- "$staged_bin"' EXIT
{
    head -n 1 "$checkout/fight/run.sh"
    printf '# %s\nTOWERS_CHECKOUT=%q\nTOWERS_VENV=%q\n' "$marker" "$checkout" "$venv"
    tail -n +2 "$checkout/fight/run.sh"
} > "$staged_bin"
chmod 755 -- "$staged_bin"
mv -fT -- "$staged_bin" "$bin"
cp -- "$checkout/fight/towers.svg" "$icon"

# Exec has its own quoting on top of desktop-file escaping.
exec_path=${bin//\\/\\\\}
exec_path=${exec_path//\"/\\\"}
exec_path=${exec_path//\$/\\\$}
exec_path=${exec_path//\`/\\\`}
exec_path=${exec_path//%/%%}
exec_path=${exec_path//\\/\\\\}
terminal=true
for dialog in zenity kdialog xmessage notify-send; do
    if command -v "$dialog" >/dev/null; then terminal=false; break; fi
done
cat > "$entry" <<DESKTOP
# $marker
[Desktop Entry]
Type=Application
Name=Towers
Comment=Command a medieval army
Exec="$exec_path" --desktop
Icon=towers-fight
Categories=Game;StrategyGame;
Terminal=$terminal
DESKTOP

printf 'Towers is in your app menu. Command: %s\n' "$bin"
