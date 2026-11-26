extends SceneTree
## Dev tool: renders every tower form (levels 1-3, both evolve branches) in a row and saves a PNG.
## Usage: Godot --path game -s res://tools/tower_gallery.gd -- ABS_OUT.png [TYPE]
## With TYPE: only that tower, levels 1-3 and both branches, up close.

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
	var forms := []
	var only := str(args[1]) if args.size() > 1 else ""
	for type in (TowerRules.ALL if only != "" else TowerRules.ORDER):
		if only != "" and type != only:
			continue
		if only != "":
			forms.append([type, 1, "a"])
		forms.append([type, 2, "a"])
		forms.append([type, 3, "a"])
		forms.append([type, 3, "b"])
	for i in forms.size():
		var f: Array = forms[i]
		var r := TowerModels.build(f[0], f[1], f[2])
		var n: Node3D = r.root
		n.position = Vector3((i % 6) * 2.6 - 6.5, 0, (i / 6) * 3.2 - 1.6) if only == "" else Vector3(i * 1.6 - 2.4, 0, 0)
		n.rotation.y = 0.6
		root.add_child(n)
		var l := Label3D.new()
		l.text = TowerRules.display_name(f[0], f[1], f[2]) + ("" if f[1] < 3 else (" (B)" if f[2] == "b" else " (A)"))
		l.font_size = 40
		l.pixel_size = 0.004
		l.position = n.position + Vector3(0, -0.05, 1.1)
		l.rotation_degrees = Vector3(-90, 0, 0)
		root.add_child(l)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 9.5, 9.5) if only == "" else Vector3(0, 2.6, 4.2)
	cam.rotation_degrees = Vector3(-40, 0, 0) if only == "" else Vector3(-22, 0, 0)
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
