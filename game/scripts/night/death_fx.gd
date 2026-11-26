class_name DeathFx
extends RefCounted
## A creature's death, the same everywhere (the night's Zombie, the armory's DemoCreature): its body bursts
## into voxel bits that bounce and shrink, its spirit leaves as a pale wisp floating up with a flash of light,
## a dust puff, and the bounty coins pop out. Everything lives under `host`, so it outlasts the creature.


## The burst, wisp and dust at `at` (x, z), from a body standing on `ground_y` at scale `sc`. `palette`: the
## body's colors for the bits. A boss's wisp and flash are gold and brighter.
static func poof(host: Node, at: Vector3, ground_y: float, sc: float, palette: Array, boss := false) -> void:
	var center := at
	center.y = ground_y + 0.9 * sc
	var count := 10 + int(sc * 4.0)
	for i in count:
		var root := Node3D.new()
		host.add_child(root)
		root.global_position = center + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2)) * sc
		var size := randf_range(0.08, 0.16) * sc
		_box(root, Vector3.ONE * size, Vector3.ZERO, palette[i % palette.size()])
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.6, 1.4) * sc
		var peak := root.global_position + out * 0.5 + Vector3(0, randf_range(0.4, 0.9) * sc, 0)
		var land := root.global_position + out
		land.y = ground_y + size * 0.5
		root.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		var tw := root.create_tween()
		tw.tween_property(root, "global_position", peak, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(root, "global_position", land, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_interval(randf_range(0.3, 0.6))
		tw.tween_property(root, "scale", Vector3.ZERO, 0.25)
		tw.tween_callback(root.queue_free)
	# Its spirit leaves: a pale glowing wisp floats up and fades, with a short flash of light.
	var wisp := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.35, 0.55, 0.35) * sc
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.albedo_color = Color(0.8, 1.0, 0.95, 0.55)
	wmat.emission_enabled = true
	wmat.emission = Color("9fffe0") if not boss else Color("ffd166")
	wmat.emission_energy_multiplier = 3.0
	wm.material = wmat
	wisp.mesh = wm
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(wisp)
	wisp.global_position = center
	var wt := wisp.create_tween().set_parallel(true)
	wt.tween_property(wisp, "global_position:y", center.y + 2.2 * sc, 1.1).set_ease(Tween.EASE_OUT)
	wt.tween_property(wisp, "rotation:y", PI * 2.0, 1.1)
	wt.tween_property(wmat, "albedo_color:a", 0.0, 1.1)
	wt.tween_property(wisp, "scale", Vector3(0.4, 1.6, 0.4), 1.1)
	wt.chain().tween_callback(wisp.queue_free)
	var lt := OmniLight3D.new()
	lt.light_color = wmat.emission
	lt.light_energy = 2.5 if not boss else 6.0
	lt.omni_range = 4.0 * sc
	host.add_child(lt)
	lt.global_position = center
	var ltw := lt.create_tween()
	ltw.tween_property(lt, "light_energy", 0.0, 0.4)
	ltw.tween_callback(lt.queue_free)
	for i in 6:
		var puff := Node3D.new()
		host.add_child(puff)
		puff.global_position = center + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.2), randf_range(-0.3, 0.3)) * sc
		_box(puff, Vector3.ONE * 0.3 * sc, Vector3.ZERO, Color("c9cfc0"))
		puff.scale = Vector3.ONE * 0.4
		var tw := puff.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "scale", Vector3.ONE * 1.4, 0.35)
		tw.tween_property(puff, "global_position:y", puff.global_position.y + 0.5 * sc, 0.35)
		tw.chain().tween_property(puff, "scale", Vector3.ZERO, 0.15)
		tw.chain().tween_callback(puff.queue_free)


## The bounty: a few gold coins pop up, spin, glint and fade (more for a boss).
static func coin_pop(host: Node, at: Vector3, ground_y: float, boss := false) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffd166")
	mat.metallic = 0.8
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color("ffb020")
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var n := 8 if boss else 3
	for i in n:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.09
		cm.height = 0.03
		cm.material = mat
		c.mesh = cm
		c.rotation.x = PI * 0.5
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(c)
		var start := Vector3(at.x, ground_y + 1.0, at.z)
		c.global_position = start
		var up := start + Vector3(randf_range(-0.5, 0.5), randf_range(0.9, 1.5), randf_range(-0.5, 0.5))
		var tw := c.create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "global_position", up, 0.45 + i * 0.04).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(c, "rotation:y", TAU * 2.0, 0.7)
		tw.chain().tween_property(c, "scale", Vector3.ZERO, 0.25)
		tw.chain().tween_callback(c.queue_free)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
