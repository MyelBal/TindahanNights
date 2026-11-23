class_name TitleBackdrop
extends Control
## The start screen's own painted scene, drawn in code (light: no 3D behind it): a dusk sky with stars and a
## big moon, layered voxel hills that drift slowly, the sari-sari store glowing with string lights, the two
## of them by the door with the two dogs, fireflies, and in the dark tree line pairs of red eyes that blink
## now and then (the thrill under the cozy). A loading bar shows while the world finishes building behind.

const SKY_TOP := Color("1b1530")
const SKY_LOW := Color("c2577a")
const HILL := [Color("2a2342"), Color("231c38"), Color("1a142b")]
const WARM := Color("ffd166")
const CREAM := Color("fff4d6")

var progress := 1.0   # 0..1 while loading; 1 hides the bar
var status := ""
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Sky.
	for i in 32:
		var a := float(i) / 32.0
		draw_rect(Rect2(0, a * h * 0.75, w, h * 0.75 / 32.0 + 1.0), SKY_TOP.lerp(SKY_LOW, pow(a, 1.6)))
	draw_rect(Rect2(0, h * 0.75, w, h * 0.25), HILL[2])
	# Stars (deterministic positions, twinkling).
	for k in 70:
		var x := fmod(float(k) * 137.3, w)
		var y := fmod(float(k) * 71.7, h * 0.5)
		var tw := 0.5 + 0.5 * sin(_t * (1.2 + float(k % 5) * 0.4) + k)
		draw_circle(Vector2(x, y), 1.0 + float(k % 3) * 0.5, Color(CREAM, 0.25 + 0.55 * tw))
	# Moon with a soft halo.
	var moon := Vector2(w * 0.78, h * 0.2)
	for r in [90.0, 70.0, 55.0]:
		draw_circle(moon, r, Color(CREAM, 0.05))
	draw_circle(moon, 42.0, Color("fdf3d2"))
	draw_circle(moon + Vector2(12, -8), 9.0, Color("ece0b8"))
	draw_circle(moon + Vector2(-14, 10), 6.0, Color("ece0b8"))
	# Three layers of stepped voxel hills drifting at different speeds.
	for layer in 3:
		var base := h * (0.5 + 0.09 * layer)
		var speed := 6.0 + layer * 10.0
		var step := 24.0 - layer * 4.0
		var pts := PackedVector2Array([Vector2(0, h)])
		var x := -step
		while x < w + step:
			var wx := x + fmod(_t * speed, step * 40.0)
			var hh := (sin(wx * 0.004 + layer * 1.7) * 0.5 + 0.5) * (80.0 - layer * 15.0) + sin(wx * 0.013 + layer) * 18.0
			var y := snappedf(base - hh, 8.0)
			# Equal neighbouring points (two steps at the same height) make the polygon fail to triangulate.
			for pt: Vector2 in [Vector2(x, y), Vector2(x + step, y)]:
				var n := pts.size()
				if pts[n - 1] == pt:
					continue
				if n >= 2 and is_equal_approx(pts[n - 1].y, pt.y) and is_equal_approx(pts[n - 2].y, pt.y):
					pts[n - 1] = pt   # extend a flat run instead of adding a collinear point
				else:
					pts.append(pt)
			x += step
		pts.append(Vector2(w, h))
		draw_colored_polygon(pts, HILL[layer])
		if layer == 1:
			_eyes(base, w)
	# The store, the two of them and the dogs.
	_store(Vector2(w * 0.62, h * 0.86), h)
	# Fireflies.
	for k in 26:
		var fx := fmod(float(k) * 211.0 + sin(_t * 0.6 + k) * 40.0 + _t * 8.0, w)
		var fy := h * 0.55 + fmod(float(k) * 53.0, h * 0.35) + sin(_t * 1.3 + k * 0.7) * 14.0
		var glow := 0.5 + 0.5 * sin(_t * 3.0 + k * 1.9)
		draw_circle(Vector2(fx, fy), 6.0, Color(WARM, 0.08 * glow))
		draw_circle(Vector2(fx, fy), 2.0, Color(WARM, 0.5 + 0.5 * glow))
	# Loading bar.
	if progress < 1.0:
		var bw := 420.0
		var r := Rect2((w - bw) * 0.5, h - 70.0, bw, 10.0)
		draw_rect(r, Color(0, 0, 0, 0.45))
		draw_rect(Rect2(r.position, Vector2(bw * clampf(progress, 0.0, 1.0), r.size.y)), WARM)
		draw_string(get_theme_default_font(), Vector2(r.position.x, r.position.y - 10.0), status,
			HORIZONTAL_ALIGNMENT_CENTER, bw, 16, Color(CREAM, 0.85))


## Red eyes in the tree line: each pair opens for a moment now and then.
func _eyes(base: float, w: float) -> void:
	for k in 5:
		var cycle := fmod(_t + float(k) * 2.7, 9.0)
		if cycle > 1.1:
			continue
		var open := sin(cycle / 1.1 * PI)
		var x := fmod(float(k) * 331.0 + 120.0, w * 0.5)
		var y := base - 22.0 - float(k % 3) * 14.0
		for side in [-5.0, 5.0]:
			draw_rect(Rect2(x + side - 2.0, y - 1.5 * open, 4.0, 3.0 * open), Color("ff3b3b"))


func _store(at: Vector2, h: float) -> void:
	var s := h / 900.0
	var body := Rect2(at + Vector2(-150, -150) * s, Vector2(300, 150) * s)
	draw_rect(body, Color("2f5b57"))
	# Roof (stepped) and the red signboard.
	for i in 5:
		draw_rect(Rect2(body.position + Vector2(-20 + i * 14, -18 - i * 12) * s, Vector2(340 - i * 28, 14) * s), Color("8a3a26").darkened(0.06 * i))
	draw_rect(Rect2(body.position + Vector2(10, 10) * s, Vector2(280, 26) * s), Color("c7362f"))
	draw_string(get_theme_default_font(), body.position + Vector2(10, 30) * s, "SARI-SARI STORE", HORIZONTAL_ALIGNMENT_CENTER,
		280.0 * s, int(18 * s), CREAM)
	# Warm lit window.
	var win := Rect2(body.position + Vector2(60, 50) * s, Vector2(180, 70) * s)
	draw_rect(win.grow(10.0 * s), Color(WARM, 0.12))
	draw_rect(win, Color("ffcf8a"))
	for k in 6:
		draw_rect(Rect2(win.position + Vector2(12 + k * 28, 40) * s, Vector2(16, 22) * s), [Color("c7362f"), Color("f29b20"), Color("3a7bd5")][k % 3])
	# String lights across the front.
	for k in 13:
		var px := body.position.x + (k * 25.0) * s
		var py := body.position.y - 4.0 * s + sin(float(k) / 12.0 * PI) * 16.0 * s
		var on := 0.6 + 0.4 * sin(_t * 2.5 + k * 1.3)
		draw_circle(Vector2(px, py), 4.0 * s, Color([WARM, Color("ff7aa8"), Color("8fd3c7")][k % 3], on))
	# The two of them, side by side, and the dogs.
	_person(at + Vector2(-200, 0) * s, s, Color("1f2a4a"), Color("2c1b14"), false)
	_person(at + Vector2(-160, 0) * s, s, Color("f4f1ea"), Color("1d1712"), true)
	_dog(at + Vector2(-235, 0) * s, s, Color("d9a35b"), Color("f4e6cf"))
	_dog(at + Vector2(-110, 0) * s, s, Color("1d1a1e"), Color("8a8a90"))


func _person(feet: Vector2, s: float, shirt: Color, hair: Color, long_hair: bool) -> void:
	draw_rect(Rect2(feet + Vector2(-9, -34) * s, Vector2(18, 34) * s), Color("26272e"))
	draw_rect(Rect2(feet + Vector2(-12, -70) * s, Vector2(24, 36) * s), shirt)
	draw_rect(Rect2(feet + Vector2(-11, -96) * s, Vector2(22, 24) * s), Color("c98d64"))
	draw_rect(Rect2(feet + Vector2(-12, -100) * s, Vector2(24, 10) * s), hair)
	if long_hair:
		draw_rect(Rect2(feet + Vector2(-13, -96) * s, Vector2(5, 30) * s), hair)
		draw_rect(Rect2(feet + Vector2(8, -96) * s, Vector2(5, 30) * s), hair)


func _dog(feet: Vector2, s: float, coat: Color, muzzle: Color) -> void:
	var bob := sin(_t * 6.0 + feet.x) * 1.5 * s
	draw_rect(Rect2(feet + Vector2(-14, -16 + bob / s) * s, Vector2(28, 14) * s), coat)
	draw_circle(feet + Vector2(12, -24) * s + Vector2(0, bob), 11.0 * s, coat)
	draw_circle(feet + Vector2(17, -21) * s + Vector2(0, bob), 5.0 * s, muzzle)
	draw_circle(feet + Vector2(19, -22) * s + Vector2(0, bob), 1.6 * s, Color("120d0c"))
	draw_rect(Rect2(feet + Vector2(-16, -22 + bob / s) * s, Vector2(6, 6) * s), coat)  # tail tuft
