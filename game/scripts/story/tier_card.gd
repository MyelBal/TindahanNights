class_name TierCard
extends CanvasLayer
## The stamp card of the store reveal: "DALE UNLOCKED!" slammed on in the brand's colours, then what is new, one
## line at a time. Driven by the scene's clock (no tweens), and it never takes a tap: a tap still skips the scene.

const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const INK := Color("1a0e08")
const SLAM := 0.28
const LINE_AT := 0.25
const LINE_GAP := 0.14

var _panel: PanelContainer
var _stamp: PanelContainer
var _rows: Array[Control] = []


func _init(info: Dictionary, lines: Array[String]) -> void:
	layer = Cutscene.LAYER + 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	var board: Color = info.board
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(Color("22142e", 0.94), board, 5, 22, 22.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	_stamp = PanelContainer.new()
	_stamp.add_theme_stylebox_override("panel", _box(board, info.text, 4, 12, 10.0))
	_stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stamp.add_child(_label("%s UNLOCKED!" % str(info.name).to_upper(), 52, info.text, 10 if (info.text as Color).get_luminance() > 0.6 else 0))
	column.add_child(_stamp)
	var head := _label("WHAT'S NEW", 18, GOLD, 4)
	column.add_child(head)
	_rows.append(head)
	for line in lines:
		var row := _label("★  " + line, 26, CREAM, 6)
		column.add_child(row)
		_rows.append(row)
	var foot := _label("Look what the two of you built. ♥", 22, Color("ff9ac0"), 6)
	column.add_child(foot)
	_rows.append(foot)
	for c: Control in [_panel, column, _stamp]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)


## `t` seconds since the card's moment (negative: not yet). `area` is the room between the bars, inside the safe area.
func show_time(t: float, area: Rect2) -> void:
	_panel.visible = t >= 0.0
	if t < 0.0:
		return
	var want := _panel.get_combined_minimum_size()
	_panel.size = want
	var fit := minf(1.0, minf(area.size.x / want.x, area.size.y / want.y))
	_panel.position = Vector2(area.get_center().x - want.x * 0.5, area.end.y - want.y * (0.5 + fit * 0.5))
	_panel.pivot_offset = want * 0.5
	var k := clampf(t / SLAM, 0.0, 1.0)
	_panel.scale = Vector2.ONE * fit * (1.0 + 0.7 * (1.0 - TierMakeover.back_out(k)))
	_panel.modulate.a = clampf(t / 0.12, 0.0, 1.0)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.rotation = deg_to_rad(-2.5) * TierMakeover.back_out(k)
	for i in _rows.size():
		_rows[i].modulate.a = clampf((t - LINE_AT - LINE_GAP * i) / 0.2, 0.0, 1.0)


static func _box(bg: Color, edge: Color, width: int, radius: int, margin: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 12
	return s


static func _label(text: String, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	return l
