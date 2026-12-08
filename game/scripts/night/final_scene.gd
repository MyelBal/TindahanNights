class_name FinalScene
extends Node3D
## The final boss's entrance, played on every peer from the host's "final_boss" event and timed by its own
## clock against FinalBossRules.BEATS: letterbox, the town's lights die, spotlights wake and sweep onto the
## cave, the ground shakes, the cave (and its twin beside it) blows apart, he climbs with his creatures out of
## the pit it leaves, speaks, raises his arms, then his name and the fight. The pit stays until he is gone. Only the look lives here: the host's NightDirector runs the same clock for what matters
## (he is untargetable and held in place until "awake"). The spotlights stay on him until he falls.

const STORE := Vector3(0, 0, -8)    # the store's middle: the spotlights stand between it and the cave
const WAKE_POSE_HOLD := 1.8        # seconds he keeps his raised arms after he wakes, under the camera's first move
const BAR_SHARE := 0.11             # letterbox bar height, a share of the screen height
const SPOT_COLOR := Color("dfe6ff")
const SPOT_ENERGY := 9.0
const SPOT_SWEEP := 3.0             # seconds the spotlights take from the sky down to the cave
const DARK_EXPOSURE := 0.38         # the cutscene camera's exposure once the lights die
const TITLE_SEC := 3.6

var world: Node3D
var boss_type := ""
var lane := ""
var intro := false        # the host's word: this is his first time, play his entrance (BossEntranceCam)
var rot_floor := 0.0      # the entrance's decay wave left the rot this far out: it never shrinks back

var _t := 0.0
var _beat := ""
var _face := Vector3.ZERO           # the cave's face (its mouth, on the town side)
var _out := Vector3.FORWARD         # from the town into the cave, flat
var _town := Vector3.BACK           # and back out toward the town
var _side := Vector3.RIGHT
var _boss: Node3D
var _cam: Camera3D
var _attrs: CameraAttributesPractical
var _look := Vector3.ZERO            # where the camera looks, smoothed
var _shake := 0.0
var _ui: CanvasLayer
var _bars: Array[ColorRect] = []
var _bar_k := 0.0                   # the letterbox: 0 gone, 1 full
var _sub: Label
var _line := -1
var _title: VBoxContainer
var _title_t := -1.0
var _beam_level := 1.0
var _beam_mat: ShaderMaterial          # the searchlights' shaft shader, dimmed once the sky goes red
var _spots: Array[Node3D] = []      # pivots (each holds a SpotLight3D and its beam), aimed every frame
var _spot_k := 0.0                  # how far the spotlights are up (0 off, 1 full)
var _aim: Array[Vector3] = []
var _cave_glow: OmniLight3D
var _pit_at := Vector3.ZERO         # the pit's middle, on the ground
var _pit_r := 0.0
var _pit: MeshInstance3D
var _pit_k := 0.0                   # how far it is open
var _caves: Array[Node3D] = []      # the caves that break, shaken in the rumble and hidden from the burst on
var _cave_home: Array[Vector3] = []
var _warn_mark: MeshInstance3D      # the ground cracking open between them
var _embers: CPUParticles3D
var _climb_hit := 0                 # how many of SitanClimb.IMPACTS have landed
var _shot_id := ""                  # the shot on screen (a new one is a cut)
var _fire: OmniLight3D              # the burning ground lighting his front as he climbs out over it
var _shed: CPUParticles3D           # stones and embers falling off him as he climbs
var _climbing := {}                 # creature -> seconds since it showed at the pit
var _dust: CPUParticles3D
var _cutscene := true               # false once he wakes: the camera, bars and lock are handed back
var _fading := false
var _bar: FinalBossBar
var _view_ray: PhysicsRayQueryParameters3D
var _view_t := 0.0                  # seconds to the next clear-view check
var _view_lift := 0.0               # how far the camera rises over what blocks the shot
var _death_dir := Vector3.ZERO      # from his body toward the death scene's camera: the most open side
var _cast_t := 0.0                  # seconds left of his casting pose (he stands rooted, staff high)
var _red := 0.0                     # the nightmare's strength (World.nightmare)
var _rot_r := 0.0                   # the rot's front, metres from the cave
var _heal_t := -1.0                 # seconds into healing once he is down (-1: not yet)
var _heal_from := 0.0
var _death_t := -1.0                # seconds into his death scene (-1: he still stands)
var _corpse: Node3D                 # his body, handed over by the Zombie when he fell
var _rig := {}                      # its parts (body, head, arms, legs, staff, meshes, scale)
var _corpse_at := Vector3.ZERO      # where he fell
var _core: OmniLight3D              # the light cracking out of him
var _white: ColorRect               # the burst's flash over the screen
var _title_len := TITLE_SEC
var _hidden: Array[CanvasLayer] = []   # the world's UI layers this scene hid (the HUD keeps several)
var _skip_hold: FinalSkipHold


func _ready() -> void:
	add_to_group(&"final_scene")   # the Zombie hands his body here when he falls
	_out = CaveMouth.out_dir(lane)
	_out.y = 0.0
	_out = _out.normalized()
	_town = -_out
	_side = _town.cross(Vector3.UP).normalized()
	_pit_at = FinalBossRules.pit_at(lane)
	_pit_r = FinalBossRules.pit_r(lane)
	_face = _pit_at - _out * CaveMouth.FACE_IN
	var paths = world.get("_lane_paths")
	if is_instance_valid(paths):
		paths.settle()   # the caves he breaks stand whole from his first frame, never half risen
	for l in FinalBossRules.broken_caves(lane):
		var c: Node3D = world._caves.get(l)
		if c:
			_caves.append(c)
			_cave_home.append(c.position)
	_build_camera()
	_build_ui()
	_build_spots()
	_build_cave_fx()
	Sfx.demon_prepare(FinalBossRules.all_lines(boss_type), FinalBossRules.LINE_SEC - 0.25)
	_take_screen()
	Snd.music(world, "")
	for i in world._lamps.size():   # the town's lights die, one after another
		var l: Light3D = world._lamps[i]
		var tw := create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(l, "light_energy", 0.12, 0.25)


## The boss on this peer (spawned by the host, replicated): looked up until he shows.
func _find_boss() -> void:
	if is_instance_valid(_boss):
		return
	var en: Node = world.get_node_or_null("Enemies")
	if en == null:
		return
	for e in en.get_children():
		if str(e.get("type")) == boss_type:
			_boss = e
			return


## His entrance holds the screen (until he wakes): the phone's controls step away too (World.touch_context).
func owns_screen() -> bool:
	return _cutscene


## A cutscene owns the screen: the player stands still and the world's UI layers hide (the HUD keeps several).
func _take_screen() -> void:
	if is_instance_valid(world._me):
		world._me.set_locked(true)
	for l: CanvasLayer in world.find_children("*", "CanvasLayer", true, false):
		if l.visible and not is_ancestor_of(l):
			l.visible = false
			_hidden.append(l)


func _process(delta: float) -> void:
	_t += delta
	_find_boss()
	var beat := FinalBossRules.beat_at(_t) if _cutscene else "fight"
	if _death_t >= 0.0:
		_death_t += delta
		beat = "die_" + FinalBossRules.death_beat_at(_death_t)
		_tick_corpse(delta)
	if beat != _beat:
		if world._args.has("log"):
			print("FINAL beat %s at %.1f" % [beat, _t])
		_on_beat(beat)
		_beat = beat
	_tick_spots(delta)
	_tick_cave(delta)
	_tick_climb(delta)
	_tick_rot(delta)
	if _cast_t > 0.0:
		_cast_t -= delta
		if _cast_t <= 0.0 and not _cutscene:
			_pose("")
	if _cutscene:
		_tick_camera(delta)
		_tick_subtitles()
	_bar_k = move_toward(_bar_k, 1.0 if _cutscene else 0.0, delta * 1.6)
	_layout_bars()
	_tick_title(delta)
	_tick_skip_hold(delta)
	if not _cutscene and _bar == null and is_instance_valid(_boss) and not _fading and _death_t < 0.0:
		_bar = FinalBossBar.new().setup(_boss, boss_type)
		_bar.modulate.a = 0.0
		_ui.add_child(_bar)
		create_tween().tween_property(_bar, "modulate:a", 1.0, 1.2)


func _on_beat(beat: String) -> void:
	match beat:
		"spotlights":
			Snd.play(world, "clunk", null, 2.0)
		"rumble":
			Snd.play(world, "rumble", null, 4.0)
			_dust.emitting = true
			_shake = 0.35
			_warn_mark = FxKit.ground("unmaking", Color("ff4a1e"), _pit_r + 1.0)
			add_child(_warn_mark)
			_warn_mark.global_position = _pit_at + Vector3(0, PIT_Y, 0)
		"burst":
			_burst()
		"speak":
			_shake = 0.0
			if is_instance_valid(_boss):
				_boss.climb = -1.0
			_stop_shed()
			_pose("speak")
		"bleed":
			_pose("raise")
			Snd.play(world, "boss_sting", null, 3.0)
			world.shake_at(_face, 0.5, 80.0)
		"awake":
			_wake()
		"die_crack":
			Snd.play(world, "rumble", null, 4.0)
			_shake = 0.5
		"die_burst":
			_burst_corpse()
		"die_title":
			_show_title(["VICTORY", "The dark is broken. Dawn is coming."], Color("ffd166"), 4.0)
			Snd.play(world, "dawn", null, 0.0)
		"die_end":
			_hand_back()
			get_tree().create_timer(1.5).timeout.connect(queue_free)


func _pose(p: String) -> void:
	if is_instance_valid(_boss):
		_boss.set("pose", p)


# ------------------------------------------------------------------ the camera

func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_attrs = CameraAttributesPractical.new()
	_cam.attributes = _attrs
	_cam.cull_mask &= ~HpBar3D.LAYER   # no floating HP numbers in his scenes
	add_child(_cam)
	var s := _shot("dark")
	_cam.global_position = s[0]
	_look = s[1]
	_cam.look_at(_look)
	_cam.fov = s[2]
	world.set_cutscene_camera(_cam)
	create_tween().tween_property(_attrs, "exposure_multiplier", DARK_EXPOSURE, 1.4)


## Where the camera wants to be for `beat`: [position, look-at point, fov].
func _shot(beat: String) -> Array:
	var b := _boss.global_position if is_instance_valid(_boss) and _boss.is_inside_tree() else FinalBossRules.pit_side(lane, FinalBossRules.REST_OUT)   # a partner's copy leaves the tree as he dies
	var up := Vector3.UP
	if beat.begins_with("die_"):
		var c := _corpse_at
		if _death_dir == Vector3.ZERO:
			_death_dir = _open_side(c)
			if is_instance_valid(_corpse):   # he dies facing the lens (the cut to the kneel hides the turn)
				_corpse.global_rotation.y = atan2(_death_dir.x, _death_dir.z)
		var t := _death_dir
		var sd := t.cross(Vector3.UP).normalized()
		match beat:
			"die_kneel":
				return [c + t * 15.0 + up * 4.0 + sd * 4.0, c + up * 4.5, 40.0]
			"die_crack":
				return [c + t * 11.0 + up * 5.0 + sd * 2.0, c + up * 4.0, 36.0]
			"die_burst":
				return [c + t * 24.0 + up * 11.0 + sd * 3.0, c + up * 3.0, 55.0]
		return [c + t * 30.0 + up * 18.0 - sd * 8.0, c, 55.0]
	match beat:
		"dark", "spotlights":   # high over the town, the cave far ahead under the beams
			return [_face + _town * 26.0 + up * 11.0 + _side * 7.0, _face + up * 2.0, 52.0]
		"rumble":
			return [_face + _town * 16.0 + up * 4.5 + _side * 3.5, _face + up * 2.6, 56.0]
		"burst":
			return _climb_shot(_t - float(FinalBossRules.BEATS.burst))
		"speak":                # his face
			return [b + _town * 17.0 + up * 7.0 + _side * 3.0, b + up * 7.0, 34.0]
		"bleed":                # pull back high: the town under the red sky
			return [b + _town * 22.0 + up * 12.0 - _side * 6.0, b + up * 5.0, 60.0]
	return [_cam.global_position, b, _cam.fov]


## The shots of his climb, each a cut: the blast wide; high over the rim as his hands come up out of the fire; low
## at the rim as he looks up; under his foot; before him as he walks; his roar. Within a shot the camera creeps in.
func _climb_shot(c: float) -> Array:
	var rim := FinalBossRules.pit_side(lane, 0.0)
	var up := Vector3.UP
	if c < 1.0:
		return [rim + _town * (16.0 - c) + up * 5.5 + _side * 4.0, rim + _out * 3.0 + up * 3.0, 58.0, "blast"]
	if c < SitanClimb.SLIP + 0.25:
		var k := (c - 1.0) / 2.2
		return [rim + _town * (8.6 - 1.6 * k) + up * (7.2 - 1.4 * k) + _side * (3.2 - 1.0 * k), rim - _town * 1.2 + up * 0.6, 54.0, "hands"]
	if c < SitanClimb.LOOK + 0.85:
		var k := (c - SitanClimb.SLIP - 0.25) / 1.4
		return [rim + _town * (9.4 - 1.5 * k) + up * 1.5 + _side * 1.2, rim - _town * 1.5 + up * (1.5 + 0.8 * k), 46.0, "look"]
	if c < SitanClimb.FOOT2_HIT + 0.1:
		var k := (c - SitanClimb.LOOK - 0.85) / 1.6
		return [rim + _town * (11.0 + 1.6 * k) + up * 1.5 + _side * 4.5, rim + up * (3.6 + 1.0 * k), 64.0, "foot"]
	if c < SitanClimb.STEP2_HIT + 0.2:
		var z := SitanClimb.REST_Z * clampf((c - SitanClimb.FOOT2_HIT) / 1.5, 0.0, 1.0)
		return [rim + _town * (18.5 + z * 0.5) + up * 2.6 + _side * 3.0, rim + _town * z + up * 5.4, 56.0, "walk"]
	var e := clampf((c - SitanClimb.STEP2_HIT - 0.2) / 2.0, 0.0, 1.0)
	var at := rim + _town * SitanClimb.REST_Z
	return [at + _town * (16.0 - 2.5 * e) + up * 2.6 + _side * 2.0, at + up * 6.0, 56.0, "roar"]


func _tick_camera(delta: float) -> void:
	var s := _shot(_beat)
	var id: String = s[3] if s.size() > 3 else ""
	if id != "" and id != _shot_id:   # a cut: no glide between the climb's shots
		_cam.global_position = s[0]
		_look = s[1]
		_cam.fov = s[2]
		_view_t = 0.0
	_shot_id = id
	var k := 1.0 - exp(-delta * (0.9 if _beat in ["dark", "spotlights", "bleed", "die_burst", "die_title", "die_end"] else 1.8))
	var drift := Vector3(sin(_t * 0.31), sin(_t * 0.23) * 0.4, cos(_t * 0.27)) * 0.35
	_view_t -= delta
	if _view_t <= 0.0:
		_view_t = 0.2
		_view_lift = _clear_lift(s[0], s[1])
	var pos: Vector3 = _cam.global_position.lerp(s[0] + Vector3(0, _view_lift, 0) + drift, k)
	_shake = move_toward(_shake, 0.0, delta * (0.08 if _beat != "burst" else 0.9))
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.5
	_cam.global_position = pos
	_look = _look.lerp(s[1], minf(1.0, k * 1.4))
	_cam.look_at(_look + jolt)
	_cam.fov = lerpf(_cam.fov, float(s[2]), k)


## User: "either sitan will be blocked in the camera by some object or camera will adjust not be blocked so
## it gets clear view". How far above `want` the camera must sit to see `look` past walls, roofs and trees
## (the lowest of a few steps; 0 when nothing is in the way, the last step if every one is blocked).
func _clear_lift(want: Vector3, look: Vector3) -> float:
	if _view_ray == null:
		_view_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, VIEW_MASK)
	if is_instance_valid(_boss) and _boss is CollisionObject3D:
		_view_ray.exclude = [(_boss as CollisionObject3D).get_rid()]
	var space := get_world_3d().direct_space_state
	_view_ray.from = look
	for lift in [0.0, 3.0, 6.0, 10.0, 15.0]:
		_view_ray.to = want + Vector3(0, lift, 0)
		if space.intersect_ray(_view_ray).is_empty():
			return lift
	return 15.0


## Every solid thing (walls, rails, roofs, trees, towers): what may stand between the lens and him.
const VIEW_MASK := 0xFFFFF


## The side of `c` the death scene films from: toward the store if that is open, else the nearest open
## turn from it (he can fall against a house: the lens must not end up behind its porch rail). A side is open
## when rays from his chest and from his knees reach both the close-up and the far camera spots.
func _open_side(c: Vector3) -> Vector3:
	var home := Vector3(STORE.x - c.x, 0.0, STORE.z - c.z)
	var base := home.normalized() if home.length() > 1.0 else _town
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, VIEW_MASK)
	for deg in [0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180]:
		var d := base.rotated(Vector3.UP, deg_to_rad(float(deg)))
		var clear := true
		for from in [c + Vector3(0, 4.0, 0), c + Vector3(0, 1.5, 0)]:
			for to in [c + d * 11.0 + Vector3(0, 5.0, 0), c + d * 15.0 + Vector3(0, 4.0, 0), c + d * 24.0 + Vector3(0, 11.0, 0)]:
				q.from = from
				q.to = to
				if not space.intersect_ray(q).is_empty():
					clear = false
		if clear:
			return d
	return base


# ------------------------------------------------------------------ letterbox, subtitles, the title card

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	for i in 2:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(r)
		_bars.append(r)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	_sub.add_theme_font_size_override("font_size", 30)
	_sub.add_theme_color_override("font_color", Color("e9c6bb"))
	_sub.add_theme_color_override("font_outline_color", Color("1a0606"))
	_sub.add_theme_constant_override("outline_size", 10)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_sub)
	_title = VBoxContainer.new()
	_title.alignment = BoxContainer.ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.modulate.a = 0.0
	var parts := str(FinalBossRules.NAMES.get(boss_type, boss_type)).split(", ")
	for i in parts.size():
		var l := Label.new()
		l.text = parts[i].to_upper() if i == 0 else parts[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 96 if i == 0 else 34)
		l.add_theme_color_override("font_color", Color("c81e1e") if i == 0 else Color("e9c6bb"))
		l.add_theme_color_override("font_outline_color", Color("0c0303"))
		l.add_theme_constant_override("outline_size", 18 if i == 0 else 10)
		_title.add_child(l)
	_ui.add_child(_title)
	_skip_hold = FinalSkipHold.new()
	_skip_hold.held.connect(func() -> void: GameState.request("final_skip", [int(GameState.s.get("day", 0))]))
	_ui.add_child(_skip_hold)


## The hold hint sits in the lower letterbox bar, and goes with the speech.
func _tick_skip_hold(delta: float) -> void:
	if _skip_hold == null:
		return
	if not _cutscene or _death_t >= 0.0:
		_skip_hold.queue_free()
		_skip_hold = null
		return
	var here := GameState.present_players() if multiplayer.is_server() else WindowLines.peers(GameState.s)
	_skip_hold.players = here.size()
	_skip_hold.voters = FinalBossRules.skip_votes(GameState.s, here)
	if world._args.has("final-hold") and _t >= float(world._args["final-hold"]):
		_skip_hold.press("test")   # screenshots: hold from this second of the speech on
	_skip_hold.step(delta, is_instance_valid(world._pause) and world._pause.is_open())
	var safe := Touch.safe_rect()
	_skip_hold.position = safe.end - _skip_hold.size - Vector2(24, 12)
	_skip_hold.queue_redraw()


## Every peer, from the host's "final_skipped": every player held, so his words end now. What the skipped beats
## would have left behind (the broken caves, the pit, him out of it with his arms up) is put in place, then this
## clock stands at "awake" and _process wakes him: the flight leaves from where the camera is, with no cut.
func skip_speech() -> void:
	if not _cutscene or _death_t >= 0.0 or _t >= float(FinalBossRules.BEATS.awake):
		return
	if _pit == null:
		if _warn_mark == null:
			_on_beat("rumble")
		_burst()
	_climb_hit = SitanClimb.IMPACTS.size()
	_on_beat("speak")   # his climb is over and nothing falls off him any more
	_show_boss(true)
	_pose("raise")
	Sfx.demon_stop()
	_t = float(FinalBossRules.BEATS.awake)


func _layout_bars() -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := vp.y * BAR_SHARE * ease(_bar_k, 0.6)
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(vp.x, h)
	_bars[1].position = Vector2(0, vp.y - h)
	_bars[1].size = Vector2(vp.x, h)
	_sub.position = Vector2(vp.x * 0.1, vp.y - vp.y * BAR_SHARE - 96.0)
	_sub.size = Vector2(vp.x * 0.8, 90.0)
	# 90% wide and zooming about its centre: its slow push-in (scale up to ~1.1) stays on screen (--fit-check).
	var flying := BossEntranceCam.is_playing()   # then his name sits low, off his face, and his health bar waits
	if _bar:
		_bar.visible = not flying
	_title.position = Vector2(vp.x * 0.05, vp.y * (0.56 if flying else 0.3))
	_title.size = Vector2(vp.x * 0.9, vp.y * 0.3)
	_title.pivot_offset = _title.size * 0.5
	_bars[0].visible = _bar_k > 0.0
	_bars[1].visible = _bar_k > 0.0


## His words come word by word, as slow as the voice; the line stays a moment after the voice ends.
func _tick_subtitles() -> void:
	var lines: Array = FinalBossRules.all_lines(boss_type)
	var i := FinalBossRules.line_at(_t, boss_type)
	var start := float(FinalBossRules.BEATS.speak) + i * FinalBossRules.LINE_SEC
	if _death_t >= 0.0:   # his last words, while he kneels
		i = lines.size() - 1 if _death_t >= 0.6 and _death_t < 0.6 + FinalBossRules.LINE_SEC else -1
		start = _t - _death_t + 0.6
	if i != _line:
		_line = i
		if i >= 0:
			Sfx.demon(i)
	if i < 0:
		_sub.text = ""
		return
	var words := str(lines[i]).split(" ")
	var into := (_t - start) / (FinalBossRules.LINE_SEC * 0.8)
	var n := clampi(int(ceil(clampf(into, 0.0, 1.0) * words.size())), 1, words.size())
	_sub.text = " ".join(words.slice(0, n))


func _tick_title(delta: float) -> void:
	if _title_t < 0.0:
		return
	_title_t += delta
	var a := clampf(_title_t / 0.6, 0.0, 1.0) * clampf((_title_len - _title_t) / 1.0, 0.0, 1.0)
	_title.modulate.a = a
	_title.scale = Vector2.ONE * (1.0 + _title_t * 0.02)
	if _title_t >= _title_len:
		_title_t = -1.0
		_title.visible = false


# ------------------------------------------------------------------ the spotlights

## Three searchlights between the store and the cave, pointing at the sky until they wake.
func _build_spots() -> void:
	# A shader, not a flat additive cone: it fades at its silhouette and along its length, so there is no wedge
	# edge and no disc where the cone is cut (SearchBeam shader).
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://shaders/search_beam.gdshader")
	var beam_mat := _beam_mat
	var housing := BoxMesh.new()
	housing.size = Vector3(0.7, 0.5, 0.9)
	var housing_mat := StandardMaterial3D.new()
	housing_mat.albedo_color = Color("2b2f36")
	housing.material = housing_mat
	var base := STORE + (_face - STORE) * 0.35
	base.y = 0.0
	for i in 3:
		var at := base + _side * (float(i) - 1.0) * 7.5 + Vector3(0, 0.6, 0)
		var stand := MeshInstance3D.new()
		stand.mesh = housing
		stand.position = at - Vector3(0, 0.35, 0)
		add_child(stand)
		var pivot := Node3D.new()
		pivot.position = at
		add_child(pivot)
		var l := SpotLight3D.new()
		l.light_color = SPOT_COLOR
		l.light_energy = 0.0
		l.spot_range = 90.0
		l.spot_angle = 6.5
		l.spot_attenuation = 0.4
		l.shadow_enabled = false
		pivot.add_child(l)
		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.height = 60.0
		cone.top_radius = 60.0 * tan(deg_to_rad(6.5))
		cone.bottom_radius = 0.25
		cone.radial_segments = 16
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		cone.material = beam_mat
		beam.mesh = cone
		beam.rotation.x = -PI / 2.0   # the cylinder's +Y (its wide end) down the pivot's -Z, like the light
		beam.position = Vector3(0, 0, -30.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		pivot.add_child(beam)
		_spots.append(pivot)
		_aim.append(_sky(at, i))


## Where spotlight `i` points while asleep: up and leaning out over the town (never straight up: look_at
## needs a direction that is not along its up vector).
func _sky(at: Vector3, i: int) -> Vector3:
	return at + _side * (float(i) - 1.0) * 8.0 + _town * 8.0 + Vector3(0, 40.0, 0)


func _tick_spots(delta: float) -> void:
	var on := _t >= float(FinalBossRules.BEATS.spotlights) and not _fading
	_spot_k = move_toward(_spot_k, 1.0 if on else 0.0, delta * (3.0 if on else 0.8))
	var sweep := clampf((_t - float(FinalBossRules.BEATS.spotlights)) / SPOT_SWEEP, 0.0, 1.0)
	# The shafts step back once he raises his arms and the sky turns red: they read as moonlit mist, not as lamps.
	var dim := 0.3 if _t >= float(FinalBossRules.BEATS.bleed) else 1.0
	_beam_level = move_toward(_beam_level, dim, delta * 0.8)
	_beam_mat.set_shader_parameter("level", _beam_level)
	var target := _face + Vector3(0, 3.0, 0)
	if is_instance_valid(_boss) and _t >= float(FinalBossRules.BEATS.burst) + 1.0:
		target = _body_at() + Vector3(0, 3.5 if _beat == "speak" else 5.5, 0)   # his chest while he speaks: the bone face stays in shadow
	if _death_t >= 0.0:
		target = _corpse_at + Vector3(0, 3.0, 0)
	for i in _spots.size():
		var pivot := _spots[i]
		var wander := Vector3(sin(_t * 0.7 + i * 2.1), sin(_t * 0.5 + i) * 0.5, cos(_t * 0.6 + i * 1.3)) * (1.5 if _cutscene else 2.5)
		var want := target + wander
		if sweep < 1.0:
			want = _sky(pivot.global_position, i).lerp(want, ease(sweep, -1.8))
		_aim[i] = _aim[i].lerp(want, 1.0 - exp(-delta * 4.0))
		if pivot.global_position.distance_to(_aim[i]) > 0.1:
			pivot.look_at(_aim[i])
		var flick := 1.0 if _t > float(FinalBossRules.BEATS.spotlights) + 0.5 + i * 0.2 else float(randf() > 0.5)
		var l := pivot.get_child(0) as SpotLight3D
		l.light_energy = SPOT_ENERGY * _spot_k * flick * (0.5 if _beat == "burst" else 1.0)   # in his climb the fire lights him
		# The beam ends a little past what it lights (a 60 m cone showed its far rim as a disc behind him),
		# and hides in the face close-up, where the lens sits among the cones.
		var beam := pivot.get_child(1) as MeshInstance3D
		var k := clampf((pivot.global_position.distance_to(_aim[i]) + 3.0) / 60.0, 0.05, 1.0)
		beam.scale = Vector3.ONE * k
		beam.position = Vector3(0, 0, -30.0 * k)
		beam.visible = _spot_k * flick > 0.05 and not _beat in ["speak", "die_kneel", "die_crack"] and (_beat != "burst" or _shot_id == "blast")   # no cones across a close-up


# ------------------------------------------------------------------ the cave breaking

func _build_cave_fx() -> void:
	_cave_glow = OmniLight3D.new()
	_cave_glow.light_color = Color("ff3218")
	_cave_glow.light_energy = 0.0
	_cave_glow.omni_range = 14.0
	_cave_glow.shadow_enabled = false
	_cave_glow.position = _pit_at + Vector3(0, 2.0, 0)
	add_child(_cave_glow)
	_fire = OmniLight3D.new()
	_fire.light_color = Color("ff8a4a")
	_fire.light_energy = 0.0
	_fire.omni_range = 18.0
	_fire.shadow_enabled = false
	add_child(_fire)
	_dust = CPUParticles3D.new()
	_dust.position = _face + Vector3(0, 3.5, 0)
	_dust.emitting = false
	_dust.amount = 90
	_dust.lifetime = 1.8
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(_pit_r, 0.6, 1.0)
	_dust.gravity = Vector3(0, -6.0, 0)
	_dust.direction = _town
	_dust.spread = 25.0
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.4
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color = Color(0.45, 0.4, 0.38, 0.7)
	q.material = qm
	_dust.mesh = q
	add_child(_dust)


func _tick_cave(delta: float) -> void:
	var want := 0.0
	if _t >= float(FinalBossRules.BEATS.rumble):
		want = 12.0 if _beat == "burst" else 7.0 if _t < float(FinalBossRules.BEATS.speak) else 3.0
	if _fading:
		want = 0.0
	_cave_glow.light_energy = move_toward(_cave_glow.light_energy, want * (0.85 + 0.15 * sin(_t * 9.0)), delta * 3.0)
	var fire := 5.0 * (0.85 + 0.15 * sin(_t * 13.0)) if _beat == "burst" else 0.0
	_fire.light_energy = move_toward(_fire.light_energy, fire, delta * 5.0)
	if _fire.light_energy > 0.0:
		_fire.global_position = _body_at() * Vector3(1, 0, 1) + _town * 6.0 + _side * 3.0 + Vector3(0, 3.5, 0)
	if _beat == "rumble":
		if fmod(_t, 0.5) < delta:
			world.shake_at(_face, 0.22, 60.0)
		var k := (_t - float(FinalBossRules.BEATS.rumble)) / (float(FinalBossRules.BEATS.burst) - float(FinalBossRules.BEATS.rumble))
		FxKit.at(_warn_mark, clampf(k, 0.0, 1.0))
		for i in _caves.size():   # the caves shudder harder and harder
			_caves[i].position = _cave_home[i] + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 0.16 * k
	if _pit:
		var open := clampf((_t - float(FinalBossRules.BEATS.burst)) / 0.6, 0.0, 1.0)
		if _heal_t >= 0.0:
			open = clampf(1.0 - _heal_t / FinalBossRules.HEAL_SEC, 0.0, 1.0)
			_embers.emitting = false
		_pit_k = open
		FxKit.at(_pit, ease(_pit_k, 0.4))


## He and what comes with him climb out of the pit: each peer draws the body under the ground and lifts it (the
## host only holds them in place meanwhile). His own climb is SitanClimb; he is hidden until the ground breaks.
func _tick_climb(delta: float) -> void:
	if _cutscene and _death_t < 0.0 and is_instance_valid(_boss) and _t < float(FinalBossRules.BEATS.speak):
		var c := _t - float(FinalBossRules.BEATS.burst)
		_boss.climb = clampf(c, 0.0, SitanClimb.END)
		_show_boss(c >= 0.0)
		while _climb_hit < SitanClimb.IMPACTS.size() and c >= float(SitanClimb.IMPACTS[_climb_hit][0]):
			_impact(SitanClimb.IMPACTS[_climb_hit])
			_climb_hit += 1
	if _pit == null or _pit_k <= 0.0:
		return
	var en: Node = world.get_node_or_null("Enemies")
	if en:
		for e in en.get_children():
			if e != _boss and not e.has_meta("climbed"):
				e.set_meta("climbed", true)
				if Vector2(e.global_position.x - _pit_at.x, e.global_position.z - _pit_at.z).length() < _pit_r + 1.5:
					_climbing[e] = 0.0
					var puff := FxKit.bits(Color("ff6a2a"), 24)
					puff.scale = Vector3.ONE * 1.5
					add_child(puff)
					puff.global_position = e.global_position + Vector3(0, 0.6, 0)
					FxKit.play(puff, 0.6)
	for e in _climbing.keys():
		if not is_instance_valid(e):
			_climbing.erase(e)
			continue
		_climbing[e] = float(_climbing[e]) + delta
		var k := clampf(float(_climbing[e]) / FinalBossRules.GOON_CLIMB, 0.0, 1.0)
		e.sunk = 2.6 * (1.0 - k) * (1.0 - k)
		if k >= 1.0:
			_climbing.erase(e)


## Where his body is drawn (he is far from his node while he climbs).
func _body_at() -> Vector3:
	var m: Node3D = _boss.get("_model") if is_instance_valid(_boss) else null
	return m.global_position if m else _pit_at


## A moment of his climb lands: the staff or a claw bites the rim, he slips, his head comes up, a foot stamps, he
## roars. Dust, stones, a shock over the ground and a jolt of the camera, as heavy as what landed.
func _impact(hit: Array) -> void:
	var kind := str(hit[1])
	var side := _town.cross(Vector3.DOWN).normalized()   # his right
	var at := FinalBossRules.pit_side(lane, float(hit[3])) + side * float(hit[2]) * 1.9 + Vector3(0, PIT_Y, 0)
	match kind:
		"staff", "claw":
			Snd.play(world, "thud", null, 4.0)
			Snd.play(world, "boom", null, -4.0)
			_shake = 0.45
			_ring(at, Color("ff6a2a"), 4.5, 0.5)
			_mark(at, 2.4)
			_chips(at, 2.2)
			_puff(at + Vector3(0, 0.6, 0), 1.5)
			_start_shed()
		"slip":
			Snd.play(world, "rumble", null, -2.0)
			_shake = 0.3
			_chips(at + side * 1.9, 1.8)
			_chips(at - side * 1.9, 1.8)
		"look":
			Snd.play(world, "boss_sting", null, 0.0)
			_shake = 0.2
			_chips(_body_at() + Vector3(0, 6.0, 0), 1.6)
		"foot":
			Snd.play(world, "boom", null, 2.0)
			Snd.play(world, "thud", null, 4.0)
			_shake = 0.6
			_ring(at, Color("d9a878"), 7.0, 0.7)
			_mark(at, 2.8)
			_chips(at, 2.8)
			_puff(at + Vector3(0, 0.5, 0), 2.0)
		"roar":
			_stop_shed()
			var sfx := get_tree().root.get_node_or_null("Sfx")
			if sfx and sfx.has_method("roar"):
				sfx.roar()
			_shake = 1.1
			for k in 3:
				get_tree().create_timer(0.28 * k).timeout.connect(_ring.bind(at, Color("ff4a1e"), 12.0 + 8.0 * k, 0.9))
			_chips(at + Vector3(0, 5.0, 0), 4.0)
			var flare := OmniLight3D.new()
			flare.light_color = Color("ff5a2a")
			flare.omni_range = 30.0
			flare.light_energy = 0.0
			flare.shadow_enabled = false
			add_child(flare)
			flare.global_position = at + Vector3(0, 6.0, 0) + _town * 4.0
			var tw := create_tween()
			tw.tween_property(flare, "light_energy", 5.0, 0.15)
			tw.tween_property(flare, "light_energy", 0.0, 1.2)
			tw.tween_callback(flare.queue_free)


func _ring(at: Vector3, c: Color, r: float, secs: float) -> void:
	if not is_inside_tree():
		return
	var m := FxKit.ground("shock", c, r)
	add_child(m)
	m.global_position = at + Vector3(0, 0.06, 0)
	FxKit.play(m, secs)


## The ground burnt and cracked where it landed.
func _mark(at: Vector3, r: float) -> void:
	var m := FxKit.ground("scorch", Color("ff5a1e"), r)
	add_child(m)
	m.global_position = at + Vector3(0, 0.03, 0)
	FxKit.play(m, 5.0)


func _chips(at: Vector3, size: float) -> void:
	for c in [Color("2e2a27"), Color("e8571a")]:
		var b := FxKit.bits(c, 28)
		b.scale = Vector3.ONE * size
		add_child(b)
		b.global_position = at
		FxKit.play(b, 0.8)


func _puff(at: Vector3, r: float) -> void:
	var b := FxKit.orb("fireball", Color(0.42, 0.36, 0.31), r)
	add_child(b)
	b.global_position = at
	FxKit.play(b, 0.9)


## Stones and embers run off him while he hauls himself up.
func _start_shed() -> void:
	var m: Node3D = _boss.get("_model") if is_instance_valid(_boss) else null
	if m == null or is_instance_valid(_shed):
		return
	_shed = CPUParticles3D.new()
	_shed.local_coords = false
	_shed.amount = 48
	_shed.lifetime = 1.3
	_shed.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_shed.emission_box_extents = Vector3(0.55, 0.35, 0.25)   # in his model's own scale
	_shed.position = Vector3(0, 1.55, 0)
	_shed.direction = Vector3.DOWN
	_shed.spread = 60.0
	_shed.gravity = Vector3(0, -9.0, 0)
	_shed.initial_velocity_min = 0.2
	_shed.initial_velocity_max = 1.6
	_shed.angular_velocity_min = -300.0
	_shed.angular_velocity_max = 300.0
	_shed.scale_amount_min = 0.4
	_shed.scale_amount_max = 1.3
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.16
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	_shed.mesh = box
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.68, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color("2b2725"), Color("3d3733"), Color("ff6a24"), Color("ffa24a")])
	_shed.color_initial_ramp = ramp
	m.add_child(_shed)


func _stop_shed() -> void:
	if is_instance_valid(_shed):
		_shed.emitting = false
		get_tree().create_timer(2.0).timeout.connect(_shed.queue_free)
		_shed = null


const PIT_Y := 0.34   # the pit's disc sits this far over the ground: above the field's furrows, below the rubble


## The ground breaks: the caves blow apart into their own stones (which stay lying about), the pit opens between
## them and the fire comes up.
func _burst() -> void:
	_warn_mark.queue_free()
	for i in _caves.size():
		var c := _caves[i]
		c.position = _cave_home[i]
		c.visible = false
		var rubble := HouseCrumble.new().setup(c.get_meta("voxels", {}), CaveMouth.VOX, hash(c.name))
		add_child(rubble)
		rubble.global_transform = c.global_transform
		var pit := rubble.to_local(_pit_at)
		rubble.blast(pit + Vector3(0, -1.5, 0), 13.0, pit, _pit_r * 0.85, hash(c.name))
	_pit = FxKit.pit(Color("ff3a12"), _pit_r)
	add_child(_pit)
	_pit.global_position = _pit_at + Vector3(0, PIT_Y, 0)
	_dust.emitting = false
	_cave_glow.omni_range = 20.0   # the fire below lights him as he comes up
	_cave_glow.light_energy = 9.0
	for k in 3:
		var ball := FxKit.orb("fireball", Color("ff6a24"), _pit_r * (1.5 - 0.3 * k))
		add_child(ball)
		ball.global_position = _pit_at + _side * (float(k) - 1.0) * _pit_r * 0.5 + Vector3(0, 3.0 + 1.5 * k, 0)
		FxKit.play(ball, 1.4 + 0.3 * k)
	var wave := FxKit.ground("shock", Color("ff7a3a"), _pit_r * 4.0)
	add_child(wave)
	wave.global_position = _pit_at + Vector3(0, PIT_Y + 0.04, 0)
	FxKit.play(wave, 1.1)
	_embers = CPUParticles3D.new()
	_embers.amount = 40
	_embers.lifetime = 3.0
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(_pit_r * 0.6, 0.1, _pit_r * 0.6)
	_embers.direction = Vector3.UP
	_embers.spread = 20.0
	_embers.gravity = Vector3(0, 0.6, 0)
	_embers.initial_velocity_min = 0.8
	_embers.initial_velocity_max = 2.4
	_embers.scale_amount_min = 0.4
	_embers.scale_amount_max = 1.0
	var em := BoxMesh.new()
	em.size = Vector3.ONE * 0.12
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.albedo_color = Color("ff7a2e")
	em.material = emat
	_embers.mesh = em
	add_child(_embers)
	_embers.global_position = _pit_at + Vector3(0, PIT_Y, 0)
	Snd.play(world, "boom", null, 6.0)
	Snd.play(world, "boom", null, 2.0)
	world.shake_at(_face, 1.3, 90.0)
	_shake = 0.9
	var rock := BoxMesh.new()
	rock.size = Vector3(0.45, 0.35, 0.4)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("3b3532")
	rock.material = rm
	var fly := CPUParticles3D.new()
	fly.position = _face + Vector3(0, 2.5, 0)
	fly.one_shot = true
	fly.explosiveness = 1.0
	fly.amount = 46
	fly.lifetime = 2.6
	fly.mesh = rock
	fly.direction = (_town + Vector3(0, 0.8, 0)).normalized()
	fly.spread = 55.0
	fly.initial_velocity_min = 6.0
	fly.initial_velocity_max = 15.0
	fly.gravity = Vector3(0, -18.0, 0)
	fly.angular_velocity_min = -360.0
	fly.angular_velocity_max = 360.0
	fly.scale_amount_min = 0.6
	fly.scale_amount_max = 2.2
	fly.emitting = true
	add_child(fly)
	get_tree().create_timer(3.0).timeout.connect(fly.queue_free)


# ------------------------------------------------------------------ the nightmare

## From the bleed beat the sky turns red and the rot spreads out of his cave (FinalBossRules.rot_radius);
## when he falls it heals back toward the cave in HEAL_SEC and the sky clears with it.
func _tick_rot(delta: float) -> void:
	var bleed := float(FinalBossRules.BEATS.bleed)
	if _heal_t >= 0.0:
		_heal_t += delta
		_rot_r = FinalBossRules.heal_radius(_heal_from, _heal_t)
		_red = clampf(1.0 - _heal_t / FinalBossRules.HEAL_SEC, 0.0, 1.0)
	elif _t >= bleed:
		_rot_r = maxf(FinalBossRules.rot_radius(_t - bleed), rot_floor)
		_red = clampf((_t - bleed) / 2.5, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("rot_origin", _face)
	RenderingServer.global_shader_parameter_set("rot_radius", _rot_r)
	world.nightmare(_red)


func _exit_tree() -> void:
	if is_instance_valid(world) and world._args.has("log"):
		print("FINAL scene gone, caves back: ", _caves.size())
	for i in _caves.size():   # the next night has its caves back
		if is_instance_valid(_caves[i]):
			_caves[i].visible = true
			_caves[i].position = _cave_home[i]
	RenderingServer.global_shader_parameter_set("rot_radius", 0.0)
	if is_instance_valid(world):
		world.nightmare(0.0)


# ------------------------------------------------------------------ his skills

const SKILL_COLOR := {"gaze": Color(0.55, 0.25, 0.95, 0.4), "blight": Color(0.45, 0.75, 0.15, 0.4), "unmaking": Color(0.95, 0.15, 0.1, 0.45)}


## Every peer, from "boss_skill": a ring on the ground grows out to the skill's reach over the warning
## second, then flashes as it lands.
func warn(skill: String, at: Vector3, r: float) -> void:
	if not SKILL_COLOR.has(skill) or r <= 0.0:
		return
	var m := FxKit.ground(skill, Color(SKILL_COLOR[skill], 1.0), r)
	m.position = Vector3(at.x, 0.12, at.z)
	add_child(m)
	Snd.play(world, "zap" if skill == "gaze" else "magic", at, 2.0)
	if not _cutscene and _death_t < 0.0:
		_pose("cast")   # rooted while he casts (the host holds him CAST_SEC): the window to hit him hardest
		_cast_t = FinalBossRules.CAST_SEC
	var tw := create_tween()
	var step := func(k: float) -> void: FxKit.at(m, k)
	tw.tween_method(step, 0.0, 1.0, FinalBossRules.WARN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(step, 1.0, 2.0, 0.6)
	tw.tween_callback(m.queue_free)


## Every peer, from "final_blink": he sinks into violet smoke at `from` and rises out of it at `to` (the host
## moves him at the blink's half).
func blink(from: Vector3, to: Vector3) -> void:
	_blink_fx(from)
	var half := FinalBossRules.BLINK_SEC * 0.5
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(_show_boss.bind(false))
	tw.tween_interval(half - 0.25)
	tw.tween_callback(_blink_fx.bind(to))
	tw.tween_interval(0.2)
	tw.tween_callback(_show_boss.bind(true))


func _show_boss(on: bool) -> void:
	var m: Node3D = _boss.get("_model") if is_instance_valid(_boss) else null
	if m:
		m.visible = on


## A column of violet smoke with a flash under it, and a pop of black and violet shards.
func _blink_fx(at: Vector3) -> void:
	Snd.play(world, "magic", at, 4.0)
	Snd.play(world, "rumble", at, -2.0)
	var col := FxKit.column(Color(0.5, 0.15, 0.9))
	add_child(col)
	col.global_position = at + Vector3(0, 6.0, 0)
	var light := OmniLight3D.new()
	light.light_color = Color("9b3cff")
	light.omni_range = 16.0
	light.light_energy = 0.0
	add_child(light)
	light.global_position = at + Vector3(0, 3.0, 0)
	FxKit.play(col, 0.8)
	var ring := FxKit.ground("shock", Color(0.6, 0.25, 1.0), 5.0)
	add_child(ring)
	ring.global_position = at + Vector3(0, 0.15, 0)
	FxKit.play(ring, 0.6)
	var tw := create_tween().set_parallel()
	tw.tween_property(light, "light_energy", 7.0, 0.08)
	tw.chain().tween_property(light, "light_energy", 0.0, 0.6)
	tw.chain().tween_callback(light.queue_free)
	DeathFx.poof(world, at + Vector3(0, 2.0, 0), at.y, 2.5, [Color("0d0812"), Color("2a1238"), Color("7a2cff"), Color("17121c")])


# ------------------------------------------------------------------ handing back, and the end

## He wakes: letterbox out, the player's own camera and controls back, the HUD and the lamps on, his name.
func _wake() -> void:
	_cutscene = false
	if not intro:
		_pose("")
	else:
		_cast_t = WAKE_POSE_HOLD   # his arms stay up while the camera that watched him pulls away, then _process lowers them
	_sub.text = ""
	_title_t = 0.0
	Snd.play(world, "boss_sting", null, 4.0)
	Snd.music(world, "final")   # the finale's own track (game/music/CREDITS.md), not the everyday boss theme
	if is_instance_valid(world._me):
		world._me.set_locked(false)
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	for l: Light3D in world._lamps:
		create_tween().tween_property(l, "light_energy", 1.8 * float(world._night_amount), 1.5)
	# his entrance, then the player: one flight that starts on this camera's last frame
	if not (intro and BossEntranceCam.play_final(world, boss_type, lane, _cam.global_transform, _cam.fov, _cam)):
		world.set_cutscene_camera(null)


## Every peer, from "final_down": his death scene (if his body has not already started it).
func end() -> void:
	_start_death()


## Every peer: the Zombie hands over his body as he falls (die rpc); his death scene plays on it.
func take_corpse(corpse: Node3D, rig: Dictionary) -> void:
	_corpse = corpse
	_rig = rig
	_corpse_at = corpse.global_position
	_core = OmniLight3D.new()
	_core.light_color = Color("ffe6a8")
	_core.light_energy = 0.0
	_core.omni_range = 16.0
	_core.shadow_enabled = false
	add_child(_core)
	_core.global_position = _corpse_at + Vector3(0, 4.0, 0)
	_start_death()


## Every peer, at dawn: the store fell before he did. The night is over: the red sky, the rot, the pit and the
## spotlights go with him, and the player has the screen back.
func lost() -> void:
	if _death_t >= 0.0 or _over:
		return
	_over = true
	if _cutscene:
		_hand_back()
	_fading = true
	_heal_t = 0.0
	_heal_from = _rot_r
	if _bar:
		_bar.queue_free()
		_bar = null
	get_tree().create_timer(FinalBossRules.HEAL_SEC + 0.2).timeout.connect(queue_free)
	if world._args.has("log"):
		print("FINAL lost: clearing in %.1f s" % FinalBossRules.HEAL_SEC)


var _over := false   # the night was lost: this scene is fading out


func _start_death() -> void:
	if _death_t >= 0.0:
		return
	_death_t = 0.0
	if _pit == null and _warn_mark:   # felled before the ground broke (a test kill)
		_warn_mark.queue_free()
	if not is_instance_valid(_corpse) and is_instance_valid(_boss):
		_corpse_at = _boss.global_position
	_cutscene = true   # (if he fell before he woke, a test kill, the entrance simply ends here)
	_take_screen()
	_pose("")
	Snd.music(world, "")
	Snd.play(world, "boss_sting", null, 2.0)
	if _bar:
		create_tween().tween_property(_bar, "modulate:a", 0.0, 1.0)
	var cur := get_viewport().get_camera_3d()
	if cur and cur != _cam:
		_cam.global_transform = cur.global_transform
		_cam.fov = cur.fov
		_look = cur.global_position - cur.global_basis.z * 10.0
	world.set_cutscene_camera(_cam)


## His body through the death scene: the staff drops and he sinks to his knees, head thrown back; then light
## cracks out of him (the voxels go white-hot, a light swells inside, he shakes) until he bursts.
func _tick_corpse(delta: float) -> void:
	if not is_instance_valid(_corpse):
		return
	var t := _death_t
	var sc := float(_rig.get("scale", 1.0))
	var kneel := ease(clampf(t / 1.3, 0.0, 1.0), 0.4)
	var leg_m := 14.0 * FolkloreModels.V * sc   # his legs' length: how far he sinks as they fold back
	var drop := leg_m * (1.0 - cos(1.25)) * kneel
	var crack := clampf((t - float(FinalBossRules.DEATH_BEATS.crack)) / 2.0, 0.0, 1.0)
	var jolt := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.06 * sc * crack
	_corpse.global_position = _corpse_at - Vector3(0, drop, 0) + jolt
	var k := 1.0 - exp(-delta * 5.0)
	for leg in ["leg_l", "leg_r"]:
		(_rig[leg] as Node3D).rotation.x = lerpf((_rig[leg] as Node3D).rotation.x, 1.25 * kneel, k)
	(_rig.body as Node3D).rotation.x = lerpf((_rig.body as Node3D).rotation.x, -0.2 - 0.15 * crack, k)
	(_rig.head as Node3D).rotation.x = lerpf((_rig.head as Node3D).rotation.x, -0.6, k * 0.6)
	(_rig.arm_r as Node3D).rotation.x = lerpf((_rig.arm_r as Node3D).rotation.x, 0.15, k)
	(_rig.arm_l as Node3D).rotation.x = lerpf((_rig.arm_l as Node3D).rotation.x, -0.5 - 1.6 * crack, k)
	(_rig.arm_r as Node3D).rotation.z = lerpf((_rig.arm_r as Node3D).rotation.z, 0.35, k)
	(_rig.arm_l as Node3D).rotation.z = lerpf((_rig.arm_l as Node3D).rotation.z, -0.35 - 0.3 * crack, k)
	(_rig.staff as Node3D).rotation.x = lerpf((_rig.staff as Node3D).rotation.x, 1.55, k * 0.8)   # it topples
	for mi: MeshInstance3D in _rig.get("meshes", []):
		if is_instance_valid(mi):
			mi.set_instance_shader_parameter("flash", crack * (0.75 + 0.25 * sin(t * 30.0)))
	if _core:
		_core.light_energy = crack * 14.0 * (0.8 + 0.2 * randf())
	if crack > 0.0 and fmod(t, 0.4) < delta:
		world.shake_at(_corpse_at, 0.25 + crack * 0.5, 60.0)


## The burst: a white flash, his body breaks into a storm of embers and bone, the spotlights die, and the rot
## starts to heal.
func _burst_corpse() -> void:
	Snd.play(world, "boom", null, 6.0)
	Snd.play(world, "boss_sting", null, 0.0)
	world.shake_at(_corpse_at, 1.4, 90.0)
	_white = ColorRect.new()
	_white.color = Color(1, 0.97, 0.88, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_white)
	_ui.move_child(_white, 0)
	var tw := create_tween()
	tw.tween_property(_white, "color:a", 0.95, 0.08)
	tw.tween_property(_white, "color:a", 0.0, 1.6)
	var sc := float(_rig.get("scale", 3.6))
	DeathFx.poof(world, _corpse_at + Vector3(0, 3.0, 0), _corpse_at.y, sc, [Color("17121c"), Color("2a2230"), Color("d8cfc0"), Color("ff3b1f"), Color("1b0f14")], true)
	if is_instance_valid(_corpse):
		_corpse.queue_free()
	if _core:
		create_tween().tween_property(_core, "light_energy", 0.0, 1.2)
	_fading = true
	_heal_t = 0.0
	_heal_from = _rot_r


## A card in the middle of the screen (the boss's name at his waking, VICTORY at his death).
func _show_title(lines: Array, c: Color, secs: float) -> void:
	var labels := _title.get_children()
	for i in labels.size():
		var l := labels[i] as Label
		l.text = str(lines[i]) if i < lines.size() else ""
		if i == 0:
			l.add_theme_color_override("font_color", c)
	_title.visible = true
	_title.modulate.a = 0.0
	_title_len = secs
	_title_t = 0.0


## The death scene is over: the player's camera, controls and UI back (the host ends the night now).
func _hand_back() -> void:
	_cutscene = false
	_sub.text = ""
	if is_instance_valid(world._me):
		world._me.set_locked(false)
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	for l: Light3D in world._lamps:
		create_tween().tween_property(l, "light_energy", 1.8 * float(world._night_amount), 1.5)
	world.set_cutscene_camera(null)
