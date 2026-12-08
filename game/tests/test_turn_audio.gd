extends TestCase
## Nobody on the crew can hear, so the loading turn is measured: never silent, building, not clipping.

const WINDOW := 0.25


func _windows(buf: PackedFloat32Array, from: float, to: float) -> Array:
	var out := []
	var t := from
	while t + WINDOW <= to + 0.001:
		out.append(Synth.rms(buf, t, WINDOW))
		t += WINDOW
	return out


func _mean(values: Array) -> float:
	var sum := 0.0
	for v in values:
		sum += float(v)
	return sum / values.size()


func test_the_dread_is_never_silent_and_builds_to_the_face() -> void:
	var t0 := Time.get_ticks_msec()
	var dread := TurnAudio.dread()
	var hit := TurnAudio.hit()
	var ms := Time.get_ticks_msec() - t0
	print("TurnAudio rendered in %d ms" % ms)
	assert_true(ms < 4000, "rendered in %d ms" % ms)
	var levels := _windows(dread, 0.0, 5.0)
	print("DREAD rms/0.25s ", levels.map(func(v: float) -> float: return snappedf(v, 0.001)))
	for i in levels.size():
		assert_true(levels[i] >= 0.05, "window at %.2f s is %.3f" % [i * WINDOW, levels[i]])
	var early := _mean(_windows(dread, 1.0, 2.0))
	var late := _mean(_windows(dread, 4.0, 5.0))
	assert_true(late >= 1.6 * early, "it builds: %.3f to %.3f" % [early, late])
	assert_true(Synth.rms(dread, 5.15, 0.25) <= 0.02, "the held breath before the face")
	# What a phone speaker keeps of it.
	var small := Synth.highpass(dread.duplicate(), 250.0)
	for v in _windows(small, 0.5, 5.0):
		assert_true(v >= 0.02, "on a phone speaker: %.3f" % v)
	var face := _windows(hit, 0.0, 1.25)
	print("HIT rms/0.25s ", face.map(func(v: float) -> float: return snappedf(v, 0.001)))
	assert_true(face[0] >= 0.3, "the face hits: %.3f" % face[0])
	for v in face:
		assert_true(v >= 0.1, "the laugh holds: %.3f" % v)
	for v in _windows(hit, 1.35, TurnAudio.HIT_SEC):
		assert_true(v >= 0.015, "the black and the iris are not silent: %.3f" % v)
	assert_true(Synth.peak(dread) <= 0.97 and Synth.peak(hit) <= 0.97, "no clipping")


func test_the_streams_fit_the_loading_screens_cuts() -> void:
	assert_almost(TurnAudio.DREAD_SEC, LoadingScreen.REVEAL_SEC, 0.02)
	assert_almost(TurnAudio.BLACK_AT, LoadingScreen.LUNGE_SEC, 0.02)
	assert_true(TurnAudio.HIT_SEC >= LoadingScreen.LUNGE_SEC + LoadingScreen.BLACK_SEC, "sound until the game opens")
	var beats := TurnAudio.beats()
	assert_true(beats.size() > 6)
	for i in range(2, beats.size()):
		assert_true(beats[i] - beats[i - 1] < beats[i - 1] - beats[i - 2], "the heart speeds up")
