class_name LootIcon
extends Control
## The picture of an expedition find (a material or a blueprint), drawn in code so it stays crisp at any size:
## the inventory's cards and the chest reveal use it (user: "add proper images for the one that you can get
## from exploration"). A soft glow in the item's rarity colour sits behind it.

var id := "":
	set(v):
		id = v
		queue_redraw()
var glow := true


## What kind of picture an item id gets: "scrap", "bamboo", "anting", "moonstone", "diwata_tear", or for a
## blueprint "bp_tower" / "bp_ride" / "bp_gun"; "" for an id that is not loot.
static func kind_of(item: String) -> String:
	if LootRules.MATERIALS.has(item):
		return item
	if not LootRules.BLUEPRINTS.has(item):
		return ""
	if item in ["bp_motor", "bp_sportbike", "bp_sportscar"]:
		return "bp_ride"
	if item == "bp_rifle":
		return "bp_gun"
	return "bp_tower"


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var c := o + Vector2(s, s) * 0.5
	var rar: String = LootRules.MATERIALS.get(id, LootRules.BLUEPRINTS.get(id, {})).get("rarity", "common")
	var rc: Color = LootRules.COLORS.get(rar, Color.WHITE)
	if glow:
		for i in 6:   # soft rarity glow: stacked translucent discs
			draw_circle(c, s * (0.5 - i * 0.06), Color(rc, 0.05 + i * 0.025))
	match kind_of(id):
		"scrap": _gear(c, s)
		"bamboo": _bamboo(c, s)
		"anting": _anting(c, s)
		"moonstone": _moonstone(c, s)
		"diwata_tear": _tear(c, s)
		"bp_tower", "bp_ride", "bp_gun": _blueprint(o, s, kind_of(id))


func _gear(c: Vector2, s: float) -> void:
	var steel := Color("9aa3ad")
	for k in 8:   # teeth
		var a := TAU * k / 8.0
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		var r0 := s * 0.22
		var r1 := s * 0.33
		draw_colored_polygon(PackedVector2Array([c + d * r0 - p * s * 0.05, c + d * r1 - p * s * 0.04,
			c + d * r1 + p * s * 0.04, c + d * r0 + p * s * 0.05]), steel.darkened(0.15))
	draw_circle(c, s * 0.25, steel)
	draw_arc(c, s * 0.25, 0, TAU, 32, steel.darkened(0.35), s * 0.02)
	draw_circle(c, s * 0.09, Color("3a3f4b"))
	draw_arc(c, s * 0.17, -2.4, -1.2, 10, Color(1, 1, 1, 0.55), s * 0.025)   # shine
	var b := c + Vector2(s * 0.2, s * 0.2)   # a bolt lying in front
	draw_rect(Rect2(b - Vector2(s * 0.03, s * 0.12), Vector2(s * 0.06, s * 0.16)), Color("c4ccd4"))
	draw_rect(Rect2(b - Vector2(s * 0.07, s * 0.15), Vector2(s * 0.14, s * 0.05)), Color("7d8790"))


func _bamboo(c: Vector2, s: float) -> void:
	var green := Color("7cbf4a")
	for k in 3:
		var x := c.x + (k - 1) * s * 0.15
		var top := c.y - s * (0.34 - 0.05 * absi(k - 1))
		var bot := c.y + s * 0.34
		draw_rect(Rect2(Vector2(x - s * 0.055, top), Vector2(s * 0.11, bot - top)), green.darkened(0.08 * k))
		draw_rect(Rect2(Vector2(x - s * 0.035, top), Vector2(s * 0.02, bot - top)), Color(1, 1, 1, 0.25))   # sheen
		var y := top + s * 0.12
		while y < bot - s * 0.04:   # the nodes
			draw_rect(Rect2(Vector2(x - s * 0.065, y), Vector2(s * 0.13, s * 0.025)), green.darkened(0.4))
			y += s * 0.17
	draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.2, -s * 0.18), c + Vector2(s * 0.38, -s * 0.3),
		c + Vector2(s * 0.3, -s * 0.14)]), Color("9ad65e"))   # a leaf


func _anting(c: Vector2, s: float) -> void:
	var cord := Color("5a3b26")
	draw_line(c + Vector2(-s * 0.22, -s * 0.38), c + Vector2(0, -s * 0.1), cord, s * 0.025)
	draw_line(c + Vector2(s * 0.22, -s * 0.38), c + Vector2(0, -s * 0.1), cord, s * 0.025)
	var bronze := Color("d39a3c")
	var m := c + Vector2(0, s * 0.1)
	draw_circle(m, s * 0.23, bronze.darkened(0.3))
	draw_circle(m, s * 0.2, bronze)
	var tri := PackedVector2Array([m + Vector2(0, -s * 0.13), m + Vector2(s * 0.12, s * 0.09), m + Vector2(-s * 0.12, s * 0.09)])
	draw_polyline(tri + PackedVector2Array([tri[0]]), bronze.darkened(0.45), s * 0.02)
	draw_circle(m + Vector2(0, s * 0.02), s * 0.035, bronze.darkened(0.5))   # the eye in the triangle
	draw_arc(m, s * 0.15, -2.5, -1.4, 10, Color(1, 1, 1, 0.5), s * 0.02)


func _moonstone(c: Vector2, s: float) -> void:
	var pale := Color("bfe3ff")
	var pts := PackedVector2Array()
	for k in 6:
		var a := TAU * k / 6.0 + PI / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * s * 0.3)
	draw_colored_polygon(pts, pale.darkened(0.15))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.6)
	draw_colored_polygon(inner, pale)
	for k in 6:
		draw_line(pts[k], inner[k], Color(pale.darkened(0.3), 0.8), s * 0.012)
	draw_circle(c + Vector2(s * 0.04, -s * 0.02), s * 0.1, Color("eef7ff"))   # a crescent moon inside
	draw_circle(c + Vector2(s * 0.08, -s * 0.05), s * 0.085, pale)
	draw_circle(c + Vector2(-s * 0.12, -s * 0.13), s * 0.03, Color(1, 1, 1, 0.9))


func _tear(c: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	var r := s * 0.22
	var mid := c + Vector2(0, s * 0.08)
	pts.append(c + Vector2(0, -s * 0.36))   # the point at the top
	for k in 17:
		var a := -PI * 0.15 + PI * 1.3 * k / 16.0
		pts.append(mid + Vector2(cos(a), sin(a)) * r)
	draw_circle(mid, s * 0.3, Color("ff8fd0", 0.18))
	draw_colored_polygon(pts, Color("ff8fd0"))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(mid + (p - mid) * 0.62)
	draw_colored_polygon(inner, Color("ffd1ec"))
	draw_circle(mid + Vector2(-s * 0.07, -s * 0.04), s * 0.04, Color.WHITE)
	for k in 4:   # sparkles
		var a := TAU * k / 4.0 + 0.6
		var p := c + Vector2(cos(a), sin(a)) * s * 0.4
		draw_line(p - Vector2(s * 0.03, 0), p + Vector2(s * 0.03, 0), Color(1, 1, 1, 0.8), s * 0.012)
		draw_line(p - Vector2(0, s * 0.03), p + Vector2(0, s * 0.03), Color(1, 1, 1, 0.8), s * 0.012)


func _blueprint(o: Vector2, s: float, kind: String) -> void:
	var r := Rect2(o + Vector2(s * 0.14, s * 0.16), Vector2(s * 0.72, s * 0.64))
	draw_rect(r, Color("2f6fb8"))
	var line := Color(1, 1, 1, 0.16)
	var step := r.size.x / 8.0
	for k in range(1, 8):
		draw_line(Vector2(r.position.x + k * step, r.position.y), Vector2(r.position.x + k * step, r.end.y), line, 1.0)
	for k in range(1, 7):
		draw_line(Vector2(r.position.x, r.position.y + k * step), Vector2(r.end.x, r.position.y + k * step), line, 1.0)
	var fold := s * 0.12   # a folded corner
	draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - fold, r.position.y), Vector2(r.end.x, r.position.y + fold),
		Vector2(r.end.x - fold, r.position.y + fold)]), Color("8fb9e6"))
	var w := Color("f2f7ff")
	var c := r.get_center() + Vector2(0, s * 0.03)
	var t := s * 0.018
	match kind:
		"bp_ride":   # a car in outline
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.26, s * 0.06), c + Vector2(-s * 0.26, -s * 0.03),
				c + Vector2(-s * 0.12, -s * 0.05), c + Vector2(-s * 0.06, -s * 0.14), c + Vector2(s * 0.1, -s * 0.14),
				c + Vector2(s * 0.17, -s * 0.05), c + Vector2(s * 0.26, -s * 0.03), c + Vector2(s * 0.26, s * 0.06),
				c + Vector2(-s * 0.26, s * 0.06)]), w, t)
			for x in [-0.15, 0.15]:
				draw_arc(c + Vector2(s * x, s * 0.07), s * 0.055, 0, TAU, 16, w, t)
		"bp_gun":   # a rifle in outline
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.28, -s * 0.02), c + Vector2(s * 0.28, -s * 0.02),
				c + Vector2(s * 0.28, s * 0.02), c + Vector2(-s * 0.05, s * 0.02), c + Vector2(-s * 0.08, s * 0.12),
				c + Vector2(-s * 0.13, s * 0.12), c + Vector2(-s * 0.12, s * 0.03), c + Vector2(-s * 0.28, s * 0.06),
				c + Vector2(-s * 0.28, -s * 0.02)]), w, t)
		_:   # a tower in outline: base, shaft, top
			draw_rect(Rect2(c + Vector2(-s * 0.16, s * 0.08), Vector2(s * 0.32, s * 0.07)), w, false, t)
			draw_rect(Rect2(c + Vector2(-s * 0.09, -s * 0.12), Vector2(s * 0.18, s * 0.2)), w, false, t)
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.13, -s * 0.12), c + Vector2(0, -s * 0.24),
				c + Vector2(s * 0.13, -s * 0.12)]), w, t)
	draw_rect(r, Color("1d4f8a"), false, s * 0.02)
