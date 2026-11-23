extends TestCase


func test_levels_scale_damage_mag_and_reload() -> void:
	var a := GunRules.stats("pistol", 1)
	var c := GunRules.stats("pistol", 3)
	assert_eq(a.dmg, 12)
	assert_eq(c.dmg, 19)
	assert_eq(c.mag, 18)
	assert_almost(c.reload, 1.1 * 0.81)


func test_buy_and_upgrade_spend_money() -> void:
	var s := {"money": 1000, "guns": GunRules.default_guns()}
	assert_eq(GunRules.buy(s, "pistol"), "owned")
	assert_eq(GunRules.buy(s, "shotgun"), "ok")
	assert_eq(s.money, 550)
	assert_eq(GunRules.upgrade(s, "shotgun"), "ok")
	assert_eq(s.money, 290)
	assert_eq(GunRules.upgrade(s, "shotgun"), "money")
	assert_eq(GunRules.upgrade(s, "rifle"), "none")


func test_shotgun_fans_pellets_across_spread() -> void:
	var dirs := GunRules.spread_dirs(Vector3(0, 0, 1), 7, 18.0)
	assert_eq(dirs.size(), 7)
	assert_vec_almost(dirs[3], Vector3(0, 0, 1))
	var a := rad_to_deg(dirs[0].angle_to(dirs[6]))
	assert_almost(a, 18.0, 0.01)


func test_armor_tiers_reduce_damage() -> void:
	var s := {"money": 400, "armor": 0}
	assert_eq(GunRules.reduced(20, 0), 20)
	assert_eq(GunRules.armor_up(s), "ok")
	assert_eq(GunRules.reduced(20, s.armor), 17)
	assert_eq(GunRules.armor_up(s), "money")
	assert_eq(GunRules.reduced(1, 3), 1)


func test_every_gun_has_a_purpose() -> void:
	assert_true(GunRules.dps("smg", 1) > GunRules.dps("pistol", 1))
	assert_true(GunRules.stats("rifle", 1).pierce > 0)
	assert_true(GunRules.stats("shotgun", 1).pellets > 1)



func test_hits_slow_by_damage_share_and_bosses_resist() -> void:
	var small := GunRules.hit_slow(7, 40, 1.0)
	var big := GunRules.hit_slow(40, 40, 1.0)
	assert_true(small > 0.1 and small < big, "bigger hits slow more")
	assert_true(big <= 0.65, "capped")
	assert_true(GunRules.hit_slow(30, 1200, 0.05) < 0.02, "bosses barely slow")
	assert_eq(GunRules.hit_slow(0, 40, 1.0), 0.0)



func test_every_gun_has_its_own_round_and_a_max_level_form() -> void:
	var cores := {}
	for g in GunRules.ORDER:
		var lk := GunRules.look(g, 1)
		cores[lk.core.to_html()] = true
		var mx := GunRules.look(g, GunRules.MAX_LEVEL)
		assert_true(mx.has("name") and mx.core != lk.core, g + " changes at max level")
	assert_eq(cores.size(), GunRules.ORDER.size(), "four different rounds")
