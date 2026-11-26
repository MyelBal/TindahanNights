extends TestCase
## #33 I: where accessories sit on each pet (PetAccModels.spot) and when Queenchie's heart headband shows.


func test_every_pet_has_a_spot_for_every_accessory() -> void:
	for kind in PetRules.ORDER:
		for acc in PetRules.ACC_ORDER:
			var s := PetAccModels.spot(str(kind), str(acc))
			assert_true((s.at as Vector3).is_finite(), "%s %s" % [kind, acc])
			assert_true(float(s.eyes_w) > 0.0)


func test_cat_glasses_sit_on_its_eyes_not_its_forehead() -> void:
	# Muning's eyes are voxels y 6-7 on the face at z 8 (PetActor._build): the glasses' centre is there,
	# below the top of the head (y 11), and wide enough for eyes 4 voxels apart.
	var s := PetAccModels.spot("cat", "sunnies")
	assert_almost((s.at as Vector3).y, 7.0 * PetAccModels.VOXEL, 0.001)
	assert_true((s.at as Vector3).z > 9.0 * PetAccModels.VOXEL, "in front of the face")
	assert_true(float(s.eyes_w) * 0.14 >= 4.0 * PetAccModels.VOXEL * 0.9, "lens centres reach the eyes")


func test_cat_bandana_shows_under_the_chin() -> void:
	# The head (y 4-10, z 2-8) overhangs the body: at the old neck spot (z 3.6) the bandana was inside it.
	var at: Vector3 = PetAccModels.spot("cat", "bandana").at
	assert_true(at.y < 4.0 * PetAccModels.VOXEL, "below the head")
	assert_true(at.z > 6.0 * PetAccModels.VOXEL, "at the front, seen from ahead")


func test_only_the_sunglasses_are_widened() -> void:
	for acc in ["bow", "bandana", "party_hat", "crown"]:
		assert_eq(float(PetAccModels.spot("cat", acc).eyes_w), 1.0, acc)


func test_heart_headband_gives_way_to_hats() -> void:
	for acc in PetAccModels.TOP_ACCS:
		assert_true(not PetAccModels.headband_shown("queenchie", true, acc), acc)
	assert_true(PetAccModels.headband_shown("queenchie", true, "sunnies"))
	assert_true(PetAccModels.headband_shown("queenchie", true, ""))
	assert_true(not PetAccModels.headband_shown("queenchie", false, "bandana"), "taken off stays off")
	assert_true(PetAccModels.headband_shown("dog", false, "crown"), "only Queenchie's model has the heart")
