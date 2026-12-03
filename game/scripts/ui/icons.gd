class_name Icons
extends RefCounted
## Flat game icons drawn with canvas primitives (no image assets, one style): solid shapes in one color,
## rounded where it helps. draw(ci, kind, rect, color) fits the icon inside `rect`.
## Kinds: heart, bullet, pistol, smg, shotgun, rifle, reload, walis, dash, heal, coin, build, skip, map,
## gear, lock, turret, wizard, cannon, salt, play, book, flag, keys, door, power, back, speaker, note,
## mouse, screen, burst (damage), clock (rate), target (range), snow (slow).


static func draw(ci: CanvasItem, kind: String, r: Rect2, c: Color) -> void:
	var s := minf(r.size.x, r.size.y)
	var o := r.get_center()
	var u := s / 16.0  # icon unit: icons are designed on a 16 x 16 grid around the center
	match kind:
		"heart":
			ci.draw_circle(o + Vector2(-3.4, -2.2) * u, 4.2 * u, c)
			ci.draw_circle(o + Vector2(3.4, -2.2) * u, 4.2 * u, c)
			ci.draw_colored_polygon(_pts(o, u, [[-7.4, -0.8], [7.4, -0.8], [0, 7.6]]), c)
		"burst":   # damage: an eight-point star
			var pts := PackedVector2Array()
			for i in 16:
				pts.append(o + Vector2.from_angle(TAU * i / 16.0 - PI * 0.5) * (7.4 if i % 2 == 0 else 3.4) * u)
			ci.draw_colored_polygon(pts, c)
		"clock":   # fire rate
			ci.draw_arc(o, 6.2 * u, 0, TAU, 28, c, 1.8 * u, true)
			ci.draw_line(o, o + Vector2(0, -4.2) * u, c, 1.8 * u, true)
			ci.draw_line(o, o + Vector2(3.2, 1.2) * u, c, 1.8 * u, true)
		"target":  # range
			ci.draw_arc(o, 6.6 * u, 0, TAU, 28, c, 1.5 * u, true)
			ci.draw_arc(o, 3.6 * u, 0, TAU, 20, c, 1.5 * u, true)
			ci.draw_circle(o, 1.4 * u, c)
		"snow":    # slow / freeze
			for i in 3:
				var d := Vector2.from_angle(PI * i / 3.0) * 7.0 * u
				ci.draw_line(o - d, o + d, c, 1.6 * u, true)
			ci.draw_circle(o, 1.8 * u, c)
		"bullet":
			ci.draw_rect(Rect2(o + Vector2(-2.2, -2) * u, Vector2(4.4, 9) * u), c)
			ci.draw_colored_polygon(_pts(o, u, [[-2.2, -2], [2.2, -2], [1.4, -5.6], [0, -7.2], [-1.4, -5.6]]), c)
			ci.draw_rect(Rect2(o + Vector2(-2.8, 5.4) * u, Vector2(5.6, 1.6) * u), c.darkened(0.25))
		"pistol", "smg", "shotgun", "rifle", "autorifle":
			var len: float = {"pistol": 9.0, "smg": 11.0, "shotgun": 13.0, "rifle": 15.0, "autorifle": 15.0}[kind]
			var x0 := -len * 0.5
			ci.draw_rect(Rect2(o + Vector2(x0, -3.5) * u, Vector2(len, 3.2) * u), c)                    # barrel/body
			ci.draw_colored_polygon(_pts(o, u, [[x0 + 1, -0.6], [x0 + 4.2, -0.6], [x0 + 3, 6.5], [x0 - 0.4, 6.5]]), c)  # grip
			if kind != "pistol":
				ci.draw_colored_polygon(_pts(o, u, [[x0, -3.5], [x0 - 2.8, -2.4], [x0 - 2.8, 1.8], [x0, 0.4]]), c)      # stock
			if kind == "smg":
				ci.draw_rect(Rect2(o + Vector2(x0 + 5, -0.4) * u, Vector2(2.2, 5.5) * u), c)                 # magazine
			if kind == "shotgun":
				ci.draw_rect(Rect2(o + Vector2(x0 + 5, -0.2) * u, Vector2(len - 6, 1.6) * u), c.darkened(0.2))  # pump
			if kind == "rifle":
				ci.draw_rect(Rect2(o + Vector2(x0 + 6, -6.2) * u, Vector2(4.5, 1.8) * u), c)                 # scope
			if kind == "autorifle":
				ci.draw_colored_polygon(_pts(o, u, [[x0 + 6, -0.4], [x0 + 8.4, -0.4], [x0 + 9.6, 5.6], [x0 + 7.4, 6]]), c)  # curved magazine
				ci.draw_rect(Rect2(o + Vector2(x0 + 5, -5.4) * u, Vector2(6, 1.2) * u), c)                 # carry rail
		"reload":
			ci.draw_arc(o, 5.5 * u, -PI * 0.35, PI * 1.45, 24, c, 2.2 * u, true)
			var tip := o + Vector2.from_angle(-PI * 0.35) * 5.5 * u
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-1, -3.2) * u, tip + Vector2(3.6, 0.6) * u, tip + Vector2(-2.4, 2.4) * u]), c)
		"walis":
			ci.draw_line(o + Vector2(5, -7) * u, o + Vector2(-1, 1) * u, c, 1.8 * u, true)
			for i in 7:
				var a := -0.55 + i * 0.18
				ci.draw_line(o + Vector2(-1, 1) * u, o + (Vector2(-1, 1) + Vector2.from_angle(PI * 0.5 + 0.6 + a) * 7.5) * u, c, 1.2 * u, true)
		"dash":
			for i in 3:
				var y := (-4 + i * 4) * u
				ci.draw_line(o + Vector2(-7 * u, y), o + Vector2((-1 + i) * u, y), c, 1.6 * u, true)
			ci.draw_colored_polygon(_pts(o, u, [[0, -6], [7, 0], [0, 6], [2.5, 0]]), c)
		"heal":
			ci.draw_circle(o, 7.2 * u, c)
			var w := Color(0.15, 0.1, 0.15) if c.get_luminance() > 0.5 else Color.WHITE
			ci.draw_rect(Rect2(o + Vector2(-1.6, -4.6) * u, Vector2(3.2, 9.2) * u), w)
			ci.draw_rect(Rect2(o + Vector2(-4.6, -1.6) * u, Vector2(9.2, 3.2) * u), w)
		"coin":
			ci.draw_circle(o, 7 * u, c)
			ci.draw_arc(o, 5.2 * u, 0, TAU, 24, c.darkened(0.3), 1.2 * u, true)
			ci.draw_line(o + Vector2(-1.5, -3.5) * u, o + Vector2(-1.5, 3.8) * u, c.darkened(0.35), 1.4 * u)
			ci.draw_arc(o + Vector2(-0.5, -1.6) * u, 2.2 * u, -PI * 0.5, PI * 0.5, 10, c.darkened(0.35), 1.4 * u)
		"build":
			ci.draw_line(o + Vector2(-5, 6) * u, o + Vector2(2, -1) * u, c, 2.2 * u, true)
			ci.draw_colored_polygon(_pts(o, u, [[-1, -4], [3, -8], [7, -4], [6, -3], [3, -5], [1, -2]]), c)
		"skip":
			for dx in [-6.0, 0.5]:
				ci.draw_colored_polygon(_pts(o, u, [[dx, -5.5], [dx + 6, 0], [dx, 5.5]]), c)
		"map":
			ci.draw_colored_polygon(_pts(o, u, [[-7, -5], [-2.3, -7], [2.3, -5], [7, -7], [7, 5], [2.3, 7], [-2.3, 5], [-7, 7]]), c)
			ci.draw_line(o + Vector2(-2.3, -7) * u, o + Vector2(-2.3, 5) * u, c.darkened(0.35), 1.0 * u)
			ci.draw_line(o + Vector2(2.3, -5) * u, o + Vector2(2.3, 7) * u, c.darkened(0.35), 1.0 * u)
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(o + Vector2.from_angle(a) * 4 * u, o + Vector2.from_angle(a) * 7.4 * u, c, 2.6 * u)
			ci.draw_circle(o, 5.2 * u, c)
			ci.draw_circle(o, 2.2 * u, c.darkened(0.6))
		"lock":
			ci.draw_arc(o + Vector2(0, -2) * u, 3.6 * u, PI, TAU, 12, c, 1.8 * u, true)
			ci.draw_rect(Rect2(o + Vector2(-5, -1.8) * u, Vector2(10, 8) * u), c)
		"turret":
			ci.draw_rect(Rect2(o + Vector2(-6, 2) * u, Vector2(12, 5) * u), c.darkened(0.2))
			ci.draw_rect(Rect2(o + Vector2(-4, -3) * u, Vector2(8, 5) * u), c)
			ci.draw_rect(Rect2(o + Vector2(3, -2) * u, Vector2(5, 1.6) * u), c)
		"wizard":
			ci.draw_colored_polygon(_pts(o, u, [[-4, 7], [4, 7], [2.5, -1], [-2.5, -1]]), c.darkened(0.15))
			ci.draw_colored_polygon(_pts(o, u, [[-4.5, -1], [4.5, -1], [0, -5]]), c)
			ci.draw_circle(o + Vector2(0, -6.6) * u, 1.8 * u, c.lightened(0.4))
		"cannon":
			ci.draw_circle(o + Vector2(-1.5, 4) * u, 3.2 * u, c.darkened(0.2))
			ci.draw_colored_polygon(_pts(o, u, [[-6, 2], [6.5, -4.5], [7.5, -2], [-4.5, 4.5]]), c)
		"bomb":
			ci.draw_circle(o + Vector2(-0.5, 1.5) * u, 5.2 * u, c.darkened(0.25))
			ci.draw_rect(Rect2(o + Vector2(1.5, -5.5) * u, Vector2(2.4, 2.6) * u), c)
			ci.draw_line(o + Vector2(3, -5.5) * u, o + Vector2(5.5, -7.5) * u, c.lightened(0.3), 1.4 * u)
			ci.draw_circle(o + Vector2(5.8, -7.8) * u, 1.3 * u, Color("ffd166"))
		"kidlat":   # a lightning bolt
			ci.draw_colored_polygon(PackedVector2Array([o + Vector2(2, -9) * u, o + Vector2(-5, 1) * u, o + Vector2(0, 1) * u,
				o + Vector2(-3, 9) * u, o + Vector2(6, -2) * u, o + Vector2(1, -2) * u]), Color("bfe8ff"))
		"bakod":   # a little bamboo fence
			for x in [-6.0, -2.0, 2.0, 6.0]:
				ci.draw_line(o + Vector2(x, 7) * u, o + Vector2(x, -6) * u, c, 2.0 * u)
			for y in [-2.0, 3.0]:
				ci.draw_line(o + Vector2(-8, y) * u, o + Vector2(8, y) * u, c.darkened(0.25), 1.6 * u)
		"bolo":   # a long curved blade with a wooden grip
			ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-7, 5) * u, o + Vector2(4, -6) * u, o + Vector2(7, -6) * u, o + Vector2(-4, 7) * u]), Color("d9dde3"))
			ci.draw_line(o + Vector2(-7, 5) * u, o + Vector2(-9, 8) * u, Color("6b4a2f"), 3.0 * u)
		"tsinelas":   # a flip-flop seen from above
			ci.draw_circle(o + Vector2(0, -3) * u, 3.6 * u, Color("3a7bd5"))
			ci.draw_circle(o + Vector2(0, 3) * u, 3.2 * u, Color("3a7bd5"))
			ci.draw_rect(Rect2(o + Vector2(-3.2, -3) * u, Vector2(6.4, 6) * u), Color("3a7bd5"))
			ci.draw_line(o + Vector2(-3, 0) * u, o + Vector2(0, -4) * u, Color.WHITE, 1.4 * u)
			ci.draw_line(o + Vector2(3, 0) * u, o + Vector2(0, -4) * u, Color.WHITE, 1.4 * u)
		"lechon":   # a pig on a spit over flames
			ci.draw_line(o + Vector2(-8, -2) * u, o + Vector2(8, -2) * u, Color("8a8f96"), 1.2 * u)
			ci.draw_circle(o + Vector2(0, -2) * u, 4.0 * u, c.darkened(0.25))
			for x in [-4.0, 0.0, 4.0]:
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(x - 2, 7) * u, o + Vector2(x + 2, 7) * u, o + Vector2(x, 2) * u]), Color("ffb347"))
		"paputok":   # a string of firecrackers on a fuse
			ci.draw_line(o + Vector2(0, -8) * u, o + Vector2(0, -5) * u, Color("ffd166"), 1.2 * u)
			for k in 4:
				var y := -5.0 + k * 3.2
				var x := -1.5 if k % 2 == 0 else 1.5
				ci.draw_rect(Rect2(o + Vector2(x - 1.6, y) * u, Vector2(3.2, 2.6) * u), c)
		"kampana":   # a bell
			var pts := PackedVector2Array([o + Vector2(-2, -6) * u, o + Vector2(2, -6) * u, o + Vector2(4, 0) * u, o + Vector2(6, 4) * u,
				o + Vector2(-6, 4) * u, o + Vector2(-4, 0) * u])
			ci.draw_colored_polygon(pts, c)
			ci.draw_circle(o + Vector2(0, 5.5) * u, 1.6 * u, c.darkened(0.3))
			ci.draw_line(o + Vector2(0, -8) * u, o + Vector2(0, -6) * u, c, 1.5 * u)
		"parol":   # a five-point star lantern with tails
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI / 2.0 + k * PI / 5.0
				pts.append(o + Vector2(cos(a), sin(a)) * (7.0 if k % 2 == 0 else 3.0) * u)
			ci.draw_colored_polygon(pts, c)
			for x in [-2.0, 0.0, 2.0]:
				ci.draw_line(o + Vector2(x, 3) * u, o + Vector2(x, 8) * u, Color("ffd166"), 1.2 * u)
		"barracks":   # a tanod's head with a cap, and a baton
			ci.draw_circle(o + Vector2(-1, 1) * u, 4 * u, c)
			ci.draw_rect(Rect2(o + Vector2(-5.5, -5) * u, Vector2(9, 2.5) * u), Color("2f5d43"))
			ci.draw_line(o + Vector2(4, 6) * u, o + Vector2(7.5, -2) * u, Color("6b4a2f"), 1.8 * u)
		"airfield":   # a jet seen from above
			ci.draw_colored_polygon(_pts(o, u, [[0, -7], [1.5, -2], [7, 1], [1.5, 1.5], [1, 5], [3, 7], [-3, 7], [-1, 5], [-1.5, 1.5], [-7, 1], [-1.5, -2]]), c)
		"garage":   # a jeepney from the side
			ci.draw_rect(Rect2(o + Vector2(-7, -3) * u, Vector2(14, 6) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-6, -5) * u, Vector2(10, 2) * u), Color("3a7bd5"))
			for x in [-4.5, 4.5]:
				ci.draw_circle(o + Vector2(x, 3.5) * u, 2.0 * u, Color("1f1a1a"))
		"railgun":   # the Kulog Coil: a coiled column, a thunderbolt out of its orb
			ci.draw_rect(Rect2(o + Vector2(-6, -2) * u, Vector2(4, 9) * u), Color("3b3f46"))
			for y in [-1.0, 1.5, 4.0]:
				ci.draw_rect(Rect2(o + Vector2(-7, y) * u, Vector2(6, 1.2) * u), Color("b8732e"))
			ci.draw_circle(o + Vector2(-4, -4) * u, 2.0 * u, Color("ffb02e"))
			ci.draw_polyline(PackedVector2Array([o + Vector2(-3, -5) * u, o + Vector2(1, -3) * u, o + Vector2(0, -6) * u,
					o + Vector2(4, -4) * u, o + Vector2(3, -7) * u, o + Vector2(8, -6) * u]), Color("fff06a"), 1.6 * u)
		"salt":
			ci.draw_arc(o + Vector2(0, 1) * u, 6 * u, 0, PI, 16, c, 2.4 * u, true)
			ci.draw_line(o + Vector2(-6, 1) * u, o + Vector2(6, 1) * u, c, 2.0 * u)
			for p in [Vector2(-3, -3), Vector2(1, -5), Vector2(4, -2.5)]:
				ci.draw_circle(o + p * u, 1.2 * u, c.lightened(0.3))
		"play":
			ci.draw_colored_polygon(_pts(o, u, [[-4.5, -7], [6.5, 0], [-4.5, 7]]), c)
		"book":
			ci.draw_colored_polygon(_pts(o, u, [[-7.5, -5], [-1, -6], [-0.6, 6.5], [-7.5, 5.5]]), c)
			ci.draw_colored_polygon(_pts(o, u, [[7.5, -5], [1, -6], [0.6, 6.5], [7.5, 5.5]]), c)
			for y in [-2.6, 0.0, 2.6]:
				ci.draw_line(o + Vector2(-6, y) * u, o + Vector2(-2.4, y - 0.4) * u, c.darkened(0.4), 0.9 * u)
				ci.draw_line(o + Vector2(6, y) * u, o + Vector2(2.4, y - 0.4) * u, c.darkened(0.4), 0.9 * u)
		"flag":
			ci.draw_line(o + Vector2(-5, -7.5) * u, o + Vector2(-5, 7.5) * u, c, 1.8 * u)
			ci.draw_colored_polygon(_pts(o, u, [[-4.2, -7], [7, -4.6], [-4.2, -1]]), c)
		"keys":
			for p in [Vector2(-7, -5.5), Vector2(-1.5, -5.5), Vector2(4, -5.5), Vector2(-7, 0), Vector2(-1.5, 0), Vector2(4, 0)]:
				ci.draw_rect(Rect2(o + p * u, Vector2(4.2, 4.2) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-7, 5.4) * u, Vector2(15.2, 2.6) * u), c)
		"door":
			ci.draw_rect(Rect2(o + Vector2(-6, -7.5) * u, Vector2(9, 15) * u), c)
			ci.draw_circle(o + Vector2(0.8, 0.5) * u, 1.1 * u, c.darkened(0.6))
			ci.draw_colored_polygon(_pts(o, u, [[4, -1.2], [7.6, 0.5], [4, 2.2]]), c)
		"power":
			ci.draw_arc(o + Vector2(0, 1) * u, 6 * u, -PI * 0.3, PI * 1.3, 24, c, 2.2 * u, true)
			ci.draw_line(o + Vector2(0, -7.5) * u, o + Vector2(0, 0.5) * u, c, 2.4 * u)
		"back":
			ci.draw_colored_polygon(_pts(o, u, [[-7.5, 0], [-1, -6.5], [-1, -2.4], [7, -2.4], [7, 2.4], [-1, 2.4], [-1, 6.5]]), c)
		"speaker":
			ci.draw_colored_polygon(_pts(o, u, [[-7, -2.6], [-3.5, -2.6], [1, -6.5], [1, 6.5], [-3.5, 2.6], [-7, 2.6]]), c)
			ci.draw_arc(o + Vector2(1, 0) * u, 3.4 * u, -PI * 0.33, PI * 0.33, 10, c, 1.4 * u, true)
			ci.draw_arc(o + Vector2(1, 0) * u, 6.2 * u, -PI * 0.33, PI * 0.33, 12, c, 1.4 * u, true)
		"note":
			ci.draw_line(o + Vector2(-1.6, 4.5) * u, o + Vector2(-1.6, -6.5) * u, c, 1.6 * u)
			ci.draw_line(o + Vector2(5.6, 2.5) * u, o + Vector2(5.6, -7.5) * u, c, 1.6 * u)
			ci.draw_colored_polygon(_pts(o, u, [[-2.4, -6.5], [6.4, -8.4], [6.4, -5.2], [-2.4, -3.3]]), c)
			ci.draw_circle(o + Vector2(-4, 4.8) * u, 2.6 * u, c)
			ci.draw_circle(o + Vector2(3.2, 2.8) * u, 2.6 * u, c)
		"mouse":
			ci.draw_circle(o + Vector2(0, -2) * u, 5 * u, c)
			ci.draw_rect(Rect2(o + Vector2(-5, -2) * u, Vector2(10, 5) * u), c)
			ci.draw_circle(o + Vector2(0, 3) * u, 5 * u, c)
			ci.draw_line(o + Vector2(0, -7) * u, o + Vector2(0, -2) * u, c.darkened(0.6), 1.0 * u)
			ci.draw_line(o + Vector2(-5, -1.6) * u, o + Vector2(5, -1.6) * u, c.darkened(0.6), 1.0 * u)
		"screen":
			ci.draw_rect(Rect2(o + Vector2(-7.5, -6) * u, Vector2(15, 10) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-6, -4.5) * u, Vector2(12, 7) * u), c.darkened(0.55))
			ci.draw_rect(Rect2(o + Vector2(-1, 4) * u, Vector2(2, 2.5) * u), c)
			ci.draw_rect(Rect2(o + Vector2(-4, 6.2) * u, Vector2(8, 1.4) * u), c)
		_:
			ci.draw_circle(o, 6 * u, c)


static func _pts(o: Vector2, u: float, arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arr:
		out.append(o + Vector2(p[0], p[1]) * u)
	return out


## The icon kinds `draw` knows (for tests and pickers).
const KINDS := ["heart", "bullet", "pistol", "smg", "shotgun", "rifle", "autorifle", "reload", "walis", "dash", "heal", "coin",
	"build", "skip", "map", "gear", "lock", "turret", "wizard", "cannon", "salt", "bomb", "play", "book", "flag", "keys",
	"door", "power", "back", "speaker", "note", "mouse", "screen"]


## Icon name for a tower line / gun id.
static func for_id(id: String) -> String:
	return id if id in ["turret", "wizard", "cannon", "salt", "bomb", "pistol", "smg", "shotgun", "rifle", "autorifle"] else "coin"
