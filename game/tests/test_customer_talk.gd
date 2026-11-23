extends TestCase


func test_lines_are_deterministic_and_suki_has_its_own() -> void:
	assert_eq(CustomerTalk.line("order", 5), CustomerTalk.line("order", 5))
	assert_true(CustomerTalk.line("order", 5) != "")
	assert_true(CustomerTalk.LINES.order_suki.has(CustomerTalk.line("order", 5, true)))
	assert_true(CustomerTalk.LINES.cash.has(CustomerTalk.line("cash", 7, true)), "no suki variant falls back")
	assert_true(CustomerTalk.line("order", -9) != "", "negative seeds work")


func test_third_happy_visit_makes_a_suki() -> void:
	var s := {"day": 1}
	assert_true(not CustomerTalk.visit(s, "Aling Nena"))
	assert_true(not CustomerTalk.visit(s, "Aling Nena"), "same day does not count twice")
	assert_eq(CustomerTalk.visits(s, "Aling Nena"), 1)
	s.day = 2
	assert_true(not CustomerTalk.visit(s, "Aling Nena"))
	assert_true(not CustomerTalk.is_suki(s, "Aling Nena"))
	s.day = 3
	assert_true(CustomerTalk.visit(s, "Aling Nena"))
	assert_true(CustomerTalk.is_suki(s, "Aling Nena"))
	s.day = 4
	assert_true(not CustomerTalk.visit(s, "Aling Nena"), "only announced once")
	assert_eq(CustomerTalk.suki_count(s), 1)


func test_suki_customers_wait_longer() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var c := StoreRules.make_customer(s, rng)
	s.suki = {c.name: CustomerTalk.SUKI_VISITS}
	rng.seed = 3
	s.next_id = 0
	var c2 := StoreRules.make_customer(s, rng)
	assert_true(c2.suki)
	assert_true(not c.get("suki", false))
	assert_almost(float(c2.max_patience), float(c.max_patience) * CustomerTalk.SUKI_PATIENCE)



func _aswang_day() -> Dictionary:
	var s := StoreRules.new_game()
	s.day = 3
	StoreRules.start_day(s)
	s.spawn_timer = 999.0
	s.queue.append({"id": 9, "seed": 1, "name": "Lola Pilar", "order": {"kape": 1}, "total": 10, "pay": "cash",
		"paid": 20, "state": "waiting", "patience": 60.0, "max_patience": 60.0, "served_at": 0.0, "disguised": true})
	s.queue.append({"id": 10, "seed": 2, "name": "Totoy", "order": {"kape": 1}, "total": 10, "pay": "cash",
		"paid": 20, "state": "waiting", "patience": 60.0, "max_patience": 60.0, "served_at": 0.0})
	return s


func test_disguise_chance_grows_from_day_two() -> void:
	assert_eq(StoreRules.disguise_chance(1), 0.0)
	assert_true(StoreRules.disguise_chance(2) > 0.0)
	assert_true(StoreRules.disguise_chance(30) <= 0.18)


func test_shutter_sends_the_aswang_away() -> void:
	var s := _aswang_day()
	var hp := int(s.store_hp)
	assert_true(StoreRules.toggle_shutter(s))
	assert_eq(StoreRules.handover(s, 1), "shutter", "no serving with the shutter down")
	var rng := RandomNumberGenerator.new()
	var ev := StoreRules.tick(s, StoreRules.SHUTTER_LEAVE_SEC + 0.1, rng)
	assert_true(ev.has("aswang_left"))
	assert_eq(s.queue.size(), 1, "the real customer stays")
	assert_eq(int(s.store_hp), hp)


func test_serving_the_aswang_reveals_it() -> void:
	var s := _aswang_day()
	var hp := int(s.store_hp)
	var rep := int(s.rep)
	StoreRules.take_item(s, "kape")
	assert_eq(StoreRules.handover(s, 1), "revealed")
	assert_eq(int(s.store_hp), hp - StoreRules.REVEAL_STORE_DMG)
	assert_true(int(s.rep) < rep)
	assert_true(s.queue.is_empty(), "everyone ran away")


func test_tindera_never_serves_an_aswang() -> void:
	var s := _aswang_day()
	s.staff = {"tindera": true}
	var r := RandomNumberGenerator.new()
	for i in 100:
		StaffRules.tick(s, 0.1, r)
	assert_true(s.get("tindera_job", {}).is_empty())


func test_names_have_fitting_sex_and_age() -> void:
	assert_eq(CustomerTalk.person("Mang Kanor"), ["m", "adult"])
	assert_eq(CustomerTalk.person("Lola Pilar"), ["f", "elder"])
	assert_eq(CustomerTalk.voice_of("Bunso"), "kid")
	for n in StoreRules.CUSTOMER_NAMES:
		assert_true(CustomerTalk.PEOPLE.has(n), n + " has a profile")
	assert_true(Babble.base_hz(3, false, "m_adult") < Babble.base_hz(3, false, "f_adult"), "men lower than women")
	assert_true(Babble.base_hz(3, false, "kid") > Babble.base_hz(3, false, "f_young"), "kids highest")


func test_no_patience_lost_while_walking_in_or_while_the_tindera_serves() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	var rng := RandomNumberGenerator.new()
	var c := StoreRules.make_customer(s, rng)
	s.queue.append(c)
	var p0 := float(c.patience)
	StoreRules.tick(s, StoreRules.WALK_IN_SEC - 0.5, rng)
	assert_eq(float(c.patience), p0, "walking up costs no patience")
	StoreRules.tick(s, 1.0, rng)
	c.claimed = true
	var p1 := float(c.patience)
	for i in 30:
		StoreRules.tick(s, 1.0, rng)
	assert_eq(float(c.patience), p1, "being served by the tindera costs no patience")
