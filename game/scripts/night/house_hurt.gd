class_name HouseHurt
extends Node3D
## How a neighbor's house takes a beating: every hit flashes and rocks it and knocks stones and dust off its
## wall; at two thirds of its health it smokes, at one third it burns, and it goes down in a blast. Every peer
## plays this from the house's health as it changes (World), so it needs no message of its own.

const SMOKE_AT := 0.67
const FIRE_AT := 0.34
const HIT_GAP := 0.25       # a crowd's hits closer together than this show as one
const FLASH_SEC := 0.18
const ROCK_SEC := 0.35
const BIG_HIT := 40         # a blow of this much is drawn at full strength

var _house: Node3D
var _rect: Rect2
var _color := Color.WHITE
var _meshes: Array[MeshInstance3D] = []
var _gap := 0.0
var _flash := 0.0
var _rock := 0.0
var _rock_amp := 0.0
var _smoke: CPUParticles3D
var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _t := 0.0

## Where it burns: [a share of its width and depth from its middle (y in metres), size], on the roof, at the
## eaves and up the walls.
const FLAMES := [[Vector3(0.0, 5.4, 0.0), 1.7], [Vector3(-0.35, 4.1, 0.3), 1.2], [Vector3(0.38, 4.0, 0.2), 1.1],
	[Vector3(0.54, 1.3, 0.2), 0.9], [Vector3(-0.54, 1.2, -0.2), 0.9], [Vector3(-0.15, 1.4, 0.55), 1.0], [Vector3(0.2, 1.2, -0.55), 0.9]]

static var _puff: QuadMesh


## 0 sound, 1 smoking, 2 burning.
static func stage(frac: float) -> int:
	if frac <= 0.0 or frac > SMOKE_AT:
		return 0
	return 2 if frac <= FIRE_AT else 1


## How strongly a hit of `lost` health shows, 0.25..1.
static func strength(lost: int) -> float:
	return clampf(float(lost) / BIG_HIT, 0.25, 1.0)


func setup(house: Node3D, rect: Rect2) -> HouseHurt:
	_house = house
	_rect = rect
	for c in house.get_children():
		if c is MeshInstance3D:
			_meshes.append(c)
	var vox: Dictionary = house.get_meta("voxels", {})
	if not vox.is_empty():
		_color = vox[vox.keys()[vox.size() / 2]]
	position = Vector3(rect.get_center().x, 0, rect.get_center().y)
	set_process(false)
	return self


## It lost `lost` health from a blow out of `from` and has `frac` (0..1) left.
func hit(lost: int, frac: float, from: Vector3) -> void:
	set_stage(stage(frac))
	if _gap > 0.0:
		return
	_gap = HIT_GAP
	var k := strength(lost)
	_flash = FLASH_SEC
	_rock = ROCK_SEC
	_rock_amp = 0.16 * k
	set_process(true)
	var at := _wall_point(from)
	Snd.play(self, "thud", at, lerpf(-8.0, 2.0, k))
	_bits(at, _color, k)
	_bits(at, Color("8a7a66"), k)
	var dust := FxKit.orb("fireball", Color(0.5, 0.42, 0.34), 1.0 + 1.6 * k)
	add_child(dust)
	dust.global_position = at + Vector3(0, 0.5, 0)
	FxKit.play(dust, 0.5 + 0.3 * k)


## It fell: a blast out of the middle of it, a ring of dust over the ground.
func collapse() -> void:
	calm()
	var mid := global_position + Vector3(0, 1.6, 0)
	Snd.play(self, "boom", mid, 2.0)
	var w := get_tree().current_scene
	if w and w.has_method("shake_at"):
		w.shake_at(mid, 1.0, 45.0)
	var r := maxf(_rect.size.x, _rect.size.y)
	var ball := FxKit.orb("fireball", Color("e2682a"), r * 0.95)
	add_child(ball)
	ball.global_position = mid + Vector3(0, 0.8, 0)
	FxKit.play(ball, 1.1)
	var ring := FxKit.ground("shock", Color("d9b48a"), r * 1.5)
	add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.14, 0)
	FxKit.play(ring, 0.8)
	_bits(mid, _color, 1.0)
	_bits(mid, Color("ff8a3a"), 1.0)


## Whole again (dawn), or gone: no smoke, no fire, standing straight.
func calm() -> void:
	set_stage(0)
	_flash = 0.0
	_rock = 0.0
	_settle()
	set_process(false)


func set_stage(n: int) -> void:
	if n >= 1 and _smoke == null:
		_smoke = _make_smoke()
		add_child(_smoke)
	if _smoke:
		_smoke.emitting = n >= 1
	if n >= 2 and _flames.is_empty():
		for spot in FLAMES:
			var f := FxKit.orb("flame", Color("f0561a"), spot[1])
			add_child(f)
			f.position = Vector3(spot[0].x * _rect.size.x, spot[0].y, spot[0].z * _rect.size.y)
			_flames.append(f)
		_light = OmniLight3D.new()
		_light.light_color = Color("ff8a3a")
		_light.omni_range = 9.0
		_light.position = Vector3(0, 4.2, 0)
		add_child(_light)
		set_process(true)
	elif n < 2 and not _flames.is_empty():
		for f in _flames:
			f.queue_free()
		_flames.clear()
		_light.queue_free()
		_light = null


func _process(delta: float) -> void:
	_t += delta
	_gap = maxf(0.0, _gap - delta)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		for m in _meshes:
			m.set_instance_shader_parameter("flash", 0.55 * _flash / FLASH_SEC)
	if _rock > 0.0 and is_instance_valid(_house):
		_rock = maxf(0.0, _rock - delta)
		var k := _rock_amp * _rock / ROCK_SEC
		_house.position = Vector3(sin(_t * 70.0), 0.0, cos(_t * 57.0)) * k
	for i in _flames.size():
		_flames[i].scale = Vector3.ONE * float(FLAMES[i][1]) * (1.0 + 0.1 * sin(_t * 9.0 + i * 2.0))
	if _light:
		_light.light_energy = 2.4 + 0.6 * sin(_t * 13.0)
	if _gap <= 0.0 and _flash <= 0.0 and _rock <= 0.0 and _flames.is_empty():
		_settle()
		set_process(false)


func _settle() -> void:
	if is_instance_valid(_house):
		_house.position = Vector3.ZERO
	for m in _meshes:
		m.set_instance_shader_parameter("flash", 0.0)


## The point of its wall nearest to `from`, at chest height.
func _wall_point(from: Vector3) -> Vector3:
	var p := Vector2(clampf(from.x, _rect.position.x, _rect.end.x), clampf(from.z, _rect.position.y, _rect.end.y))
	return Vector3(p.x, 1.6, p.y)


func _bits(at: Vector3, c: Color, k: float) -> void:
	var b := FxKit.bits(c, 24)
	b.scale = Vector3.ONE * (1.4 + 1.8 * k)
	add_child(b)
	b.global_position = at
	FxKit.play(b, 0.6)


func _make_smoke() -> CPUParticles3D:
	if _puff == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _soft()
		m.albedo_color = Color(0.16, 0.14, 0.14, 0.5)
		_puff = QuadMesh.new()
		_puff.material = m
	var p := CPUParticles3D.new()
	p.mesh = _puff
	p.amount = 16
	p.lifetime = 2.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(_rect.size.x * 0.3, 0.2, _rect.size.y * 0.3)
	p.position = Vector3(0, 3.6, 0)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0.3, 0.4, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.9
	return p


static func _soft() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
