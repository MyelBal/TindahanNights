extends TestCase
## First-person shots leave the eye along the crosshair (Player.shot_origin / eye_dir).


func _pitch_deg(d: Vector3) -> float:
	return rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))


func test_the_old_muzzle_to_crosshair_point_line_climbed_at_close_range() -> void:
	# Why it changed: a creature 1 m ahead (body radius 0.45) puts the crosshair's hit point 0.55 m from the eye,
	# level with the viewmodel's muzzle (about 0.2 right, 0.22 down, 0.5 ahead): the line between them climbs.
	var eye := Vector3(0, 1.62, 0)
	var fwd := Vector3(0, 0, -1)
	var muzzle := eye + Vector3(0.2, -0.22, -0.5)
	var hit := eye + fwd * 0.55
	assert_true(_pitch_deg(hit - muzzle) > 30.0, "the old shot went up into the sky")


func test_a_first_person_shot_follows_the_crosshair_at_any_range() -> void:
	for fwd in [Vector3(0, 0, -1), Vector3(0.3, -0.2, -0.9), Vector3(-1, 0.1, 0)]:
		var d := Player.eye_dir(fwd)
		assert_almost(d.length(), 1.0)
		assert_almost(d.angle_to(fwd), 0.0, 0.0001, "no tilt, whatever is near")


func test_a_zero_view_never_makes_a_nan_shot() -> void:
	assert_almost(Player.eye_dir(Vector3.ZERO).length(), 1.0)
