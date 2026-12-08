class_name TurnAudio
extends RefCounted
## The loading screen's dark turn as two streams, so its beats stay exact through a frame hitch: DREAD from the
## white flash to the lunge, HIT from the lunge on. Times are LoadingScreen's own cuts: 0 flash, 0.55 lightning,
## 1.7 the march, 3.6 the horde, REVEAL_SEC the lunge. test_turn_audio measures that no stretch of it is silent.

const DREAD_SEC := 5.4   # == LoadingScreen.REVEAL_SEC (tested)
const HIT_SEC := 2.4
const GATE := 5.02       # everything stops here, then the sub drop and a short held breath before the face
const FIRST_BEAT := 0.7
const BLACK_AT := 1.35   # in HIT: == LoadingScreen.LUNGE_SEC


## When each heartbeat lands (seconds into DREAD): faster and faster. The phone vibrates on the same times.
static func beats() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var t := FIRST_BEAT
	while t < 5.0:
		out.append(t)
		t += _beat_gap(t)
	return out


static func _beat_gap(t: float) -> float:
	return lerpf(0.82, 0.27, clampf((t - FIRST_BEAT) / 4.3, 0.0, 1.0))


static func dread() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1209
	var out := Synth.buffer(DREAD_SEC)
	_thunder(out, rng, 0.0, 0.6, 1.0)
	_thunder(out, rng, 0.55, 0.4, 0.5)
	_drone(out)
	_heartbeat(out)
	_music_box(out)
	_cut_hit(out, rng, 1.7, 1.0)
	_whispers(out, rng)
	_horde(out, rng)
	# After the thunder it draws back, then swells all the way to the gate.
	for i in range(int(0.6 * Synth.RATE), int(GATE * Synth.RATE)):
		out[i] *= lerpf(0.5, 1.5, (float(i) / Synth.RATE - 0.6) / (GATE - 0.6))
	# The gate: all of the above to nothing in 40 ms.
	for i in range(int(GATE * Synth.RATE), out.size()):
		out[i] *= maxf(0.0, 1.0 - (float(i) / Synth.RATE - GATE) / 0.04)
	Synth.add(out, 5.05, Synth.tone("sine", 170.0, 30.0, 0.09, 0.5))
	var breath := Synth.lowpass(Synth.noise(rng, DREAD_SEC - 5.14, 1.0), 700.0, 700.0)
	for i in breath.size():
		breath[i] *= 0.012 * i / breath.size()
	Synth.add(out, 5.14, breath)
	return Synth.soft(out)


static func _thunder(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, sec: float, gain: float) -> void:
	Synth.add(out, at, Synth.lowpass(Synth.noise(rng, sec, 0.8, 6.0), 5000.0, 400.0), gain)
	Synth.add(out, at, Synth.tone("sine", 110.0, 38.0, sec, 0.5, 5.0), gain)


## Three saws, two of them a half step apart so they rub, opening and growing for five seconds.
static func _drone(out: PackedFloat32Array) -> void:
	var saws := Synth.buffer(5.05)
	var phase := [0.0, 0.0, 0.0]
	var hz := [55.0, 58.27, 110.6]
	for i in saws.size():
		var x := 0.0
		for v in 3:
			phase[v] = fmod(float(phase[v]) + float(hz[v]) / Synth.RATE, 1.0)
			x += (float(phase[v]) * 2.0 - 1.0) * 0.33
		saws[i] = x
	Synth.lowpass(saws, 220.0, 1600.0)
	var trem := 0.0
	for i in saws.size():
		var t := float(i) / Synth.RATE
		trem += lerpf(5.0, 11.0, t / 5.0) / Synth.RATE
		saws[i] *= 0.16 * pow(3.0, t / 5.0) * (1.0 - 0.25 * (0.5 + 0.5 * sin(trem * TAU)))
	Synth.add(out, 0.0, saws)


## Lub-dub. The triangle is the part a phone speaker can play.
static func heart() -> PackedFloat32Array:
	var lub := Synth.tone("sine", 98.0, 46.0, 0.12, 0.55)
	Synth.add(lub, 0.0, Synth.tone("tri", 330.0, 210.0, 0.06, 0.22))
	return lub


static func _heartbeat(out: PackedFloat32Array) -> void:
	var one := heart()
	for t in beats():
		Synth.add(out, t, one)
		Synth.add(out, t + 0.36 * _beat_gap(t), one, 0.65)


## The title waltz from a music box that is running down wrong: flatter with every note, with a tritone in it.
static func _music_box(out: PackedFloat32Array) -> void:
	var notes := [784.0, 659.3, 784.0, 880.0, 784.0, 659.3, 698.5, 659.3]
	for i in notes.size():
		var f: float = notes[i] * pow(2.0, -(20.0 + 14.0 * i) / 1200.0)
		var note := Synth.buffer(0.7)
		var phase := 0.0
		for j in note.size():
			var t := float(j) / Synth.RATE
			phase += f * pow(2.0, 12.0 * sin(t * TAU * 5.0) / 1200.0) / Synth.RATE
			var v := sin(phase * TAU) + 0.25 * sin(phase * TAU * 2.0)
			if i in [3, 5, 7]:
				v += 0.5 * sin(phase * TAU * 1.414)
			note[j] = v * 0.2 * exp(-3.5 * t) * minf(1.0, t / 0.002)
		Synth.add(out, 0.9 + 0.46 * i, note)


static func _cut_hit(out: PackedFloat32Array, rng: RandomNumberGenerator, at: float, gain: float) -> void:
	Synth.add(out, at, Synth.tone("sine", 140.0, 40.0, 0.35, 0.45), gain)
	Synth.add(out, at, Synth.noise(rng, 0.08, 0.4), gain)


## Three voices of noise through a mouth-like resonance, chopped into syllables, coming closer.
static func _whispers(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	for hz in [1700.0, 2500.0, 3300.0]:
		var voice := Synth.resonator(Synth.noise(rng, 3.3, 1.0), hz, hz)
		var gate := Synth.buffer(3.3)
		var t := rng.randf_range(0.0, 0.1)
		while t < 3.3:
			var on := rng.randf_range(0.06, 0.14)
			var from := int(t * Synth.RATE)
			var n := int(on * Synth.RATE)
			for j in mini(n, gate.size() - from):
				gate[from + j] = sin(PI * j / n)
			t += on + rng.randf_range(0.03, 0.09)
		for i in voice.size():
			voice[i] *= gate[i] * lerpf(0.05, 0.16, float(i) / voice.size())
		Synth.add(out, 1.7, voice)


static func _horde(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var at := 3.6
	var sec := 5.05 - at
	_cut_hit(out, rng, at, 1.3)
	var growl := Synth.tone("saw", 70.0, 70.0, sec, 0.25)
	for i in growl.size():
		growl[i] *= 0.6 + 0.4 * sin(i * TAU * 27.0 / Synth.RATE)
	Synth.add(out, at, Synth.lowpass(growl, 900.0, 900.0))
	# The riser: five sines a fifth of an octave apart climbing three octaves.
	var riser := Synth.buffer(sec)
	var phase := [0.0, 0.0, 0.0, 0.0, 0.0]
	for i in riser.size():
		var u := float(i) / riser.size()
		var x := 0.0
		for k in 5:
			phase[k] = fmod(float(phase[k]) + 220.0 * pow(2.0, k / 5.0 + 3.0 * u) / Synth.RATE, 1.0)
			x += sin(float(phase[k]) * TAU)
		riser[i] = x * lerpf(0.05, 0.3, u) / 5.0
	Synth.add(out, at, riser)
	# A shriek played backwards: it swells out of nothing.
	var shriek := Synth.tone("saw", 600.0, 2200.0, sec, 0.22)
	for i in shriek.size():
		shriek[i] *= pow(float(i) / shriek.size(), 3.0)
	Synth.add(out, at, shriek)


static func hit() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 912
	var out := Synth.buffer(HIT_SEC)
	# The face: everything at once.
	Synth.add(out, 0.0, Synth.noise(rng, BLACK_AT, 0.7, 9.0, 0.002))
	for hz in [466.0, 494.0, 698.0, 740.0, 1865.0]:
		Synth.add(out, 0.0, Synth.tone("saw", hz, hz * 1.06, BLACK_AT, 0.16, 2.2))
	Synth.add(out, 0.0, Synth.tone("sine", 120.0, 30.0, BLACK_AT, 0.7))
	Synth.add(out, 0.03, Synth.laugh(rng).slice(0, int(1.3 * Synth.RATE)), 0.8)
	var shriek := Synth.buffer(1.3)
	var phase := 0.0
	for i in shriek.size():
		var t := float(i) / Synth.RATE
		phase += lerpf(900.0, 2400.0, t / 1.3) * (1.0 + 0.04 * sin(t * TAU * 30.0)) / Synth.RATE
		shriek[i] = (fmod(phase, 1.0) * 2.0 - 1.0) * 0.14
	Synth.add(out, 0.03, shriek)
	# Black: cut dead, a slam, then ringing ears.
	for i in range(int(BLACK_AT * Synth.RATE), out.size()):
		out[i] *= maxf(0.0, 1.0 - (float(i) / Synth.RATE - BLACK_AT) / 0.015)
	var slam := Synth.tone("sine", 90.0, 35.0, 0.5, 0.6)
	Synth.add(slam, 0.0, Synth.noise(rng, 0.05, 0.6))
	Synth.add(slam, 0.0, Synth.tone("tri", 240.0, 240.0, 0.1, 0.2))
	Synth.add(out, BLACK_AT + 0.015, slam)
	# The room still rumbling under the opening iris, until the store's music takes over.
	Synth.add(out, BLACK_AT + 0.05, Synth.lowpass(Synth.noise(rng, HIT_SEC - BLACK_AT - 0.05, 0.4, 1.4), 1200.0, 500.0))
	Synth.add(out, 1.4, Synth.tone("sine", 3150.0, 3150.0, HIT_SEC - 1.4, 0.012, 0.0, 0.01, HIT_SEC - 1.4))
	return Synth.soft(out)
