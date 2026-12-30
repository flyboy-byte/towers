#!/usr/bin/env bash
# Fight the reference battles in CLAUDE.md side by side and compare. Exit 1 if one ends differently.
#   scripts/reference.sh                     the checkout, with godot from PATH
#   scripts/reference.sh /path/to/towers     a built game
#   ONLY=none scripts/reference.sh           one row (none, --map=keep or --first-crossing)
set -u
cd -- "$(dirname "$(readlink -f -- "$0")")/.."
tmp=$(mktemp -d); trap 'rm -rf -- "$tmp"' EXIT
if (( $# )); then run=("$1"); else run=("${GODOT:-godot}" --path fight); fi
fail=0; names=(); pids=()
while IFS='|' read -r _ flag want _; do
    want=$(sed 's/^ *`//; s/` *$//' <<<"$want"); flag=$(sed 's/`//g; s/, no army files//; s/^ *//; s/ *$//' <<<"$flag")
    [[ -z ${ONLY-} || $ONLY == "$flag" ]] || continue
    armies=(res://armies/wall.json res://armies/hammer.json); extra=()
    [[ $flag == none ]] || extra=("$flag")
    [[ $flag != --first-crossing ]] || armies=()
    n=${#names[@]}; names+=("$flag"); printf '%s\n' "RESULT $want" > "$tmp/$n.want"; mkdir "$tmp/$n"
    TOWERS_NO_MODELS=1 XDG_DATA_HOME=$tmp/$n timeout 900 "${run[@]}" --headless --fixed-fps 30 -- \
        --quick --seed=7 "${extra[@]}" "${armies[@]}" > "$tmp/$n.out" 2>&1 &
    pids+=($!)
done < <(grep -E '^\| (none|`--)[^|]*\| `.* wins ' CLAUDE.md)
(( ${#names[@]} )) || { echo 'No reference battles found in CLAUDE.md.' >&2; exit 1; }
for n in "${!names[@]}"; do
    wait "${pids[$n]}"
    got=$(grep -m1 '^RESULT' "$tmp/$n.out" || :)
    if [[ $got == "$(cat "$tmp/$n.want")" ]]; then echo "same      ${names[$n]}: $got"
    else fail=1; echo "DIFFERENT ${names[$n]}"; echo "  wanted $(cat "$tmp/$n.want")"; echo "  got    ${got:-nothing}"; [[ -n $got ]] || tail -n 5 "$tmp/$n.out"; fi
done
exit $fail
