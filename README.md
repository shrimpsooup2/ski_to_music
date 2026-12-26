# ski to music

A rhythm game about going down a mountain. Realistic alps, anime impacts, one orange bean. Built with Godot 4.4.1.

**[Play it in the browser](https://shrimpsooup2.github.io/ski_to_music/)**, on a computer or a phone. Or open the folder in Godot 4.4 or newer and press F5.

Three levels: **black snow** (green, start here), **first tracks** (blue) and **shiawase** (black).

**One song is not in this repo.** The last level is made for "Shiawase" by Dion Timmer, which is a commercial release. Add your own copy (needs ffmpeg), then open the project again:

```
tools/add_song.sh path/to/shiawase.mp3
```

Without it that level runs in silence. The other two come with their music.

| Keys | |
| --- | --- |
| A D | turn |
| Shift + A D | turn harder |
| Space | jump (always lasts the same number of beats) |
| W A S D in the air | steer |
| Shift + W / S / A / D in the air | dive / float / drop diagonally |
| Space held + S in the air | double jump |
| Space held + W, A or D in the air | slam down, down-left, down-right |
| Esc, R, M, F | pause, start over, mute, softer flashes |
| Arrows or WASD, Enter or Space, Esc | menus (the mouse works too) |

On a phone or tablet, held sideways: the left thumb drags to turn (further out turns harder), the right thumb taps to jump. In the air, swipe down or to a side to slam, up to jump again, or hold to float. The pause button is in the top right corner. A keyboard takes over as soon as a key is pressed.

## How it stays on the beat

Distance down the hill is a function of song time (`scripts/track.gd`), so the course cannot drift off the music. Ramps are written as "land N beats later" and the launch speed is solved from that. Speed pads are part of the course's speed curve for the same reason.

## What is on the course

Logs, rocks, trees, crevasses, ramps, rollers, banners to slam under, speed pads. What makes one part of a song ride differently from the next is mostly the land they stand on:

| Land | What it does |
| --- | --- |
| `ledge` | a cliff. You leave it with just enough of a push to come down on the beat |
| `pipe` | the sides curl up. Hold a key to ride up there, let go and you swing across, always in the same number of beats, however high you were. With `side` it is a bank that carries you round a corner |
| `lean` | the slope tips over and pulls you to one side |
| `moguls` | a field of bumps, one row each beat |
| `deck` | a raised road on one side: a high way and a low way |
| `hole` | a crevasse across part of the piste. In a halfpipe that means riding the walls |

There is also a set of things that move: slalom gates, rails, rings that throw you on to the next one, walls of ice that only a slam breaks, and blocks and trees that come down in front of you on the beat. No level on the list uses them yet. `levels/new_moves.json` is a whole course of them, to ride it: `godot -- level=main/new_moves`.

How all of it behaves is in `scripts/track.gd` (the land) and `scripts/sim.gd`, how it looks is in `scripts/world.gd` and `scripts/things.gd`.

## Making a level

A level is one JSON file in `levels`, and `levels/main.json` lists the built-in ones in order. `id`, `title`, `artist`, `author` and `piste` (green, blue, red or black: how hard it is) say what it is, the rest is the course. `opening` is for songs that start quietly: how many beats the camera takes from the title to the ride. `black_snow.json`, `new_moves.json` and `shiawase.json` are written by the `tools/make_*.py` of the same name, where each line is a move on a beat; `first_tracks.json` is a shorter, easier one written by hand. Everything is `[beat, value]`: `speed`, `grade` (steepness), `width` (half width in metres), `center` (where the corridor goes), `walls` (forest, canyon, cave, ridge), `sections` (checkpoints, and the time of day and weather for that part) `energy` (how hard the world pumps) and `events` (kicker, gap, log, rock, tree, fin, arch, pillar, roll, pad, snowman, gate). `do` is what the autopilot presses, used to prove the level can be finished.

### From your own song

**make a map** on the title page (not in the browser version) turns an .mp3 into a level under yours. Pick the file, then how hard. The game listens for the tempo and the loud parts, writes a course, and has the autopilot ride it, taking out whatever it cannot get past. It works best with a steady beat, takes songs from half a minute to 8 minutes, and can need a few minutes for long songs on the harder pistes.

| piste | obstacles land on | about how much there is to do |
| --- | --- | --- |
| green | whole bars | a key or a thing to steer round every 6 s |
| blue | every 2 beats | every 3 s |
| red | every beat | every 1.2 s |
| black | every half beat | every 0.8 s |

Making the same song again at another difficulty adds a second level beside the first. `scripts/data/song.gd` does the listening, `mapper.gd` writes the course (`TIERS` is what a difficulty changes), `prover.gd` rides it and `maker.gd` puts it together.

## How the game is put together

```
main.tscn -> App ----- one Game at a time: a ride down one Level
              |
              +------- one Screen at a time, in front of it
```

`App` (`scripts/app.gd`) opens levels and shows pages. `Game` only knows how to ride the level it was given; it reports `play`, `pause`, `win` and so on, and the pages follow. Anything new has one place to go:

| To add | Where |
| --- | --- |
| a built-in level | a file in `levels`, its id in `levels/main.json` |
| a menu page | a `Screen` in `scripts/ui`, its name in `App.SCREENS` |
| something to wear | a line in `Gear.ITEMS` (`scripts/data/gear.gd`), for a new body shape also its mesh in `Figure`. A whole new slot also needs a line in `Skier.wear()` |
| a setting | a default in `Profile.FRESH`, a line in `settings_screen.gd`, its effect in `App.settle()` |
| a kind of obstacle | `Level.THINGS`, then `Track` (where it is), `SkiSim` (what it does), `Things` or `World` (how it looks), and `SkiBot` if the autopilot has to steer for it |
| editor tools | `scripts/ui/editor_screen.gd`. They change the level through `Draft`, which has undo, checks and saving |
| the level server | a `Host` in `scripts/data/online.gd`: browse, fetch, publish |

**Built:** the menus, main levels, progress, settings, customization, and the ground under the rest. **Not built yet:** the editor's tools (the page shows a level and rides from any beat), and the server.

Levels come from three places, main, yours and online, and all go through `Level.check()`, so a broken or hostile file is refused with a reason instead of crashing the game. Your own live in the user folder as `levels/<id>/level.json` with the song beside it. Online levels only name their song: song files are never sent or fetched, everybody adds their own copy to `songs` in the user folder. You can only publish a level you have finished yourself, and changing a course resets the record on it.

## Where things are

- `scripts/data`: levels, saves, gear, online. No nodes, no drawing.
- `scripts/ui`: every page. `ui.gd` is the look, `item.gd` one line of a menu, `screen.gd` what all pages share.
- `scripts/sim.gd`: all movement. Tuning constants are at the top.
- `scripts/world.gd`: terrain, forest and props. `scripts/things.gd`: the props that move, light up or break.
- `scripts/ice_cave.gd` and `shaders/cave*.gdshader`: the glacier cave: one skin of melted cups, lit through the ice and from its mouths and melt shafts. `shaders/cave_ice.gdshaderinc` is the ice itself, also used for the walls of crevasses. `tools/make_ice.py` bakes the cups.
- `scripts/moods.gd`: time of day, light and weather for each part of a song. `scripts/weather.gd`: snow, wind, mist and lightning.
- `scripts/skier.gd`: the rider. Every part of its motion is a stiff spring. It floats above its skis or snowboard (`FLOAT`), nothing ties them together. What it wears never changes how it rides.
- `scripts/data/gear.gd`: everything there is to wear: shapes, colors, styles, paints. `scripts/figure.gd` makes the shapes. They are plain and all have the proportions of the bean, a test checks that.
- `scripts/ski.gd` and `shaders/ski.gdshader`: skis and snowboards with their bindings, one mesh and one material each. `Ski.FORM` is the outline, `Ski.LOOK` the graphic and the colors, and a style or paint in `Gear.ITEMS` can change any of it. `scripts/board.gd`: the snowboard bindings. `scripts/shape.gd` is the kit they are modelled with, `tools/make_ski.py` bakes the scratches and the dusting of snow.
- `scripts/fx.gd` and `shaders/fx_*`: impact effects in the scene: shock rings, blades of light, afterimages, snow plumes.
- `scripts/overlay.gd`: screen-space strokes and glints. `shaders/post.gdshader`: impact frames, light shafts, film grade.
- `scripts/cloud_sea.gd`: the sea of clouds. `scripts/mountains.gd`: the skyline. `tools/make_mountains.py`: bakes the skyline from real elevation data around Zermatt.
- `scripts/hud.gd`: what you see while riding.
- `scripts/touch.gd`: everything about fingers: gestures, the size of the pages, notches, the words in hints. `scripts/thrift.gd`: draws less on phones that are too slow.
- `web/index.html`: the page around the browser version.
- `scripts/game.gd`: puts a ride together: camera, hit-stop, sound, death messages.
- `tools/make_music.py`: synthesises the first_tracks song and the wind. `tools/make_sfx.py`: every other sound (both need numpy and ffmpeg).

## Checks

```
godot --headless -s tests/run_bot.gd         # every checkpoint can be finished
godot --headless -s tests/test_controls.gd   # the controls do what the table says
godot --headless -s tests/test_land.gd       # the rules of cliffs, halfpipes, banks, moguls and the rest of the land
godot --headless -s tests/test_things.gd     # the rules of rails, rings, ice walls and everything that falls
godot --headless -s tests/test_app.gd        # menus, levels, saves, drafts, online
godot --headless -s tests/test_touch.gd      # the same with two thumbs, and pages that fit phones
godot --headless -s tests/test_maker.gd      # making a level out of a song, at every difficulty
godot --headless -s tests/sloppy.gd          # how forgiving it is with slow, mistimed input
godot --headless -s tests/novice.gd          # how often a beginner crashes, part by part (add -- level=black_snow skill=0, 1 or 2)
```

`tools/pages.gd` takes a picture of every page. `tools/build_web.sh` makes the browser version in `build/site`, `tools/zip_web.sh` packs it for itch.io. `tools/pages.sh push` builds the last commit again for the public address above, without the song that is not ours. `tools/record.sh run.mp4` films a full autopilot run (add `960x540 30 fast` for a quick, rougher one).

## Credits

Snow, rock, bark, needle and sky images and the rock models: Poly Haven, CC0. Font: Outfit, SIL Open Font License. Mountain shapes: Terrain Tiles on AWS (Mapzen, with EU-DEM and SRTM data; EU-DEM produced using Copernicus data and information funded by the European Union). Sound effects, the first_tracks song, the ice cave's cup texture and the wear on the skis are generated by the scripts in `tools`.

"Black Snow" ([Newgrounds audio 366026](https://www.newgrounds.com/audio/listen/366026)) is used here with permission from the artist, for this game. All rights stay with them: that permission does not cover other projects.

"Shiawase" by Dion Timmer (Monstercat) is not included and not covered by any licence here: get permission before you publish the game or a video with it.
