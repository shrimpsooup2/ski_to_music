class_name Song
extends RefCounted
## What one song sounds like: its tempo, where a bar starts and how loud every beat is.
## Made for music with a steady beat: one tempo from the first second to the last.

const SLOWEST := 95.0; const FASTEST := 190.0       ## tempos are folded into this octave, a 90 bpm song is ridden in double time
const CLEARLY := 1.2                                ## how much better a related tempo has to line the hits up to win
const HOPS := 100                                   ## loudness is measured this many times a second
const LOW_HZ := 150.0                               ## under this it is kick and bass

var seconds := 0.0
var bpm := 0.0
var offset := 0.0                                   ## seconds into the file where beat 0 is
var loud := PackedFloat32Array()                    ## one per beat from beat 0 on, in dB: the whole sound and the low end, averaged
var level := 0.0                                    ## how loud the loud parts of the whole sound are, in dB

## Listens to all of it, much faster than it plays. Safe on a thread.
## tick takes how far it is (0..1) and answers false to give up.
## null if it gave up, or if there is no beat to find (silence, or less than a few seconds).
static func listen(stream: AudioStream, tick: Callable) -> Song:
	var rate := AudioServer.get_mix_rate()
	var hop := int(rate) / HOPS
	var total := int(stream.get_length() * rate)
	var full := PackedFloat32Array(); var low := PackedFloat32Array()
	var smooth := 1.0 - exp(-TAU * LOW_HZ / rate)
	var play := stream.instantiate_playback(); play.start(0.0)
	var got := 0; var n := 0; var lp := 0.0; var sum := 0.0; var sum_low := 0.0; var chunks := 0
	while got < total:
		var frames: PackedVector2Array = play.mix_audio(1.0, 4096)
		if frames.is_empty(): break
		got += frames.size()
		for v in frames:
			var m := (v.x + v.y) * 0.5
			lp += smooth * (m - lp)
			sum += m * m; sum_low += lp * lp; n += 1
			if n == hop:
				full.append(sqrt(sum / hop)); low.append(sqrt(sum_low / hop)); sum = 0.0; sum_low = 0.0; n = 0
		chunks += 1
		if chunks % 64 == 0 and not tick.call(0.8 * got / total): return null
	play.stop()
	return of(full, low, float(hop) / rate, tick)

## full and low are loudness (rms) every step_s seconds, from the start of the file.
static func of(full: PackedFloat32Array, low: PackedFloat32Array, step_s: float, tick: Callable) -> Song:
	if full.size() * step_s < 8.0: return null
	var hits := _onsets(full, low)
	var strength := 0.0
	for v in hits: strength += v
	if strength <= 0.0: return null
	var rough := _rough_tempo(hits, step_s)
	if not tick.call(0.85): return null
	var out := Song.new()
	out.seconds = full.size() * step_s
	var sorted := full.duplicate(); sorted.sort()
	out.level = linear_to_db(maxf(1e-4, sorted[int((sorted.size() - 1) * 0.8)]))
	out.bpm = _tempo(hits, step_s, rough)
	if not tick.call(0.95): return null
	var period := 60.0 / out.bpm
	var phase := _phase(hits, step_s, period)
	var all := _per_beat(full, low, step_s, phase, period)
	var bar := _bar_start(all)
	out.offset = phase + bar * period
	out.loud = all.slice(bar)
	return out

## How suddenly the sound gets louder, step by step, with the slow swells taken out. The low end counts double: that is where the kick is.
static func _onsets(full: PackedFloat32Array, low: PackedFloat32Array) -> PackedFloat32Array:
	var n := full.size()
	var raw := PackedFloat32Array(); raw.resize(n)
	var was := log(1.0 + 100.0 * full[0]); var was_low := log(1.0 + 100.0 * low[0])
	for i in range(1, n):
		var now := log(1.0 + 100.0 * full[i]); var now_low := log(1.0 + 100.0 * low[i])
		raw[i] = maxf(0.0, now - was) + 2.0 * maxf(0.0, now_low - was_low)
		was = now; was_low = now_low
	var out := PackedFloat32Array(); out.resize(n)
	var half := HOPS / 2; var window := 0.0
	for i in mini(half, n): window += raw[i]
	for i in n:
		if i + half < n: window += raw[i + half]
		if i - half - 1 >= 0: window -= raw[i - half - 1]
		out[i] = maxf(0.0, raw[i] - window / (mini(n - 1, i + half) - maxi(0, i - half) + 1))
	return out

## The distance between hits that repeats best, to the nearest step.
static func _rough_tempo(hits: PackedFloat32Array, step_s: float) -> float:
	var shortest := int(60.0 / 200.0 / step_s); var longest := ceili(60.0 / 60.0 / step_s)
	var alike := PackedFloat32Array(); alike.resize(longest * 2 + 1)
	for lag in range(shortest, alike.size()):
		var sum := 0.0
		for i in range(lag, hits.size()): sum += hits[i] * hits[i - lag]
		alike[lag] = sum / maxi(1, hits.size() - lag)
	var best := 0.0; var best_lag := shortest
	for lag in range(shortest, longest + 1):
		var tempo := 60.0 / (lag * step_s)
		var score := (alike[lag] + 0.5 * alike[lag * 2]) * exp(-0.5 * pow(log(tempo / 140.0) / log(2.0) / 0.7, 2.0))
		if score > best: best = score; best_lag = lag
	return _folded(60.0 / (best_lag * step_s))

static func _folded(bpm_in: float) -> float:
	while bpm_in < SLOWEST: bpm_in *= 2.0
	while bpm_in >= FASTEST: bpm_in *= 0.5
	return bpm_in

## The tempo, from a rough one a few percent out. Hits that come every beat and a half make the rough one two thirds
## (or three halves) of the truth, so those are tried as well.
static func _tempo(hits: PackedFloat32Array, step_s: float, rough: float) -> float:
	var best := _fine_tempo(hits, step_s, rough)
	var to_beat := _pile(hits, step_s, best) * CLEARLY
	for ratio: float in [1.5, 2.0 / 3.0]:
		var other := _fine_tempo(hits, step_s, _folded(rough * ratio))
		var pile := _pile(hits, step_s, other)
		if pile > to_beat: to_beat = pile; best = other
	return best

## Where in one beat the hits land, folded over the whole song. A right tempo piles them up, a wrong one smears them.
static func _fold(hits: PackedFloat32Array, step_s: float, period: float, bins: int) -> PackedFloat32Array:
	var h := PackedFloat32Array(); h.resize(bins)
	var turn := step_s / period
	for i in hits.size():
		if hits[i] > 0.0: h[int(fposmod(i * turn, 1.0) * bins) % bins] += hits[i]
	return h
static func _peak(h: PackedFloat32Array) -> Vector2:      ## x: the strongest bin, y: how much is in it and its neighbours
	var best := Vector2.ZERO
	for i in h.size():
		var v := 0.5 * h[(i - 1 + h.size()) % h.size()] + h[i] + 0.5 * h[(i + 1) % h.size()]
		if v > best.y: best = Vector2(i, v)
	return best

## How high the hits pile up when folded at a tempo: the higher, the more of the song is on its grid.
static func _pile(hits: PackedFloat32Array, step_s: float, tempo: float) -> float: return _peak(_fold(hits, step_s, 60.0 / tempo, 64)).y

## The rough tempo can be a few percent out, and over a whole song that has to be hundredths. Most music is made on a whole number.
static func _fine_tempo(hits: PackedFloat32Array, step_s: float, rough: float) -> float:
	var best := rough; var top := 0.0
	for pass_: Array in [[rough * 0.03, 0.02], [0.02, 0.002]]:
		var mid := best
		for i in range(-ceili(pass_[0] / pass_[1]), ceili(pass_[0] / pass_[1]) + 1):
			var tempo: float = mid + i * pass_[1]
			var s := _pile(hits, step_s, tempo)
			if s > top: top = s; best = tempo
	var whole := roundf(best)
	return whole if absf(whole - best) < 0.2 and _pile(hits, step_s, whole) > top * 0.93 else best

static func _phase(hits: PackedFloat32Array, step_s: float, period: float) -> float:
	var bins := 200
	return (_peak(_fold(hits, step_s, period, bins)).x + 0.5) / bins * period

static func _per_beat(full: PackedFloat32Array, low: PackedFloat32Array, step_s: float, phase: float, period: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var beat := 0
	while phase + (beat + 1) * period <= full.size() * step_s:
		var a := int((phase + beat * period) / step_s); var z := maxi(a + 1, int((phase + (beat + 1) * period) / step_s))
		var sum := 0.0; var sum_low := 0.0
		for i in range(a, z): sum += full[i]; sum_low += low[i]
		out.append(0.5 * (linear_to_db(maxf(1e-4, sum / (z - a))) + linear_to_db(maxf(1e-4, sum_low / (z - a)))))
		beat += 1
	return out

## Which of the first four beats starts a bar: the one where the song most often steps up. Fading does not count.
static func _bar_start(beats: PackedFloat32Array) -> int:
	var rise := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for i in range(1, beats.size()): rise[i % 4] += pow(maxf(0.0, beats[i] - beats[i - 1]), 2.0)
	var best := 0
	for k in 4: if rise[k] > rise[best]: best = k
	return best
