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
		if d.alive > 0 and d.overtime > 1.0:
			d.enemy_died()  # players clear each wave a moment after it is fully out
	assert_eq(spawns.size(), total)
	assert_eq(waves_seen, range(1, WaveDirector.WAVES + 1))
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


func test_hp_multiplier_only_after_authored_nights() -> void:
	assert_almost(WaveDirector.hp_mult(3, 3), 1.0)
	assert_almost(WaveDirector.hp_mult(5, 3), 1.24)
	var d := _make()
	var q: Array = d.build_spawn_queue(4, 2, 1)
	assert_true(q.size() > 0)
	d.free()



func test_next_wave_waits_and_overtime_fines() -> void:
	var d := _make()
	var waves_seen: Array = []
	var fines: Array = []
	d.wave_started.connect(func(n): waves_seen.append(n))
	d.overtime_fine.connect(func(a): fines.append(a))
	d.start_night(1, 2, 3)
	for i in 600:
		d.tick(0.1)  # nobody kills anything for 60 s
	assert_eq(waves_seen, [1], "wave 2 waits for wave 1 to be cleared")
	assert_true(d.overtime > 20.0)
	assert_eq(fines.size(), WaveDirector.fines_after(d.overtime))
	assert_eq(WaveDirector.fines_after(10.0), 0)
	assert_eq(WaveDirector.fines_after(30.0), 1)
	assert_eq(WaveDirector.fines_after(46.0), 2)
	while d.alive > 0:
		d.enemy_died()
	for i in 200:
		d.tick(0.1)
	assert_true(waves_seen.has(2), "cleared: the next wave comes")
	d.free()


func test_first_nights_are_gentle_on_the_store() -> void:
	var W = load("res://scripts/wave_director.gd")
	assert_almost(W.store_dmg_mult(1), 0.5, 0.001)
	assert_almost(W.store_dmg_mult(2), 0.75, 0.001)
	assert_almost(W.store_dmg_mult(3), 1.0, 0.001)
	assert_almost(W.store_dmg_mult(9), 1.0, 0.001)


func test_every_night_is_ten_waves_growing_stranger() -> void:
	var d := _make()
	for night in [1, 2, 3, 5, 8]:
		var waves: Array = d.waves_for_night(night)
		assert_eq(waves.size(), WaveDirector.WAVES, "night %d has ten waves" % night)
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
		assert_true((waves[9].types as Dictionary).size() >= (waves[0].types as Dictionary).size(), "more kinds late")
	var authored := 0
	for w in d.nights[1].waves:
		authored += int(w.count)
	var ten := 0
	for w in d.waves_for_night(2):
		ten += int(w.count)
	var newcomers := 0
	for t in WaveDirector.newcomers(2):
		newcomers += int(WaveDirector.newcomers(2)[t])
	assert_true(absi(ten - newcomers - authored) <= 12, "the authored creatures plus the newcomers (%d vs %d + %d)" % [ten, authored, newcomers])
	assert_true(bool(d.waves_for_night(2)[9].get("boss", false)), "the boss closes the last wave")


func test_calling_the_next_wave_early() -> void:
	var d := _make()
	d.start_night(1, 1, 7)
	for i in 400:
		d.tick(0.05)
		if d.current_wave >= 1:
			break
	assert_true(d.has_next())
	var before: float = float(d.queue[0]["delay"])
	var sec: float = d.call_next()
	assert_true(sec > 0.0, "skipped %.1f s" % sec)
	var due: Array = d.tick(0.01)
	var next_started := false
	for e in due:
		if int(e["wave"]) > 1:
			next_started = true
	assert_true(next_started or float(d.queue[0]["delay"]) < before, "the next wave comes now")
	d.free()



func test_newer_stranger_creatures_join_later_waves_and_nights() -> void:
	var d := _make()
	assert_true(WaveDirector.newcomers(1).is_empty(), "night 1: the classics only")
	assert_true(WaveDirector.newcomers(4).has("sigbin") and WaveDirector.newcomers(4).has("santelmo"))
	var waves: Array = d.waves_for_night(5)
	for k in waves.size():
		for t in waves[k].types:
			var first := int(WaveDirector.UNLOCK.get(t, 1))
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
