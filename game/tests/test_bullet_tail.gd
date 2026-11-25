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


func test_visual_shift_to_the_model_gun_blends_out() -> void:
	assert_almost(Bullet.vis_blend(0.0), 1.0)
	assert_true(Bullet.vis_blend(Bullet.VIS_BLEND * 0.5) > 0.4 and Bullet.vis_blend(Bullet.VIS_BLEND * 0.5) < 0.6)
	assert_almost(Bullet.vis_blend(Bullet.VIS_BLEND), 0.0)
	assert_almost(Bullet.vis_blend(1.0), 0.0)
