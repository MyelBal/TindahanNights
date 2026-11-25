extends TestCase


func test_music_follows_the_phase_and_the_bosses() -> void:
	assert_eq(Snd.track_for("day"), "day")
	assert_eq(Snd.track_for("summary"), "day")
	assert_eq(Snd.track_for("night"), "night")
	assert_eq(Snd.track_for("night", 1), "boss")
	assert_eq(Snd.track_for("night", 0), "night", "back to the night theme when the boss is down")
	assert_eq(Snd.track_for("expedition"), "forest")
	assert_eq(Snd.track_for("dawn", 2), "title", "dawn is calm even if a boss was out")


func test_night_and_boss_themes_are_their_own_loops() -> void:
	var sfx = load("res://autoload/sfx.gd").new()
	var night: AudioStreamWAV = sfx._make_night()
	var boss: AudioStreamWAV = sfx._make_boss()
	assert_eq(night.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(boss.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	# 8 bars of 4: night at 60 bpm (32 s), the boss theme driving at 138 (about 14 s).
	assert_almost(night.get_length(), 32.0, 0.1)
	assert_almost(boss.get_length(), 32.0 * 60.0 / 138.0, 0.1)
	sfx.free()
