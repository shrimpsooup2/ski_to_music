#!/bin/sh
# script + shader errors only, unique, with locations
cd "$(dirname "$0")/.." && godot --headless --import >/tmp/_i.log 2>&1; timeout ${1:-40} godot --headless --quit-after ${2:-40} 2>&1 | grep -A1 -E "ERROR|rror:" | grep -vE "^--|Could not (resolve|parse)" | paste - - | grep -vE "resolve|global class|leaked|still in use" | sort -u | cut -c1-260 | head -${3:-14}
