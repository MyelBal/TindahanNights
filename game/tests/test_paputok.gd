extends TestCase
## Harbor town's tower, the Paputok Rack (#35 step 5d): unlocked only in the harbor, then kept; its strings
## burst into pops scattered around the creature.


func _save(town: String) -> Dictionary:
	return {"town": town, "day": 30, "money": 5000, "towers_v": TowerRules.TOWERS_V, "tower_owned": [], "loadout": ["turret"]}


func test_the_paputok_rack_unlocks_only_in_harbor_town() -> void:
	var s := _save("barangay")
	assert_eq(TowerRules.lock_tag(s, "paputok"), "Harbor town")
	assert_eq(TowerRules.unlock(s, "paputok"), "town")
	assert_eq(int(s.money), 5000, "a refused unlock costs nothing")
	s.town = "harbor"
	assert_eq(TowerRules.lock_tag(s, "paputok"), "Unlock ₱1200")
	assert_eq(TowerRules.unlock(s, "paputok"), "ok")
	assert_eq(int(s.money), 3800)
	assert_eq(TowerRules.unlock(s, "paputok"), "owned", "a second press buys nothing")
	assert_eq(int(s.money), 3800)
	s.town = "barangay"
	assert_true(TowerRules.owned(s, "paputok"), "once bought it is kept in every town")


func test_an_unknown_town_reads_as_the_barangay_so_the_gate_stays_shut() -> void:
	var s := _save("atlantis")
	assert_eq(TowerRules.unlock(s, "paputok"), "town")


func test_a_string_pops_around_the_creature_and_each_pop_counts() -> void:
	var aim := Vector3(2, 0.9, 5)
	var spots := TowerRules.pop_spots(aim, 6, 1.8)
	assert_eq(spots.size(), 6)
	var nearest := 99.0
	for p in spots:
		assert_true(p.distance_to(aim) <= 1.8 + 0.001, "%s lands within the scatter" % p)
		assert_almost(p.y, aim.y)
		nearest = minf(nearest, p.distance_to(aim))
	assert_almost(spots[0].distance_to(aim), nearest)
	assert_eq(TowerRules.pop_spots(aim, 0, 1.8).size(), 0)
	assert_eq(TowerRules.pop_spots(aim, 6, 1.8), TowerRules.pop_spots(aim, 6, 1.8))
	assert_almost(TowerRules.dps("paputok", 1), 8.0 * 0.8 * 4.0)
	assert_true(TowerRules.effects_text(TowerRules.stats("paputok", 3, "b")).contains("12 pops"))


func test_the_rack_is_a_ground_tower_with_a_judas_belt_blueprint() -> void:
	assert_eq(TowerRules.hits_air("paputok"), false)
	assert_eq(LootRules.BRANCH_BP.paputok, "bp_judas")
	assert_true(LootRules.BLUEPRINTS.has("bp_judas"))
	assert_eq(TowerRules.grade("paputok"), 3)
	assert_eq(TowerRules.display_name("paputok", 3, "a"), "Dragon Dance")
	assert_eq(TowerRules.display_name("paputok", 3, "b"), "Judas Belt")
