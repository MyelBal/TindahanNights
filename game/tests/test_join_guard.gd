extends TestCase
## JoinGuard: the host's door check (the room secret from an invite code, or a home network / Tailscale address).

const SECRET := [10, 20, 30, 40]


func _s(bytes: Array = SECRET) -> PackedByteArray:
	return PackedByteArray(bytes)


func test_the_right_secret_gets_in_from_anywhere() -> void:
	var g := JoinGuard.new()
	assert_true(g.admits("198.51.100.4", _s(), _s(), 0.0))
	assert_true(g.admits("::ffff:198.51.100.4", _s(), _s(), 0.0), "IPv6-wrapped IPv4")


func test_a_wrong_or_missing_secret_from_the_internet_is_refused() -> void:
	var g := JoinGuard.new()
	assert_eq(g.admits("198.51.100.4", _s([10, 20, 30, 41]), _s(), 0.0), false)
	assert_eq(g.admits("198.51.100.5", PackedByteArray(), _s(), 0.0), false, "raw join from outside")
	assert_eq(g.admits("198.51.100.6", _s([10, 20, 30]), _s(), 0.0), false, "short secret")


func test_home_network_and_tailscale_join_without_a_code() -> void:
	var g := JoinGuard.new()
	for ip in ["192.168.1.20", "10.0.0.5", "172.16.3.4", "172.31.0.1", "100.80.1.2", "127.0.0.1", "::ffff:192.168.1.20"]:
		assert_true(g.admits(ip, PackedByteArray(), _s(), 0.0), ip)
	for ip in ["172.32.0.1", "100.128.0.1", "8.8.8.8", "", "fe80::1", "not.an.ip.x"]:
		assert_eq(g.admits(ip, PackedByteArray(), _s(), 0.0), false, ip)


func test_without_an_online_room_a_sent_secret_matches_nothing() -> void:
	var g := JoinGuard.new()
	assert_eq(g.admits("198.51.100.4", _s(), PackedByteArray(), 0.0), false)


func test_five_wrong_tries_block_the_address_for_a_minute() -> void:
	var g := JoinGuard.new()
	var wrong := _s([0, 0, 0, 0])
	for i in JoinGuard.MAX_FAILS:
		assert_eq(g.admits("198.51.100.4", wrong, _s(), float(i)), false)
	assert_true(g.blocked("198.51.100.4", 10.0))
	assert_eq(g.admits("198.51.100.4", _s(), _s(), 10.0), false, "even the right secret waits out the block")
	assert_true(g.blocked("::ffff:198.51.100.4", 10.0), "the wrapped form is the same address")
	assert_eq(g.blocked("198.51.100.9", 10.0), false, "other addresses are not blocked")
	assert_true(g.admits("198.51.100.4", _s(), _s(), JoinGuard.BLOCK_SEC + 1.0), "the block runs out")


func test_a_success_clears_earlier_failures() -> void:
	var g := JoinGuard.new()
	for i in JoinGuard.MAX_FAILS - 1:
		g.admits("198.51.100.4", _s([0, 0, 0, 0]), _s(), 0.0)
	assert_true(g.admits("198.51.100.4", _s(), _s(), 1.0))
	assert_eq(g.tracked(), 0)


func test_a_flood_of_addresses_stays_bounded() -> void:
	var g := JoinGuard.new()
	for i in JoinGuard.MAX_TRACKED + 50:
		g.admits("198.51.%d.%d" % [i / 256, i % 256], PackedByteArray(), _s(), 0.0)
	assert_true(g.tracked() <= JoinGuard.MAX_TRACKED, str(g.tracked()))


func test_same_compares_whole_byte_arrays() -> void:
	assert_true(JoinGuard.same(_s(), _s()))
	assert_eq(JoinGuard.same(_s(), _s([10, 20, 30, 41])), false)
	assert_eq(JoinGuard.same(_s(), _s([10, 20, 30])), false)
	assert_true(JoinGuard.same(PackedByteArray(), PackedByteArray()))
