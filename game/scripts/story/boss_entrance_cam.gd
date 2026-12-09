class_name BossEntranceCam
extends Node3D
## A boss's first entrance on this screen: a slow showcase of it (BossShowcase), then a flight down the lane it will
## walk, or for Sitan the decay wave over the town (DecayWave), landing exactly on the gameplay camera. Every peer plays
## its own from the host's event and can skip it. While it plays this peer's player takes no damage (Player._hurt),
## and the host holds the boss. The math is in BossCamPath.

const LAYER := 88
const BOSS_WAIT := 1.0        # the event can come before the creature does
const GRACE := 0.35           # a button held in the fight must not skip it at once
const BAR_SHARE := 0.09
const FINAL_BAR_SHARE := 0.11 # = FinalScene.BAR_SHARE (not by its class: it names an autoload, and tests compile this file)
const BLUR_SPEED := 28.0      # m/s of the finale's camera at which the edge blur is full
const FINAL_BLUR := 0.06      # and how hard that is (the others' is 0.11): the front must read through it
const FINAL_CORE := 0.2       # how much of the middle of the picture stays sharp
const LOOK_AHEAD := 8.0
const TURN_SEC := 1.8         # from "looking at the boss" to "looking down the lane"
const CARD_FROM := 0.6
const CARD_FINAL_FROM := 1.0
const CARD_FINAL_TO := 4.6
const FLIGHT_LIFT := 0.5      # added brightness over the lane flight: the night streets are otherwise black shapes
const ABORT_EVENTS := ["memory_start", "final_boss", "capsule_open", "expedition_start", "final_down", "dawn", "day_start"]

const BLUR_SHADER := "
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float zoom = 0.0;
uniform float core = 0.08;
uniform vec2 pan = vec2(0.0);
void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5);
	// the middle of the picture, where the eye is, stays sharp
	vec2 step_uv = (d * zoom * smoothstep(core, 0.6, length(d)) + pan) / 5.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		c += textureLod(screen_tex, SCREEN_UV - step_uv * (float(i) - 2.5), 0.0).rgb;
	}
	COLOR = vec4(c / 6.0, 1.0);
}"

static var _current: BossEntranceCam
static var _blur_shader: Shader


## The motion blur's shader, made once: a new Shader each entrance was compiled again each time (a stall as the
## flight began). ShaderWarmup compiles it at startup.
static func blur_shader() -> Shader:
	if _blur_shader == null:
		_blur_shader = Shader.new()
		_blur_shader.code = BLUR_SHADER
	return _blur_shader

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
var _show_sec := 0.0
var _show: BossShowcase          # null once the showcase is over
var _show_end := Transform3D()
var _show_fov := 50.0
var _wave: DecayWave             # Sitan only; it lives in the world, and outlives this camera
var _talk_given := false         # the finale: the flight starts on the camera that watched him talk, no showcase
var _talk := Transform3D()
var _talk_fov := 34.0
var _talk_near := 0.05
var _talk_far := 4000.0
var _attrs: CameraAttributesPractical   # the finale's grade, eased from the talk camera's to the player's
var _exp_a := 1.0
var _dof_a := 0.0
var _near0 := 0.1                # the near and far planes the blend into the gameplay camera starts from
var _far0 := 220.0
var _clean: CineDeclutter
var _lifted := false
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
var _ui: CanvasLayer
var _root: Control
var _blur: ColorRect
var _bars: Array[ColorRect] = []
var _card: VBoxContainer
var _shade: TextureRect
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


## The final boss has woken: fly on from the camera that watched him talk (`from`, its fov, and `talk_cam` for its
## near and far planes and grade) back to the player, with no cut. False when it cannot.
static func play_final(host_world: Node3D, type: String, boss_lane: String, from: Transform3D, from_fov: float, talk_cam: Camera3D = null) -> bool:
	if _refused(host_world) or (is_instance_valid(_current) and not _current._ended):
		return false
	_spawn(host_world, type, boss_lane)
	var c := _current
	c._talk_given = true
	c._talk = from
	c._talk_fov = from_fov
	if is_instance_valid(talk_cam):
		c._talk_near = talk_cam.near
		c._talk_far = talk_cam.far
		var grade := talk_cam.attributes as CameraAttributesPractical
		c._exp_a = grade.exposure_multiplier if grade != null else 1.0
	c._try_begin()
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
	_show_sec = BossCamPath.show_sec(boss_type)
	var smooth := int(world.get("_quality")) <= GraphicsQuality.SMOOTH
	var tall := 0.0
	if _show_sec > 0.0:
		_show = BossShowcase.new()
		add_child(_show)
		_show.position = at
		_show.rotation.y = atan2(_town.x, _town.z)
		_show.setup(boss_type, float(_boss.get("_s")["scale"]), not smooth, world.get("_env"))
		tall = _show.tall
		var back := clampf(tall * 1.05 + 1.8, 4.0, 15.0)
		_start = at + _town * back + _side_dir * back * 0.12   # nearly down the trail: beside it the hills' props block the lens
		_start.y = _ground + BossCamPath.LOW + tall * 0.2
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
	_clean = CineDeclutter.new(world, self)
	if _show != null:
		_clean.hide_cast(true)   # the boss's double is on screen, alone
	if boss_type == "boss_sitan":
		_wave = DecayWave.new()
		_wave.setup(world, world.get("_final_scene"), at, smooth, _talk_given)
		world.add_child(_wave)
		if _show != null:
			# his own spotlights keep lighting him, but their beams would veil the close shot
			for spot: Node in world.get("_final_scene").get("_spots") if is_instance_valid(world.get("_final_scene")) else []:
				_clean.hide_all(spot, true)
	if _talk_given:
		_attrs = CameraAttributesPractical.new()
		_grade(0.0)
		_cam.attributes = _attrs
		_cam.near = _talk_near
		_cam.far = _talk_far
		_near0 = _talk_near
		_far0 = _talk_far
	_build_ui()
	if _show != null:
		_show.pose(0.0, _show_sec)
		_apply(_show.camera(), _show.fov, 0.0)
	else:
		_apply(_talk, _talk_fov, 0.0)
	_last_pos = _cam.global_position
	_last_yaw = _cam.global_rotation.y
	_was_locked = world.get("_me").locked
	world.get("_me").set_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for l: CanvasLayer in world.find_children("*", "CanvasLayer", true, false):
		if l != _ui and l.visible:
			l.visible = false
			_hidden.append(l)
	world.set_cutscene_camera(_cam)
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs:
		gs.event.connect(_on_event)
	var args: Dictionary = world.get("_args")
	if args.has("boss-skip"):   # test flag: --boss-skip=S skips the entrance S seconds in (to see the world given back)
		get_tree().create_timer(float(args["boss-skip"])).timeout.connect(skip)
	if args.has("log"):
		print("BOSSCAM start %s lane=%s tall=%.1f t=%.2f" % [boss_type, lane, tall, Time.get_ticks_msec() / 1000.0])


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
	get_tree().create_timer(maxf(0.1, BossCamPath.total(boss_type) - _t), false).timeout.connect(_release.bind(held))


func _hold_newest(type: String) -> void:
	if _begun and not _ended:
		_hold(_find(type))


static func _release(held: Dictionary) -> void:
	var boss: Object = (held.boss as WeakRef).get_ref()
	if boss != null and not held.get("done", false):
		held.done = true
		boss.set("hold", false)
		boss.set("untargetable", held.untargetable)


func _look_ahead(dist: float) -> Vector3:
	var here := BossCamPath.along(_line, _cum, dist)
	var there := BossCamPath.along(_line, _cum, dist + LOOK_AHEAD)
	return (there - here).normalized() + Vector3(0, -0.28, 0)


## The lane flight's camera `u` seconds in: [Transform3D, fov].
func _flight(u: float) -> Array:
	var length := _cum[_cum.size() - 1]
	var dist := BossCamPath.travel(u) * length
	var at := BossCamPath.along(_line, _cum, dist)
	var low := _start.y - _ground
	at.y = _ground * (1.0 - BossCamPath.travel(u)) + lerpf(low, BossCamPath.HIGH, BossCamPath.smooth(dist / 9.0))
	var ahead := BossCamPath.aim(_look_ahead(dist))
	var from := BossCamPath.aim(_boss_look - at)
	var k := BossCamPath.smooth(u / TURN_SEC)
	var yaw := lerpf(_yaw0 + wrapf(from.x - _yaw0, -PI, PI), _yaw0 + _turn + wrapf(ahead.x - _ahead0, -PI, PI), k)
	var pitch := lerpf(from.y, ahead.y, k)
	return [Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), at), lerpf(BossCamPath.START_FOV, BossCamPath.RUSH_FOV, BossCamPath.rush(u))]


## The picture at `_t`, and how much of it is already the gameplay camera.
func _direct() -> float:
	if _show != null and _t < _show_sec:
		if _wave != null:
			_wave.tick(0.0)   # holds the night calm until the wave is born
		_show.pose(_t, _show_sec)
		_show_end = _show.camera()
		_show_fov = _show.fov
		_apply(_show_end, _show_fov, 0.0)
		_clean.update(_show_end.origin, _show.subject())
		return 0.0
	_end_show()
	var u := _t - _show_sec
	var w := BossCamPath.blend_weight(u, BossCamPath.return_sec(boss_type))
	if _wave != null:
		_wave.tick(u)
		_fly_wave(u)
		_clean.update(_cam.global_position, _cam.global_position - _cam.global_basis.z * 12.0)
		return w
	var shot := _flight(u)
	var k := BossCamPath.smooth(u / BossCamPath.HANDOVER)
	_apply(BossCamPath.blend(_show_end, shot[0], k), lerpf(_show_fov, shot[1], k), w)
	_lift(k * (1.0 - w))
	_clean.update(_cam.global_position, _cam.global_position - _cam.global_basis.z * 12.0)
	return w


## The wave's flight: no handover, its first frame is the pose it starts from (the talk camera's, or the
## showcase's last). Planes and grade ease from that camera's to the player's as it descends.
func _fly_wave(u: float) -> void:
	var live := _live_cam()
	var land := _talk if live == null else live.get_global_transform_interpolated()
	var from := _talk if _talk_given else _show_end
	var from_fov := _talk_fov if _talk_given else _show_fov
	var down := BossCamPath.final_land(u)
	if _talk_given and live != null:
		_near0 = _geo(_talk_near, live.near, down)
		_far0 = _geo(_talk_far, live.far, down)
		_grade(down)
	var fov := BossCamPath.final_fov(u, from_fov, live.fov if live != null else from_fov)
	_apply(_wave.camera(u, from, land), fov, BossCamPath.blend_weight(u, BossCamPath.WAVE))


## `a` to `b` by `k`, as a ratio: a far plane does not shrink in one visible lurch.
static func _geo(a: float, b: float, k: float) -> float:
	return a * pow(b / a, k)


## The finale's grade at `k` of the way to the player's camera: exposure and depth of field.
func _grade(k: float) -> void:
	var live := _live_cam()
	var goal := live.attributes as CameraAttributesPractical if live != null else null
	_attrs.exposure_multiplier = lerpf(_exp_a, goal.exposure_multiplier if goal != null else 1.0, k)
	if goal != null:
		_attrs.dof_blur_near_enabled = goal.dof_blur_near_enabled
		_attrs.dof_blur_far_enabled = goal.dof_blur_far_enabled
		_attrs.dof_blur_near_distance = goal.dof_blur_near_distance
		_attrs.dof_blur_near_transition = goal.dof_blur_near_transition
		_attrs.dof_blur_far_distance = goal.dof_blur_far_distance
		_attrs.dof_blur_far_transition = goal.dof_blur_far_transition
		_attrs.dof_blur_amount = lerpf(_dof_a, goal.dof_blur_amount, k)


## 0..1 of FLIGHT_LIFT (nothing else sets the night's brightness outside the finale, which has no flight).
func _lift(amount: float) -> void:
	var env := world.get("_env") as Environment
	if env != null:
		_lifted = amount > 0.0
		env.adjustment_brightness = 1.0 + FLIGHT_LIFT * amount


## The double bows out; the real boss is back where it stood, with whoever came with it.
func _end_show() -> void:
	if _show == null:
		return
	_show.retire()
	_show = null
	_clean.hide_cast(false)


func _apply(from: Transform3D, from_fov: float, w: float) -> void:
	var live := _live_cam()
	if live == null:
		_cam.global_transform = from
		_cam.fov = from_fov
		return
	_cam.global_transform = BossCamPath.blend(from, live.get_global_transform_interpolated(), w)
	_cam.fov = lerpf(from_fov, live.fov, w)
	_cam.near = lerpf(_near0, live.near, w)
	_cam.far = lerpf(_far0, live.far, w)
	_cam.attributes = live.attributes if w > 0.92 else _attrs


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
	if _wall >= BossCamPath.timeout(boss_type) or not is_instance_valid(world.get("_me")) \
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
		if _attrs != null:
			_grade(w)
		if _lifted:
			_lift(1.0 - w)
	else:
		w = _direct()
	_tick_ui(step, w)
	if w >= 1.0:
		_finish()


func skip() -> void:
	if not _begun or _ended or _skip_t >= 0.0 or _t < GRACE:
		return
	_skip_t = 0.0
	_skip_from = _cam.global_transform
	_skip_fov = _cam.fov
	_near0 = _cam.near   # the blend goes on from the lens as it is now
	_far0 = _cam.far
	if _attrs != null:
		_exp_a = _attrs.exposure_multiplier
		_dof_a = _attrs.dof_blur_amount
	_end_show()
	_let_go_wave(true)   # the town jumps to how he left it
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs != null and (gs.s.get("peers", [1]) as Array).size() <= 1:   # with a partner the boss waits for them
		for held in _held:
			_release(held)
		var night := world.get("_night") as Node   # not by its class: it names an autoload, and tests compile this file
		if boss_type == "boss_sitan" and night != null:
			night.call("end_final_entrance")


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


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = LAYER
	add_child(_ui)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # how Touch.gui_at hands a finger over as the mouse
	_root.gui_input.connect(_on_tap)
	_ui.add_child(_root)
	# the world's level: --quality and the setting. Over the decay wave only in the finale's flight, where it follows
	# the camera's speed and leaves the middle of the picture, and so the front, clear.
	if int(world.get("_quality")) > GraphicsQuality.SMOOTH and (boss_type != "boss_sitan" or _talk_given):
		var mat := ShaderMaterial.new()
		mat.shader = blur_shader()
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
	if BossCamPath.CARDS.has(boss_type):
		var words: Array = BossCamPath.CARDS[boss_type]
		_card = VBoxContainer.new()
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_theme_constant_override("separation", 0)
		var name_l := Cutscene._label(str(words[0]), 70, Color("ff4a3a"), 16)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var rule := ColorRect.new()
		rule.color = Cutscene.GOLD
		rule.custom_minimum_size = Vector2(120, 4)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sub_l := Cutscene._label(str(words[1]), 26, Cutscene.CREAM, 8)
		sub_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for n: Control in [name_l, rule, sub_l]:
			_card.add_child(n)
		_shade = _card_shade()
		_root.add_child(_shade)
		_card.modulate.a = 0.0
		_root.add_child(_card)
	var touch := get_tree().root.get_node_or_null("Touch")
	_hint = Cutscene._label("Tap to skip" if touch != null and bool(touch.get("active")) else "Any key  Skip", 20, Cutscene.CREAM, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_hint)
	_tick_ui(0.0, 0.0)


## A soft dark wash from the left edge, so the name reads over a lit ground.
func _card_shade() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.02, 0.05, 0.75))
	g.set_color(1, Color(0.05, 0.02, 0.05, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 4
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _tick_ui(delta: float, w: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	# the finale's bars are the ones the talk had: the same height from the first frame, no opening
	var share := FINAL_BAR_SHARE if _talk_given else BAR_SHARE
	var open := (1.0 if _talk_given else minf(_t / 0.35, 1.0)) * (1.0 - w)
	var h := vp.y * share * ease(open, 0.6)
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(vp.x, h)
	_bars[1].position = Vector2(0, vp.y - h)
	_bars[1].size = Vector2(vp.x, h)
	_hint.size = Vector2(300.0, 30.0)
	_hint.position = Vector2(vp.x - 340.0, vp.y - vp.y * share * 0.5 - 15.0)
	_hint.modulate.a = 0.75 * open
	if _card != null:
		# the finale has no showcase to hold the name: it comes in once the camera is moving, and is gone before it lands
		var from := CARD_FINAL_FROM if _talk_given else CARD_FROM
		var until := CARD_FINAL_TO if _talk_given else _show_sec + 1.1
		var k := _t - from
		_card.modulate.a = clampf(minf(k / 0.25, (until - _t) / 0.5), 0.0, 1.0) * (1.0 - w)
		var slide := 1.0 - ease(clampf(k / 0.45, 0.0, 1.0), 0.35)
		_card.position = Vector2(vp.x * 0.07 - 90.0 * slide, vp.y * (1.0 - share) - 150.0)
		_shade.modulate.a = _card.modulate.a
		_shade.position = Vector2(0, _card.position.y - 14.0)
		_shade.size = Vector2(vp.x * 0.55, 150.0)
	if _blur != null and delta > 0.0:
		# from what the camera really did this frame, so the whip turn and the rise blur too, and a still shot never
		var speed := _cam.global_position.distance_to(_last_pos) / delta
		var swing := wrapf(_cam.global_rotation.y - _last_yaw, -PI, PI) / delta
		var calm := 1.0 - BossCamPath.smooth((w - 0.5) / 0.5)
		# the finale's blur is the camera's speed from the first moment (it starts at rest); the others' from a cruise
		var zoom := clampf(speed / BLUR_SPEED if _talk_given else (speed - 5.0) / 22.0, 0.0, 1.0) * (FINAL_BLUR if _talk_given else 0.11) * calm
		var pan := clampf(swing * 0.005, -0.016, 0.016) * calm
		_blur.visible = zoom > 0.004 or absf(pan) > 0.004
		var mat := _blur.material as ShaderMaterial
		mat.set_shader_parameter("zoom", zoom)
		mat.set_shader_parameter("core", FINAL_CORE if _talk_given else 0.08)
		mat.set_shader_parameter("pan", Vector2(pan, 0.0))
	_last_pos = _cam.global_position
	_last_yaw = _cam.global_rotation.y


func _let_go_wave(skipped: bool) -> void:
	if is_instance_valid(_wave):
		_wave.let_go(skipped)
	_wave = null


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
	_let_go_wave(false)
	if _lifted and is_instance_valid(world):
		_lift(0.0)
	if _clean != null:
		_clean.restore()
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
