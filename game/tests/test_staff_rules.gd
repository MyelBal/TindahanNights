extends TestCase


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return r


func test_hire_and_wages() -> void:
	var s := StoreRules.new_game()
	assert_eq(StaffRules.hire(s, "tindera"), "ok")
	assert_eq(s.money, 200)
	assert_eq(StaffRules.hire(s, "tindera"), "hired")
	assert_eq(StaffRules.pay_wages(s).size(), 0)
	assert_eq(s.money, 120)
	s.money = 10
	assert_eq(StaffRules.pay_wages(s), ["tindera"])
	assert_eq(s.staff.tindera, false)


func test_tindera_serves_a_waiting_customer() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	s.queue.append({"id": 1, "seed": 0, "name": "Totoy", "order": {"kape": 2}, "total": 20, "pay": "cash",
		"paid": 50, "state": "waiting", "patience": 99.0, "max_patience": 99.0, "served_at": 0.0})
	var r := _rng()
	var ev: Array = []
	for i in 80:
		ev.append_array(StaffRules.tick(s, 0.1, r))
	assert_true(ev.has("staff_served"))
	assert_true(s.queue.is_empty())
	assert_true(s.money >= 520)


func test_restocker_refills_low_shelves() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"restocker": true}
	s.shelf.kape = 1
	for i in 90:
		StaffRules.tick(s, 0.1, _rng())
	assert_eq(s.shelf.kape, 8)
