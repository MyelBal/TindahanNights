class_name BossIntroStage
extends Node3D
## An act boss's entrance (6.5 s): a black forest clearing, the creature at the scale it walks the game at, lit only by
## its own light until the lightning shows it. Low camera at its feet, a crane up its body, then square on its head as
## it snaps toward the lens. One stage for all six act bosses; only the creature, its light and the words differ.

var cam: Camera3D
var type := ""
var _model: Node3D
var _parts: Dictionary
var _scale := 1.0
var _own_light: OmniLight3D
var _flash: DirectionalLight3D
var _env: Environment
var _trees: Node3D
var _tree_home := Vector3.ZERO
var _st := 0.0
var _shake := RandomNumberGenerator.new()

## The light each creature carries: [colour, energy]. Kapre's is the cigar's ember; the rest are eyes or sparks.
const OWN := {
	"boss_kapre": [Color("ff7a22"), 1.6], "boss_aswang": [Color("ff2a2a"), 1.8], "boss": [Color("ffb040"), 1.6],
	"boss_jiangshi": [Color("9ad0a0"), 1.5], "boss_penanggalan": [Color("ff3a50"), 1.8], "boss_pontianak": [Color("d8e0ff"), 1.5],
}
const THUDS := [0.4, 1.0, 1.6]


func _init(boss_type := "boss_kapre") -> void:
	type = boss_type


func _ready() -> void:
	_shake.seed = 7
	var stats: Dictionary = Zombie.STATS.get(type, Zombie.STATS["walker"])
	_scale = float(stats.scale)
	_environment()
	_ground_and_trees()
	_parts = FolkloreModels.build(type)
	_model = _parts.model
	_model.scale = Vector3.ONE * _scale
	add_child(_model)
	_own_light = OmniLight3D.new()
	_own_light.light_color = OWN.get(type, OWN["boss"])[0]
	_own_light.light_energy = float(OWN.get(type, OWN["boss"])[1])
	_own_light.omni_range = 3.2 * _scale
	(_parts.head as Node3D).add_child(_own_light)
	_own_light.position = Vector3(0, 0.1, 0.6)   # in front of its face: it lights itself from below the brow
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.current = true
	cam.far = 200.0
	add_child(cam)
	scene_time(0.0, 0.0)


func _environment() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("04050c")
	mat.sky_horizon_color = Color("0c1020")
	mat.ground_horizon_color = Color("05060c")
	mat.ground_bottom_color = Color("020208")
	sky.sky_material = mat
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("303a6a")
	_env.ambient_light_energy = 0.22
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.fog_enabled = true
	_env.fog_light_color = Color("141a30")
	_env.fog_density = 0.05   # the ground fog the creature walks out of
	GraphicsQuality.apply_env(_env, GraphicsQuality.current(), true)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("8fa0ff")
	moon.light_energy = 0.12
	moon.rotation = Vector3(deg_to_rad(-40), deg_to_rad(150), 0)
	add_child(moon)
	_flash = DirectionalLight3D.new()   # the lightning: a 0.1 s flash from the side and behind
	_flash.light_color = Color("dce6ff")
	_flash.light_energy = 0.0
	_flash.rotation = Vector3(deg_to_rad(-25), deg_to_rad(200), 0)
	add_child(_flash)


## The ground and at most 40 trees, one merged mesh set (the mesher drops the faces nobody sees).
func _ground_and_trees() -> void:
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("0c140e")
	gm.roughness = 1.0
	ground.material_override = gm
	add_child(ground)
	var m := VoxelMesher.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var count := 0
	while count < 38:
		var a := rng.randf() * TAU
		var r := rng.randf_range(7.0, 22.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.z > 3.0 and absf(p.x) < 6.0:   # the camera's side stays clear
			continue
		count += 1
		var bx := roundi(p.x / 0.25)
		var bz := roundi(p.z / 0.25)
		var h := rng.randi_range(22, 34)
		for y in h:
			for dx in 2:
				for dz in 2:
					m.add(Vector3i(bx + dx, y, bz + dz), Color("120d0a").lightened(rng.randf() * 0.05))
		var cw := rng.randi_range(5, 8)
		for layer in 3:
			var half := cw - layer * 2
			for dx in range(-half, half + 1):
				for dz in range(-half, half + 1):
					if absi(dx) + absi(dz) <= half + 2:
						m.add(Vector3i(bx + dx, h - 3 + layer * 3, bz + dz), Color("0d2018").lightened(rng.randf() * 0.06))
	_trees = Node3D.new()
	add_child(_trees)
	for mesh in m.build_chunks(0.25, 64):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trees.add_child(mi)
	_tree_home = _trees.position


## Where the head is now (its real place, scale and pose included).
func head_point() -> Vector3:
	var h := _parts.head as Node3D
	# The head node is its neck pivot: the face is about a third of a metre above it, at this scale.
	var up := Vector3(0, 0.35 * _scale, 0)
	return h.global_position + up if h.is_inside_tree() else Vector3(0, 1.8 * _scale, 0)


func scene_time(t: float, _delta: float) -> void:
	_st = t
	if cam == null or _parts.is_empty():
		return
	var head := head_point()
	var from: Vector3
	var look: Vector3
	var jitter := Vector3.ZERO
	if t < 2.2:
		from = Vector3(0, 0.5, 3.2 * _scale)   # low, as far back as the creature is tall
		look = Vector3(0, 0.62 * head.y, 0)
		_model.rotation.y = 0.0
		(_parts.head as Node3D).rotation = Vector3(0.28, 0.7, 0.0)   # head down, turned away: it has not seen us
		_pose(0.0)
	elif t < 4.2:
		var k := smoothstep(2.2, 4.2, t)
		from = Vector3(1.6, lerpf(0.4, 2.6, k), lerpf(4.5, 5.5, k))
		look = Vector3(0, lerpf(0.3, head.y, k), 0)
		(_parts.head as Node3D).rotation = Vector3(lerpf(0.28, -0.1, k), lerpf(0.7, 0.35, k), 0.0)
		_pose(smoothstep(2.4, 3.8, t))   # it straightens up, arms spread
	else:
		var k2 := smoothstep(4.2, 6.5, t)
		from = head + Vector3(0, 0, lerpf(5.0, 3.4, k2))
		look = head + Vector3(0, 0.3 * _scale, 0)   # the face sits low in the frame, the title over its brow
		var snap := smoothstep(4.2, 4.32, t)   # the head snaps to the lens
		(_parts.head as Node3D).rotation = Vector3(lerpf(-0.1, 0.0, snap), lerpf(0.35, 0.0, snap), 0.0)
		_pose(1.0)
		jitter = Vector3(_shake.randf_range(-1, 1), _shake.randf_range(-1, 1), 0) * 0.03
	cam.global_transform = Transform3D(Basis.looking_at(look - (from + jitter), Vector3.UP), from + jitter)
	_lightning(t)
	_steps(t)
	_own_light.light_energy = float(OWN.get(type, OWN["boss"])[1]) * (1.0 + sin(t * 23.0) * 0.08 + (0.5 if t >= 4.2 else 0.0))


## Arms from the sides (0) to spread wide (1).
func _pose(k: float) -> void:
	(_parts.arm_l as Node3D).rotation.z = -1.2 * k
	(_parts.arm_r as Node3D).rotation.z = 1.2 * k
	(_parts.body as Node3D).rotation.x = lerpf(0.12, 0.0, k)


## Two flashes (2.2 and 3.1, 0.1 s each) and the ambient lifting with them.
func _lightning(t: float) -> void:
	var on := (t >= 2.2 and t < 2.3) or (t >= 3.1 and t < 3.2)
	_flash.light_energy = 2.2 if on else 0.0
	_env.ambient_light_energy = 0.9 if on else 0.22


## The trees shudder on each thud, the shake dying away.
func _steps(t: float) -> void:
	var v := 0.0
	for at in THUDS:
		var dt: float = t - float(at)
		if dt >= 0.0 and dt < 0.5:
			v += (1.0 - dt / 0.5) * (0.5 + 0.25 * THUDS.find(at))
	_trees.position = _tree_home + Vector3(sin(t * 61.0), 0, cos(t * 53.0)) * 0.05 * v
