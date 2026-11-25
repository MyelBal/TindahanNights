class_name SkillIcons
extends RefCounted
## Line-art icons for what a worker does (the staff screen): strokes only, one weight, round joints,
## designed on a 16 x 16 grid around the center like Icons. draw(ci, kind, rect, color).
## Kinds: lift (a man lifting a box over his head), shelf (a stocked shelf with a gap being filled),
## serve (a basket with goods), cash (a banknote), eye, clipboard (a checklist), speed (running chevrons),
## window (a serving window with someone behind it).

const KINDS := ["lift", "shelf", "serve", "cash", "eye", "clipboard", "speed", "window"]


static func draw(ci: CanvasItem, kind: String, r: Rect2, c: Color) -> void:
	var u := minf(r.size.x, r.size.y) / 16.0
	var o := r.get_center()
	var w := maxf(1.2, 1.15 * u)
	match kind:
		"lift":
			_box(ci, o, u, -4.6, -7.9, 4.6, -4.5, c, w)          # the box over his head
			_line(ci, o, u, [[0, -7.9], [0, -4.5]], c, w * 0.7)   # its tape
			_line(ci, o, u, [[-3.4, -4.5], [-2.2, -1.6], [0, -0.6], [2.2, -1.6], [3.4, -4.5]], c, w)   # arms up
			ci.draw_arc(o + Vector2(0, -2.6) * u, 1.35 * u, 0, TAU, 20, c, w, true)   # head
			_line(ci, o, u, [[0, -1.2], [0, 3.0]], c, w)            # body
			_line(ci, o, u, [[-2.6, 7.6], [-2.1, 5.0], [0, 3.0], [2.1, 5.0], [2.6, 7.6]], c, w)   # knees bent
		"shelf":
			_box(ci, o, u, -6.5, -7.0, 6.5, 7.0, c, w)
			_line(ci, o, u, [[-6.5, -1.9], [6.5, -1.9]], c, w)
			_line(ci, o, u, [[-6.5, 2.9], [6.5, 2.9]], c, w)
			_box(ci, o, u, -5.0, -5.6, -2.0, -1.9, c, w * 0.8)
			_box(ci, o, u, -1.2, -4.6, 2.0, -1.9, c, w * 0.8)
			_box(ci, o, u, 2.8, -5.2, 5.2, -1.9, c, w * 0.8)
			_box(ci, o, u, -5.0, -0.2, -1.6, 2.9, c, w * 0.8)
			# the gap being filled: a box coming in with an arrow
			_box(ci, o, u, 1.0, -0.6, 4.4, 2.9, c, w * 0.8)
			_line(ci, o, u, [[-0.2, 5.0], [3.8, 5.0]], c, w * 0.8)
			_line(ci, o, u, [[2.6, 4.0], [3.8, 5.0], [2.6, 6.0]], c, w * 0.8)
		"serve":
			_line(ci, o, u, [[-6.6, -0.8], [6.6, -0.8], [5.0, 6.6], [-5.0, 6.6], [-6.6, -0.8]], c, w)   # basket
			_line(ci, o, u, [[-5.8, 2.2], [5.8, 2.2]], c, w * 0.6)                                         # weave
			ci.draw_arc(o + Vector2(0, -0.8) * u, 5.0 * u, PI, TAU, 24, c, w, true)                         # handle
			ci.draw_arc(o + Vector2(-2.6, -2.4) * u, 1.5 * u, 0, TAU, 16, c, w * 0.8, true)                # an orange
			_box(ci, o, u, 0.6, -4.4, 3.4, -0.8, c, w * 0.8)                                               # a can
		"cash":
			_box(ci, o, u, -7.2, -4.4, 7.2, 4.4, c, w)
			ci.draw_arc(o, 2.4 * u, 0, TAU, 20, c, w, true)
			for p in [[-5.2, -2.6], [5.2, 2.6]]:
				ci.draw_circle(o + Vector2(p[0], p[1]) * u, 0.75 * u, c)
			_line(ci, o, u, [[-0.4, -1.2], [-0.4, 1.4]], c, w * 0.7)   # a peso sign, simplified
			_line(ci, o, u, [[-1.2, -0.5], [1.0, -0.5]], c, w * 0.6)
		"eye":
			ci.draw_arc(o + Vector2(0, 6.2) * u, 9.2 * u, -PI * 0.77, -PI * 0.23, 24, c, w, true)
			ci.draw_arc(o + Vector2(0, -6.2) * u, 9.2 * u, PI * 0.23, PI * 0.77, 24, c, w, true)
			ci.draw_arc(o, 2.6 * u, 0, TAU, 20, c, w, true)
			ci.draw_circle(o, 1.0 * u, c)
		"clipboard":
			_box(ci, o, u, -5.4, -6.0, 5.4, 7.6, c, w)
			_box(ci, o, u, -2.2, -7.6, 2.2, -4.8, c, w)
			for y in [-2.0, 1.4, 4.8]:
				_line(ci, o, u, [[-4.0, y], [-3.0, y + 1.0], [-1.6, y - 1.0]], c, w * 0.8)   # ticks
				_line(ci, o, u, [[0.0, y], [3.8, y]], c, w * 0.8)
		"speed":
			_line(ci, o, u, [[-4.6, -5.6], [0.6, 0], [-4.6, 5.6]], c, w * 1.2)
			_line(ci, o, u, [[1.0, -5.6], [6.2, 0], [1.0, 5.6]], c, w * 1.2)
			_line(ci, o, u, [[-7.6, -2.4], [-5.6, -2.4]], c, w * 0.7)
			_line(ci, o, u, [[-7.6, 2.4], [-5.6, 2.4]], c, w * 0.7)
		"window":
			_box(ci, o, u, -7.0, -5.0, 7.0, 7.0, c, w)
			_line(ci, o, u, [[-7.6, -5.0], [-5.6, -7.4], [5.6, -7.4], [7.6, -5.0]], c, w)   # awning
			for x in [-4.0, 0.0, 4.0]:
				ci.draw_arc(o + Vector2(x + 2.0, -5.0) * u, 2.0 * u, 0, PI, 10, c, w * 0.7, true)   # scallops
			ci.draw_arc(o + Vector2(0, -0.6) * u, 1.8 * u, 0, TAU, 18, c, w, true)   # someone behind it
			ci.draw_arc(o + Vector2(0, 4.6) * u, 3.4 * u, PI, TAU, 18, c, w, true)
			_line(ci, o, u, [[-7.0, 4.6], [7.0, 4.6]], c, w)   # the counter
		_:
			ci.draw_arc(o, 6.0 * u, 0, TAU, 24, c, w, true)


static func _line(ci: CanvasItem, o: Vector2, u: float, pts: Array, c: Color, w: float) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(o + Vector2(q[0], q[1]) * u)
	ci.draw_polyline(p, c, w, true)
	for q in [p[0], p[p.size() - 1]]:   # round caps
		ci.draw_circle(q, w * 0.5, c)


static func _box(ci: CanvasItem, o: Vector2, u: float, x0: float, y0: float, x1: float, y1: float, c: Color, w: float) -> void:
	_line(ci, o, u, [[x0, y0], [x1, y0], [x1, y1], [x0, y1], [x0, y0]], c, w)


## A Control showing one line-art icon.
class Icon extends Control:
	var kind := "lift"
	var color := Color.WHITE

	func _draw() -> void:
		SkillIcons.draw(self, kind, Rect2(Vector2.ZERO, size), color)
