class_name TitleScene
extends Node3D
## The start screen's own 3D diorama, rendered in its own world (TitleBackdrop's SubViewport) and only
## while the title is up: the little sari-sari store at night, warm light spilling from its window and
## string lights along the eaves, the two of them sitting close on the bench out front with the pets at
## their feet, a streetlight, fireflies, a big moon and a sky full of stars, and in the dark tree line
## pairs of red eyes that blink now and then (the thrill under the cozy). The camera drifts slowly.

const V := 0.25   # diorama voxel (m)
const WALL := Color("3f7d6b")
const WALL_DARK := Color("2f6153")
const ROOF := Color("a8432f")
const ROOF_DARK := Color("7e3022")
const WOOD := Color("8a5a32")
const WARM := Color("ffcf7a")
const STRING_COLORS := [Color("ff6b8a"), Color("ffd166"), Color("7ee0ff"), Color("9dff8a"), Color("ffffff")]

var cam: Camera3D
var her: Node3D
var him: Node3D
var _t := 0.0
var _intro := 1.0          # 1 -> 0: the opening glide down from the sky
var _fireflies: Array[Dictionary] = []
var _eyes: Array[Dictionary] = []
var _bulbs: Array[MeshInstance3D] = []
var _pets: Array[Dictionary] = []
var _window_light: OmniLight3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2512
	_environment()
	_ground()
	_store()
	_bench_and_people()
	_pets_out_front()
	_streetlight(Vector3(-4.6, 0, 3.4))
	_trees()
	_sky_things()
	_fireflies_make(34)
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.current = true
	cam.near = 0.1
	cam.far = 400.0
	add_child(cam)
	_place_camera(0.0)


## Replay the opening glide (the camera comes down out of the stars to the store).
func intro() -> void:
	_intro = 1.0


func _process(delta: float) -> void:
	_t += delta
	_intro = move_toward(_intro, 0.0, delta / 4.5)
	_place_camera(_t)
	_animate(delta)


# ------------------------------------------------------------------ camera

func _place_camera(t: float) -> void:
	if cam == null:
		return
	# A slow arc in front of the store and a gentle rise and fall, looking at the two on the bench.
	var a := 0.42 + sin(t * 0.045) * 0.28
	var r := 9.2 + sin(t * 0.06) * 0.9
	var subject := Vector3(-0.3, 1.25, 2.2)
	var from := subject + Vector3(sin(a) * r, 1.15 + sin(t * 0.07) * 0.25, cos(a) * r)
	# Aim left of the store so it sits right of center, clear of the menu panel on the left.
	var fwd := (subject - from).normalized()
	var look := subject - fwd.cross(Vector3.UP).normalized() * 2.4
	var k := ease(_intro, 2.2)   # the opening: from high in the stars, down and in
	from += Vector3(0, 14.0, 10.0) * k
	look += Vector3(0, 9.0, -6.0) * k
	cam.global_transform = Transform3D(Basis.looking_at(look - from, Vector3.UP), from)


# ------------------------------------------------------------------ world

func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("0c0b22")
	mat.sky_horizon_color = Color("5a2d5e")
	mat.ground_horizon_color = Color("2a1a3a")
	mat.ground_bottom_color = Color("08060f")
	mat.sky_curve = 0.18
	mat.sun_angle_max = 0.0
	mat.sky_energy_multiplier = 0.9
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("39407a")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color("3a2a5a")
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	GraphicsQuality.apply_env(env, GraphicsQuality.current(), true)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("aab8ff")
	moon.light_energy = 0.45
	moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-140), 0)
	add_child(moon)


func _ground() -> void:
	_box(Vector3(0, -0.05, 0), Vector3(120, 0.1, 120), Color("1f3a2a"))
	_box(Vector3(0, -0.02, 3.2), Vector3(9.0, 0.06, 4.6), Color("6b5a44"))   # packed-dirt yard
	_box(Vector3(0, -0.01, 8.2), Vector3(60, 0.06, 3.4), Color("34353c"))    # the barangay road
	for x in range(-28, 30, 4):
		_box(Vector3(x, 0.03, 8.2), Vector3(1.6, 0.02, 0.14), Color("c9c2a8"))
	for i in 60:   # grass tufts catching the light
		var p := Vector3(_rng.randf_range(-12, 12), 0.12, _rng.randf_range(-6, 14))
		if absf(p.x) < 4.8 and p.z > 0.6 and p.z < 5.6 or absf(p.z - 8.2) < 2.0:
			continue
		_box(p, Vector3(0.12, 0.24, 0.12), Color("2f5a3a").lerp(Color("4f8a4a"), _rng.randf()))


## The store: a little concrete-and-wood sari-sari store with a red tin roof, the wide window with its
## wire grille and counter, shelves of bright goods inside lit warm, a sign, string lights on the eaves.
func _store() -> void:
	var m := VoxelMesher.new()
	# walls 20 x 11 x 14 voxels (5 x 2.75 x 3.5 m), front at z = +7
	for x in range(-10, 10):
		for y in range(0, 11):
			for z in range(-7, 7):
				var edge := x == -10 or x == 9 or z == -7 or z == 6
				if not edge:
					continue
				var window := z == 6 and x >= -7 and x <= 5 and y >= 4 and y <= 8
				var door := z == 6 and x >= 7 and x <= 8 and y <= 8
				if window or door:
					continue
				m.add(Vector3i(x, y, z), WALL_DARK if y < 2 else WALL)
	# Close the walls up to the sloping roof (gables), or the sky shows through under the eaves.
	for x in range(-10, 10):
		for z in range(-7, 7):
			if not (x == -10 or x == 9 or z == -7 or z == 6):
				continue
			for y in range(11, _roof_y(z)):
				m.add(Vector3i(x, y, z), WALL)
	for x in range(-8, 7):   # counter ledge under the window
		m.add(Vector3i(x, 3, 7), WOOD)
	# the roof: tin sloping down to the front, over-hanging, ridged
	for x in range(-12, 12):
		for z in range(-9, 10):
			m.add(Vector3i(x, _roof_y(z), z), ROOF if posmod(x, 2) == 0 else ROOF_DARK)
	for x in range(7, 9):   # a wooden door
		for y in range(0, 9):
			m.add(Vector3i(x, y, 6), WOOD.darkened(0.2))
	_vox(m, Vector3.ZERO)
	# inside: shelves with goods, bright under the bulb
	var shelf := VoxelMesher.new()
	for y in [5, 7, 9]:
		for x in range(-8, 8):
			shelf.add(Vector3i(x, y, -5), WOOD)
			if _rng.randf() < 0.85:
				shelf.add(Vector3i(x, y + 1, -5), Color.from_hsv(_rng.randf(), 0.65, 0.95))
	for x in range(-9, 9):   # the inside back wall, lit
		for y in range(0, 11):
			shelf.add(Vector3i(x, y, -6), Color("e8d9b8"))
	_vox(shelf, Vector3.ZERO)
	for i in 6:   # jars and candy on the counter
		_box(Vector3(-1.6 + i * 0.55, 1.0, 1.78), Vector3(0.18, 0.26, 0.18), Color.from_hsv(float(i) / 6.0, 0.5, 1.0), 0.4)
	for i in 9:   # the wire grille: thin bars across the window
		var bar := _box(Vector3(-1.75 + i * 0.4, 1.62, 1.79), Vector3(0.025, 1.25, 0.025), Color("2b2b30"))
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_window_light = OmniLight3D.new()
	_window_light.light_color = WARM
	_window_light.light_energy = 2.6
	_window_light.omni_range = 7.5
	_window_light.position = Vector3(-0.3, 2.0, 0.6)
	_window_light.shadow_enabled = true
	add_child(_window_light)
	var bulb := _box(Vector3(-0.3, 2.3, 0.2), Vector3(0.14, 0.18, 0.14), Color("fff2c8"), 5.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the sign
	_box(Vector3(-0.4, 2.62, 1.86), Vector3(3.6, 0.42, 0.08), Color("c8352b"))
	var sign := Label3D.new()
	sign.text = "SARI-SARI STORE"
	sign.font_size = 64
	sign.pixel_size = 0.0042
	sign.outline_size = 0
	sign.modulate = Color("fff4d6")
	sign.position = Vector3(-0.4, 2.62, 1.91)
	add_child(sign)
	# string lights sagging along the eaves
	for i in 26:
		var k := float(i) / 25.0
		var x := lerpf(-3.0, 2.6, k)
		var y := 3.32 - sin(fmod(k * 4.0, 1.0) * PI) * 0.18
		var b := _sphere(Vector3(x, y, 2.45), 0.05, STRING_COLORS[i % STRING_COLORS.size()], 4.0)
		_bulbs.append(b)
	_wire(Vector3(-3.0, 3.34, 2.45), Vector3(2.6, 3.34, 2.45))


func _bench_and_people() -> void:
	var b := VoxelMesher.new()
	for x in range(-6, 6):
		b.add(Vector3i(x, 1, 0), WOOD)
		b.add(Vector3i(x, 1, 1), WOOD.lightened(0.1))
		b.add(Vector3i(x, 3, -1), WOOD)   # backrest
	for x in [-6, 5]:
		b.add(Vector3i(x, 0, 0), WOOD.darkened(0.3))
		b.add(Vector3i(x, 0, 1), WOOD.darkened(0.3))
		b.add(Vector3i(x, 2, -1), WOOD.darkened(0.3))
	var bench := Node3D.new()
	bench.position = Vector3(-0.2, 0, 2.55)
	add_child(bench)
	for mesh in b.build_chunks(0.18, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		bench.add_child(mi)
	him = _person("him", Vector3(-0.85, 0.0, 2.62))
	her = _person("her", Vector3(0.2, 0.0, 2.62))
	her.set_meta("long_hair", true)
	# her head rests toward his shoulder; his arm behind her
	(her.get_node("Torso") as Node3D).rotation.z = 0.08
	(him.get_node("Torso/ArmR") as Node3D).rotation = Vector3(-0.3, 0, 1.2)
	# A soft warm fill from the store front so their faces read against the night.
	var fill := OmniLight3D.new()
	fill.light_color = Color("ffc88a")
	fill.light_energy = 1.4
	fill.omni_range = 3.2
	fill.position = Vector3(-0.3, 1.9, 3.9)
	add_child(fill)


func _person(look: String, at: Vector3) -> Node3D:
	var p := CharacterBuilder.build(look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	p.position = at + Vector3(0, -0.06, 0)
	(p.get_node("LegL") as Node3D).rotation.x = -1.45
	(p.get_node("LegR") as Node3D).rotation.x = -1.45
	add_child(p)
	Cine.add_face(p, CharacterBuilder.LOOKS[look].skin)
	return p


func _pets_out_front() -> void:
	var spots := {"queenchie": [Vector3(0.9, 0, 3.6), -0.5], "dog": [Vector3(-1.6, 0, 3.7), 0.4],
		"cat": [Vector3(1.7, 0, 2.7), -0.9], "chick": [Vector3(-0.5, 0, 4.1), 0.2]}
	for kind in spots:
		var r: Array = PetActor._build(kind)
		var n := Node3D.new()
		n.position = spots[kind][0]
		n.rotation.y = spots[kind][1]
		n.add_child(r[0])
		add_child(n)
		_pets.append({"node": n, "tail": r[1], "head": r[2] if r.size() > 2 else null, "ph": _rng.randf() * TAU})


func _streetlight(at: Vector3) -> void:
	_box(at + Vector3(0, 2.0, 0), Vector3(0.14, 4.0, 0.14), Color("3a3d44"))
	_box(at + Vector3(0.45, 3.95, 0), Vector3(1.0, 0.1, 0.12), Color("3a3d44"))
	_box(at + Vector3(0.9, 3.85, 0), Vector3(0.36, 0.12, 0.26), Color("fff0c0"), 6.0)
	var l := SpotLight3D.new()
	l.light_color = Color("ffd9a0")
	l.light_energy = 3.0
	l.spot_range = 7.0
	l.spot_angle = 42.0
	l.position = at + Vector3(0.9, 3.75, 0)
	l.rotation.x = -PI * 0.5
	add_child(l)


## Dark trees all around the clearing, with eyes among them.
func _trees() -> void:
	for i in 46:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(11.0, 26.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r - 4.0)
		if p.z > 5.0 and absf(p.x) < 14.0:   # keep the view over the road open
			continue
		var h := _rng.randf_range(3.0, 6.5)
		_box(p + Vector3(0, h * 0.5, 0), Vector3(0.4, h, 0.4), Color("1c1410"))
		var crown := _rng.randf_range(1.8, 3.2)
		for j in 3:
			_box(p + Vector3(_rng.randf_range(-0.6, 0.6), h + j * 0.7 - 0.4, _rng.randf_range(-0.6, 0.6)), Vector3.ONE * crown * (1.0 - j * 0.2), Color("12261c").lerp(Color("1b3326"), _rng.randf()))
	for i in 7:   # red eyes in the tree line
		var a2 := lerpf(-2.6, -0.5, float(i) / 6.0) + _rng.randf_range(-0.1, 0.1)
		var r2 := _rng.randf_range(12.0, 18.0)
		var c := Vector3(cos(a2) * r2, _rng.randf_range(0.8, 2.2), sin(a2) * r2 - 4.0)
		var face := (Vector3(0, c.y, 2) - c).normalized()
		var side := face.cross(Vector3.UP).normalized() * 0.11
		var e1 := _sphere(c + side, 0.045, Color("ff2a2a"), 6.0)
		var e2 := _sphere(c - side, 0.045, Color("ff2a2a"), 6.0)
		_eyes.append({"a": e1, "b": e2, "next": _rng.randf_range(1.0, 6.0), "open": true})


func _sky_things() -> void:
	var moon_at := Vector3(-12, 30, -125)   # up and right of the store, in frame
	_sphere(moon_at, 9.0, Color("fff6dc"), 2.2)
	var halo := _sphere(moon_at + Vector3(0, 0, -1), 15.0, Color(1.0, 0.95, 0.85, 0.12), 0.6)
	(halo.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 220:   # stars on a dome
		var a := _rng.randf() * TAU
		var e := _rng.randf_range(0.12, 1.3)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 180.0
		var s := _sphere(d, _rng.randf_range(0.25, 0.6), Color("fff8e8"), _rng.randf_range(1.5, 4.0))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _fireflies_make(n: int) -> void:
	for i in n:
		var home := Vector3(_rng.randf_range(-7, 7), _rng.randf_range(0.3, 2.4), _rng.randf_range(-2, 7))
		var f := _sphere(home, 0.035, Color("e8ff8a"), 8.0)
		_fireflies.append({"node": f, "home": home, "ph": _rng.randf() * TAU, "sp": _rng.randf_range(0.3, 0.8)})


# ------------------------------------------------------------------ life

func _animate(delta: float) -> void:
	for f in _fireflies:
		var ph := float(f.ph) + _t * float(f.sp)
		var n: MeshInstance3D = f.node
		n.position = (f.home as Vector3) + Vector3(sin(ph) * 0.7, sin(ph * 1.7) * 0.3, cos(ph * 0.8) * 0.6)
		n.visible = sin(ph * 2.3) > -0.55   # they blink
	for i in _bulbs.size():   # string lights twinkle softly
		var mat := _bulbs[i].material_override as StandardMaterial3D
		mat.emission_energy_multiplier = 3.2 + sin(_t * 2.0 + i * 1.3) * 1.2
	_window_light.light_energy = 2.6 + sin(_t * 7.0) * 0.05 + sin(_t * 1.3) * 0.08
	for e in _eyes:   # eyes blink, and now and then close for a while
		e.next = float(e.next) - delta
		if float(e.next) <= 0.0:
			e.open = not bool(e.open)
			e.next = _rng.randf_range(0.12, 0.25) if not bool(e.open) else _rng.randf_range(2.0, 7.0)
			(e.a as Node3D).visible = e.open
			(e.b as Node3D).visible = e.open
	for p in _pets:
		var ph := float(p.ph) + _t
		if p.tail:
			(p.tail as Node3D).rotation.y = sin(ph * 9.0) * 0.5
		if p.head:
			(p.head as Node3D).rotation.y = sin(ph * 0.4) * 0.5
	# the two of them: now and then they look at each other, blink, he says something and she laughs
	var look := pow(maxf(0.0, sin(_t * 0.35)), 3.0)
	Cine.head_toward(her, Cine.head_point(him), 0.6 * look)
	Cine.head_toward(him, Cine.head_point(her), 0.7 * look)
	var talk_t := fmod(_t, 9.0)
	Cine.animate_face(him, talk_t > 3.0 and talk_t < 5.0, talk_t - 3.0, delta)
	Cine.animate_face(her, talk_t > 5.6 and talk_t < 7.0, talk_t - 5.6, delta)


# ------------------------------------------------------------------ helpers

## The roof's voxel height over row `z` (it slopes down toward the front).
static func _roof_y(z: int) -> int:
	return 12 + int((9 - z) * 0.35)


func _vox(m: VoxelMesher, at: Vector3) -> void:
	for mesh in m.build_chunks(V, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = at
		add_child(mi)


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


func _wire(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var mi := _box(mid, Vector3(a.distance_to(b), 0.015, 0.015), Color("1a1a1e"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	return m
