class_name SkiSim
extends RefCounted
## Skier physics. Pure logic at a fixed 240 Hz, no nodes: the game, the autopilot and the tests all run this.

const DT := 1.0 / 240.0
const G := Track.GRAVITY
## input bits
const L := 1; const R := 2; const U := 4; const D := 8; const SHIFT := 16; const SPACE := 32

const TURN := 16.0;     const TURN_HARD := 29.0      # sideways m/s
const AIR := 14.0;      const AIR_HARD := 26.0
const SLAM := 64.0
const DIAG := Vector2(46.0, 34.0)
const PULL := 18.0             ## how fast a steep side pushes you back down, for each metre up per metre across
const BREAK := 0.62            ## a slam breaks the ice this many seconds ahead of you

var track: Track
var t := 0.0                 ## song time in seconds
var s := 0.0
var speed := 0.0
var x := 0.0; var y := 0.0
var vx := 0.0; var vy := 0.0
var grounded := true
var air_t := 0.0
var jumped := false          ## left the ground on purpose (or used the double)
var double_used := false
var slam := 0                ## 0 none, 1 down, 2 left, 3 right
var gliding := false; var diving := false
var grit := 1.0              ## how much wall you can take
var scraping := 0            ## -1 / 0 / +1
var alive := true
var held := 0
var ghost_until := -1.0     ## beat; before this nothing can hurt you (used after a respawn)
var rail := {}               ## the rail we are sliding on, or nothing
var _left := {}              ## the one we just came off, so that it does not catch us again
var _prev := 0
var _buffer := 0.0
var _gv := 0.0
var _lift := 0.0             ## vertical speed of the slope profile under the skis
var _hop := false            ## airborne off a small bump, not a real jump
var _oi := 0
var log: Array[Dictionary] = []   ## what happened since the owner last cleared it

func _init(tr: Track) -> void: track = tr

func reset(beat: float) -> void:
	t = beat * track.spb
	s = track.dist(beat); speed = track.speed_at_beat(beat)
	x = track.center(s); y = track.surface(s, x)
	vx = 0.0; vy = track.grade(s) * speed; _gv = vy; _lift = vy; _hop = false
	grounded = true; air_t = 0.0; jumped = false; double_used = false; slam = 0
	if track.in_gap(s):      # nothing to stand on: come flying in, and land where the snow starts again
		var to := s
		while track.in_gap(to): to += Track.STEP
		grounded = false; jumped = true; vy += track.toss(beat, maxf(0.5, ceilf(track.beat_at(to)) - beat), 0.0, 0.0)
	gliding = false; diving = false; grit = 1.0; scraping = 0; alive = true
	_prev = 0; _buffer = 0.0; rail = {}; _left = {}; log.clear()
	_oi = 0
	for o in track.obstacles:
		if o.s1 < s: _oi += 1
		o.hit = false

func ghost() -> bool: return beat() < ghost_until or beat() > track.end_beat + 0.2      # and nothing takes a finished run away again
func beat() -> float: return t / track.spb
func height() -> float: return y - track.surface(s, x)

func run_to(time: float, input: int) -> void:
	held = input
	while alive and t + DT <= time: step(input)

func _emit(k: String, extra := {}) -> void:
	extra.k = k; extra.x = x; extra.y = y; extra.s = s; extra.b = beat()
	log.append(extra)

func die(why: String) -> void:   ## wall, tree, rock, log, arch, fall, cliff, pillar
	if not alive or ghost(): return
	alive = false
	_emit("die", {"why": why})

func step(inp: int) -> void:
	var fresh := inp & ~_prev
	_prev = inp
	t += DT
	var s0 := s
	s = track.dist(beat())
	speed = (s - s0) / DT
	var dir := (1 if inp & R else 0) - (1 if inp & L else 0)
	var hard := inp & SHIFT != 0
	var slope_v := track.grade(s) * speed
	_buffer -= DT
	if fresh & SPACE: _buffer = 0.11

	if not rail.is_empty(): _grind(dir, slope_v); _hits(s0); return
	if grounded:
		var tilt := clampf(track.tilt(s, x), -1.6, 1.6); var free := track._at(track.loose, s) if dir == 0 else 0.0      # hands off on a tilted slope: you are a pendulum
		var want := dir * (TURN_HARD if hard else TURN) - tilt * PULL * (1.0 - free)
		vx = lerpf(vx, want, 1.0 - exp(-(17.0 if dir else lerpf(12.0, 0.5, free)) * DT)) - tilt * free * track._at(track.draw, s) * DT
		if _buffer > 0.0: _jump(slope_v)
	else:
		air_t += DT
		_air(inp, fresh, dir, hard, slope_v)

	x += vx * DT
	_walls()
	if _catch(slope_v): return
	var g := track.surface(s, x) if ghost() else track.ground(s, x)
	if grounded:
		var gv := (g - y) / DT
		if g - y > 1.0 and not ghost(): die("cliff"); return
		var lift := (track.profile(s) - track.profile(s0)) / DT
		var off := g < track.surface(s, x) - 1.0 or y - g > 0.35
		if lift < _lift - 3.2 or off:         # the ground dropped away: we fly
			grounded = false; jumped = false; double_used = false; slam = 0; air_t = 0.0
			var k := track.kicker_at(s)
			vy = maxf(_lift, slope_v) if k.is_empty() else slope_v + k.v   # ramps throw you to an exact beat
			_hop = k.is_empty() and not off
			y += vy * DT
			_emit("launch", {"power": vy - slope_v, "beats": k.get("air", 0.0)})
		else:
			_gv = lerpf(_gv, gv, 0.35); _lift = lerpf(_lift, lift, 0.5); vy = gv; y = g
	else:
		y += vy * DT
		if y <= g:
			if g - y > 1.6 and not ghost(): die("cliff"); return
			var hit := slope_v - vy
			var how := slam
			grounded = true; slam = 0; gliding = false; diving = false; y = g
			_gv = (track.ground(s, x) - track.ground(s - speed * DT, x - vx * DT)) / DT
			if absf(_gv) > 40.0: _gv = slope_v
			_lift = (track.profile(s) - track.profile(s0)) / DT; if absf(_lift - slope_v) > 25.0: _lift = slope_v
			_emit("land", {"impact": hit, "slam": how, "air": air_t})
			if how: _quake()
			vx *= 0.55 if how > 1 else 1.0
			if how > 1: vx = clampf(vx, -TURN, TURN)
	if y < track.floor_y(s) - 7.0 and not ghost(): die("fall"); return
	if not ghost(): _hits(s0)

func _jump(slope_v: float) -> void:
	_buffer = 0.0
	grounded = false; jumped = true; _hop = false; double_used = false; slam = 0; air_t = 0.0
	vy = slope_v + track.hop(beat(), track.jump_beats)
	_emit("jump")

func _air(inp: int, fresh: int, dir: int, hard: bool, slope_v: float) -> void:
	var rel := vy - slope_v
	if slam == 0:
		if not jumped and (air_t < 0.09 or (_hop and height() < 0.8)) and _buffer > 0.0 and not inp & (U | D): _jump(slope_v); return
		# hold space, then a direction (or the other way round). The press that made you jump doesn't count.
		var combo := inp & SPACE and (fresh & SPACE or fresh & (L | R | U | D)) and air_t > 0.03
		var landing := rel < 0.0 and height() + rel * 0.10 < 0.0
		if combo:
			if inp & U: _slam(1, slope_v)
			elif inp & D:
				if not double_used:
					double_used = true; jumped = true; _buffer = 0.0
					vy = slope_v + maxf(track.hop(beat(), track.jump_beats) - maxf(0.0, height()) / (track.jump_beats * track.spb), G * 0.22)   # lands one jump length after the press
					_emit("double")
			elif dir and not landing: _slam(3 if dir > 0 else 2, slope_v)
	if slam:
		if slam == 1: vx = lerpf(vx, dir * 5.0, 1.0 - exp(-10.0 * DT))
		return
	var pull := 1.0
	gliding = false; diving = false
	if hard and inp & U: pull = 3.2; diving = true
	elif hard and inp & D:
		gliding = true
		pull = 0.75 if rel > 0.0 else 0.36
	elif hard and dir: pull = 1.8
	elif inp & U: pull = 1.35
	elif inp & D: pull = 0.85 if rel < 0.0 else 1.0
	vy -= G * pull * DT
	if gliding: vy = maxf(vy, slope_v - 5.0)
	vx = lerpf(vx, dir * (AIR_HARD if hard else AIR), 1.0 - exp(-(11.0 if dir else 5.0) * DT))
	if rel < 0.0:      # coming down close to a rail or a ring, it helps you the last bit of the way
		for i in range(_oi, mini(_oi + 6, track.obstacles.size())):
			var o: Dictionary = track.obstacles[i]
			if o.t == "rail" and not is_same(o, _left) and s > o.s and s < o.s1: var d := track.rail_x(o, s) - x; if absf(d) < 3.4: x += d * (1.0 - exp(-7.0 * DT))
			if o.t == "hoop" and o.s > s and o.s < s + speed * 0.4: var d: float = o.x - x; if absf(d) < 5.0: x += d * (1.0 - exp(-3.0 * DT))

## On a rail there is nothing to steer: jump off in time, and lean where you want to go.
func _grind(dir: int, slope_v: float) -> void:
	if _buffer > 0.0: _left = rail; rail = {}; _jump(slope_v); vx = dir * TURN; return
	if s > rail.s1:
		_left = rail; rail = {}; grounded = false; jumped = false; double_used = false; slam = 0; air_t = 0.0; _hop = false; vy = slope_v + 2.0; vx = 0.0
		_emit("launch", {"power": 2.0, "beats": 0.0}); return
	x = lerpf(x, track.rail_x(rail, s), 1.0 - exp(-38.0 * DT)); y = track.rail_y(rail, s); vx = (track.rail_x(rail, s + 0.5) - track.rail_x(rail, s - 0.5)) * speed; vy = slope_v
func _catch(slope_v: float) -> bool:   # generous: anything near enough counts as a good landing
	var i := _oi
	while i < track.obstacles.size() and track.obstacles[i].s <= s:
		var o: Dictionary = track.obstacles[i]; i += 1
		if o.t != "rail" or s > o.s1 - 1.0 or is_same(o, _left) or absf(x - track.rail_x(o, s)) > 2.1: continue
		var up := y - track.rail_y(o, s)
		if not ((o.low and s < o.s + 4.0) if grounded else (vy < slope_v + 1.0 and up < 0.2 and up > -1.7)): continue
		var hit := maxf(0.0, slope_v - vy); rail = o; _left = {}; grounded = true; slam = 0; gliding = false; diving = false; jumped = false; y = track.rail_y(o, s)
		_emit("rail", {"impact": hit, "dx": x - track.rail_x(o, s)}); return true
	return false
func _quake() -> void:   # what a slam does to the ice in front of you
	var i := _oi
	while i < track.obstacles.size() and track.obstacles[i].s < s + speed * BREAK:
		var o: Dictionary = track.obstacles[i]; i += 1
		if o.t == "ice" and not o.hit and o.s > s - 1.0: o.hit = true; _emit("smash", {"os": o.s})

func _slam(kind: int, slope_v: float) -> void:
	slam = kind; _buffer = 0.0; gliding = false; diving = false
	if kind == 1: vy = slope_v - SLAM; vx *= 0.2
	else: vy = slope_v - DIAG.y; vx = DIAG.x * (1.0 if kind == 3 else -1.0)
	_emit("slam", {"kind": kind})

func _walls() -> void:
	scraping = 0
	if track.weight(Track.RIDGE, s) > 0.5 and not ghost(): return
	var c := track.center(s); var lim := track.half(s) - 0.35
	var u := x - c
	if absf(u) > lim:
		var side := signf(u); var along := track.center_slope(s) * speed
		var into := (vx - along) * side
		if slam > 1: slam = 1; vy -= 20.0; grit = minf(grit, 0.7); _emit("bonk", {"side": side})   # forgiven: slide down the wall
		elif into > 24.0 and not ghost(): die("wall"); return
		x = c + lim * side; vx = along - side * 2.5
		scraping = int(side); grit -= DT / 0.09
		if grit <= 0.0 and not ghost(): die("wall"); return
		_emit("scrape", {"side": side}) if grit > 0.8 or randf() < 0.05 else null
	else: grit = minf(1.0, grit + DT * 0.7)

func _hits(s0: float) -> void:
	while _oi < track.obstacles.size() and track.obstacles[_oi].s1 < s - 6.0: _oi += 1
	var i := _oi
	while i < track.obstacles.size():
		var o: Dictionary = track.obstacles[i]; i += 1
		if o.s > s + 3.0: break
		if o.hit: continue
		var h := y - track.surface(s, x); var dx := absf(x - o.x); var crossed: bool = s0 < o.s and s >= o.s
		match o.t:
			"rock", "tree", "pillar", "drop":
				if absf(s - o.s) < o.r * 0.75 and dx < o.r * 0.8 + 0.3 and h < o.h * 0.8: die(o.t); return
				if crossed and dx < o.r + 1.1 and h < o.h: o.hit = true; _emit("close", {"side": signf(o.x - x)})
			"snowman":
				if absf(s - o.s) < 1.3 and dx < 1.5 and h < 2.4: o.hit = true; _emit("snowman", {"i": o.i, "ox": o.x})
			"fin":
				if s > o.s - 0.4 and s < o.s1 and dx < o.r + 0.25 and h < o.h: die("wall"); return
			"flags":
				if crossed: o.hit = dx < o.r; _emit("flags", {"ok": o.hit, "i": o.i})
			"rail": pass
			"hoop":
				if crossed and not grounded and dx < o.r + 0.8 and absf(h - o.up) < o.r + 2.2:
					o.hit = true; vy = track.grade(s) * speed + track.toss(beat(), o.air, h, o.to); slam = 0; jumped = true; double_used = false; air_t = 0.0; _hop = false; _emit("hoop", {"i": o.i, "ox": o.x, "air": o.air})
			"ice":
				if crossed and h < o.h - 0.5:
					if slam: o.hit = true; _emit("smash", {"os": o.s})
					else: die("ice"); return
			"log", "timber":
				if crossed and h < o.h - 0.35: die(o.t); return
			"arch":
				if crossed and h > o.clear - 1.35: die("arch"); return
			_:
				if crossed: o.hit = true; _emit(o.t)
