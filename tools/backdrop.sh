#!/bin/sh
cd "$(dirname "$0")/.."; sz=$1; shift; mkdir -p "$1"
xvfb-run -a -s "-screen 0 1280x720x24" timeout 60 godot --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --resolution $sz --fixed-fps 30 -s tools/backdrop.gd -- "$@" 2>&1 | grep -A2 -E "ERROR|rror:" | head -12
