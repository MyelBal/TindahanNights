extends TestCase
## Endless Siege (SiegeRules, SiegeDirector): the waves, the score, the lock on the campaign's save.

const CFG := "user://siege_unit_test.cfg"


func _bosses(w: Dictionary) -> int:
	var n := 0
	for t in w.types:
		if str(t).begins_with("boss"):
			n += int(w.types[t])
	return n


func test_on_fails_closed() -> void:
	assert_true(SiegeRules.on({"mode": "siege"}))
	for bad in [1, true, "Siege", "siege ", "", null, ["siege"]]:
		assert_true(not SiegeRules.on({"mode": bad}), "mode %s reads as the campaign" % str(bad))
	assert_true(not SiegeRules.on({}))
	assert_eq(SiegeRules.director({}), SiegeRules.NIGHT_DIRECTOR)
	assert_eq(SiegeRules.director({"mode": "siege"}), SiegeRules.DIRECTOR)


func test_every_wave_adds_up_and_the_bosses_come_on_the_fives() -> void:
	for k in range(1, 61):
		var w := SiegeRules.wave(k)
		var sum := 0
		for t in w.types:
			sum += int(w.types[t])
		assert_eq(sum, int(w.count), "wave %d: the kinds add up to the count" % k)
		var bosses := _bosses(w)
		assert_true(int(w.count) - bosses <= SiegeRules.MAX_WAVE_SIZE, "wave %d is at most 34 and its bosses" % k)
		assert_true(int(w.count) - bosses >= 1)
		var want := 0 if k % 5 != 0 else (2 if k >= 20 else 1)
		assert_eq(bosses, want, "wave %d bosses" % k)
		assert_eq(bool(w.get("boss", false)), want > 0)
		assert_true(float(SiegeRules.gap(k)) >= 14.0)
		assert_true((w.spawn_points as Array).size() >= 2)
		for t in w.types:
			assert_true(int(w.types[t]) >= 1, "no empty kind in wave %d" % k)
	assert_eq(SiegeRules.wave(1).types.keys(), ["walker"], "wave 1 is walkers")
	assert_true(SiegeRules.wave(8).types.has("sigbin"), "every kind has joined by wave 8")
	assert_true(SiegeRules.wave(5).types.has("boss_kapre") and SiegeRules.wave(10).types.has("boss_aswang") and SiegeRules.wave(15).types.has("boss"))


func test_the_hp_climbs_seven_percent_a_wave() -> void:
	assert_almost(SiegeRules.hp_mult(1), 1.0)
	assert_almost(SiegeRules.hp_mult(11), pow(1.07, 10))
	assert_almost(SiegeRules.hp_mult(0), 1.0)


func test_a_new_siege_has_the_five_towers_and_nine_hundred_pesos() -> void:
	var s := SiegeRules.new_game("hard")
	assert_true(SiegeRules.on(s))
	assert_eq(int(s.money), 900)
	assert_eq(int(s.day), 2, "day 2: elites and the store's softer second night")
	for t in ["turret", "wizard", "cannon", "salt", "bomb"]:
		assert_true(TowerRules.owned(s, t), t)
	assert_eq(TowerRules.loadout(s, "host"), ["turret", "wizard", "cannon", "salt", "bomb"])
	assert_true(s.guns.has("pistol") and s.guns.has("smg"))
	assert_eq(DifficultyRules.id(s), "hard")
	assert_eq(DifficultyRules.id(SiegeRules.new_game("godmode")), "normal", "an unknown level stays normal")


func test_the_score_and_the_best_per_difficulty() -> void:
	assert_eq(SiegeRules.score({"night": {"bounty": 120, "wave": 7}}), 1900)
	assert_eq(SiegeRules.score({}), 0)
	assert_eq(SiegeRules.score({"night": 5}), 0)
	SiegeRules.path_override = CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	assert_eq(SiegeRules.best("normal"), 0)
	assert_true(SiegeRules.submit("normal", 500), "the first score is a best")
	assert_true(not SiegeRules.submit("normal", 500), "a tie is not")
	assert_true(not SiegeRules.submit("normal", 300))
	assert_true(SiegeRules.submit("normal", 900))
	assert_eq(SiegeRules.best("normal"), 900)
	assert_eq(SiegeRules.best("hard"), 0, "each difficulty keeps its own")
	assert_eq(SiegeRules.best("nonsense"), 900, "a bad level reads as normal")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	SiegeRules.path_override = ""


func _director() -> Node:
	var d: Node = (load(SiegeRules.DIRECTOR) as GDScript).new()
	d.start_night(2, 2, 12345)
	return d


func test_ten_simulated_minutes_never_clear_and_the_waves_come_in_order() -> void:
	var d := _director()
	var cleared := [false]
	d.night_cleared.connect(func(_n: int) -> void: cleared[0] = true)
	var seen: Array[int] = []
	var dead_at: Array = []   # every creature dies two seconds after it appears
	for step in 6000:   # 10 minutes at 0.1 s
		for e in d.tick(0.1):
			dead_at.append(d.elapsed + 2.0)
			if seen.is_empty() or int(e.wave) != seen[-1]:
				seen.append(int(e.wave))
		while not dead_at.is_empty() and float(dead_at[0]) <= d.elapsed:
			dead_at.pop_front()
			d.enemy_died()
	assert_true(not cleared[0], "a siege is never cleared")
	assert_true(d.running)
	assert_true(not d.queue.is_empty(), "two waves are always queued ahead")
	assert_true(int(d.current_wave) >= 20, "about two dozen waves in ten minutes, got %d" % int(d.current_wave))
	var sorted := seen.duplicate()
	sorted.sort()
	assert_eq(seen.filter(func(w: int) -> bool: return w == 1).size(), 1)
	assert_eq(sorted[0], 1)
	for i in range(1, seen.size()):
		assert_true(seen[i] >= seen[i - 1] - 1, "waves start in order (a wave may overlap the last)")
	d.free()


func test_sixty_alive_hold_the_wave_clock() -> void:
	var d := _director()
	var peak := 0
	for step in 6000:
		d.tick(0.1)
		peak = maxi(peak, int(d.alive))
	assert_true(peak < SiegeRules.MAX_ALIVE + 6, "no one clears them: the director stops asking at 60, peak %d" % peak)
	var held: float = d.elapsed
	d.tick(1.0)
	assert_almost(d.elapsed, held, 0.0001, "the clock waits while 60 are out")
	d.enemy_died()   # one falls: the clock moves again
	for i in 5:
		d.enemy_died()
	d.tick(1.0)
	assert_true(d.elapsed > held)
	d.free()


func test_the_directors_own_hp_curve_and_no_sunrise() -> void:
	var d := _director()
	assert_almost(d.wave_mult(10), SiegeRules.hp_mult(10), 0.0001, "the child's static is the one reached through the instance")
	assert_true(d.time_left() > 1000.0)
	assert_eq(d.waves_for_night(5).size(), 3)
	d.free()


func test_calling_the_next_wave_early_pulls_the_unmade_waves_forward() -> void:
	var d := _director()
	for i in 200:
		d.tick(0.1)
	var before: float = d._next_at
	var got: float = d.call_next()
	assert_true(got >= 0.0)
	assert_almost(d._next_at, before - got, 0.0001)
	d.free()


## GameState names autoloads, so a headless test cannot run it: the locks are checked in its source instead
## (a siege's save_game returns before SaveFile.write; begin_siege never reaches set_aside or a save).
func test_the_arcade_never_touches_the_campaign_save() -> void:
	var src := FileAccess.get_file_as_string("res://autoload/game_state.gd")
	var save_at := src.find("func save_game()")
	var write_at := src.find("SaveFile.write", save_at)
	var guard_at := src.find("if SiegeRules.on(s):", save_at)
	assert_true(save_at >= 0 and guard_at > save_at and guard_at < write_at, "save_game checks the mode before it writes")
	var siege_at := src.find("func begin_siege(")
	var body := src.substr(siege_at, src.find("


", siege_at) - siege_at)
	assert_true(siege_at >= 0 and not body.contains("set_aside") and not body.contains("save_game") and not body.contains("load_save"),
			"begin_siege reads, sets aside and writes nothing")
	assert_true(src.count("SaveFile.set_aside") == 1 and src.find("SaveFile.set_aside") < siege_at, "only the campaign's begin sets a save aside")
