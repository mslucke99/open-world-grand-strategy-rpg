#!/bin/sh
# Scripted play with screenshots. usage: ./playtest.sh OUTDIR scenario...   (towns melee mage bow explore people newways)
# Without a window: battle-TYPE.SIDE.LEVEL.BAND.CLASS and raid-TYPE.BAND.LEVEL.MEN.CLASS, played as fast as the machine allows.
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
OUT="$1"; I=0; shift; mkdir -p "$OUT"
BAD=$(timeout -k 3 30 "$GODOT" --headless --path . -- --test=compile 2>&1 | grep -A1 "Parse Error\|SCRIPT ERROR\|^FAILED") && { echo "$BAD"; exit 1; }
for t in "$@"; do
  case $t in hope*.fast|battle*|boss-*|raid-*|oldfight*|tactics*|wits*) V="--headless --fixed-fps 20";; surveys*|soak*|boss*|deeds|theloop|wake|raid*|cav|oldsave*|people-h*|hire|bars) V="--headless";; *) V="--resolution 1600x900";; esac
  N=$(echo "$t" | tr '/:\\' '___')
  timeout -k 5 85 "$GODOT" --path . $V -- ${SLOW:+--slow} --play=${t%%-*} "--case=${t#*-}" "--out=$OUT" > "$OUT/$N.log" 2>&1 &
  I=$((I + 1)); [ $((I % 6)) -eq 0 ] && wait # six games at once is plenty
done
wait
for t in "$@"; do echo "== $t"; grep -v "^Godot Engine\|^Vulkan\|^$" "$OUT/$(echo "$t" | tr '/:\\' '___').log" | head -${LINES_MAX:-45}; done
