#!/bin/sh
# Every class against every boss with ordinary reactions, 12 at a time, then a table.
# usage: ./bosses.sh NEW_OUTDIR ["kind.level ..."] ["class ..."] ["difficulty ..."] ["seed ..."]
[ -n "$1" ] || { echo "usage: ./bosses.sh NEW_OUTDIR [bosses] [classes] [difficulties] [seeds]"; exit 1; }
[ -e "$1" ] && { echo "$1 already exists; give a new folder"; exit 1; }
mkdir -p "$1" || exit 1
export GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}" OUT="$1"
for b in ${2:-toll.6 double.10 magister.14 orsane.16 tide.16}; do for c in ${3:-knight reaver ranger pyromancer stormfrost warpriest nightblade captain}; do for d in ${4:-1}; do for s in ${5:-1}; do
  echo "${b%.*}.$c.${b#*.}.$d.$s"; done; done; done; done |
  xargs -P 12 -I{} sh -c 'timeout -k 5 80 "$GODOT" --path . --headless --fixed-fps 20 -- --play=boss "--case={}" "--out=$OUT" > "$OUT/{}.log" 2>&1'
grep -l "SCRIPT ERROR" "$OUT"/*.log
cat "$OUT"/*.log | perl -ne 'if (/^BOSS (\S+) (\S+) (\S+) secs (\d+) phase (\d+).*hp (-?\d+)% boss (\d+)%/) { for $k ("$1 all", "all $2") { $n{$k}++; $w{$k}++ if $3 eq "WON"; $x{$k}++ if $3 eq "timeout"; $s{$k}+=$4; $p{$k}+=$5; $b{$k}+=$7; } }
  END { printf "%-20s %6s %6s %5s %6s %6s\n", qw(who won stall secs phase boss%); for (sort keys %n) { printf "%-20s %3d/%-3d %4d %5d %6.1f %6d\n", $_, $w{$_}, $n{$_}, $x{$_}, $s{$_}/$n{$_}, $p{$_}/$n{$_}, $b{$_}/$n{$_}; } }'
