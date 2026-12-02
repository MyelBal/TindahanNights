extends TestCase


func _state(money := 1000) -> Dictionary:
	return {"money": money, "towers": {}, "day": 6, "phase": "night"}   # night 6: every path is open (LaneReveal)


func test_build_spends_money_and_takes_pad() -> void:
	var s := _state()
	assert_eq(TowerRules.build(s, 3, "turret"), "ok")
	assert_eq(s.money, 880)
	assert_eq(TowerRules.build(s, 3, "salt"), "taken")
	assert_eq(TowerRules.build(s, 4, "nope"), "bad")


func test_build_needs_money() -> void:
	var s := _state(50)
	assert_eq(TowerRules.build(s, 0, "cannon"), "money")
	assert_true(s.towers.is_empty())


func test_upgrade_to_evolve_then_max() -> void:
	var s := _state(2000)
	TowerRules.build(s, 0, "wizard")
	assert_eq(TowerRules.upgrade(s, 0), "ok")
	assert_eq(TowerRules.upgrade(s, 0), "evolved")
	assert_eq(s.towers["0"].level, 3)
	assert_eq(TowerRules.display_name("wizard", 3), "Tesla Albularyo")
	assert_eq(TowerRules.upgrade(s, 0), "max")
	assert_eq(s.towers["0"].spent, 170 + 150 + 380)


func test_evolve_is_a_damage_spike() -> void:
	for t in TowerRules.ORDER:
		if t == "salt":
			continue
		assert_true(TowerRules.dps(t, 3) > TowerRules.dps(t, 2) * 1.6, t + " evolve is not a spike")
		assert_true(TowerRules.dps(t, 2) > TowerRules.dps(t, 1), t + " level 2 is not better")


func test_sell_refunds_seventy_percent() -> void:
	var s := _state()
	TowerRules.build(s, 1, "turret")
	TowerRules.upgrade(s, 1)
	assert_eq(TowerRules.sell(s, 1), int((120 + 110) * 0.7))
	assert_true(s.towers.is_empty())


func test_targets_furthest_enemy_in_range() -> void:
	var enemies := [
		{"pos": Vector3(3, 0, 0), "progress": 5.0},
		{"pos": Vector3(20, 0, 0), "progress": 50.0},
		{"pos": Vector3(0, 0, 4), "progress": 9.0},
	]
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 7.0, enemies), 2)
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 2.0, enemies), -1)


func test_target_modes() -> void:
	var enemies := [
		{"pos": Vector3(1, 0, 0), "progress": 2.0, "hp": 30},
		{"pos": Vector3(5, 0, 0), "progress": 9.0, "hp": 10},
		{"pos": Vector3(0, 0, 3), "progress": 4.0, "hp": 200},
	]
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 7.0, enemies, "first"), 1)
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 7.0, enemies, "strong"), 2)
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 7.0, enemies, "near"), 0)
	var s := {"money": 999, "towers": {}}
	TowerRules.build(s, 0, "turret")
	assert_eq(TowerRules.cycle_mode(s, 0), "strong")
	assert_eq(TowerRules.cycle_mode(s, 0), "near")
	assert_eq(TowerRules.cycle_mode(s, 0), "first")


func test_shooter_ids_never_collide_with_peers() -> void:
	assert_true(TowerRules.shooter_id(0) < 0)
	assert_true(TowerRules.shooter_id(7) != TowerRules.shooter_id(8))


func test_evolve_branch_b_is_a_different_form() -> void:
	var s := {"money": 5000, "towers": {}}
	TowerRules.build(s, 0, "turret")
	TowerRules.upgrade(s, 0)
	assert_eq(TowerRules.upgrade(s, 0, "b"), "blueprint", "branch B is locked without its blueprint")
	s.blueprints = {"bp_sniper": true}
	assert_eq(TowerRules.upgrade(s, 0, "b"), "evolved")
	var t: Dictionary = s.towers["0"]
	assert_eq(TowerRules.branch_of(t), "b")
	assert_eq(TowerRules.display_name("turret", 3, "b"), "Sumpit Sniper")
	assert_true(TowerRules.stats("turret", 3, "b").range > TowerRules.stats("turret", 3, "a").range)
	assert_eq(t.spent, 120 + 110 + 320)


func test_every_line_has_two_evolutions_and_level_1_2_ignore_branch() -> void:
	for type in TowerRules.ORDER:
		assert_true(TowerRules.display_name(type, 3, "a") != TowerRules.display_name(type, 3, "b"))
		assert_true(TowerRules.dps(type, 3, "b") > TowerRules.dps(type, 2))
		assert_eq(TowerRules.stats(type, 2, "b"), TowerRules.stats(type, 2))
		assert_true(TowerRules.blurb(type, "a") != "" and TowerRules.blurb(type, "b") != "")
	var s := {"money": 5000, "towers": {}}
	TowerRules.build(s, 1, "salt")
	TowerRules.upgrade(s, 1)
	TowerRules.upgrade(s, 1)
	assert_eq(TowerRules.branch_of(s.towers["1"]), "a")



func test_cannons_cannot_hit_flyers() -> void:
	var enemies := [
		{"pos": Vector3(1, 0, 0), "progress": 9.0, "hp": 50, "air": true},
		{"pos": Vector3(2, 0, 0), "progress": 3.0, "hp": 50},
	]
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 5.0, enemies, "first", true), 0)
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 5.0, enemies, "first", TowerRules.hits_air("cannon")), 1)
	assert_true(TowerRules.hits_air("wizard") and TowerRules.hits_air("turret") and TowerRules.hits_air("salt"))
	assert_eq(TowerRules.pick_target(Vector3.ZERO, 5.0, [enemies[0]], "first", false), -1)


func test_big_bomb_tower_is_the_fifth_line() -> void:
	assert_eq(TowerRules.ORDER.size(), 5)
	assert_eq(TowerRules.ORDER[4], "bomb")
	assert_true(not TowerRules.hits_air("bomb"), "bombs cannot hit flyers")
	assert_eq(TowerRules.display_name("bomb", 3), "Mega Bomb")
	assert_eq(TowerRules.display_name("bomb", 3, "b"), "Cluster Bomb")
	assert_true(float(TowerRules.stats("bomb", 3).splash) > float(TowerRules.stats("cannon", 3).splash), "the biggest blast")
	assert_true(LootRules.BRANCH_BP.has("bomb") and LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.bomb), "Cluster Bomb needs a real blueprint")



func test_loadout_and_unlocking_new_tower_lines() -> void:
	var s := StoreRules.new_game()
	s.day = 3
	s.money = 99999
	assert_eq(TowerRules.loadout(s), TowerRules.STARTERS, "the turret and the albularyo tower to start")
	assert_true(not TowerRules.owned(s, "cannon"), "the cannon is an Armory unlock")
	assert_eq(TowerRules.unlock(s, "cannon"), "ok")
	assert_eq(TowerRules.unlock(s, "salt"), "ok")
	assert_eq(TowerRules.unlock(s, "bomb"), "ok")
	assert_eq(TowerRules.loadout(s), ["turret", "wizard", "cannon", "salt", "bomb"], "unlocks fill the empty slots in order")
	assert_true(not TowerRules.owned(s, "railgun"), "the railgun is locked")
	assert_eq(TowerRules.unlock(s, "railgun"), "day", "too early")
	s.day = 9
	assert_eq(TowerRules.unlock(s, "railgun"), "blueprint", "needs its blueprint")
	assert_eq(TowerRules.buy_bp(s, "bp_railgun"), "ok", "or buy it, dearly")
	var before := int(s.money)
	assert_eq(TowerRules.unlock(s, "railgun"), "ok")
	assert_eq(int(s.money), before - int(TowerRules.UNLOCKS.railgun.cost))
	assert_eq(TowerRules.equip(s, "railgun", 4), "ok")
	assert_eq(TowerRules.loadout(s)[4], "railgun", "in slot 5, the bomb swapped out")
	assert_true(not TowerRules.loadout(s).has("bomb"))
	assert_eq(TowerRules.equip(s, "railgun", 0), "ok")
	assert_eq(TowerRules.loadout(s).count("railgun"), 1, "moving never duplicates")
	assert_true(TowerRules.hits_air("railgun"))
	assert_true(TowerRules.dps("railgun", 3) > TowerRules.dps("railgun", 1), "upgrades hit harder")
	assert_eq(TowerRules.display_name("railgun", 1), "Kulog Coil")
	assert_eq(TowerRules.display_name("railgun", 3, "b"), "Forked Kulog")
	assert_eq(int(TowerRules.stats("railgun", 2).get("split", 1)), 1, "one creature at a time until it forks")
	assert_eq(int(TowerRules.stats("railgun", 3, "b").split), 3)


func test_tanod_outpost_troops_grow_and_block_ground_only() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	s.day = 2
	assert_eq(TowerRules.unlock(s, "barracks"), "day", "the outpost opens on day 3")
	s.day = 3
	assert_eq(TowerRules.unlock(s, "barracks"), "ok", "no blueprint needed")
	var counts: Array = []
	for lv in [1, 2, 3]:
		counts.append(int(TowerRules.stats("barracks", lv).troops))
	assert_eq(counts, [1, 2, 3], "one, two, three tanods")
	assert_eq(int(TowerRules.stats("barracks", 3, "b").troops), 5, "Bayanihan Brigade: five")
	assert_eq(TowerRules.display_name("barracks", 3, "b"), "Bayanihan Brigade")
	assert_true(not TowerRules.hits_air("barracks"), "tanods cannot reach flyers")
	assert_true(TowerRules.dps("barracks", 3) > TowerRules.dps("barracks", 1))
	assert_true(TowerRules.RESPAWN > 0.0)
	assert_true(LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.barracks))


func test_parol_beacon_boosts_towers_in_its_glow() -> void:
	var b := [{"pos": Vector3(0, 0, 0), "range": 6.0, "buff": 0.2}, {"pos": Vector3(20, 0, 0), "range": 8.0, "buff": 0.4}]
	assert_almost(TowerRules.boost(b, Vector3(3, 0, 0)), 1.2, 0.001)
	assert_almost(TowerRules.boost(b, Vector3(10, 0, 0)), 1.0, 0.001)   # out of both glows
	b.append({"pos": Vector3(4, 0, 0), "range": 6.0, "buff": 0.3})
	assert_almost(TowerRules.boost(b, Vector3(3, 0, 0)), 1.3, 0.001)   # the best beacon counts, no stacking
	assert_eq(TowerRules.dps("parol", 1), 0.0, "support: it deals no damage")
	assert_eq(TowerRules.power("parol", 2), "+30% tower damage")
	assert_eq(TowerRules.power("turret", 1), "DPS %d" % int(TowerRules.dps("turret", 1)))
	assert_eq(TowerRules.display_name("parol", 3, "b"), "Star of Bethlehem")
	assert_true(float(TowerRules.stats("parol", 3, "b").range) > float(TowerRules.stats("parol", 3).range), "the star covers more")
	assert_true(LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.parol))


func test_kampanaryo_rings_stun_and_knock_ground_creatures() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	s.day = 5
	assert_eq(TowerRules.unlock(s, "kampana"), "day", "the bell tower opens on day 6")
	s.day = 6
	assert_eq(TowerRules.unlock(s, "kampana"), "ok")
	assert_true(not TowerRules.hits_air("kampana"), "a shockwave on the ground")
	assert_almost(float(TowerRules.stats("kampana", 3).stun), 2.0, 0.001)   # Angelus: the long stun
	assert_true(int(TowerRules.stats("kampana", 3, "b").dmg) > 3 * int(TowerRules.stats("kampana", 3).dmg), "Balangiga: the heavy peal")
	assert_true(float(TowerRules.stats("kampana", 2).stun) > float(TowerRules.stats("kampana", 1).stun))
	assert_true(LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.kampana))


func test_a_max_bell_throws_a_creature_back_twice_then_lets_it_pass() -> void:
	var st := TowerRules.stats("kampana", 3)
	var walker := 1.0
	assert_true(TowerRules.bell_push(st, walker, 0) >= float(st.range), "thrown out of its reach")
	assert_true(TowerRules.bell_push(st, walker, 1) >= float(st.range), "and again")
	assert_true(TowerRules.bell_push(st, walker, 2) < 2.0, "the third time it gets past")
	assert_true(TowerRules.bell_push(st, 1.4, 0) > TowerRules.bell_push(st, 1.0, 0), "a light duwende flies farther")
	assert_true(TowerRules.bell_push(st, 0.05, 0) < 1.0, "a boss barely moves")
	assert_true(TowerRules.bell_push(TowerRules.stats("kampana", 1), walker, 0) < TowerRules.bell_push(st, walker, 0))


func test_lechon_pit_sets_creatures_on_fire() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	s.day = 4
	assert_eq(TowerRules.unlock(s, "lechon"), "ok", "opens on day 4")
	assert_true(not TowerRules.hits_air("lechon"))
	assert_true(not TowerRules.stats("lechon", 2).has("spread"), "the fire only jumps once evolved")
	assert_true(TowerRules.stats("lechon", 3).has("spread"))
	assert_almost(TowerRules.dps("lechon", 1), 5.0 + 10.0, 0.001)   # singe + burn
	assert_true(float(TowerRules.stats("lechon", 3, "b").range) > 1.5 * float(TowerRules.stats("lechon", 3).range), "Mayon: a huge area")
	assert_true(TowerRules.FIRE_SEC > 1.0)
	assert_true(LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.lechon))


func test_bakod_is_a_wall_that_comes_back() -> void:
	var s := StoreRules.new_game()
	s.money = 99999
	s.day = 2
	assert_eq(TowerRules.unlock(s, "bakod"), "ok", "an early, cheap line")
	assert_true(int(TowerRules.stats("bakod", 3).hp) > int(TowerRules.stats("bakod", 1).hp) * 3, "Sandbag Wall: far tougher")
	assert_true(float(TowerRules.stats("bakod", 3).rebuild) < float(TowerRules.stats("bakod", 1).rebuild), "and rebuilt sooner")
	assert_eq(TowerRules.dps("bakod", 2), 0.0, "plain bamboo hurts nobody")
	assert_true(TowerRules.dps("bakod", 3, "b") > 0.0, "the Thorn Fence pricks")
	assert_eq(TowerRules.power("bakod", 1), "Wall 260 HP")
	assert_true(not TowerRules.hits_air("bakod"))
	assert_true(LootRules.BLUEPRINTS.has(LootRules.BRANCH_BP.bakod))


func test_ladder_has_four_steps_for_every_line() -> void:
	for t in TowerRules.ALL:
		var rows := TowerRules.ladder(t)
		assert_eq(rows.size(), 4, t)
		assert_eq(rows[0].tag, "Level 1", t)
		assert_eq(int(rows[0].cost), TowerRules.build_cost(t), t)
		assert_eq(int(rows[1].cost), TowerRules.upgrade_cost(t, 1), t)
		assert_true(str(rows[2].name) != str(rows[3].name), t)   # the two evolutions differ
		for r in rows:
			assert_true(float(r.range) > 0.0, t)
			assert_true(str(r.power) != "", t)


func test_effects_text_reads_the_stats() -> void:
	assert_eq(TowerRules.effects_text({"dmg": 20, "rate": 1.0, "range": 8.0, "splash": 1.4}), "splash 1.4 m")
	var salt3 := TowerRules.effects_text(TowerRules.stats("salt", 3))
	assert_true(salt3.contains("slows 55%") and salt3.contains("freezes 1.2 s"), salt3)
	assert_true(TowerRules.effects_text(TowerRules.stats("barracks", 1)).contains("tanods"))
	assert_true(TowerRules.effects_text(TowerRules.stats("bakod", 1)).begins_with("wall 260 HP"))
	assert_eq(TowerRules.effects_text({"dmg": 7, "rate": 4.0, "range": 7.0}), "")


func test_new_games_start_with_two_towers_and_old_saves_keep_five() -> void:
	var s := StoreRules.new_game()
	assert_eq(TowerRules.loadout(s), ["turret", "wizard"], "user: the first towers are the turret and the tower")
	assert_true(TowerRules.owned(s, "turret") and TowerRules.owned(s, "wizard"))
	for t in ["cannon", "salt", "bomb"]:
		assert_true(not TowerRules.owned(s, t), t + " starts locked")
	var old := StoreRules.new_game()
	old.erase("towers_v")   # a save from before
	assert_eq(TowerRules.loadout(old), TowerRules.ORDER, "an older save keeps its five")
	assert_true(TowerRules.owned(old, "turret"))
	var v2 := StoreRules.new_game()
	v2.towers_v = 2   # a save from when the cannon was the starter
	assert_eq(TowerRules.loadout(v2), ["cannon", "wizard"], "keeps its cannon loadout")
	assert_true(TowerRules.owned(v2, "cannon"), "and owns its cannon")
	assert_true(TowerRules.owned(v2, "turret"), "and the turret, a starter for every save now")
	s.money = 99999
	assert_eq(TowerRules.unlock(s, "cannon"), "ok")
	assert_eq(TowerRules.loadout(s), ["turret", "wizard", "cannon"], "the new line takes the first empty slot")


func test_lock_tag_says_what_stands_in_the_way() -> void:
	var s := StoreRules.new_game()
	s.day = 1
	assert_eq(TowerRules.lock_tag(s, "turret"), "", "a starter is owned")
	assert_eq(TowerRules.lock_tag(s, "cannon"), "Unlock ₱300")
	assert_eq(TowerRules.lock_tag(s, "parol"), "Day 4")
	s.day = 8
	assert_eq(TowerRules.lock_tag(s, "railgun"), "Needs blueprint")
	s.money = 0
	assert_eq(TowerRules.lock_tag(s, "cannon"), "Unlock ₱300", "the price shows even when short of money")
	s.money = 99999
	TowerRules.unlock(s, "cannon")
	assert_eq(TowerRules.lock_tag(s, "cannon"), "")


## The user's bar for the railgun: at max (Storm Lance) one beam kills every kind of creature in night 10's last,
## toughest wave at a PureG store (elites and bosses aside), and it struggles later: by night 15 a Kapre outlasts it.
# User: "can clear a whole wave in one go if max even on night 10 but it will still struggle the more the
# night goes"; later: "make the dps of railgun ... higher and make them fire for longer times". With the longer
# beam the struggle starts past the barangay's finale: by night 30 a Kapre outlasts one beam.
func test_a_max_storm_lance_clears_night_10s_last_wave_but_not_night_30s() -> void:
	var wd := preload("res://scripts/wave_director.gd")
	var zs: Dictionary = preload("res://scripts/zombie.gd").STATS
	var st := TowerRules.stats("railgun", 3, "a")
	var ticks := int(ceil(float(st.beam) / 0.2))   # Tower.BEAM_TICK
	var one_beam := float(maxi(1, int(round(float(st.dmg) * 0.2))) * ticks)
	var pureg := StoreTiers.night_mult({"store_tier": 4})
	for kind in ["walker", "runner", "duwende", "flyer", "santelmo", "sigbin", "brute"]:
		var hp := float(zs[kind].hp) * wd.hp_mult(10, 3) * wd.wave_mult(10) * pureg
		assert_true(one_beam >= hp, "night 10 %s: %d hp, one beam %d" % [kind, int(hp), int(one_beam)])
	var brute30 := float(zs.brute.hp) * wd.hp_mult(30, 3) * wd.wave_mult(10) * pureg
	assert_true(one_beam < brute30, "night 30: a Kapre (%d hp) outlasts one beam (%d)" % [int(brute30), int(one_beam)])
	for t in TowerRules.ALL:   # and nothing reaches farther
		if t != "railgun":
			for br in ["a", "b"]:
				assert_true(float(TowerRules.stats(t, 3, br).range) < float(st.range), "%s %s reaches less" % [t, br])


func test_a_piercing_beam_burns_its_whole_line_and_nothing_beside_it() -> void:
	var from := Vector3(0, 2.5, 0)
	var end := TowerRules.beam_end(from, Vector3(3, 0.9, 0), 20.0)
	assert_almost(end.x, 20.0, 0.01, "on past the creature to its full reach")
	assert_true(TowerRules.on_beam(from, end, Vector3(15, 0, 0.6)), "a creature further down the line burns")
	assert_true(not TowerRules.on_beam(from, end, Vector3(15, 0, 1.6)), "one beside it does not")
	assert_true(not TowerRules.on_beam(from, end, Vector3(-2, 0, 0)), "nor one behind the tower")


# User: "the sniper upgrade for turret can be wide range and high damage".
func test_sumpit_sniper_reaches_far_and_hits_hard() -> void:
	var sn := TowerRules.stats("turret", 3, "b")
	var gat := TowerRules.stats("turret", 3, "a")
	assert_true(float(sn.range) >= 2.0 * float(gat.range), "about twice the gatling's reach")
	assert_true(int(sn.dmg) >= 200, "one dart takes a big bite (%d)" % int(sn.dmg))
	assert_true(float(sn.dmg) * float(sn.rate) >= float(gat.dmg) * float(gat.rate), "and out-damages the gatling")
	assert_true(float(sn.range) < float(TowerRules.stats("railgun", 3).range), "the railgun keeps the longest reach")


## User: "make the dps of railgun lvl 1 and 2 and so on higher and make them fire for longer times ... its the
## most powerful weapon": at every level its DPS tops every other line's at that level (either evolve branch),
## and its beam lasts longer than its charge.
func test_railgun_out_damages_every_tower_at_every_level() -> void:
	for lv in [1, 2, 3]:
		var rail := TowerRules.dps("railgun", lv, "a")
		var st := TowerRules.stats("railgun", lv, "a")
		assert_true(float(st.beam) > float(st.charge), "level %d fires longer than it charges" % lv)
		for t in TowerRules.ALL:
			if t == "railgun":
				continue
			for br in (["a", "b"] if lv == 3 else ["a"]):
				assert_true(rail > TowerRules.dps(t, lv, br), "railgun L%d %d vs %s %s %d" % [lv, int(rail), t, br, int(TowerRules.dps(t, lv, br))])


## User: "update the looks of railgun to this type of laser and more wider ... one enemy at a time": the
## Kulog Coil's bolt is a zigzag pinned at the orb and the creature, never straying far off its line.
func test_the_kulog_bolt_zigzags_between_its_ends() -> void:
	var a := Vector3(0, 3, 0)
	var b := Vector3(12, 1, 5)
	var pts := TowerRules.bolt_points(a, b, 7)
	assert_true(pts.size() >= 6, "jagged: several turns")
	assert_vec_almost(pts[0], a)
	assert_vec_almost(pts[pts.size() - 1], b)
	var span := a.distance_to(b)
	var off := 0.0
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var t := float(i) / float(pts.size() - 1)
		var d := p.distance_to(a.lerp(b, t))
		assert_true(d <= span * TowerRules.BOLT_JAG * 1.2 + 0.001, "never far off its line")
		off += d
	assert_true(off > 0.1, "not a straight laser")
	assert_eq(TowerRules.bolt_points(a, b, 7), pts, "the same seed draws the same bolt")


## User 2026-11-27: the towers owned, the wallet and the stock are shared, but each player picks their own five.
func test_each_player_has_their_own_loadout_from_the_shared_towers() -> void:
	var s := StoreRules.new_game()
	s.day = 3
	s.money = 99999
	assert_eq(TowerRules.unlock(s, "cannon"), "ok")
	assert_eq(TowerRules.unlock(s, "salt"), "ok")
	assert_eq(TowerRules.loadout(s, "host"), TowerRules.loadout(s, "guest"), "an unlock fills both hotbars")
	assert_eq(TowerRules.equip(s, "salt", 0, "guest"), "ok")
	assert_eq(TowerRules.loadout(s, "guest")[0], "salt", "her pick")
	assert_eq(TowerRules.loadout(s, "host")[0], "turret", "his hotbar is untouched")
	assert_eq(TowerRules.equip(s, "", 1, "host"), "ok")
	assert_true(TowerRules.loadout(s, "guest").has("wizard"), "his removal is his only")
	assert_eq(TowerRules.equip(s, "railgun", 0, "guest"), "locked", "only towers the two own")
	assert_eq(TowerRules.equip(s, "salt", 0, "intruder"), "bad", "an unknown seat fails closed")
	assert_eq(TowerRules.seat(1), "host")
	assert_eq(TowerRules.seat(1234567), "guest", "any joiner, whatever its peer id")


func test_an_older_save_with_one_shared_loadout_starts_both_from_it() -> void:
	var s := {"day": 9, "money": 0, "towers_v": TowerRules.TOWERS_V, "tower_owned": ["cannon"], "loadout": ["cannon", "turret"]}
	assert_eq(TowerRules.loadout(s, "host"), ["cannon", "turret"])
	assert_eq(TowerRules.loadout(s, "guest"), ["cannon", "turret"])
	assert_eq(TowerRules.equip(s, "turret", 0, "guest"), "ok")
	assert_eq(TowerRules.loadout(s, "guest")[0], "turret")
	assert_eq(TowerRules.loadout(s, "host"), ["cannon", "turret"], "the host keeps the old one")
