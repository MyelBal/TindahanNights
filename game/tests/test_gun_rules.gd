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


func test_bolo_and_tsinelas_are_bought_once_and_hit_right() -> void:
	var s := {"money": 1000}
	assert_eq(GunRules.melee(s), "walis", "everyone starts with the walis")
	assert_eq(GunRules.buy_extra(s, "bolo"), "ok")
	assert_eq(int(s.money), 1000 - int(GunRules.MELEES.bolo.cost))
	assert_eq(GunRules.melee(s), "bolo")
	assert_eq(GunRules.buy_extra(s, "bolo"), "owned")
	assert_true(int(GunRules.melee_stats(s).dmg) > GunRules.MELEE_DMG, "the bolo hits harder")
	assert_true(not GunRules.has_tsinelas(s))
	assert_eq(GunRules.buy_extra(s, "tsinelas"), "ok")
	assert_true(GunRules.has_tsinelas(s))
	s.money = 0
	assert_eq(GunRules.buy_extra(s, "laser"), "bad")
	var o := Vector3.ZERO
	var targets := [Vector3(0, 0, 9), Vector3(0.4, 0, 5), Vector3(0, 0, -3), Vector3(3, 0, 4), Vector3(0, 0, 20)]
	assert_eq(GunRules.throw_hit(o, Vector3(0, 0, 1), targets), 1, "the first creature on the line")
	assert_eq(GunRules.throw_hit(o, Vector3(0, 0, -1), [Vector3(0, 0, 9)]), -1, "not behind")
	assert_eq(GunRules.throw_hit(o, Vector3(0, 0, 1), [Vector3(0, 0, 20)]), -1, "out of range")


func test_kidlat_strikes_the_nearest_and_leaps_on() -> void:
	var o := Vector3.ZERO
	var t := [Vector3(10, 0, 0), Vector3(4, 0, 0), Vector3(6, 0, 1), Vector3(8.5, 0, 1), Vector3(30, 0, 0), Vector3(2, 0, 0)]
	var hit := GunRules.kidlat_targets(o, t)
	assert_eq(hit[0], 5, "the nearest first")
	assert_eq(hit.size(), 1 + int(GunRules.KIDLAT.chain), "then leaps to as many as it may")
	assert_true(not hit.has(4), "never out to the far one")
	assert_eq(GunRules.kidlat_targets(o, [Vector3(20, 0, 0)]), [], "nothing in range: no strike")
	var s := {"money": 900}
	assert_eq(GunRules.buy_extra(s, "kidlat"), "ok")
	assert_true(GunRules.has_kidlat(s))


func test_spread_narrows_when_aimed_and_with_upgrades_but_never_vanishes() -> void:
	var hip := GunRules.cone("smg", 1, false, false)
	var aimed := GunRules.cone("smg", 1, true, false)
	assert_true(aimed < hip * 0.5, "aiming tightens it")
	assert_true(aimed > 0.0, "never perfectly accurate")
	assert_true(GunRules.cone("smg", 3, true, false) < aimed, "upgrades steady it")
	assert_true(GunRules.cone("smg", 1, false, true) > hip, "moving widens it")
	assert_true(GunRules.cone("rifle", 3, true, false) >= GunRules.MIN_CONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 50:
		var d := GunRules.jitter(Vector3(0, 0, 1), 4.0, rng)
		assert_true(rad_to_deg(d.angle_to(Vector3(0, 0, 1))) <= 4.01, "inside the cone")
	assert_true(GunRules.recoil("shotgun", 1, false).x > GunRules.recoil("smg", 1, false).x, "a shotgun kicks harder")
	assert_true(GunRules.recoil("rifle", 1, true).x < GunRules.recoil("rifle", 1, false).x, "less when aimed")


func test_hit_zones_head_body_legs() -> void:
	assert_eq(GunRules.zone(1.6, 0.0, 1.8), "head")
	assert_eq(GunRules.zone(1.0, 0.0, 1.8), "body")
	assert_eq(GunRules.zone(0.3, 0.0, 1.8), "legs")
	assert_true(float(GunRules.ZONES.head) > float(GunRules.ZONES.body) and float(GunRules.ZONES.body) > float(GunRules.ZONES.legs))
