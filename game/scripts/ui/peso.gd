class_name Peso
extends RefCounted
## Philippine money drawn in code, after the current series: coins ₱1, ₱5 (scalloped), ₱10, ₱20
## (two-tone), bills ₱50 red, ₱100 violet, ₱200 green, ₱500 yellow, ₱1000 blue. Generic designs (no real
## portraits or seals): the colors, sizes and shapes people recognize, with the value large on the face.

const COINS := [1, 5, 10, 20]
const BILL_COLORS := {50: Color("d6453d"), 100: Color("7b5fb5"), 200: Color("3f9a5a"), 500: Color("e8b923"), 1000: Color("3b78c4")}


static func is_coin(v: int) -> bool:
	return v in COINS


## Natural size of a piece in pixels (coins grow with value; bills share one size).
static func size_of(v: int, scale := 1.0) -> Vector2:
	if is_coin(v):
		var d: float = {1: 40.0, 5: 44.0, 10: 48.0, 20: 52.0}[v]
		return Vector2(d, d) * scale
	return Vector2(104, 50) * scale


static func draw(ci: CanvasItem, v: int, r: Rect2, hover := false) -> void:
	var f: Font = ci.get_theme_default_font()
	var c: Vector2 = r.get_center()
	if is_coin(v):
		var rad := minf(r.size.x, r.size.y) * 0.5 - 1.0
		var silver := Color("c9ccd1")
		var gold := Color("d8b25a")
		ci.draw_circle(c + Vector2(0, 2.5), rad, Color(0, 0, 0, 0.3))
		if v == 5:  # scalloped edge
			var pts := PackedVector2Array()
			for i in 36:
				var a := TAU * i / 36.0
				pts.append(c + Vector2.from_angle(a) * (rad - (1.6 if i % 4 == 0 else 0.0)))
			ci.draw_colored_polygon(pts, silver)
		else:
			ci.draw_circle(c, rad, gold if v == 20 else silver)
		var core := silver if v == 20 else silver.lightened(0.12)
		ci.draw_circle(c, rad * (0.68 if v == 20 else 0.82), core)
		ci.draw_arc(c, rad * 0.82, 0, TAU, 32, Color(0, 0, 0, 0.18), 1.2, true)
		if hover:
			ci.draw_arc(c, rad + 2.0, 0, TAU, 32, Color("ffd166"), 2.5, true)
		var fs := int(rad * 0.75)
		ci.draw_string(f, Vector2(r.position.x, c.y + fs * 0.36), str(v), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color("3a3d44"))
		ci.draw_string(f, Vector2(r.position.x, c.y + rad * 0.66), "PISO", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, maxi(7, int(rad * 0.28)), Color("4a4d55"))
	else:
		var col: Color = BILL_COLORS.get(v, Color("8aa"))
		var br := Rect2(r.position + Vector2(0, (r.size.y - r.size.x * 0.48) * 0.5), Vector2(r.size.x, r.size.x * 0.48))
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.lightened(0.25)
		sb.set_corner_radius_all(3)
		sb.border_color = col.darkened(0.25)
		sb.set_border_width_all(2)
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(0, 2)
		ci.draw_style_box(sb, br)
		var inner := br.grow(-5)
		ci.draw_rect(inner, col, true)
		ci.draw_circle(Vector2(inner.position.x + inner.size.y * 0.55, inner.get_center().y), inner.size.y * 0.36, col.lightened(0.35))  # watermark disc
		for i in 3:
			ci.draw_line(Vector2(inner.end.x - inner.size.x * 0.42, inner.position.y + 6 + i * 6), Vector2(inner.end.x - 6, inner.position.y + 6 + i * 6), Color(1, 1, 1, 0.25), 1.0)
		var fs := int(inner.size.y * 0.55)
		ci.draw_string_outline(f, Vector2(inner.position.x, inner.end.y - inner.size.y * 0.2), str(v), HORIZONTAL_ALIGNMENT_RIGHT, inner.size.x - 6, fs, 4, col.darkened(0.45))
		ci.draw_string(f, Vector2(inner.position.x, inner.end.y - inner.size.y * 0.2), str(v), HORIZONTAL_ALIGNMENT_RIGHT, inner.size.x - 6, fs, Color.WHITE)
		ci.draw_string(f, Vector2(inner.position.x + 4, inner.position.y + 11), "PISO", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.85))
		if hover:
			var hb := StyleBoxFlat.new()
			hb.draw_center = false
			hb.border_color = Color("ffd166")
			hb.set_border_width_all(3)
			hb.set_corner_radius_all(4)
			ci.draw_style_box(hb, br.grow(2))


## A clickable money piece (button with the coin/bill drawn on it).
static func button(v: int, scale := 1.0) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size_of(v, scale)
	b.tooltip_text = "₱%d %s" % [v, "coin" if is_coin(v) else "bill"]
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func() -> void: draw(b, v, Rect2(Vector2.ZERO, b.size), b.is_hovered()))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.button_down.connect(func() -> void: b.scale = Vector2.ONE * 0.92)
	b.button_up.connect(func() -> void: b.scale = Vector2.ONE)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	return b


## Split an amount into pieces, biggest first (for showing what the customer paid).
static func breakdown(amount: int) -> Array[int]:
	var out: Array[int] = []
	var left := amount
	for v in [1000, 500, 200, 100, 50, 20, 10, 5, 1]:
		while left >= v:
			out.append(v)
			left -= v
	return out
