extends TestCase
## Blessings (BlessRules): the offers, the picks (a double tap is one card), the charms' numbers, the synergies.


func _night(peers := 2) -> Dictionary:
	var s := {"phase": "night", "peers": [1, 2] if peers > 1 else [1], "bless": BlessRules.fresh()}
	return s


func _give(s: Dictionary, seat: String, id: String, n := 1) -> void:
	if not s.bless.got.has(seat):
		s.bless.got[seat] = {}
	s.bless.got[seat][id] = n


func test_an_offer_is_three_different_charms_never_a_maxed_one() -> void:
	for seed_n in 500:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var s := _night()
		_give(s, "host", "sharp", 5)   # at its maximum
		var ids := BlessRules.make_offer(s, "host", 1 + seed_n % 8, rng)
		assert_eq(ids.size(), 3)
		assert_eq(ids.size(), ids.duplicate().filter(func(i): return ids.count(i) == 1).size(), "three different")
		assert_true(not ids.has("sharp"), "a charm at its maximum is never offered")


func test_round_five_always_holds_a_rare_or_epic() -> void:
	for seed_n in 500:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var ids := BlessRules.make_offer(_night(), "host", 5, rng)
		assert_true(ids.any(func(i): return BlessRules.rarity_rank(i) > 0), "seed %d" % seed_n)


func test_fewer_than_three_left_shows_fewer() -> void:
	var s := _night()
	for id in BlessRules.ORDER:
		_give(s, "host", id, int(BlessRules.CHARMS[id].max))
	var rng := RandomNumberGenerator.new()
	assert_eq(BlessRules.make_offer(s, "host", 3, rng).size(), 0)
	_give(s, "host", "angel", 0)
	_give(s, "host", "hearts", 0)
	assert_eq(BlessRules.make_offer(s, "host", 3, rng).size(), 2)


func test_pick_twice_takes_one_card() -> void:
	var s := _night()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	BlessRules.open_round(s, rng)
	var n := int(s.bless.round)
	var first := BlessRules.pick(s, "host", n, 0)
	assert_eq(first.result, "ok")
	assert_eq(BlessRules.stacks(s, "host", first.id), 1)
	assert_eq(BlessRules.pick(s, "host", n, 0).result, "stale", "the second tap finds no offer")
	assert_eq(BlessRules.stacks(s, "host", first.id), 1, "and takes nothing")


func test_a_wrong_n_a_bad_index_and_an_unknown_seat_change_nothing() -> void:
	var s := _night()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	BlessRules.open_round(s, rng)
	var n := int(s.bless.round)
	assert_eq(BlessRules.pick(s, "host", n + 1, 0).result, "stale")
	assert_eq(BlessRules.pick(s, "host", n - 1, 0).result, "stale")
	assert_eq(BlessRules.pick(s, "host", n, -1).result, "bad")
	assert_eq(BlessRules.pick(s, "host", n, 3).result, "bad")
	assert_eq(BlessRules.pick(s, "ghost", n, 0).result, "bad")
	assert_true(not BlessRules.offer(s, "host").is_empty(), "the offer survives all of that")


func test_both_seats_pick_the_same_round_each_for_themselves() -> void:
	var s := _night()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	BlessRules.open_round(s, rng)
	var n := int(s.bless.round)
	var h := BlessRules.pick(s, "host", n, 0)
	var g := BlessRules.pick(s, "guest", n, 1)
	assert_eq(h.result, "ok")
	assert_eq(g.result, "ok")
	assert_eq(BlessRules.stacks(s, "guest", g.id), 1)


func test_a_solo_night_deals_only_the_host() -> void:
	var s := _night(1)
	var rng := RandomNumberGenerator.new()
	BlessRules.open_round(s, rng)
	assert_true(not BlessRules.offer(s, "host").is_empty())
	assert_true(BlessRules.offer(s, "guest").is_empty())


func test_no_charms_leave_the_gun_alone_and_twin_adds_forty_five_percent() -> void:
	var s := _night()
	var base := GunRules.stats("pistol", 1)
	var same := BlessRules.gun(s, 1, base.duplicate())
	for k in ["dmg", "rate", "mag", "reload", "pierce", "pellets"]:
		assert_almost(float(same[k]), float(base[k]), 0.0001, k)
	assert_eq(BlessRules.gun({}, 1, base.duplicate()).dmg, base.dmg, "an old save")
	_give(s, "host", "twin", 1)
	var tw := BlessRules.gun(s, 1, base.duplicate())
	assert_eq(tw.pellets, 2)
	assert_true(absf(float(tw.dmg) * 2.0 / float(base.dmg) - 1.45) < 0.1, "twin is +45% in all")
	_give(s, "host", "sharp", 2)
	assert_true(BlessRules.gun(s, 1, base.duplicate()).dmg > tw.dmg)
	assert_eq(BlessRules.gun(s, 2, base.duplicate()).dmg, base.dmg, "the guest has no charms of the host's")


func test_hurt_is_never_below_one() -> void:
	var s := _night()
	_give(s, "host", "barong", 4)
	assert_eq(BlessRules.hurt(s, 1, 1), 1)
	assert_eq(BlessRules.hurt(s, 1, 0), 1)
	assert_eq(BlessRules.hurt(s, 1, 100), 60)
	assert_eq(BlessRules.hurt(s, 2, 100), 100)


func test_a_synergy_across_two_seats_is_reported_once() -> void:
	var s := _night()
	var rng := RandomNumberGenerator.new()
	_give(s, "host", "santelmo", 1)
	s.bless.offer["guest"] = {"n": 1, "ids": ["cracker", "sharp", "quick"]}
	s.bless.round = 1
	assert_eq(BlessRules.completes(s, "guest", "cracker"), "fireworks", "the card shows its gold line")
	var r := BlessRules.pick(s, "guest", 1, 0)
	assert_eq(r.synergy, "fireworks")
	assert_true(BlessRules.synergy(s, "fireworks"))
	s.bless.offer["guest"] = {"n": 2, "ids": ["cracker", "sharp", "quick"]}
	assert_eq(BlessRules.pick(s, "guest", 2, 0).synergy, "", "a second stack completes nothing new")
	var big := BlessRules.blast(s, "guest", 100)
	var plain := BlessRules.blast({"bless": {"got": {"guest": {"cracker": 1}}}}, "guest", 100)
	assert_true(int(big.dmg) > int(plain.dmg) and float(big.radius) == float(plain.radius) + 1.0 and big.burn)
	assert_true(rng != null)


func test_an_old_save_with_no_bless_reads_as_no_charms() -> void:
	var s := {"phase": "night"}
	assert_eq(BlessRules.stacks(s, "host", "sharp"), 0)
	assert_almost(BlessRules.foe_mult(s), 1.0)
	assert_eq(BlessRules.coins(s, 1, 10), 10)
	assert_true(BlessRules.offer(s, "host").is_empty())
	assert_eq(BlessRules.blast(s, "host", 100).dmg, 0)
	assert_almost(BlessRules.tower_mult(s), 1.0)
	assert_eq(BlessRules.pick(s, "host", 1, 0).result, "stale")
	var rng := RandomNumberGenerator.new()
	BlessRules.open_round(s, rng)   # makes its own state
	assert_true(s.has("bless"))


func test_auto_index_takes_the_rarest_and_the_leftmost_on_a_tie() -> void:
	assert_eq(BlessRules.auto_index(["sharp", "icecandy", "twin"]), 2)
	assert_eq(BlessRules.auto_index(["sharp", "twin", "angel"]), 1)
	assert_eq(BlessRules.auto_index(["sharp", "quick", "coins"]), 0)
	assert_eq(BlessRules.auto_index([]), -1)


func test_auto_all_closes_every_open_offer_once() -> void:
	var s := _night()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	BlessRules.open_round(s, rng)
	assert_eq(BlessRules.auto_all(s).size(), 2)
	assert_eq(BlessRules.auto_all(s).size(), 0, "nothing left to pick")


func test_card_rounds_come_every_siege_wave_and_never_on_a_story_night() -> void:
	for w in range(0, 12):
		assert_true(not BlessRules.round_due({}, w), "a story night deals no cards")
		assert_true(not BlessRules.round_due({"mode": ""}, w))
		assert_eq(BlessRules.round_due({"mode": "siege"}, w), w >= 1)
	assert_true(not BlessRules.round_due({"mode": 1}, 2), "a mode that is no text reads as the campaign")


func test_coins_foes_and_towers_scale_with_the_charms() -> void:
	var s := _night()
	_give(s, "host", "coins", 2)
	_give(s, "guest", "parol", 1)
	assert_eq(BlessRules.coins(s, 1, 10), 14)
	assert_eq(BlessRules.coins(s, 2, 10), 10)
	assert_eq(BlessRules.coins(s, 0, 10), 10, "a tower's kill pays the base")
	s.bless.round = 4
	assert_almost(BlessRules.foe_mult(s), 1.09)
	assert_almost(BlessRules.tower_mult(s), 1.12)
	assert_eq(BlessRules.thunder_every(1), 8)
	assert_eq(BlessRules.thunder_every(2), 6)
