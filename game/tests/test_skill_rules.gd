extends TestCase


func _s() -> Dictionary:
	return {"money": 5000, "melee_owned": ["kidlat", "tsinelas"]}


func test_every_skill_has_three_levels_that_each_get_stronger_and_change_colour() -> void:
	for id in SkillRules.ORDER:
		var lv: Array = SkillRules.SKILLS[id].levels
		assert_eq(lv.size(), SkillRules.MAX_LEVEL, id)
		assert_true((lv[0].color as Color) != (lv[2].color as Color), "%s changes colour" % id)
	for lv in [1, 2]:
		var a := SkillRules.stats_at("kidlat", lv)
		var b := SkillRules.stats_at("kidlat", lv + 1)
		assert_true(float(b.radius) > float(a.radius) and float(b.width) > float(a.width), "wider")
		assert_true(float(b.stun) > float(a.stun) and float(b.linger) > float(a.linger), "lasts longer")
		assert_true(int(b.bolts) > int(a.bolts) and int(b.chain) > int(a.chain), "more bolts")
		assert_true(float(b.cd) < float(a.cd), "back sooner")


func test_a_skill_upgrade_charges_once_for_a_double_click() -> void:
	var s := _s()
	assert_eq(SkillRules.skill_up(s, "kidlat", 1), "ok")
	assert_eq(int(s.money), 5000 - 600)
	assert_eq(SkillRules.skill_up(s, "kidlat", 1), "stale", "the second click saw level 1")
	assert_eq(int(s.money), 4400, "charged once")
	assert_eq(SkillRules.level(s, "kidlat"), 2)
	assert_eq(SkillRules.skill_up(s, "kidlat", 2), "ok")
	assert_eq(SkillRules.skill_up(s, "kidlat", 3), "max")


func test_skill_upgrades_fail_closed() -> void:
	var s := {"money": 5000, "melee_owned": []}
	assert_eq(SkillRules.skill_up(s, "kidlat", 1), "locked", "buy Kidlat first")
	assert_eq(SkillRules.skill_up(s, "fireball", 1), "bad")
	assert_eq(SkillRules.skill_up(s, "dash", 1), "ok", "everyone has the dash")
	var poor := {"money": 10, "melee_owned": ["kidlat"]}
	assert_eq(SkillRules.skill_up(poor, "kidlat", 1), "money")
	assert_eq(int(poor.money), 10)


func test_the_kidlat_marker_follows_the_screen_middle_within_range_and_slides_onto_creatures() -> void:
	var st := SkillRules.stats_at("kidlat", 1)
	var me := Vector3.ZERO
	var far := SkillRules.kidlat_aim(me, Vector3(0, 0, -60), [], st)
	assert_almost(Vector2(far.point.x, far.point.z).length(), float(st.range), 0.01)
	assert_eq(int(far.target), -1)
	var mobs := [Vector3(1.5, 0, -10), Vector3(9, 0, -10)]
	var on := SkillRules.kidlat_aim(me, Vector3(0, 0, -10), mobs, st)
	assert_eq(int(on.target), 0, "slides onto the creature near the middle")
	assert_eq(on.point, mobs[0])
	var off := SkillRules.kidlat_aim(me, Vector3(-5, 0, -10), mobs, st)
	assert_eq(int(off.target), -1, "nothing near: the marker stays on the ground")


func test_a_wider_strike_hits_more_of_a_crowd() -> void:
	var crowd := [Vector3(0, 0, 0), Vector3(1.8, 0, 0), Vector3(-2.8, 0, 0), Vector3(0, 0, 3.5), Vector3(30, 0, 0)]
	var one := SkillRules.kidlat_targets(Vector3.ZERO, crowd, SkillRules.stats_at("kidlat", 1))
	var three := SkillRules.kidlat_targets(Vector3.ZERO, crowd, SkillRules.stats_at("kidlat", 3))
	assert_eq(one[0], 0, "nearest first")
	assert_true(not one.has(4) and not three.has(4), "the far one is out of reach")
	assert_true(three.size() >= one.size(), "level 3 hits at least as many")
	var radius1 := 0
	for i in crowd.size():
		if Vector2(crowd[i].x, crowd[i].z).length() <= float(SkillRules.stats_at("kidlat", 1).radius):
			radius1 += 1
	assert_eq(radius1, 2, "level 1 radius takes two")
	assert_eq(SkillRules.kidlat_targets(Vector3(50, 0, 50), crowd, SkillRules.stats_at("kidlat", 1)), [], "a strike on empty ground hits nothing")


func test_whirl_levels_scale_the_melee_weapon() -> void:
	var s := _s()
	var base: Dictionary = GunRules.MELEES.walis
	var w1 := SkillRules.whirl_stats(base, s)
	assert_eq(int(w1.dmg), int(base.dmg))
	s["skill_lv"] = {"whirl": 3}
	var w3 := SkillRules.whirl_stats(base, s)
	assert_true(int(w3.dmg) > int(base.dmg) and float(w3.range) > float(base.range) and float(w3.cd) < float(base.cd))
	assert_eq(int(base.dmg), GunRules.MELEE_DMG, "the weapon table itself is untouched")
