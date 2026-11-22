class_name Calculator
extends PanelContainer
## A pocket calculator beside the cash register (optional help with the change). Click its keys or type:
## digits, + - * (or x), Backspace, Enter or = for the result, Delete or C to clear. "Count it out" puts
## the result in the drawer as the fewest bills and coins (signal count_out).

signal count_out(amount: int)

const INK := Color("1f2430")
const LCD := Color("c9d8b6")
const BODY := Color("2c2f38")

var _expr := ""
var _shown := ""
var _lcd: Label
var _sub: Label


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = BODY
	sb.set_corner_radius_all(18)
	sb.border_color = Color("4a4f5c")
	sb.set_border_width_all(2)
	sb.set_content_margin_all(14)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(290, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var title := Label.new()
	title.text = "CALCULATOR"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("9aa3b5"))
	col.add_child(title)
	var screen := PanelContainer.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = LCD
	ls.set_corner_radius_all(8)
	ls.set_content_margin_all(10)
	screen.add_theme_stylebox_override("panel", ls)
	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", 0)
	screen.add_child(sc)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 14)
	_sub.add_theme_color_override("font_color", Color(INK, 0.6))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sc.add_child(_sub)
	_lcd = Label.new()
	_lcd.add_theme_font_size_override("font_size", 34)
	_lcd.add_theme_color_override("font_color", INK)
	_lcd.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lcd.clip_text = true
	sc.add_child(_lcd)
	col.add_child(screen)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for k in ["7", "8", "9", "back", "4", "5", "6", "x", "1", "2", "3", "-", "clear", "0", "=", "+"]:
		grid.add_child(_key(k))
	col.add_child(grid)
	var out := UiKit.button("Count it out", Color("a8d5a2"), "sm")
	out.tooltip_text = "Put the result in the drawer as bills and coins"
	out.pressed.connect(func() -> void:
		var v := CalcRules.evaluate(_expr)
		if v > 0:
			count_out.emit(v))
	col.add_child(out)
	_refresh()


func _key(k: String) -> Button:
	var labels := {"back": "⌫", "clear": "C", "x": "×", "-": "−"}
	var b := Button.new()
	b.text = labels.get(k, k)
	b.custom_minimum_size = Vector2(58, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	var op := k in ["x", "-", "+", "="]
	var base := Color("ffd166") if k == "=" else (Color("4a5163") if op else (Color("8a5a5a") if k in ["back", "clear"] else Color("3a3f4c")))
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = base.lightened(0.12) if st == "hover" else (base.darkened(0.2) if st == "pressed" else base)
		s.set_corner_radius_all(10)
		s.content_margin_top = 4 if st == "pressed" else 0
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", INK if k == "=" else Color("f2f2f2"))
	b.add_theme_color_override("font_hover_color", INK if k == "=" else Color.WHITE)
	b.pressed.connect(func() -> void: _press(k))
	return b


func _press(k: String) -> void:
	if k == "=":
		var v := CalcRules.evaluate(_expr)
		_shown = CalcRules.display(_expr) + " ="
		_expr = str(v) if v >= 0 else _expr
	else:
		_shown = ""
		_expr = CalcRules.press(_expr, k)
	_refresh()
	var tw := create_tween()
	_lcd.scale = Vector2(1.04, 1.04)
	tw.tween_property(_lcd, "scale", Vector2.ONE, 0.08)


func _refresh() -> void:
	_lcd.text = CalcRules.display(_expr)
	_sub.text = _shown


## Typing on the keyboard while the register is open.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := ""
	var kc: int = event.keycode
	if kc >= KEY_0 and kc <= KEY_9:
		k = str(kc - KEY_0)
	elif kc >= KEY_KP_0 and kc <= KEY_KP_9:
		k = str(kc - KEY_KP_0)
	else:
		match kc:
			KEY_PLUS, KEY_KP_ADD: k = "+"
			KEY_MINUS, KEY_KP_SUBTRACT: k = "-"
			KEY_ASTERISK, KEY_KP_MULTIPLY, KEY_X: k = "x"
			KEY_BACKSPACE: k = "back"
			KEY_DELETE, KEY_C: k = "clear"
			KEY_ENTER, KEY_KP_ENTER, KEY_EQUAL: k = "="
	if event.shift_pressed and kc == KEY_EQUAL:
		k = "+"
	if event.shift_pressed and kc == KEY_8:
		k = "x"
	if k != "":
		_press(k)
		get_viewport().set_input_as_handled()
