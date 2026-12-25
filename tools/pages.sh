#!/bin/sh
# tools/pages.sh [push]    builds the public version of the last commit into the branch gh-pages, for GitHub Pages.
# It is made from a clean copy of the repo, so what git ignores (the song shiawase, which is not ours to give away) cannot slip in. A level without its song is left out too.
set -e; cd "$(dirname "$0")/.."; repo=$PWD; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git clone -q --depth 1 "file://$repo" "$tmp/src"; cd "$tmp/src"
python3 - <<'P'
import json, os
ids = json.load(open('levels/main.json')); path = lambda i: json.load(open('levels/%s.json' % i)).get('music', '').replace('res://', '')
keep = [i for i in ids if os.path.exists(path(i))]; print('levels:', ', '.join(keep), '| left out, no song:', ', '.join(i for i in ids if i not in keep) or 'none')
json.dump(keep, open('levels/main.json', 'w'))
for i in ids:
    if i not in keep: os.remove('levels/%s.json' % i)
P
timeout 100 godot --headless --import >"$tmp/import.log" 2>&1 || true
sh tools/build_web.sh >/dev/null; if grep -aq 'shiawase\.ogg-' build/site/game.bin; then echo "a song that is not ours is in there, stopping"; exit 1; fi
mkdir "$tmp/out"; cp -r build/site/. "$tmp/out/"; touch "$tmp/out/.nojekyll"; cd "$tmp/out"
git init -q -b gh-pages; git add -A; git -c user.name="$(git -C "$repo" log -1 --format=%an)" -c user.email="$(git -C "$repo" log -1 --format=%ae)" commit -q -m "The game, built from $(git -C "$repo" rev-parse --short HEAD)"
git -C "$repo" fetch -q "$tmp/out" +gh-pages:gh-pages; echo "branch gh-pages: $(du -sm --exclude=.git . | cut -f1) MB"
[ "$1" = push ] && git -C "$repo" push -f origin gh-pages 2>&1 | tail -1 || echo "not pushed. tools/pages.sh push does that"
