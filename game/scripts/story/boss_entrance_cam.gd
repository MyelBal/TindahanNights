class_name BossEntranceCam
extends Node3D
## A boss's entrance on this screen: a low shot at it, a flight down the lane it will walk, and an arrival exactly on
## the gameplay camera. Every peer plays its own from the events it already gets (nothing new on the network) and
## can skip it. While it plays this peer's player takes no damage (Player._hurt), and the host holds the boss.
## The math is in BossCamPath.

const LAYER := 88
const BOSS_WAIT := 1.0        # the event can come before the creature does
const GRACE := 0.35           # a button held in the fight must not skip it at once
const BAR_SHARE := 0.09
const LOOK_AHEAD := 8.0
const TURN_SEC := 1.8         # from "looking at the boss" to "looking down the lane"
const CARD_FROM := 0.25
const CARD_TO := 2.9
const ABORT_EVENTS := ["memory_start", "capsule_open", "expedition_start", "final_down", "dawn", "day_start"]

const BLUR_SHADER := "
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float zoom = 0.0;
uniform vec2 pan = vec2(0.0);
void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5);
	// the middle of the picture, where the eye is, stays sharp
	vec2 step_uv = (d * zoom * smoothstep(0.08, 0.6, length(d)) + pan) / 5.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		c += textureLod(screen_tex, SCREEN_UV - step_uv * (float(i) - 2.5), 0.0).rgb;
	}
	COLOR = vec4(c / 6.0, 1.0);
}"

static var _current: BossEntranceCam

var world: Node3D
var boss_type := ""
var lane := ""              # known for the final boss; found from where the boss stands for the others

var _boss: Node3D
var _begun := false
var _ended := false
var _t := 0.0
var _wall := 0.0
var _skip_t := -1.0         # seconds into the skip's blend (-1: not skipped)
var _skip_from := Transform3D()
var _skip_fov := 70.0
var _cam: Camera3D
var _ground := 0.0
var _side_dir := Vector3.RIGHT
var _town := Vector3.BACK    # from the boss's lair toward the town
var _start := Vector3.ZERO
var _boss_look := Vector3.ZERO
var _line := PackedVector3Array()
var _cum := PackedFloat32Array()
var _yaw0 := 0.0             # the opening yaw, and the way round to the lane (fixed once: no flip at 180 degrees)
var _turn := 0.0
var _ahead0 := 0.0
var _hidden: Array[CanvasLayer] = []
var _was_locked := false
var _held: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _ui: CanvasLayer
var _root: Control
var _blur: ColorRect
var _bars: Array[ColorRect] = []
var _card: VBoxContainer
var _hint: Label
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0


## True while an entrance holds this screen (the player is locked and cannot be hurt).
static func is_playing() -> bool:
	return is_instance_valid(_current) and _current._begun and not _current._ended


## An entrance is coming or playing (the spawn's red pillar then stands behind the boss, not around it).
static func is_claimed() -> bool:
	return is_instance_valid(_current) and not _current._ended


## "boss_arrive" on this peer; `intro` is the host's word that this type has not had its entrance yet. Otherwise only
## its name shows. A second boss arriving during an entrance is held with the first.
static func arrive(host_world: Node3D, type: String, intro: bool) -> void:
	if is_instance_valid(_current) and not _current._ended:
		_current._hold_newest.call_deferred(type)
		return
	if not intro or _refused(host_world):
		_name_card(host_world, type)
		return
	_spawn(host_world, type, "")


## The final boss has woken: fly from him back to the player instead of a plain cut. False when it cannot.
static func play_final(host_world: Node3D, type: String, boss_lane: String) -> bool:
	if _refused(host_world) or (is_instance_valid(_current) and not _current._ended):
		return false
	_spawn(host_world, type, boss_lane)
	_current._try_begin()
	return _current._begun


static func _refused(w: Node3D) -> bool:
	return not is_instance_valid(w) or Cutscene.is_playing() or bool(w.get("_in_memory")) or not is_instance_valid(w.get("_me"))


static func _spawn(host_world: Node3D, type: String, boss_lane: String) -> void:
	var c := BossEntranceCam.new()
	c.world = host_world
	c.boss_type = type
	c.lane = boss_lane
	_current = c
	host_world.add_child(c)


static func _name_card(w: Node3D, type: String) -> void:
	if StoryScenes.BOSSES.has(type) and not Cutscene.is_playing():
		var words: Array = StoryScenes.BOSSES[type]
		Cutscene.name_card(w, str(words[1]), str(words[2]))


func _ready() -> void:
	process_priority = 100   # after the camera rig and the player: the arrival reads this frame's gameplay view
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## The newest living creature of `type`.
func _find(type: String) -> Node3D:
	var enemies := world.get_node_or_null("Enemies")
	if enemies == null:
		return null
	for i in range(enemies.get_child_count() - 1, -1, -1):
		var e := enemies.get_child(i) as Node3D
		if e != null and str(e.get("type")) == type and not e.is_queued_for_deletion():
			return e
	return null


func _try_begin() -> void:
	_boss = _find(boss_type)
	if _boss != null:
		_begin()


func _begin() -> void:
	_begun = true
	var final := lane != ""
	var at := _boss.global_position
	_ground = at.y
	if not final:
		lane = BossCamPath.lane_of(at)
	var lane_path := LaneMap.path(lane)
	var to := lane_path[0] - at
	to.y = 0.0
	_town = to.normalized() if to.length() > 0.1 else -CaveMouth.out_dir(lane)
	_side_dir = _town.cross(Vector3.UP).normalized()
	if not final:
		# worked out from the lane, so a partner frames the same spot before the host's move reaches them
		at = LaneMap.approach_point(lane) + _town * BossCamPath.STEP_OUT
		at.y = _ground
		_hold(_boss)
	var tall := _height(_boss)
	var back := clampf(tall * 1.05 + 1.8, 4.0, 15.0)
	_start = at + _town * back + _side_dir * back * 0.12   # nearly down the trail: beside it the hills' props block the lens
	_start.y = _ground + BossCamPath.LOW
	_boss_look = at + Vector3(0, tall * 0.56, 0)
	_line = BossCamPath.spline(BossCamPath.route(_start, lane_path, world.get("_me").global_position))
	_cum = BossCamPath.lengths(_line)
	_yaw0 = BossCamPath.aim(_boss_look - _start).x
	_ahead0 = BossCamPath.aim(_look_ahead(0.0)).x
	_turn = wrapf(_ahead0 - _yaw0, -PI, PI)
	_cam = Camera3D.new()
	_cam.name = "BossCam"
	_cam.cull_mask &= ~HpBar3D.LAYER
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_light_boss(at, tall, back)
	_build_ui(final)
	_pose(0.0, 0.0)
	_last_pos = _cam.global_position
	_last_yaw = _cam.global_rotation.y
	_was_locked = world.get("_me").locked
	world.get("_me").set_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var scene := world.get("_final_scene") as Node
	for l: CanvasLayer in world.find_children("*", "CanvasLayer", true, false):
		# the final boss's name card is his scene's own: it plays on over the flight
		if l != _ui and l.visible and not (final and is_instance_valid(scene) and scene.is_ancestor_of(l)):
			l.visible = false
			_hidden.append(l)
	world.set_cutscene_camera(_cam)
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs:
		gs.event.connect(_on_event)
	if (world.get("_args") as Dictionary).has("log"):
		print("BOSSCAM start %s lane=%s tall=%.1f t=%.2f" % [boss_type, lane, tall, Time.get_ticks_msec() / 1000.0])


## Metres from the boss's feet to the top of its model.
func _height(boss: Node3D) -> float:
	var top := 0.0
	var model := boss.get("_model") as Node3D
	if model != null:
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null and m.visible:
				var box := m.global_transform * m.mesh.get_aabb()
				top = maxf(top, box.end.y - boss.global_position.y)
	return clampf(top, 2.0, 12.0)


## Host: the boss waits at its entrance, safe from the towers, facing the way it will walk. The release runs on its
## own timer, so it happens even if this camera is gone.
func _hold(boss: Node3D) -> void:
	if not multiplayer.is_server() or boss == null:
		return
	var held := {"boss": weakref(boss), "untargetable": bool(boss.get("untargetable"))}
	var born := LaneMap.approach_point(BossCamPath.lane_of(boss.global_position))
	if Vector2(boss.global_position.x - born.x, boss.global_position.z - born.z).length() < 2.0:
		boss.global_position += _town * BossCamPath.STEP_OUT
		boss.reset_physics_interpolation()
	boss.set("hold", true)
	boss.set("untargetable", true)
	boss.rotation.y = atan2(_town.x, _town.z)
	_held.append(held)
	get_tree().create_timer(maxf(0.1, BossCamPath.TOTAL - _t), false).timeout.connect(_release.bind(held))


func _hold_newest(type: String) -> void:
	if _begun and not _ended:
		_hold(_find(type))


static func _release(held: Dictionary) -> void:
	var boss: Object = (held.boss as WeakRef).get_ref()
	if boss != null and not held.get("done", false):
		held.done = true
		boss.set("hold", false)
		boss.set("untargetable", held.untargetable)


## A warm key light from the camera's side and a red rim behind, so the boss reads against the night.
func _light_boss(at: Vector3, tall: float, back: float) -> void:
	for spec in [[at + _town * back * 0.5 - _side_dir * back * 0.4 + Vector3(0, tall * 0.5, 0), Color("ffb98a"), 2.2],
			[at - _town * 1.5 + _side_dir * 1.5 + Vector3(0, tall * 1.1, 0), Color("ff2a1a"), 2.5]]:
		var l := OmniLight3D.new()
		l.light_color = spec[1]
		l.light_energy = spec[2]
		l.omni_range = tall * 2.5 + 4.0
		l.shadow_enabled = false
		add_child(l)
		l.global_position = spec[0]
		_lights.append(l)


func _look_ahead(dist: float) -> Vector3:
	var here := BossCamPath.along(_line, _cum, dist)
	var there := BossCamPath.along(_line, _cum, dist + LOOK_AHEAD)
	return (there - here).normalized() + Vector3(0, -0.16, 0)


## The flight's camera at `t`, then blended toward the gameplay camera by `w`.
func _pose(t: float, w: float) -> void:
	var length := _cum[_cum.size() - 1]
	var dist := BossCamPath.travel(t) * length
	var at := BossCamPath.along(_line, _cum, dist)
	at.y = _ground * (1.0 - BossCamPath.travel(t)) + lerpf(BossCamPath.LOW, BossCamPath.HIGH, BossCamPath.smooth(dist / 9.0))
	at += _town * 0.45 * minf(t / BossCamPath.HOLD, 1.0) * -1.0 * (1.0 - BossCamPath.travel(t))   # the held shot creeps in
	var ahead := BossCamPath.aim(_look_ahead(dist))
	var from := BossCamPath.aim(_boss_look - at)
	var k := BossCamPath.smooth((t - BossCamPath.HOLD) / TURN_SEC)
	var yaw := lerpf(_yaw0 + wrapf(from.x - _yaw0, -PI, PI), _yaw0 + _turn + wrapf(ahead.x - _ahead0, -PI, PI), k)
	var pitch := lerpf(from.y, ahead.y, k)
	var flight := Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), at)
	var fov := lerpf(BossCamPath.START_FOV, BossCamPath.RUSH_FOV, BossCamPath.rush(t))
	_apply(flight, fov, w)


func _apply(from: Transform3D, from_fov: float, w: float) -> void:
	var live := _live_cam()
	if live == null:
		_cam.global_transform = from
		_cam.fov = from_fov
		return
	_cam.global_transform = BossCamPath.blend(from, live.get_global_transform_interpolated(), w)
	_cam.fov = lerpf(from_fov, live.fov, w)
	_cam.near = lerpf(0.1, live.near, w)
	_cam.far = lerpf(220.0, live.far, w)
	_cam.attributes = live.attributes if w > 0.92 else null


## The camera the game goes back to (World._wanted_camera without the cutscene).
func _live_cam() -> Camera3D:
	var me = world.get("_me")
	if is_instance_valid(me) and (bool(world.get("_fps_on")) or bool(world.get("_fps_combat"))):
		return me.fps_cam
	var rig = world.get("_rig")
	return rig.camera if is_instance_valid(rig) else null


func _process(delta: float) -> void:
	if _ended:
		return
	_wall += delta
	if not _begun:
		_try_begin()
		if not _begun and _wall >= BOSS_WAIT:
			_name_card(world, boss_type)
			_finish()
		return
	var gs := get_tree().root.get_node_or_null("GameState")
	if _wall >= BossCamPath.TIMEOUT or not is_instance_valid(world.get("_me")) \
			or (gs != null and str(gs.s.get("phase", "")) != "night"):
		_finish()
		return
	var step := minf(delta, 0.1)   # a hitch must not eat the opening shot
	_t += step
	var w: float
	if _skip_t >= 0.0:
		_skip_t += step
		w = BossCamPath.smooth(_skip_t / BossCamPath.SKIP_BLEND)
		_apply(_skip_from, _skip_fov, w)
	else:
		w = BossCamPath.blend_weight(_t)
		_pose(_t, w)
	_tick_ui(step, w)
	if w >= 1.0:
		_finish()


func skip() -> void:
	if not _begun or _ended or _skip_t >= 0.0 or _t < GRACE:
		return
	_skip_t = 0.0
	_skip_from = _cam.global_transform
	_skip_fov = _cam.fov
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs != null and (gs.s.get("peers", [1]) as Array).size() <= 1:   # with a partner the boss waits for them
		for held in _held:
			_release(held)


## Keys only count when pressed: a release goes on to the game, or a held fire button would stick.
func _input(event: InputEvent) -> void:
	if _ended or not _begun:
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		skip()


func _on_tap(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip()


func _build_ui(final: bool) -> void:
	_ui = CanvasLayer.new()
	_ui.layer = LAYER
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # how Touch.gui_at hands a finger over as the mouse
	_root.gui_input.connect(_on_tap)
	_ui.add_child(_root)
	if int(world.get("_quality")) > GraphicsQuality.SMOOTH:   # the world's level: --quality and the setting
		var shader := Shader.new()
		shader.code = BLUR_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_blur = ColorRect.new()
		_blur.material = mat
		_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blur.visible = false
		_root.add_child(_blur)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(bar)
		_bars.append(bar)
	if not final and StoryScenes.BOSSES.has(boss_type):
		var words: Array = StoryScenes.BOSSES[boss_type]
		_card = VBoxContainer.new()
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_theme_constant_override("separation", 0)
		var name_l := Cutscene._label(str(words[1]), 70, Color("ff4a3a"), 16)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var rule := ColorRect.new()
		rule.color = Cutscene.GOLD
		rule.custom_minimum_size = Vector2(120, 4)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sub_l := Cutscene._label(str(words[2]), 26, Cutscene.CREAM, 8)
		sub_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for n: Control in [name_l, rule, sub_l]:
			_card.add_child(n)
		_card.modulate.a = 0.0
		_root.add_child(_card)
	var touch := get_tree().root.get_node_or_null("Touch")
	_hint = Cutscene._label("Tap to skip" if touch != null and bool(touch.get("active")) else "Any key  Skip", 20, Cutscene.CREAM, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_hint)
	_tick_ui(0.0, 0.0)


func _tick_ui(delta: float, w: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var open := minf(_t / 0.35, 1.0) * (1.0 - w)
	var h := vp.y * BAR_SHARE * ease(open, 0.6)
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(vp.x, h)
	_bars[1].position = Vector2(0, vp.y - h)
	_bars[1].size = Vector2(vp.x, h)
	_hint.size = Vector2(300.0, 30.0)
	_hint.position = Vector2(vp.x - 340.0, vp.y - vp.y * BAR_SHARE * 0.5 - 15.0)
	_hint.modulate.a = 0.75 * open
	if _card != null:
		var k := _t - CARD_FROM
		_card.modulate.a = clampf(minf(k / 0.25, (CARD_TO - _t) / 0.5), 0.0, 1.0) * (1.0 - w)
		var slide := 1.0 - ease(clampf(k / 0.45, 0.0, 1.0), 0.35)
		_card.position = Vector2(vp.x * 0.07 - 90.0 * slide, vp.y * (1.0 - BAR_SHARE) - 150.0)
	for l in _lights:
		l.visible = _t < BossCamPath.HOLD + 2.0 and _skip_t < 0.0
	if _blur != null and delta > 0.0:
		# from what the camera really did this frame, so the whip turn and the rise blur too, and a still shot never
		var speed := _cam.global_position.distance_to(_last_pos) / delta
		var swing := wrapf(_cam.global_rotation.y - _last_yaw, -PI, PI) / delta
		var calm := 1.0 - BossCamPath.smooth((w - 0.5) / 0.5)
		var zoom := clampf((speed - 5.0) / 22.0, 0.0, 1.0) * 0.11 * calm
		var pan := clampf(swing * 0.005, -0.016, 0.016) * calm
		_blur.visible = zoom > 0.004 or absf(pan) > 0.004
		var mat := _blur.material as ShaderMaterial
		mat.set_shader_parameter("zoom", zoom)
		mat.set_shader_parameter("pan", Vector2(pan, 0.0))
	_last_pos = _cam.global_position
	_last_yaw = _cam.global_rotation.y


func _on_event(event_name: String, _data: Dictionary) -> void:
	if event_name in ABORT_EVENTS:
		_finish()


func _exit_tree() -> void:
	_finish()


## The one way out (safe to call twice): the gameplay camera, the HUD, the mouse and the controls come back.
func _finish() -> void:
	if _ended:
		return
	_ended = true
	if _current == self:
		_current = null
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	if _begun and is_instance_valid(world) and world.is_inside_tree():
		if world.get("_cutscene_cam") == _cam:
			# A cut, not World's blend: the picture is already the gameplay camera's.
			world.set("_cutscene_cam", null)
			world._sync_camera(false)
		var me = world.get("_me")
		if is_instance_valid(me):
			me.set_locked(_was_locked)   # a menu that was open when the boss arrived stays in charge
		world._refresh_cursor()
		if (world.get("_args") as Dictionary).has("log"):
			print("BOSSCAM end %s at %.2f skipped=%s" % [boss_type, _t, _skip_t >= 0.0])
	queue_free()
