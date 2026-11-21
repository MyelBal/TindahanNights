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
	var x := -1.4
	for id in ["him", "her"]:
		for yaw in [0.0, PI * 0.75]:
			var m := CharacterBuilder.build(id)
			m.position = Vector3(x, 0, 0)
			m.rotation.y = yaw
			add_child(m)
			x += 0.75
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
