class_name FinalBossBar
extends Control
## The final boss's health across the top of the screen (user: "make the boss bar different and nightmarish
## theme not just plain health bar"). All drawn in code: an obsidian frame with bone edges and black thorns,
## a bone skull at the left whose eyes burn, a blood fill with veins crawling through it and drips hanging
## off it, an ember at its edge, and a pale "ghost" of the last hits that bleeds away after a beat. Shakes
## when he is hit; beats faster below a quarter. Reads the boss's Health every frame (replicated on peers).

const W := 620.0
const H := 26.0
const SKULL_R := 30.0
const FULL := Vector2(W + SKULL_R * 2.0 + 40.0, H + 70.0)
const PHONE_SCALE := 0.8    # at full size it takes a third of a phone's height
const NAME_RISE := 6.0      # the name sits this far above the bar's own origin
const GHOST_WAIT := 0.6    # seconds the ghost holds before it drains
const GHOST_RATE := 0.35   # share of the bar it drains per second
const OBSIDIAN := Color("120a0e")
const BONE := Color("bdb2a0")
const TROUGH := Color("1c0508")
const BLOOD := Color("8c0d14")
const BLOOD_HI := Color("d3262c")
const VEIN := Color("4a0408")
const EMBER := Color("ff5a26")

var boss: Node        # the Zombie (its `health` has hp and max_hp)
var _f := 1.0         # health share shown
var _ghost := 1.0
var _ghost_wait := 0.0
var _shake := 0.0
var _t := 0.0
var _thorns: Array = []   # [x, up(bool), height] along the frame, fixed per bar
var _name: Label
var _title: Label


func setup(target: Node, boss_type: String) -> FinalBossBar:
	boss = target
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(&"final_boss_bar")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6661
	var x := 8.0
	while x < W - 8.0:
		_thorns.append([x, rng.randf() < 0.55, rng.randf_range(5.0, 14.0)])
		x += rng.randf_range(14.0, 30.0)
	var parts := str(FinalBossRules.NAMES.get(boss_type, boss_type)).split(", ")
	_name = _label(parts[0].to_upper(), 30, Color("d42020"))
	_title = _label(parts[1].to_upper() if parts.size() > 1 else "", 14, Color("c9b7a8"))
	return self


func _label(text: String, px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color("0a0204"))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## Where the bar is drawn: centred in the safe area, its name just under the HUD's top rows.
static func place(safe: Rect2, touch: bool) -> Rect2:
	var k := PHONE_SCALE if touch else 1.0
	var top := HudRows.boss_top(safe.position.y, touch) + NAME_RISE * k
	return Rect2(Vector2(safe.get_center().x - FULL.x * k * 0.5, top), FULL * k)


func _process(delta: float) -> void:
	_t += delta
	var t := get_node_or_null("/root/Touch")
	var on_phone := t != null and bool(t.active)
	var rect := place(t.safe_rect() if on_phone else get_viewport_rect(), on_phone)
	size = FULL
	scale = rect.size / FULL
	position = rect.position
	if is_instance_valid(boss) and boss.get("health"):
		var h = boss.health
		var f := clampf(float(h.hp) / maxf(1.0, float(h.max_hp)), 0.0, 1.0)
		if f < _f - 0.0001:
			_shake = minf(1.0, _shake + (_f - f) * 40.0 + 0.25)
			_ghost_wait = GHOST_WAIT
			_ghost = maxf(_ghost, _f)
		_f = f
	_ghost_wait -= delta
	if _ghost_wait <= 0.0:
		_ghost = move_toward(_ghost, _f, GHOST_RATE * delta)
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	var ox := SKULL_R * 2.0 + 20.0
	_name.position = Vector2(ox, -NAME_RISE)
	_name.size = Vector2(W, 34)
	_title.position = Vector2(ox, H + 46.0)
	_title.size = Vector2(W, 18)
	queue_redraw()


func _draw() -> void:
	var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 4.0
	var o := Vector2(SKULL_R * 2.0 + 20.0, 36.0) + jolt
	var low := _f < 0.25
	var beat := 0.5 + 0.5 * sin(_t * (9.0 if low else 3.5))
	# The frame: obsidian slab, bone edges, black thorns above and below.
	for th in _thorns:
		var x: float = o.x + float(th[0])
		var hgt: float = float(th[2])
		var pts: PackedVector2Array
		if th[1]:
			pts = [Vector2(x - 4, o.y - 3), Vector2(x + 4, o.y - 3), Vector2(x + 1.5, o.y - 3 - hgt)]
		else:
			pts = [Vector2(x - 4, o.y + H + 3), Vector2(x + 4, o.y + H + 3), Vector2(x - 1.5, o.y + H + 3 + hgt)]
		draw_colored_polygon(pts, OBSIDIAN)
		draw_polyline(pts + PackedVector2Array([pts[0]]), BONE.darkened(0.55), 1.0)
	draw_rect(Rect2(o - Vector2(6, 6), Vector2(W + 12, H + 12)), OBSIDIAN)
	draw_rect(Rect2(o - Vector2(6, 6), Vector2(W + 12, H + 12)), BONE.darkened(0.35), false, 2.0)
	draw_rect(Rect2(o - Vector2(2, 2), Vector2(W + 4, H + 4)), BONE.darkened(0.7), false, 1.0)
	draw_rect(Rect2(o, Vector2(W, H)), TROUGH)
	# The ghost of the last hits, then the blood.
	if _ghost > _f:
		draw_rect(Rect2(o + Vector2(W * _f, 0), Vector2(W * (_ghost - _f), H)), Color("e8c8b8").lerp(BLOOD_HI, clampf(-_ghost_wait, 0.0, 1.0)))
	var fw := W * _f
	if fw > 0.5:
		draw_rect(Rect2(o, Vector2(fw, H)), BLOOD.lerp(BLOOD_HI, beat * (0.35 if low else 0.15)))
		draw_rect(Rect2(o, Vector2(fw, H * 0.28)), BLOOD_HI.lerp(Color("ff8a7a"), 0.2 * beat))
		# Veins crawling through the blood (slow sine curves drifting left).
		for v in 3:
			var pts := PackedVector2Array()
			var x := 0.0
			while x <= fw:
				var y := H * (0.35 + 0.2 * v) + sin(x * 0.045 + _t * (0.8 + v * 0.3) + v * 2.0) * 4.0
				pts.append(o + Vector2(x, y))
				x += 10.0
			if pts.size() > 1:
				draw_polyline(pts, VEIN, 1.5)
		# Drips hanging under the fill, slowly lengthening and snapping back.
		for d in 7:
			var dx := fmod(d * 97.0 + 31.0, W)
			if dx > fw - 4.0:
				continue
			var grow := fmod(_t * (0.25 + d * 0.04) + d * 0.37, 1.0)
			var drop := 3.0 + grow * 11.0
			draw_rect(Rect2(o + Vector2(dx, H), Vector2(2.5, drop)), BLOOD)
			draw_circle(o + Vector2(dx + 1.25, H + drop), 2.2, BLOOD)
		# The ember at its edge.
		draw_rect(Rect2(o + Vector2(fw - 3.0, 0), Vector2(3.0, H)), EMBER.lerp(Color("ffd08a"), randf() * 0.5))
	# Bone notches at each quarter.
	for q in [0.25, 0.5, 0.75]:
		var nx: float = o.x + W * q
		draw_line(Vector2(nx, o.y - 6), Vector2(nx, o.y + 5), BONE, 2.0)
		draw_line(Vector2(nx, o.y + H - 5), Vector2(nx, o.y + H + 6), BONE, 2.0)
	_draw_skull(Vector2(SKULL_R + 4.0, o.y + H * 0.5) + jolt * 0.5, beat)


## A bone skull with burning eyes, horns curling back behind it.
func _draw_skull(c: Vector2, beat: float) -> void:
	for sx in [-1.0, 1.0]:
		# Two triangles: as one thin concave quad the triangulator gave up on it ("triangulation failed").
		var root := c + Vector2(sx * 14, -18)
		var knee := c + Vector2(sx * 20, -22)
		var bend := c + Vector2(sx * 22, -34)
		var tip := c + Vector2(sx * 30, -40)
		draw_colored_polygon(PackedVector2Array([root, bend, knee]), BONE.darkened(0.25))
		draw_colored_polygon(PackedVector2Array([bend, tip, knee]), BONE.darkened(0.25))
	draw_circle(c + Vector2(0, -2), SKULL_R * 0.78, BONE)
	draw_rect(Rect2(c + Vector2(-12, 12), Vector2(24, 12)), BONE)
	for tx in 4:
		draw_line(c + Vector2(-9 + tx * 6, 14), c + Vector2(-9 + tx * 6, 24), OBSIDIAN, 1.5)
	var eye := Color("ff2a1a").lerp(Color("ffb070"), beat * 0.6)
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * 8.5, -2), 6.5, OBSIDIAN)
		draw_circle(c + Vector2(sx * 8.5, -2), 2.5 + beat * 1.2, eye)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 8), c + Vector2(3, 8), c + Vector2(0, 3)]), OBSIDIAN)
