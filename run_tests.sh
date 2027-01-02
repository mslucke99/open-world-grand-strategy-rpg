#!/bin/sh
# Headless checks. Ends with a list of what failed, and with 1 if anything did.
#   ./run_tests.sh              every check at its everyday length, in under three minutes
#   ./run_tests.sh long         every check at full length, every seed and every day: before a release, or after changing the balance
#   ./run_tests.sh fates houses        only these, everyday length
#   ./run_tests.sh long fates sim:0/12   only these, full length; name:0/12 is the first twelfth of one
# Starting Godot costs more than most checks do, so JOBS processes (14) start once each and take sections from a queue
# until it is empty. A section that runs for more than TEST_LIMIT seconds is stopped, and another process goes on.
GODOT="${GODOT:-$HOME/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe}"
T0=$(date +%s)
JOBS="${JOBS:-14}"
LONG=
if [ "$1" = long ]; then LONG=--long; shift; fi
export TEST_LIMIT="${TEST_LIMIT:-$([ -n "$LONG" ] && echo 400 || echo 150)}"
OUT=$(mktemp -d)
"$GODOT" --headless --path . --import 2>&1 | grep -A3 "SCRIPT ERROR\|Parse Error" > "$OUT/_import" || rm -f "$OUT/_import"
if [ $# -eq 0 ] && [ -z "$LONG" ]; then # the slow ones first
  set -- shapes powers old_tales:0/3 old_tales:1/3 old_tales:2/3 library callers:0/3 kethra sim:0/6 deeds
  set -- "$@" fates:3/5 breach callers:2/3 fates:0/5 rumor logistics half_storm policies:0/2 policies:1/2 eight_days
  set -- "$@" fates:1/5 campaigns fit fates:4/5 callers:1/3 companies manners sim:1/6 sim:2/6 sim:3/6 sim:4/6 sim:5/6 realms
  set -- "$@" old_saves ten_worlds banners capitals crowning loose_ends terms houses:0/2 kept layout:0/4 layout:3/4
  set -- "$@" letters odds fates:2/5 menace crowns fords ten_realms loaf dispatch between three_years houses:1/2 shore
  set -- "$@" words nights marks deeper chamber feint siege compile people ages almanac calls satchel ballot streams posts loop
  set -- "$@" fair founding summons market audio_assets accord lanes comrades relief skirts watch_reports post campaign greats eleven telling
  set -- "$@" seats quarters dissent guilds keys crown digest country refusal parts alike intrigue warden charter growth strike closetrees
  set -- "$@" tales_said cast_files listed lines bed renamed prefs locks ring streetwar
elif [ $# -eq 0 ]; then # the long ones first, so that no process is left with one at the end
  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do set -- "$@" hero:$i/16; done
  for i in 0 1 2 3 4 5 6 7 8; do set -- "$@" callers:$i/9; done
  for i in 0 1 2 3 4 5 6 7 8 9 10 11; do set -- "$@" sim:$i/12; done
  set -- "$@" sway:0/2 sway:1/2 story_soak:0/16 story_soak:1/16 story_soak:2/16 story_soak:3/16 story_soak:4/16 story_soak:5/16 story_soak:6/16 story_soak:7/16 story_soak:8/16 story_soak:9/16 story_soak:10/16 story_soak:11/16 story_soak:12/16 story_soak:13/16 story_soak:14/16 story_soak:15/16
  for i in 0 1 2 3 4 5; do set -- "$@" sound:$i/6; done
  set -- "$@" loop compile fit rumor campaign logistics realms siege cost odds:0/3 odds:1/3 odds:2/3 patrols:0/9
  set -- "$@" lines words bed renamed kept:0/3 kept:1/3 kept:2/3 prefs parts alike closetrees crown country people crowns:0/2 crowns:1/2 courts:0/8 courts:1/8 courts:2/8 courts:3/8 courts:4/8 courts:5/8 courts:6/8 courts:7/8 deeper shore:0/2 shore:1/2 ages:0/2 ages:1/2 fair:0/4 fair:1/4 fair:2/4 fair:3/4 chamber ballot quarters guilds streams:0/3 streams:1/3 streams:2/3 locks houses:0/2 houses:1/2 loaf:0/4 loaf:1/4 loaf:2/4 loaf:3/4 market streetwar lanes:0/3 lanes:1/3 lanes:2/3 seats intrigue warden comrades ring charter keys summons digest strike dissent refusal relief growth calls accord founding:0/3 founding:1/3 founding:2/3 dispatch:0/12 dispatch:1/12 dispatch:2/12 dispatch:3/12 dispatch:4/12 dispatch:5/12 dispatch:6/12 dispatch:7/12 dispatch:8/12 dispatch:9/12 dispatch:10/12 dispatch:11/12 satchel:0/8 satchel:1/8 satchel:2/8 feint:0/2 feint:1/2 letters:0/24 letters:1/24 letters:2/24 menace:0/4 menace:1/4 menace:2/4 menace:3/4 campaigns:0/6 campaigns:1/6 campaigns:2/6 campaigns:3/6 campaigns:4/6 campaigns:5/6 layout:0/4 layout:1/4 layout:2/4 layout:3/4
  for i in 0 1 2 3 4 5 6 7; do set -- "$@" ten_realms:$i/8 old_tales:$i/8; done
  for i in 0 1 2 3 4 5; do set -- "$@" eight_days:$i/6 banners:$i/6; done
  set -- "$@" policies:0/2 policies:1/2 capitals shapes powers library kethra deeds half_storm companies manners old_saves ten_worlds crowning loose_ends fords between three_years nights marks almanac posts audio_assets skirts watch_reports post greats eleven telling cast_files tales_said listed
  for i in 0 1 2 3 4 5 6 7 8; do set -- "$@" breach:$i/9 terms:$i/9; done
  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17; do set -- "$@" fates:$i/18; done
fi
Q=.godot/queue.$$ # inside the project, so that Godot and the shell give it the same name
mkdir -p $Q/todo $Q/taken $Q/log
n=1000 # four digits, so that they sort
for t in "$@"; do n=$((n+1)); printf '%s' "$t" > $Q/todo/$n; done

worker() { # a process that dies takes only the section in hand with it: another is started for the rest
  run=0
  while left=$(ls $Q/todo | wc -l); [ $left -gt 0 ]; do
    run=$((run+1))
    "$GODOT" --headless --path . -- --test=@$Q $LONG > $Q/log/$1.$run 2>&1
    printf '\n=== exit %s\n' $? >> $Q/log/$1.$run
    [ $(ls $Q/todo | wc -l) -lt $left ] || break # it took nothing, so the next would not either
  done
}
[ $JOBS -lt $# ] || JOBS=$#
for w in $(seq 1 $JOBS); do worker $w & done
wait

# File what was said under the sections' names. What was said between sections goes under "_between".
for log in $Q/log/*; do
  awk -v out="$OUT" '
    function file(s) { gsub(/[:\/]/, "_", s); return out "/" s }
    /^=== begin / { f = file($3); next }
    /^=== end /   { printf "" >> f; close(f); f = ""; next }
    /^=== exit /  { if (f != "") print "FAILED OR TIMED OUT" >> f; else if ($3 != 0) print "a process left with " $3 >> out "/_between"; f = ""; next }
    f != "" { print >> f; next }
    !/^Godot Engine|^$/ { print >> out "/_between" }
  ' "$log"
done
for f in $Q/todo/*; do [ -e "$f" ] && echo "FAILED: never run" >> "$OUT/$(tr ':/' '__' < $f)"; done
rm -rf $Q
awk 'FNR == 1 { n = FILENAME; sub(".*/", "", n); print "== " n } !/^Godot Engine|^$/' "$OUT"/* # one program for all of them: starting one costs a tenth of a second here

# A failed assert only prints, and Godot still ends with 0: so what was said is what counts.
bad=$(grep -l "SCRIPT ERROR\|Parse Error\|FAILED\|TIMED OUT\|a process left" "$OUT"/* | sed 's|.*/||')
echo
if [ -n "$bad" ]; then echo "FAILED:" $bad; exit 1; fi
echo "all $# passed in $(($(date +%s) - T0)) s"
