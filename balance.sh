#!/bin/sh
# Solo sieges for every class, 12 at a time, then a table of averages.
# usage: ./balance.sh NEW_OUTDIR ["TYPE.BAND.LEVEL.MEN ..."] ["class ..."] ["world ..."]
[ -n "$1" ] || { echo "usage: ./balance.sh NEW_OUTDIR [fights] [classes] [worlds]"; exit 1; }
[ -e "$1" ] && { echo "$1 already exists; give a new folder"; exit 1; }
mkdir -p "$1" || exit 1
export GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}" OUT="$1"
FIGHTS="${2:-0.4.5.154 1.8.10.330 2.14.16.640}"
CLASSES="${3:-knight reaver ranger pyromancer stormfrost warpriest nightblade captain}"
WORLDS="${4:-0 1 2 3}"
for a in $FIGHTS; do for c in $CLASSES; do for s in $WORLDS; do echo "$a.$c.$s"; done; done; done |
  xargs -P 12 -I{} sh -c 'timeout 85 "$GODOT" --path . --headless --fixed-fps 20 -- --play=raid "--case={}" "--out=$OUT" > "$OUT/{}.log" 2>&1'
grep -l "SCRIPT ERROR" "$OUT"/*.log
cat "$OUT"/*.log | perl -ne '
  if (/^RESULT (\S+) (\d)\S+ (\S+) secs (\d+) kills (\d+) took (\d+) hp (\d+) armor (\d+) dry (\d+)% left (\d+)/) {
    $k = "$2 $1"; $n{$k}++; $w{$k}++ if $3 eq "WON"; $x{$k}++ if $3 eq "timeout";
    @v = ($4, $5, $6, $7, $8, $9, $10); $a{$k}[$_] += $v[$_] for 0..6;
  }
  END {
    printf "%-14s %5s %5s %5s %5s %6s %5s %5s %5s %5s\n", qw(type_class won stall secs kills hurt/s hp armor nomana% foes%);
    for $k (sort keys %n) {
      $c = $n{$k}; @m = map { $_ / $c } @{$a{$k}};
      printf "%-14s %3d/%d %5d %5d %5.1f %6.1f %5d %5d %5d %5d\n", $k, $w{$k}, $c, $x{$k}, $m[0], $m[1], $m[2] / ($m[0] || 1), @m[3..6];
    }
  }'
