class_name DayHud
extends CanvasLayer
## The day's extras on screen: the daily gift button and its card (more below it as the combo and events land).
## Everything here ignores the mouse except the gift button, and hides while a modal, the pause menu or a
## memory is up, so it never covers an order card or the shutter.

const GIFT_SIZE := 88.0
const PHONE_GIFT_DROP := 136.0   # under the minimap and its name plate, above the move stick's ring
const CARD_SEC := 3.5
const PENDING_SEC := 2.0
const CREAM := Color("fff2d6")
const GOLD := Color("ffd166")
const ROSE := Color("ff8fb1")

var _world: Node
var _gs: Node
var _gift_btn: Button
var _gift_art: Control
var _card: PanelContainer
var _card_lines: VBoxContainer
var _card_left := 0.0
var _pending_until := 0
var _t := 0.0
var _flags_done := false
var _combo: ComboMeter
var _banner: EventBanner


func _ready() -> void:
	layer = 4
	name = "DayHud"
	_world = get_parent()
	_gs = get_node("/root/GameState")
	_gs.event.connect(_on_event)
	_build_gift()
	_build_card()
	_combo = ComboMeter.new()
	_combo.name = "ComboMeter"
	add_child(_combo)
	_banner = EventBanner.new()
	_banner.name = "EventBanner"
	add_child(_banner)


func _build_gift() -> void:
	_gift_btn = Button.new()
	_gift_btn.name = "GiftButton"
	_gift_btn.flat = true
	_gift_btn.focus_mode = Control.FOCUS_NONE
	_gift_btn.custom_minimum_size = Vector2(GIFT_SIZE, GIFT_SIZE)
	_gift_btn.size = Vector2(GIFT_SIZE, GIFT_SIZE)
	_gift_btn.tooltip_text = "Daily gift"
	_gift_btn.pressed.connect(_press_gift)
	add_child(_gift_btn)
	_gift_art = Control.new()
	_gift_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gift_art.draw.connect(_draw_gift)
	_gift_btn.add_child(_gift_art)
	_gift_btn.visible = false


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.07, 0.12, 0.92)
	box.border_color = GOLD
	box.set_border_width_all(3)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(18)
	_card.add_theme_stylebox_override("panel", box)
	_card_lines = VBoxContainer.new()
	_card_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_lines.add_theme_constant_override("separation", 6)
	_card.add_child(_card_lines)
	_card.visible = false
	add_child(_card)


func _process(delta: float) -> void:
	_t += delta
	_apply_test_flags()
	var show := _shown()
	_combo.set_wanted(show and str(_gs.s.get("phase", "")) == "day")
	_banner.set_wanted(show and str(_gs.s.get("phase", "")) == "day")
	var s: Dictionary = _gs.s
	var want_btn := show and bool(s.get("gift_ready", false)) and _card_left <= 0.0
	_gift_btn.visible = want_btn
	_gift_btn.disabled = Time.get_ticks_msec() < _pending_until
	var safe := _safe()
	if want_btn:
		_gift_btn.position = _gift_spot(safe)
		_gift_art.queue_redraw()
	if _card_left > 0.0:
		_card_left -= delta
		if _card_left <= 0.0 or not show:
			_close_card()
		else:
			_card.position = Vector2(safe.get_center().x - _card.size.x * 0.5, safe.position.y + safe.size.y * 0.30)


## Where the player can see: the whole screen on a PC, inside the notch and gesture bar on a phone.
func _safe() -> Rect2:
	var touch := get_node_or_null("/root/Touch")
	return touch.safe_rect() if touch else get_viewport().get_visible_rect()


## Day and summary only, and not over a memory, a payment or the pause menu.
func _shown() -> bool:
	if not (str(_gs.s.get("phase", "")) in ["day", "summary"]):
		return false
	if bool(_world.get("_in_memory")):
		return false
	var ui: Node = _world.get("_store_ui")
	if ui and ui.has_method("has_modal") and ui.has_modal():
		return false
	var pause: Node = _world.get("_pause")
	return not (pause and pause.has_method("is_open") and pause.is_open())


func _show_on_touch() -> bool:
	var touch := get_node_or_null("/root/Touch")
	return touch != null and bool(touch.active)


# ------------------------------------------------------------------ the gift

func _press_gift() -> void:
	if not _gift_btn.visible or Time.get_ticks_msec() < _pending_until:
		return   # a second tap while the first is in flight asks for nothing
	_pending_until = Time.get_ticks_msec() + int(PENDING_SEC * 1000.0)
	_gs.request("gift_open", [GiftRules.count(_gs.s)])


func _unhandled_key_input(event: InputEvent) -> void:
	# In first person on a PC the mouse is captured, so the button cannot be clicked: U opens the gift.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_U \
			and _gift_btn.visible and not _show_on_touch():
		_press_gift()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _card_left <= 0.0:
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	var space: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE
	var tap: bool = (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed
	if esc or space or tap:
		_close_card()
		if esc:
			get_viewport().set_input_as_handled()   # this Esc closed the card, it does not also open the pause menu


func _on_event(name: String, data: Dictionary) -> void:
	_combo.on_event(name, data)
	_banner.on_event(name, data)
	match name:
		"gift_open":
			_pending_until = 0
			_open_card(data)
		"result":
			if str(data.get("action", "")) == "gift_open":
				_pending_until = 0


func _open_card(d: Dictionary) -> void:
	for c in _card_lines.get_children():
		c.queue_free()
	var ninth := bool(d.get("ninth", false))
	_line("NINE HEARTS ON THE NINTH" if ninth else "DAILY GIFT", 28, ROSE if ninth else GOLD)
	if int(d.get("pesos", 0)) > 0:
		_line("+₱%d" % int(d.pesos), 40, CREAM)
	var treats: Dictionary = d.get("treats", {})
	if not treats.is_empty():
		_line("%d of each treat" % int(treats.values()[0]), 28, CREAM)
	if ninth:
		_line("♥ ".repeat(GiftRules.NINTH_HEARTS).strip_edges(), 30, ROSE)
	_line("Come back tomorrow for another", 20, Color("d8c8b0"))
	_card.visible = true
	_card.reset_size()
	_card_left = CARD_SEC
	Snd.play(self, "coin")


func _close_card() -> void:
	_card_left = 0.0
	_card.visible = false


func _line(text: String, px: int, c: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color("0a0204"))
	l.add_theme_constant_override("outline_size", 6)
	_card_lines.add_child(l)


## A wrapped box with a ribbon; the bow wiggles for a moment every 3 seconds.
func _draw_gift() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(GIFT_SIZE, GIFT_SIZE))
	var wig := sin(_t * 30.0) * 0.12 if fmod(_t, 3.0) < 0.5 else 0.0
	var body := Rect2(r.position + Vector2(10, 34), Vector2(68, 46))
	_gift_art.draw_rect(body, Color("e0577b"))
	_gift_art.draw_rect(Rect2(body.position + Vector2(0, -8), Vector2(68, 14)), Color("f27a9b"))
	_gift_art.draw_rect(Rect2(body.position + Vector2(29, -8), Vector2(10, 54)), GOLD)
	_gift_art.draw_set_transform(Vector2(44, 24), wig, Vector2.ONE)
	_gift_art.draw_rect(Rect2(Vector2(-20, -10), Vector2(18, 14)), GOLD)
	_gift_art.draw_rect(Rect2(Vector2(2, -10), Vector2(18, 14)), GOLD)
	_gift_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _show_on_touch():
		var f := ThemeDB.fallback_font
		_gift_art.draw_string(f, Vector2(0, GIFT_SIZE - 4), "[U]", HORIZONTAL_ALIGNMENT_CENTER, GIFT_SIZE, 20, CREAM)


# ------------------------------------------------------------------ test flags (host only)

func _apply_test_flags() -> void:
	if _flags_done or str(_gs.s.get("phase", "")) != "day" or not _gs.is_host():
		return
	_flags_done = true
	for a in OS.get_cmdline_user_args():
		if a == "--gift":
			var g: Dictionary = _gs.s.get("gift", {"n": 0})
			_gs.s["gift"] = {"last": "", "n": int(g.get("n", 0))}
			_gs.s["gift_ready"] = true
		elif a.begins_with("--combo="):   # screenshots: start with a streak of N
			ComboRules.state(_gs.s).n = int(a.get_slice("=", 1))
		elif a.begins_with("--event="):   # screenshots: start this event 3 s in
			get_tree().create_timer(3.0).timeout.connect(_start_test_event.bind(a.get_slice("=", 1)))
		elif a.begins_with("--pips="):
			ComboRules.state(_gs.s).pips = int(a.get_slice("=", 1))
		elif a == "--giftpress":   # screenshots: tap the gift once, 2 s in
			get_tree().create_timer(2.0).timeout.connect(_press_gift)
		elif a == "--ninth":
			DayFun.test_today = "2026-12-09"


## Left edge. On a PC at middle height; on a phone just under the minimap, above the move stick's ring, so a thumb
## on the stick never lands on the gift.
func _gift_spot(safe: Rect2) -> Vector2:
	var x := safe.position.x + 14.0
	if _show_on_touch():
		var at := Rect2(x, safe.position.y + PHONE_GIFT_DROP, GIFT_SIZE, GIFT_SIZE)
		return TouchRules.hand_rect(at, safe, bool(get_node("/root/Touch").left_handed)).position
	return Vector2(x, safe.position.y + safe.size.y * 0.5 - GIFT_SIZE * 0.5)


func _start_test_event(id: String) -> void:
	EventRules.plan(_gs.s, RandomNumberGenerator.new())
	for x in EventRules.start(_gs.s, id, RandomNumberGenerator.new()):
		_gs._emit(x[0], x[1])
