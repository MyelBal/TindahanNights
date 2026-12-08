class_name BossShowcase
extends Node3D
## The slow, lit shot of a boss before its entrance flies back to the players: a stunt double of its model (the real
## creature stays held and hidden, so nothing fights over its pose), moved the way that creature moves.
## Local space is the boss's own: feet at the origin, +Z the way it faces, H its height. Everything is a function of
## the shot's time, so a slow phone sees the same shot.

const KEY_ENERGY := 4.2
const RIM_ENERGY := 3.0

var type := ""
var tall := 2.0
var fov := 50.0
var shake := 0.0                 # metres of camera shake right now (a stomp, a landing)

var _rig: Dictionary
var _model: Node3D
var _glows: Array[MeshInstance3D] = []
var _eye := Vector3.ZERO         # the camera, local
var _look := Vector3.ZERO
var _done := {}                  # one-shot effects already fired
var _key: OmniLight3D
var _rim: OmniLight3D
var _flare: OmniLight3D
var _fill_light: OmniLight3D
var _env: Environment
var _env_boost := 0.0
var _paper: Array[Node3D] = []
var _hair: Array[Node3D] = []
var _petals: CPUParticles3D


## `lit`: two lights on the boss; without them (Smooth graphics) the night's ambient light is raised instead.
func setup(boss_type: String, size: float, lit: bool, env: Environment) -> void:
	type = boss_type
	_rig = FolkloreModels.build(type)
	_model = _rig.model
	_model.scale = Vector3.ONE * size
	add_child(_model)
	if not lit:
		FxShadows.trim(_model)
	tall = clampf(FolkloreModels.mesh_box(_model).end.y, 2.0, 12.0)
	for pivot: Node3D in [_rig.head, _rig.body]:
		for n in pivot.get_children():
			if n is MeshInstance3D and (n as MeshInstance3D).mesh is BoxMesh:
				_glows.append(n)
	if lit:
		_key = _light(Vector3(-0.45, 0.8, 0.85) * tall, Color("ffd2a8"), KEY_ENERGY)
		_rim = _light(Vector3(0.65, 1.05, -0.6) * tall, Color("ff2a1a") if type != "boss_pontianak" else Color("9fb8ff"), RIM_ENERGY)
		_fill_light = _light(Vector3(0.7, 0.35, 0.8) * tall, Color("8fa6ff"), 1.6)
		_flare = _light(Vector3(0, 0.62, 0.3) * tall, Color("ff3b1f"), 0.0)
	elif env != null:
		_env = env
		_env_boost = 0.9
		_env.ambient_light_energy += _env_boost
	match type:
		"boss_jiangshi":
			_add_paper()
		"boss_pontianak":
			_add_hair()
			_add_petals()


func _exit_tree() -> void:
	if _env != null:
		_env.ambient_light_energy -= _env_boost
		_env = null


func _light(at: Vector3, c: Color, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = tall * 2.2 + 3.0
	l.shadow_enabled = false
	l.position = at
	add_child(l)
	return l


## The shot is over: the double vanishes at once, its lights and effects die away.
func retire() -> void:
	_model.visible = false
	if _petals != null:
		_petals.emitting = false
	var tw := create_tween().set_parallel()
	for l: OmniLight3D in [_key, _rim, _fill_light, _flare]:
		if l != null:
			tw.tween_property(l, "light_energy", 0.0, 1.6)
	tw.tween_interval(1.7)
	tw.chain().tween_callback(queue_free)


## Where the camera stands at the shot's current time, in the world.
func camera() -> Transform3D:
	var eye := to_global(_eye)
	eye.y = maxf(eye.y, global_position.y + 0.35)
	var xf := Transform3D(Basis.IDENTITY, eye).looking_at(to_global(_look), Vector3.UP)
	if shake > 0.0:
		var t := Time.get_ticks_msec() / 1000.0
		xf.origin += Vector3(sin(t * 53.0), sin(t * 71.0 + 1.0), 0.0) * shake
	return xf


## What the camera is looking at, in the world (what must not be hidden behind scenery).
func subject() -> Vector3:
	return to_global(Vector3(0, tall * 0.55, 0))


## Move the boss and the camera to `t` seconds into a shot `sec` long.
func pose(t: float, sec: float) -> void:
	shake = 0.0
	fov = 50.0
	_model.position = Vector3.ZERO
	match type:
		"boss_kapre": _kapre(t, sec)
		"boss_aswang": _aswang(t, sec)
		"boss_jiangshi": _jiangshi(t, sec)
		"boss_penanggalan": _penanggalan(t, sec)
		"boss_pontianak": _pontianak(t, sec)
		"boss_sitan": _sitan(t, sec)
		_: _tikbalang(t, sec)


# ------------------------------------------------------------------ one boss each

## From the feet up to the face (it is very tall), a smoke ring at the lens, then one heavy stomp.
func _kapre(t: float, sec: float) -> void:
	var h := tall
	var up := _ease(t, 0.2, 2.5)
	var out := _ease(t, sec - 1.3, sec - 0.5)
	_eye = Vector3(0.34, lerpf(0.09, 0.42, up), lerpf(1.2, 1.06, up) + out * 0.34) * h
	_look = Vector3(-0.17, lerpf(0.1, 0.8, up) - out * 0.22, 0.0) * h
	var breath := sin(t * 2.2) * 0.03
	var blow := _bump(t, 2.5, 3.4)
	_rot("body", Vector3(0.06 + breath - blow * 0.1, 0, 0))
	_rot("head", Vector3(0.12 - blow * 0.3 + _ease(t, 2.1, 2.5) * 0.06, 0, sin(t * 0.9) * 0.06))
	_rot("arm_l", Vector3(-0.25 + breath, 0, -0.14))
	_rot("arm_r", Vector3(-0.9 * _bump(t, 0.6, 2.9) - 0.2, 0, 0.14))   # the cigar hand
	for i in 3:
		if _cue("ring%d" % i, t, 2.55 + i * 0.26):
			_smoke_ring(_rig.head.to_global(Vector3(-0.5, 2.0, 11.0) * FolkloreModels.V), h * (0.035 + i * 0.006))
	var lift := _ease(t, sec - 1.2, sec - 0.75) * (1.0 - _ease(t, sec - 0.62, sec - 0.52))
	_rot("leg_r", Vector3(-0.9 * lift, 0, 0))
	_rot("leg_l", Vector3.ZERO)
	_land("stomp", t, sec - 0.52, Vector3(0.19 * h, 0, 0.05 * h), h * 0.75)


## Crouched and sniffing; the head snaps to the lens, a slow push to the eyes, then the lunge.
func _aswang(t: float, sec: float) -> void:
	var h := tall
	var push := _ease(t, 1.5, sec - 0.65)
	var lunge := _ease(t, sec - 0.65, sec - 0.45) * (1.0 - _ease(t, sec - 0.25, sec))
	_eye = Vector3(lerpf(0.62, 0.1, push), lerpf(0.42, 0.62, push), lerpf(1.5, 1.08, push) + lunge * 0.4) * h
	_look = Vector3(lerpf(-0.14, -0.1, push), lerpf(0.45, 0.62, push), 0.0) * h
	fov = 50.0 - push * 6.0 + lunge * 16.0
	var snap := _ease(t, 1.45, 1.6)
	var sniff := sin(t * 17.0) * 0.09 * (1.0 - snap)
	var crouch := 1.0 - lunge
	_model.position = Vector3(0, -0.09 * h * crouch, lunge * 0.3 * h)
	_rot("body", Vector3(0.62 * crouch - 0.1 * lunge, 0, 0))
	_rot("head", Vector3(-0.5 * crouch - 0.35 * lunge + sniff, lerpf(0.9 - sin(t * 2.4) * 0.5, 0.0, snap), 0.22 * (1.0 - snap)))
	_rot("arm_l", Vector3(-1.0 - 1.4 * lunge, 0, -0.3 * lunge))
	_rot("arm_r", Vector3(-0.8 - 1.6 * lunge, 0, 0.3 * lunge))
	_rot("leg_l", Vector3(-0.55 * crouch, 0, 0))
	_rot("leg_r", Vector3(0.45 * crouch, 0, 0))
	_pulse_glows(1.0 + _bump(t, 1.55, 2.3) * 0.9)
	if _cue("lunge", t, sec - 0.5):
		_dust(Vector3(0, 0, 0.3 * h), h * 0.7)


## Straight on and symmetrical: three hops with the arms out, each one nearer, the talisman fluttering.
func _jiangshi(t: float, sec: float) -> void:
	var h := tall
	var dolly := _ease(t, 0.0, sec)
	_eye = Vector3(0.0, lerpf(0.4, 0.56, dolly), lerpf(2.1, 1.65, dolly)) * h
	_look = Vector3(0.0, 0.55, 0.0) * h
	var up := 0.0
	var stiff := 0.0
	for i in 3:
		var from := 0.55 + i * 0.9
		up += _bump(t, from, from + 0.55) * 0.17
		stiff += _bump(t, from + 0.55, from + 0.75)
		_land("hop%d" % i, t, from + 0.55, Vector3.ZERO, h * 0.6)
	_model.position.y = up * h
	_rot("arm_l", Vector3(-1.55 - stiff * 0.12, 0, 0))
	_rot("arm_r", Vector3(-1.55 - stiff * 0.12, 0, 0))
	_rot("body", Vector3(stiff * 0.07, 0, 0))
	_rot("head", Vector3(stiff * 0.1, 0, 0))
	_rot("leg_l", Vector3.ZERO)
	_rot("leg_r", Vector3.ZERO)
	for i in _paper.size():
		_paper[i].rotation.x = -0.2 - up * 4.0 * (i + 1) * 0.5 - sin(t * 7.0 - i * 1.1) * 0.22 - stiff * 0.3


## It floats: the camera goes most of the way round it while its hair and entrails sway.
func _penanggalan(t: float, sec: float) -> void:
	var h := tall
	var a := lerpf(-1.15, 1.0, _ease(t, 0.0, sec))
	_eye = Vector3(sin(a) * 1.8, 0.66 + sin(t * 0.9) * 0.08, cos(a) * 1.8) * h
	_look = Vector3(-cos(a) * 0.15, 0.58, sin(a) * 0.15) * h
	_model.position.y = (sin(t * 1.9) * 0.07 + 0.05) * h
	# the head turns after the camera: from the side it is only hair
	_rot("head", Vector3(sin(t * 1.4) * 0.12, a * 0.72 + sin(t * 0.8) * 0.1, sin(t * 2.1) * 0.16))
	_rot("body", Vector3(sin(t * 2.3 + 1.0) * 0.18, sin(t * 1.1) * 0.35, sin(t * 1.7) * 0.22))
	_pulse_glows(1.0 + (0.5 + 0.5 * sin(t * 5.0)) * 0.45)
	if _flare != null:
		_flare.position = Vector3(0, 0.35, 0.2) * h
		_flare.light_energy = 1.2 + sin(t * 5.0) * 1.0


## Wind in her hair; she is gone, then nearer, twice; the camera creeps in; gone once more and she is back.
func _pontianak(t: float, sec: float) -> void:
	var h := tall
	var push := _ease(t, 0.0, sec)
	_eye = Vector3(lerpf(0.3, 0.08, push), lerpf(0.6, 0.76, push), lerpf(1.9, 1.6, push)) * h
	_look = Vector3(-0.14, lerpf(0.55, 0.72, push), 0.0) * h
	fov = 50.0 - push * 5.0
	var blinks := [1.25, 2.35, sec - 0.3]
	var near := 0.0
	var gone := false
	for i in blinks.size():
		var b: float = blinks[i]
		gone = gone or (t >= b and t < b + 0.16)
		if t >= b + 0.08:
			near = 0.0 if i == 2 else 0.19 * (i + 1)
	_model.visible = not gone
	_model.position = Vector3(0, (0.03 + sin(t * 1.3) * 0.015) * h, near * h)
	_rot("head", Vector3(0.14, 0, 0.16 - _ease(t, 2.4, 2.6) * 0.42))
	_rot("body", Vector3(0.05, 0, sin(t * 0.9) * 0.04))
	_rot("arm_l", Vector3(-0.12 - near * 1.6, 0, -0.1))
	_rot("arm_r", Vector3(-0.1 - near * 1.4, 0, 0.1))
	for i in _hair.size():
		_hair[i].rotation = Vector3(0.55 + sin(t * 3.1 + i * 0.7) * 0.2, 0, (float(i) - 3.0) * 0.17 + sin(t * 2.3 + i) * 0.14)
	if _key != null:
		var dim := 0.25 if gone else 1.0
		_key.light_energy = KEY_ENERGY * dim
		_rim.light_energy = RIM_ENERGY * dim


## A crane up from under it: the crown and the fire flare, and the ground answers with a ring.
func _sitan(t: float, sec: float) -> void:
	var h := tall
	var crane := _ease(t, 0.0, sec - 0.9)
	_eye = Vector3(lerpf(0.42, 0.2, crane), lerpf(0.07, 0.8, crane), lerpf(1.3, 1.6, crane)) * h
	_look = Vector3(-0.16, lerpf(0.48, 0.64, crane), 0.0) * h
	fov = 54.0
	var rise := _ease(t, 1.7, 2.8)
	var flare := _bump(t, 2.5, 3.9)
	_rot("body", Vector3(0.16 * (1.0 - rise) - 0.07 * rise, 0, 0))
	_rot("head", Vector3(0.45 * (1.0 - rise) - 0.12 * rise, 0, sin(t * 0.8) * 0.05))
	_rot("arm_l", Vector3(-0.35 * rise, 0, -0.9 * rise))
	_rot("arm_r", Vector3(-1.0 * rise, 0, 0.35 * rise))
	if _rig.has("staff"):
		(_rig.staff as Node3D).rotation = -(_rig.arm_r as Node3D).rotation
	_rot("leg_l", Vector3.ZERO)
	_rot("leg_r", Vector3.ZERO)
	_pulse_glows(1.0 + flare * 0.55)
	if _flare != null:
		_flare.light_energy = flare * 6.0
	for i in 2:
		if _cue("pulse%d" % i, t, 2.8 + i * 0.5):
			_ground_ring(Color("ff3b1f") if i == 0 else Color("7a2cff"), h * (1.1 + i * 0.5), 1.1)
	_land("slam", t, 2.8, Vector3(0.2 * h, 0, 0.1 * h), h * 0.9)


## The horse king rears, tosses its mane, snorts and stamps.
func _tikbalang(t: float, sec: float) -> void:
	var h := tall
	var push := _ease(t, 0.0, sec)
	_eye = Vector3(lerpf(0.75, 0.42, push), lerpf(0.2, 0.5, push), lerpf(1.35, 1.2, push)) * h
	_look = Vector3(-0.14, lerpf(0.45, 0.66, push), 0.0) * h
	var rear := _bump(t, 0.6, 2.2)
	_rot("body", Vector3(0.1 - rear * 0.42, 0, 0))
	_rot("head", Vector3(0.1 - rear * 0.5 + _bump(t, 2.3, 3.0) * 0.35, sin(t * 9.0) * 0.14 * _bump(t, 2.3, 3.0), 0))
	_rot("arm_l", Vector3(-0.2 - rear * 2.0, 0, -rear * 0.3))
	_rot("arm_r", Vector3(-0.2 - rear * 1.7, 0, rear * 0.3))
	var lift := _ease(t, sec - 1.1, sec - 0.75) * (1.0 - _ease(t, sec - 0.62, sec - 0.52))
	_rot("leg_r", Vector3(-1.0 * lift, 0, 0))
	_rot("leg_l", Vector3.ZERO)
	_land("stamp", t, sec - 0.52, Vector3(0.12 * h, 0, 0.05 * h), h * 0.7)
	for i in 2:
		if _cue("snort%d" % i, t, 2.35 + i * 0.35):
			_smoke_ring(_rig.head.to_global(Vector3(-0.5, 1.5, 11.5) * FolkloreModels.V), h * 0.025)


# ------------------------------------------------------------------ props

## A paper charm below the one on his face, in three strips that lag each other.
func _add_paper() -> void:
	var from: Node3D = _rig.head
	for i in 3:
		var hinge := Node3D.new()
		hinge.position = Vector3(-0.5, 2.0, 5.2) * FolkloreModels.V if i == 0 else Vector3(0, -3.0, 0) * FolkloreModels.V
		from.add_child(hinge)
		_box(hinge, Vector3(0, -1.5, 0), Vector3(2.2, 3.0, 0.2), Color("f2d25a"), 0.5)
		_box(hinge, Vector3(0, -1.5, 0.15), Vector3(1.4, 0.6, 0.2), Color("b0201a"), 0.5)
		_paper.append(hinge)
		from = hinge


## Loose strands streaming off the back of her head.
func _add_hair() -> void:
	for i in 7:
		var hinge := Node3D.new()
		hinge.position = Vector3(-4.5 + i * 1.4, 7.0 - absf(i - 3.0), -5.2) * FolkloreModels.V
		(_rig.head as Node3D).add_child(hinge)
		_box(hinge, Vector3(0, -6.0 - (i % 3) * 2.0, 0), Vector3(0.7, 12.0 + (i % 3) * 4.0, 0.7), Color("0d0b0e"), 0.0)
		_hair.append(hinge)


## White frangipani petals blowing past.
func _add_petals() -> void:
	var p := CPUParticles3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(0.09, 0.13)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("e9e0d0")
	m.material = mat
	p.mesh = m
	p.amount = 36
	p.lifetime = 3.0
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.2, 0.55, 0.45) * tall
	p.position = Vector3(-0.8, 0.65, 0.2) * tall
	p.direction = Vector3(1, -0.1, 0)
	p.spread = 14.0
	p.gravity = Vector3(0, -0.15, 0)
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 2.0
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.angle_max = 360.0
	add_child(p)
	_petals = p


func _box(parent: Node3D, voxel_pos: Vector3, voxel_size: Vector3, c: Color, glow: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = voxel_size * FolkloreModels.V
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = glow
	bm.material = mat
	mi.mesh = bm
	mi.position = voxel_pos * FolkloreModels.V
	parent.add_child(mi)


## A soft grey ring that rolls from `at` toward the lens, widening and thinning out.
func _smoke_ring(at: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.62
	tm.outer_radius = radius
	tm.rings = 24
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.79, 0.76, 0.5)
	tm.material = mat
	mi.mesh = tm
	add_child(mi)
	mi.global_position = at
	var to := camera().origin
	mi.look_at(to, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)   # a torus lies flat: stand it facing the lens
	var tw := mi.create_tween().set_parallel()
	# The ring sinks below the chin and drifts back past the shoulder: it used to float up to the lens and
	# cover the face the whole shot is about.
	var away := (at - to).normalized()
	tw.tween_property(mi, "global_position", at + Vector3(0, -radius * 5.0, 0) + away * radius * 3.0, 1.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.8, 1.5)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.5).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## A foot (or both) comes down at local `at`: dust, a ring and a jolt of the camera that dies away.
func _land(id: String, t: float, at_t: float, at: Vector3, radius: float) -> void:
	if t >= at_t:
		shake = maxf(shake, 0.07 * (1.0 - _ease(t, at_t, at_t + 0.35)))
	if _cue(id, t, at_t):
		_dust(at, radius)


func _dust(at: Vector3, radius: float) -> void:
	var ring := FxKit.ground("shock", Color(0.65, 0.52, 0.4, 0.8), radius)
	add_child(ring)
	ring.position = at + Vector3(0, 0.07, 0)
	FxKit.play(ring, 0.7)
	var bits := FxKit.bits(Color("8a6f55"), 24)
	add_child(bits)
	bits.position = at + Vector3(0, 0.15, 0)
	bits.scale = Vector3.ONE * radius * 0.45
	FxKit.play(bits, 0.8)


func _ground_ring(c: Color, radius: float, life: float) -> void:
	var ring := FxKit.ground("shock", c, radius)
	add_child(ring)
	ring.position = Vector3(0, 0.1, 0)
	FxKit.play(ring, life)


# ------------------------------------------------------------------ helpers

func _rot(part: String, r: Vector3) -> void:
	(_rig[part] as Node3D).rotation = r


## Its eyes and fires swell and settle.
func _pulse_glows(k: float) -> void:
	for g in _glows:
		g.scale = Vector3.ONE * k


## True the first frame `t` has reached `at_t`.
func _cue(id: String, t: float, at_t: float) -> bool:
	if t < at_t or _done.has(id):
		return false
	_done[id] = true
	return true


## 0 before `from`, 1 after `to`, eased between.
static func _ease(t: float, from: float, to: float) -> float:
	return BossCamPath.smooth((t - from) / (to - from))


## 0 outside [from, to], up to 1 in the middle.
static func _bump(t: float, from: float, to: float) -> float:
	return sin(clampf((t - from) / (to - from), 0.0, 1.0) * PI)
