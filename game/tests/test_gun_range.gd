extends TestCase
## The armory's test range: its rhythm, its hits on the dummy and the per-level stat lines.


func test_cycle_follows_the_gun_rate_magazine_and_reload() -> void:
	for g in GunRules.ORDER:
		for lv in range(1, GunRules.MAX_LEVEL + 1):
			var c := GunRange.cycle(g, lv)
			var st := GunRules.stats(g, lv)
			assert_true(absf(float(c.gap) - 1.0 / float(st.rate)) < 0.001, "%s gap" % g)
			assert_eq(int(c.mag), int(st.mag), "%s mag" % g)
			assert_true(absf(float(c.reload) - float(st.reload)) < 0.001, "%s reload" % g)


func test_a_round_aimed_at_the_dummy_hits_it_and_one_aimed_away_misses() -> void:
	var foot := Vector3(3.2, 0, 0)
	var from := Vector3(0.4, 1.3, 0)
	var d := GunRange.dummy_hit(from, (foot + Vector3(0, 1.1, 0) - from).normalized(), foot)
	assert_true(d > 2.5 and d < 3.2, "hits at the dummy's distance: %f" % d)
	assert_eq(GunRange.dummy_hit(from, Vector3(0, 0, -1), foot), -1.0, "fired sideways")
	assert_eq(GunRange.dummy_hit(from, Vector3(-1, 0, 0), foot), -1.0, "fired backwards")
	assert_eq(GunRange.dummy_hit(from, (foot + Vector3(0, 3.0, 0) - from).normalized(), foot), -1.0, "over its head")


func test_stat_lines_show_the_change_from_the_level_owned() -> void:
	var lines := GunRange.stat_lines("pistol", 2, 1)
	var dps_gain := int(GunRules.dps("pistol", 2) - GunRules.dps("pistol", 1))
	assert_true(lines[0].begins_with("DPS %d" % int(GunRules.dps("pistol", 2))), lines[0])
	assert_true(lines[0].ends_with("(+%d)" % dps_gain), lines[0])
	assert_true(lines[3].contains("(-"), "reload gets shorter: " + lines[3])
	var same := GunRange.stat_lines("pistol", 1, 1)
	assert_true(not same[0].contains("("), "no change shown for the level owned")


func test_max_level_names_its_special_rounds_and_pierce_is_listed() -> void:
	var top := " ".join(GunRange.stat_lines("pistol", GunRules.MAX_LEVEL, 0))
	assert_true(top.contains(str(GunRules.MAX_LOOKS.pistol.name)), top)
	var rifle := " ".join(GunRange.stat_lines("rifle", 1, 0))
	assert_true(rifle.contains("Pierces"), rifle)
	var shotgun := " ".join(GunRange.stat_lines("shotgun", 1, 0))
	assert_true(shotgun.contains("pellets"), shotgun)
