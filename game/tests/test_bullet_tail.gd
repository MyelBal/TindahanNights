extends TestCase


func test_tail_grows_out_of_the_muzzle() -> void:
	assert_almost(Bullet.tail_len(0.0, 2.8), 0.0)
	for i in 100:
		var age := i * 0.004
		var l := Bullet.tail_len(age, 2.8)
		assert_true(l <= 2.8 + 0.0001, "never longer than full")
		assert_true(l == 0.0 or Bullet.BACK_GAP + l <= age * Bullet.SPEED + 0.0001, "its far end never passes behind the muzzle")
		assert_true(l >= 0.0)


func test_tail_reaches_full_length() -> void:
	assert_almost(Bullet.tail_len(2.8 / Bullet.SPEED + 0.01, 2.8), 2.8)
	assert_almost(Bullet.tail_len(5.0, 0.6), 0.6)


func test_the_tracer_runs_from_the_gun_and_joins_the_path_only_where_it_lands() -> void:
	assert_almost(Bullet.vis_blend(0.0, 12.0), 1.0)
	assert_almost(Bullet.vis_blend(6.0, 12.0), 0.5)
	assert_almost(Bullet.vis_blend(12.0, 12.0), 0.0)
	assert_almost(Bullet.vis_blend(30.0, 12.0), 0.0)
	# A first-person round 5 m out on its way to a creature 20 m off is still off the line of sight (it used to
	# be on it after 0.12 s, in front of the crosshair).
	assert_true(Bullet.vis_blend(5.0, 20.0) > 0.7)
	# Nothing in the way: it joins the path at the end of its flight.
	assert_almost(Bullet.vis_blend(Bullet.REACH * 0.5, Bullet.REACH), 0.5)
