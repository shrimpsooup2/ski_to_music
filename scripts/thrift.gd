class_name Thrift
extends Node
## Keeps a phone fast. When pictures come too slowly it draws them with less, one step at a time, mostly while you are still in the menus.
## Only phones get one of these (see Touch), so nothing here can change how it looks on a desktop.

## px: canvas pixels per css pixel at most. scale: size of the 3d picture in it
const STEPS := [
	{"px": 2.0, "scale": 1.0, "msaa": Viewport.MSAA_2X, "shadow": 2048, "splits": true, "glow": true},
	{"px": 2.0, "scale": 0.75, "msaa": Viewport.MSAA_2X, "shadow": 1024, "splits": true, "glow": true},
	{"px": 1.5, "scale": 0.8, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "splits": false, "glow": true},
	{"px": 1.5, "scale": 0.6, "msaa": Viewport.MSAA_DISABLED, "shadow": 1024, "splits": false, "glow": false},
	{"px": 1.0, "scale": 0.7, "msaa": Viewport.MSAA_DISABLED, "shadow": 512, "splits": false, "glow": false},
]
const SLOW := 1.0 / 48.0; const LOOK := 50      ## slower than this is too slow. pictures to look at before deciding

var step := 0; var app: App; var room: Object; var times := PackedFloat32Array(); var took := PackedFloat32Array(); var settled := false; var _dressed: World

func _process(dt: float) -> void:
	if app.game == null or app.busy or app.game.mode not in ["title", "play"]: times.clear(); return
	if app.game.world != _dressed: use(step)          # a new level comes with a light of its own
	if settled: return
	times.append(dt); if times.size() < LOOK: return
	times.sort(); var mid := times[LOOK / 2]; times.clear(); judge(mid)
## how long a picture takes at this step
func judge(mid: float) -> void:
	if mid < SLOW: took.clear(); return
	took.append(mid)      # one for every step since it was fast
	if took.size() > 2 and mid > took[-3] * 0.93: settled = true; use(step - 2)      # less work did not help twice: something else sets the pace, like a phone that saves its battery
	elif step < STEPS.size() - 1: use(step + 1)
	else: settled = true
func use(n: int) -> void:
	step = n; var q: Dictionary = STEPS[n]; var v := get_viewport(); _dressed = app.game.world; times.clear()
	if room != null: room["px"] = q.px
	v.scaling_3d_scale = q.scale; v.msaa_3d = q.msaa; RenderingServer.directional_shadow_atlas_set_size(q.shadow, true)
	_dressed.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q.splits else DirectionalLight3D.SHADOW_ORTHOGONAL; _dressed.env.glow_enabled = q.glow
