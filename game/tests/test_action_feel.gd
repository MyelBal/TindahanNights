extends TestCase
## The combat juice that can run without the game's autoloads: death colors, pooled numbers, the shake switch.


func test_every_creature_has_five_death_colors() -> void:
	var zombie: GDScript = load("res://scripts/zombie.gd")
	for type: String in zombie.STATS:
		assert_true(DeathFx.PALETTES.has(type), type + " has colors of its own")
		assert_eq(DeathFx.palette(type).size(), 5, type)
	assert_eq(DeathFx.palette("nobody"), DeathFx.palette("walker"))


func test_hit_numbers_are_pooled() -> void:
	var host := Node3D.new()
	tree.root.add_child(host)
	for i in 60:
		HitPopup.show(host, "HEAD 9" if i % 2 == 0 else "9", Vector3.ZERO)
	var labels := host.find_children("*", "Label3D", false, false)
	assert_true(labels.size() > 0 and labels.size() <= HitPopup.POOL, "%d labels for 60 hits" % labels.size())
	host.free()
	var next := Node3D.new()   # a new world: the freed labels are made again
	tree.root.add_child(next)
	HitPopup.show(next, "9", Vector3.ZERO)
	assert_eq(next.get_child_count(), 1)
	next.free()


func test_the_shake_switch_stops_the_camera_shaking() -> void:
	var rig := CameraRig.new()
	var was := CameraRig.shake_on
	CameraRig.shake_on = false
	rig.shake(1.0)
	assert_eq(rig._shake, 0.0)
	CameraRig.shake_on = true
	rig.shake(1.0)
	assert_true(rig._shake > 0.0)
	CameraRig.shake_on = was
	rig.free()
