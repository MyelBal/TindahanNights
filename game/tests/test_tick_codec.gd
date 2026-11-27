extends TestCase
## TickCodec: the network tick's packet survives the trip intact, and anything malformed is refused whole.


func _sample() -> PackedByteArray:
	return TickCodec.encode(123456, 70000, 69950, 12,
		[[1, Vector3(1.5, 0.25, -3.0), 1.0, -0.3, true, Vector3.INF],
		 [77, Vector3(-2, 1, 2), 5.5, 0.5, false, Vector3(4, 0, 4)]],
		[[9, Vector3(10, 0, 11), 3.0], [10, Vector3(-1, 0, -1), 0.0]])


func test_a_packet_comes_back_as_it_went() -> void:
	var d := TickCodec.decode(_sample())
	assert_eq(d.frame, 123456)
	assert_eq(d.t, 70000)
	assert_eq(d.echo, 69950)
	assert_eq(d.hold, 12)
	assert_eq(d.players.size(), 2)
	var a: Array = d.players[0]
	assert_eq(a[0], 1)
	assert_vec_almost(a[1], Vector3(1.5, 0.25, -3.0))
	assert_almost(a[2], 1.0, 0.001)
	assert_almost(a[3], -0.3, 0.001)
	assert_eq(a[4], true)
	assert_eq(a[5], Vector3.INF, "no ghost held")
	var b: Array = d.players[1]
	assert_almost(b[2], 5.5, 0.001)
	assert_eq(b[4], false)
	assert_vec_almost(b[5], Vector3(4, 0, 4))
	assert_eq(d.creatures.size(), 2)
	assert_eq(d.creatures[0][0], 9)
	assert_vec_almost(d.creatures[0][1], Vector3(10, 0, 11))
	assert_almost(d.creatures[0][2], 3.0, 0.001)


func test_it_is_small() -> void:
	var one_player := TickCodec.encode(1, 1, 1, 1, [[1, Vector3.ONE, 0.0, 0.0, false, Vector3.INF]], [])
	assert_eq(one_player.size(), TickCodec.HEAD + 1 + TickCodec.PLAYER + 1)
	assert_true(one_player.size() <= 40, "a joiner's tick is %d bytes" % one_player.size())


func test_the_fullest_packet_fits_one_datagram() -> void:
	var ghost := Vector3(1, 0, 1)
	var players := [[1, Vector3.ONE, 0.0, 0.0, true, ghost], [2, Vector3.ONE, 0.0, 0.0, true, ghost]]
	var many := []
	for i in 200:
		many.append([i + 1, Vector3.ZERO, 0.0])
	var size := TickCodec.encode(1, 1, 0, 0, players, many).size()
	assert_true(size <= 1100, "the fullest tick is %d bytes" % size)


func test_counts_over_the_limit_are_cut_when_sending() -> void:
	var many := []
	for i in TickCodec.MAX_CREATURES + 20:
		many.append([i + 1, Vector3.ZERO, 0.0])
	var d := TickCodec.decode(TickCodec.encode(1, 1, 0, 0, [], many))
	assert_eq(d.creatures.size(), TickCodec.MAX_CREATURES)


func test_anything_malformed_is_refused() -> void:
	var good := _sample()
	assert_eq(TickCodec.decode(PackedByteArray()), {})
	var wrong := good.duplicate()
	wrong[0] = TickCodec.VERSION + 1
	assert_eq(TickCodec.decode(wrong), {}, "another build's packet")
	for cut in [1, 5, TickCodec.HEAD, TickCodec.HEAD + 10, good.size() - 1]:
		assert_eq(TickCodec.decode(good.slice(0, cut)), {}, "cut at %d" % cut)
	var longer := good.duplicate()
	longer.append(0)
	assert_eq(TickCodec.decode(longer), {}, "a trailing byte")
	var flags := TickCodec.encode(1, 1, 0, 0, [[1, Vector3.ZERO, 0.0, 0.0, false, Vector3.INF]], [])
	flags[TickCodec.HEAD + 1 + TickCodec.PLAYER - 1] = 0x80
	assert_eq(TickCodec.decode(flags), {}, "an unknown flag")
	var nobody := TickCodec.encode(1, 1, 0, 0, [[0, Vector3.ZERO, 0.0, 0.0, false, Vector3.INF]], [])
	assert_eq(TickCodec.decode(nobody), {}, "player id 0")
	var nan := TickCodec.encode(1, 1, 0, 0, [[1, Vector3(NAN, 0, 0), 0.0, 0.0, false, Vector3.INF]], [])
	assert_eq(TickCodec.decode(nan), {}, "a position that is not a number")
	var crowd := TickCodec.encode(1, 1, 0, 0, [], [])
	crowd[crowd.size() - 1] = TickCodec.MAX_CREATURES + 1
	assert_eq(TickCodec.decode(crowd), {}, "more creatures than a packet may hold")
