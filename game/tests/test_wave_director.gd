extends TestCase

const WaveDirector := preload("res://scripts/wave_director.gd")


func _make() -> Node:
	var d: Node = WaveDirector.new()
	d.load_waves("res://data/waves.json")
	return d


func _base_total(d: Node, night: int) -> int:
	var total := 0
	for w in d.waves_for_night(night):
		total += int(w["count"])
	return total


func test_load_waves_has_three_nights() -> void:
	var d := _make()
	assert_eq(d.night_count(), 3)
	for n in [1, 2, 3]:
		assert_true(d.waves_for_night(n).size() >= 3, "night %d waves" % n)
	d.free()


func test_waves_for_unknown_night_is_empty() -> void:
	var d := _make()
	assert_eq(d.waves_for_night(0).size(), 0)
	assert_eq(d.waves_for_night(-1).size(), 0)
	d.free()


func test_wave_counts_match_types() -> void:
	var d := _make()
	for n in [1, 2, 3]:
		for w in d.waves_for_night(n):
			var sum := 0
			for t in w["types"]:
				sum += int(w["types"][t])
			assert_eq(sum, int(w["count"]), "night %d" % n)
			assert_true(w["spawn_points"].size() > 0)
			assert_true(float(w["interval_sec"]) > 0.0)
	d.free()


func test_night3_ends_with_boss() -> void:
	var d := _make()
	var waves: Array = d.waves_for_night(3)
	assert_true(bool(waves[-1].get("boss", false)), "last wave is boss")
	for i in waves.size() - 1:
		assert_true(not bool(waves[i].get("boss", false)), "only last wave is boss")
	d.free()


func test_scaled_count() -> void:
	assert_eq(WaveDirector.scaled_count(10, 2), 10)
	assert_eq(WaveDirector.scaled_count(10, 1), 9)
	assert_eq(WaveDirector.scaled_count(6, 1), 5)
	assert_eq(WaveDirector.scaled_count(1, 1), 1, "min 1")
	assert_eq(WaveDirector.scaled_count(2, 1), 2)
	assert_eq(WaveDirector.scaled_count(5, 3), 5, "3+ players use base")
	assert_eq(WaveDirector.scaled_count(0, 2), 0, "zero stays zero")


func test_spawn_queue_deterministic() -> void:
	var d := _make()
	var a: Array[Dictionary] = d.build_spawn_queue(2, 2, 42)
	var b: Array[Dictionary] = d.build_spawn_queue(2, 2, 42)
	var c: Array[Dictionary] = d.build_spawn_queue(2, 2, 7)
	assert_eq(a, b, "same seed same queue")
	assert_true(a != c, "different seed differs")
	d.free()


func test_spawn_queue_two_players_uses_base_counts() -> void:
	var d := _make()
	for n in [1, 2, 3]:
		assert_eq(d.build_spawn_queue(n, 2, 1).size(), _base_total(d, n), "night %d" % n)
	d.free()


func test_spawn_queue_solo_is_smaller() -> void:
	var d := _make()
	var solo: Array[Dictionary] = d.build_spawn_queue(1, 1, 1)
	var duo: Array[Dictionary] = d.build_spawn_queue(1, 2, 1)
	assert_true(solo.size() < duo.size())
	assert_true(solo.size() >= d.waves_for_night(1).size())
	d.free()


func test_spawn_queue_entries_valid_and_ordered() -> void:
	var d := _make()
	var q: Array[Dictionary] = d.build_spawn_queue(3, 2, 99)
	var waves: Array = d.waves_for_night(3)
	var last := -1.0
	var last_wave := 0
	for e in q:
		assert_true(e.has("type") and e.has("spawn_point") and e.has("delay"))
		assert_true(float(e["delay"]) >= last, "delays non-decreasing")
		last = float(e["delay"])
		assert_true(int(e["wave"]) >= last_wave, "waves in order")
		last_wave = int(e["wave"])
		var w: Dictionary = waves[int(e["wave"]) - 1]
		assert_true(e["spawn_point"] in w["spawn_points"], "spawn point from wave")
		assert_true(FolkloreModels.NAMES.has(e["type"]), "a known creature: %s" % e["type"])
	assert_true(float(q[0]["delay"]) > 0.0)
	d.free()


func test_boss_once_and_first_of_boss_wave() -> void:
	var d := _make()
	for players in [1, 2]:
		var q: Array[Dictionary] = d.build_spawn_queue(3, players, 5)
		var bosses := q.filter(func(e): return e["type"] == "boss")
		assert_eq(bosses.size(), 1, "one boss for %d players" % players)
		var boss_wave: int = d.waves_for_night(3).size()
		var first: Dictionary = q.filter(func(e): return int(e["wave"]) == boss_wave)[0]
		assert_eq(first["type"], "boss")
	for n in [1, 2]:
		var q2: Array[Dictionary] = d.build_spawn_queue(n, 2, 5)
		assert_eq(q2.filter(func(e): return e["type"] == "boss").size(), 0)
	d.free()


func test_is_night_cleared() -> void:
	assert_true(WaveDirector.is_night_cleared(0, 0))
	assert_true(not WaveDirector.is_night_cleared(1, 0))
	assert_true(not WaveDirector.is_night_cleared(0, 3))
	assert_true(not WaveDirector.is_night_cleared(2, 2))


func test_tick_runs_night_and_emits_signals() -> void:
	var d := _make()
	var waves_seen: Array = []
	var spawns: Array = []
	var cleared: Array = []
	d.wave_started.connect(func(n): waves_seen.append(n))
	d.spawn_requested.connect(func(t, p): spawns.append([t, p]))
	d.night_cleared.connect(func(n): cleared.append(n))
	d.start_night(1, 2, 3)
	var total: int = d.queue.size()
	assert_true(d.running)
	assert_eq(d.tick(0.5).size(), 0, "nothing before first delay")
	for i in 3000:
		d.tick(0.1)
		while d.alive > 0:
			d.enemy_died()  # strong defense: everything dies as it arrives
	assert_eq(spawns.size(), total)
	assert_eq(waves_seen, range(1, d.total_for(1) + 1))
	assert_eq(cleared, [1])
	assert_true(not d.running)
	d.free()



func test_endless_nights_grow_and_rotate_bosses() -> void:
	var d := _make()
	var n3 := _base_total(d, 3)
	var n4 := _base_total(d, 4)
	var n7 := _base_total(d, 7)
	assert_true(n4 > n3, "night 4 bigger than 3")
	assert_true(n7 > n4, "night 7 bigger than 4")
	var last4: Dictionary = d.waves_for_night(4).back()
	var last5: Dictionary = d.waves_for_night(5).back()
	var last6: Dictionary = d.waves_for_night(6).back()
	assert_true(last4.boss and last4.types.has("boss_kapre"))
	assert_true(last5.types.has("boss_aswang"))
	var bosses6 := 0
	for t in last6.types:
		if str(t).begins_with("boss"):
			bosses6 += int(last6.types[t])
	assert_eq(bosses6, 2)
	for w in d.waves_for_night(9):
		var sum := 0
		for t in w.types:
			sum += int(w.types[t])
		assert_eq(sum, int(w.count))
		assert_true(float(w.interval_sec) >= 0.5)
	d.free()


func test_every_third_extra_night_ends_in_a_horde() -> void:
	var d := _make()
	assert_true(not d.waves_for_night(4).back().get("horde", false))
	var h: Dictionary = d.waves_for_night(6).back()
	assert_true(h.get("horde", false))
	var sum := 0
	for t in h.types:
		sum += int(h.types[t])
	assert_eq(sum, int(h.count))
	d.free()


func test_hard_mode_creatures_toughen_every_night_and_wave() -> void:
	assert_almost(WaveDirector.hp_mult(1, 3), 1.0)
	assert_almost(WaveDirector.hp_mult(3, 3), 1.2)
	assert_almost(WaveDirector.hp_mult(5, 3), 1.64)   # past the authored nights it climbs faster
	assert_almost(WaveDirector.wave_mult(1), 1.0)
	assert_true(WaveDirector.wave_mult(10) > 1.5, "wave 10 is half again as tough")
	var d := _make()
	var q: Array = d.build_spawn_queue(4, 2, 1)
	assert_true(q.size() > 0)
	d.free()


func test_the_night_ends_at_sunrise_even_with_creatures_left() -> void:
	var d := _make()
	var waves_seen: Array = []
	var cleared: Array = []
	d.wave_started.connect(func(n): waves_seen.append(n))
	d.night_cleared.connect(func(n): cleared.append(n))
	d.start_night(2, 2, 3)
	var t := 0.0
	var sec: float = WaveDirector.night_sec(d.total_for(2))
	while t < sec + WaveDirector.FIRST_DELAY_SEC + 1.0:
		d.tick(0.1)   # nobody kills anything
		t += 0.1
		if t < sec * 0.5:
			assert_true(d.running, "the clock runs on; the night is not over yet")
	assert_eq(waves_seen, range(1, d.total_for(2) + 1), "every wave came on time (the clock never holds)")
	assert_eq(cleared, [2], "sunrise ends it")
	assert_true(not d.running)
	assert_almost(d.time_left(), 0.0)
	d.free()


func test_first_nights_are_gentle_on_the_store() -> void:
	var W = load("res://scripts/wave_director.gd")
	assert_almost(W.store_dmg_mult(1), 0.5, 0.001)
	assert_almost(W.store_dmg_mult(2), 0.75, 0.001)
	assert_almost(W.store_dmg_mult(3), 1.0, 0.001)
	assert_almost(W.store_dmg_mult(9), 1.0, 0.001)


func test_every_nights_waves_grow_bigger_and_stranger() -> void:
	var d := _make()
	for night in [1, 2, 3, 5, 8, 15, 20, 23, 24]:
		var waves: Array = d.waves_for_night(night)
		assert_eq(waves.size(), CampaignRules.waves_of(night), "night %d has the calendar's waves" % night)
		var last := 0
		var kinds := 0
		for k in waves.size():
			var w: Dictionary = waves[k]
			assert_true(int(w.count) >= 1)
			if k >= 2:
				assert_true(int(w.count) >= last - 1, "night %d wave %d not smaller than the one before" % [night, k + 1])
			last = int(w.count)
			kinds = maxi(kinds, (w.types as Dictionary).size())
		assert_true((waves[0].types as Dictionary).keys() == ["walker"], "wave 1: aswang only")
		assert_true((waves.back().types as Dictionary).size() >= (waves[0].types as Dictionary).size(), "more kinds late")
	var authored := 0
	for w in d.nights[1].waves:
		authored += int(w.count)
	d.wave_total = WaveDirector.WAVES
	var ten := 0
	for w in d.waves_for_night(2):
		ten += int(w.count)
	var newcomers := 0
	for t in WaveDirector.newcomers(2):
		newcomers += int(WaveDirector.newcomers(2)[t])
	assert_true(absi(ten - newcomers - authored) <= 12, "the authored creatures plus the newcomers (%d vs %d + %d)" % [ten, authored, newcomers])
	assert_true(bool(d.waves_for_night(2)[9].get("boss", false)), "the boss closes the last wave")
	d.free()


func test_a_shorter_night_has_fewer_creatures_that_pay_the_same_in_all() -> void:
	var d := _make()
	d.calendar = true
	for night in [2, 5, 8]:
		var worth := {}
		var mobs := {}
		for k in [4, 10]:
			d.wave_total = k
			worth[k] = 0.0
			mobs[k] = _mobs(d.waves_for_night(night))
			for w in d.waves_for_night(night):
				for t in w.types:
					worth[k] += float(StoreRules.BOUNTY.get(t, 5)) * int(w.types[t]) * WaveDirector.pay(k)
		assert_true(mobs[4] < mobs[10], "night %d: %d creatures in four waves, %d in ten" % [night, mobs[4], mobs[10]])
		assert_true(absf(worth[4] / worth[10] - 1.0) < 0.06, "night %d is worth the same: P%.0f and P%.0f" % [night, worth[4], worth[10]])
	d.free()


func test_a_shorter_night_is_shorter_with_more_room_between_waves() -> void:
	assert_almost(WaveDirector.night_sec(10), 240.0)
	assert_almost(WaveDirector.night_sec(4), 150.0)
	for k in range(4, 10):
		assert_true(WaveDirector.night_sec(k) < WaveDirector.night_sec(k + 1))
		assert_true(WaveDirector.wave_slot(k) > WaveDirector.wave_slot(k + 1))
	assert_almost(WaveDirector.boss_mult(5), WaveDirector.wave_mult(10), 0.0001)   # a boss is never softer


func test_every_kind_still_comes_in_a_four_wave_night() -> void:
	for t in WaveDirector.UNLOCK:
		for k in [4, 5, 7, 10]:
			var w: int = WaveDirector.unlock_wave(t, k)
			assert_true(w >= 1 and w <= k, "%s in wave %d of %d" % [t, w, k])
			assert_true((w == 1) == (int(WaveDirector.UNLOCK[t]) <= 1), "wave 1 is walkers alone")
		assert_eq(WaveDirector.unlock_wave(t, 10), int(WaveDirector.UNLOCK[t]))


func test_calling_the_next_wave_early() -> void:
	var d := _make()
	d.start_night(3, 1, 7)
	while d.current_wave < 1:
		d.tick(0.05)
	var still_coming := false
	for e in d.queue:
		still_coming = still_coming or int(e["wave"]) <= d.current_wave
	assert_eq(d.can_call(), not still_coming, "only once the current wave is all out")
	var guard := 0
	while not d.can_call() and guard < 2000:
		d.tick(0.05)
		guard += 1
	assert_true(d.can_call(), "once wave 1 is all out it can be called")
	var sec: float = d.call_next()
	assert_true(sec > 0.0, "skipped %.1f s" % sec)
	d.tick(0.01)
	assert_eq(d.current_wave, 2, "wave 2 comes now")
	assert_eq(d.call_next(), 0.0, "not again right away (cooldown, and wave 2 is still coming)")
	var left_after: float = d.time_left()
	assert_true(left_after > WaveDirector.night_sec(d.total_for(3)) * 0.5, "calling does not shorten the night's clock much")
	d.free()


func test_newer_stranger_creatures_join_later_waves_and_nights() -> void:
	var d := _make()
	assert_true(WaveDirector.newcomers(1).is_empty(), "night 1: the classics only")
	assert_true(WaveDirector.newcomers(4).has("sigbin") and WaveDirector.newcomers(4).has("santelmo"))
	var waves: Array = d.waves_for_night(5)
	for k in waves.size():
		for t in waves[k].types:
			var first: int = WaveDirector.unlock_wave(t, waves.size())
			if not str(t).begins_with("boss"):
				assert_true(k + 1 >= first, "%s not before wave %d (seen in %d)" % [t, first, k + 1])
	var seen := {}
	for w in waves:
		for t in w.types:
			seen[t] = true
	for t in ["duwende", "santelmo", "sigbin"]:
		assert_true(seen.has(t), t + " comes on night 5")
		assert_true(FolkloreModels.NAMES.has(t), t + " has a name")
	assert_true(FolkloreModels.FLYING.has("santelmo"), "santelmo flies over houses")
	d.free()


func test_each_wave_has_its_own_countdown() -> void:
	var d := _make()
	d.start_night(1, 1, 3)
	var first: float = d.next_wave_in()
	assert_true(first > 0.0, "counting down to wave 1")
	while d.current_wave < 1:
		d.tick(0.1)
	var gap: float = d.next_wave_in()
	assert_true(gap > 0.0 and gap <= d.wave_slot(d.total_for(1)) + 0.01, "then to wave 2, about one wave slot away")
	d.tick(1.0)
	assert_almost(d.next_wave_in(), gap - 1.0, 0.05)   # it counts down
	while d.current_wave < d.total_for(1):
		d.tick(0.5)
	assert_almost(d.next_wave_in(), -1.0, 0.001)   # the final wave: no next
	d.free()


func _mobs(waves: Array) -> int:
	var n := 0
	for w in waves:
		for t in w.types:
			if not str(t).begins_with("boss"):
				n += int(w.types[t])
	return n


func test_late_nights_are_capped_per_lane_and_keep_their_total_hp() -> void:
	var d := _make()
	for n in [10, 15, 24, 40]:
		var ws: Array = d.waves_for_night(n)
		var lanes: int = ws[0].spawn_points.size()
		var mobs := _mobs(ws)
		assert_true(mobs <= WaveDirector.CAP_PER_LANE * lanes + WaveDirector.WAVES * 8, "night %d: %d creatures for %d lanes" % [n, mobs, lanes])
		for w in ws:
			var sum := 0
			for t in w.types:
				sum += int(w.types[t])
			assert_eq(sum, int(w.count), "counts stay consistent after the cap")
	# Night 24 (Christmas Eve) had 724 creatures before the cap: the same total HP, in fewer, tougher ones.
	var crowd: float = d.crowd_mult(24)
	assert_true(crowd > 2.0, "crowd %f" % crowd)
	var last: Dictionary = d.waves_for_night(24).back()
	var bosses := 0
	for t in last.types:
		if str(t).begins_with("boss"):
			bosses += int(last.types[t])
	assert_eq(bosses, 2, "the cap never cuts a boss")
	assert_eq(d.crowd_mult(1), 1.0, "early nights are under the cap")
	d.free()


func test_cap_crowd_keeps_every_kind_and_reports_the_ratio() -> void:
	var waves := [{"types": {"walker": 90, "runner": 1, "boss": 1}, "count": 92}, {"types": {"brute": 9}, "count": 9}]
	var crowd := WaveDirector.cap_crowd(waves, 25)
	assert_true(waves[0].types.runner >= 1, "a kind is never cut to zero")
	assert_eq(int(waves[0].types.boss), 1)
	var after := int(waves[0].types.walker) + int(waves[0].types.runner) + int(waves[1].types.brute)
	assert_almost(crowd, 100.0 / after, 0.0001)
	assert_eq(int(waves[0].count), int(waves[0].types.walker) + int(waves[0].types.runner) + 1)
	assert_eq(WaveDirector.cap_crowd(waves, 1000), 1.0)
	assert_eq(WaveDirector.cap_crowd(waves, 0), 1.0, "no cap given cuts nothing")


func test_creature_damage_grows_by_night_and_by_crowd() -> void:
	assert_eq(WaveDirector.dmg_mult(1), 1.0)
	assert_true(WaveDirector.dmg_mult(24) > WaveDirector.dmg_mult(10))
	assert_almost(WaveDirector.dmg_mult(1, 3.0), 2.0)


func test_a_nights_must_bosses_join_its_last_wave() -> void:
	var d := _make()
	var plain: Dictionary = d.waves_for_night(15).back()
	d.must_bosses = ["boss_aswang"]
	var last: Dictionary = d.waves_for_night(15).back()
	assert_eq(int(last.types.get("boss_aswang", 0)), maxi(1, int(plain.types.get("boss_aswang", 0))))
	d.must_bosses = ["boss_kapre", "boss_aswang", "boss"]
	last = d.waves_for_night(24).back()
	for b in d.must_bosses:
		assert_true(int(last.types.get(b, 0)) >= 1, "%s on the siege" % b)
	var sum := 0
	for t in last.types:
		sum += int(last.types[t])
	assert_eq(sum, int(last.count))
	d.must_bosses = ["walker"]
	var before := int(d.waves_for_night(5).back().types.get("walker", 0))
	assert_eq(int(d.waves_for_night(5).back().types.get("walker", 0)), before, "only bosses are added")
	d.free()


func _bosses_in(waves: Array) -> Dictionary:
	var out := {}
	for w in waves:
		for t in w.types:
			if str(t).begins_with("boss"):
				out[t] = int(out.get(t, 0)) + int(w.types[t])
	return out


func test_the_calendar_brings_bosses_only_on_their_nights() -> void:
	var d := _make()
	d.calendar = true
	for n in [2, 3, 4, 5, 7, 14]:
		var ws: Array = d.waves_for_night(n)
		assert_eq(_bosses_in(ws), {}, "no boss on night %d of the calendar" % n)
		assert_true(not bool(ws.back().get("boss", false)), "night %d's last wave is not a boss wave" % n)
		var sum := 0
		for t in ws.back().types:
			sum += int(ws.back().types[t])
		assert_eq(sum, int(ws.back().count), "the count follows the types")
		var q: Array = d.build_spawn_queue(n, 2, 7)
		assert_eq(q.filter(func(e): return str(e.type).begins_with("boss")).size(), 0, "no default boss sneaks in on night %d" % n)
	d.must_bosses = ["boss_kapre"]
	assert_eq(_bosses_in(d.waves_for_night(6)), {"boss_kapre": 1}, "the Kapre Lord alone on his night")
	d.must_bosses = ["boss_kapre", "boss_aswang", "boss"]
	assert_eq(_bosses_in(d.waves_for_night(24)), {"boss_kapre": 1, "boss_aswang": 1, "boss": 1}, "the siege: the three")
	d.calendar = false
	d.must_bosses = []
	assert_true(not _bosses_in(d.waves_for_night(8)).is_empty(), "after the calendar the endless nights rotate bosses again")
	d.free()


func test_the_call_bonus_is_what_the_button_promises() -> void:
	assert_eq(WaveDirector.call_bonus(9.0), int(round(9.0 * WaveDirector.CALL_BONUS_PER_SEC)))
	assert_eq(WaveDirector.call_bonus(0.0), 0)
	assert_eq(WaveDirector.call_bonus(-1.0), 0, "the last wave (next_in -1) pays nothing")


func test_the_command_centers_clear_calls_the_next_wave_at_once() -> void:
	var d := _make()
	d.start_night(3, 1, 7)
	while d.current_wave < 1:
		d.tick(0.05)
	d.dev_drop_called()
	for e in d.queue:
		assert_true(int(e["wave"]) > d.current_wave, "nothing of wave 1 left to come")
	assert_true(d.can_call(), "the next wave can be called at once, no cooldown")
	assert_true(d.call_next() > 0.0, "and it comes")
	d.tick(0.01)
	assert_eq(d.current_wave, 2, "wave 2 is out")
	d.free()


func test_the_command_centers_clear_on_the_last_wave_clears_the_night() -> void:
	var d := _make()
	d.start_night(1, 1, 7)
	var last := 0
	for e in d.queue:
		last = maxi(last, int(e["wave"]))
	var guard := 0
	while d.current_wave < last and guard < 20000:
		d.tick(0.05)
		guard += 1
	var cleared := [false]
	d.night_cleared.connect(func(_n: int) -> void: cleared[0] = true)
	for i in d.alive:
		d.enemy_died()
	d.dev_drop_called()
	assert_true(cleared[0], "the last wave gone: the night is cleared")
	d.free()
