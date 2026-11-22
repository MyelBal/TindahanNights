class_name UiKit
extends RefCounted
## The one look for every panel: warm sari-sari signage. Buttons are stamped painted boards with a dark
## lip that sinks when pressed; panels are plum boards with a colored header stripe. Sounds on hover and
## click come from the Sfx autoload (it hooks every BaseButton).

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const TEAL := Color("3f8f86")
const RED := Color("d8352f")
const MUTED := Color("7a6f68")

const SIZES := {
	"sm": {"h": 40, "font": 16, "pad": 12},
	"md": {"h": 48, "font": 20, "pad": 16},
	"lg": {"h": 56, "font": 24, "pad": 20},
}
const LIP := 5
const LIP_PRESSED := 2


## A stamped signage button. `size` is "sm", "md" or "lg".
static func button(text: String, color: Color, size := "md") -> Button:
	var b := Button.new()
	b.text = text
	var sz: Dictionary = SIZES.get(size, SIZES.md)
	b.custom_minimum_size = Vector2(0, sz.h)
	b.add_theme_font_size_override("font_size", sz.font)
	paint(b, color, int(sz.pad))
	b.button_down.connect(func() -> void: _pop(b, 0.96))
	b.button_up.connect(func() -> void: _pop(b, 1.0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	return b


## (Re)color an existing button in the kit style.
static func paint(b: Button, color: Color, pad := 16) -> void:
	var n := _board(color, pad)
	b.add_theme_stylebox_override("normal", n)
	var hv := _board(color.lightened(0.12), pad)
	b.add_theme_stylebox_override("hover", hv)
	var pr := _board(color.darkened(0.05), pad)
	pr.border_width_bottom = LIP_PRESSED
	pr.content_margin_top += LIP - LIP_PRESSED
	b.add_theme_stylebox_override("pressed", pr)
	var dis := _board(color.lerp(MUTED, 0.65), pad)
	dis.border_color = dis.bg_color.darkened(0.25)
	b.add_theme_stylebox_override("disabled", dis)
	var fc := n.duplicate() as StyleBoxFlat
	fc.draw_center = false
	fc.border_color = GOLD
	fc.set_border_width_all(3)
	fc.expand_margin_left = 3
	fc.expand_margin_right = 3
	fc.expand_margin_top = 3
	fc.expand_margin_bottom = 3
	b.add_theme_stylebox_override("focus", fc)
	var ink := ink_for(color)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.55))


## Dark ink on light boards, cream on dark ones.
static func ink_for(bg: Color) -> Color:
	return PLUM if bg.get_luminance() > 0.45 else CREAM


static func _board(c: Color, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(6)
	sb.border_color = c.darkened(0.38)
	sb.border_width_bottom = LIP
	sb.border_width_top = 0
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = true
	return sb


static func _pop(b: Control, to: float) -> void:
	if not b.is_inside_tree():
		return
	b.scale = Vector2.ONE * (to if to < 1.0 else 0.96)
	if to >= 1.0:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The panel board: plum, a colored header stripe, soft shadow.
static func panel_style(accent := GOLD, bg := Color(PLUM, 0.94), margin := 20) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(margin)
	sb.border_color = accent
	sb.border_width_top = 5
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func panel(accent := GOLD, bg := Color(PLUM, 0.94), margin := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(accent, bg, margin))
	return p


## A label; `outline` draws a plum outline so it reads over the 3D world.
static func label(text: String, size: int, color := CREAM, outline := true, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", PLUM)
		l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(200, 0)
	return l
