class_name Hud
extends CanvasLayer
## Main menu (Solo / Host / Join) over the live town, plus in-game status and aim reticle.

signal solo_pressed
signal host_pressed
signal join_pressed(address: String)
signal leave_pressed

const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const ROSE := Color("ff7aa8")
const GOLD := Color("ffd166")

var _menu: Control
var _status: Label
var _menu_status: Label
var _address: LineEdit
var _ingame: Label
var _reticle: Control


func _ready() -> void:
	_build_menu()
	_ingame = _label("", 22)
	_ingame.position = Vector2(24, 18)
	_ingame.visible = false
	add_child(_ingame)
	_reticle = Reticle.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.visible = false
	add_child(_reticle)


func show_menu(message := "") -> void:
	_menu.visible = true
	_ingame.visible = false
	_reticle.visible = false
	_menu_status.text = message
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_game(status: String) -> void:
	_menu.visible = false
	_ingame.visible = true
	_reticle.visible = true
	_ingame.text = status + "\n[Esc] leave"
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_reticle(on: bool) -> void:
	_reticle.visible = on and not _menu.visible
	_ingame.visible = on and not _menu.visible
	if not on:
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_menu_status(text: String) -> void:
	_menu_status.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not _menu.visible:
		leave_pressed.emit()


func _label(text: String, size: int, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", PLUM)
	l.add_theme_constant_override("outline_size", 8)
	return l


func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 24)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	b.add_theme_stylebox_override("normal", sb)
	var hover := sb.duplicate()
	hover.bg_color = color.lightened(0.15)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", PLUM)
	b.add_theme_color_override("font_hover_color", PLUM)
	return b


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PLUM, 0.88)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(440, 0)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	_menu.add_child(margin)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(center)
	var row := HBoxContainer.new()
	center.add_child(row)
	row.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	col.add_child(_label("Tindahan Nights", 46, GOLD))
	col.add_child(_label("a little store, two of us, and the long nights", 18))
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 10)
	pick.add_child(_label("I'm playing as", 18))
	var group := ButtonGroup.new()
	for id in ["him", "her"]:
		var b := _button("Him" if id == "him" else "Her", Color("9fc3ff") if id == "him" else ROSE)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(90, 40)
		var on := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		on.border_color = GOLD
		on.set_border_width_all(4)
		b.add_theme_stylebox_override("pressed", on)
		b.button_pressed = Game.my_look == id
		b.pressed.connect(func() -> void: Game.my_look = id)
		pick.add_child(b)
	col.add_child(pick)
	var solo := _button("Play solo", CREAM)
	solo.pressed.connect(func() -> void: solo_pressed.emit())
	col.add_child(solo)
	var host := _button("Host a game", GOLD)
	host.pressed.connect(func() -> void: host_pressed.emit())
	col.add_child(host)
	_address = LineEdit.new()
	_address.placeholder_text = "Partner's address (e.g. 100.101.102.103)"
	_address.custom_minimum_size = Vector2(0, 46)
	_address.add_theme_font_size_override("font_size", 20)
	col.add_child(_address)
	var join := _button("Join partner", ROSE)
	join.pressed.connect(func() -> void: join_pressed.emit(_address.text))
	_address.text_submitted.connect(func(t: String) -> void: join_pressed.emit(t))
	col.add_child(join)
	_menu_status = _label("", 18, ROSE)
	_menu_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	col.add_child(_menu_status)
	var ips := Net.local_addresses()
	var hint := "Your address: %s" % (", ".join(ips) if ips.size() > 0 else "no network")
	col.add_child(_label(hint, 16))


class Reticle:
	extends Control

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var p := get_viewport().get_mouse_position()
		draw_arc(p, 11, 0, TAU, 24, Color(1, 1, 1, 0.9), 2.0)
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var d := Vector2.from_angle(a)
			draw_line(p + d * 5, p + d * 16, Color(1, 1, 1, 0.9), 2.0)
		draw_circle(p, 1.6, Color("ff7aa8"))
