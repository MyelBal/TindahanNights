class_name UiKit
extends RefCounted
## The one look for every panel: warm sari-sari signage. Buttons are physical painted boards (TactileBox:
## three shadows, lit from above) that sink onto their lip when pressed and stay down until the mouse is
## released (UiKit.hold_until_release, hooked on every button by the Sfx autoload, with the sounds).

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
const BOARD_MARGIN := 5.0   # top/bottom content margin at rest (room for the face to sink LIP - 1 px)


## A stamped signage button. `size` is "sm", "md" or "lg".
static func button(text: String, color: Color, size := "md") -> Button:
	var b := Button.new()
	b.text = text
	var sz: Dictionary = SIZES.get(size, SIZES.md)
	b.custom_minimum_size = Vector2(0, sz.h)
	b.add_theme_font_size_override("font_size", sz.font)
	paint(b, color, int(sz.pad))
	b.button_down.connect(func() -> void: _pop(b, 0.985))
	b.button_up.connect(func() -> void: _pop(b, 1.0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	return b


## Put a drawn icon (Icons kind) at the left of a kit button, in the button's ink color.
static func add_icon(b: Button, kind: String) -> void:
	var ic := IconRect.new()
	ic.kind = kind
	ic.color = b.get_theme_color("font_color")
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(22, 22)
	ic.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	ic.position = Vector2(14, -11)
	ic.size = Vector2(22, 22)
	b.add_child(ic)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := b.get_theme_stylebox(st)
		if sb:
			sb.content_margin_left = maxf(sb.content_margin_left, 44.0)


## A small Control that draws one Icons kind filling its rect.
class IconRect extends Control:
	var kind := "coin"
	var color := Color.WHITE

	func _draw() -> void:
		Icons.draw(self, kind, Rect2(Vector2.ZERO, size), color)


## A row of five stars, the first `stars` filled in `color`, the rest dim (a tower's grade).
class StarRow extends Control:
	var stars := 0
	var color := Color.WHITE

	func _draw() -> void:
		var r := minf(size.y * 0.5, size.x / 10.0)
		var x0 := size.x * 0.5 - r * 4.0
		for i in 5:
			var c := Vector2(x0 + r * 2.0 * i, size.y * 0.5)
			Ornate.star5(self, c, r * 0.95, color if i < stars else Color(color, 0.18))


## (Re)color an existing button in the kit style.
static func paint(b: Button, color: Color, pad := 16) -> void:
	b.add_theme_stylebox_override("normal", _board(color, pad))
	b.add_theme_stylebox_override("hover", _board(color.lightened(0.1), pad, TactileBox.RAISED))
	var pr := _board(color, pad, TactileBox.SUNK)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	var dis := _board(color.lerp(MUTED, 0.65), pad, TactileBox.FLAT)
	dis.line = Color(Ornate.LINE, 0.35)
	b.add_theme_stylebox_override("disabled", dis)
	var fc := StyleBoxFlat.new()
	fc.draw_center = false
	fc.set_corner_radius_all(TactileBox.RADIUS + 2)
	fc.border_color = GOLD
	fc.set_border_width_all(3)
	fc.expand_margin_left = 3
	fc.expand_margin_right = 3
	fc.expand_margin_top = 3
	fc.expand_margin_bottom = 3
	fc.anti_aliasing = true
	b.add_theme_stylebox_override("focus", fc)
	var ink := ink_for(color)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.55))


## Pressed buttons stay sunk until the mouse is released, even when the pointer slides off them (Godot
## would pop them back up). While held, the normal and hover looks are swapped for the pressed one;
## releasing outside still cancels the click as usual.
static func hold_until_release(b: BaseButton) -> void:
	if b.has_meta("_held_hook"):
		return
	b.set_meta("_held_hook", true)
	b.button_down.connect(func() -> void: _hold(b, true))
	b.button_up.connect(func() -> void: _hold(b, false))


static func _hold(b: BaseButton, down: bool) -> void:
	if not is_instance_valid(b) or not (b is Control):
		return
	var keep := ["normal", "hover"]
	if down:
		var pr := b.get_theme_stylebox("pressed")
		if pr == null:
			return
		var saved := {}
		for st in keep:
			saved[st] = b.get_theme_stylebox(st) if b.has_theme_stylebox_override(st) else null
			b.add_theme_stylebox_override(st, pr)
		b.set_meta("_held", saved)
	elif b.has_meta("_held"):
		var saved: Dictionary = b.get_meta("_held")
		b.remove_meta("_held")
		for st in keep:
			if saved.get(st) != null:
				b.add_theme_stylebox_override(st, saved[st])
			else:
				b.remove_theme_stylebox_override(st)


## Dark ink on light boards, cream on dark ones.
static func ink_for(bg: Color) -> Color:
	return PLUM if bg.get_luminance() > 0.45 else CREAM


## Button board (reference style): the fill color framed by a thin cream outline on a dark lip, standing
## on three shadows and lit from above (TactileBox). Sunk, the label drops with the face: the top margin
## grows by the drop and the bottom one shrinks by it, so the button's size never changes.
static func _board(c: Color, pad: int, st := TactileBox.REST) -> TactileBox:
	var sb := TactileBox.new()
	sb.face = c
	sb.line = Ornate.LINE
	sb.line_width = 2
	sb.lip = LIP
	sb.state = st
	var d := TactileBox.drop(st, LIP)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = BOARD_MARGIN + d
	sb.content_margin_bottom = BOARD_MARGIN - d
	return sb


static func _pop(b: Control, to: float) -> void:
	if not b.is_inside_tree():
		return
	b.scale = Vector2.ONE * (to if to < 1.0 else 0.96)
	if to >= 1.0:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The panel board: plum, a colored header stripe, soft shadow.
## Panel (reference style): dark plate with a cream outline; `panel()` adds the inner hairline frame and
## star accents. `accent` tints the top edge.
static func panel_style(accent := GOLD, bg := Color(PLUM, 0.94), margin := 20) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Ornate.INK, bg.a) if bg.is_equal_approx(Color(PLUM, bg.a)) else bg
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(margin)
	sb.border_color = Ornate.LINE
	sb.set_border_width_all(2)
	sb.border_width_top = 3
	sb.border_blend = false
	sb.set_meta("accent", accent)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func panel(accent := GOLD, bg := Color(PLUM, 0.94), margin := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(accent, bg, margin))
	var orn := Control.new()
	orn.name = "Ornament"
	orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orn.draw.connect(func() -> void:
		var outer := Rect2(Vector2(-margin, -margin), orn.size + Vector2(margin, margin) * 2.0)
		var inner := outer.grow(-6.0)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color(Ornate.LINE, 0.3)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(7)
		orn.draw_style_box(sb, inner)
		orn.draw_line(Vector2(outer.position.x + 18, outer.position.y + 1.5), Vector2(outer.end.x - 18, outer.position.y + 1.5), Color(accent, 0.9), 2.0)
		Ornate.star(orn, Vector2(outer.end.x - 3, outer.position.y + 3), 10.0, Ornate.LINE)
		Ornate.star(orn, Vector2(outer.position.x + 3, outer.end.y - 3), 7.0, Color(Ornate.LINE, 0.8)))
	orn.resized.connect(orn.queue_redraw)
	p.add_child(orn)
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


## The global theme (set on the root window): branded sliders, toggles, text fields, tooltips, scrollbars,
## and a default look for any plain Button. Fonts still come from the project theme (Fredoka).
static func theme() -> Theme:
	var t := Theme.new()
	var track := _flat(PLUM.lightened(0.14), 6)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := _flat(GOLD, 6)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", _flat(GOLD.lightened(0.15), 6))
	t.set_icon("grabber", "HSlider", _circle(24, CREAM, GOLD.darkened(0.35)))
	t.set_icon("grabber_highlight", "HSlider", _circle(26, Color.WHITE, GOLD))
	t.set_icon("grabber_disabled", "HSlider", _circle(24, MUTED, MUTED.darkened(0.3)))
	for state in ["checked", "checked_disabled"]:
		t.set_icon(state, "CheckButton", _pill(true))
	for state in ["unchecked", "unchecked_disabled"]:
		t.set_icon(state, "CheckButton", _pill(false))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "CheckButton", CREAM)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		t.set_stylebox(st, "CheckButton", empty)
	var field := _flat(Color("1a111c"), 6)
	field.border_color = Color(GOLD, 0.55)
	field.border_width_bottom = 3
	field.content_margin_left = 12
	field.content_margin_right = 12
	field.content_margin_top = 8
	field.content_margin_bottom = 8
	t.set_stylebox("normal", "LineEdit", field)
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	focus.border_width_bottom = 3
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("font_placeholder_color", "LineEdit", Color(CREAM, 0.45))
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("selection_color", "LineEdit", Color(GOLD, 0.35))
	var tip := panel_style(GOLD, PLUM, 10)
	tip.shadow_size = 6
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", CREAM)
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, _flat(Color(PLUM.lightened(0.1), 0.8), 4))
		t.set_stylebox("grabber", bar, _flat(Color(GOLD, 0.55), 4))
		t.set_stylebox("grabber_highlight", bar, _flat(GOLD, 4))
		t.set_stylebox("grabber_pressed", bar, _flat(GOLD.lightened(0.2), 4))
	var probe := button("", CREAM)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(st, "Button", probe.get_theme_stylebox(st))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", PLUM)
	probe.free()
	return t


static func _flat(c: Color, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	sb.anti_aliasing = true
	return sb


## Anti-aliased filled circle with a ring, as a texture (slider grabber).
static func _circle(d: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d, d) * 0.5
	var r := d * 0.5 - 1.0
	for x in d:
		for y in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(r - dist + 0.5, 0.0, 1.0)
			var col := ring if dist > r - 3.0 else fill
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)


## Toggle switch pill: gold with a knob on the right when on, dark with the knob on the left when off.
static func _pill(on: bool) -> ImageTexture:
	var w := 48
	var h := 26
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := GOLD if on else PLUM.lightened(0.25)
	var knob := Vector2(w - h * 0.5, h * 0.5) if on else Vector2(h * 0.5, h * 0.5)
	for x in w:
		for y in h:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, h * 0.5, w - h * 0.5), h * 0.5)
			var a := clampf(h * 0.5 - 0.5 - p.distance_to(q) + 0.5, 0.0, 1.0)
			var col := bg
			var kd := p.distance_to(knob)
			if kd < h * 0.5 - 3.0:
				col = CREAM if on else MUTED.lightened(0.3)
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)
