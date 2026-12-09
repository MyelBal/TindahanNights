extends TestCase
## Kill streaks and the Perfect Pair (StreakRules), and the "wave cleared" count (WaveDirector).


func test_a_streak_lasts_four_seconds_between_kills() -> void:
	var book := {}
	assert_eq(StreakRules.add(book, 1, 10.0), 1)
	assert_eq(StreakRules.add(book, 1, 13.9), 2, "3.9 s later it goes on")
	assert_eq(StreakRules.add(book, 1, 18.0), 1, "4.1 s later it starts again")


func test_two_players_streaks_do_not_mix() -> void:
	var book := {}
	StreakRules.add(book, 1, 0.0)
	assert_eq(StreakRules.add(book, 2, 0.1), 1)
	assert_eq(StreakRules.add(book, 1, 0.2), 2)


func test_tiers_are_reached_at_exact_counts() -> void:
	for n in [2, 3, 5, 8, 12, 16, 20, 30, 40]:
		assert_true(not StreakRules.tier_at(n).is_empty(), "a tier at %d" % n)
	for n in [0, 1, 4, 6, 19, 21, 25]:
		assert_true(StreakRules.tier_at(n).is_empty(), "no tier at %d" % n)
	assert_eq(StreakRules.tier_at(30).text, "BARANGAY LEGEND!")


func test_the_night_pays_at_most_the_cap() -> void:
	assert_eq(StreakRules.allowed(0, 100), 100)
	assert_eq(StreakRules.allowed(280, 100), 20, "only what is left")
	assert_eq(StreakRules.allowed(StreakRules.NIGHT_CAP, 100), 0)
	assert_eq(StreakRules.allowed(StreakRules.NIGHT_CAP + 50, 100), 0, "never negative")


func test_a_pair_needs_both_players_killing_together() -> void:
	var book := {1: {"n": 9, "t": 10.0}}
	assert_true(not StreakRules.pair(book, 10.0), "one player alone is never a pair")
	book[2] = {"n": 1, "t": 9.0}
	assert_true(StreakRules.pair(book, 10.0))
	assert_true(not StreakRules.pair(book, 12.5), "the partner's kill is over 3 s old")
	book[1] = {"n": 3, "t": 10.0}
	assert_true(not StreakRules.pair(book, 10.0), "4 kills between them is not enough")


func test_a_wave_is_down_when_all_sent_so_far_are_dead() -> void:
	var w: Node = load("res://scripts/wave_director.gd").new()
	w.current_wave = 0
	assert_true(not w.wave_down(), "nothing was sent yet")
	w.current_wave = 1
	w.alive = 0
	w.queue.assign([{"wave": 1}])
	assert_true(not w.wave_down(), "one of this wave still has to appear")
	w.queue.assign([{"wave": 2}])
	assert_true(w.wave_down())
	w.alive = 1
	assert_true(not w.wave_down())
	w.free()


func test_dawn_tells_the_nights_best_and_pairs() -> void:
	var s := {"phase": "night", "night": {}, "streak_best": 5}
	StreakRules.tally(s, 3, false)
	assert_eq(StreakRules.dawn_line(s.night).text, "Best streak 3  ·  Perfect Pairs 0")
	assert_true(not StreakRules.dawn_line(s.night).best)
	StreakRules.tally(s, 5, true)
	assert_true(not StreakRules.dawn_line(s.night).best, "equal is not beating it")
	StreakRules.tally(s, 7, false)
	StreakRules.tally(s, 2, false)
	assert_eq(StreakRules.dawn_line(s.night).text, "Best streak 7  ·  Perfect Pairs 1  ·  New best!")
	assert_eq(int(s.streak_best), 7)


func test_dawn_stays_quiet_on_a_quiet_night_and_old_saves() -> void:
	assert_eq(StreakRules.dawn_line({}).text, "")
	var forest := {"phase": "expedition", "night": {}}   # an old save: no streak_best either
	StreakRules.tally(forest, 9, true)
	assert_eq(int(forest.streak_best), 9)
	assert_true(forest.night.is_empty(), "the forest is not the night's report")
