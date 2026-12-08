class_name Synth
extends RefCounted
## Sample building blocks for TurnAudio and SoundBank: mono floats at RATE. No nodes and no global random
## numbers (a seeded generator is passed in), so a worker thread can run it and every run sounds the same.
## Buffers are changed in place.

const RATE := 22050


static func buffer(sec: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(sec * RATE))
	return out


static func _wave(wave: String, phase: float) -> float:
	match wave:
		"square":
			return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		"saw":
			return fmod(phase, 1.0) * 2.0 - 1.0
		"tri":
			return absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
	return sin(phase * TAU)


## A voice sweeping f0 to f1 (exponentially). `decay` > 0 dies away as exp(-decay t); at 0 it holds and lets
## go over the last `release` seconds.
static func tone(wave: String, f0: float, f1: float, sec: float, vol: float, decay := 0.0, attack := 0.002, release := 0.01) -> PackedFloat32Array:
	var out := buffer(sec)
	var phase := 0.0
	var ratio := pow(f1 / f0, 1.0 / maxf(1.0, out.size()))
	var f := f0
	for i in out.size():
		var t := float(i) / RATE
		phase += f / RATE
		f *= ratio
		var env := minf(1.0, t / attack)
		env *= exp(-decay * t) if decay > 0.0 else clampf((sec - t) / release, 0.0, 1.0)
		out[i] = _wave(wave, phase) * vol * env
	return out


static func noise(rng: RandomNumberGenerator, sec: float, vol: float, decay := 0.0, attack := 0.001) -> PackedFloat32Array:
	var out := buffer(sec)
	for i in out.size():
		var t := float(i) / RATE
		var env := minf(1.0, t / attack)
		env *= exp(-decay * t) if decay > 0.0 else clampf((sec - t) / 0.004, 0.0, 1.0)
		out[i] = rng.randf_range(-1.0, 1.0) * vol * env
	return out


## Notes one `step` apart, each `hold` long.
static func seq(wave: String, notes: Array, step: float, hold: float, vol: float) -> PackedFloat32Array:
	var out := buffer(step * (notes.size() - 1) + hold)
	for i in notes.size():
		add(out, step * i, tone(wave, notes[i], notes[i], hold, vol, 0.0, 0.003, hold * 0.8))
	return out


static func add(out: PackedFloat32Array, at_sec: float, part: PackedFloat32Array, gain := 1.0) -> void:
	var at := int(at_sec * RATE)
	for i in mini(part.size(), out.size() - at):
		out[at + i] += part[i] * gain


## One-pole low-pass whose corner sweeps hz0 to hz1.
static func lowpass(buf: PackedFloat32Array, hz0: float, hz1: float) -> PackedFloat32Array:
	var y := 0.0
	var n := maxf(1.0, buf.size())
	for i in buf.size():
		var a := 1.0 - exp(-TAU * lerpf(hz0, hz1, i / n) / RATE)
		y += (buf[i] - y) * a
		buf[i] = y
	return buf


static func highpass(buf: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a := exp(-TAU * hz / RATE)
	var y := 0.0
	var last := 0.0
	for i in buf.size():
		var x := buf[i]
		y = a * (y + x - last)
		last = x
		buf[i] = y
	return buf


## Two-pole resonator sweeping hz0 to hz1, scaled back to a peak of 1 (its own gain depends on the pitch).
static func resonator(buf: PackedFloat32Array, hz0: float, hz1: float, r := 0.97) -> PackedFloat32Array:
	var y1 := 0.0
	var y2 := 0.0
	var n := maxf(1.0, buf.size())
	for i in buf.size():
		var y := buf[i] + 2.0 * r * cos(TAU * lerpf(hz0, hz1, i / n) / RATE) * y1 - r * r * y2
		y2 = y1
		y1 = y
		buf[i] = y
	return normalize(buf, 1.0)


static func normalize(buf: PackedFloat32Array, to: float) -> PackedFloat32Array:
	var g := to / maxf(0.0001, peak(buf))
	for i in buf.size():
		buf[i] *= g
	return buf


## Rounds off the sum of many layers: loud, and never over 0.95.
static func soft(buf: PackedFloat32Array) -> PackedFloat32Array:
	for i in buf.size():
		buf[i] = tanh(buf[i] * 1.15) * 0.95
	return buf


static func peak(buf: PackedFloat32Array) -> float:
	var p := 0.0
	for v in buf:
		p = maxf(p, absf(v))
	return p


static func rms(buf: PackedFloat32Array, from_sec: float, sec: float) -> float:
	var from := int(from_sec * RATE)
	var to := mini(buf.size(), from + int(sec * RATE))
	if to <= from:
		return 0.0
	var sum := 0.0
	for i in range(from, to):
		sum += buf[i] * buf[i]
	return sqrt(sum / (to - from))


## Godot plays a loop up to and INCLUDING the sample loop_end. One past the last sample was a read past the end of
## the data: silent on a PC, but on Android the memory ends there, and the app crashed the first time the title
## music came round (v1.0.3). So a loop carries its first sample once more at the end.
static func wav(buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var n := buf.size()
	loop = loop and n > 0
	var bytes := PackedByteArray()
	bytes.resize((n + int(loop)) * 2)
	for i in n + int(loop):
		bytes.encode_s16(i * 2, int(clampf(buf[i % n], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


## A monster's laugh: seven quick "ha"s falling in pitch, then a long one, a growl an octave under each and a
## rasp of noise over it.
static func laugh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := buffer(1.6)
	var t0 := 0.0
	for i in 8:
		var long := i == 7
		var dur := 0.42 if long else 0.11
		var f0 := 330.0 - i * 18.0
		var n := int(dur * RATE)
		var start := int(t0 * RATE)
		var phase := 0.0
		for j in mini(n, out.size() - start):
			var k := float(j) / n
			var t := float(j) / RATE
			var f := f0 * (1.12 - 0.3 * k) * (1.0 + 0.05 * sin(t * 42.0))
			phase += f / RATE
			var saw := fmod(phase, 1.0) * 2.0 - 1.0
			var low := fmod(phase * 0.5, 1.0) * 2.0 - 1.0
			var v := saw * 0.45 + low * 0.35 + sin(phase * TAU * 3.0) * 0.15 + rng.randf_range(-0.3, 0.3)
			var env := minf(1.0, k / 0.08) * minf(1.0, (1.0 - k) / (0.5 if long else 0.3))
			out[start + j] += v * env * 0.42
		t0 += dur + 0.045
	return out


## A huge creature's roar: three growling voices that swell from `low_hz` to `high_hz` and fall away, over a
## sub that drops, with an echo.
static func roar(dur: float, low_hz := 52.0, high_hz := 96.0) -> PackedFloat32Array:
	var out := buffer(dur + 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var n := int(dur * RATE)
	var phase := [0.0, 0.0, 0.0]
	var detune := [1.0, 1.503, 0.747]
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var f := lerpf(low_hz, high_hz, smoothstep(0.0, 0.3, k)) * lerpf(1.0, 0.45, smoothstep(0.45, 1.0, k))
		var x := 0.0
		for v in 3:
			phase[v] = fmod(float(phase[v]) + f * float(detune[v]) / RATE, 1.0)
			x += (float(phase[v]) * 2.0 - 1.0) * 0.34
		var growl := 0.62 + 0.38 * sin(i * TAU * lerpf(19.0, 31.0, k) / RATE)
		x = (x + rng.randf_range(-0.55, 0.55)) * growl
		lp += (x - lp) * lerpf(0.1, 0.34, sin(PI * minf(1.0, k * 1.3)))
		var env := minf(1.0, k / 0.06) * pow(1.0 - k, 0.8)
		out[i] = clampf(lp * 2.2, -1.0, 1.0) * env + sin(i * TAU * lerpf(44.0, 26.0, k) / RATE) * 0.4 * env
	var dry := out.duplicate()
	for tap in [[0.19, 0.35], [0.41, 0.22]]:
		var d := int(float(tap[0]) * RATE)
		for i in range(d, out.size()):
			out[i] += dry[i - d] * float(tap[1])
	return normalize(out, 0.95)
