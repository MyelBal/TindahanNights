extends TestCase
## Town events: how many a day, which ones, how long, the lucky customer, the rate hooks and that an empty
## state changes no rule.

const DAY := StoreRules.DAY_SECONDS


func _s(day := 1) -> Dictionary:
	var s := StoreRules.new_game()
	s.day = day
	s.phase = "day"
	s.log = {"sales": 0, "tips": 0}
	return s


func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r


## Runs a whole day in 1-second steps; returns the ids that started.
func _run_day(s: Dictionary, r: RandomNumberGenerator) -> Array:
	var started := []
	s.clock = 0.0
	while s.clock < 0.99:
		s.clock += 1.0 / DAY
		for e in EventRules.tick(s, r):
			if e[0] == "town_event":
				started.append(e[1].id)
	return started


func test_at_most_two_a_day_and_day_one_is_lucky() -> void:
	for seed_ in 300:
		var d1 := _run_day(_s(1), _rng(seed_))
		assert_eq(d1, ["lucky"], "day 1, seed %d" % seed_)
		var s := _s(3)
		s.pets = {"dog": {"bond": 0, "today": 0}}
		var started := _run_day(s, _rng(seed_))
		assert_true(started.size() >= 1 and started.size() <= 2, "seed %d: %s" % [seed_, str(started)])
		if started.size() == 2:
			assert_true(started[0] != started[1], "never twice running")


func test_never_the_last_one_again_across_days() -> void:
	var s := _s(2)
	s.pets = {"dog": {}}
	var r := _rng(7)
	var last := ""
	for day in range(2, 80):
		s.day = day
		var started := _run_day(s, r)
		if not started.is_empty():
			assert_true(started[0] != last, "day %d began with %s again" % [day, last])
			last = started[-1]


func test_pat_never_without_pets() -> void:
	var s := _s(5)
	for seed_ in 300:
		assert_true(EventRules.pick(s, _rng(seed_)) != "pat", "seed %d" % seed_)


func test_starts_inside_the_windows_and_ends_on_time() -> void:
	var s := _s(3)
	var r := _rng(11)
	var began := -1.0
	var ended := -1.0
	s.clock = 0.0
	while s.clock < 0.84:
		s.clock += 0.5 / DAY
		for e in EventRules.tick(s, r):
			if e[0] == "town_event" and began < 0.0:
				began = s.clock
				assert_true(s.clock >= 0.25 and s.clock <= 0.41, "first window: %f" % s.clock)
				assert_almost(float(e[1].until) - s.clock, float(EventRules.EVENTS[e[1].id].sec) / DAY, 0.002)
			elif e[0] == "town_event_end" and ended < 0.0:
				ended = s.clock
	assert_true(began > 0.0 and ended > began, "it began and it ended")
	assert_true(ended - began <= 60.0 / DAY + 0.01)


func test_nothing_starts_late_or_off_the_day_phase() -> void:
	var s := _s(3)
	s.clock = 0.9
	s.event_plan = {"day": 3, "at": [0.5]}
	assert_eq(EventRules.tick(s, _rng(1)), [], "after 0.85 nothing starts")
	assert_eq(s.event_plan.at, [], "and the slot is spent")
	s.phase = "night"
	s.event_plan = {"day": 3, "at": [0.1]}
	assert_eq(EventRules.tick(s, _rng(1)), [], "only by day")


func test_lucky_is_marked_won_once_and_not_by_an_angry_leave() -> void:
	var s := _s(1)
	s.queue = [{"id": 5, "name": "Aling Rosa", "state": "waiting"}, {"id": 6, "name": "Mang Kanor", "state": "waiting", "disguised": true}]
	EventRules.plan(s, _rng(1))
	EventRules.start(s, "lucky", _rng(1))
	var mark := EventRules.tick(s, _rng(1))
	assert_eq(mark[0][0], "town_event_mark")
	assert_eq(int(s.event.cid), 5, "the aswang is never the lucky one")
	assert_true(s.queue[0].lucky)
	s.gone = {5: true}
	var before := int(s.money)
	var won := EventRules.tick(s, _rng(1))
	assert_eq(won[0][0], "town_event_won")
	assert_eq(int(s.money) - before, 60)
	assert_eq(int(s.log.tips), 60)
	assert_eq(EventRules.tick(s, _rng(1)).size() >= 0, true)
	assert_eq(int(s.money) - before, 60, "paid once")
	var s2 := _s(1)
	s2.queue = [{"id": 9, "name": "Lola", "state": "waiting"}]
	EventRules.plan(s2, _rng(1))
	EventRules.start(s2, "lucky", _rng(1))
	EventRules.tick(s2, _rng(1))
	s2.gone = {9: false}
	var lost := EventRules.tick(s2, _rng(1))
	assert_eq(lost[0], ["town_event_end", {"id": "lucky", "got": 0}])
	assert_eq(int(s2.money), StoreRules.START_MONEY, "an angry leave pays nothing")


func test_lucky_waits_for_a_customer_to_arrive() -> void:
	var s := _s(1)
	EventRules.plan(s, _rng(1))
	EventRules.start(s, "lucky", _rng(1))
	assert_eq(EventRules.tick(s, _rng(1)), [], "no one yet")
	assert_eq(int(s.event.cid), -1)
	s.queue = [{"id": 2, "name": "Tito", "state": "waiting"}]
	assert_eq(EventRules.tick(s, _rng(1))[0][0], "town_event_mark")


func test_rates_are_one_for_an_empty_state_and_an_unknown_id() -> void:
	var s := StoreRules.new_game()
	assert_eq(EventRules.pace_mult(s), 1.0)
	assert_eq(EventRules.patience_rate(s), 1.0)
	assert_eq(EventRules.sale_bonus(s), 0)
	assert_eq(EventRules.climb(s), 1)
	assert_true(not s.has("combo"), "reading a rate never makes a combo")
	s.event = {"id": "from_the_future", "until": 1.0}
	assert_eq(EventRules.now(s), "")
	assert_eq(EventRules.start(s, "nonsense", _rng(1)), [])


func test_each_event_bends_its_own_rule() -> void:
	var s := _s(2)
	EventRules.start(s, "merienda", _rng(1))
	assert_eq(EventRules.pace_mult(s), 0.5)
	assert_eq(EventRules.sale_bonus(s), 3)
	s.event = {}
	EventRules.start(s, "brownout", _rng(1))
	assert_eq(EventRules.patience_rate(s), 0.7)
	assert_eq(EventRules.sale_bonus(s), 5)
	s.event = {}
	EventRules.start(s, "fiesta", _rng(1))
	assert_eq(EventRules.patience_rate(s), 0.0)
	assert_eq(EventRules.sale_bonus(s), 6)
	s.event = {}
	EventRules.start(s, "bingo", _rng(1))
	assert_eq(EventRules.climb(s), 2)
	s.clock = 0.99
	assert_eq(EventRules.now(s), "", "over when the clock passes until")


func test_a_fever_stops_patience_too() -> void:
	var s := _s(2)
	ComboRules.state(s).fever_until = 0.5
	assert_eq(EventRules.patience_rate(s), 0.0)


func test_belly_rub_pays_once_and_fills_the_bar() -> void:
	var s := _s(3)
	s.pets = {"dog": {"bond": 0, "today": 0}}
	EventRules.start(s, "pat", _rng(1))
	var before := int(s.money)
	var ev := EventRules.on_pet(s)
	assert_eq(ev[0][0], "town_event_won")
	assert_eq(int(s.money) - before, 30)
	assert_eq(int(s.combo.pips), ComboRules.FEVER_PIPS)
	assert_eq(EventRules.on_pet(s), [], "once")
	var bare := _s(3)
	EventRules.start(bare, "pat", _rng(1))
	assert_eq(EventRules.on_pet(bare), [], "no pet, no belly rub")


func test_a_sale_in_an_event_pays_its_bonus_and_bingo_doubles_the_climb() -> void:
	var s := _s(2)
	EventRules.start(s, "merienda", _rng(1))
	var ev := DayFun.on_result(s, "cash", {"result": "ok"}, 1)
	assert_eq(ev[0][1].pesos, 3, "x1 combo pays 0, the event 3")
	assert_eq(int(s.money), StoreRules.START_MONEY + 3)
	var b := _s(2)
	EventRules.start(b, "bingo", _rng(1))
	assert_eq(DayFun.on_result(b, "cash", {"result": "ok"}, 1)[0][1].n, 2)


func test_a_day_with_no_event_is_todays_economy() -> void:
	# The hooks leave StoreRules.tick exactly as it was: the same seed gives the same day, event rates or not.
	var a := _real_day()
	var b := _real_day()
	var ra := _rng(99)
	var rb := _rng(99)
	for i in 600:
		StoreRules.tick(a, 1.0, ra)
		StoreRules.tick(b, 1.0, rb)
	assert_eq(a.queue.size(), b.queue.size())
	assert_eq(a.clock, b.clock)
	assert_true(not a.has("combo") and not a.has("event"), "reading rates made no state")


func _real_day() -> Dictionary:
	var s := StoreRules.new_game()
	s.day = 2
	StoreRules.start_day(s)
	return s


func test_only_the_customer_the_running_lucky_event_waits_on_is_marked() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.queue = [{"id": 4, "name": "A", "state": "waiting"}, {"id": 9, "name": "B", "state": "waiting"}]
	EventRules.plan(s, _rng(1))
	EventRules.start(s, "lucky", _rng(1))
	EventRules.tick(s, _rng(1))
	assert_true(EventRules.is_lucky(s, s.queue[1]), "the last in line")
	assert_true(not EventRules.is_lucky(s, s.queue[0]))
	var marked: Dictionary = s.queue[1]
	s.clock = float(s.event.until)
	assert_true(not EventRules.is_lucky(s, marked), "over: no star left behind")


func test_the_brownout_leaves_a_share_of_each_light() -> void:
	assert_eq(BrownoutLook.left(0.22, 0.0), 1.0)
	assert_true(is_equal_approx(BrownoutLook.left(0.22, 1.0), 0.22))
	assert_true(is_equal_approx(BrownoutLook.left(0.22, 5.0), 0.22), "clamped")
