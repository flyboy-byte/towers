#!/usr/bin/env bash
# Keep the last build you enjoyed, so it can be played beside the newest one. Local only.
#   scripts/favorite.sh keep [commit]   this one (default: what is checked out here)
#   scripts/favorite.sh play [flags]    play the kept one
#   scripts/favorite.sh which
# It is the tag "favorite" and a checkout of it in ~/.local/share/towers-favorite. Codex's idea
# (docs/audit/2026-12-29-codex-proving-ground.md). Both share your camp and battle logs.
set -eu
cd -- "$(dirname "$(readlink -f -- "$0")")/.."
dir=${XDG_DATA_HOME:-$HOME/.local/share}/towers-favorite
case ${1:-which} in
    keep)
        git tag -f favorite "${2:-HEAD}" >/dev/null
        if [[ -e $dir/.git ]]; then git -C "$dir" checkout -q --detach favorite
        else git worktree add -q --detach "$dir" favorite; fi
        "${GODOT:-godot}" --headless --path "$dir/fight" --import >/dev/null 2>&1
        git log -1 --format='kept %h  %ad  %s' --date=format:'%d %b %H:%M' favorite ;;
    play)
        [[ -e $dir/fight ]] || { echo 'Nothing kept yet: scripts/favorite.sh keep' >&2; exit 1; }
        shift; exec "$dir/fight/run.sh" "$@" ;;
    which)
        git log -1 --format='%h  %ad  %s' --date=format:'%d %b %H:%M' favorite 2>/dev/null || echo 'Nothing kept yet.' ;;
    *) sed -n '2,8p' "$0"; exit 1 ;;
esac
