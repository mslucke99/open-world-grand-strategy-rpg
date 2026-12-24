#!/bin/sh
# Scripted play with screenshots. usage: ./playtest.sh OUTDIR scenario...   (towns melee mage bow explore)
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
OUT="$1"; shift; mkdir -p "$OUT"
for t in "$@"; do
  case $t in soak*|deeds|theloop|wake|raid*|cav) V="--headless";; *) V="--resolution 1600x900";; esac
  timeout 85 "$GODOT" --path . $V -- --play=${t%%-*} "--case=${t#*-}" "--out=$OUT" > "$OUT/$t.log" 2>&1 &
done
wait
for t in "$@"; do echo "== $t"; grep -v "^Godot Engine\|^Vulkan\|^$" "$OUT/$t.log" | head -${LINES_MAX:-45}; done
