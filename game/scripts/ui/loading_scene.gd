class_name LoadingScene
extends Node3D
## The loading screen's diorama (LoadingScreen renders it in its own world). Golden hour on a cliff over the
## sea: the couple sit on the edge with Queenchie, their legs over the drop, a mango tree with paper lanterns,
## sky lanterns rising over the water, birds crossing the sun. Then scare(): the sky bleeds red, lightning,
## the camera whips round, and the creatures are standing on the hill behind them (user: "by the end of the
## loading 3d scene it will show the other side which is the negative or the MOBS ... look scarier than ever
## ... that will caught off guard users while they were mesmerized by wholesome 3d view"). Last, lunge(): one
## Aswang, alone in the red, laughs and rushes its face into the lens (user: "a monster that will be pushing
## its scary face while laughing ... through the camera").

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

## The horde behind the hill (user: "more exposure to many mobs like other mobs the sigbin"), hidden until the
## turn, then marching down toward the store: [kind, position].
const HORDE := [
	["sigbin", Vector3(-5.2, 0.0, 15.0)], ["runner", Vector3(-3.6, 0.0, 17.5)], ["duwende", Vector3(-1.8, 0.0, 16.0)],
	["walker", Vector3(0.4, 0.0, 18.0)], ["santelmo", Vector3(-0.6, 1.8, 15.2)], ["sigbin", Vector3(2.4, 0.0, 16.4)],
	["walker", Vector3(4.0, 0.0, 19.0)], ["brute", Vector3(6.5, 0.0, 20.5)], ["runner", Vector3(5.2, 0.0, 16.8)],
	["duwende", Vector3(-6.4, 0.0, 19.2)], ["flyer", Vector3(3.0, 3.6, 19.5)], ["walker", Vector3(-4.4, 0.0, 21.0)],
	["sigbin", Vector3(7.4, 0.0, 17.6)], ["santelmo", Vector3(-7.6, 1.6, 17.0)], ["boss", Vector3(0.0, 0.0, 23.0)],
]
const HORDE_SPEED := 0.9
## The reveal's shots (seconds into it): the hill, then the horde marching past, then the horde coming down.
const REVEAL_CUTS := [1.7, 3.6]
## The sari-sari store on the hill behind the couple, its front (and serving window) toward the sea (-Z).
const STORE_AT := Vector3(5.6, 0.0, 3.6)
## The look seeds of the two suki at the store's window (random_look).
const SUKI := [11, 23]
## How far below its place the lunging face starts: it pops up into the frame, then rushes.
const POP_DROP := 1.3
const POP_SEC := 0.2

## Where the one that lunges stands (off to the side, out of every other shot) until lunge().
const LUNGE_AT := Vector3(30.0, 0.0, 10.0)
## How far from the lens its face starts, and how close it gets before the cut (metres).
const LUNGE_FROM := 3.4
const LUNGE_TO := 0.62

var cam: Camera3D
var scared := false
var _lunger := {}          # FolkloreModels rig of the one that lunges
var _lunge_t := -1.0       # seconds into lunge(), -1 before
var _lunge_head := Vector3.ZERO   # its head's centre where it stands (world)
var _jaw: Node3D
var _teeth_top: Node3D
var _teeth_bot: Node3D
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
var _horde: Array[Dictionary] = []
var _shot := 0          # the story shot (LoadingScreen.set_shot): one per story line
var _shot_t := 0.0      # seconds into it
var _rng := RandomNumberGenerator.new()


## Lines up, for the background worker, every model this screen builds that takes more than a few milliseconds
## (ShaderWarmup, at boot). Built in _ready they froze the menu for a quarter second on a PC, much longer on a
## phone, right after Play or Continue was tapped.
static func prebuild() -> void:
	ModelTemplates.queue("loading:cliff", _cliff_model)
	ModelTemplates.queue("loading:hill", _hill_model)
	for id in ["him", "her"]:
		CharacterBuilder.prebuild(id, CharacterBuilder.LOOKS[id])
	for k in SUKI:
		CharacterBuilder.prebuild("suki:%d" % k, CharacterBuilder.random_look(k))
	# Through its script, not its class name (see _couple).
	load("res://scripts/store/pet_actor.gd").prebuild("queenchie")
	for d in MOBS + HORDE + [["walker"]]:
		FolkloreModels.prebuild(str(d[0]))


func _ready() -> void:
	_rng.seed = 1714
	_environment()
	_cliff()
	_sea()
	_tree(Vector3(-6.8, 0, -0.3))
	_couple()
	_sky_lanterns(16)
	_birds_make(6)
	_hill_behind()
	_store_on_hill()
	_creatures()
	_horde_make()
	_lunger_make()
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
	if _lunge_t >= 0.0:
		_lunge_t += delta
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
	for h in _horde:
		(h.node as Node3D).visible = true
	for l in _mob_lights:
		l.visible = true
	_flash.light_energy = 3.0


## The story shot to show: `i` (0..4, one per story line) at `u` seconds into it.
func set_shot(i: int, u: float) -> void:
	_shot = i
	_shot_t = u


## The end: the camera cuts to the lone Aswang, which laughs and rushes the lens (LoadingScreen cuts to black).
func lunge() -> void:
	if _lunge_t >= 0.0:
		return
	_lunge_t = 0.0
	(_lunger.model as Node3D).visible = true
	cam.fov = 58.0
	cam.near = 0.02


# ------------------------------------------------------------------ camera

func _place_camera() -> void:
	if cam == null:
		return
	if _lunge_t >= 0.0:
		# Square on to its face, the frame shaking harder as it comes.
		var p := clampf(_lunge_t / LoadingScreen.LUNGE_SEC, 0.0, 1.0)
		var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * (0.006 + p * p * 0.03)
		cam.position = _lunge_head + Vector3(0, 0, -LUNGE_FROM) + shake
		cam.look_at(_lunge_head + shake * 0.3)
		return
	if not scared:
		_story_camera(_shot, _shot_t)
		return
	if _scare_t >= float(REVEAL_CUTS[1]):
		# Over the store's roof, up the hill: the whole horde pouring down toward it.
		var u := _scare_t - float(REVEAL_CUTS[1])
		cam.position = STORE_AT + Vector3(1.2, 5.2 + u * 0.35, -2.6 - u * 0.5)
		cam.look_at(Vector3(-0.5, 0.6, 14.0 - u * HORDE_SPEED))
		return
	if _scare_t >= float(REVEAL_CUTS[0]):
		# Low on the hillside, tracking past the marching ranks: a sigbin right by the lens first.
		var v := (_scare_t - float(REVEAL_CUTS[0])) / (float(REVEAL_CUTS[1]) - float(REVEAL_CUTS[0]))
		var z := lerpf(15.5, 18.5, v) - _scare_t * HORDE_SPEED
		cam.position = Vector3(-7.8, 0.55, z)
		cam.look_at(Vector3(0.0, 1.1, z + 2.2))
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


## The five story shots, one per line (user: "add other scenes for more stories to tell not add more
## dialogue"). `u`: seconds into the shot.
func _story_camera(shot: int, u: float) -> void:
	match shot:
		0:   # "On a hill above the sea ... a little sari-sari store": from over the water, rising, the hill and its store
			cam.position = Vector3(-3.0 + u * 0.3, 3.2 + u * 0.22, -13.5 + u * 0.25)
			cam.look_at(Vector3(2.2, 0.9, 3.0))
		1:   # "We keep it together": the couple and Queenchie side on, the sun beyond, easing in
			# 4.5 m out: closer, her hair filled the frame and their heads were cut off.
			cam.position = Vector3(4.6 - u * 0.12, 1.15, -2.5)
			cam.look_at(Vector3(0.2, 0.7, -0.8))
		2:   # "the neighbors come by": the store's window, suki at the counter, the two of them inside
			# High three-quarter, over the suki's heads (the voxel people stand ~2.5 m): at eye level their heads
			# hid the window.
			cam.position = STORE_AT + Vector3(4.4 - u * 0.15, 3.6, -6.2)
			cam.look_at(STORE_AT + Vector3(-0.1, 1.4, -1.5))
		3:   # "the two of us climb up here to watch the sun set": from up the hill behind them, a slow dolly
			var k := minf(u / 7.0, 1.0)
			cam.position = Vector3(sin(u * 0.12) * 0.7 + 0.6, 2.8 - k * 0.4, 7.5 - ease(k, 0.6) * 2.0)
			cam.look_at(Vector3(-0.2, 0.0, -12.0))
		_:   # "a small life ... worth keeping": pulling back and up, the lanterns rising past
			var k := minf(u / 6.0, 1.0)
			cam.position = Vector3(0.8, 2.2 + ease(k, 0.7) * 5.5, 5.0 + ease(k, 0.7) * 7.0)
			cam.look_at(Vector3(0.0, 0.0, -18.0))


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
	add_child(ModelTemplates.copy_of("loading:cliff", _cliff_model, "root").root)
	# Tufts that sway in the evening wind.
	for i in 70:
		var p := Vector3(_rng.randf_range(-8.0, 8.0), 0.0, _rng.randf_range(-0.4, 9.0))
		var tuft := _box(p + Vector3(0, 0.05, 0), Vector3(0.14, 0.08 + _rng.randf() * 0.08, 0.14), GRASS.lightened(0.1))
		_leaves.append(tuft)


static func _cliff_model() -> Dictionary:
	var m := VoxelMesher.new()
	for x in range(-40, 41):
		for z in range(-4, 72):
			# A ragged edge, straight and level where the two of them sit (|x| <= 10).
			var seat := absi(x) <= 10
			var edge := -4 if seat else -4 + int(round(sin(x * 0.37) * 1.2 + sin(x * 0.11) * 1.8))
			if z < edge:
				continue
			var top := 0 if (z > edge + 1 or seat) else -1
			var c := GRASS if (x * 7 + z * 3) % 5 != 0 else GRASS_DARK
			m.add(Vector3i(x, top - 1, z), c)
			if z <= edge + 1:   # the cliff face below the edge
				for y in range(-28, top - 1):
					m.add(Vector3i(x, y, z), CLIFF.darkened(0.08 * float((x + y) % 3)))
	return {"root": _vox_model(m)}


## The sea far below, reflecting the sky, with dark islands on the horizon.
func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1c2f58")
	# Low specular: the low sun's highlight on shiny water bloomed into a white pillar over the couple.
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.roughness = 0.4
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
		_sphere(p, 0.11, c, 1.1)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 0.35
		l.omni_range = 1.6
		l.position = p
		add_child(l)
		_warm.append(l)


## The two of them on the edge, legs over the drop, her head on his shoulder; Queenchie beside her.
func _couple() -> void:
	var him := _person("him", Vector3(-0.45, 0.0, -0.9))
	_her = _person("her", Vector3(0.35, 0.0, -0.9))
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
	# A soft fill on their backs from the hill, so they read as two people, not black shapes.
	var fill := OmniLight3D.new()
	fill.light_color = Color("ffc9a0")
	fill.light_energy = 0.9
	fill.omni_range = 4.0
	fill.position = Vector3(0.4, 1.8, 1.4)
	add_child(fill)
	_warm.append(fill)


func _person(look: String, at: Vector3) -> Node3D:
	var p := CharacterBuilder.build(look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	# Sitting on the edge: the hips (7 voxels up the model) on the grass, the legs hanging over the drop.
	p.position = at + Vector3(0, -7.0 * CharacterBuilder.V, 0)
	p.rotation.y = PI   # facing the sea, backs to the camera
	(p.get_node("LegL") as Node3D).rotation.x = -0.65
	(p.get_node("LegR") as Node3D).rotation.x = -0.45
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
	var hill: Node3D = ModelTemplates.copy_of("loading:hill", _hill_model, "root").root
	hill.scale = Vector3.ONE * 2.0   # half-meter voxels
	add_child(hill)


static func _hill_model() -> Dictionary:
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
	return {"root": _vox_model(m)}


## The store on the hill: walls round a lit room, the serving window toward the sea with its counter and a
## striped awning, shelves of goods inside, "him" at the shelves and "her" at the window, two suki outside.
func _store_on_hill() -> void:
	var b := STORE_AT
	var wall := Color("efe3c8")
	var wood := Color("7a5134")
	for part in [[Vector3(0, 1.3, 1.27), Vector3(3.4, 2.6, 0.06)], [Vector3(-1.67, 1.3, 0), Vector3(0.06, 2.6, 2.6)],
			[Vector3(1.67, 1.3, 0), Vector3(0.06, 2.6, 2.6)], [Vector3(0, 0.42, -1.27), Vector3(3.4, 0.84, 0.06)],
			[Vector3(0, 2.2, -1.27), Vector3(3.4, 0.8, 0.06)], [Vector3(-1.45, 1.32, -1.27), Vector3(0.5, 0.96, 0.06)],
			[Vector3(1.45, 1.32, -1.27), Vector3(0.5, 0.96, 0.06)]]:
		_box(b + part[0], part[1], wall)
	_box(b + Vector3(0, 0.02, 0), Vector3(3.4, 0.04, 2.6), Color("b89a72"))   # floor
	var roof := _box(b + Vector3(0, 2.7, 0.05), Vector3(3.9, 0.16, 3.1), Color("b5452f"))
	roof.rotation.x = -0.08
	_box(b + Vector3(0, 0.88, -1.4), Vector3(2.6, 0.06, 0.32), wood)   # the counter
	for i in 7:   # the awning: red and white stripes, tilted out over the window
		var s := _box(b + Vector3(-1.5 + i * 0.5, 1.98, -1.72), Vector3(0.5, 0.05, 0.95), Color("d8352f") if i % 2 == 0 else Color("f4efe6"))
		s.rotation.x = 0.32
	for y in [0.9, 1.35, 1.8]:   # shelves of goods along the back wall
		_box(b + Vector3(0, y, 1.08), Vector3(2.9, 0.04, 0.3), wood)
		for k in 11:
			var c: Color = [Color("ff6b5a"), Color("ffd166"), Color("5fb0ff"), Color("7ee081"), Color("ff9ad5"), Color("f29b5b")][(k + int(y * 10)) % 6]
			_box(b + Vector3(-1.3 + k * 0.26, y + 0.1, 1.06), Vector3(0.16, 0.18, 0.14), c)
	var bulb := _sphere(b + Vector3(0, 2.25, 0), 0.08, Color("ffd9a0"), 4.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffcf8a")
	lamp.light_energy = 1.8
	lamp.omni_range = 4.5
	lamp.position = b + Vector3(0, 2.0, -0.2)
	add_child(lamp)
	_warm.append(lamp)
	var board := Label3D.new()
	board.text = "SARI-SARI STORE"
	board.font_size = 56
	board.pixel_size = 0.0055
	board.outline_size = 10
	board.modulate = Color("ffd166")
	board.outline_modulate = Color("3a1c12")
	board.position = b + Vector3(0, 2.32, -1.31)
	board.rotation.y = PI   # reads from the sea side
	add_child(board)
	_standing("her", CharacterBuilder.LOOKS["her"], b + Vector3(0.3, 0, -0.75), PI)    # at the window, facing out
	_standing("him", CharacterBuilder.LOOKS["him"], b + Vector3(-0.9, 0, 0.55), 0.0)   # at the shelves
	_standing("suki:%d" % SUKI[0], CharacterBuilder.random_look(SUKI[0]), b + Vector3(-0.45, 0, -2.0), 0.0)   # at the counter
	_standing("suki:%d" % SUKI[1], CharacterBuilder.random_look(SUKI[1]), b + Vector3(0.75, 0, -2.45), -0.25)


func _standing(key: String, look: Dictionary, at: Vector3, yaw: float) -> Node3D:
	var p := CharacterBuilder.build_kept(key, look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	p.position = at
	p.rotation.y = yaw
	add_child(p)
	Cine.add_face(p, look.skin)
	return p


## The horde: hidden until the turn, then marching down the hill (arms out, heads twitching, red eyes).
func _horde_make() -> void:
	var stats: Dictionary = load("res://scripts/zombie.gd").STATS
	for i in HORDE.size():
		var d: Array = HORDE[i]
		var r := FolkloreModels.build(str(d[0]))
		var n: Node3D = r.model
		n.position = d[1]
		n.rotation.y = PI + _rng.randf_range(-0.25, 0.25)   # down the hill, toward the store
		n.scale = Vector3.ONE * float(stats.get(str(d[0]), {}).get("scale", 1.0)) * 1.1
		n.visible = false
		add_child(n)
		if not str(d[0]) in FolkloreModels.FLYING:
			r.arm_l.rotation.x = -1.3
			r.arm_r.rotation.x = -1.15
		_horde.append({"node": n, "r": r, "base": d[1], "ph": _rng.randf() * TAU, "fly": str(d[0]) in FolkloreModels.FLYING})
		if i % 5 == 0:   # a few red glows among them (not one per creature: the loading screen stays light)
			var glow := OmniLight3D.new()
			glow.light_color = Color("ff2418")
			glow.light_energy = 2.4
			glow.omni_range = 5.0
			glow.position = Vector3(0, 0.4, -1.0)
			glow.visible = true
			n.add_child(glow)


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


## The one that lunges: an Aswang, bigger, with a face made to be seen up close (burning eyes, a mouth that
## gapes on every laugh, teeth), lit red from under the chin and cold from above. Hidden until lunge().
func _lunger_make() -> void:
	var r := FolkloreModels.build("walker")
	var n: Node3D = r.model
	n.position = LUNGE_AT
	n.rotation.y = PI   # its face toward -Z, where the camera will be
	n.scale = Vector3.ONE * 1.2
	n.visible = false
	add_child(n)
	r.arm_l.rotation.x = -1.55
	r.arm_r.rotation.x = -1.45
	var head: Node3D = r.head
	var z := 5.7 * FolkloreModels.V   # just in front of its face
	for x in [-0.11, 0.11]:
		_part(head, Vector3(x, 0.335, z - 0.006), Vector3(0.17, 0.1, 0.02), Color("050003"))   # sunken sockets
		_part(head, Vector3(x, 0.34, z), Vector3(0.09, 0.04, 0.02), Color("ff2a1a"), 6.0)
	# The mouth is a hole: unlit black, so no light makes it a red box.
	_jaw = _part(head, Vector3(0, 0.13, z), Vector3(0.36, 1.0, 0.02), Color.BLACK)
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Color("070002")
	(_jaw as MeshInstance3D).material_override = hole
	_teeth_top = Node3D.new()
	_teeth_bot = Node3D.new()
	head.add_child(_teeth_top)
	head.add_child(_teeth_bot)
	for i in 5:
		var x := -0.14 + i * 0.07
		_part(_teeth_top, Vector3(x, 0, z + 0.012), Vector3(0.035, 0.05 + 0.02 * float(i % 2), 0.015), Color("efe6d2"), 0.35)
		if i < 4:
			_part(_teeth_bot, Vector3(x + 0.035, 0, z + 0.012), Vector3(0.035, 0.04, 0.015), Color("e2d6bd"), 0.3)
	var under := OmniLight3D.new()
	under.light_color = Color("ff1a12")
	under.light_energy = 1.5
	under.omni_range = 1.4
	under.position = Vector3(0, -0.55, 0.45)   # from under the chin: the brow and sockets fall into shadow
	head.add_child(under)
	var cold := OmniLight3D.new()
	cold.light_color = Color("8fa8ff")
	cold.light_energy = 1.0
	cold.omni_range = 2.4
	cold.position = Vector3(0, 0.9, -0.3)
	head.add_child(cold)
	_lunger = r
	_lunge_head = head.global_position + Vector3(0, 4.5 * FolkloreModels.V * 1.2, 0)


## A box on `parent` (a part of a rig) at `pos` in its space.
func _part(parent: Node3D, pos: Vector3, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := _box(pos, size, c, glow)
	remove_child(mi)
	parent.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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
	_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 20.0) if _scare_t < 0.2 else (3.5 if absf(_scare_t - 0.55) < 0.04 else 0.0)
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
	for h in _horde:   # marching down the hill, the walkers' legs swinging, the flyers bobbing
		var n: Node3D = h.node
		var base: Vector3 = h.base
		var ph: float = h.ph
		n.position = base + Vector3(0, 0, -_scare_t * HORDE_SPEED)
		if h.fly:
			n.position.y = base.y + sin(_t * 5.0 + ph) * 0.2
			h.r.arm_l.rotation.z = -0.6 + sin(_t * 14.0 + ph) * 0.5
			h.r.arm_r.rotation.z = 0.6 - sin(_t * 14.0 + ph) * 0.5
		else:
			var stride := sin(_t * 7.0 + ph)
			h.r.leg_l.rotation.x = stride * 0.55
			h.r.leg_r.rotation.x = -stride * 0.55
			n.position.y = absf(stride) * 0.05
		(h.r.head as Node3D).rotation.z = sin(_t * 19.0 + ph) * 0.1 * float(int(_t * 2.5 + ph) % 2)
	if _lunge_t >= 0.0:
		_animate_lunge()


## It laughs (head thrown back in jerks, the mouth gaping, shoulders bobbing), creeps a step, then rushes:
## slow, then faster and faster into the lens.
func _animate_lunge() -> void:
	var p := clampf(_lunge_t / LoadingScreen.LUNGE_SEC, 0.0, 1.0)
	var n: Node3D = _lunger.model
	var ha := absf(sin(_lunge_t * 15.0))   # one "ha" per half cycle
	# It pops up from below the frame first (user: "then the aswang pops up and jumpscares through the camera").
	var pop := 1.0 - ease(clampf(_lunge_t / POP_SEC, 0.0, 1.0), 0.35)
	n.position = LUNGE_AT + Vector3(0, ha * 0.05 - POP_DROP * pop, -(LUNGE_FROM - LUNGE_TO) * pow(p, 2.4))
	(_lunger.head as Node3D).rotation.x = -0.28 * ha * (1.0 - p * 0.6)
	(_lunger.head as Node3D).rotation.z = sin(_lunge_t * 9.0) * 0.08
	(_lunger.body as Node3D).rotation.x = 0.08 + sin(_lunge_t * 15.0) * 0.03   # hunched, shaking with it
	_lunger.arm_l.rotation.x = -1.55 + sin(_lunge_t * 15.0) * 0.12
	_lunger.arm_r.rotation.x = -1.45 - sin(_lunge_t * 15.0) * 0.12
	var open := 0.07 + 0.15 * ha
	_jaw.scale.y = open
	_teeth_top.position.y = 0.13 + open * 0.5 - 0.022
	_teeth_bot.position.y = 0.13 - open * 0.5 + 0.018


# ------------------------------------------------------------------ helpers

## A voxel model's chunks under one root that is not in any tree yet (a template: built on the worker).
static func _vox_model(m: VoxelMesher) -> Node3D:
	var root := Node3D.new()
	for mesh in m.build_chunks(V, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root


func _vox(m: VoxelMesher, at: Vector3) -> Node3D:
	var root := _vox_model(m)
	root.position = at
	add_child(root)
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
