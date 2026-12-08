class_name CuteFx
extends Control
## A burst of drawn hearts, stars or coins over the UI: one Control, one _draw, gone by itself in a second.
## Also the Sungkit Machine's one door to Sfx, so sounds another crew adds light up without a change here.

const MAX_N := 48
const LIFE := 1.0
const MONEY_LIFE := 0.9
const HEART := "heart"
const STAR := "star"
const COIN := "coin"

static var _heart_poly := PackedVector2Array()
static var _star_poly := PackedVector2Array()

var _kind := HEART
var _color := Color("ff7aa8")
var _parts: Array[Dictionary] = []   # {p, v, rot, spin, size, life}
var _text := ""
var _origin := Vector2.ZERO
var _t := 0.0


## `n` is held to MAX_N. Does nothing when `parent` is not in the tree (a closed panel, a test).
static func burst(parent: Node, at: Vector2, kind := HEART, n := 18, color := Color("ff7aa8")) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var fx := CuteFx.new()
	fx._kind = kind
	fx._color = color
	fx._origin = at
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in clampi(n, 0, MAX_N):
		var a := rng.randf_range(0.0, TAU)
		var speed := rng.randf_range(110.0, 360.0)
		var v := Vector2(cos(a), sin(a)) * speed
		if kind == HEART:
			v.y = -absf(v.y) * 0.8 - 60.0   # hearts drift upward, they do not fall
		fx._parts.append({"p": at, "v": v, "rot": rng.randf_range(-0.5, 0.5), "spin": rng.randf_range(-5.0, 5.0),
			"size": rng.randf_range(0.7, 1.25) * (11.0 if kind != COIN else 9.0), "life": rng.randf_range(0.7, LIFE)})
	_attach(parent, fx)


## "+₱12" floats up 60 px and fades in MONEY_LIFE.
static func money(parent: Node, at: Vector2, amount: int) -> void:
	if parent == null or not parent.is_inside_tree() or amount <= 0:
		return
	var fx := CuteFx.new()
	fx._kind = "money"
	fx._origin = at
	fx._text = "+₱%d" % amount
	_attach(parent, fx)


## Plays `wanted` when Sfx has that stream, else `fallback`. The sound crew's new sounds arrive by merge; until
## then every call here still makes a noise.
static func sound(from: Node, wanted: String, fallback := "", db := 0.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx == null:
		return
	var have: Variant = sfx.get("_streams")
	var pick := wanted if (have is Dictionary and (have as Dictionary).has(wanted)) else fallback
	if pick != "":
		sfx.play(pick, null, db)


## A drawn heart of half-width `size` centred on `at`, for any control's _draw (the game font has no outline heart).
static func heart(ci: CanvasItem, at: Vector2, size: float, color: Color, filled := true) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(size, size))
	if filled:
		ci.draw_colored_polygon(_heart(), color)
	else:
		var pts := _heart().duplicate()
		pts.append(pts[0])
		ci.draw_polyline(pts, color, 2.0 / maxf(size, 1.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _attach(parent: Node, fx: CuteFx) -> void:
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 50
	parent.add_child(fx)
	if parent is Control:
		fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE + 0.1:
		queue_free()
		return
	for q in _parts:
		var v: Vector2 = q.v
		if _kind != HEART:
			v.y += 620.0 * delta   # coins and stars fall back
		v *= 1.0 - minf(1.0, 1.6 * delta)
		q.v = v
		q.p = (q.p as Vector2) + v * delta
		q.rot = float(q.rot) + float(q.spin) * delta
	queue_redraw()


func _draw() -> void:
	if _kind == "money":
		_draw_money()
		return
	for q in _parts:
		var life := float(q.life)
		if _t >= life:
			continue
		var a := clampf((life - _t) / 0.3, 0.0, 1.0)
		var grow := minf(1.0, _t / 0.08)   # pops in
		var sz := float(q.size) * grow
		match _kind:
			COIN:
				var flip := absf(cos(float(q.rot) * 1.7 + _t * 8.0))
				draw_set_transform(q.p, 0.0, Vector2(maxf(0.15, flip), 1.0))
				draw_circle(Vector2.ZERO, sz, Color(_color, a))
				draw_arc(Vector2.ZERO, sz * 0.72, 0.0, TAU, 14, Color(0.55, 0.36, 0.05, a * 0.8), 2.0)
			STAR:
				draw_set_transform(q.p, q.rot, Vector2(sz, sz))
				draw_colored_polygon(_star(), Color(_color, a))
			_:
				draw_set_transform(q.p, q.rot * 0.3, Vector2(sz, sz))
				draw_colored_polygon(_heart(), Color(_color, a))
				draw_circle(Vector2(-0.38, -0.3), 0.17, Color(1, 1, 1, a * 0.75))   # a shine
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_money() -> void:
	var k := clampf(_t / MONEY_LIFE, 0.0, 1.0)
	var a := 1.0 - maxf(0.0, (k - 0.55) / 0.45)
	var font := get_theme_default_font()
	var fs := 34
	var w := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := _origin + Vector2(-w * 0.5, -60.0 * (1.0 - pow(1.0 - k, 2.0)))
	draw_string_outline(font, pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0.17, 0.11, 0.18, a))
	draw_string(font, pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.82, 0.4, a))


static func _heart() -> PackedVector2Array:
	if _heart_poly.is_empty():
		for i in 24:
			var t := TAU * i / 24.0
			_heart_poly.append(Vector2(16.0 * pow(sin(t), 3.0),
				-(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) / 16.0)
	return _heart_poly


static func _star() -> PackedVector2Array:
	if _star_poly.is_empty():
		for i in 10:
			var r := 1.0 if i % 2 == 0 else 0.45
			var a := -PI * 0.5 + TAU * i / 10.0
			_star_poly.append(Vector2(cos(a), sin(a)) * r)
	return _star_poly
