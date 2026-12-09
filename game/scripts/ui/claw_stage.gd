class_name ClawStage
extends Control
## The Sungkit Machine's page: five plush friends on discs, a claw that sweeps, one press to drop it.
## Rules and numbers are PlushRules; the host decides (GameState "plush_grab"), this only shows it.
## States: idle -> sweep -> drop -> wait -> lift -> (reveal) -> idle.

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const ROSE := Color("ff9cc2")
const WORLD_X := 2.3        # the claw's world x at sweep_x = 1 (the turtle is wide: 0.92 m between friends)
const TOY_H := 0.74
const CLAW_TOP := 2.05      # the hub's height at rest
const CLAW_LOW := TOY_H + 0.25   # the hub's height when it has dropped: the prongs end at about the plush's belly
const DROP_SEC := 0.6
const ARM_SEC := 0.25       # a press this soon after PLAY is the same tap
const WAIT_SEC := 4.0       # then "the machine blinked"
const PRONG_OPEN := 0.6
const PRONG_SHUT := -0.42

var _phase := "idle"
var _t := 0.0               # seconds into the sweep
var _phase_t := 0.0
var _wait_t := 0.0
var _x := 0.0               # sweep_x of the claw right now (what the host is told)
var _prev_x := 0.0
var _ids: Array = []        # the five on show
var _res := {}              # the host's answer to this play
var _clock := 0.0
var _hearts_shown := -1
var _auto := ""             # test flags: "auto", "miss", "near"
var _auto_wait := 1.0
var _auto_x := 0.0

var _svc: SubViewportContainer
var _vp: SubViewport
var _cam: Camera3D
var _claw: Node3D
var _prongs: Array[Node3D] = []
var _shadow: MeshInstance3D
var _slot_nodes: Array[Node3D] = []
var _toys: Array[PlushToy] = []
var _holder: Node3D         # a plush riding in the claw
var _lift_tw: Tween
var _hum: AudioStreamPlayer   # the motor, while the claw sweeps
var _play: Button
var _tap_l: Label
var _bar: Control
var _pity: Control
var _luck_l: Label
var _info_l: Label
var _msg: Label
var _bottom: VBoxContainer
var _reveal: PlushReveal


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_svc.mouse_filter = Control.MOUSE_FILTER_STOP
	_svc.gui_input.connect(_stage_input)
	add_child(_svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_4X)
	_svc.add_child(_vp)
	StaffDemo.tune_preview(_svc, _vp)
	_build_scene()
	_build_hud()
	var args := OS.get_cmdline_user_args()
	if args.has("--plush-auto"):
		_auto = "auto"
		_auto_x = 0.0
	elif args.has("--plush-near"):
		_auto = "near"
		_auto_x = 0.18
	elif args.has("--plush-miss"):
		_auto = "miss"
		_auto_x = 0.23   # between slots 2 and 3 of the first five: beyond even the "near" window of both
	_hum = AudioStreamPlayer.new()
	_hum.bus = "SFX"
	_hum.volume_db = -8.0
	add_child(_hum)
	GameState.event.connect(_on_event)
	_ids = PlushRules.line(GameState.s, GameState.my_seat())
	_rebuild_toys(false)
	refresh()


func is_busy() -> bool:
	return _phase in ["drop", "wait", "lift", "over"]


## The state changed (money, plays, the five): what is shown follows, but never in the middle of a play.
func refresh() -> void:
	if _phase == "idle":
		var now := PlushRules.line(GameState.s, GameState.my_seat())
		if now != _ids:
			_ids = now
			_rebuild_toys(true)
	_update_hud()


# ------------------------------------------------------------------ the 3D machine

func _mat(c: Color, rough := 0.75, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


## A tiled picture made in code: polka dots for the wall, a checker for the floor.
static func _tile_tex(a: Color, b: Color, dots: bool) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(a)
	for y in 64:
		for x in 64:
			if dots:
				var p := Vector2(x % 32, y % 32) - Vector2(16, 16)
				if p.length() < 5.0 and ((x / 32 + y / 32) % 2 == 0):
					img.set_pixel(x, y, b)
			elif (x / 32 + y / 32) % 2 == 1:
				img.set_pixel(x, y, b)
	return ImageTexture.create_from_image(img)


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("3b2a40")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e0")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.35, 0)
	sun.light_energy = 0.9
	_vp.add_child(sun)
	StaffDemo.tune_light(env, sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.0, 2.4)
	fill.omni_range = 9.0
	fill.light_color = Color("ffd9e6")
	fill.light_energy = 0.55
	_vp.add_child(fill)
	# Rose wall with polka dots, cream checker floor, gold posts: the inside of the cabinet.
	var wall_m := _mat(Color.WHITE, 0.9)
	wall_m.albedo_texture = _tile_tex(Color("f7a8c8"), Color("ffd0e2"), true)
	wall_m.uv1_scale = Vector3(8, 4, 1)
	wall_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_box(_vp, Vector3(12, 5, 0.1), Vector3(0, 1.6, -1.3), wall_m)
	var floor_m := _mat(Color.WHITE, 0.9)
	floor_m.albedo_texture = _tile_tex(Color("ffdca8"), Color("ffc58a"), false)
	floor_m.uv1_scale = Vector3(7, 3, 1)
	floor_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_box(_vp, Vector3(12, 0.1, 5), Vector3(0, -0.05, 0.9), floor_m)
	var gold := _mat(GOLD, 0.45)
	for sx in [-3.3, 3.3]:
		_box(_vp, Vector3(0.22, 4.6, 0.22), Vector3(sx, 1.6, -0.9), gold)
	_box(_vp, Vector3(7.0, 0.16, 0.3), Vector3(0, 3.0, -0.9), gold)
	# A striped awning along the top, red and cream.
	for i in 14:
		var c := Color("e84a5f") if i % 2 == 0 else CREAM
		_box(_vp, Vector3(0.5, 0.26, 0.34), Vector3(-3.25 + i * 0.5, 2.84, -0.9), _mat(c, 0.7))
	# The five plush friends' places.
	for i in PlushRules.SLOTS.size():
		var n := Node3D.new()
		n.position = Vector3(float(PlushRules.SLOTS[i]) * WORLD_X, 0.0, 0.0)
		_vp.add_child(n)
		_slot_nodes.append(n)
	# The claw.
	_claw = Node3D.new()
	_claw.position = Vector3(0, CLAW_TOP, 0)
	_vp.add_child(_claw)
	_box(_claw, Vector3(0.035, 3.0, 0.035), Vector3(0, 1.62, 0), _mat(Color("b9b0c8"), 0.4))
	_cyl(_claw, 0.17, 0.14, Vector3.ZERO, _mat(CREAM, 0.5))
	_cyl(_claw, 0.2, 0.04, Vector3(0, 0.0, 0), _mat(GOLD, 0.35))
	_cyl(_claw, 0.05, 0.1, Vector3(0, 0.1, 0), gold)
	for k in 3:
		var arm := Node3D.new()
		arm.rotation.y = -TAU * k / 3.0
		_claw.add_child(arm)
		var pivot := Node3D.new()
		pivot.position = Vector3(0.14, -0.05, 0)
		arm.add_child(pivot)
		_box(pivot, Vector3(0.05, 0.3, 0.05), Vector3(0, -0.15, 0), _mat(CREAM, 0.5))
		var tip := Node3D.new()
		tip.position = Vector3(0, -0.3, 0)
		tip.rotation.z = -0.85
		pivot.add_child(tip)
		_box(tip, Vector3(0.06, 0.18, 0.06), Vector3(0, -0.08, 0), gold)
		_prongs.append(pivot)
	_set_open(0.5)
	# A soft dark disc on the floor under the claw: this is how you aim.
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.25, 0.08, 0.12, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow = _cyl(_vp, 0.36, 0.006, Vector3(0, 0.012, 0), sm)
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.position = Vector3(0, 1.0, 3.5)
	_vp.add_child(_cam)
	_cam.look_at_from_position(_cam.position, Vector3(0, 0.72, 0))


func _set_open(v: float) -> void:
	for p in _prongs:
		p.rotation.z = lerpf(PRONG_SHUT, PRONG_OPEN, v)


## Five fresh toys on their discs, each with its name: "???" until you own it.
func _rebuild_toys(pop: bool) -> void:
	for n in _slot_nodes:
		for c in n.get_children():
			c.queue_free()
	_toys.clear()
	for i in _ids.size():
		var id: String = _ids[i]
		var node := _slot_nodes[i]
		var rar: String = PlushRules.FRIENDS[id].rarity
		_cyl(node, 0.3, 0.05, Vector3(0, 0.025, 0), _mat(PlushRules.COLORS[rar], 0.6, 0.25))
		var toy := PlushToy.make(id, TOY_H)
		toy.position.y = 0.05
		node.add_child(toy)
		_toys.append(toy)
		var l := Label3D.new()
		var known := PlushRules.owns(GameState.s, id)
		l.text = str(PlushRules.FRIENDS[id].name) if known else "???"
		l.font_size = 56 if known else 40
		l.pixel_size = 0.0042
		l.outline_size = 18 if known else 12
		l.outline_modulate = PLUM
		l.modulate = PlushRules.COLORS[rar] if PlushRules.owns(GameState.s, id) else Color(CREAM, 0.7)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, -0.02, 0.5)
		l.no_depth_test = true
		node.add_child(l)
		if pop:
			toy.scale = Vector3.ZERO
			create_tween().tween_property(toy, "scale", Vector3.ONE, 0.45).set_delay(0.06 * i) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ the HUD over it

func _build_hud() -> void:
	_bottom = VBoxContainer.new()
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_theme_constant_override("separation", 10)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.offset_bottom = -14.0
	add_child(_bottom)
	_bar = Control.new()   # the 8 seconds, draining
	_bar.custom_minimum_size = Vector2(420, 16)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_bar.visible = false
	_bottom.add_child(_bar)
	var hud := PanelContainer.new()   # a plum pill, so the buttons and hearts read on the bright floor
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(PLUM, 0.86)
	pill.set_corner_radius_all(30)
	pill.set_content_margin_all(10)
	hud.add_theme_stylebox_override("panel", pill)
	_bottom.add_child(hud)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	hud.add_child(row)
	var luck := VBoxContainer.new()
	luck.custom_minimum_size = Vector2(190, 84)
	luck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luck.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(luck)
	_pity = Control.new()
	_pity.custom_minimum_size = Vector2(190, 40)
	_pity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pity.draw.connect(_draw_pity)
	luck.add_child(_pity)
	_luck_l = UiKit.label("", 18, GOLD)
	_luck_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	luck.add_child(_luck_l)
	_play = UiKit.button("PLAY", GOLD, "lg")
	_play.custom_minimum_size = Vector2(340, 84)
	_play.add_theme_font_size_override("font_size", 34)
	_play.focus_mode = Control.FOCUS_NONE
	_play.pressed.connect(_begin)
	row.add_child(_play)
	_tap_l = UiKit.label("", 40, CREAM)
	_tap_l.custom_minimum_size = Vector2(340, 84)
	_tap_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tap_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tap_l.visible = false
	row.add_child(_tap_l)
	_info_l = UiKit.label("", 18, Color(CREAM, 0.85), true, true)
	_info_l.custom_minimum_size = Vector2(190, 0)
	_info_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_info_l)
	_msg = UiKit.label("", 60, GOLD)
	_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_msg.offset_top = 70.0
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.modulate.a = 0.0
	add_child(_msg)


func _update_hud() -> void:
	var s: Dictionary = GameState.s
	var seat := GameState.my_seat()
	var cost := PlushRules.cost(s, seat)
	var poor := int(s.get("money", 0)) < cost
	var idle := _phase == "idle"
	_play.visible = idle
	_tap_l.visible = _phase == "sweep"
	_bar.visible = _phase == "sweep"
	if poor:
		_play.text = "Not enough pesos"
	else:
		_play.text = "PLAY  FREE" if cost == 0 else "PLAY  ₱%d" % cost
	_play.disabled = poor or not idle
	var left := PlushRules.free_left(s, seat)
	_info_l.text = ("%d free play%s left today" % [left, "" if left == 1 else "s"]) if left > 0 \
		else "₱%d a play. Free again tomorrow." % PlushRules.PRICE
	var h := PlushRules.hearts(s, seat)
	if h != _hearts_shown:
		_hearts_shown = h
		_pity.queue_redraw()
	_luck_l.text = "LUCKY GRIP!" if PlushRules.lucky(s, seat) else "Luck"
	_tap_l.text = "TAP TO DROP!" if Touch.active else "CLICK TO DROP!"


func _draw_pity() -> void:
	var h := PlushRules.hearts(GameState.s, GameState.my_seat())
	var pulse := 1.0 + (0.12 * sin(_clock * 9.0) if h >= PlushRules.LUCKY else 0.0)
	for i in PlushRules.LUCKY:
		var on := i < h
		var c := GOLD if h >= PlushRules.LUCKY else ROSE
		CuteFx.heart(_pity, Vector2(_pity.size.x * 0.5 + (i - 1) * 50.0, 20.0), 17.0 * pulse, c if on else Color(CREAM, 0.35), on)


func _draw_bar() -> void:
	var k := clampf(1.0 - _t / PlushRules.PLAY_SEC, 0.0, 1.0)
	_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color(PLUM, 0.8))
	var c := GOLD.lerp(Color("e84a5f"), 1.0 - k)
	_bar.draw_rect(Rect2(Vector2(3, 3), Vector2((_bar.size.x - 6.0) * k, _bar.size.y - 6.0)), c)


func _banner(text: String, color: Color) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)
	_msg.pivot_offset = _msg.size * 0.5
	_msg.scale = Vector2(0.6, 0.6)
	_msg.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_msg, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.1)
	tw.tween_property(_msg, "modulate:a", 0.0, 0.35)


# ------------------------------------------------------------------ playing

func _stage_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_press()


func _input(e: InputEvent) -> void:
	if _phase == "sweep" and e is InputEventKey and e.pressed and not e.echo \
			and e.keycode in [KEY_SPACE, KEY_F, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_press()


## A press while the claw sweeps drops it. The same tap that pressed PLAY must not.
func _press() -> void:
	if _phase == "sweep" and _t >= ARM_SEC:
		_drop()


func _begin() -> void:
	if _phase != "idle" or _reveal != null:
		return
	var seat := GameState.my_seat()
	if int(GameState.s.get("money", 0)) < PlushRules.cost(GameState.s, seat):
		CuteFx.sound(self, "error", "error", -6.0)
		return
	_phase = "sweep"
	_t = 0.0
	_prev_x = PlushRules.sweep_x(0.0)
	_set_open(0.8)
	CuteFx.sound(self, "claw_start", "click")
	_update_hud()


func _drop() -> void:
	if _phase != "sweep":   # the state is the guard: one request per play, however hard the key is mashed
		return
	_phase = "drop"
	_phase_t = 0.0
	_wait_t = 0.0
	_res = {}
	_set_open(1.0)
	_update_hud()
	Touch.buzz(25)
	CuteFx.sound(self, "claw_drop", "clunk", -6.0)
	GameState.request("plush_grab", [PlushRules.plays(GameState.s, GameState.my_seat()), _x])


func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or str(data.get("action", "")) != "plush_grab" or int(data.get("peer", -1)) != Net.my_id():
		return
	if not (_phase in ["drop", "wait"]):
		return
	var r := str(data.get("result", ""))
	if not (r in ["win", "near", "miss"]):   # refused, stale, bad, money: nothing was played
		_back_to_idle()
		if r == "money":
			CuteFx.sound(self, "error", "error", -4.0)
			_banner("Not enough pesos", Color("e7a18f"))
		return
	_res = data
	if _phase == "wait":
		_start_lift()


## Follows the phase, so every way out of a sweep (drop, panel closed) stops the motor.
func _run_motor() -> void:
	var on := _phase == "sweep"
	if on and _hum.stream == null:
		_hum.stream = Sfx.bank("claw_hum")   # null until it is made: asked again next frame
	if on != _hum.playing and _hum.stream != null:
		if on:
			_hum.play()
		else:
			_hum.stop()


func _process(delta: float) -> void:
	_clock += delta
	_run_motor()
	match _phase:
		"idle":
			_x = 0.0
			_claw.position.x = sin(_clock * 1.3) * 0.06
			_auto_wait -= delta
			if _auto != "" and _auto_wait <= 0.0:
				_begin()
		"sweep":
			_t += delta
			_x = PlushRules.sweep_x(_t)
			_claw.position.x = _x * WORLD_X
			for sx: float in PlushRules.SLOTS:
				if (_prev_x - sx) * (_x - sx) < 0.0:
					CuteFx.sound(self, "claw_move", "hover", -16.0)
			_prev_x = _x
			_bar.queue_redraw()
			if _auto != "" and _t > ARM_SEC and absf(_x - _auto_x) < 0.02:
				_press()
			if _t >= PlushRules.PLAY_SEC:
				_drop()
		"drop":
			_phase_t += delta
			var k := clampf(_phase_t / DROP_SEC, 0.0, 1.0)
			_claw.position.y = lerpf(CLAW_TOP, CLAW_LOW, k * k)
			_wait_t += delta
			if k >= 1.0:
				_phase = "wait"
				CuteFx.sound(self, "claw_drop", "clunk", -2.0)
				if not _res.is_empty():
					_start_lift()
		"wait":
			_wait_t += delta
			if _wait_t > WAIT_SEC:
				_banner("The machine blinked. Try again.", Color("e7a18f"))
				_back_to_idle()
		"lift", "over":
			pass
	if _holder != null and is_instance_valid(_holder):
		_holder.position.x = lerpf(_holder.position.x, _claw.position.x, 1.0 - exp(-14.0 * delta))
		_holder.position.y = _claw.position.y - (CLAW_LOW - TOY_H) - 0.0
		_holder.rotation.z = sin(_clock * 6.5) * 0.13 * clampf((_claw.position.y - CLAW_LOW) * 3.0, 0.0, 1.0)
	_shadow.position.x = _claw.position.x
	var low := clampf((CLAW_TOP - _claw.position.y) / (CLAW_TOP - CLAW_LOW), 0.0, 1.0)
	_shadow.scale = Vector3.ONE * lerpf(1.25, 0.8, low)
	_hearts_idle()


func _hearts_idle() -> void:
	if PlushRules.lucky(GameState.s, GameState.my_seat()):
		_pity.queue_redraw()   # the lucky hearts pulse


## The claw gives up (or the answer was an error): back to its place, nothing was won.
func _back_to_idle() -> void:
	if _lift_tw != null:
		_lift_tw.kill()
	_clear_holder()
	_phase = "idle"
	_auto_wait = 4.0
	_set_open(0.5)
	var tw := create_tween()
	tw.tween_property(_claw, "position:y", CLAW_TOP, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_update_hud()


func _clear_holder() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null


## The answer is here and the claw is down: close, hold a breath, and lift.
func _start_lift() -> void:
	_phase = "lift"
	var kind := str(_res.get("result", "miss"))
	var slot := clampi(int(_res.get("slot", 2)), 0, _toys.size() - 1)
	var toy := _toys[slot]
	if kind != "miss":   # the toy rides in the claw: hung from its top so it swings like a plush on a hook
		var from := toy.global_position
		_holder = Node3D.new()
		_vp.add_child(_holder)
		_holder.global_position = from + Vector3(0, TOY_H, 0)
		toy.reparent(_holder, true)
		toy.position = Vector3(0, -TOY_H, 0)
	_lift_tw = create_tween()
	_lift_tw.tween_method(_set_open, 1.0, 0.0, 0.25)
	_lift_tw.tween_callback(func() -> void: CuteFx.sound(self, "claw_grab", "press", -2.0))
	var hold_y := lerpf(CLAW_LOW, CLAW_TOP, 0.4)
	_lift_tw.tween_property(_claw, "position:y", hold_y, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tw.tween_interval(0.25)   # the held breath, every time: the claw does not tell you how it went
	match kind:
		"win":
			_lift_tw.tween_property(_claw, "position:y", CLAW_TOP, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_lift_tw.tween_callback(_show_win)
		"near":
			_lift_tw.tween_property(_claw, "position:y", lerpf(CLAW_LOW, CLAW_TOP, 0.6), 0.2)
			_lift_tw.tween_callback(_slip.bind(toy))
			_lift_tw.tween_interval(0.7)
			_lift_tw.tween_property(_claw, "position:y", CLAW_TOP, 0.4)
			_lift_tw.tween_callback(_finish_play)
		_:
			_lift_tw.tween_property(_claw, "position:y", CLAW_TOP, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_lift_tw.tween_callback(_lost.bind(kind))


## Near: the toy slips off the prongs, falls, and boops; the claw shakes its head.
func _slip(toy: PlushToy) -> void:
	_banner("SO CLOSE!", GOLD)
	CuteFx.sound(self, "claw_slip", "take", -4.0)
	_set_open(1.0)
	var holder := _holder
	_holder = null
	var floor_y := TOY_H
	var tw := create_tween()
	tw.tween_property(holder, "position:y", floor_y + 0.05, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "rotation:z", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		toy.boop()
		CuteFx.sound(self, "squeak_" + toy.id, "chirp", -8.0)
		CuteFx.sound(self, "thud", "thud", -8.0))
	tw.tween_interval(0.9)
	tw.tween_callback(holder.queue_free)
	var shake := create_tween()
	for i in 6:
		shake.tween_property(_claw, "position:x", _claw.position.x + (0.07 if i % 2 == 0 else -0.07), 0.05)
	_fly_heart(2)


func _lost(kind: String) -> void:
	_banner("Your luck is growing.", ROSE)
	CuteFx.sound(self, "claw_miss", "take", -4.0)
	_fly_heart(1 if kind == "miss" else 2)
	_finish_play()


func _show_win() -> void:
	_phase = "over"
	var id := str(_res.get("id", ""))
	var panel := _find_panel()
	_reveal = PlushReveal.new()
	_reveal.id = id
	_reveal.is_new = bool(_res.get("new", false))
	_reveal.back = int(_res.get("back", 0))
	_reveal.all_found = _reveal.is_new and PlushRules.found(GameState.s) >= PlushRules.POOL.size()
	_reveal.finished.connect(_after_reveal, CONNECT_ONE_SHOT)
	panel.add_child(_reveal)


func _after_reveal() -> void:
	_reveal = null
	_clear_holder()
	_ids = PlushRules.line(GameState.s, GameState.my_seat())
	_rebuild_toys(true)
	_finish_play()


## After a play: half a second, then the claw is ready again.
func _finish_play() -> void:
	_clear_holder()
	var t := get_tree().create_timer(0.5)
	t.timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		_phase = "idle"
		_auto_wait = 4.0
		_set_open(0.5)
		_ids = PlushRules.line(GameState.s, GameState.my_seat())
		_rebuild_toys(false)
		_update_hud())
	var tw := create_tween()
	tw.tween_property(_claw, "position:y", CLAW_TOP, 0.35)
	_res = {}


func _find_panel() -> Control:
	var n: Node = self
	while n != null and not (n is PlushPanel):
		n = n.get_parent()
	return (n as Control) if n != null else self


## A heart flies from the claw to the pity hearts: the play was not for nothing.
func _fly_heart(count: int) -> void:
	var from := _svc.global_position + _cam.unproject_position(_claw.global_position - Vector3(0, 0.5, 0))
	var to := _pity.global_position + Vector2(_pity.size.x * 0.5, 20.0)
	for i in count:
		var h := Control.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.top_level = true
		h.size = Vector2(30, 30)
		h.draw.connect(func() -> void: CuteFx.heart(h, Vector2(15, 15), 13.0, ROSE))
		add_child(h)
		h.global_position = from - Vector2(15, 15)
		var tw := h.create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(h, "global_position", to - Vector2(15, 15), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func() -> void:
			CuteFx.sound(self, "heart_pop", "chime", -10.0)
			h.queue_free()
			_pity.queue_redraw())
