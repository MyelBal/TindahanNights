extends Node
## Procedural audio: every sound effect and both music loops are synthesized at startup (no asset files,
## nothing to license). `play(name, at)` plays a pooled sound, positional when `at` is given.
## Buttons anywhere in the game get hover/click sounds automatically.

const RATE := 22050
const POOL := 24

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _players3d: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next3d := 0
var _music: AudioStreamPlayer
var _decks: Array[AudioStreamPlayer] = []
## Playing level for music (generated loops are normalized; the Music slider sets the bus).
const MUSIC_DB := -7.0
var _music_name := ""
var _music_tween: Tween   # the running fade; a newer change must kill it
var _tasks: Array[int] = []
var _pending := {}   # loops being generated


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.max_distance = 40.0
		p3.unit_size = 6.0
		add_child(p3)
		_players3d.append(p3)
	# Two music players so area changes crossfade (one fades out while the next fades in).
	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Music"
		mp.volume_db = -60.0
		add_child(mp)
		_decks.append(mp)
	_music = _decks[0]
	_build_sfx()
	get_tree().node_added.connect(_on_node_added)


## Play a sound. `at` = world position for 3D sound (or null for UI/2D).
func play(name: String, at: Variant = null, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	var st: AudioStreamWAV = _streams.get(name)
	if st == null:
		return
	var pitch := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	if at is Vector3:
		var p := _players3d[_next3d]
		_next3d = (_next3d + 1) % POOL
		p.stream = st
		p.volume_db = volume_db
		p.pitch_scale = pitch
		if p.is_inside_tree():
			p.global_position = at
		p.play()
	else:
		var p := _players[_next]
		_next = (_next + 1) % POOL
		p.stream = st
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.play()


## Music per area: "title", "day", "night", "boss" (a boss is out), "final" (the finale night and the final
## boss), "forest" (expedition), "memory", or ""
## (silence). Snd.track_for picks it from the phase.
## Your own track wins if it exists: user://music/<name>.ogg (drop-in, no re-export) or res://music/<name>.ogg.
## Otherwise a loop is generated on a worker thread the first time.
func music(name: String) -> void:
	if name == _music_name:
		return
	_music_name = name
	if name == "":
		_new_music_tween().tween_property(_music, "volume_db", -60.0, 1.5)
		return
	if name == "night":
		_generate("boss")   # ready before the first boss shows up
	if _streams.has("music_" + name):
		_start_music(name)
		return
	var own := _own_track(name)
	if own:
		_streams["music_" + name] = own
		_start_music(name)
		return
	_generate(name)


## Build a generated loop on a worker thread (once); it starts if it is still the wanted track.
func _generate(name: String) -> void:
	if _streams.has("music_" + name) or _pending.has(name):
		return
	if name != _music_name:
		var own := _own_track(name)
		if own:
			_streams["music_" + name] = own
			return
	_pending[name] = true
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var w := _make_music(name)
		_music_ready.call_deferred(name, w)))


static func _own_track(name: String) -> AudioStream:
	var user_path := "user://music/%s.ogg" % name
	if FileAccess.file_exists(user_path):
		var st := AudioStreamOggVorbis.load_from_file(user_path)
		if st:
			st.loop = true
			return st
	var res_path := "res://music/%s.ogg" % name
	if ResourceLoader.exists(res_path):
		var st2 = load(res_path)
		if st2 is AudioStreamOggVorbis:
			st2.loop = true
		return st2
	return null


func _music_ready(name: String, w: AudioStreamWAV) -> void:
	_pending.erase(name)
	_streams["music_" + name] = w
	if _music_name == name:
		_start_music(name)


## Crossfade from the current deck to the other one over 2 s (the boss theme cuts in faster).
func _start_music(name: String) -> void:
	var fade := 0.5 if name == "boss" else 2.0
	if "--log" in OS.get_cmdline_user_args():
		print("MUSIC ", name, " t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	var old := _music
	var nxt: AudioStreamPlayer = _decks[1] if _music == _decks[0] else _decks[0]
	nxt.stream = _streams["music_" + name]
	nxt.volume_db = -50.0
	nxt.pitch_scale = 1.0   # the loading turn drags a deck down to a crawl
	nxt.play()
	_music = nxt
	var tw := _new_music_tween().set_parallel(true)
	tw.tween_property(nxt, "volume_db", MUSIC_DB, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(old.stop)


## One fade at a time: an older one left running ends by stopping its "old" deck, which a quick second
## change has since made the playing one (the music then went silent for good).
func _new_music_tween() -> Tween:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	return _music_tween


## Never let a music generation thread outlive the game (that crashed the exit).
func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.mouse_entered.connect(func() -> void: play("hover", null, -14.0, 0.02))
		# A soft thock as the board sinks, the click when it fires (on release).
		n.button_down.connect(func() -> void: play("press", null, -10.0, 0.03))
		n.pressed.connect(func() -> void: play("click", null, -6.0, 0.02))
		UiKit.hold_until_release(n)


# ------------------------------------------------------------------ synthesis

func _build_sfx() -> void:
	_streams.shoot = _wav(_mix([_tone(900, 260, 0.09, "square", 0.35), _tone(0, 0, 0.06, "noise", 0.35)]))
	_streams.hit = _wav(_mix([_tone(220, 90, 0.08, "tri", 0.6), _tone(0, 0, 0.04, "noise", 0.25)]))
	_streams.kill = _wav(_mix([_tone(300, 60, 0.28, "square", 0.35), _tone(0, 0, 0.22, "noise", 0.3)]))
	_streams.coin = _wav(_seq([[1320, 0.06], [1760, 0.12]], "square", 0.25))
	_streams.kaching = _wav(_mix([_seq([[1568, 0.05], [2093, 0.05], [2637, 0.22]], "tri", 0.45), _tone(0, 0, 0.05, "noise", 0.15)]))
	_streams.bell = _wav(_mix([_tone(1760, 1740, 0.6, "sine", 0.35, 0.002, 0.55), _tone(2637, 2600, 0.5, "sine", 0.15, 0.002, 0.45)]))
	_streams.click = _wav(_tone(1200, 900, 0.03, "square", 0.25))
	_streams.press = _wav(_mix([_tone(260, 140, 0.05, "sine", 0.5, 0.001, 0.04), _tone(0, 0, 0.012, "noise", 0.12, 0.001, 0.01)]))
	_streams.hover = _wav(_tone(1800, 1800, 0.02, "sine", 0.2))
	_streams.error = _wav(_seq([[220, 0.08], [180, 0.14]], "square", 0.3))
	_streams.take = _wav(_tone(600, 750, 0.05, "tri", 0.35))
	_streams.thud = _wav(_mix([_tone(120, 50, 0.18, "sine", 0.7), _tone(0, 0, 0.06, "noise", 0.2)]))
	# A far firework: a low boom and a long soft crackle (Noche Buena, chapter 6).
	_streams.firework = _wav(_mix([_tone(90, 40, 0.35, "sine", 0.5), _tone(0, 0, 0.9, "noise", 0.18, 0.05, 0.8)]))
	_streams.build = _wav(_mix([_seq([[523, 0.08], [659, 0.08], [784, 0.16]], "square", 0.25), _tone(110, 60, 0.2, "sine", 0.5)]))
	_streams.evolve = _wav(_mix([_seq([[523, 0.08], [659, 0.08], [784, 0.08], [1047, 0.08], [1319, 0.3]], "square", 0.25), _tone(1200, 3000, 0.6, "sine", 0.15)]))
	# The final boss's cutscene: the ground groaning before the cave breaks; a searchlight's heavy switch.
	_streams.rumble = _wav(_mix([_tone(42, 26, 2.6, "sine", 0.7, 0.5, 1.3), _tone(0, 0, 2.6, "noise", 0.16, 0.6, 1.2)]))
	_streams.clunk = _wav(_mix([_tone(95, 55, 0.16, "square", 0.4, 0.001, 0.14), _tone(0, 0, 0.05, "noise", 0.45)]))
	_streams.boom = _wav(_mix([_tone(160, 30, 0.5, "sine", 0.8, 0.001, 0.45), _tone(0, 0, 0.45, "noise", 0.5, 0.001, 0.4)]))
	_streams.zap = _wav(_mix([_tone(2400, 600, 0.18, "saw", 0.3), _tone(0, 0, 0.15, "noise", 0.25)]))
	_streams.magic = _wav(_mix([_tone(700, 1400, 0.22, "sine", 0.35), _tone(1050, 2100, 0.22, "tri", 0.2)]))
	_streams.chime = _wav(_mix([_tone(1318, 1318, 0.5, "sine", 0.25, 0.005, 0.45), _tone(1976, 1976, 0.4, "sine", 0.12, 0.005, 0.35)]))
	_streams.hurt = _wav(_mix([_tone(330, 160, 0.18, "square", 0.35), _tone(0, 0, 0.1, "noise", 0.2)]))
	_streams.wave = _wav(_mix([_tone(110, 110, 0.9, "saw", 0.25, 0.08, 0.5), _tone(165, 165, 0.9, "saw", 0.18, 0.08, 0.5), _tone(220, 220, 0.9, "sine", 0.2, 0.08, 0.5)]))
	# Morning radio jingle: bright two-bar tune with a bell on top.
	_streams.jingle = _wav(_mix([
		_seq([[784, 0.12], [988, 0.12], [1175, 0.12], [988, 0.12], [1319, 0.24], [1175, 0.12], [1568, 0.45]], "tri", 0.26),
		_seq([[392, 0.36], [494, 0.36], [587, 0.6]], "sine", 0.16),
	]))
	_streams.dawn = _wav(_seq([[523, 0.15], [659, 0.15], [784, 0.15], [1047, 0.5]], "tri", 0.3))
	# A boss arrives: a deep hit, a dissonant brass cluster swelling, a rising rush of noise.
	_streams.boss_sting = _wav(_mix([_tone(110, 28, 1.4, "sine", 0.7, 0.001, 1.2), _tone(0, 0, 0.5, "noise", 0.35, 0.001, 0.45),
		_tone(146.8, 146.8, 1.6, "saw", 0.12, 0.05, 1.0), _tone(155.6, 155.6, 1.6, "saw", 0.1, 0.05, 1.0),
		_tone(207.7, 207.7, 1.6, "saw", 0.1, 0.05, 1.0), _tone(400, 2400, 1.2, "noise", 0.08, 0.6, 0.3)]))
	# The aswang's lunge: a sharp hit and a shriek that starts at full volume (no fade in).
	_streams.stab = _wav(_mix([_tone(2200, 900, 0.35, "saw", 0.3, 0.0005, 0.25), _tone(1650, 700, 0.35, "square", 0.14, 0.0005, 0.25),
		_tone(0, 0, 0.25, "noise", 0.4, 0.0005, 0.2), _tone(90, 40, 0.3, "sine", 0.6, 0.0005, 0.25)]))
	# A screech for the aswang's jumpscare: a falling howl over a rasp.
	_streams.scream = _wav(_mix([_tone(1200, 380, 0.9, "saw", 0.32, 0.01, 0.5), _tone(900, 250, 0.85, "square", 0.12, 0.01, 0.5),
		_tone(0, 0, 0.9, "noise", 0.3, 0.005, 0.6)]))
	_streams.laugh = _wav(_laugh())
	_streams.bark = _wav(_mix([_tone(520, 300, 0.09, "saw", 0.35), _tone(0, 0, 0.05, "noise", 0.2)]))
	_streams.meow = _wav(_mix([_tone(720, 520, 0.28, "tri", 0.3, 0.02, 0.2), _tone(1080, 760, 0.28, "sine", 0.1, 0.02, 0.2)]))
	_streams.chirp = _wav(_seq([[2400, 0.05], [2900, 0.05], [2600, 0.07]], "sine", 0.22))
	_streams.bikebell = _wav(_mix([_seq([[2349, 0.07], [0, 0.04], [2349, 0.07], [0, 0.04]], "sine", 0.3),
		_seq([[3136, 0.07], [0, 0.04], [3136, 0.07], [0, 0.04]], "sine", 0.12)]))   # kring kring
	_streams.horn = _wav(_mix([_seq([[392, 0.13], [0, 0.06], [392, 0.2]], "square", 0.22), _seq([[494, 0.13], [0, 0.06], [494, 0.2]], "square", 0.16)]))   # beep beep
	_streams.fridge = _wav(_mix([_tone(90, 90, 0.35, "sine", 0.4), _tone(0, 0, 0.3, "noise", 0.08)]))


## A monster's laugh (the loading screen's last beat): seven quick "ha"s falling in pitch, then a long one,
## a growl an octave under each and a rasp of noise over it.
func _laugh() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(1.6 * RATE))
	var t0 := 0.0
	for i in 8:
		var long := i == 7
		var dur := 0.42 if long else 0.11
		var f0 := 330.0 - i * 18.0
		var n := int(dur * RATE)
		var start := int(t0 * RATE)
		var phase := 0.0
		for j in n:
			if start + j >= out.size():
				break
			var k := float(j) / n
			var t := float(j) / RATE
			var f := f0 * (1.12 - 0.3 * k) * (1.0 + 0.05 * sin(t * 42.0))
			phase += f / RATE
			var saw := fmod(phase, 1.0) * 2.0 - 1.0
			var low := fmod(phase * 0.5, 1.0) * 2.0 - 1.0
			var v := saw * 0.45 + low * 0.35 + sin(phase * TAU * 3.0) * 0.15 + randf_range(-0.3, 0.3)
			var env := minf(1.0, k / 0.08) * minf(1.0, (1.0 - k) / (0.5 if long else 0.3))
			out[start + j] += v * env * 0.42
		t0 += dur + 0.045
	return out


var _babble_cache := {}


## A customer's babble voice for `text` (Babble.plan), played at `at` (world position) or in 2D.
## Cached per line and voice, so repeated lines cost nothing.
func babble(text: String, seed_value: int, aswang := false, at: Variant = null, voice := "") -> void:
	var key := "%s|%d|%s|%s" % [text, seed_value, aswang, voice]
	var st: AudioStreamWAV = _babble_cache.get(key)
	if st == null:
		st = _wav(_babble_samples(text, seed_value, aswang, voice))
		if _babble_cache.size() > 64:
			_babble_cache.clear()
		_babble_cache[key] = st
	_streams["_babble"] = st
	play("_babble", at, 2.0 if aswang else -1.0, 0.0)


## The final boss's voice: his lines are built on a worker thread when his cutscene starts (the screen is
## dark then) and played by index when each is spoken. `dur` is each line's length in seconds.
var _demon_lines: Array[AudioStreamWAV] = []
var _demon_task := -1


func demon_prepare(lines: Array, dur: float) -> void:
	if _demon_task >= 0 or lines.is_empty():
		return
	_demon_lines.clear()
	_demon_lines.resize(lines.size())
	var text := lines.duplicate()
	_demon_task = WorkerThreadPool.add_task(func() -> void:
		_roar_ready.call_deferred(_roar_samples(2.6))
		for i in text.size():
			_demon_ready.call_deferred(i, _demon_samples(str(text[i]), dur)))
	_tasks.append(_demon_task)


func _roar_ready(samples: PackedFloat32Array) -> void:
	_streams["_roar"] = _wav(samples)


## The final boss's roar (built with his voice by demon_prepare; silent if it is not ready).
func roar() -> void:
	if _streams.has("_roar"):
		play("_roar", null, 8.0, 0.0)


## His roar: three growling voices that swell, crack upward and fall away, over a sub that drops, with an echo.
static func _roar_samples(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((dur + 0.8) * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var n := int(dur * RATE)
	var phase := [0.0, 0.0, 0.0]
	var detune := [1.0, 1.503, 0.747]
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var f := lerpf(52.0, 96.0, smoothstep(0.0, 0.3, k)) * lerpf(1.0, 0.45, smoothstep(0.45, 1.0, k))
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
	var peak := 0.001
	for v in out:
		peak = maxf(peak, absf(v))
	for i in out.size():
		out[i] = out[i] / peak * 0.95
	return out


func _demon_ready(i: int, samples: PackedFloat32Array) -> void:
	if i < _demon_lines.size():
		_demon_lines[i] = _wav(samples)
	if i == _demon_lines.size() - 1:
		WorkerThreadPool.wait_for_task_completion(_demon_task)
		_tasks.erase(_demon_task)
		_demon_task = -1


## A voice from below at a dawn (OmenRules): one line in the final boss's voice, built off the main thread and
## played once it is ready (a moment after the dawn screen opens). A newer line replaces one still being built.
var _omen_text := ""
var _omen_tasks := {}   # task id -> true while it runs


func omen(text: String, dur: float) -> void:
	if text.is_empty():
		return
	_omen_text = text
	var id := WorkerThreadPool.add_task(func() -> void:
		_omen_ready.call_deferred(text, _demon_samples(text, dur)))
	_omen_tasks[id] = true
	_tasks.append(id)


func _omen_ready(text: String, samples: PackedFloat32Array) -> void:
	# A task is waited on once, when it is done (one that finishes later is waited here next time, or at exit).
	for id in _omen_tasks.keys():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_omen_tasks.erase(id)
			_tasks.erase(id)
	if text != _omen_text:
		return   # a newer line was asked for
	_streams["_omen"] = _wav(samples)
	play("_omen", null, 6.0, 0.0)


func demon(i: int) -> void:
	if i < 0 or i >= _demon_lines.size() or _demon_lines[i] == null:
		return
	_streams["_demon"] = _demon_lines[i]
	play("_demon", null, 6.0, 0.0)


## Slow, deep and wrong: the babble's syllables stretched over `dur`, on a 50 Hz growl (a saw, a sine an
## octave under it, breath noise) that sags at the end of every syllable, low-passed, over a sub drone,
## with two echoes behind it as if from a cave.
static func _demon_samples(text: String, dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((dur + 0.9) * RATE))
	var stretch := dur / Babble.duration(text, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text)
	for syl in Babble.plan(text, 7, true):
		var start := int(float(syl.t) * stretch * RATE)
		var n := int(float(syl.len) * stretch * RATE)
		var f := 50.0 * lerpf(0.9, 1.12, clampf((float(syl.pitch) - 0.8) / 0.5, 0.0, 1.0))
		var phase := 0.0
		var lp := 0.0
		for i in n:
			if start + i >= out.size():
				break
			var k := float(i) / n
			phase += f * (1.0 - 0.22 * k * k) / RATE
			var saw := fmod(phase, 1.0) * 2.0 - 1.0
			var x := saw * 0.55 + sin(phase * PI) * 0.6 + rng.randf_range(-0.3, 0.3)
			lp += (x - lp) * 0.12
			var env := minf(1.0, k / 0.15) * minf(1.0, (1.0 - k) / 0.4)
			out[start + i] += lp * env * 0.9
	for i in out.size():   # the drone under the whole line
		var t := float(i) / RATE
		out[i] += sin(t * TAU * 33.0) * 0.18 * minf(1.0, t / 0.4) * minf(1.0, (out.size() - i) / (0.5 * RATE))
	var dry := out.duplicate()
	for tap in [[0.23, 0.42], [0.47, 0.22]]:
		var d := int(float(tap[0]) * RATE)
		for i in range(d, out.size()):
			out[i] += dry[i - d] * float(tap[1])
	var peak := 0.001
	for v in out:
		peak = maxf(peak, absf(v))
	for i in out.size():
		out[i] = out[i] / peak * 0.92
	return out


func _babble_samples(text: String, seed_value: int, aswang: bool, voice := "") -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int((Babble.duration(text, aswang) + 0.15) * RATE))
	var f0 := Babble.base_hz(seed_value, aswang, voice)
	var shaky := voice.ends_with("elder")  # elders' voices tremble a little
	for syl in Babble.plan(text, seed_value, aswang):
		var start := int(float(syl.t) * RATE)
		var n := int(float(syl.len) * RATE)
		var f := f0 * float(syl.pitch)
		var phase := 0.0
		for i in n:
			if start + i >= out.size():
				break
			var t := float(i) / RATE
			var k := float(i) / n
			# A little pitch bend per syllable ("mwa", "blub") and a vowel-ish second harmonic.
			var fi := f * (1.0 + 0.18 * sin(k * PI)) * (1.0 + (0.04 * sin(t * 38.0) if aswang else 0.0)) * (1.0 + (0.035 * sin(t * 31.0) if shaky else 0.0))
			phase += fi / RATE
			var tri := absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
			var v := tri * 0.7 + sin(phase * TAU * 2.0) * 0.3
			if aswang:
				v = v * 0.6 + (fmod(phase, 1.0) * 2.0 - 1.0) * 0.4 + randf_range(-0.35, 0.35)  # rasp
			var env := minf(1.0, k / 0.12) * minf(1.0, (1.0 - k) / 0.35)
			out[start + i] += v * env * 0.32
	return out


func _tone(f0: float, f1: float, dur: float, wave: String, vol: float, attack := 0.004, release := -1.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var rel := dur * 0.6 if release < 0.0 else release
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / dur)
		phase += f / RATE
		var v := 0.0
		match wave:
			"sine": v = sin(phase * TAU)
			"square": v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"saw": v = fmod(phase, 1.0) * 2.0 - 1.0
			"tri": v = absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
			"noise": v = randf_range(-1.0, 1.0)
		var env := minf(1.0, t / attack) * clampf((dur - t) / rel, 0.0, 1.0)
		out[i] = v * vol * env
	return out


func _seq(notes: Array, wave: String, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for nt in notes:
		out.append_array(_tone(nt[0], nt[0], nt[1], wave, vol, 0.003, nt[1] * 0.8))
	return out


func _mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		for i in p.size():
			out[i] += p[i]
	return out


func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	if loop:
		# Music loops: normalize to a healthy level (the generated parts sum to quiet peaks).
		var peak := 0.0001
		for v in samples:
			peak = maxf(peak, absf(v))
		var g := 0.8 / peak
		for i in samples.size():
			samples[i] *= g
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w


## 8-bar loops. Day: warm plucked pentatonic over soft chords. Night: low drone, heartbeat drum, eerie bells.
## Title: music-box waltz. Forest: bamboo marimba with wood blocks and bird calls. Memory: slow warm piano.
func _make_music(name: String) -> AudioStreamWAV:
	match name:
		"title":
			return _make_title()
		"forest":
			return _make_forest()
		"memory":
			return _make_memory()
		"night":
			return _make_night()
		"boss", "final":   # "final" ships as res://music/final.ogg; without it, the boss theme
			return _make_boss()
	var bpm := 92.0 if name == "day" else 70.0
	var beat := 60.0 / bpm
	var bars := 8
	var total := int(bars * 4 * beat * RATE)
	var out := PackedFloat32Array()
	out.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1225 if name == "day" else 1031
	if name == "day":
		var chords := [[261.6, 329.6, 392.0], [220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [196.0, 246.9, 293.7]]
		var scale := [523.3, 587.3, 659.3, 784.0, 880.0, 1046.5]
		for bar in bars:
			var ch: Array = chords[bar % 4]
			for note in ch:
				_add(out, int(bar * 4 * beat * RATE), _tone(note, note, beat * 4.0, "sine", 0.05, 0.3, beat * 3.0))
			for b in 8:
				if rng.randf() < 0.7:
					var f: float = scale[rng.randi() % scale.size()]
					_add(out, int((bar * 4 + b * 0.5) * beat * RATE), _tone(f, f, beat * 0.45, "tri", 0.07, 0.003, beat * 0.4))
	else:
		for bar in bars:
			var root := 55.0 if bar % 4 < 2 else 49.0
			_add(out, int(bar * 4 * beat * RATE), _tone(root, root, beat * 4.0, "saw", 0.04, 0.5, beat * 3.5))
			_add(out, int(bar * 4 * beat * RATE), _tone(root * 1.5, root * 1.5, beat * 4.0, "sine", 0.05, 0.5, beat * 3.5))
			for b in 4:
				_add(out, int((bar * 4 + b) * beat * RATE), _tone(70, 40, 0.18, "sine", 0.22, 0.002, 0.16))
				if b == 0 or b == 2:
					_add(out, int((bar * 4 + b + 0.25) * beat * RATE), _tone(60, 38, 0.14, "sine", 0.14, 0.002, 0.12))
			if rng.randf() < 0.6:
				var f: float = [659.3, 698.5, 830.6, 987.8][rng.randi() % 4]
				_add(out, int((bar * 4 + 2.5) * beat * RATE), _tone(f, f, beat * 2.0, "sine", 0.035, 0.01, beat * 1.8))
	return _wav(out, true)


func _blank(bars: int, beats_per_bar: int, beat: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(bars * beats_per_bar * beat * RATE))
	return out


## Music box in 3/4: bell melody over a soft arpeggio (C, Am, F, G).
func _make_title() -> AudioStreamWAV:
	var beat := 60.0 / 84.0
	var out := _blank(8, 3, beat)
	var chords := [[261.6, 329.6, 392.0], [220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [196.0, 246.9, 293.7]]
	var melody := [[784.0, 659.3, 784.0], [880.0, 784.0, 659.3], [698.5, 659.3, 587.3], [587.3, 659.3, 784.0],
		[784.0, 880.0, 1046.5], [987.8, 880.0, 784.0], [698.5, 880.0, 784.0], [659.3, 587.3, 523.3]]
	for bar in 8:
		var ch: Array = chords[bar % 4]
		for b in 3:
			var t0 := int((bar * 3 + b) * beat * RATE)
			_add(out, t0, _tone(ch[b] * 0.5, ch[b] * 0.5, beat * 1.5, "sine", 0.06, 0.01, beat * 1.3))
			var f: float = melody[bar][b]
			_add(out, t0, _tone(f, f, beat * 1.2, "sine", 0.06, 0.002, beat * 1.1))
			_add(out, t0, _tone(f * 2.0, f * 2.0, beat * 0.6, "sine", 0.015, 0.002, beat * 0.5))
	return _wav(out, true)


## Forest: bamboo marimba (D minor pentatonic), wood blocks, a shaker, and bird calls.
func _make_forest() -> AudioStreamWAV:
	var beat := 60.0 / 104.0
	var out := _blank(8, 4, beat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var scale := [293.7, 349.2, 392.0, 440.0, 523.3, 587.3]
	var bass := [146.8, 146.8, 174.6, 130.8]
	for bar in 8:
		var b0: float = bass[bar % 4]
		_add(out, int(bar * 4 * beat * RATE), _tone(b0, b0, beat * 1.6, "tri", 0.09, 0.004, beat * 1.4))
		_add(out, int((bar * 4 + 2) * beat * RATE), _tone(b0 * 1.5, b0 * 1.5, beat * 1.2, "tri", 0.06, 0.004, beat))
		for s8 in 8:
			var t := int((bar * 4 + s8 * 0.5) * beat * RATE)
			if rng.randf() < 0.62:
				var f: float = scale[rng.randi() % scale.size()]
				_add(out, t, _tone(f, f, beat * 0.35, "sine", 0.08, 0.001, beat * 0.3))
				_add(out, t, _tone(f * 4.0, f * 4.0, 0.03, "sine", 0.02, 0.001, 0.025))
			if s8 % 2 == 1:
				_add(out, t, _tone(0, 0, 0.04, "noise", 0.025, 0.001, 0.035))
		if bar % 2 == 1:
			_add(out, int((bar * 4 + 1.5) * beat * RATE), _tone(880, 840, 0.05, "sine", 0.06, 0.001, 0.04))
			_add(out, int((bar * 4 + 3) * beat * RATE), _tone(700, 650, 0.05, "sine", 0.05, 0.001, 0.04))
		if rng.randf() < 0.5:
			var bt := int((bar * 4 + rng.randf_range(0.5, 3.5)) * beat * RATE)
			_add(out, bt, _tone(2600, 3400, 0.09, "sine", 0.025, 0.003, 0.07))
			_add(out, bt + int(0.12 * RATE), _tone(3000, 3800, 0.08, "sine", 0.02, 0.003, 0.06))
	return _wav(out, true)


## Night (serious): D minor at a slow 60. A low drone that rubs a half step against itself, a heartbeat
## (lub-dub) on every beat, a deep gong every two bars, a ticking clock, cold bells on the tritone (A + Eb)
## and a slow rising swell into bars 4 and 8. Dread, not a lullaby.
func _make_night() -> AudioStreamWAV:
	var beat := 1.0
	var out := _blank(8, 4, beat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1031
	for bar in 8:
		var t0 := int(bar * 4 * beat * RATE)
		var root := 73.4 if bar % 4 < 2 else 69.3   # D2, then down a half step to C#2: unease
		_add(out, t0, _tone(root * 0.5, root * 0.5, beat * 4.0, "saw", 0.05, 0.6, beat * 3.0))
		_add(out, t0, _tone(root, root, beat * 4.0, "sine", 0.07, 0.6, beat * 3.0))
		_add(out, t0, _tone(root * 1.06, root * 1.06, beat * 4.0, "sine", 0.025, 1.2, beat * 2.5))   # the rub
		for b in 4:
			var tb := int((bar * 4 + b) * beat * RATE)
			_add(out, tb, _tone(68, 38, 0.2, "sine", 0.3, 0.002, 0.18))                    # lub
			_add(out, tb + int(0.26 * RATE), _tone(58, 34, 0.16, "sine", 0.2, 0.002, 0.14))  # dub
			for h in 2:   # the clock
				_add(out, tb + int(h * 0.5 * beat * RATE), _tone(0, 0, 0.018, "noise", 0.03 if h == 0 else 0.018, 0.001, 0.015))
		if bar % 2 == 0:   # gong: a low tone with an off-harmonic partial
			_add(out, t0, _tone(98.0, 96.0, beat * 6.0, "sine", 0.09, 0.005, beat * 5.5))
			_add(out, t0, _tone(270.5, 268.0, beat * 3.0, "sine", 0.03, 0.005, beat * 2.8))
		if rng.randf() < 0.75:   # cold bells on the tritone
			var tt := int((bar * 4 + 1.5 + rng.randi_range(0, 1)) * beat * RATE)
			_add(out, tt, _tone(880.0, 880.0, beat * 2.5, "sine", 0.04, 0.003, beat * 2.3))
			_add(out, tt + int(0.18 * RATE), _tone(622.3, 622.3, beat * 2.5, "sine", 0.035, 0.003, beat * 2.3))
		if bar % 4 == 3:   # a slow swell rising into the next phrase
			_add(out, t0, _tone(146.8, 155.6, beat * 4.0, "saw", 0.035, beat * 3.2, beat * 0.6))
			_add(out, t0, _tone(220.0, 233.1, beat * 4.0, "saw", 0.025, beat * 3.2, beat * 0.6))
	return _wav(out, true)


## Boss: D minor at 138, driving. A 16th-note bass ostinato, war drums (kick on every beat, toms on the
## off-beats, a snare crack on 2 and 4), brass-like stabs on each bar (Dm, Bb, C, A: the A major chord
## pulls back hard to D) and a high alarm figure on the last bars.
func _make_boss() -> AudioStreamWAV:
	var beat := 60.0 / 138.0
	var out := _blank(8, 4, beat)
	var s16 := beat * 0.25
	var roots := [73.4, 58.3, 65.4, 55.0]   # D2, Bb1, C2, A1
	var chords := [[293.7, 349.2, 440.0], [233.1, 293.7, 349.2], [261.6, 329.6, 392.0], [220.0, 277.2, 329.6]]
	var riff := [1.0, 1.0, 2.0, 1.0, 1.0, 1.5, 1.0, 1.335]   # octave and fifth jumps in the ostinato
	for bar in 8:
		var r: float = roots[bar % 4]
		for i in 16:
			var t := int((bar * 16 + i) * s16 * RATE)
			var f: float = r * float(riff[i % 8])
			_add(out, t, _tone(f, f, s16 * 0.9, "saw", 0.07, 0.002, s16 * 0.6))
			_add(out, t, _tone(f * 0.5, f * 0.5, s16 * 0.9, "square", 0.03, 0.002, s16 * 0.6))
		for b in 4:
			var tb := int((bar * 4 + b) * beat * RATE)
			_add(out, tb, _tone(90, 42, 0.22, "sine", 0.34, 0.001, 0.2))   # kick
			_add(out, tb + int(beat * 0.5 * RATE), _tone(140, 90, 0.16, "sine", 0.16, 0.001, 0.14))   # tom
			if b == 1 or b == 3:
				_add(out, tb, _tone(0, 0, 0.14, "noise", 0.16, 0.001, 0.12))   # snare crack
				_add(out, tb, _tone(220, 180, 0.08, "tri", 0.08, 0.001, 0.07))
		var ch: Array = chords[bar % 4]
		var t0 := int(bar * 4 * beat * RATE)
		for k in [0.0, 1.5, 3.0] if bar % 2 == 0 else [0.0, 2.5]:   # stabs
			for n in ch:
				_add(out, t0 + int(k * beat * RATE), _tone(n, n, beat * 0.5, "saw", 0.035, 0.004, beat * 0.4))
				_add(out, t0 + int(k * beat * RATE), _tone(n * 0.5, n * 0.5, beat * 0.5, "square", 0.015, 0.004, beat * 0.4))
		if bar >= 6:   # the alarm
			for i in 8:
				var fa := 1174.7 if i % 2 == 0 else 1108.7
				_add(out, t0 + int(i * 0.5 * beat * RATE), _tone(fa, fa, beat * 0.4, "square", 0.022, 0.002, beat * 0.3))
	return _wav(out, true)


## Memory: slow warm piano-like chords (F, C, Dm, Bb) with a sparse melody.
func _make_memory() -> AudioStreamWAV:
	var beat := 60.0 / 66.0
	var out := _blank(8, 4, beat)
	var chords := [[174.6, 220.0, 261.6], [130.8, 196.0, 261.6], [146.8, 174.6, 220.0], [116.5, 146.8, 174.6]]
	var melody := [698.5, 659.3, 587.3, 523.3, 587.3, 659.3, 523.3, 440.0]
	for bar in 8:
		var ch: Array = chords[bar % 4]
		for i in ch.size():
			var f: float = ch[i]
			var t := int((bar * 4 + i * 0.5) * beat * RATE)
			_add(out, t, _tone(f, f, beat * 3.5, "sine", 0.05, 0.004, beat * 3.3))
			_add(out, t, _tone(f * 2.0, f * 2.0, beat * 2.0, "sine", 0.015, 0.004, beat * 1.8))
		var m: float = melody[bar]
		_add(out, int((bar * 4 + 2) * beat * RATE), _tone(m, m, beat * 1.8, "sine", 0.055, 0.003, beat * 1.6))
		_add(out, int((bar * 4 + 2) * beat * RATE), _tone(m * 2.0, m * 2.0, beat * 0.8, "sine", 0.012, 0.003, beat * 0.7))
	return _wav(out, true)


func _add(out: PackedFloat32Array, at: int, part: PackedFloat32Array) -> void:
	for i in part.size():
		var j := at + i
		if j >= out.size():
			return
		out[j] += part[i]
