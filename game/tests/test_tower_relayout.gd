extends TestCase
## TowerRules.relayout: towers follow their spot when the town's pad list changes.

var _pads := PackedVector3Array()
var _lot := 0
var _roof := 0


func _save() -> void:
	_pads = TowerRules.pad_positions
	_lot = TowerRules.lot_from
	_roof = TowerRules.roof_from


func _restore() -> void:
	TowerRules.pad_positions = _pads
	TowerRules.lot_from = _lot
	TowerRules.roof_from = _roof


## Plain town pads far from the store, so every pad is usable.
func _set_pads(pts: Array) -> void:
	var p := PackedVector3Array()
	for v in pts:
		p.append(Vector3(v[0], 0.0, v[1]))
	TowerRules.pad_positions = p
	TowerRules.lot_from = 1 << 30
	TowerRules.roof_from = 1 << 30


func _state() -> Dictionary:
	var s := StoreRules.new_game()
	s.money = 5000
	s.day = 6   # every path open (LaneReveal): these pads are anywhere
	s["tower_owned"] = TowerRules.ALL.duplicate()
	return s


func test_build_records_spot() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0]])
	var s := _state()
	assert_eq(TowerRules.build(s, 1, "cannon"), "ok")
	assert_eq(s.towers["1"].at, [-50.0, 9.0, 0.0])
	_restore()


func test_ground_tower_never_slides_onto_roof() -> void:
	_save()
	_set_pads([[-50.0, 4.0]])
	# A roof pad at 6 m height, 0.5 m from the old ground spot in XZ.
	TowerRules.pad_positions.append(Vector3(-50.0, 6.0, 20.5))
	TowerRules.roof_from = 1
	var s := _state()
	s["store_tier"] = 9   # the roof pad is open, so only the height rule keeps the tower off it
	s.towers["0"] = {"type": "wizard", "level": 1, "spent": 170, "at": [-50.0, 20.0, 0.25]}
	assert_eq(TowerRules.relayout(s), 170)
	assert_true(s.towers.is_empty())
	# A roof tower likewise stays up: its old spot only matches the roof pad.
	var r := _state()
	r.towers["1"] = {"type": "wizard", "level": 1, "spent": 170, "at": [-50.0, 20.5, 6.0]}
	assert_eq(TowerRules.relayout(r), 0)
	assert_true(r.towers.has("1"))
	_restore()


func test_legacy_tower_refunded() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0]])
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200}
	var money := int(s.money)
	assert_eq(TowerRules.relayout(s), 200)
	assert_true(s.towers.is_empty())
	assert_eq(int(s.money), money + 200)
	assert_eq(s.pads_v, TowerRules.PADS_V)
	assert_eq(s.relayout_refund, 200)
	_restore()


func test_tower_follows_its_spot() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0], [-50.0, 14.0]])
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 2, "spent": 370, "at": [-50.0, 14.0]}
	assert_eq(TowerRules.relayout(s), 0)
	assert_true(not s.towers.has("0"))
	assert_eq(int(s.towers["2"].level), 2)
	assert_eq(s.towers["2"].at, [-50.0, 14.0, 0.0])
	_restore()


func test_tower_slides_to_nearest_within_range() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0]])
	var s := _state()
	s.towers["0"] = {"type": "wizard", "level": 1, "spent": 170, "at": [-50.0, 10.5]}
	assert_eq(TowerRules.relayout(s), 0)
	assert_true(s.towers.has("1"))
	assert_true(not s.towers.has("0"))
	assert_true(not s.has("relayout_refund"))
	_restore()


func test_no_pad_near_refunds() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0]])
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200, "at": [-50.0, 30.0]}
	var money := int(s.money)
	assert_eq(TowerRules.relayout(s), 200)
	assert_true(s.towers.is_empty())
	assert_eq(int(s.money), money + 200)
	assert_eq(s.relayout_refund, 200)
	_restore()


func test_two_towers_never_share_a_pad() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 9.0], [-50.0, 11.0]])
	var s := _state()
	# Both stood at pad 1's spot: the one already keyed 1 stays, the other slides to the next closest free pad.
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200, "at": [-50.0, 9.0]}
	s.towers["1"] = {"type": "wizard", "level": 1, "spent": 170, "at": [-50.0, 9.0]}
	assert_eq(TowerRules.relayout(s), 0)
	assert_eq(s.towers.size(), 2)
	assert_eq(str(s.towers["1"].type), "wizard")
	assert_eq(str(s.towers["2"].type), "cannon")
	_restore()


func test_second_tower_refunded_when_no_free_pad() -> void:
	_save()
	_set_pads([[-50.0, 4.0], [-50.0, 20.0]])
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200, "at": [-50.0, 20.0]}
	s.towers["1"] = {"type": "wizard", "level": 1, "spent": 170, "at": [-50.0, 20.0]}
	assert_eq(TowerRules.relayout(s), 200)
	assert_eq(s.towers.size(), 1)
	assert_eq(str(s.towers["1"].type), "wizard")
	_restore()


func test_nothing_to_refund_leaves_no_flag() -> void:
	_save()
	_set_pads([[-50.0, 4.0]])
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200, "at": [-50.0, 4.0]}
	assert_eq(TowerRules.relayout(s), 0)
	assert_eq(s.pads_v, TowerRules.PADS_V)
	assert_true(not s.has("relayout_refund"))
	assert_true(s.towers.has("0"))
	var empty := _state()
	assert_eq(TowerRules.relayout(empty), 0)
	assert_eq(empty.pads_v, TowerRules.PADS_V)
	_restore()


func test_no_pads_yet_does_nothing() -> void:
	_save()
	TowerRules.pad_positions = PackedVector3Array()
	var s := _state()
	s.towers["0"] = {"type": "cannon", "level": 1, "spent": 200}
	assert_eq(TowerRules.relayout(s), 0)
	assert_eq(s.towers.size(), 1)
	assert_true(not s.has("pads_v"))
	_restore()
