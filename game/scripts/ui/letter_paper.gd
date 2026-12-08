class_name LetterPaper
extends PanelContainer
## The capsule's letter: a paper card that types its text out and scrolls with it, however long it is. The paper is
## as tall as the letter needs, up to `max_h`; past that it scrolls (wheel, finger, keys, the bar), and a faded edge
## with an arrow says there is more below. Scrolling by hand stops it following the typing; a tap writes the rest.

const PAPER := Color("fbf6e4")
const INK := Color("3a2a3f")
const ROSE := Color("ff7aa8")
const RULE := Color("d9c9a8")
const WIDTH := 540.0
const MIN_H := 470.0
const MARGIN := {"left": 34, "right": 24, "top": 34, "bottom": 26}
const FONT := 20
const LINE_GAP := 6
const BAR_W := 8.0
const WAIT_SEC := 1.3       # the flash fades before the first word
const CHARS_SEC := 34.0     # a comfortable reading speed: a long letter is never typed faster than it is read
const FOLLOW := 5.0         # 1/s: how fast the page glides after the typing
const FADE_H := 54.0
const TAP_SLOP := 10.0
const WHEEL := 70.0

var text := ""
## The tallest the paper may be (the screen's room), set before it enters the tree and by fit().
var max_h := MIN_H

var _scroll: ScrollContainer
var _label: Label
var _more: Control
var _typed := -WAIT_SEC * CHARS_SEC
var _writing := false
var _follow := true
var _page := 0.0            # where the page glides to, in px (scroll_vertical is whole px)
var _set := 0               # the scroll this script set last: any other value is the reader's hand
var _tap_at := Vector2.INF


func _ready() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(8)
	for side in MARGIN:
		box.set("content_margin_" + str(side), MARGIN[side])
	box.shadow_color = Color(0, 0, 0, 0.4)
	box.shadow_size = 18
	box.shadow_offset = Vector2(0, 8)
	box.border_color = Color("e9dcb8")
	box.set_border_width_all(2)
	add_theme_stylebox_override("panel", box)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rotation = deg_to_rad(-0.8)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll.gui_input.connect(_on_paper_input)
	add_child(_scroll)
	_style_bar(_scroll.get_v_scroll_bar())
	_label = Label.new()
	_label.text = text
	_label.add_theme_font_size_override("font_size", FONT)
	_label.add_theme_color_override("font_color", INK)
	_label.add_theme_constant_override("line_spacing", LINE_GAP)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Laid out whole, then shown letter by letter: no word jumps to the next line while it is typed, and a long
	# letter is not laid out again every frame.
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_label.visible_characters = 0
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_label)
	var rules := Control.new()   # ruled lines, part of the page: they scroll with the words
	rules.show_behind_parent = true
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rules.draw.connect(_draw_rules.bind(rules))
	_label.add_child(rules)
	_more = Control.new()
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.draw.connect(_draw_more)
	add_child(_more)
	fit(max_h)


## The room changed (a window resize).
func fit(room: float) -> void:
	max_h = maxf(room, 200.0)
	if _label == null:
		return
	var w := WIDTH - float(MARGIN.left) - float(MARGIN.right)
	_label.custom_minimum_size.x = w - BAR_W - 8.0
	_scroll.custom_minimum_size = Vector2(w, clampf(_text_height(w - BAR_W - 8.0) + 8.0, MIN_H - _pad(), maxf(MIN_H, max_h) - _pad()))
	if max_h < MIN_H:
		_scroll.custom_minimum_size.y = max_h - _pad()
	custom_minimum_size = Vector2(WIDTH, _scroll.custom_minimum_size.y + _pad())
	size = custom_minimum_size
	pivot_offset = Vector2(WIDTH * 0.5, 0)


func _pad() -> float:
	return float(MARGIN.top) + float(MARGIN.bottom)


func _text_height(w: float) -> float:
	var f := _label.get_theme_font("font")
	var lines := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, FONT)
	var n := ceilf(lines.y / maxf(1.0, f.get_height(FONT)))
	return lines.y + n * LINE_GAP


func start() -> void:
	_writing = true


## All of it at once.
func finish() -> void:
	_writing = false
	_label.visible_characters = -1


func scroll_by(px: float) -> void:
	_scroll.scroll_vertical += int(px)


func scroll_page(pages: float) -> void:
	scroll_by(_scroll.size.y * 0.85 * pages)


func _process(delta: float) -> void:
	if _scroll.scroll_vertical != _set:
		_set = _scroll.scroll_vertical
		_page = float(_set)
		_follow = false
	if _writing:
		_typed += CHARS_SEC * delta
		var n := int(_typed)
		if n >= text.length():
			finish()
		elif n > 0:
			_label.visible_characters = n
		if _follow and n > 0:
			_follow_to(_label.get_character_bounds(mini(n, text.length()) - 1).end.y, delta)
	_more.queue_redraw()


## The page glides so the line being typed stays in view, a few lines above the paper's foot.
func _follow_to(y: float, delta: float) -> void:
	var want := maxf(0.0, y + FADE_H - _scroll.size.y)
	if want <= _page:
		return
	_page = lerpf(_page, want, 1.0 - exp(-FOLLOW * delta))
	_scroll.scroll_vertical = int(_page)
	_set = _scroll.scroll_vertical


## A tap (not a drag) on the paper writes the rest.
func _on_paper_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_tap_at = mb.global_position
	elif _writing and _tap_at.distance_to(mb.global_position) < TAP_SLOP:
		finish()


func _below() -> float:
	var bar := _scroll.get_v_scroll_bar()
	return bar.max_value - bar.page - bar.value


func _draw_rules(on: Control) -> void:
	var step := _label.get_line_height() + LINE_GAP
	var y := float(step)
	while y <= on.size.y:
		on.draw_line(Vector2(-4, y - 1.0), Vector2(on.size.x, y - 1.0), Color(RULE, 0.45), 1.0)
		y += step


func _draw_more() -> void:
	if _below() < 4.0 or (_writing and _follow):
		return
	var w := _more.size.x
	var h := _more.size.y
	var none := Color(PAPER, 0.0)
	_more.draw_polygon(PackedVector2Array([Vector2(-4, h - FADE_H), Vector2(w - BAR_W - 4, h - FADE_H), Vector2(w - BAR_W - 4, h), Vector2(-4, h)]),
		PackedColorArray([none, none, PAPER, PAPER]))
	var c := Vector2((w - BAR_W) * 0.5, h - 14.0 + 3.0 * sin(Time.get_ticks_msec() * 0.005))
	_more.draw_polyline(PackedVector2Array([c + Vector2(-12, -7), c + Vector2(0, 5), c + Vector2(12, -7)]), ROSE, 4.0, true)


func _draw() -> void:   # the rose margin line
	draw_line(Vector2(MARGIN.left - 14, 24), Vector2(MARGIN.left - 14, size.y - 24), Color(ROSE, 0.35), 1.0)


static func _style_bar(bar: VScrollBar) -> void:
	for part in [["scroll", RULE, 0.35], ["scroll_focus", RULE, 0.35], ["grabber", ROSE, 0.55], ["grabber_highlight", ROSE, 0.8], ["grabber_pressed", ROSE, 1.0]]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(part[1] as Color, part[2])
		b.set_corner_radius_all(int(BAR_W * 0.5))
		b.content_margin_left = BAR_W * 0.5
		b.content_margin_right = BAR_W * 0.5
		bar.add_theme_stylebox_override(part[0], b)
