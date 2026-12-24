#!/bin/sh
# Headless checks, run side by side. usage: ./run_tests.sh [test ...]   e.g. ./run_tests.sh loop sim:0/6
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
OUT=$(mktemp -d)
"$GODOT" --headless --path . --import 2>&1 | grep -A3 "SCRIPT ERROR\|Parse Error"
[ $# -eq 0 ] && set -- loop compile fit rumor sway:0/3 sway:1/3 sway:2/3 sim:0/6 sim:1/6 sim:2/6 sim:3/6 sim:4/6 sim:5/6 hero:0/4 hero:1/4 hero:2/4 hero:3/4
for t in "$@"; do
  timeout 90 "$GODOT" --headless --path . -- --test=$t > "$OUT/$(echo $t | tr ':/' '__')" 2>&1 &
done
wait
for f in "$OUT"/*; do echo "== $(basename $f)"; grep -v "^Godot Engine\|^$" "$f"; done
