class_name Ornate
extends RefCounted
## The game's HUD drawing language (after the reference the user picked): dark plum-navy fills framed by a
## thin cream double outline, pointed hexagon bar ends, four-point star sparkles, small diamond dividers,
## and parchment for maps and cards. All static draw helpers on any CanvasItem.

const INK := Color("1e1a2e")        # dark base (navy-plum)
const LINE := Color("f1e4c4")       # cream outline
const LINE_DIM := Color("b9a886")
const PARCH := Color("e6d6ae")      # parchment
const PARCH_DARK := Color("b79f6e")
const GOLD := Color("ffd166")
const RED := Color("e8433d")
const RED_HI := Color("ff8a7a")


## Hexagon (pointed ends) polygon inside `r`.
static func hex(r: Rect2, inset := 0.0) -> PackedVector2Array:
	var x := r.position.x + inset
	var y := r.position.y + inset
	var w := r.size.x - inset * 2
	var h := r.size.y - inset * 2
	var e := h * 0.5
	return PackedVector2Array([Vector2(x + e, y), Vector2(x + w - e, y), Vector2(x + w, y + e),
		Vector2(x + w - e, y + h), Vector2(x + e, y + h), Vector2(x, y + e)])


## A framed bar: dark body, cream double outline, colored fill (with a lighter top shine) up to `frac`,
## and an optional trailing (recent damage) fill.
static func bar(ci: CanvasItem, r: Rect2, frac: float, fill: Color, trail := -1.0) -> void:
	ci.draw_colored_polygon(hex(r), INK)
	var inner := r.grow(-4.0)
	if trail > frac:
		ci.draw_colored_polygon(hex(Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * clampf(trail, 0, 1)), inner.size.y))), Color(RED_HI, 0.55))
	if frac > 0.0:
		var fr := Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * clampf(frac, 0, 1)), inner.size.y))
		ci.draw_colored_polygon(hex(fr), fill)
		ci.draw_colored_polygon(hex(Rect2(fr.position + Vector2(fr.size.y * 0.3, 1.5), Vector2(maxf(2.0, fr.size.x - fr.size.y * 0.6), fr.size.y * 0.32))), Color(1, 1, 1, 0.25))
	outline(ci, hex(r), LINE, 1.6)
	outline(ci, hex(r, 2.5), Color(LINE, 0.35), 1.0)


static func outline(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, c, w, true)


## Four-point star sparkle.
static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 8:
		var a := -PI * 0.5 + i * PI / 4.0
		p.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.28))
	ci.draw_colored_polygon(p, col)


## Five-point star (a tower's grade).
static func star5(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		p.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.42))
	ci.draw_colored_polygon(p, col)


## Line with a small diamond in the middle and dots near the ends.
static func divider(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	ci.draw_line(a, b, col, 1.2, true)
	var m := (a + b) * 0.5
	ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -4), m + Vector2(5, 0), m + Vector2(0, 4), m + Vector2(-5, 0)]), col)
	ci.draw_circle(a, 2.2, col)
	ci.draw_circle(b, 2.2, col)


## Dark rounded plate with a cream double frame and star accents (HUD panels, trays).
static func plate(ci: CanvasItem, r: Rect2, stars := true) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.88)
	sb.set_corner_radius_all(10)
	sb.border_color = LINE
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)
	var sb2 := StyleBoxFlat.new()
	sb2.draw_center = false
	sb2.border_color = Color(LINE, 0.3)
	sb2.set_border_width_all(1)
	sb2.set_corner_radius_all(7)
	ci.draw_style_box(sb2, r.grow(-4))
	if stars:
		star(ci, Vector2(r.end.x - 2, r.position.y + 2), 9.0, LINE)
		star(ci, Vector2(r.position.x + 2, r.end.y - 2), 6.0, Color(LINE, 0.8))


## Slot: dark square with a thin light frame (selected = gold, thicker).
static func slot(ci: CanvasItem, r: Rect2, on: bool, ok := true) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("14111f") if ok else Color("0d0b14")
	sb.set_corner_radius_all(6)
	sb.border_color = GOLD if on else Color(LINE, 0.75 if ok else 0.35)
	sb.set_border_width_all(3 if on else 1)
	ci.draw_style_box(sb, r)


## Parchment plaque with the text centered (map location names, banners).
static func plaque(ci: CanvasItem, center: Vector2, text: String, size := 13) -> void:
	var f: Font = ThemeDB.fallback_font if ci.get_theme_default_font() == null else ci.get_theme_default_font()
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 28
	var r := Rect2(center - Vector2(w * 0.5, 11), Vector2(w, 22))
	ci.draw_colored_polygon(hex(r), PARCH)
	outline(ci, hex(r), INK, 1.4)
	ci.draw_string(f, Vector2(r.position.x, r.position.y + 16), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, INK)


## The parts of polygon `pts` inside the circle at `c` with radius `r` (0, 1 or more polygons): the round
## minimap draws only these. Slivers under MIN_AREA px² are dropped: a shape that only grazes the rim comes
## back as a flat piece that draw_colored_polygon cannot triangulate (an engine ERROR every redraw).
const MIN_AREA := 0.5


static func clip_to_circle(pts: PackedVector2Array, c: Vector2, r: float) -> Array[PackedVector2Array]:
	var circle := PackedVector2Array()
	for i in 48:
		circle.append(c + Vector2.from_angle(TAU * i / 48.0) * r)
	var out: Array[PackedVector2Array] = []
	for part in Geometry2D.intersect_polygons(pts, circle):
		if part.size() >= 3 and absf(area(part)) >= MIN_AREA:
			out.append(part)
	return out


## Signed area (shoelace).
static func area(pts: PackedVector2Array) -> float:
	var a := 0.0
	for i in pts.size():
		a += pts[i].cross(pts[(i + 1) % pts.size()])
	return a * 0.5
