class_name HouseCrumble
extends Node3D
## A neighbor's house falling apart brick by brick when it is wrecked (user: "wrecked houses should animate to
## getting destroyed blocks brick by bricks falling apart"). The house's own voxels (TownBuilder keeps each
## house in its own mesh) are grouped into bricks; the roof's go first, then the walls row by row down to the
## ground, each tipping outward and tumbling to a heap of rubble that stays until the dawn repair. One
## MultiMesh draws every brick; it stops updating once the last one has landed.

const CLUSTER := 2         # voxels per brick edge
const MAX_BRICKS := 520
const SPREAD_SEC := 2.6    # from the first brick to the last one letting go
const GRAVITY := 16.0

var _bricks: Array = []    # {at: Vector3 (now), v: Vector3, spin: Vector3, rot: Vector3, delay: float, rest: bool, size}
var _mm: MultiMeshInstance3D
var _t := 0.0
var _done := false
var _dust_t := 0.0


## The bricks of a house: its voxels ({Vector3i: Color}) grouped in CLUSTER-cubes, each {pos: world centre,
## color: its first voxel's}, at most `cap` (evenly thinned). Same input, same output on every peer.
static func bricks(voxels: Dictionary, voxel_size: float, cap := MAX_BRICKS) -> Array:
	var groups := {}
	for c in voxels:
		var g := Vector3i(floori(c.x / float(CLUSTER)), floori(c.y / float(CLUSTER)), floori(c.z / float(CLUSTER)))
		if not groups.has(g):
			groups[g] = voxels[c]
	var keys := groups.keys()
	keys.sort()   # dictionary order is insertion order: sort so every peer thins the same bricks
	var out := []
	var step := maxf(1.0, float(keys.size()) / float(cap))
	var i := 0.0
	while int(i) < keys.size():
		var g: Vector3i = keys[int(i)]
		out.append({"pos": (Vector3(g) + Vector3.ONE * 0.5) * CLUSTER * voxel_size, "color": groups[g]})
		i += step
	return out


## When a brick at height `y` lets go, `top` being the house's highest brick: the top first, the ground row last.
static func fall_delay(y: float, top: float, jitter := 0.0) -> float:
	if top <= 0.0:
		return 0.0
	return clampf(1.0 - y / top, 0.0, 1.0) * SPREAD_SEC + jitter


func setup(voxels: Dictionary, voxel_size: float, seed_value: int) -> HouseCrumble:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var list := bricks(voxels, voxel_size)
	var top := 0.0
	var mid := Vector3.ZERO
	for b in list:
		top = maxf(top, b.pos.y)
		mid += b.pos
	mid /= maxf(1.0, list.size())
	var size := CLUSTER * voxel_size
	for b in list:
		var out: Vector3 = (b.pos - mid) * Vector3(1, 0, 1)
		out = out.normalized() if out.length() > 0.01 else Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		_bricks.append({"at": b.pos, "v": out * rng.randf_range(0.6, 2.4) + Vector3(0, rng.randf_range(0.0, 1.5), 0),
			"spin": Vector3(rng.randf_range(-6, 6), rng.randf_range(-3, 3), rng.randf_range(-6, 6)), "rot": Vector3.ZERO,
			"delay": fall_delay(b.pos.y, top, rng.randf_range(0.0, 0.35)), "rest": false, "size": size * rng.randf_range(0.85, 1.0)})
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = _bricks.size()
	for i in _bricks.size():
		mm.set_instance_color(i, list[i].color)
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	add_child(_mm)
	_write()
	return self


## Blow it apart instead of letting it fall: every brick flies from `from` (this node's space) at once, and those
## that come down within `pit_r` of `pit` fall in and are gone.
func blast(from: Vector3, power: float, pit: Vector3, pit_r: float, seed_value: int) -> HouseCrumble:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_pit = Vector2(pit.x, pit.z)
	_pit_r2 = pit_r * pit_r
	for b in _bricks:
		var out: Vector3 = ((b.at as Vector3) - from).normalized()
		b.v = out * power * rng.randf_range(0.45, 1.0) + Vector3(0, power * rng.randf_range(0.35, 0.8), 0)
		b.spin = (b.spin as Vector3) * 2.0
		b.delay = rng.randf_range(0.0, 0.12)
	return self


var _pit := Vector2.ZERO
var _pit_r2 := -1.0   # below 0: no pit
const PIT_GONE := -5.0   # a brick this far down the pit is gone


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var moving := false
	for b in _bricks:
		if b.rest:
			continue
		moving = true
		if _t < float(b.delay):
			continue
		var v: Vector3 = b.v
		var at: Vector3 = b.at
		v.y -= GRAVITY * delta
		at += v * delta
		b.rot = (b.rot as Vector3) + (b.spin as Vector3) * delta
		var floor_y: float = float(b.size) * 0.5
		if _pit_r2 > 0.0 and Vector2(at.x, at.z).distance_squared_to(_pit) < _pit_r2:
			if at.y < PIT_GONE:
				b.rest = true
				b.size = 0.001
		elif at.y <= floor_y:
			at.y = floor_y
			if absf(v.y) > 3.0:   # one small bounce, then it lies there
				v = Vector3(v.x * 0.35, -v.y * 0.25, v.z * 0.35)
				b.spin = (b.spin as Vector3) * 0.4
			else:
				b.rest = true
				b.rot = Vector3(0, (b.rot as Vector3).y, 0)   # lie flat on the ground
		b.v = v
		b.at = at
	_dust_t -= delta
	if moving and _pit_r2 < 0.0 and _dust_t <= 0.0 and _t < SPREAD_SEC + 1.0:
		_dust_t = 0.25
		_dust()
	_write()
	_done = not moving


func _write() -> void:
	var mm := _mm.multimesh
	for i in _bricks.size():
		var b: Dictionary = _bricks[i]
		var basis := Basis.from_euler(b.rot).scaled(Vector3.ONE * float(b.size))
		mm.set_instance_transform(i, Transform3D(basis, b.at))


## A puff of plaster dust at the foot of the house while it comes down.
func _dust() -> void:
	if not is_inside_tree():   # the rules test steps _process on a bare node: no tree, no timer to free the puff
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 1.4
	p.explosiveness = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -0.4, 0)
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true   # else the particle scale is dropped and every puff is a full 1 m quad
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 0.8, 0.72, 0.35)
	q.material = m
	p.mesh = q
	var any: Dictionary = _bricks[randi() % _bricks.size()] if not _bricks.is_empty() else {"at": Vector3.ZERO}
	p.position = Vector3(any.at.x, 0.3, any.at.z)
	add_child(p)
	get_tree().create_timer(1.8).timeout.connect(p.queue_free)
