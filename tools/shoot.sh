#!/bin/sh
# tools/shoot.sh <out_dir> <gl|vk> <from_beat> <to_beat> [fps] [WxH]   renders an autopilot run to png frames
cd "$(dirname "$0")/.."; mkdir -p "$1"; rm -f "$1"/f*.png
[ "$2" = gl ] && R="--rendering-method gl_compatibility --rendering-driver opengl3" || R="--rendering-method forward_plus --rendering-driver vulkan"
timeout 280 xvfb-run -a -s "-screen 0 1280x720x24" godot $R --resolution ${6:-960x540} --fixed-fps ${5:-30} --write-movie "$1/f.png" -- bot from=$3 to=$4 >"$1/log.txt" 2>&1
ls "$1" | grep -c png; grep -E "SCRIPT|rror" "$1/log.txt" | sort | uniq -c | head -5
