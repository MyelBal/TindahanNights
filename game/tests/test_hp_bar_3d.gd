extends TestCase
## Floating HP bars with numbers (HpBar3D) over the neighbors' houses, the Garage's vehicles and the tanods.


func test_the_numbers_read_what_is_left_of_what() -> void:
	assert_eq(HpBar3D.text(100, 100), "100/100")
	assert_eq(HpBar3D.text(37, 150), "37/150")
	assert_eq(HpBar3D.text(0, 150), "WRECKED")
	assert_eq(HpBar3D.text(-5, 150), "WRECKED")
	assert_eq(HpBar3D.text(180, 150), "150/150", "never more than the max")


func test_the_colour_runs_green_to_red() -> void:
	assert_true(HpBar3D.color_for(1.0).is_equal_approx(Color("7ee081")))
	assert_true(HpBar3D.color_for(0.5).is_equal_approx(Color("ffb36b")))
	assert_true(HpBar3D.color_for(0.0).is_equal_approx(Color("ff5a4d")))
	assert_true(HpBar3D.color_for(2.0).is_equal_approx(Color("7ee081")))


func test_the_bar_fills_to_its_share_and_redraws_only_on_a_change() -> void:
	var b := HpBar3D.new().setup(2.0, "Kuya Ben's house")
	b.set_hp(50, 100)
	var fg := b.get_child(1) as MeshInstance3D
	var q := fg.mesh as QuadMesh
	assert_almost(q.size.x, 1.0)
	assert_almost(q.center_offset.x, -0.5)
	var label := b.get_child(2) as Label3D
	assert_eq(label.text, "Kuya Ben's house\n50/100")
	b.set_hp(0, 100)
	assert_eq(label.text, "Kuya Ben's house\nWRECKED")
	b.free()
