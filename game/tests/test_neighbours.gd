extends TestCase


func _store(day: int) -> Dictionary:
	var s := StoreRules.new_game()
	s.day = day
	StoreRules.start_day(s)
	s.spawn_timer = 999.0
	return s


## A happy customer with this name at the counter, finished through the real sale code.
func _serve(s: Dictionary, name: String, patience_frac := 1.0) -> void:
	s.queue.clear()
	s.queue.append({"id": 300 + int(s.get("next_id", 1)), "seed": 1, "name": name, "order": {"kape": 1}, "total": 10,
		"pay": "cash", "paid": 10, "state": "paying", "patience": 60.0 * patience_frac, "max_patience": 60.0,
		"served_at": 0.0})
	s.next_id += 1
	StoreRules._finish_sale(s, s.queue[0])


func test_no_story_before_day_two() -> void:
	var s := _store(1)
	_serve(s, "Lola Pilar")
	assert_eq(NeighbourRules.steps(s, "radio"), 0)
	assert_eq(NeighbourRules.served(s, "Lola Pilar"), "")


func test_three_happy_days_finish_the_radio_and_pay_once() -> void:
	var s := _store(2)
	var money := int(s.money)
	for day in [2, 3, 4]:
		s.day = day
		_serve(s, "Lola Pilar", 0.4)   # happy but too slow for a tip, so only the gift moves the money
	assert_eq(NeighbourRules.steps(s, "radio"), 3)
	assert_eq(s.story_keepsakes, ["radio"])
	assert_eq(int(s.money) - money, NeighbourRules.GIFT_PESOS, "only the gift (the sale was free of money)")
	s.day = 5
	_serve(s, "Lola Pilar", 0.4)
	assert_eq(NeighbourRules.steps(s, "radio"), 3, "a finished story stays finished")
	assert_eq(int(s.money) - money, NeighbourRules.GIFT_PESOS)
	assert_eq(s.story_keepsakes.size(), 1)


func test_two_visits_in_one_day_are_one_step() -> void:
	var s := _store(2)
	_serve(s, "Lola Pilar")
	_serve(s, "Lola Pilar")
	assert_eq(NeighbourRules.steps(s, "radio"), 1)
	assert_eq(NeighbourRules.served(s, "Lola Pilar"), "")


func test_an_unhappy_visit_moves_nothing() -> void:
	var s := _store(2)
	_serve(s, "Lola Pilar", 0.1)
	assert_eq(NeighbourRules.steps(s, "radio"), 0)
	_serve(s, "Lola Pilar", 0.9)
	assert_eq(NeighbourRules.steps(s, "radio"), 1)


func test_each_story_starts_on_its_own_day() -> void:
	var s := _store(2)
	assert_eq(NeighbourRules.served(s, "Totoy"), "", "Totoy starts on day 3")
	s.day = 3
	assert_eq(NeighbourRules.served(s, "Totoy"), "puppy")
	assert_eq(NeighbourRules.served(s, "Kuya Ben"), "", "Kuya Ben starts on day 4")


func test_a_disguised_aswang_is_never_a_neighbour() -> void:
	var s := _store(4)
	for id in [3, 6, 9, 12]:
		assert_eq(NeighbourRules.guest(s, {"id": id, "name": "Mang Isko", "disguised": true}), "Mang Isko")
	assert_eq(s.get("story_sent", {}), {}, "and nothing was spent on it")


func test_guest_sends_each_neighbour_at_most_once_a_day() -> void:
	var s := _store(4)
	var sent := []
	for id in range(3, 60, 3):
		var n := NeighbourRules.guest(s, {"id": id, "name": "Mang Isko"})
		if n != "Mang Isko":
			sent.append(n)
	assert_eq(sent.size(), 3, "the three neighbours, once each")
	assert_eq(sent.size(), sent.duplicate().filter(func(x): return sent.count(x) == 1).size())
	assert_eq(NeighbourRules.guest(s, {"id": 4, "name": "Neneng"}), "Neneng", "ids not divisible by 3 keep their name")
	s.day = 5
	assert_true(NeighbourRules.guest(s, {"id": 3, "name": "Neneng"}) != "Neneng", "a new day sends them again")


func test_a_told_neighbour_is_not_sent_again_that_day() -> void:
	var s := _store(2)
	assert_eq(NeighbourRules.guest(s, {"id": 3, "name": "Neneng"}), "Lola Pilar")
	_serve(s, "Lola Pilar")
	assert_eq(NeighbourRules.guest(s, {"id": 6, "name": "Neneng"}), "Neneng", "told today, nobody else is due on day 2")


func test_harbor_sends_nobody() -> void:
	var s := _store(6)
	s.town = "harbor"
	for id in range(3, 30, 3):
		assert_eq(NeighbourRules.guest(s, {"id": id, "name": "Ah Ping"}), "Ah Ping")
	assert_eq(NeighbourRules.served(s, "Lola Pilar"), "")


func test_guest_rolls_no_dice() -> void:
	var a := _store(4)
	var b := _store(4)
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 11
	r2.seed = 11
	var plain := StoreRules.make_customer(a, r1)
	b.next_id = 3   # the neighbour's slot
	var spot := StoreRules.make_customer(b, r2)
	assert_eq(plain.seed, spot.seed, "the same random stream whether or not a neighbour is sent")


func test_lines_are_short_and_names_are_real_people() -> void:
	for st in NeighbourRules.STORIES:
		assert_eq(st.lines.size(), 3)
		assert_true(CustomerTalk.PEOPLE.has(st.name), "%s is a known person" % st.name)
		assert_true(CustomerTalk.names("barangay").has(st.name), "%s lives in the barangay" % st.name)
		for l in st.lines:
			assert_true(str(l).length() <= 80, "'%s' fits two lines" % l)
		assert_true(NeighbourRules.keepsake_name(st.keepsake) != "")


func test_a_broken_save_neither_crashes_nor_pays() -> void:
	var s := _store(5)
	s.story_steps = {"radio": 99, "nope": 1}
	var money := int(s.money)
	assert_eq(NeighbourRules.steps(s, "radio"), 3)
	assert_eq(NeighbourRules.served(s, "Lola Pilar"), "")
	assert_eq(int(s.money), money)
	s.story_steps = "garbage"
	s.story_days = 7
	assert_eq(NeighbourRules.served(s, "Totoy"), "puppy", "garbage is read as nothing told yet")
	assert_eq(NeighbourRules.steps(s, "puppy"), 1)
	s.story_keepsakes = {"x": 1}
	NeighbourRules.add_keepsake(s, "caps")
	assert_eq(s.story_keepsakes, ["caps"])
	assert_eq(NeighbourRules.keepsakes({"story_keepsakes": ["zzz", "caps", "lantern"]}), ["lantern", "caps"])
