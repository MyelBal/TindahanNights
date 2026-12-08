class_name SoundBank
extends RefCounted
## Every newer sound, built from Synth on demand. Sfx makes the short ones at start (a worker thread) and the
## long ones the first time they are asked for. Unknown names give an empty buffer (the caller stays silent).

## Each friend's own voice: [hertz, shape] (0 rises, 1 falls, 2 squeaks twice).
const SQUEAKS := {
	"keso": [620.0, 1], "panpan": [480.0, 2], "pali": [700.0, 0], "bibi": [390.0, 1], "ubi": [880.0, 2],
	"sago": [990.0, 0], "ronron": [760.0, 1], "halo": [550.0, 0], "kutsi": [330.0, 2], "flan": [830.0, 0],
}

## Name -> roughly how long it is, in seconds.
const SECONDS := {
	"combo_up": 0.16, "streak_1": 0.34, "streak_2": 0.41, "streak_3": 0.48, "streak_4": 0.55, "streak_5": 0.62,
	"card_pick": 0.25, "card_flip": 0.12, "claw_start": 0.4, "claw_move": 0.3, "claw_drop": 0.7, "claw_grab": 0.2,
	"claw_miss": 0.45, "plush_win": 1.3, "heart_pop": 0.14, "bakunawa_rise": 3.0, "bakunawa_roar": 3.2,
	"bakunawa_bite": 0.4, "bakunawa_down": 2.2, "cutscene_in": 0.9, "cutscene_out": 0.5, "cutscene_hit": 0.8,
	"victory": 1.4, "dawn_swell": 3.5, "step_tile": 0.07, "step_grass": 0.07, "step_stone": 0.07, "ui_tick": 0.02,
	"amb_day": 8.0, "amb_night": 8.0, "trike_by": 4.0, "karaoke_far": 6.0, "rooster": 0.9,
	"layer_tension": 6.0, "layer_drums": 4.8, "layer_danger": 1.6, "heartbeat": 0.4,
	"pot": 0.4, "laugh": 1.6, "snore": 1.8, "gulp": 0.55,
	"claw_hum": 0.6, "claw_slip": 0.4, "plush_win_rare": 1.5,
	"squeak_keso": 0.2, "squeak_panpan": 0.2, "squeak_pali": 0.2, "squeak_bibi": 0.2, "squeak_ubi": 0.2,
	"squeak_sago": 0.2, "squeak_ronron": 0.2, "squeak_halo": 0.2, "squeak_kutsi": 0.2, "squeak_flan": 0.2,
}
const LOOPS := ["amb_day", "amb_night", "layer_tension", "layer_drums", "layer_danger", "claw_hum"]
const COMBO_STEPS := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28]   # a major pentatonic, climbing
const STREAK_NOTES := [523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0]


static func combo_pitch(level: int) -> float:
	return pow(2.0, COMBO_STEPS[clampi(level, 0, COMBO_STEPS.size() - 1)] / 12.0)


static func make(name: String) -> PackedFloat32Array:
	if not SECONDS.has(name):
		return PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var out := Synth.buffer(SECONDS[name])
	if name.begins_with("streak_"):
		_streak(out, rng, int(name.get_slice("_", 1)))
		return out
	if name.begins_with("step_"):
		_step(out, rng, name)
		return out
	if name.begins_with("layer_"):
		_layer(out, rng, name)
		return Synth.soft(out) if name == "layer_drums" else out
	if name.begins_with("squeak_"):
		_squeak(out, SQUEAKS[name.trim_prefix("squeak_")])
		return out
	match name:
		"claw_hum":   # whole cycles of every part in 0.6 s, so the loop has no click
			for i in out.size():
				var t := float(i) / Synth.RATE
				var buzz := sin(TAU * 90.0 * t) * 0.07 + sin(TAU * 180.0 * t) * 0.04 + sin(TAU * 450.0 * t) * 0.012
				out[i] = buzz * (0.85 + 0.15 * sin(TAU * 10.0 * t))
		"claw_slip":   # a soft slide down: sorry, not a failure buzzer
			Synth.add(out, 0.0, Synth.tone("sine", 760.0, 260.0, 0.4, 0.22, 0.0, 0.02, 0.15))
			_swell(out, Synth.lowpass(Synth.noise(rng, 0.25, 1.0), 1500.0, 500.0), 0.08)
		"plush_win_rare":   # the win tune a fourth higher, with a sparkle on top
			Synth.add(out, 0.0, Synth.seq("tri", [698.0, 880.0, 1047.0, 1397.0, 1760.0, 2093.0], 0.08, 0.11, 0.24))
			for hz in [698.0, 880.0, 1047.0, 1397.0]:
				Synth.add(out, 0.55, Synth.tone("tri", hz, hz, 0.9, 0.07, 0.0, 0.01, 0.6))
			for k in 5:
				var hz := 2637.0 if k % 2 == 0 else 3136.0
				Synth.add(out, 0.65 + 0.12 * k, Synth.tone("sine", hz, hz, 0.14, 0.08, 14.0))
		"heartbeat":   # low health (ActionFeel): lub-dub
			var thump := TurnAudio.heart()
			Synth.add(out, 0.0, thump)
			Synth.add(out, 0.2, thump, 0.65)
		"pot":   # a pot banged at the serpent (BakunawaShow)
			Synth.add(out, 0.0, Synth.tone("sine", 980.0, 940.0, 0.38, 0.35, 9.0))
			Synth.add(out, 0.0, Synth.tone("sine", 1510.0, 1480.0, 0.3, 0.25, 10.0))
			Synth.add(out, 0.0, Synth.noise(rng, 0.03, 0.3))
		"laugh":   # the Bungisngis (BungisngisBrain)
			return Synth.normalize(Synth.laugh(rng), 0.8)
		"snore":   # the Batibat settles on a tower: two heavy breaths, in and out
			for k in 2:
				_swell(out, Synth.lowpass(Synth.noise(rng, 0.8, 1.0), 300.0, 900.0), 0.3)
				Synth.add(out, 0.9 * k, Synth.tone("tri", 70.0, 95.0, 0.5, 0.25, 0.0, 0.12, 0.2))
				Synth.add(out, 0.9 * k + 0.5, Synth.tone("sine", 110.0, 60.0, 0.35, 0.2, 0.0, 0.05, 0.15))
		"gulp":   # the Bal-bal eats: a wet swallow down, then a pleased pop
			Synth.add(out, 0.0, Synth.tone("sine", 420.0, 90.0, 0.22, 0.45, 0.0, 0.005, 0.08))
			Synth.add(out, 0.0, Synth.lowpass(Synth.noise(rng, 0.18, 0.3), 1200.0, 300.0))
			Synth.add(out, 0.3, Synth.tone("tri", 130.0, 330.0, 0.18, 0.35, 0.0, 0.01, 0.08))
		"combo_up":
			Synth.add(out, 0.0, Synth.tone("tri", 523.0, 523.0, 0.16, 0.35, 18.0))
			Synth.add(out, 0.0, Synth.tone("sine", 1046.0, 1046.0, 0.16, 0.18, 18.0))
		"card_pick":
			Synth.add(out, 0.0, Synth.noise(rng, 0.04, 0.2))
			Synth.add(out, 0.0, Synth.tone("sine", 880.0, 880.0, 0.25, 0.22, 12.0))
			Synth.add(out, 0.05, Synth.tone("sine", 1319.0, 1319.0, 0.2, 0.22, 12.0))
		"card_flip":
			_swell(out, Synth.highpass(Synth.noise(rng, 0.12, 1.0), 2500.0), 0.22)
		"claw_start":
			Synth.add(out, 0.0, Synth.seq("square", [262.0, 330.0, 392.0], 0.11, 0.18, 0.18))
		"claw_move":
			_motor(out)
		"claw_drop":
			Synth.add(out, 0.0, Synth.tone("tri", 700.0, 240.0, 0.7, 0.22))
			for k in 2:
				var motor := Synth.buffer(0.3)
				_motor(motor)
				Synth.add(out, 0.3 * k, motor)
		"claw_grab":
			Synth.add(out, 0.0, Synth.noise(rng, 0.03, 0.3))
			Synth.add(out, 0.0, Synth.tone("sine", 180.0, 90.0, 0.2, 0.4, 0.0, 0.002, 0.1))
			Synth.add(out, 0.02, Synth.tone("tri", 500.0, 500.0, 0.1, 0.1))
		"claw_miss":
			Synth.add(out, 0.0, Synth.seq("tri", [392.0, 330.0, 262.0], 0.13, 0.19, 0.25))
		"plush_win":
			Synth.add(out, 0.0, Synth.seq("tri", [523.0, 659.0, 784.0, 1047.0, 1319.0], 0.09, 0.12, 0.28))
			for hz in [523.0, 659.0, 784.0, 1047.0]:
				Synth.add(out, 0.45, Synth.tone("tri", hz, hz, 0.8, 0.075, 0.0, 0.01, 0.5))
			for at in [0.5, 0.65]:
				Synth.add(out, at, Synth.tone("sine", 900.0, 1500.0, 0.1, 0.18))
		"heart_pop":
			Synth.add(out, 0.0, Synth.tone("sine", 420.0, 980.0, 0.14, 0.35, 0.0, 0.002, 0.06))
			Synth.add(out, 0.0, Synth.noise(rng, 0.01, 0.12))
		"bakunawa_rise":
			var low := Synth.tone("sine", 48.0, 48.0, 3.0, 0.5)
			Synth.add(low, 0.0, Synth.lowpass(Synth.tone("saw", 96.0, 96.0, 3.0, 0.5), 600.0, 600.0))
			for i in low.size():
				low[i] *= pow(float(i) / low.size(), 2.0)
			Synth.add(out, 0.0, low)
			Synth.add(out, 0.0, Synth.lowpass(Synth.noise(rng, 3.0, 0.15, 0.0, 2.0), 400.0, 3000.0))
			Synth.add(out, 0.0, Synth.tone("tri", 300.0, 420.0, 3.0, 0.08, 0.0, 1.5, 0.3))
		"bakunawa_roar":
			return Synth.roar(2.4, 70.0, 130.0)
		"bakunawa_bite":
			Synth.add(out, 0.0, Synth.noise(rng, 0.06, 0.6))
			Synth.add(out, 0.0, Synth.tone("sine", 160.0, 40.0, 0.4, 0.6, 0.0, 0.002, 0.2))
			Synth.add(out, 0.0, Synth.tone("saw", 700.0, 250.0, 0.4, 0.2, 8.0))
			return Synth.soft(out)
		"bakunawa_down":
			Synth.add(out, 0.0, Synth.roar(1.4, 130.0, 33.0), 0.8)
			for hz in [784.0, 1047.0]:
				Synth.add(out, 1.5, Synth.tone("sine", hz, hz, 0.7, 0.18, 4.0))
			return Synth.soft(out)
		"cutscene_in":
			_swell(out, Synth.resonator(Synth.noise(rng, 0.9, 1.0), 300.0, 1800.0), 0.22)
		"cutscene_out":
			_swell(out, Synth.resonator(Synth.noise(rng, 0.5, 1.0), 1800.0, 300.0), 0.22)
		"cutscene_hit":
			Synth.add(out, 0.0, Synth.tone("sine", 110.0, 38.0, 0.8, 0.6, 4.0))
			Synth.add(out, 0.0, Synth.tone("tri", 330.0, 330.0, 0.5, 0.2, 8.0))
			Synth.add(out, 0.0, Synth.noise(rng, 0.05, 0.4))
			return Synth.soft(out)
		"victory":
			var notes := [392.0, 523.0, 659.0, 784.0]
			for i in notes.size():
				var hz: float = notes[i]
				Synth.add(out, 0.1 * i, Synth.tone("tri", hz, hz, 1.4 - 0.1 * i, 0.16, 0.0, 0.004, 0.6))
				Synth.add(out, 0.1 * i, Synth.tone("square", hz, hz, 1.4 - 0.1 * i, 0.05, 0.0, 0.004, 0.6))
			for at in [0.0, 0.4]:
				Synth.add(out, at, Synth.tone("sine", 130.0, 62.0, 0.28, 0.4))
			return Synth.soft(out)
		"dawn_swell":
			for hz in [262.0, 330.0, 392.0, 523.0]:
				Synth.add(out, 0.0, Synth.tone("sine", hz, hz, 3.5, 0.1, 0.0, 1.8, 0.9))
			for at in [2.2, 2.6, 3.0]:
				Synth.add(out, at, Synth.seq("sine", [2400.0, 2900.0, 2600.0], 0.05, 0.06, 0.07))
		"ui_tick":
			Synth.add(out, 0.0, Synth.tone("sine", 1500.0, 1500.0, 0.02, 0.18))
		"amb_day":
			var air := Synth.lowpass(Synth.noise(rng, 8.0, 1.0), 500.0, 500.0)
			for i in air.size():
				# Whole cycles over the loop, and faded at both ends, so the loop point does not click.
				var t := float(i) / Synth.RATE
				air[i] *= 0.09 * (0.65 + 0.35 * sin(TAU * t / 4.0)) * minf(1.0, t / 0.05) * minf(1.0, (8.0 - t) / 0.05)
			Synth.add(out, 0.0, air)
			for k in 6:
				var hz := rng.randf_range(2300.0, 3000.0)
				Synth.add(out, 0.6 + 1.2 * k + rng.randf_range(0.0, 0.5), Synth.seq("sine", [hz, hz * 1.2, hz * 1.08], 0.06, 0.07, 0.04))
		"amb_night":
			var cricket := Synth.tone("sine", 4200.0, 4200.0, 0.5, 0.03)
			for i in cricket.size():
				cricket[i] *= 1.0 if fmod(i * 28.0 / Synth.RATE, 1.0) < 0.5 else 0.0
			for k in 6:
				Synth.add(out, 0.1 + 1.2 * k, cricket)
			for at in [2.7, 6.3]:
				Synth.add(out, at, Synth.seq("tri", [210.0, 210.0], 0.18, 0.12, 0.05))
		"trike_by":
			var engine := Synth.noise(rng, 4.0, 1.0)
			var phase := 0.0
			for i in engine.size():
				var u := float(i) / engine.size()
				phase = fmod(phase + 34.0 * (1.06 - 0.12 * u) / Synth.RATE, 1.0)
				engine[i] *= (phase * 2.0 - 1.0) * sin(PI * u)
			Synth.add(out, 0.0, Synth.normalize(Synth.lowpass(engine, 700.0, 700.0), 0.14))
		"karaoke_far":
			var tune := [392.0, 440.0, 523.0, 440.0, 392.0, 330.0, 294.0, 262.0]
			var song := Synth.buffer(6.0)
			for i in tune.size():
				var f: float = tune[i] * (pow(2.0, -30.0 / 1200.0) if i in [2, 5] else 1.0)
				var note := Synth.buffer(0.6)
				var phase := 0.0
				for j in note.size():
					var t := float(j) / Synth.RATE
					phase += f * (1.0 + 0.012 * sin(t * TAU * 5.5)) / Synth.RATE
					note[j] = (absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0) * 0.08 * minf(1.0, t / 0.05) * minf(1.0, (0.6 - t) / 0.15)
				Synth.add(song, 0.6 * i, note)
			Synth.lowpass(song, 600.0, 600.0)
			Synth.add(out, 0.0, song)
			Synth.add(out, 0.25, song, 0.35)
		"rooster":
			var crow := Synth.buffer(0.9)
			var at := 0.0
			for part in [[520.0, 780.0, 0.15], [780.0, 900.0, 0.2], [900.0, 880.0, 0.2], [880.0, 640.0, 0.35]]:
				Synth.add(crow, at, Synth.tone("saw", part[0], part[1], part[2], 0.14, 0.0, 0.01, 0.04))
				at += float(part[2])
			Synth.add(out, 0.0, Synth.lowpass(crow, 2500.0, 2500.0))
	return out


static func _squeak(out: PackedFloat32Array, voice: Array) -> void:
	var hz: float = voice[0]
	match int(voice[1]):
		0:
			Synth.add(out, 0.0, Synth.tone("sine", hz, hz * 1.7, 0.18, 0.3, 0.0, 0.005, 0.07))
		1:
			Synth.add(out, 0.0, Synth.tone("sine", hz * 1.5, hz * 0.85, 0.2, 0.3, 0.0, 0.005, 0.08))
		_:
			for k in 2:
				Synth.add(out, 0.1 * k, Synth.tone("sine", hz * (1.0 + 0.2 * k), hz * (1.35 + 0.2 * k), 0.08, 0.3, 0.0, 0.004, 0.03))
	Synth.add(out, 0.0, Synth.tone("tri", hz * 2.0, hz * 2.0, 0.1, 0.05, 20.0))


## `part` shaped as one half sine (a swish), peaking at `vol`.
static func _swell(out: PackedFloat32Array, part: PackedFloat32Array, vol: float) -> void:
	for i in part.size():
		part[i] *= vol * sin(PI * i / part.size())
	Synth.add(out, 0.0, part)


static func _motor(out: PackedFloat32Array) -> void:
	var motor := Synth.tone("square", 92.0, 92.0, 0.3, 0.12)
	Synth.add(motor, 0.0, Synth.tone("square", 138.0, 138.0, 0.3, 0.12))
	Synth.add(out, 0.0, Synth.lowpass(motor, 900.0, 900.0))


static func _streak(out: PackedFloat32Array, rng: RandomNumberGenerator, n: int) -> void:
	for i in n + 1:
		var hold := 0.2 if i == n else 0.1
		Synth.add(out, 0.07 * i, Synth.tone("tri", STREAK_NOTES[i], STREAK_NOTES[i], hold, 0.28, 0.0, 0.003, hold * 0.8))
	if n >= 4:
		Synth.add(out, 0.07 * n, Synth.highpass(Synth.noise(rng, 0.2, 0.08, 10.0), 3000.0))


static func _step(out: PackedFloat32Array, rng: RandomNumberGenerator, name: String) -> void:
	match name:
		"step_tile":
			Synth.add(out, 0.0, Synth.tone("tri", 420.0, 260.0, 0.07, 0.1, 40.0))
			Synth.add(out, 0.0, Synth.noise(rng, 0.008, 0.1))
		"step_grass":
			_swell(out, Synth.lowpass(Synth.noise(rng, 0.07, 1.0), 1800.0, 1800.0), 0.28)
		"step_stone":
			Synth.add(out, 0.0, Synth.lowpass(Synth.noise(rng, 0.02, 0.14), 3500.0, 3500.0))
			Synth.add(out, 0.0, Synth.tone("sine", 160.0, 160.0, 0.07, 0.1, 40.0))


## The night's three music layers. No chords: they sit under any track.
static func _layer(out: PackedFloat32Array, rng: RandomNumberGenerator, name: String) -> void:
	match name:
		"layer_tension":
			var tick := Synth.noise(rng, 0.012, 0.25)
			var tock := Synth.tone("sine", 2100.0, 2100.0, 0.015, 0.12)
			for k in 12:
				Synth.add(out, 0.5 * k, tick)
				Synth.add(out, 0.5 * k, tock)
			for at in [0.0, 3.0]:
				Synth.add(out, at, Synth.tone("sine", 73.0, 73.0, 0.5, 0.25, 5.0))
				Synth.add(out, at, Synth.tone("tri", 293.0, 293.0, 0.5, 0.25, 7.0))
		"layer_drums":
			var drum := Synth.tone("sine", 130.0, 62.0, 0.28, 0.6, 0.0, 0.002, 0.15)
			Synth.add(drum, 0.0, Synth.tone("tri", 390.0, 240.0, 0.07, 0.25))
			Synth.add(drum, 0.0, Synth.noise(rng, 0.02, 0.2))
			for at in [0.0, 1.2, 1.8, 2.4, 3.6, 4.2, 4.5]:
				Synth.add(out, at, drum, 1.3 if at == 0.0 or at == 2.4 else 1.0)
			var rim := Synth.noise(rng, 0.01, 0.1)
			for k in 8:
				Synth.add(out, 0.6 * k, rim)
		"layer_danger":
			var beat := TurnAudio.heart()
			for at in [0.0, 0.8]:
				Synth.add(out, at, beat)
				Synth.add(out, at + 0.25, beat, 0.65)
			Synth.add(out, 0.0, Synth.tone("sine", 622.0, 622.0, 0.4, 0.06, 0.0, 0.02, 0.1))
			Synth.add(out, 0.8, Synth.tone("sine", 587.0, 587.0, 0.4, 0.06, 0.0, 0.02, 0.1))
