class_name PurifyIcons
extends RefCounted
## Round skill pictures drawn in code (no image files): a dark disc with a coloured rim and a glyph. "star"
## (the Parol's Star's Mercy), "bell" (the Kampana's Angelus Toll), "stun" (chains: a stunned tower),
## "blight" (a sickly drop: a blighted tower). Each is drawn once and cached, with one shared material
## (shaders/skill_icon.gdshader: cooldown sweep and glow per instance).

const SIZE := 64
const SHADER := preload("res://shaders/skill_icon.gdshader")
const RIM := {"star": Color("ffd166"), "bell": Color("ffd166"), "stun": Color("b48cff"), "blight": Color("8fd14f")}
const GLYPH := {"star": Color("ffe9a8"), "bell": Color("ffd166"), "stun": Color("d8c4ff"), "blight": Color("a6e35f")}

static var _tex := {}
static var _mat := {}


static func texture(kind: String) -> ImageTexture:
	if not _tex.has(kind):
		_tex[kind] = ImageTexture.create_from_image(draw(kind))
	return _tex[kind]


## The icon's shared material (cooldown and glow are instance parameters on each MeshInstance3D).
static func material(kind: String) -> ShaderMaterial:
	if not _mat.has(kind):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("icon", texture(kind))
		_mat[kind] = m
	return _mat[kind]


## A billboard quad showing `kind`, `size` metres across.
static func make(kind: String, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.material_override = material(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The picture itself. Unknown kinds get the bare disc (fail closed: no wrong glyph).
static func draw(kind: String) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rim: Color = RIM.get(kind, Color("8a8a8a"))
	var glyph: Color = GLYPH.get(kind, Color.WHITE)
	var c := Vector2(SIZE, SIZE) * 0.5
	var star := _star_points(c, 21.0, 9.0)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := p.distance_to(c)
			if r > 31.0:
				continue
			var col := Color(0.08, 0.06, 0.13, 0.92)
			if r > 27.5:
				col = rim
			elif _in_glyph(kind, p, c, star):
				col = glyph
			img.set_pixel(x, y, col)
	return img


static func _in_glyph(kind: String, p: Vector2, c: Vector2, star: PackedVector2Array) -> bool:
	match kind:
		"star":
			return Geometry2D.is_point_in_polygon(p, star)
		"bell":
			var dome := p.distance_to(c + Vector2(0, -6)) < 11.0 and p.y <= c.y - 6.0
			var t := clampf((p.y - (c.y - 6.0)) / 15.0, 0.0, 1.0)   # the body widens toward the lip
			var body := p.y >= c.y - 6.0 and p.y <= c.y + 9.0 and absf(p.x - c.x) <= lerpf(11.0, 16.0, t)
			var lip := p.y > c.y + 9.0 and p.y <= c.y + 12.0 and absf(p.x - c.x) <= 18.0
			var clapper := p.distance_to(c + Vector2(0, 15.5)) < 3.6
			var crown := p.y >= c.y - 21.0 and p.y < c.y - 16.0 and absf(p.x - c.x) <= 2.5
			return dome or body or lip or clapper or crown
		"stun":   # two chain links, crossed
			return _ring(p, c + Vector2(-6, -6), 9.0, 4.0, 0.785) or _ring(p, c + Vector2(6, 6), 9.0, 4.0, -0.785)
		"blight":   # a drop: a round belly and a point on top, with two dark spots left out
			var belly := p.distance_to(c + Vector2(0, 5)) < 12.0
			var k := clampf((c.y + 5.0 - p.y) / 22.0, 0.0, 1.0)
			var tip := p.y < c.y + 5.0 and p.y > c.y - 17.0 and absf(p.x - c.x) <= 12.0 * (1.0 - k)
			var spots := p.distance_to(c + Vector2(-4, 6)) < 2.5 or p.distance_to(c + Vector2(4, 1)) < 2.0
			return (belly or tip) and not spots
	return false


## An elliptical ring (a chain link) around `at`, `len` long, `w` thick, turned by `ang`.
static func _ring(p: Vector2, at: Vector2, half_len: float, w: float, ang: float) -> bool:
	var q := (p - at).rotated(-ang)
	var e := Vector2(q.x / half_len, q.y / (half_len * 0.55)).length()
	return e <= 1.0 and e >= 1.0 - w / (half_len * 0.55)


static func _star_points(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		out.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return out
