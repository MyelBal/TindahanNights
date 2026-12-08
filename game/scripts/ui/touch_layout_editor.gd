class_name TouchLayoutEditor
extends CanvasLayer
## Settings > Edit touch controls: every phone button shows over a dimmed screen. Drag one to move it; the
## one picked last gets Smaller / Bigger; the sliders set the size and see-through of them all; Reset puts
## everything back. Changes save as they are made (Touch.layout, settings.cfg). Done or Back closes it.

signal closed

const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const STEP := 0.1   # Smaller / Bigger: 10% a press

var hud: TouchHud
var _hint: Label
var _dim: CanvasLayer


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The dim goes under the buttons (TouchHud is layer 45) and lets every finger through.
	_dim = CanvasLayer.new()
	_dim.layer = 44
	add_child(_dim)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.06, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.add_child(shade)
	var panel := UiKit.panel(GOLD, Color(PLUM, 0.96), 16)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(UiKit.label("EDIT TOUCH CONTROLS", 22, GOLD))
	_hint = UiKit.label("", 15, CREAM, false, true)
	_hint.custom_minimum_size = Vector2(380, 0)
	col.add_child(_hint)
	var t := get_node("/root/Touch")
	col.add_child(_slider("All buttons", 0.7, 1.5, float(t.control_size), func(v: float) -> void: t.control_size = v))
	col.add_child(_slider("See-through", 0.25, 1.0, float(t.opacity), func(v: float) -> void: t.opacity = v))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	row.add_child(_button("Smaller", CREAM, func() -> void: hud.resize_selected(-STEP)))
	row.add_child(_button("Bigger", CREAM, func() -> void: hud.resize_selected(STEP)))
	row.add_child(_button("Reset all", Color("e7a18f"), func() -> void: t.reset_layout()))
	row.add_child(_button("Done", GOLD, close))
	hud.editing = true
	_place.call_deferred(panel)


## Along the top, a little to the stick's side of the middle: clear of the move stick (bottom corner), the fire
## button's ring (the other side) and the gun (bottom middle). Left-handed, all of it mirrored.
func _place(panel: Control) -> void:
	var vis := get_viewport().get_visible_rect().size
	panel.size = panel.get_combined_minimum_size()
	var share := 0.58 if bool(get_node("/root/Touch").left_handed) else 0.42
	panel.position = Vector2(clampf(vis.x * share - panel.size.x * 0.5, 8.0, vis.x - panel.size.x - 8.0), 8.0)


func _process(_delta: float) -> void:
	var picked := hud.selected
	_hint.text = "Drag a button to move it. Tap one, then Smaller or Bigger." if picked == "" \
		else "%s: %d%%. Drag to move, or Smaller / Bigger." % [_name(picked), int(round(hud.selected_size() * 100.0))]


## Done (or the Back gesture: Touch calls this).
func close() -> void:
	hud.editing = false
	get_node("/root/Touch").save_layout()
	closed.emit()
	queue_free()


static func _name(key: String) -> String:
	return {"main": "Fire / Use", "top2": "View / Bag", "stick": "Move stick", "gun": "Gun wheel", "ads": "Aim",
		"q": "Q", "e": "E"}.get(key, key.capitalize())


func _slider(label: String, lo: float, hi: float, value: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := UiKit.label(label, 16, CREAM, false)
	l.custom_minimum_size = Vector2(130, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(220, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(on_change)
	row.add_child(s)
	return row


func _button(text: String, c: Color, cb: Callable) -> Button:
	var b := UiKit.button(text, c, "sm")
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b
