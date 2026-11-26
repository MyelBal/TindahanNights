extends SceneTree
## Dev tool: renders every folklore creature in a row and saves a PNG.
## Usage: Godot --path game -s res://tools/creature_gallery.gd -- ABS_OUT.png [harbor]

var _frames := 0
var _out := ""


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "user://tower_gallery.png"
	var root := Node3D.new()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("1d2233")
	env.environment.ambient_light_color = Color("8fa0c8")
	env.environment.ambient_light_energy = 0.6
	env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.1
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 20)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("3f5a34")
	pm.material = fm
	root.add_child(floor_mi)
	var types := ["walker", "runner", "brute", "flyer", "boss_aswang", "boss_kapre", "boss"]
	if args.size() > 1 and args[1] == "final":   # the final boss beside the Tikbalang King, both at their game scale
		types = ["boss", "boss_sitan"]
	if args.size() > 1 and args[1] == "harbor":
		types = ["toyol", "pontianak", "jiangshi", "penanggalan", "krasue", "boss_jiangshi", "boss_penanggalan", "boss_pontianak"]
	for i in types.size():
		var flies: bool = types[i] in FolkloreModels.FLYING
		var r := FolkloreModels.build(types[i])
		var n: Node3D = r.model
		var gap := 7.0 if types.has("boss_sitan") else 2.2
		n.position = Vector3((i - (types.size() - 1) * 0.5) * gap, 1.2 if flies else 0.0, 0)
		n.scale = Vector3.ONE * float(load("res://scripts/zombie.gd").STATS[types[i]].scale)
		if flies:
			r.arm_l.rotation.z = -0.5
			r.arm_r.rotation.z = 0.5
		else:
			r.arm_l.rotation.x = -1.3
			r.arm_r.rotation.x = -1.3
		root.add_child(n)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5.5, 22.0) if types.has("boss_sitan") else Vector3(0, 4.5, 11.0)
	cam.rotation_degrees = Vector3(-14, 0, 0)
	cam.fov = 50
	root.add_child(cam)
	get_root().add_child(root)
	cam.make_current()
	get_root().size = Vector2i(1600, 900)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 30:
		get_root().get_texture().get_image().save_png(_out)
		print("GALLERY saved ", _out)
		return true
	return false
