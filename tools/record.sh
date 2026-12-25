#!/bin/bash
# tools/record.sh <out.mp4> [WxH] [fps] [fast]     films the autopilot's run, sound included. LEVEL=shiawase in front films another level. Works without a graphics card (slowly).
# Renders in pieces that are cut on slam landings, where a white frame hides the join. Interrupted? Run it again: finished pieces are kept.
cd "$(dirname "$0")/.."; out=$(realpath -m "$1"); level=${LEVEL:-black_snow}; size=${2:-960x540}; fps=${3:-30}; fast=$4; tmp="${out%.mp4}_parts"; mkdir -p "$tmp"
g() { xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --rendering-driver opengl3 "$@" 2>&1 | grep -E "rror" ; }
piece() { [ -f "$tmp/$1.ok" ] || { LP_NUM_THREADS=1 g --audio-driver Dummy --resolution $size --fixed-fps $fps -s tools/record.gd -- level=main/$level out="$tmp/$1.mp4" size=$size fps=$fps a=$2 b=$3 $fast > "$tmp/$1.log"; grep -q "rror: frames" "$tmp/$1.log" && touch "$tmp/$1.ok"; }; }
sound() { [ -f "$tmp/sound.ok" ] || { g --resolution 128x72 --fixed-fps 60 --write-movie "$tmp/sound.avi" -s tools/record.gd -- level=main/$level fps=60 > "$tmp/sound.log"; lead=$(sed -n "s/.*rror: lead //p" "$tmp/sound.log"); ffmpeg -y -loglevel error -i "$tmp/sound.avi" -ss $(python3 -c "print(${lead:-0}/60)") -vn "$tmp/sound.wav" && rm "$tmp/sound.avi" && touch "$tmp/sound.ok"; }; }
export -f g piece sound; export tmp size fps fast level
[ "$3" = sound ] && { sound; exit; }
a=0; i=10; jobs=""
for b in $(python3 - $fps $level <<'P'
import json, sys
L = json.load(open(f'levels/{sys.argv[2]}.json')); f = int(sys.argv[1]); spb = 60 / L['bpm']; last = -99
for b, k in L['do']:
    t = b + (.4 if k == 'slam' else 0)
    if k == 'slam' and t - last > 24: print(int((2.6 + t * spb) * f) + 1); last = t
print(999999)
P
); do jobs="$jobs piece $i $a $((b-1));"; a=$b; i=$((i+1)); done
{ echo sound; echo "$jobs" | tr ';' '\n' | sed 's/^ *//' | grep piece; } | xargs -P 4 -I{} bash -c '{}'
for p in "$tmp"/1*.mp4 "$tmp"/2*.mp4; do [ -f "$p" ] && echo "file '$p'"; done > "$tmp/list.txt"
ffmpeg -y -loglevel error -f concat -safe 0 -i "$tmp/list.txt" -i "$tmp/sound.wav" -c:v copy -c:a aac -b:a 192k -shortest -movflags +faststart "$out"; grep -h blank "$tmp"/*.log; ls -la "$out"
