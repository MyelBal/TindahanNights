class_name PlushReveal
extends Control
## The two seconds after a win: a capsule bounces in, wiggles three times, pops, and the plush friend hops out
## in front of turning rays. Any key or tap after SKIP_AFTER ends it; by itself it ends at END_SEC. It pauses
## nothing (the other player's game goes on), and the win is already saved when it starts.

signal finished

const SKIP_AFTER := 0.4
const END_SEC := 3.2
const POP_AT := 0.95
const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const PLUM := Color("2b1d2e")
const R := 84.0   # the capsule's radius
const PX := 440    # the plush's picture, square

var id := "keso"
var is_new := true
var back := 0
var all_found := false

var _t := 0.0
var _color := Color("c9f2b0")
var _rays: Control
var _svc: SubViewportContainer
var _toy: PlushToy
var _name_l: Label
var _sub_l: Label
var _more_l: Label
var _hint_l: Label
var _wiggles := 0
var _popped := false
var _shown := false
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_color = PlushRules.COLORS.get(str(PlushRules.FRIENDS.get(id, {}).get("rarity", "common")), PlushRules.COLORS.common)
	_rays = Control.new()   # light adds up, so the rays glow instead of greying the dark behind them
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_rays.material = add
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	_svc = SubViewportContainer.new()
	_svc.stretch = true
	_svc.custom_minimum_size = Vector2(PX, PX)
	_svc.size = Vector2(PX, PX)
	_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svc.visible = false
	add_child(_svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_4X)
	_svc.add_child(vp)
	StaffDemo.tune_preview(_svc, vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e0")
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.45, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	_toy = PlushToy.make(id, 1.0, false, PlushRules.golden_now(GameState.s, id))
	vp.add_child(_toy)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	PlushToy.frame(cam, id, 1.0, 1.0, 1.12)   # the whole toy, centred, whatever its shape
	_name_l = _label(str(PlushRules.FRIENDS.get(id, {}).get("name", "A friend")), 44, CREAM)
	var what := str(PlushRules.FRIENDS.get(id, {}).get("what", ""))
	if is_new:
		_sub_l = _label("NEW FRIEND!  %s" % what, 20, _color)
	else:
		_sub_l = _label("Again!  x%d   +₱%d" % [PlushRules.count(GameState.s, id), back], 20, GOLD)
	if all_found:
		_more_l = _label("Nine hearts. Thank you for finding us.", 20, GOLD)
	_hint_l = _label("Tap to continue" if Touch.active else "Click to continue", 15, Color(CREAM, 0.6))
	resized.connect(_layout)
	_layout()
	CuteFx.sound(self, "thud", "thud", -2.0)


func _label(text: String, size: int, color: Color) -> Label:
	var l := UiKit.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	add_child(l)
	return l


func _center() -> Vector2:
	return size * Vector2(0.5, 0.46)


func _layout() -> void:
	var c := _center()
	_svc.position = c - Vector2(PX, PX) * 0.5 - Vector2(0, 10)
	_svc.pivot_offset = Vector2(PX, PX) * 0.5
	var y := c.y + 222.0
	for l: Label in [_name_l, _sub_l, _more_l, _hint_l]:
		if l == null:
			continue
		l.size = Vector2(size.x, l.get_combined_minimum_size().y)
		l.position = Vector2(0, y)
		l.pivot_offset = Vector2(size.x * 0.5, l.size.y * 0.5)
		y += l.size.y + 2.0


func _input(e: InputEvent) -> void:
	var press: bool = (e is InputEventKey and e.pressed and not e.echo) \
		or (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()   # Esc skips this, it does not also close the machine behind it
	if _t >= SKIP_AFTER:
		_end()


func _end() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	if _t >= END_SEC:
		_end()
		return
	# The wiggles: a chirp for each of the three.
	var wig := int(maxf(0.0, (_t - 0.45) / 0.16))
	if not _popped and wig > _wiggles and _wiggles < 3:
		_wiggles += 1
		CuteFx.sound(self, "chirp", "chirp", -6.0)
	if not _popped and _t >= POP_AT:
		_pop()
	if _popped:
		_toy.rotation.y = sin((_t - POP_AT) * 1.6) * 0.7
		if not _shown and _t >= POP_AT + 0.35:
			_shown = true
			for l: Label in [_name_l, _sub_l, _more_l, _hint_l]:
				if l != null:
					l.scale = Vector2(0.6, 0.6)
					var tw := create_tween().set_parallel(true)
					tw.tween_property(l, "modulate:a", 1.0, 0.2)
					tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()
	_rays.queue_redraw()


func _pop() -> void:
	_popped = true
	var special := str(PlushRules.FRIENDS.get(id, {}).get("rarity", "")) in ["rare", "secret"]
	CuteFx.sound(self, "plush_win_rare" if special else "plush_win", "evolve", -2.0)
	Touch.buzz(60)
	CuteFx.burst(self, _center(), "heart", 40)
	CuteFx.burst(self, _center(), "star", 14, GOLD)
	_svc.visible = true
	_svc.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(_svc, "scale", Vector2(1.15, 1.15), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_svc, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_toy.cheer)


## Turning rays and a soft glow behind the plush, in its rarity colour (the idea of ChestReveal).
func _draw_rays() -> void:
	if not _popped:
		return
	var k := clampf((_t - POP_AT) / 0.3, 0.0, 1.0)
	var c := _center()
	var rr := maxf(size.x, size.y) * 0.62
	for i in 10:
		var a := _t * 0.45 + TAU * i / 10.0
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		_rays.draw_colored_polygon(PackedVector2Array([c + d * 40.0, c + d * rr + p * 70.0, c + d * rr - p * 70.0]),
			Color(_color, 0.13 * k))
	for i in 6:
		_rays.draw_circle(c, 300.0 - i * 44.0, Color(_color, 0.035 * k))


func _half(c: Vector2, rot: float, top: bool, color: Color) -> void:
	var pts := PackedVector2Array()
	var a0 := PI if top else 0.0
	for i in 21:
		var a := a0 + PI * i / 20.0
		pts.append(c + Vector2(cos(a), sin(a)).rotated(rot) * R)
	draw_colored_polygon(pts, color)
	draw_polyline(pts, Color(PLUM, 0.5), 3.0)


func _draw() -> void:
	var dim := clampf(_t / 0.2, 0.0, 1.0) * 0.86
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.04, 0.09, dim))
	var c := _center()
	if _popped:
		var k := _t - POP_AT
		var flash := 1.0 - clampf(k / 0.35, 0.0, 1.0)   # the white pop
		if flash > 0.0:
			draw_circle(c, 80.0 + 260.0 * (1.0 - flash), Color(1, 1, 1, flash * 0.9))
	# The capsule: bounces in 0..0.45, wiggles 0.45..0.95, then the halves fly apart.
	if _t < POP_AT + 0.45:
		var bounce := 0.0
		var wob := 0.0
		if _t < 0.45:
			var k := _t / 0.45
			bounce = -(1.0 - k) * 520.0 + absf(sin(k * PI * 1.5)) * 34.0 * (1.0 - k) * -1.0
		elif _t < POP_AT:
			wob = sin((_t - 0.45) * TAU / 0.16) * 0.28 * (1.0 - (_t - 0.45) / 0.5 * 0.3)
		var pos := c + Vector2(0, bounce)
		if _t < POP_AT:
			draw_set_transform(pos, wob, Vector2.ONE)
			_half(Vector2.ZERO, 0.0, true, _color)
			_half(Vector2.ZERO, 0.0, false, CREAM)
			draw_circle(Vector2(-R * 0.4, -R * 0.45), 10.0, Color(1, 1, 1, 0.7))   # a shine
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var k := (_t - POP_AT) / 0.45
			var a := 1.0 - k
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_half(c + Vector2(-180.0, -260.0) * k, -1.6 * k, true, Color(_color, a))
			_half(c + Vector2(180.0, 240.0) * k, 1.6 * k, false, Color(CREAM, a))
