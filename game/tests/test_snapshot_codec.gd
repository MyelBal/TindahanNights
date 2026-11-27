extends TestCase
## SnapshotCodec: the partner rebuilds the host's exact state from deltas against a state it confirmed.


func _day() -> Dictionary:
	var s := StoreRules.new_game()
	s.towers = {}
	s.guns = GunRules.default_guns()
	StoreRules.start_day(s)
	return s


func _send(s: Dictionary, base_state: Dictionary, base_kb: Dictionary) -> Dictionary:
	var p := SnapshotCodec.pack(SnapshotCodec.delta(s, SnapshotCodec.key_bytes(s), base_kb))
	return SnapshotCodec.apply(base_state, SnapshotCodec.unpack(p[0], p[1]))


func test_a_full_state_round_trips() -> void:
	var s := _day()
	var p := SnapshotCodec.pack(SnapshotCodec.full(s))
	assert_eq(SnapshotCodec.apply({}, SnapshotCodec.unpack(p[0], p[1])), s)


func test_deltas_rebuild_the_exact_state_through_a_day() -> void:
	var s := _day()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var base := s.duplicate(true)
	var base_kb := SnapshotCodec.key_bytes(base)
	for i in 300:
		StaffRules.tick(s, 0.1, rng)
		StoreRules.tick(s, 0.1, rng)
		if i % 2 == 1:
			var got := _send(s, base, base_kb)
			assert_eq(var_to_bytes(got), var_to_bytes(s), "step %d" % i)
			base = got
			base_kb = SnapshotCodec.key_bytes(base)


func test_a_delta_carries_only_what_changed_and_fits_one_packet() -> void:
	var s := _day()
	var base_kb := SnapshotCodec.key_bytes(s)
	s.clock = float(s.clock) + 0.01
	var d := SnapshotCodec.delta(s, SnapshotCodec.key_bytes(s), base_kb)
	assert_eq(d.c.keys(), ["clock"])
	assert_eq(d.r, [])
	var full_size: int = SnapshotCodec.pack(SnapshotCodec.full(s))[1].size()
	var delta_size: int = SnapshotCodec.pack(d)[1].size()
	assert_true(delta_size < 200, "a clock tick is tiny (%d bytes)" % delta_size)
	assert_true(full_size < 1392, "even the full state fits one ENet packet compressed (%d bytes)" % full_size)


func test_removed_keys_are_removed_and_the_base_is_untouched() -> void:
	var base := {"a": 1, "b": {"x": [1, 2]}, "gone": true}
	var s := {"a": 2, "b": {"x": [1, 2]}}
	var got := _send(s, base, SnapshotCodec.key_bytes(base))
	assert_eq(got, s)
	assert_eq(base, {"a": 1, "b": {"x": [1, 2]}, "gone": true}, "the base stays as it was (it may be needed again)")
	got.b.x.append(3)
	assert_eq(base.b.x, [1, 2], "the new state shares nothing with the base")


func test_damaged_or_hostile_bytes_fail_closed() -> void:
	var p := SnapshotCodec.pack(SnapshotCodec.full({"a": 1}))
	assert_eq(SnapshotCodec.unpack(p[0] + 1, p[1]), {}, "wrong size")
	assert_eq(SnapshotCodec.unpack(0, p[1]), {})
	assert_eq(SnapshotCodec.unpack(SnapshotCodec.MAX_RAW + 1, p[1]), {}, "too big to decode")
	assert_eq(SnapshotCodec.unpack(10, PackedByteArray([1, 2, 3])), {}, "garbage")
	var not_a_snapshot := var_to_bytes([1, 2])
	assert_eq(SnapshotCodec.unpack(not_a_snapshot.size(), not_a_snapshot.compress(FileAccess.COMPRESSION_ZSTD)), {}, "not a payload")
