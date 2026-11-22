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
var _music_name := ""
var _tasks: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
		var p3 := AudioStreamPlayer3D.new()
		p3.max_distance = 40.0
		p3.unit_size = 6.0
		add_child(p3)
		_players3d.append(p3)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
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


## "day", "night" or "" (silence). Loops are generated on a worker thread the first time.
func music(name: String) -> void:
	if name == _music_name:
		return
	_music_name = name
	if name == "":
		create_tween().tween_property(_music, "volume_db", -60.0, 1.5)
		return
	if _streams.has("music_" + name):
		_start_music(name)
		return
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var w := _make_music(name)
		_music_ready.call_deferred(name, w)))


func _music_ready(name: String, w: AudioStreamWAV) -> void:
	_streams["music_" + name] = w
	if _music_name == name:
		_start_music(name)


func _start_music(name: String) -> void:
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -60.0, 0.8)
	tw.tween_callback(func() -> void:
		_music.stream = _streams["music_" + name]
		_music.play())
	tw.tween_property(_music, "volume_db", -15.0, 1.6)


## Never let a music generation thread outlive the game (that crashed the exit).
func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.mouse_entered.connect(func() -> void: play("hover", null, -14.0, 0.02))
		n.pressed.connect(func() -> void: play("click", null, -6.0, 0.02))


# ------------------------------------------------------------------ synthesis

func _build_sfx() -> void:
	_streams.shoot = _wav(_mix([_tone(900, 260, 0.09, "square", 0.35), _tone(0, 0, 0.06, "noise", 0.35)]))
	_streams.hit = _wav(_mix([_tone(220, 90, 0.08, "tri", 0.6), _tone(0, 0, 0.04, "noise", 0.25)]))
	_streams.kill = _wav(_mix([_tone(300, 60, 0.28, "square", 0.35), _tone(0, 0, 0.22, "noise", 0.3)]))
	_streams.coin = _wav(_seq([[1320, 0.06], [1760, 0.12]], "square", 0.25))
	_streams.kaching = _wav(_mix([_seq([[1568, 0.05], [2093, 0.05], [2637, 0.22]], "tri", 0.45), _tone(0, 0, 0.05, "noise", 0.15)]))
	_streams.bell = _wav(_mix([_tone(1760, 1740, 0.6, "sine", 0.35, 0.002, 0.55), _tone(2637, 2600, 0.5, "sine", 0.15, 0.002, 0.45)]))
	_streams.click = _wav(_tone(1200, 900, 0.03, "square", 0.25))
	_streams.hover = _wav(_tone(1800, 1800, 0.02, "sine", 0.2))
	_streams.error = _wav(_seq([[220, 0.08], [180, 0.14]], "square", 0.3))
	_streams.take = _wav(_tone(600, 750, 0.05, "tri", 0.35))
	_streams.thud = _wav(_mix([_tone(120, 50, 0.18, "sine", 0.7), _tone(0, 0, 0.06, "noise", 0.2)]))
	_streams.build = _wav(_mix([_seq([[523, 0.08], [659, 0.08], [784, 0.16]], "square", 0.25), _tone(110, 60, 0.2, "sine", 0.5)]))
	_streams.evolve = _wav(_mix([_seq([[523, 0.08], [659, 0.08], [784, 0.08], [1047, 0.08], [1319, 0.3]], "square", 0.25), _tone(1200, 3000, 0.6, "sine", 0.15)]))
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
	_streams.bark = _wav(_mix([_tone(520, 300, 0.09, "saw", 0.35), _tone(0, 0, 0.05, "noise", 0.2)]))
	_streams.fridge = _wav(_mix([_tone(90, 90, 0.35, "sine", 0.4), _tone(0, 0, 0.3, "noise", 0.08)]))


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


## 16-bar loops. Day: warm plucked pentatonic over soft chords. Night: low drone, heartbeat drum, eerie bells.
func _make_music(name: String) -> AudioStreamWAV:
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


func _add(out: PackedFloat32Array, at: int, part: PackedFloat32Array) -> void:
	for i in part.size():
		var j := at + i
		if j >= out.size():
			return
		out[j] += part[i]
