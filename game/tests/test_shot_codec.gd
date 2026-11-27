extends TestCase
## ShotCodec: the small gunfire messages that replaced one replicated node per pellet (round 6).


func test_a_shot_round_trips_in_26_bytes() -> void:
	var dir := Vector3(0.3, -0.1, -0.9).normalized()
	var data := ShotCodec.encode_shot(1234567, Vector3(1.5, 1.2, -7.25), dir, "shotgun", 3, 51234)
	assert_eq(data.size(), ShotCodec.SHOT_SIZE)
	var s := ShotCodec.decode_shot(data)
	assert_eq(s.shooter, 1234567)
	assert_vec_almost(s.origin, Vector3(1.5, 1.2, -7.25))
	assert_true((s.dir as Vector3).distance_to(dir) < 0.001)
	assert_eq(s.gun, "shotgun")
	assert_eq(s.level, 3)
	assert_eq(s.seed, 51234)


func test_the_seed_gives_every_screen_the_same_pellets() -> void:
	var a := RandomNumberGenerator.new()
	a.seed = 777
	var b := RandomNumberGenerator.new()
	b.seed = 777
	var pa := GunRules.spread_dirs(Vector3.FORWARD, 8, 12.0, a)
	var pb := GunRules.spread_dirs(Vector3.FORWARD, 8, 12.0, b)
	for i in pa.size():
		assert_vec_almost(pa[i], pb[i])


func test_a_broken_shot_is_refused() -> void:
	var good := ShotCodec.encode_shot(2, Vector3.ZERO, Vector3.FORWARD, "pistol", 1, 1)
	assert_eq(ShotCodec.decode_shot(good.slice(0, 25)), {})
	var bad_gun := good.duplicate()
	bad_gun[22] = 99   # gun index past GunRules.ORDER
	assert_eq(ShotCodec.decode_shot(bad_gun), {})
	var bad_level := good.duplicate()
	bad_level[23] = 0
	assert_eq(ShotCodec.decode_shot(bad_level), {})
	var zero_dir := good.duplicate()
	for i in range(16, 22):
		zero_dir[i] = 0
	assert_eq(ShotCodec.decode_shot(zero_dir), {})


func test_hits_round_trip_and_fit_one_packet() -> void:
	var hits := [[Vector3(1, 2, 3), 24, "head", false, 9], [Vector3(-4, 0.5, 2), 7, "", true, 65535]]
	var back := ShotCodec.decode_hits(ShotCodec.encode_hits(hits))
	assert_eq(back.size(), 2)
	assert_vec_almost(back[0][0], Vector3(1, 2, 3))
	assert_eq(back[0][1], 24)
	assert_eq(back[0][2], "head")
	assert_eq(back[0][3], false)
	assert_eq(back[1][2], "")
	assert_eq(back[1][3], true)
	assert_eq(back[1][4], 65535)
	var many := []
	for i in 200:
		many.append([Vector3.ZERO, 1, "body", false, i])
	var data := ShotCodec.encode_hits(many)
	assert_eq(data.size(), 1 + ShotCodec.MAX_HITS * ShotCodec.HIT_SIZE)
	assert_true(data.size() <= 1200)


func test_broken_hits_are_refused() -> void:
	var data := ShotCodec.encode_hits([[Vector3.ONE, 5, "legs", false, 1]])
	assert_eq(ShotCodec.decode_hits(data.slice(0, data.size() - 1)), [])
	var bad_zone := data.duplicate()
	bad_zone[15] = 9
	assert_eq(ShotCodec.decode_hits(bad_zone), [])
	var bad_flags := data.duplicate()
	bad_flags[16] = 4
	assert_eq(ShotCodec.decode_hits(bad_flags), [])
	assert_eq(ShotCodec.decode_hits(PackedByteArray()), [])
