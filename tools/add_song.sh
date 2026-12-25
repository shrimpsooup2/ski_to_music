#!/bin/sh
# tools/add_song.sh <shiawase.mp3>    puts the song where the level expects it: cut to start exactly on the first beat, peaks tamed
cd_to=$(dirname "$0")/..; ffmpeg -y -loglevel error -ss 0.082 -i "$1" -map 0:a -af "volume=-3.5dB,alimiter=limit=0.89:level=false" -ar 44100 -c:a libvorbis -q:a 5 "$cd_to/assets/audio/shiawase.ogg" && echo "done: open the project in Godot once so it gets imported"
