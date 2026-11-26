extends TestCase


func test_levels_scale_damage_mag_and_reload() -> void:
	var a := GunRules.stats("pistol", 1)
	var c := GunRules.stats("pistol", 3)
	assert_eq(a.dmg, 12)
	assert_eq(c.dmg, 19)
	assert_eq(c.mag, 18)
	assert_almost(c.reload, 1.1 * 0.81)


func test_lock_tag_says_the_price_or_the_gun_that_comes_first() -> void:
	var s := {"money": 0, "guns": {"pistol": {"level": 1}}}
	assert_eq(GunRules.lock_tag(s, "pistol"), "")
	assert_eq(GunRules.lock_tag(s, "smg"), "₱350")
	assert_eq(GunRules.lock_tag(s, "rifle"), "Blueprint")
	s["blueprints"] = {"bp_rifle": true}
	assert_eq(GunRules.lock_tag(s, "rifle"), "₱600")
	assert_eq(GunRules.lock_tag(s, "autorifle"), "Needs Rifle")
	s.guns["rifle"] = {"level": 1}
	assert_eq(GunRules.lock_tag(s, "autorifle"), "₱1400")


func test_buy_and_upgrade_spend_money() -> void:
	var s := {"money": 1000, "guns": GunRules.default_guns()}
	assert_eq(GunRules.buy(s, "pistol"), "owned")
	assert_eq(GunRules.buy(s, "shotgun"), "ok")
	assert_eq(s.money, 550)
	assert_eq(GunRules.upgrade(s, "shotgun", 1), "ok")
	assert_eq(s.money, 290)
	assert_eq(GunRules.upgrade(s, "shotgun", 1), "stale", "the same click again: nothing charged")
	assert_eq(s.money, 290)
	assert_eq(GunRules.upgrade(s, "shotgun", 2), "money")
	assert_eq(GunRules.upgrade(s, "rifle", 1), "none")


func test_shotgun_pellets_scatter_over_a_round_cone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var aim := Vector3(0, 0, 1)
	var dirs := GunRules.spread_dirs(aim, 7, 18.0, rng)
	assert_eq(dirs.size(), 7)
	var ys := 0.0
	var xs := 0.0
	for d in dirs:
		assert_true(rad_to_deg(d.angle_to(aim)) <= 9.0 + 0.01, "inside the cone")
		ys = maxf(ys, absf(d.y))
		xs = maxf(xs, absf(d.x))
	assert_true(ys > 0.04 and xs > 0.04, "spread up/down as well as sideways, not a flat fan")
	var again := GunRules.spread_dirs(aim, 7, 18.0, rng)
	assert_true(again[0].distance_to(dirs[0]) > 0.001, "every blast lands differently")
	var looking_up := GunRules.spread_dirs(Vector3(0, 0.6, 0.8), 7, 18.0, rng)
	for d in looking_up:
		assert_true(rad_to_deg(d.angle_to(Vector3(0, 0.6, 0.8))) <= 9.01, "the cone follows the aim's pitch")


func test_automatic_rifle_is_the_best_gun_after_the_rifle() -> void:
	assert_eq(GunRules.ORDER[-1], "autorifle")
	for g in GunRules.ORDER:
		if g != "autorifle":
			assert_true(GunRules.dps("autorifle", 1) > GunRules.dps(g, 1), "beats " + g)
			assert_true(int(GunRules.GUNS.autorifle.cost) > int(GunRules.GUNS[g].cost))
	var s := {"money": 5000, "guns": GunRules.default_guns()}
	assert_eq(GunRules.buy(s, "autorifle"), "locked")
	assert_eq(GunRules.buy(s, "rifle"), "blueprint", "the Rifle needs its blueprint first")
	assert_eq(int(s.money), 5000)
	s["blueprints"] = {"bp_rifle": true}
	assert_eq(GunRules.buy(s, "rifle"), "ok")
	assert_eq(GunRules.buy(s, "autorifle"), "ok")
	assert_eq(int(s.money), 5000 - 600 - 1400)
	assert_true(GunRules.HIP.has("autorifle") and GunRules.RECOIL.has("autorifle") and GunRules.LOOKS.has("autorifle"))


func test_ipo_ipo_hits_all_around_with_a_wide_reach() -> void:
	var walis := GunRules.MELEES.walis
	var o := Vector3(5, 0, 5)
	for a in 8:   # every direction, even behind
		var p := o + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 8.0) * 3.4
		assert_true(GunRules.in_whirl(o, p, walis))
	assert_true(not GunRules.in_whirl(o, o + Vector3(3.8, 0, 0), walis), "walis reach 3.6 m")
	assert_true(GunRules.in_whirl(o, o + Vector3(4.2, 0, 0), GunRules.MELEES.bolo), "bolo reaches further")
	assert_true(GunRules.in_whirl(o, o + Vector3(1, 2.2, 0), walis), "low flyers too")
	assert_true(not GunRules.in_whirl(o, o + Vector3(1, 5.0, 0), walis))
	assert_true(float(walis.range) > 3.0, "wider than the old 2.2 m sweep")


func test_armor_tiers_reduce_damage() -> void:
	var s := {"money": 400, "armor": 0}
	assert_eq(GunRules.reduced(20, 0), 20)
	assert_eq(GunRules.armor_up(s, 0), "ok")
	assert_eq(GunRules.reduced(20, s.armor), 17)
	assert_eq(GunRules.armor_up(s, 0), "stale", "a double click buys one tier")
	assert_eq(int(s.money), 100)
	assert_eq(GunRules.armor_up(s, 1), "money")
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


func test_view_recoil_is_capped_and_recovers() -> void:
	for gun in GunRules.RECOIL.keys():
		var off := Vector2.ZERO
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 60:   # a long burst at 12 shots a second
			off = GunRules.add_kick(off, GunRules.recoil(gun, 1, false), rng.randf_range(-1.0, 1.0))
			assert_true(absf(off.x) <= GunRules.RECOIL_CAP.x + 0.00001 and absf(off.y) <= GunRules.RECOIL_CAP.y + 0.00001, "%s stays capped" % gun)
			off = GunRules.recover(off, 1.0 / 12.0)
		for i in 30:   # half a second without shooting
			off = GunRules.recover(off, 1.0 / 60.0)
		assert_true(absf(off.x) < 0.002 and absf(off.y) < 0.002, "%s settles back" % gun)


func test_every_gun_is_gentle() -> void:
	for gun in GunRules.RECOIL.keys():
		assert_true(GunRules.recoil(gun, 1, false).x <= 0.02 + 0.00001, "%s kicks lightly" % gun)
		assert_true(GunRules.HIP[gun] <= 2.5, "%s hip cone is tight" % gun)
