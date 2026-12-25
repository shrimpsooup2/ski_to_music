#!/bin/sh
# packs build/site (made by tools/build_web.sh) into build/ski_to_music_web.zip, the way itch.io wants a browser game: index.html at the top
set -e; cd "$(dirname "$0")/.."; [ -f build/site/index.html ] || { echo "run tools/build_web.sh first"; exit 1; }
rm -f build/ski_to_music_web.zip; (cd build/site; zip -q -9 -X -r ../ski_to_music_web.zip . -x '.*')
big=$(find build/site -type f -size +200M | wc -l); all=$(du -sm build/site | cut -f1); n=$(find build/site -type f | wc -l)
[ "$big" = 0 ] && [ "$all" -le 500 ] && [ "$n" -le 1000 ] || { echo "too big for itch.io: $n files, $all MB"; exit 1; }
echo "build/ski_to_music_web.zip: $n files, $all MB unpacked"
if grep -aq 'shiawase\.ogg-' build/site/game.bin; then echo "it contains the song shiawase. only put it in public with permission for that song"; fi
