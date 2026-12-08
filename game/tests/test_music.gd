extends TestCase


func test_music_follows_the_phase_and_the_bosses() -> void:
	assert_eq(Snd.track_for("day"), "day")
	assert_eq(Snd.track_for("summary"), "day")
	assert_eq(Snd.track_for("night"), "night")
	assert_eq(Snd.track_for("night", 1), "boss")
	assert_eq(Snd.track_for("night", 0), "night", "back to the night theme when the boss is down")
	assert_eq(Snd.track_for("expedition"), "forest")
	assert_eq(Snd.track_for("dawn", 2), "title", "dawn is calm even if a boss was out")
	assert_eq(Snd.track_for("night", 0, "finale"), "final", "the finale night has its own track")
	assert_eq(Snd.track_for("night", 2, "finale"), "final", "bosses and all")
	assert_eq(Snd.track_for("night", 1, "boss"), "boss")
	assert_eq(Snd.track_for("day", 0, "finale"), "day")


# Round 6: the CC0 tracks in res://music (game/music/CREDITS.md) load as looping Ogg Vorbis, each at most
# 4 MB and 20 MB in all, so the export stays small. The loop comes from Sfx's loader, not from the .import
# file (those are not in git), so a fresh checkout loops too.
func test_the_shipped_tracks_loop_and_stay_small() -> void:
	var total := 0
	var sfx_script = load("res://autoload/sfx.gd")
	for name in ["night", "boss", "final", "forest"]:
		var path := "res://music/%s.ogg" % name
		assert_true(ResourceLoader.exists(path), path)
		var st = sfx_script._own_track(name)
		assert_true(st is AudioStreamOggVorbis, path)
		assert_true(st.loop, path + " loops")
		var size := FileAccess.get_file_as_bytes(path).size()
		assert_true(size > 0 and size <= 4 * 1024 * 1024, "%s is %d bytes" % [path, size])
		total += size
	assert_true(total <= 20 * 1024 * 1024, "%d bytes in all" % total)


func test_a_second_quick_track_change_kills_the_first_fade() -> void:
	var sfx = load("res://autoload/sfx.gd").new()
	tree.root.add_child(sfx)
	for i in 2:   # the runner works before the tree starts, so no _ready: only the decks are needed
		var deck := AudioStreamPlayer.new()
		sfx.add_child(deck)
		sfx._decks.append(deck)
	sfx._music = sfx._decks[0]
	for n in ["a", "b"]:
		var w := AudioStreamWAV.new()
		w.data = PackedByteArray([0, 0, 0, 0])
		sfx._streams["music_" + n] = w
	sfx._start_music("a")
	sfx._start_music("b")   # the first fade now has an old deck to stop
	var first: Tween = sfx._music_tween
	assert_true(first.is_valid(), "a live fade to kill")
	sfx._start_music("a")   # that deck is wanted again before the fade ends
	assert_eq(first.is_valid(), false, "it would have stopped the playing deck")
	sfx.music("")
	var silence: Tween = sfx._music_tween
	sfx._start_music("b")
	assert_eq(silence.is_valid(), false)
	sfx.free()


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


## Godot plays the sample loop_end too. A loop without one there reads past its data, and v1.0.3 crashed every phone
## when the title music came round.
func test_every_loop_has_the_sample_its_loop_ends_on() -> void:
	var sfx = load("res://autoload/sfx.gd").new()
	var loops := {"short": Synth.wav(PackedFloat32Array([0.5, -0.5, 0.25]), true)}
	for name in ["title", "day", "night", "boss", "forest", "memory"]:
		loops[name] = sfx._make_music(name)
	for name: String in SoundBank.LOOPS:
		loops[name] = Synth.wav(SoundBank.make(name), true)
	for name in loops:
		var w: AudioStreamWAV = loops[name]
		assert_eq(w.loop_mode, AudioStreamWAV.LOOP_FORWARD, name)
		assert_true(w.loop_end > 0 and (w.loop_end + 1) * 2 <= w.data.size(), "%s: loop_end %d, %d bytes" % [name, w.loop_end, w.data.size()])
		assert_eq(w.data.decode_s16(w.loop_end * 2), w.data.decode_s16(0), name + " comes round to its first sample")
	assert_eq(Synth.wav(PackedFloat32Array(), true).loop_mode, AudioStreamWAV.LOOP_DISABLED, "nothing to loop")
	assert_eq(Synth.wav(PackedFloat32Array([0.5, -0.5])).data.size(), 4, "a sound that plays once is only itself")
	sfx.free()


func test_only_synth_makes_loops() -> void:
	var dirs := ["res://autoload", "res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for d in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and f != "synth.gd":
				assert_true(not FileAccess.get_file_as_string(dir.path_join(f)).contains(".loop_end"), f)
