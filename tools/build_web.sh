#!/bin/sh
# exports the game and packs it into build/site (every file under 32 MB)
set -e; cd "$(dirname "$0")/.."; mkdir -p build/web build/site; touch build/.gdignore
godot --headless --export-release Web build/web/index.html >/tmp/export.log 2>&1 || { cat /tmp/export.log; exit 1; }
cp build/web/index.js build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/site/; cp build/web/index.pck build/site/game.bin
cp web/poster.jpg build/site/; cp assets/fonts/Outfit.ttf build/site/outfit.ttf
gzip -6 -n -c build/web/index.wasm > build/site/engine.wasm.gz
sed -e "s/SIZE_ENGINE/$(stat -c%s build/site/engine.wasm.gz)/; s/SIZE_GAME/$(stat -c%s build/site/game.bin)/; s/args: ARGS/args: []/" web/index.html > build/site/index.html
ls -la build/site
