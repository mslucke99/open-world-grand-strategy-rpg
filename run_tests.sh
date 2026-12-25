#!/bin/sh
# Headless checks, up to 12 side by side. usage: ./run_tests.sh [test ...]   e.g. ./run_tests.sh loop sim:0/12
# With no arguments it runs everything, including every seed of the war balance checks (a few minutes).
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
export GODOT OUT=$(mktemp -d)
"$GODOT" --headless --path . --import 2>&1 | grep -A3 "SCRIPT ERROR\|Parse Error"
if [ $# -eq 0 ]; then
  set -- loop compile fit rumor campaign logistics patrols:0/9
  for i in 0 1 2 3 4 5 6 7 8 9 10 11; do set -- "$@" sim:$i/12; done
  for i in 0 1 2 3 4 5 6 7; do set -- "$@" sway:$i/8 hero:$i/8; done
fi
printf '%s\n' "$@" | xargs -P 12 -I{} sh -c 'timeout 90 "$GODOT" --headless --path . -- --test={} > "$OUT/$(echo {} | tr ":/" "__")" 2>&1 || echo "FAILED OR TIMED OUT" >> "$OUT/$(echo {} | tr ":/" "__")"'
for f in "$OUT"/*; do echo "== $(basename $f)"; grep -v "^Godot Engine\|^$" "$f"; done
