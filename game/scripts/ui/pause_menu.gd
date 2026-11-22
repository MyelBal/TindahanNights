class_name PauseMenu
extends CanvasLayer
## Esc menu: Resume, Settings (volume, mouse sensitivity, graphics quality, fullscreen), Controls,
## Quit to title, Quit game. Pauses the game only in solo (online play keeps running).

signal resume
signal quit_to_menu

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const RED := Color("d8352f")

var _root: Control
var _page: VBoxContainer
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.06, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLUM
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(28)
	sb.border_color = GOLD
	sb.border_width_top = 6
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 18
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(460, 0)
	panel.position = Vector2(-230, -250)
	_root.add_child(panel)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 12)
	panel.add_child(_page)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		get_tree().paused = true
	_main_page()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse
	resume.emit()


func _clear() -> void:
	for c in _page.get_children():
		c.queue_free()


func _main_page() -> void:
	_clear()
	_page.add_child(_title("PAUSED"))
	_page.add_child(_btn("Resume", GOLD, close))
	_page.add_child(_btn("Settings", CREAM, _settings_page))
	_page.add_child(_btn("Controls", CREAM, _controls_page))
	_page.add_child(_btn("Quit to title", Color("e7a18f"), func() -> void:
		close()
		quit_to_menu.emit()))
	_page.add_child(_btn("Quit game", RED.lightened(0.2), func() -> void:
		get_tree().paused = false
		var w := get_tree().current_scene
		if w and w.has_method("safe_quit"):
			w.safe_quit()
		else:
			get_tree().quit()))


func _settings_page() -> void:
	_clear()
	var game := get_tree().root.get_node("Game")
	_page.add_child(_title("SETTINGS"))
	_page.add_child(_slider("Master volume", 0.0, 1.0, game.volume, func(v: float) -> void: game.volume = v))
	_page.add_child(_slider("Mouse sensitivity", 0.3, 2.5, game.mouse_sens, func(v: float) -> void: game.mouse_sens = v))
	var q := CheckButton.new()
	q.text = "High quality graphics (F3)"
	q.button_pressed = game.high_quality
	q.add_theme_font_size_override("font_size", 18)
	q.add_theme_color_override("font_color", CREAM)
	q.toggled.connect(func(on: bool) -> void:
		game.high_quality = on
		var w := get_tree().current_scene
		if w and w.has_method("set_quality"):
			w.set_quality(on))
	_page.add_child(q)
	var fs := CheckButton.new()
	fs.text = "Fullscreen"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.add_theme_font_size_override("font_size", 18)
	fs.add_theme_color_override("font_color", CREAM)
	fs.toggled.connect(func(on: bool) -> void: game.fullscreen = on)
	_page.add_child(fs)
	_page.add_child(_btn("Back", GOLD, _main_page))


func _controls_page() -> void:
	_clear()
	_page.add_child(_title("CONTROLS"))
	for line in ["WASD  Move", "Mouse  Aim / look", "Left click  Shoot / use", "F  Interact / revive partner",
			"B  Build mode (night)", "N  Start the night early (host)", "Q / E or middle drag  Rotate camera",
			"Mouse wheel  Zoom", "M  Map", "Esc  Pause", "F2  FPS counter    F3  Quality"]:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", CREAM)
		_page.add_child(l)
	_page.add_child(_btn("Back", GOLD, _main_page))


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", GOLD)
	return l


func _slider(label: String, lo: float, hi: float, value: float, on_change: Callable) -> Control:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", CREAM)
	box.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(380, 24)
	s.value_changed.connect(on_change)
	box.add_child(s)
	return box


func _btn(t: String, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(4)
	sb.border_color = c.darkened(0.35)
	sb.border_width_bottom = 5
	b.add_theme_stylebox_override("normal", sb)
	var hv := sb.duplicate()
	hv.bg_color = c.lightened(0.12)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_color_override("font_color", PLUM)
	b.add_theme_color_override("font_hover_color", PLUM)
	b.pressed.connect(cb)
	return b
