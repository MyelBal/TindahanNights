extends TestCase
## Tower grades (1 to 5 stars, TowerRules.GRADE) and the Air Base retune: wider, slower, more bullets, and the
## Bomber Wing's missile barrage.


func test_every_tower_line_has_a_grade_from_one_to_five_stars() -> void:
	for t in TowerRules.ALL:
		var g := TowerRules.grade(t)
		assert_true(g >= 1 and g <= 5, "%s has grade %d" % [t, g])
	assert_eq(TowerRules.grade("teapot"), 0, "an unknown line is not graded")
	assert_eq(TowerRules.grade_text("teapot"), "")
	assert_eq(TowerRules.grade("railgun"), 5, "the strongest line is the only Legendary")
	assert_eq(TowerRules.grade_text("turret"), "1-star Common")


func test_the_loadout_grid_lists_towers_weakest_grade_first() -> void:
	var order := TowerRules.by_grade()
	assert_eq(order.size(), TowerRules.ALL.size())
	for i in order.size() - 1:
		assert_true(TowerRules.grade(order[i]) <= TowerRules.grade(order[i + 1]), "%s before %s" % [order[i], order[i + 1]])
	assert_eq(order[0], "turret")
	assert_eq(order[-1], "railgun")


func test_a_higher_grade_hits_harder_at_its_peak_on_average() -> void:
	# Grade means strength: the mean best evolved DPS of each grade rises (support lines left out).
	var sums := {}
	var counts := {}
	for t in TowerRules.ALL:
		if TowerRules.dps(t, 3) <= 0.0 or TowerRules.TOWERS[t].levels[0].has("rebuild"):
			continue
		var g := TowerRules.grade(t)
		var best := maxf(TowerRules.dps(t, 3, "a"), TowerRules.dps(t, 3, "b"))
		sums[g] = float(sums.get(g, 0.0)) + best
		counts[g] = int(counts.get(g, 0)) + 1
	assert_true(sums[5] / counts[5] > sums[1] / counts[1], "Legendary beats Common")


func test_the_air_base_flies_wider_and_slower_and_fires_faster() -> void:
	for lv in [1, 2, 3]:
		var st := TowerRules.stats("airfield", lv)
		assert_true(float(st.range) >= 8.5, "level %d loops wide" % lv)
		assert_true(float(st.speed) <= 6.0, "level %d flies slowly over the creatures" % lv)
		assert_true(float(st.rate) >= 9.0, "level %d is rapid fire" % lv)
	assert_true(TowerRules.dps("airfield", 1) > 21.0, "more firepower than before (21 DPS)")
	assert_true(TowerRules.dps("airfield", 3) < TowerRules.dps("railgun", 3), "the railgun stays the strongest")
	assert_true(AirRules.STRAFE >= 3.0, "a jet reaches creatures beside its path")


func test_the_bomber_wing_fires_a_barrage_of_missiles() -> void:
	var st := TowerRules.stats("airfield", 3, "b")
	assert_eq(int(st.missiles), 3)
	assert_true(TowerRules.effects_text(st).contains("3-missile barrages"))
	var aim := Vector3(4, 0.9, -2)
	var spots := TowerRules.barrage_spots(aim, 3, 1.4)
	assert_eq(spots.size(), 3)
	assert_vec_almost(spots[0], aim)
	for k in [1, 2]:
		assert_almost(spots[k].distance_to(aim), 1.4)
		assert_almost(spots[k].y, aim.y)
	assert_true(spots[1].distance_to(spots[2]) > 1.0, "the missiles fan out")
	assert_eq(TowerRules.barrage_spots(aim, 0, 1.4).size(), 0)
	assert_eq(TowerRules.barrage_spots(aim, 1, 1.4).size(), 1)


func test_the_range_outline_is_a_dashed_circle_round_the_tower() -> void:
	var segs := TowerRules.range_dashes(4.0)
	var lit := 0.0
	for seg in segs:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		assert_true(a.distance_to(b) <= TowerRules.DASH + 0.001, "no dash longer than DASH")
		assert_almost(Vector2(a.x, a.z).length(), 4.0, 0.01, "every dash on the circle")
		assert_almost(Vector2(b.x, b.z).length(), 4.0, 0.01, "every dash on the circle")
		assert_almost(a.y, 0.0)
		lit += a.distance_to(b)
	var share := TowerRules.DASH / (TowerRules.DASH + TowerRules.DASH_GAP)
	assert_almost(lit / (TAU * 4.0), share, 0.03, "dashed, not solid: about DASH of every DASH + GAP")
	assert_eq(TowerRules.range_dashes(0.0).size(), 0)


func test_the_air_base_outline_is_its_jets_figure_eight() -> void:
	var a := 10.0
	var segs := TowerRules.outline_dashes(AirRules.loop_points(a))
	assert_true(segs.size() > 30, "dashed all along the loop")
	var crosses_middle := false
	for seg in segs:
		var p: Vector3 = seg[0]
		assert_true(absf(p.x) <= a + 0.01, "inside the loop's width")
		if absf(p.x) < 0.5 and absf(p.z) < 0.5:
			crosses_middle = true
	assert_true(crosses_middle, "the two lobes cross over the pad")


func test_a_tanod_swings_his_kali_overhead_then_strikes() -> void:
	assert_almost(TowerRules.kali_swing(0.0), TowerRules.KALI_GUARD)
	var top := TowerRules.kali_swing(TowerRules.KALI_WINDUP)
	assert_almost(top, TowerRules.KALI_RAISE)
	assert_true(top < -PI * 0.75, "wound up over the head")
	var hit := TowerRules.kali_swing(TowerRules.KALI_WINDUP + TowerRules.KALI_SNAP)
	assert_almost(hit, TowerRules.KALI_STRIKE)
	assert_true(hit > -PI * 0.5, "the blow comes down in front")
	assert_almost(TowerRules.kali_swing(0.999), TowerRules.KALI_GUARD, 0.01)
	assert_almost(TowerRules.kali_swing(1.25), TowerRules.kali_swing(0.25))
	var prev := TowerRules.kali_swing(TowerRules.KALI_WINDUP)
	for i in range(1, 6):   # the strike only ever moves down: no wobble mid-blow
		var now := TowerRules.kali_swing(TowerRules.KALI_WINDUP + TowerRules.KALI_SNAP * i / 5.0)
		assert_true(now > prev)
		prev = now
