#!/usr/bin/env bash
# Start the Godot fight and its local war room.
set -u

desktop=false
if [[ ${1-} == --desktop ]]; then
    desktop=true
    shift
fi

room=
game=
stop_children() {
    local pid
    for pid in "$game" "$room"; do
        if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || :; fi
    done
    for pid in "$game" "$room"; do
        if [[ -n $pid ]]; then wait "$pid" 2>/dev/null || :; fi
    done
    room=''
    game=''
}

fail() {
    local message=$1 details=${2-}
    if [[ -s $details ]]; then
        message+=$'\n\n'$(tail -n 12 -- "$details")
    fi
    stop_children
    printf 'Towers: %s\n' "$message" >&2
    if $desktop; then
        if [[ -t 0 ]]; then
            read -r -p 'Press Enter to close. ' || :
        elif command -v zenity >/dev/null && zenity --error --title=Towers --no-markup --text="$message"; then :
        elif command -v kdialog >/dev/null && kdialog --title Towers --error "$message"; then :
        elif command -v xmessage >/dev/null && xmessage -center "$message"; then :
        elif command -v notify-send >/dev/null; then notify-send --urgency=critical Towers "$message" || :
        fi
    fi
    exit 1
}

if [[ ${1-} == --help || ${1-} == -h ]]; then
    printf '%s\n' 'Usage: towers [--lan] [--same] [--credits N] [--realm [2|3|4]] [--resume] [Godot fight options or two army files]'
    exit 0
fi

# The installer records its checkout in the command. Direct runs use this script's path.
checkout=${TOWERS_CHECKOUT:-$(dirname "$(readlink -f -- "$0")")/..}
cd -- "$checkout" 2>/dev/null && [[ -f fight/project.godot && -f pyproject.toml ]] ||
    fail 'The checkout is missing. Run fight/install.sh from its current location.'
checkout=$PWD
venv=${TOWERS_VENV:-"$checkout/.venv"}
py=$venv/bin/python

godot=
for candidate in godot4 godot; do
    if command -v "$candidate" >/dev/null && [[ $("$candidate" --version 2>/dev/null) == 4.* ]]; then
        godot=$candidate
        break
    fi
done
[[ -n $godot ]] || fail 'Godot 4 is required. Install Godot 4 from your distro or godotengine.org and put godot4 or godot on PATH. On Arch, install the godot package.'

prepare_python() {
    if [[ ! -x $py ]]; then
        if ! command -v python3 >/dev/null || ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))'; then
            printf '%s\n' 'Python 3.11 or newer is required. Install python3 (python on Arch).' >&2
            return 1
        fi
        python3 -m venv "$venv" ||
            { printf '%s\n' 'Install venv support for your Python version (python3-venv on Debian or Ubuntu).' >&2; return 1; }
    fi
    "$py" -c 'import sys; sys.exit(sys.version_info < (3, 11))' ||
        { printf '%s\n' 'The Towers environment needs Python 3.11 or newer. Recreate it with a supported Python.' >&2; return 1; }
    "$py" - "$checkout/pyproject.toml" <<'PY'
import subprocess
import sys
import tomllib

with open(sys.argv[1], "rb") as source:
    requirements = tomllib.load(source)["project"]["optional-dependencies"]["network"]
subprocess.check_call([sys.executable, "-m", "pip", "--disable-pip-version-check", "install", *requirements])
PY
}

if [[ ${1-} == --prepare ]]; then
    prepare_python || fail 'Could not install the Python packages for the war room. See the pip output above.'
    exit 0
fi

room_args=()
game_args=()
mode=(--fight)
lan=false
offline=false
while (( $# )); do
    case "$1" in
        --lan) lan=true; room_args+=(--lan) ;;
        --same) room_args+=(--same) ;;
        --credits)
            if [[ ! ${2-} =~ ^[0-9]{3,4}$ ]] || (( 10#$2 < 200 || 10#$2 > 2000 )); then
                fail 'Use --credits with a whole number from 200 to 2000.'
            fi
            room_args+=(--credits "$2")
            shift ;;
        --realm)
            lords=4
            case "${2-}" in
                [234]) lords=$2; shift ;;
                -*|'') ;;
                *) fail 'Use --realm with 2, 3, or 4 lords.' ;;
            esac
            mode=(--realm "$lords") ;;
        --resume) mode=(--realm 4 --resume) ;;      # the saved war knows how many lords it has
        --) game_args+=("${@:2}"); break ;;
        *) game_args+=("$1") ;;
    esac
    shift
done
for arg in "${game_args[@]}"; do
    if [[ $arg == *.json ]]; then offline=true; break; fi
done

tmp=$(mktemp -d) || fail 'Could not create a temporary folder for startup messages.'
cleanup() {
    stop_children
    # This directory contains only startup messages created by this launch.
    rm -f -- "$tmp/godot" "$tmp/room" "$tmp/python"
    rmdir -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if ! $offline && ! "$py" -c 'import mcp, httpx, uvicorn' 2>/dev/null; then
    prepare_python >"$tmp/python" 2>&1 || fail 'Could not prepare the Python war room. Run fight/install.sh for setup.' "$tmp/python"
fi

"$godot" --headless --path "$checkout/fight" --import >"$tmp/godot" 2>&1 &
game=$!
wait "$game" || { game=; fail 'Godot could not import the fight project. Check the Godot version and project folder.' "$tmp/godot"; }
game=
: > "$tmp/godot"

if ! $offline; then
    bind=127.0.0.1
    if $lan; then bind=0.0.0.0; fi
    port=$("$py" - "${TOWERS_PORT:-8020}" "$bind" <<'PY'
import errno
import socket
import sys

try:
    preferred = int(sys.argv[1])
    if not 1 <= preferred <= 65535:
        raise ValueError
except ValueError:
    sys.exit("TOWERS_PORT must be a whole number from 1 to 65535.")

with socket.socket() as listener:
    listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        listener.bind((sys.argv[2], preferred))
    except OSError as error:
        if error.errno != errno.EADDRINUSE:
            raise
        listener.bind((sys.argv[2], 0))
    print(listener.getsockname()[1])
PY
    ) || fail 'Could not choose a war room port. Check TOWERS_PORT and your network settings.'
    if $desktop && [[ ! -t 1 ]]; then
        "$py" -m arena.warroom "${mode[@]}" "${room_args[@]}" --port "$port" >/dev/null 2>"$tmp/room" &
    else
        "$py" -m arena.warroom "${mode[@]}" "${room_args[@]}" --port "$port" 2>"$tmp/room" &
    fi
    room=$!
    if ! "$py" - "$port" "$room" <<'PY'
from http.client import HTTPConnection
import os
import sys
import time

port, room = map(int, sys.argv[1:])
deadline = time.monotonic() + 10
while time.monotonic() < deadline:
    try:
        os.kill(room, 0)
    except ProcessLookupError:
        break
    probe = HTTPConnection("127.0.0.1", port, timeout=0.25)
    try:
        probe.request("GET", "/api/seat/observe")
        if probe.getresponse().status == 401:
            sys.exit(0)
    except OSError:
        pass
    finally:
        probe.close()
    time.sleep(0.1)
sys.exit(1)
PY
    then
        fail "The war room did not start on port $port." "$tmp/room"
    fi
    game_args+=("--war=http://127.0.0.1:$port")
    if [[ ${mode[0]} == --realm ]]; then game_args+=(--realm); fi
fi

if $desktop; then
    "$godot" --path "$checkout/fight" -- "${game_args[@]}" >"$tmp/godot" 2>&1 &
else
    "$godot" --path "$checkout/fight" -- "${game_args[@]}" &
fi
game=$!
status=0
if [[ -n $room ]]; then
    wait -n "$room" "$game" || status=$?
    if ! kill -0 "$room" 2>/dev/null; then
        room=
        fail 'The war room stopped while the game was running.' "$tmp/room"
    fi
    # A child may have exited before wait -n started watching it.
    if (( status == 127 )); then wait "$game"; status=$?; fi
else
    wait "$game" || status=$?
fi
game=
(( status == 0 )) || fail "Godot exited with status $status. Check the Godot output and your graphics setup." "$tmp/godot"
