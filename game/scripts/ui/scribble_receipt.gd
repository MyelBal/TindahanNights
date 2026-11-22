class_name ScribbleReceipt
extends Control
## A fake e-wallet "screenshot" that is obviously hand-made: a receipt drawn in ballpoint on lined paper,
## wobbly boxes, a crayon-hatched header, letters that wander, a doodled logo, a misspelled success line
## and a smudge. It still shows the receipt's data (amount, recipient, number, ref, date) so the details
## can be checked, but at a glance it reads as a scribble.

const PAPER := Color("fbf6e4")
const LINES := Color("b9cde6")
const INK := Color("23336e")
const PENCIL := Color("5b5b5b")

var receipt: Dictionary = {}
var _seed := 1


func _init(r: Dictionary = {}) -> void:
	receipt = r
	_seed = hash(str(r.get("ref", "")) + str(r.get("sender", "")))
	custom_minimum_size = Vector2(302, 572)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	# Notebook lines and a red margin.
	var y := 46.0
	while y < h:
		draw_line(Vector2(0, y), Vector2(w, y), LINES, 1.0)
		y += 26.0
	draw_line(Vector2(30, 0), Vector2(30, h), Color("e8a0a0"), 1.2)
	var brand: Color = Color("1a6fe0") if receipt.get("wallet", "") == "GPera" else Color("0fa968")
	# Header: a wobbly box filled with crayon hatching, the wallet name hand-lettered over it.
	var hr := Rect2(18, 16, w - 36, 74)
	for i in range(0, int(hr.size.x + hr.size.y), 7):
		var a := hr.position + Vector2(i, 0)
		var b := hr.position + Vector2(i - hr.size.y, hr.size.y)
		a.x = minf(a.x, hr.end.x)
		b.x = maxf(b.x, hr.position.x)
		_wobble(a, b, Color(brand, 0.55), 3.0, rng)
	_box(hr, INK, rng)
	_doodle_logo(hr.position + Vector2(34, 37), rng)
	_hand(str(receipt.get("wallet", "e-wallet")), hr.position + Vector2(64, 48), 24, INK, rng, 0.14)
	_hand("sent via " + str(receipt.get("wallet", "")).to_lower(), Vector2(56, 120), 16, PENCIL, rng)
	# The amount, big and uneven, underlined twice.
	var amt := "P %d.00" % int(receipt.get("amount", 0))
	_hand(amt, Vector2(w * 0.5 - amt.length() * 11.0, 180), 42, INK, rng, 0.12)
	_wobble(Vector2(60, 192), Vector2(w - 50, 188), INK, 2.0, rng)
	_wobble(Vector2(70, 199), Vector2(w - 62, 197), INK, 1.5, rng)
	var rows := [["to", str(receipt.get("recipient_name", ""))], ["no.", str(receipt.get("recipient_number", ""))],
		["from", str(receipt.get("sender", ""))], ["ref", str(receipt.get("ref", ""))],
		["date", str(receipt.get("date", "")) + " " + str(receipt.get("time", ""))]]
	var ry := 250.0
	for row in rows:
		_hand(row[0] + ":", Vector2(38, ry), 17, PENCIL, rng)
		_hand(row[1], Vector2(92, ry), 17, INK, rng)
		ry += 46.0
	# A shaky checkmark and a misspelled success line.
	_wobble(Vector2(60, ry + 6), Vector2(72, ry + 20), Color("1f8a3b"), 3.0, rng)
	_wobble(Vector2(72, ry + 20), Vector2(98, ry - 12), Color("1f8a3b"), 3.0, rng)
	_hand("transacton sucessful!!", Vector2(108, ry + 12), 18, Color("1f8a3b"), rng)
	# A thumb smudge and a coffee ring.
	draw_circle(Vector2(w - 70, h - 90), 26.0, Color(0.35, 0.3, 0.25, 0.10))
	draw_circle(Vector2(w - 62, h - 84), 16.0, Color(0.35, 0.3, 0.25, 0.08))
	draw_arc(Vector2(70, h - 60), 34.0, 0.3, TAU - 0.6, 40, Color(0.55, 0.38, 0.2, 0.35), 3.0)
	_box(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(INK, 0.6), rng)


## Hand lettering: each character drifts, tilts and changes size a little.
func _hand(text: String, at: Vector2, px: int, col: Color, rng: RandomNumberGenerator, tilt := 0.08) -> void:
	var f := get_theme_default_font()
	var x := at.x
	for ch in text:
		var s := int(px * rng.randf_range(0.8, 1.2))
		var p := Vector2(x, at.y + rng.randf_range(-4.0, 4.0))
		draw_set_transform(p, rng.randf_range(-tilt, tilt) * 1.8, Vector2(rng.randf_range(0.9, 1.15), 1.0))
		draw_char(f, Vector2.ZERO, ch, s, col)
		x += f.get_char_size(ch.unicode_at(0), s).x * rng.randf_range(0.95, 1.12)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _wobble(a: Vector2, b: Vector2, col: Color, width: float, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	var n := maxi(3, int(a.distance_to(b) / 14.0))
	var nrm := (b - a).normalized().orthogonal()
	for i in n + 1:
		pts.append(a.lerp(b, float(i) / n) + nrm * rng.randf_range(-1.6, 1.6))
	draw_polyline(pts, col, width, true)


func _box(r: Rect2, col: Color, rng: RandomNumberGenerator) -> void:
	var o := Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
	_wobble(r.position, Vector2(r.end.x, r.position.y) + o, col, 2.0, rng)
	_wobble(Vector2(r.end.x, r.position.y), r.end, col, 2.0, rng)
	_wobble(r.end, Vector2(r.position.x, r.end.y) - o, col, 2.0, rng)
	_wobble(Vector2(r.position.x, r.end.y), r.position + o, col, 2.0, rng)


## A lopsided circle with a squiggle: someone's attempt at the wallet logo.
func _doodle_logo(c: Vector2, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	for i in 26:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a), sin(a)) * (20.0 + rng.randf_range(-2.5, 2.5)))
	draw_polyline(pts, INK, 2.5, true)
	_wobble(c + Vector2(-8, -6), c + Vector2(6, 8), INK, 2.5, rng)
	_wobble(c + Vector2(6, -8), c + Vector2(-6, 7), INK, 2.5, rng)
