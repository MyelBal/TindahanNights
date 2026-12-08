class_name Subtitles
extends Control
## Film-style subtitles for what customers say: a dark strip near the bottom of the screen with the
## speaker's name, text that types out in step with their babble voice, then fades away. Anyone can call
## `say` through the "subtitles" group. A disguised aswang's line shows in red and shivers.

const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const ASWANG := Color("ff8a8a")
const HOLD_SEC := 1.4

var _panel: PanelContainer
var _name: Label
var _text: Label
var _tween: Tween
var _shake := false
var _base_pos := Vector2.ZERO


func _ready() -> void:
	add_to_group("subtitles")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.09, 0.78)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_panel.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 17)
	_name.add_theme_color_override("font_color", GOLD)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_name)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 26)
	_text.add_theme_color_override("font_color", CREAM)
	_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_text.add_theme_constant_override("outline_size", 4)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(520, 0)
	col.add_child(_text)
	add_child(_panel)
	_panel.modulate.a = 0.0
	_panel.visible = false


## Customers talk while the store is open: the day and closing time. The last ones leave as the night
## falls, and their goodbye covered the build phase's banner at the top of the screen.
static func shown_in(phase: String) -> bool:
	return phase in ["day", "summary"]


## How far from the store's walls a customer is still heard (metres).
const HEARD_M := 9.0


## `footprint`: the store's walls on the ground (x, z).
static func heard_at(pos: Vector3, footprint: Rect2) -> bool:
	var at := Vector2(pos.x, pos.z)
	return at.distance_to(at.clamp(footprint.position, footprint.end)) <= HEARD_M


## Show `text` spoken by `speaker`. Types out over the babble's length, holds, then fades out.
func say(speaker: String, text: String, aswang := false, mood := "") -> void:
	if text.strip_edges() == "":
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null and not shown_in(str(gs.s.get("phase", ""))):
		return
	_name.text = speaker.to_upper()
	_text.text = text
	_text.add_theme_color_override("font_color", ASWANG if aswang else (Color("ff9d8a") if mood == "angry" else CREAM))
	_text.visible_ratio = 0.0
	_shake = aswang
	_panel.visible = true
	_panel.reset_size()
	await get_tree().process_frame
	var vp := get_viewport_rect().size
	# Bottom of the screen, or near the top while a payment panel covers the middle.
	var modal: bool = get_parent() != null and get_parent().has_method("has_modal") and get_parent().has_modal()
	_base_pos = Vector2((vp.x - _panel.size.x) * 0.5, 66.0 if modal else vp.y - _panel.size.y - 150.0)
	_panel.position = _base_pos + Vector2(0, 18)
	var type_sec := Babble.duration(text, aswang)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_panel, "position", _base_pos, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_text, "visible_ratio", 1.0, type_sec)
	_tween.set_parallel(false)
	_tween.tween_interval(HOLD_SEC + text.length() * 0.02)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(func() -> void:
		_panel.visible = false
		_shake = false)


func _process(_d: float) -> void:
	if _panel.visible:   # a goodbye said at closing time must not stay up into the night (it sat on its banner)
		var gs := get_node_or_null("/root/GameState")
		if gs != null and not shown_in(str(gs.s.get("phase", ""))):
			if _tween:
				_tween.kill()
			_panel.visible = false
			_shake = false
			return
	if _shake and _panel.visible:
		_panel.position = _base_pos + Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0))


func is_showing() -> bool:
	return _panel.visible
