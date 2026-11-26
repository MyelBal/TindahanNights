extends TestCase
## Netcode step 1 (docs/NETCODE.md): the host's boundary check of the inputs players send.


func _in(seq: int, move := Vector2(0.6, 0.8), pitch := 0.2, buttons := PlayerInput.JUMP | PlayerInput.FIRE) -> Array:
	return PlayerInput.pack(seq, 100 + seq, move, 1.0, pitch, buttons)


func test_a_well_formed_newer_input_is_taken() -> void:
	assert_true(PlayerInput.valid(_in(5), 4))
	assert_true(PlayerInput.valid(_in(1), 0), "the first input of a session")
	assert_eq(PlayerInput.move_of(_in(5)), Vector2(0.6, 0.8))
	assert_eq(PlayerInput.buttons_of(_in(5)), PlayerInput.JUMP | PlayerInput.FIRE)


func test_stale_and_repeated_inputs_are_refused() -> void:
	assert_true(not PlayerInput.valid(_in(4), 4), "the same input twice")
	assert_true(not PlayerInput.valid(_in(3), 4), "an older one")


func test_a_forged_input_fails_closed() -> void:
	assert_true(not PlayerInput.valid(_in(5, Vector2(1.0, 1.0)), 0), "faster than full stick (a speed hack)")
	assert_true(not PlayerInput.valid(_in(5, Vector2(NAN, 0.0)), 0), "not a number")
	assert_true(not PlayerInput.valid(_in(5, Vector2(INF, 0.0)), 0), "infinite")
	assert_true(not PlayerInput.valid(_in(5, Vector2.ZERO, 3.0), 0), "looking past straight up")
	assert_true(not PlayerInput.valid(_in(5, Vector2.ZERO, 0.0, 128), 0), "a button the game does not have")
	assert_true(not PlayerInput.valid(_in(5, Vector2.ZERO, 0.0, -1), 0), "negative button bits")
	assert_true(not PlayerInput.valid(_in(4 + PlayerInput.SEQ_JUMP_MAX + 1), 4), "a sequence leaping a minute ahead")
	assert_true(PlayerInput.valid(_in(4 + PlayerInput.SEQ_JUMP_MAX), 4), "a long hitch is still fine")


func test_a_malformed_input_fails_closed() -> void:
	assert_true(not PlayerInput.valid(null, 0))
	assert_true(not PlayerInput.valid("5,0,0", 0))
	assert_true(not PlayerInput.valid([5, 105, 0.0, 0.0, 1.0, 0.2], 0), "a field missing")
	assert_true(not PlayerInput.valid([5, 105, 0.0, 0.0, 1.0, 0.2, 0, 9], 0), "a field too many")
	assert_true(not PlayerInput.valid([5.0, 105, 0.0, 0.0, 1.0, 0.2, 0], 0), "a float sequence")
	assert_true(not PlayerInput.valid([5, 105, "0", 0.0, 1.0, 0.2, 0], 0), "a string in a number's place")
	assert_true(not PlayerInput.valid([5, 105, 0.0, 0.0, 1.0, 0.2, 1.0], 0), "float buttons")


func test_a_packet_gives_its_new_inputs_oldest_first() -> void:
	var got := PlayerInput.accept([_in(7), _in(5), _in(6)], 5)
	assert_eq(got.size(), 2, "5 was taken from the last packet")
	assert_eq(PlayerInput.seq_of(got[0]), 6)
	assert_eq(PlayerInput.seq_of(got[1]), 7)


func test_redundancy_covers_a_lost_packet() -> void:
	# Packets 1 [1], 2 [1,2], 3 [1,2,3], 4 [2,3,4]: packet 3 is lost; packet 4 still brings input 3.
	var last := 0
	for p in [[_in(1)], [_in(1), _in(2)], [_in(2), _in(3), _in(4)]]:
		for a in PlayerInput.accept(p, last):
			assert_eq(PlayerInput.seq_of(a), last + 1, "no input skipped, none twice")
			last = PlayerInput.seq_of(a)
	assert_eq(last, 4)


func test_a_bad_input_in_a_packet_drops_only_itself() -> void:
	var bad := _in(6, Vector2(3.0, 0.0))
	var got := PlayerInput.accept([_in(5), bad, _in(7)], 4)
	assert_eq(got.size(), 2)
	assert_eq(PlayerInput.seq_of(got[1]), 7)


func test_an_oversized_or_junk_packet_is_dropped_whole() -> void:
	assert_eq(PlayerInput.accept([_in(1), _in(2), _in(3), _in(4)], 0).size(), 0, "more than REDUNDANCY inputs")
	assert_eq(PlayerInput.accept("junk", 0).size(), 0)
	assert_eq(PlayerInput.accept(null, 0).size(), 0)
	assert_eq(PlayerInput.accept([null, "x", _in(1)], 0).size(), 1, "junk entries skipped, the real one kept")
