extends TestCase


func test_features_are_deterministic_and_varied() -> void:
	var kinds := {}
	for cx in range(-6, 7):
		for cz in range(-6, 7):
			var a := ExpeditionRules.feature(42, cx, cz)
			var b := ExpeditionRules.feature(42, cx, cz)
			assert_eq(a.kind, b.kind)
			kinds[a.kind] = true
	assert_true(kinds.has("chest") and kinds.has("lot") and kinds.has(""))
	assert_eq(ExpeditionRules.feature(42, 0, 0).kind, "")


func test_chest_opens_once_and_pays_more_far_away() -> void:
	var s := {"day": 1, "money": 0}
	ExpeditionRules.start(s)
	var seed_value: int = s.expedition.seed
	var near := Vector2i(999, 999)
	var far := Vector2i(999, 999)
	for cx in range(-12, 13):
		for cz in range(-12, 13):
			if ExpeditionRules.feature(seed_value, cx, cz).kind == "chest":
				var d := Vector2(cx, cz).length()
				if d < 3 and near.x == 999:
					near = Vector2i(cx, cz)
				if d > 9 and far.x == 999:
					far = Vector2i(cx, cz)
	assert_true(near.x != 999 and far.x != 999)
	var c1 := ExpeditionRules.open_chest(s, near.x, near.y)
	assert_true(c1 > 0)
	assert_eq(ExpeditionRules.open_chest(s, near.x, near.y), 0)
	var c2 := ExpeditionRules.open_chest(s, far.x, far.y)
	assert_true(c2 > c1)
	assert_eq(s.money, c1 + c2)


func test_ambushes_grow_with_days_and_pay_bounty() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	assert_eq(ExpeditionRules.ambush_types(1, rng).size(), 1)
	assert_eq(ExpeditionRules.ambush_types(6, rng).size(), 3)
	for i in 50:
		assert_true(ExpeditionRules.ambush_types(1, rng)[0] != "brute")
	assert_true(ExpeditionRules.ambush_cap(8) > ExpeditionRules.ambush_cap(1))
	var s := {"day": 1, "money": 100, "pets": {}}
	ExpeditionRules.start(s)
	var c := ExpeditionRules.ambush_kill(s, "walker")
	assert_true(c > 0)
	assert_eq(s.money, 100 + c)
	assert_eq(s.expedition.coins, c)
	assert_eq(s.expedition.kills, 1)
