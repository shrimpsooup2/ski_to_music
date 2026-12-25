#!/bin/sh
# tools/shots.sh <gl|vk> <WxH> <args for shots.gd...>
cd "$(dirname "$0")/.."; [ "$1" = gl ] && R="--rendering-method gl_compatibility --rendering-driver opengl3" || R="--rendering-method forward_plus --rendering-driver vulkan"
sz=$2; shift 2; timeout 150 xvfb-run -a -s "-screen 0 1280x720x24" godot $R --audio-driver Dummy --resolution $sz --fixed-fps 30 -s tools/shots.gd -- "$@" 2>&1 | grep -A2 -E "SCRIPT|SHADER|rror:" | sort | uniq -c | sort -rn | head -8
