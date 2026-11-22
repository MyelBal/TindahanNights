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
