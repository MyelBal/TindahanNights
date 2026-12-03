class_name StatChip
extends Control
## A stat as an icon and a short value ("burst 12", "target 6 m"): the tower cards and panels read at a glance
## instead of as a line of words. Sizes itself to its text.

const PAD := 6.0
static var _bg: StyleBoxFlat   # one rounded dark pill shared by every chip

var _icon := ""
var _text := ""
var _color := Color.WHITE
var _font_size := 15


static func make(icon: String, text: String, color: Color, font_size := 15) -> StatChip:
	var c := StatChip.new()
	c._icon = icon
	c._text = text
	c._color = color
	c._font_size = font_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _ready() -> void:
	var w := get_theme_default_font().get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x
	custom_minimum_size = Vector2(_font_size + PAD + w + PAD * 2.0, _font_size + PAD * 2.0)


func _draw() -> void:
	var h := size.y
	if _bg == null:
		_bg = StyleBoxFlat.new()
		_bg.bg_color = Color(0, 0, 0, 0.32)
		_bg.set_corner_radius_all(8)
	draw_style_box(_bg, Rect2(Vector2.ZERO, size))
	Icons.draw(self, _icon, Rect2(Vector2(PAD, (h - _font_size) * 0.5), Vector2(_font_size, _font_size)), _color)
	draw_string(get_theme_default_font(), Vector2(PAD + _font_size + PAD, h * 0.5 + _font_size * 0.36), _text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, _color)
