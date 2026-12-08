extends TestCase

const PUBLIC := ["combo_up", "streak_1", "streak_2", "streak_3", "streak_4", "streak_5", "card_pick", "card_flip",
	"claw_start", "claw_move", "claw_drop", "claw_grab", "claw_miss", "plush_win", "heart_pop", "bakunawa_rise",
	"bakunawa_roar", "bakunawa_bite", "bakunawa_down", "cutscene_in", "cutscene_out", "cutscene_hit", "victory",
	"dawn_swell"]


func test_every_sound_is_audible_clean_and_the_right_length() -> void:
	for name: String in SoundBank.SECONDS:
		var buf := SoundBank.make(name)
		var peak := Synth.peak(buf)
		assert_true(peak >= 0.02 and peak <= 1.0, "%s peak %.3f" % [name, peak])
		var finite := true
		for v in buf:
			finite = finite and is_finite(v)
		assert_true(finite, name + " has no NaN")
		var sec := float(buf.size()) / Synth.RATE
		var want := float(SoundBank.SECONDS[name])
		assert_true(absf(sec - want) <= want * 0.25, "%s is %.2f s" % [name, sec])
		if name in SoundBank.LOOPS:
			assert_true(absf(buf[0] - buf[buf.size() - 1]) < 0.05, name + " loops without a click")


func test_the_public_names_exist_and_unknown_ones_are_silent() -> void:
	for name in PUBLIC:
		assert_true(SoundBank.SECONDS.has(name), name)
	assert_eq(SoundBank.make("nope").size(), 0)


func test_the_combo_climbs_and_is_clamped() -> void:
	for level in range(1, 13):
		assert_true(SoundBank.combo_pitch(level) > SoundBank.combo_pitch(level - 1), "level %d" % level)
	assert_almost(SoundBank.combo_pitch(-3), 1.0)
	assert_almost(SoundBank.combo_pitch(99), SoundBank.combo_pitch(12))


func test_each_friend_has_its_own_squeak() -> void:
	var heard := {}
	for id: String in PlushRules.ORDER:
		assert_true(SoundBank.SECONDS.has("squeak_" + id), id)
		var buf := SoundBank.make("squeak_" + id)
		assert_true(not heard.has(buf), id + " sounds like another friend")
		heard[buf] = true
