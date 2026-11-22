extends Node3D
## Dev only: renders both characters from the front for art review.
##   godot --path game res://dev/showcase.tscn -- --shot=ABS.png


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("bfd8c8")
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	env.environment.ssao_enabled = true
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(10, 10)
	floor_mi.mesh = pm
	add_child(floor_mi)
	var creatures := OS.get_cmdline_user_args().has("--creatures") or OS.get_cmdline_user_args().has("--towers")
	if OS.get_cmdline_user_args().has("--towers"):
		tower_lineup(self)
	if creatures:
		var cx := -3.2
		for t in ([] if OS.get_cmdline_user_args().has("--towers") else ["runner", "walker", "boss_aswang", "brute", "boss_kapre", "boss"]):
			var r := FolkloreModels.build(t)
			var m: Node3D = r.model
			m.scale = Vector3.ONE * float(load("res://scripts/zombie.gd").stats(t)["scale"])
			m.position = Vector3(cx, 0, -1.0 if t == "boss" else 0.0)
			add_child(m)
			cx += 1.5 if not t.begins_with("boss") else 2.4
	var x := -1.4
	for id in ([] if creatures else ["him", "her"]):
		for yaw in [0.0, PI * 0.75]:
			var m := CharacterBuilder.build(id)
			m.position = Vector3(x, 0, 0)
			m.rotation.y = yaw
			add_child(m)
			x += 0.75
	if creatures:
		env.environment.background_color = Color("1a1830")
		sun.light_energy = 0.6
		var c2 := Camera3D.new()
		c2.position = Vector3(1.5, 3.4, 10.5) if not OS.get_cmdline_user_args().has("--towers") else Vector3(-2.2, 7.5, 6.0)
		c2.rotation_degrees = Vector3(-10, 0, 0) if not OS.get_cmdline_user_args().has("--towers") else Vector3(-42, 0, 0)
		c2.fov = 50
		add_child(c2)
		c2.make_current()
		var shot2 := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot="):
				shot2 = a.trim_prefix("--shot=")
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(shot2)
		get_tree().quit()
		return
	var sc := CharacterBuilder.scarecrow()
	sc.position = Vector3(x + 0.4, 0, 0)
	add_child(sc)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 3.6)
	cam.rotation_degrees = Vector3(-14, 0, 0)
	cam.fov = 40
	add_child(cam)
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


static func tower_lineup(parent: Node3D) -> void:
	var x := -5.0
	for t in TowerRules.ORDER:
		for lv in [1, 2, 3]:
			var r := TowerModels.build(t, lv)
			r.root.position = Vector3(x, 0, -float(["turret", "wizard", "cannon", "salt"].find(t)) * 2.2)
			parent.add_child(r.root)
			x += 1.4
		x = -5.0
