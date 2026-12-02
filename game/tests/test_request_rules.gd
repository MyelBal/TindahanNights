extends TestCase
## What the host takes from a player: RequestRules, and the rules that used to trust what a click said.


func test_every_action_the_host_handles_has_a_spec_and_the_other_way_round() -> void:
	var src := FileAccess.get_file_as_string("res://autoload/game_state.gd").replace("\r\n", "\n")
	var body := src.get_slice("\n\tmatch action:\n", 1).get_slice("\n\tr[\"action\"] = action", 0)
	var re := RegEx.create_from_string("(?m)^\t\t\"([a-z_]+)\":")
	var handled := {}
	for m in re.search_all(body):
		handled[m.get_string(1)] = true
	assert_true(handled.size() > 40, "found the actions (%d)" % handled.size())
	for a in handled:
		assert_true(RequestRules.SPEC.has(a), "%s is handled but has no spec: it would always be refused" % a)
	for a in RequestRules.SPEC:
		assert_true(handled.has(a), "%s has a spec but nothing handles it" % a)


func test_anything_else_is_refused() -> void:
	assert_eq(RequestRules.refusal("take", ["kape"], "day"), "")
	assert_eq(RequestRules.refusal("give_me_money", [], "day"), "unknown")
	assert_eq(RequestRules.refusal("take", [], "day"), "args", "a missing argument")
	assert_eq(RequestRules.refusal("take", ["kape", 1], "day"), "args", "an extra one")
	assert_eq(RequestRules.refusal("take", [5], "day"), "args", "a wrong type")
	assert_eq(RequestRules.refusal("take", ["gold"], "day"), "args", "not a product")
	assert_eq(RequestRules.refusal("pet", ["dragon"], "day"), "args", "not a pet")
	assert_eq(RequestRules.refusal("pet_drop", [0.0, NAN, 0.0], "day"), "args", "not a number")
	assert_eq(RequestRules.refusal("pet_drop", [0.0, INF, 0.0], "day"), "args", "not finite")
	assert_eq(RequestRules.refusal("cash", [1 << 40], "day"), "args", "a huge number")
	assert_eq(RequestRules.refusal("pet_name", ["queenchie", "x".repeat(65)], "day"), "args", "a huge text")
	assert_eq(RequestRules.refusal("build", [1, "turret"], "day"), "phase", "towers are for the night")
	assert_eq(RequestRules.refusal("build", [1, "turret"], "night"), "")


func test_a_tower_needs_a_real_pad_and_to_be_unlocked() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	var pads := TowerRules.pad_positions
	TowerRules.pad_positions = PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 0)])
	assert_eq(TowerRules.build(s, 2, "turret"), "closed", "past the last pad: a tower nobody can see or sell")
	assert_eq(TowerRules.build(s, -1, "turret"), "closed")
	var locked := ""
	for t in TowerRules.ALL:
		if not TowerRules.owned(s, t):
			locked = t
	assert_eq(TowerRules.build(s, 0, locked), "locked")
	assert_eq(s.money, 99999)
	TowerRules.pad_positions = pads
	assert_eq(TowerRules.equip(s, "nonsense", 0), "bad", "an unknown tower in the loadout broke the hotbar")


func test_one_click_upgrades_a_tower_once() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	s.towers = {"0": {"type": "turret", "level": 1, "spent": 100}}
	assert_eq(TowerRules.upgrade(s, 0, "a", 1), "ok")
	var left := int(s.money)
	assert_eq(TowerRules.upgrade(s, 0, "a", 1), "stale", "the second click of a double click")
	assert_eq(int(s.money), left)


func test_goods_handed_over_cannot_come_back() -> void:
	var s := _paying()
	var shelf := int(s.shelf.kape)
	assert_eq(StoreRules.return_item(s, "kape"), "busy")
	assert_eq(StoreRules.take_item(s, "kape"), "busy")
	assert_eq(int(s.shelf.kape), shelf, "taking them back and still being paid was free goods")
	s.staff = {"tindera": true}
	var on := StaffRules.tindera_on(s)
	assert_eq(StaffRules.toggle_tindera(s, on), on, "nor by calling the tindera over")
	assert_eq(int(s.tray.kape), 1)


func test_change_cannot_be_more_than_the_money() -> void:
	var s := _paying()
	s.money = 100
	var c: Dictionary = s.queue[0]
	var r := StoreRules.resolve_cash(s, int(c.paid) - int(c.total) + 50000)
	assert_eq(r.result, "till")
	assert_eq(int(s.money), 100, "money never goes below zero")
	assert_eq(s.queue.size(), 1, "the customer still waits for their change")


func test_crates_cannot_be_bought_backwards() -> void:
	var s := StoreRules.new_game()
	var m := int(s.money)
	assert_eq(StoreRules.buy_crates(s, "kape", -5), false)
	assert_eq(StoreRules.buy_crates(s, "kape", 0), false)
	assert_eq(StoreRules.buy_crates(s, "gold", 1), false)
	assert_eq(int(s.money), m)


func _paying() -> Dictionary:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.queue = [{"id": 1, "state": "paying", "pay": "cash", "paid": 100, "total": 20, "order": {"kape": 1}, "patience": 5.0,
		"max_patience": 10.0, "seed": 1, "served_at": 0.0, "name": "Test"}]
	s.tray = {"kape": 1}
	return s


# Overnight QA 2026-12-02: a store at ₱0 with nothing to sell could never earn again.
func test_a_broke_empty_store_gets_a_box_to_start_over() -> void:
	var s := StoreRules.new_game()
	s.day = 12
	s.money = 0
	for pid in s.shelf:
		s.shelf[pid] = 0
		s.bodega[pid] = 0
	StoreRules.start_day(s)
	var sent: Array = s.log.supplier_help
	assert_eq(sent.size(), StoreRules.HELP_KINDS)
	for pid in sent:
		assert_eq(int(s.bodega[pid]), Catalog.CRATE_UNITS)
	StoreRules.start_day(s)
	assert_eq(s.log.supplier_help, [], "not while there is stock")
	var t := StoreRules.new_game()
	t.money = 0
	StoreRules.start_day(t)
	assert_eq(t.log.supplier_help, [], "a stocked store gets nothing")
