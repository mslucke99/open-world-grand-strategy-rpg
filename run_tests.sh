#!/bin/sh
# Headless checks, up to 12 side by side. usage: ./run_tests.sh [test ...]   e.g. ./run_tests.sh loop sim:0/12
# With no arguments it runs everything, including every seed of the war balance checks (a few minutes).
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
export GODOT OUT=$(mktemp -d)
"$GODOT" --headless --path . --import 2>&1 | grep -A3 "SCRIPT ERROR\|Parse Error"
if [ $# -eq 0 ]; then
  set -- loop compile fit rumor campaign logistics realms siege cost odds:0/3 odds:1/3 odds:2/3 patrols:0/9
  for i in 0 1 2 3 4 5 6 7 8 9 10 11; do set -- "$@" sim:$i/12; done
  for i in 0 1 2 3 4 5 6 7; do set -- "$@" sway:$i/8; done
  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do set -- "$@" hero:$i/16; done
  for i in 0 1 2 3 4 5; do set -- "$@" sound:$i/6; done
  set -- "$@" lines words bed renamed callers:0/9 callers:1/9 callers:2/9 callers:3/9 callers:4/9 callers:5/9 callers:6/9 callers:7/9 callers:8/9 kept:0/3 kept:1/3 kept:2/3 prefs parts alike closetrees crown country people crowns:0/2 crowns:1/2 courts:0/8 courts:1/8 courts:2/8 courts:3/8 courts:4/8 courts:5/8 courts:6/8 courts:7/8 deeper shore:0/2 shore:1/2 ages:0/2 ages:1/2 fair:0/4 fair:1/4 fair:2/4 fair:3/4 chamber ballot quarters guilds streams:0/3 streams:1/3 streams:2/3 locks houses:0/2 houses:1/2 loaf:0/4 loaf:1/4 loaf:2/4 loaf:3/4 market streetwar lanes:0/3 lanes:1/3 lanes:2/3 seats intrigue warden comrades ring charter keys summons digest strike dissent refusal relief growth calls accord founding:0/3 founding:1/3 founding:2/3 dispatch:0/12 dispatch:1/12 dispatch:2/12 dispatch:3/12 satchel:0/8 satchel:1/8 satchel:2/8 feint:0/2 feint:1/2 letters:0/24 letters:1/24 letters:2/24 menace:0/4 menace:1/4 menace:2/4 menace:3/4 campaigns:0/6 campaigns:1/6 campaigns:2/6 campaigns:3/6 campaigns:4/6 campaigns:5/6 layout:0/4 layout:1/4 layout:2/4 layout:3/4
  for i in 0 1 2 3 4 5 6 7 8; do set -- "$@" breach:$i/9 terms:$i/9; done
  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17; do set -- "$@" fates:$i/18; done
fi
printf '%s\n' "$@" | xargs -P 12 -I{} sh -c 'timeout -k 5 150 "$GODOT" --headless --path . -- --test={} > "$OUT/$(echo {} | tr ":/" "__")" 2>&1 || echo "FAILED OR TIMED OUT" >> "$OUT/$(echo {} | tr ":/" "__")"'
for f in "$OUT"/*; do echo "== $(basename $f)"; grep -v "^Godot Engine\|^$" "$f"; done
