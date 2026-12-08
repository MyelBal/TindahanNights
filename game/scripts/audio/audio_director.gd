class_name AudioDirector
extends Node
## What the sound does by itself, from watching the game (a child of Sfx, so world.gd needs no line): the night's
## music layers, day and night ambience, my footsteps, the cheer for a cleared wave, ducking the music under the
## loud moments, and a limiter so nothing clips. Everything in the world is read null-safe.

const TICK := 0.25            # the mix is decided 4 times a second
const STEP_TICK := 0.05
const NEAR_M := 16.0
const DOOR := Vector3(0.0, 0.0, -4.5)   # the store's door
const DUCK_ATTACK := 0.08
const DUCK_RELEASE := 0.5
## Sound -> [music duck in dB, seconds]. Voices are ducked for their own length by Sfx.
const DUCKS := {"_omen": [-9.0, 2.5], "_demon": [-9.0, 2.5], "_roar": [-9.0, 2.5],
	"boss_sting": [-7.0, 1.4], "victory": [-7.0, 1.4], "bakunawa_roar": [-9.0, 2.5]}

var sfx: Node   # the Sfx autoload (my parent)
var _layers := {}   # name -> AudioStreamPlayer
var _level := {"tension": 0.0, "drums": 0.0, "danger": 0.0}
var _target := {"tension": 0.0, "drums": 0.0, "danger": 0.0}
var _ambience: AudioStreamPlayer
var _tick := 0.0
var _step_tick := 0.0
var _next_street := 20.0
var _last_pos := Vector3.INF
var _walked := 0.0
var _crowd := false           # more than 3 creatures were out
var _clear_for := 0.0
var _cheer_wait := 0.0
var _amplify: AudioEffectAmplify
var _ducks: Array = []        # [[db, seconds left]]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name in _level:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		add_child(p)
		_layers[name] = p
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "SFX"
	add_child(_ambience)
	_amplify = _bus_effect("Music", AudioEffectAmplify.new()) as AudioEffectAmplify
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	_bus_effect("Master", limiter)
	var gs := get_node_or_null("/root/GameState")
	if gs:
		gs.event.connect(_on_event)


## The bus's effect of this class, added once (a reloaded scene must not stack them).
static func _bus_effect(bus: String, effect: AudioEffect) -> AudioEffect:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return null
	for k in AudioServer.get_bus_effect_count(i):
		if AudioServer.get_bus_effect(i, k).get_class() == effect.get_class():
			return AudioServer.get_bus_effect(i, k)
	AudioServer.add_bus_effect(i, effect)
	return effect


## Lower the music by `db` for `sec` seconds (the deepest active duck wins).
func duck(db: float, sec: float) -> void:
	if db < 0.0 and sec > 0.0:
		_ducks.append([db, sec])


func heard(name: String) -> void:
	var d: Array = DUCKS.get(name, [])
	if not d.is_empty():
		duck(d[0], d[1])


func _process(delta: float) -> void:
	_run_ducks(delta)
	for name in _layers:
		_run_layer(name, delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick += TICK
		_watch(TICK)
	_step_tick -= delta
	if _step_tick <= 0.0:
		_step_tick = STEP_TICK
		_footsteps()


func _run_ducks(delta: float) -> void:
	var deepest := 0.0
	for i in range(_ducks.size() - 1, -1, -1):
		_ducks[i][1] -= delta
		if _ducks[i][1] <= 0.0:
			_ducks.remove_at(i)
		else:
			deepest = minf(deepest, _ducks[i][0])
	if _amplify == null:
		return
	var sec := DUCK_ATTACK if deepest < _amplify.volume_db else DUCK_RELEASE
	_amplify.volume_db = move_toward(_amplify.volume_db, deepest, delta * 9.0 / sec)


func _run_layer(name: String, delta: float) -> void:
	var p: AudioStreamPlayer = _layers[name]
	_level[name] = MusicMix.smooth(_level[name], _target[name], delta)
	if _level[name] <= 0.0:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(maxf(_level[name], 0.001)) + float(MusicMix.TRIM_DB[name])
	if not p.playing:
		var st: AudioStreamWAV = sfx.bank("layer_" + name)
		if st:
			p.stream = st
			p.play()


func _game() -> Node:
	return get_tree().current_scene


## Creatures alive on the field; `near_to` also counts the ones within NEAR_M of me or the store door.
func _creatures(scene: Node, near_to: Vector3) -> Vector2i:
	var live := 0
	var near := 0
	var enemies := scene.get_node_or_null("Enemies")
	if enemies:
		for e in enemies.get_children():
			if e is Node3D and Player._alive(e):
				live += 1
				var at: Vector3 = e.global_position
				if at.distance_to(near_to) < NEAR_M or at.distance_to(DOOR) < NEAR_M:
					near += 1
	return Vector2i(live, near)


func _me(scene: Node) -> Player:
	var players := scene.get_node_or_null("Players")
	return players.get_node_or_null(str(multiplayer.get_unique_id())) as Player if players else null


func _watch(dt: float) -> void:
	var scene := _game()
	var gs := get_node_or_null("/root/GameState")
	var playing: bool = scene != null and gs != null and scene.get("_in_game") == true
	var s: Dictionary = gs.s if playing else {}
	var phase := str(s.get("phase", ""))
	var quiet: bool = not playing or scene.get("_in_memory") == true or is_instance_valid(scene.get("_loading")) \
			or is_instance_valid(scene.get("_cap_layer"))
	var final_out: bool = playing and is_instance_valid(scene.get("_final_scene"))
	var prep := int(s.get("night", {}).get("prep", 0))
	var count := Vector2i.ZERO
	if phase == "night" and not quiet:
		var me := _me(scene)
		count = _creatures(scene, me.global_position if me else DOOR)
	_target = MusicMix.mix({"phase": phase, "prep": prep, "near": count.y, "quiet": quiet or final_out,
		"bosses": int(scene.get("_bosses_out")) if playing else 0,
		"finale": playing and CampaignRules.night_kind(s) == "finale",
		"hp": float(s.get("store_hp", 1)) / maxf(1.0, StoreRules.store_hp_max(s)) if phase == "night" else 1.0})
	_watch_wave(count.x, phase == "night" and prep <= 0 and not quiet and not final_out, dt)
	_watch_ambience("" if quiet else phase, prep, float(s.get("clock", 0.0)), dt)


## A cleared wave has no event of its own: a crowd that is suddenly gone is one.
func _watch_wave(live: int, fighting: bool, dt: float) -> void:
	_cheer_wait = maxf(0.0, _cheer_wait - dt)
	if not fighting:
		_crowd = false
		return
	if live > 3:
		_crowd = true
	_clear_for = _clear_for + dt if live == 0 else 0.0
	if _crowd and _clear_for >= 0.75 and _cheer_wait <= 0.0:
		_crowd = false
		_cheer_wait = 12.0
		sfx.play("victory", null, -6.0, 0.0)


func _watch_ambience(phase: String, prep: int, clock: float, dt: float) -> void:
	var bed := ""
	var db := 0.0
	if phase == "day":
		bed = "amb_day"
		db = -22.0
	elif phase == "dawn" or (phase == "night" and prep > 0):
		bed = "amb_night"
		db = -24.0
	if bed == "":
		_ambience.stop()
		return
	var st: AudioStreamWAV = sfx.bank(bed)
	if st and (_ambience.stream != st or not _ambience.playing):
		_ambience.stream = st
		_ambience.volume_db = db
		_ambience.play()
	if phase != "day":
		return
	_next_street -= dt
	if _next_street > 0.0:
		return
	_next_street = randf_range(18.0, 35.0)
	var roll := randf()
	var street := "trike_by" if roll < 0.45 else ("chirp" if roll < 0.75 or clock < 0.5 else "karaoke_far")
	sfx.play(street, null, -18.0)


## What is underfoot: the store's tiles by day, the road's stones, otherwise grass.
static func surface(pos: Vector3, phase: String) -> String:
	if phase == "day" and absf(pos.x) < 5.0 and pos.z > -12.0 and pos.z < -4.0:
		return "step_tile"
	if absf(pos.z - TownBuilder.road_z(pos.x)) < 2.0:
		return "step_stone"
	return "step_grass"


func _footsteps() -> void:
	var scene := _game()
	var gs := get_node_or_null("/root/GameState")
	var me: Player = null
	if scene and gs and scene.get("_in_game") == true and scene.get("_in_memory") != true:
		me = _me(scene)
	if me == null or me.downed or bool(gs.s.get("riding", {}).get(me.name, false)):
		_last_pos = Vector3.INF
		return
	var pos := me.global_position
	var moved := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() if _last_pos.is_finite() else 0.0
	_last_pos = pos
	if moved > 3.0:   # a teleport (a portal, a respawn), not a walk
		_walked = 0.0
		return
	_walked += moved
	if _walked >= (1.25 if moved / STEP_TICK > 5.0 else 0.95):
		_walked = 0.0
		sfx.play(surface(pos, str(gs.s.get("phase", ""))), null, -18.0, 0.12)


func _on_event(name: String, _data: Dictionary) -> void:
	if name == "day_start":
		sfx.play("rooster", null, -14.0)
	elif name == "dawn":
		sfx.play("dawn_swell", null, -6.0, 0.0)
