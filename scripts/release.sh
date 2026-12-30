#!/usr/bin/env bash
# Release Towers: scripts/release.sh 0.2.0
# Write docs/RELEASE_NOTES.md first ("## New in 0.2.0"). This sets the version, runs the checks, commits, tags and pushes.
# GitHub then builds the Android app and the Linux download, tests them and publishes the release (.github/workflows/release.yml).
#   --check   everything except the commit, tag and push
set -eu
cd -- "$(dirname "$(readlink -f -- "$0")")/.."
fail() { echo "Towers: $1" >&2; exit 1; }
v=${1-}; check=${2-}
[[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Usage: scripts/release.sh 0.2.0 [--check]'
preset=fight/export_presets.cfg
grep -Fxq "## New in $v" docs/RELEASE_NOTES.md || fail "docs/RELEASE_NOTES.md has no line \"## New in $v\"."
git fetch -q origin main --tags
! git rev-parse -q --verify "refs/tags/v$v" >/dev/null || fail "v$v is already released."
if [[ $check != --check ]]; then
    [[ -z $(git status --porcelain) ]] || fail 'Commit your changes first.'
    [[ $(git rev-parse HEAD) == $(git rev-parse origin/main) ]] || fail 'This is not what is on main. Pull or push first.'
fi

# Android refuses an update whose code is not higher than the last release's
last=$(git describe --tags --abbrev=0 --match 'v*' origin/main)
was=$(git show "$last:$preset" | sed -n 's/^version\/code=//p')
sed -i "s|^version/code=.*|version/code=$((was + 1))|; s|^version/name=.*|version/name=\"$v\"|" "$preset"
sed -i "s|^config/version=.*|config/version=\"$v\"|" fight/project.godot
echo "Towers $v, Android code $((was + 1)) (after $last, code $was)"

py=.venv/bin/python; [[ -x $py ]] || py=$(git worktree list --porcelain | sed -n '1s/^worktree //p')/.venv/bin/python
godot --headless --path fight --import >/dev/null 2>&1
TOWERS_NO_MODELS=1 XDG_DATA_HOME=$(mktemp -d) "$py" -m unittest discover -s tests 2>&1 | tail -n 3 | grep -q '^OK' || fail 'The Python tests fail.'
scripts/reference.sh || fail 'A reference battle ended differently.'

[[ $check != --check ]] || { echo 'Checks pass. Nothing committed.'; exit 0; }
if ! git diff --quiet; then git commit -qam "Towers $v"; fi
git tag "v$v"
git push -q origin HEAD:main "v$v"
echo "Pushed v$v. Follow the build: gh run watch \$(gh run list --workflow=Release -L1 --json databaseId --jq '.[0].databaseId')"
