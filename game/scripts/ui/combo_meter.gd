class_name ComboMeter
extends Control
## The suki combo at the bottom centre: the multiplier, the streak, eight fever pips (a draining bar in fever).
## It reads the shared state (s.combo) every frame, so both screens agree; the events only add the effects
## (the punch, the floating pesos, the pitched coin, the crack).

const W := 320.0
const H := 72.0
const LIFT := 14.0
const PUNCH_SEC := 0.18
const BREAK_SEC := 0.5
const FEVER_BANNER_SEC := 1.2
const BREAK_NOTE_MIN := 6   # "Streak of 12 lost" only for a streak that was worth something
const MULT_COLORS := [Color("fff2d6"), Color("7ee081"), Color("6ab8ff"), Color("c58bff"), Color("ffd166")]
const GOLD := Color("ffd166")
const ROSE := Color("ff8fb1")
const RED := Color("e0463c")

var _gs: Node
var _x_label: Label
var _title: Label
var _banner: Label
var _punch := 0.0
var _break_t := 0.0
var _shown_n := 0   # what is on the meter, kept for the fall when the streak breaks
var _banner_t := 0.0
var _wanted := false
var _pips := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gs = get_node("/root/GameState")
	size = Vector2(W, H)
	pivot_offset = size * 0.5
	_x_label = _label(40, Vector2(16, 6))
	_title = _label(20, Vector2(96, 14))
	_banner = _label(54, Vector2.ZERO)
	_banner.text = "FEVER!"
	_banner.visible = false


func _label(px: int, at: Vector2) -> Label:
	var l := Label.new()
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_outline_color", Color("0a0204"))
	l.add_theme_constant_override("outline_size", 7)
	add_child(l)
	return l


## DayHud says whether the day's overlays may show right now (not over a modal or a memory).
func set_wanted(on: bool) -> void:
	_wanted = on


func _process(delta: float) -> void:
	var c: Dictionary = _gs.s.get("combo", {})
	var today := int(c.get("day", -1)) == int(_gs.s.get("day", 0))
	var n := int(c.get("n", 0)) if today else 0
	_pips = int(c.get("pips", 0)) if today else 0
	var in_fever := ComboRules.fever(_gs.s)
	if _break_t > 0.0:
		_break_t -= delta
	else:
		_shown_n = n
	_punch = maxf(0.0, _punch - delta)
	_banner_t = maxf(0.0, _banner_t - delta)
	visible = _wanted and (_shown_n > 0 or in_fever)
	_banner.visible = _wanted and _banner_t > 0.0
	if not visible and not _banner.visible:
		return
	var safe := _safe()
	var fall := (1.0 - _break_t / BREAK_SEC) * 22.0 if _break_t > 0.0 else 0.0
	position = Vector2(safe.get_center().x - W * 0.5, safe.end.y - H - LIFT + fall)
	modulate.a = clampf(_break_t / BREAK_SEC, 0.0, 1.0) if _break_t > 0.0 else 1.0
	var k := 1.0 + 0.25 * sin(PI * (1.0 - _punch / PUNCH_SEC)) if _punch > 0.0 else 1.0
	scale = Vector2(k, k)
	var m := ComboRules.mult(_shown_n)
	_x_label.text = "x%d" % m
	_x_label.add_theme_color_override("font_color", RED if _break_t > 0.0 else MULT_COLORS[m - 1])
	_title.text = "SUKI COMBO %d" % _shown_n
	_title.add_theme_color_override("font_color", GOLD if in_fever else Color("fff2d6"))
	_banner.position = Vector2((W - _banner.size.x) * 0.5, -H - 8.0)
	_banner.add_theme_color_override("font_color", GOLD)
	queue_redraw()


func _safe() -> Rect2:
	var touch := get_node_or_null("/root/Touch")
	return touch.safe_rect() if touch else get_viewport_rect()


func _draw() -> void:
	var in_fever := ComboRules.fever(_gs.s)
	var m := ComboRules.mult(_shown_n)
	var edge: Color = RED if _break_t > 0.0 else (GOLD if in_fever else MULT_COLORS[m - 1])
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.07, 0.12, 0.82)
	box.border_color = edge
	box.set_border_width_all(4 if in_fever else 2)
	box.set_corner_radius_all(12)
	draw_style_box(box, Rect2(Vector2.ZERO, Vector2(W, H)))
	var y := H - 16.0
	if in_fever:
		var left := clampf((float(_gs.s.get("combo", {}).get("fever_until", 0.0)) - float(_gs.s.get("clock", 0.0))) \
			/ (ComboRules.FEVER_SEC / StoreRules.DAY_SECONDS), 0.0, 1.0)
		draw_rect(Rect2(16, y - 5, W - 32, 10), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(16, y - 5, (W - 32) * left, 10), GOLD)
		return
	var gap := (W - 32.0) / ComboRules.FEVER_PIPS
	for i in ComboRules.FEVER_PIPS:
		var at := Vector2(16.0 + gap * (i + 0.5), y)
		draw_circle(at, 6.0, Color(1, 1, 1, 0.18))
		if i < _pips:
			draw_circle(at, 6.0, ROSE)


## A step of the streak, or a break; effects only (the numbers come from the state).
func on_event(name: String, d: Dictionary) -> void:
	match name:
		"combo_step":
			_punch = PUNCH_SEC
			_break_t = 0.0
			_float_text(("+₱%d" % int(d.get("pesos", 0))) if int(d.get("pesos", 0)) > 0 else "", GOLD)
			if bool(d.get("tag", false)):
				_float_text("TAG TEAM! ♥", ROSE, -30.0)
			Snd.pitched(self, "coin", SoundBank.combo_pitch(int(d.get("n", 1)) - 1), -4.0)
			if bool(d.get("fever", false)):
				_banner_t = FEVER_BANNER_SEC
				Snd.play(self, "evolve")
		"combo_break":
			_break_t = BREAK_SEC
			_shown_n = int(d.get("from", 0))
			Snd.play(self, "error", null, -10.0)
			if int(d.get("from", 0)) >= BREAK_NOTE_MIN:
				_float_text("Streak of %d lost" % int(d.get("from", 0)), RED, -30.0)


## Text that floats up from the meter and fades; one tween, then it frees itself.
func _float_text(text: String, c: Color, rise_from := 0.0) -> void:
	if text == "":
		return
	var l := _label(26, Vector2(W * 0.5 - 70.0, rise_from - 30.0))
	l.text = text
	l.add_theme_color_override("font_color", c)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 50.0, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)
