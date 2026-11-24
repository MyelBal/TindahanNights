extends TestCase


func test_roam_goals_stay_near_the_owner() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var owner := Vector3(10, 0, -4)
	for i in 200:
		var g := PetLife.roam_goal(owner, rng)
		var d := Vector2(g.x - owner.x, g.z - owner.z).length()
		assert_true(d >= 0.99 and d <= PetLife.ROAM + 0.01, "goal %.2f m away" % d)


func test_activities_are_known_and_timed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for i in 100:
		var a := PetLife.next_activity(rng)
		seen[a.kind] = true
		assert_true(float(a.sec) > 0.0)
	for k in ["walk", "run", "sniff", "sit"]:
		assert_true(seen.has(k), "does " + k)
	assert_true(PetLife.move_speed("run") > PetLife.move_speed("walk"))


func test_blink_back_only_when_far() -> void:
	assert_true(not PetLife.must_blink(Vector3(5, 0, 0), Vector3.ZERO))
	assert_true(PetLife.must_blink(Vector3(13, 0, 0), Vector3.ZERO))
	assert_true(not PetLife.must_blink(Vector3(0, 30, 2), Vector3.ZERO), "height does not count")


func test_fifteen_fast_pats_make_a_pet_grumpy() -> void:
	var times: Array = []
	for i in 14:
		assert_true(not PetLife.pat(times, i * 0.3))
	assert_true(PetLife.pat(times, 14 * 0.3), "the 15th pat in a few seconds")
	var slow: Array = []
	for i in 30:
		assert_true(not PetLife.pat(slow, i * 1.0), "one pat a second is fine")


func test_pets_are_shared_between_players() -> void:
	assert_eq(PetLife.owner_index("queenchie", 1), 0)
	assert_eq(PetLife.owner_index("dog", 1), 0)
	assert_eq(PetLife.owner_index("queenchie", 2), 0)
	assert_eq(PetLife.owner_index("dog", 2), 1)
	assert_eq(PetLife.owner_index("cat", 2), 0)



func test_store_pets_nap_beg_and_the_cat_scratches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen := {}
	for i in 400:
		seen["cat:" + str(PetLife.store_activity("cat", rng).kind)] = true
		seen["chick:" + str(PetLife.store_activity("chick", rng).kind)] = true
	for k in ["cat:wander", "cat:nap", "cat:beg", "cat:scratch", "chick:nap"]:
		assert_true(seen.has(k), k)
	assert_true(not seen.has("chick:scratch") and not seen.has("chick:beg"), "the chick only wanders and naps")



func test_wing_spots_are_inside_the_wing_and_clear_of_racks() -> void:
	var racks := [Rect2(-9.1, -11.4, 0.5, 5.6), Rect2(-7.15, -11.4, 0.5, 4.4), Rect2(-5.91, -8.15, 0.62, 1.9)]
	assert_eq(PetLife.WING_SPOTS.size(), 5)
	for spot in PetLife.WING_SPOTS:
		assert_true(spot.x < -5.0 and spot.x > -9.3 and spot.z < -4.5 and spot.z > -12.0, "inside the wing: %s" % spot)
		for r in racks:
			assert_true(not r.has_point(Vector2(spot.x, spot.z)), "clear of %s: %s" % [r, spot])



func test_each_pet_has_its_own_hobby_outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for pid in PetLife.HOBBY:
		var seen := false
		for i in 200:
			var a := PetLife.next_activity(rng, pid)
			if a.kind == PetLife.HOBBY[pid]:
				seen = true
				assert_true(float(a.sec) > 1.0, pid + " keeps at it a while")
			assert_true(a.kind in PetLife.ACTIVITIES or a.kind == PetLife.HOBBY[pid], pid + " does only its own hobby")
		assert_true(seen, pid + " does " + PetLife.HOBBY[pid])
	for i in 200:
		assert_true(PetLife.next_activity(rng).kind in PetLife.ACTIVITIES, "no hobby without a pet")


func test_who_runs_after_the_ball() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cat := 0
	for i in 200:
		assert_true(PetLife.wants_fetch("queenchie", rng) and PetLife.wants_fetch("dog", rng), "the dogs always go")
		assert_true(not PetLife.wants_fetch("chick", rng), "the chick never goes")
		if PetLife.wants_fetch("cat", rng):
			cat += 1
	assert_true(cat > 40 and cat < 120, "the cat only sometimes (%d of 200)" % cat)
	var p := PetLife.throw_point(Vector3(1, 0.5, 2), 0.0)
	assert_true(p.is_equal_approx(Vector3(1, 0.5, 2 + PetLife.THROW)), "straight ahead")
