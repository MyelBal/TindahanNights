class_name LoadingScene
extends Node3D
## The loading screen's diorama (LoadingScreen renders it in its own world). Golden hour on a cliff over the
## sea: the couple sit on the edge with Queenchie, their legs over the drop, a mango tree with paper lanterns,
## sky lanterns rising over the water, birds crossing the sun. Then scare(): the sky bleeds red, lightning,
## the camera whips round, and the creatures are standing on the hill behind them (user: "by the end of the
## loading 3d scene it will show the other side which is the negative or the MOBS ... look scarier than ever
## ... that will caught off guard users while they were mesmerized by wholesome 3d view").

const V := 0.25
const GRASS := Color("5f8f3a")
const GRASS_DARK := Color("466d2a")
const CLIFF := Color("8a6a4a")
## The creatures on the hill, as [kind, position, lean]: the Kapre in the middle, the rest around it.
const MOBS := [
	["brute", Vector3(0.0, 0.0, 13.5), 0.0],
	["walker", Vector3(-2.4, 0.0, 10.6), 0.15],
	["boss", Vector3(2.9, 0.0, 11.4), -0.12],
	["runner", Vector3(1.1, 0.0, 9.2), 0.0],
	["flyer", Vector3(-1.0, 3.3, 10.0), 0.0],
	["boss_aswang", Vector3(-4.6, 0.0, 13.0), 0.2],
]

var cam: Camera3D
var scared := false
var _t := 0.0
var _scare_t := 0.0
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _flash: DirectionalLight3D
var _warm: Array[Light3D] = []
var _mobs: Array[Dictionary] = []
var _mob_lights: Array[OmniLight3D] = []
var _lanterns: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _leaves: Array[Node3D] = []
var _her: Node3D
var _dog_tail: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1714
	_environment()
	_cliff()
	_sea()
	_tree(Vector3(-4.2, 0, 1.6))
	_couple()
	_sky_lanterns(16)
	_birds_make(6)
	_hill_behind()
	_creatures()
	cam = Camera3D.new()
	cam.fov = 46.0
	cam.near = 0.1
	cam.far = 700.0
	cam.current = true
	add_child(cam)
	_place_camera()


func _process(delta: float) -> void:
	_t += delta
	if scared:
		_scare_t += delta
	_place_camera()
	_animate(delta)


## The turn: everything warm goes out, the sky bleeds, lightning, and the camera whips round to the hill.
func scare() -> void:
	if scared:
		return
	scared = true
	_scare_t = 0.0
	_sky.sky_top_color = Color("040108")
	_sky.sky_horizon_color = Color("6a0a14")
	_sky.ground_horizon_color = Color("2a0408")
	_sky.ground_bottom_color = Color("020004")
	_sky.sky_energy_multiplier = 0.55
	_sun.light_color = Color("ff2418")
	_sun.light_energy = 0.35
	_env.ambient_light_color = Color("4a0c14")
	_env.ambient_light_energy = 0.35
	_env.fog_light_color = Color("1a0205")
	_env.fog_density = 0.035
	_env.glow_intensity = 1.3
	for l in _warm:
		l.visible = false
	for m in _mobs:
		(m.node as Node3D).visible = true
	for l in _mob_lights:
		l.visible = true
	_flash.light_energy = 7.0


# ------------------------------------------------------------------ camera

func _place_camera() -> void:
	if cam == null:
		return
	if not scared:
		# A slow dolly toward the couple and the sun, drifting a little side to side.
		var k := minf(_t / 9.0, 1.0)
		var pos := Vector3(sin(_t * 0.12) * 0.9 + 0.6, 2.0 - k * 0.3, 6.2 - ease(k, 0.6) * 2.6)
		cam.position = pos
		cam.look_at(Vector3(-0.2, 0.9 - k * 0.2, -14.0))
		return
	# Whip round (0.22 s) to the hill, then a slow push toward the Kapre, the frame shaking.
	var w := ease(clampf(_scare_t / 0.22, 0.0, 1.0), 0.4)
	var from := Vector3(-0.2, 0.9, -14.0)
	var to := Vector3(0.0, 2.1, 12.0)
	var push := minf(_scare_t * 0.9, 1.6)
	cam.position = Vector3(0.3, 1.5, 3.4 + push)
	var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * 0.05 * maxf(0.0, 1.0 - _scare_t * 0.6)
	var look := from.lerp(to, w) if w < 1.0 else to
	cam.look_at(look + shake)


# ------------------------------------------------------------------ the world

func _environment() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Color("27306e")
	_sky.sky_horizon_color = Color("ff8f52")
	_sky.ground_horizon_color = Color("f0854f")
	_sky.ground_bottom_color = Color("2b1a33")
	_sky.sky_curve = 0.09
	_sky.ground_curve = 0.04
	_sky.sun_angle_max = 22.0
	_sky.sun_curve = 0.06
	_sky.sky_energy_multiplier = 1.15
	sky.sky_material = _sky
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.7
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.15
	_env.glow_hdr_threshold = 1.0
	_env.fog_enabled = true
	_env.fog_light_color = Color("ffa77a")
	_env.fog_density = 0.0035
	_env.fog_sky_affect = 0.25
	GraphicsQuality.apply_env(_env, GraphicsQuality.current(), true)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	# The low sun straight ahead (over the sea, -Z): a warm key from just above the horizon.
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("ffb26e")
	_sun.light_energy = 1.7
	_sun.shadow_enabled = true
	_sun.rotation = Vector3(deg_to_rad(-7.0), PI, 0.0)   # shining toward +Z: the sun sits low over -Z
	add_child(_sun)
	# The lightning at the turn (off until then).
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color("d8e4ff")
	_flash.light_energy = 0.0
	_flash.rotation = Vector3(deg_to_rad(-60.0), deg_to_rad(20.0), 0.0)
	add_child(_flash)


## The hilltop (grass, z > -1) breaking off into a cliff down to the sea, with grass tufts in front.
func _cliff() -> void:
	var m := VoxelMesher.new()
	for x in range(-40, 41):
		for z in range(-4, 72):
			var edge := -4 + int(round(sin(x * 0.37) * 1.2 + sin(x * 0.11) * 1.8))
			if z < edge:
				continue
			var top := 0 if z > edge + 1 else -1
			var c := GRASS if (x * 7 + z * 3) % 5 != 0 else GRASS_DARK
			m.add(Vector3i(x, top - 1, z), c)
			if z <= edge + 1:   # the cliff face below the edge
				for y in range(-28, top - 1):
					m.add(Vector3i(x, y, z), CLIFF.darkened(0.08 * float((x + y) % 3)))
	_vox(m, Vector3.ZERO)
	# Tufts that sway in the evening wind.
	for i in 70:
		var p := Vector3(_rng.randf_range(-8.0, 8.0), 0.0, _rng.randf_range(-0.4, 9.0))
		var tuft := _box(p + Vector3(0, 0.08, 0), Vector3(0.06, 0.16 + _rng.randf() * 0.14, 0.06), GRASS.lightened(0.15))
		_leaves.append(tuft)


## The sea far below, reflecting the sky, with dark islands on the horizon.
func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1c2f58")
	mat.metallic = 0.7
	mat.roughness = 0.07
	mi.material_override = mat
	mi.position = Vector3(0, -7.0, -300)
	add_child(mi)
	for isle in [[Vector3(-70, -7, -230), Vector3(60, 9, 24)], [Vector3(55, -7, -280), Vector3(90, 14, 30)], [Vector3(-10, -7, -380), Vector3(40, 6, 20)]]:
		_box(isle[0], isle[1], Color("4a2f4f")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A mango tree on the hill, with a string of paper lanterns glowing from a branch.
func _tree(at: Vector3) -> void:
	var m := VoxelMesher.new()
	for y in range(0, 14):
		for x in range(-1, 1):
			for z in range(-1, 1):
				m.add(Vector3i(x, y, z), Color("5b3a22").darkened(0.06 * float(y % 2)))
	for b in [Vector3i(1, 11, 0), Vector3i(2, 12, 0), Vector3i(3, 12, 0), Vector3i(4, 13, 0)]:
		m.add(b, Color("5b3a22"))
	_vox(m, at)
	for blob in [[Vector3(0, 4.2, 0), 1.9], [Vector3(1.3, 3.8, 0.4), 1.4], [Vector3(-1.1, 3.6, -0.3), 1.3], [Vector3(0.3, 5.0, -0.4), 1.2]]:
		var leaf := _sphere(at + blob[0], blob[1], Color("3f7a32"))
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_leaves.append(leaf)
	for i in 5:
		var p := at + Vector3(0.6 + i * 0.5, 2.6 - absf(i - 2.0) * 0.12, 0.1)
		var c := [Color("ff6b5a"), Color("ffd166"), Color("ff9ad5")][i % 3] as Color
		_sphere(p, 0.13, c, 2.2)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 0.5
		l.omni_range = 1.6
		l.position = p
		add_child(l)
		_warm.append(l)


## The two of them on the edge, legs over the drop, her head on his shoulder; Queenchie beside her.
func _couple() -> void:
	var him := _person("him", Vector3(-0.45, 0.0, -0.55))
	_her = _person("her", Vector3(0.35, 0.0, -0.55))
	_her.set_meta("long_hair", true)
	(_her.get_node("Torso") as Node3D).rotation.z = -0.12   # toward him (they face away from the camera)
	(him.get_node("Torso/ArmR") as Node3D).rotation = Vector3(-0.3, 0, -1.1)   # his arm round her
	# Through its script, not its class name: PetActor reads GameState, which tests (LoadingScreen's) lack.
	var r: Array = load("res://scripts/store/pet_actor.gd")._build("queenchie")
	var dog := Node3D.new()
	dog.position = Vector3(1.05, 0.0, -0.2)
	dog.rotation.y = PI - 0.4
	dog.add_child(r[0])
	add_child(dog)
	_dog_tail = r[1]
	# A soft warm rim from the sun's side so their outlines glow.
	var rim := OmniLight3D.new()
	rim.light_color = Color("ffb27a")
	rim.light_energy = 1.2
	rim.omni_range = 3.0
	rim.position = Vector3(0, 1.4, -2.0)
	add_child(rim)
	_warm.append(rim)


func _person(look: String, at: Vector3) -> Node3D:
	var p := CharacterBuilder.build(look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	p.position = at + Vector3(0, -0.06, 0)
	p.rotation.y = PI   # facing the sea, backs to the camera
	(p.get_node("LegL") as Node3D).rotation.x = -1.35
	(p.get_node("LegR") as Node3D).rotation.x = -1.25
	add_child(p)
	Cine.add_face(p, CharacterBuilder.LOOKS[look].skin)
	return p


## Paper sky lanterns rising slowly from below the cliff over the water.
func _sky_lanterns(n: int) -> void:
	for i in n:
		var p := Vector3(_rng.randf_range(-26.0, 26.0), _rng.randf_range(-6.0, 10.0), _rng.randf_range(-70.0, -12.0))
		var s := _sphere(p, 0.22 + _rng.randf() * 0.12, Color("ffb35a"), 3.0)
		s.scale = Vector3(1.0, 1.25, 1.0)
		_lanterns.append({"node": s, "speed": 0.25 + _rng.randf() * 0.35, "ph": _rng.randf() * TAU, "x": p.x})


## Birds crossing the low sun: a V of two thin wings that flap.
func _birds_make(n: int) -> void:
	for i in n:
		var b := Node3D.new()
		for side in [-1.0, 1.0]:
			var w := _box(Vector3(0.22 * side, 0, 0), Vector3(0.44, 0.03, 0.1), Color("1a1220"))
			remove_child(w)
			b.add_child(w)
		b.position = Vector3(-30.0 + i * 3.1, 9.0 + _rng.randf() * 4.0, -60.0 - i * 2.0)
		add_child(b)
		_birds.append({"node": b, "ph": _rng.randf() * TAU})


## Behind the camera (seen only at the turn): bare black trees along the far side of the hill.
func _hill_behind() -> void:
	var m := VoxelMesher.new()
	var bark := Color("120c10")
	for i in 9:   # in half-meter voxels (the root is scaled x2): x from -9 m to +9 m, 16-18 m out
		var x := int((-9.0 + i * 2.3) / 0.5)
		var z := int((16.0 + float(i % 3)) / 0.5)
		var h := 10 + (i * 5) % 7
		for y in range(0, h):
			m.add(Vector3i(x, y, z), bark)
		for k in 4:   # crooked bare branches
			m.add(Vector3i(x + (k % 2) * 2 - 1, h - k, z), bark)
			m.add(Vector3i(x + (k % 2) * 3 - 2, h - k + 1, z), bark)
	_vox(m, Vector3.ZERO).scale = Vector3.ONE * 2.0


## The creatures, hidden until the turn: arms out, lit red from below, eyes burning.
func _creatures() -> void:
	var stats: Dictionary = load("res://scripts/zombie.gd").STATS
	for d in MOBS:
		var r := FolkloreModels.build(str(d[0]))
		var n: Node3D = r.model
		n.position = d[1]
		n.rotation.y = PI   # toward the camera
		n.rotation.z = float(d[2])
		n.scale = Vector3.ONE * float(stats.get(str(d[0]), {}).get("scale", 1.0)) * 1.15
		if str(d[0]) in FolkloreModels.FLYING:
			r.arm_l.rotation.z = -0.6
			r.arm_r.rotation.z = 0.6
		else:
			r.arm_l.rotation.x = -1.35
			r.arm_r.rotation.x = -1.2
		n.visible = false
		add_child(n)
		_mobs.append({"node": n, "r": r, "base": d[1], "ph": _rng.randf() * TAU})
		var under := OmniLight3D.new()
		under.light_color = Color("ff1a12")
		under.light_energy = 3.2
		under.omni_range = 3.6
		under.position = (d[1] as Vector3) + Vector3(0, 0.2, -1.1)
		under.visible = false
		add_child(under)
		_mob_lights.append(under)


# ------------------------------------------------------------------ motion

func _animate(delta: float) -> void:
	for l in _lanterns:
		var n: Node3D = l.node
		n.position.y += float(l.speed) * delta
		n.position.x = float(l.x) + sin(_t * 0.4 + float(l.ph)) * 0.6
		if n.position.y > 26.0:
			n.position.y = -6.0
	for b in _birds:
		var n: Node3D = b.node
		n.position.x += delta * 1.6
		if n.position.x > 34.0:
			n.position.x = -34.0
		var flap := sin(_t * 7.0 + float(b.ph)) * 0.5
		(n.get_child(0) as Node3D).rotation.z = flap
		(n.get_child(1) as Node3D).rotation.z = -flap
	for i in _leaves.size():
		_leaves[i].rotation.z = sin(_t * 1.3 + i * 0.7) * (0.05 if i % 5 else 0.02)
	if _her:   # she breathes, and nestles closer now and then
		(_her.get_node("Torso") as Node3D).rotation.z = -0.12 - absf(sin(_t * 0.35)) * 0.05
	if _dog_tail:
		_dog_tail.rotation.y = sin(_t * 9.0) * 0.6
	if not scared:
		return
	_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 40.0) if _scare_t < 0.2 else (6.0 if absf(_scare_t - 0.55) < 0.04 else 0.0)
	for i in _mobs.size():
		var m: Dictionary = _mobs[i]
		var n: Node3D = m.node
		var base: Vector3 = m.base
		# A lurch toward the camera, the heads twitching, the flyer's wings beating.
		n.position = base + Vector3(0, 0, -minf(_scare_t * 1.1, 1.4))
		if str(MOBS[i][0]) in FolkloreModels.FLYING:
			n.position.y = base.y + sin(_t * 6.0) * 0.18
			m.r.arm_l.rotation.z = -0.6 + sin(_t * 14.0) * 0.5
			m.r.arm_r.rotation.z = 0.6 - sin(_t * 14.0) * 0.5
		(m.r.head as Node3D).rotation.z = sin(_t * 23.0 + float(m.ph)) * 0.12 * float(int(_t * 3.0 + i) % 2)
	for l in _mob_lights:
		l.light_energy = 2.6 + sin(_t * 31.0) * 0.6


# ------------------------------------------------------------------ helpers

func _vox(m: VoxelMesher, at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	for mesh in m.build_chunks(V, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root


func _box(pos: Vector3, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, glow)
	mi.position = pos
	add_child(mi)
	return mi


func _sphere(pos: Vector3, r: float, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = _mat(c, glow)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	return m
