extends TestCase
## InviteCode: the 16-character code the host sends to be joined over the internet (address, port, secret).


func test_a_code_round_trips_address_port_and_secret() -> void:
	var secret := PackedByteArray([1, 2, 250, 255])
	var code := InviteCode.make("203.0.113.7", 7777, secret)
	assert_eq(code.length(), 19, "16 characters in four groups of four")
	assert_eq(code.count("-"), 3)
	var r := InviteCode.parse(code)
	assert_true(r.ok, str(r.error))
	assert_eq(r.host, "203.0.113.7")
	assert_eq(r.port, 7777)
	assert_eq(r.secret, secret)


func test_the_extremes_round_trip() -> void:
	for c in [["255.255.255.255", 65535, [255, 255, 255, 255]], ["1.0.0.0", 1, [0, 0, 0, 0]]]:
		var r := InviteCode.parse(InviteCode.make(c[0], c[1], PackedByteArray(c[2])))
		assert_true(r.ok, str(c))
		assert_eq(r.host, c[0])
		assert_eq(r.port, c[1])
		assert_eq(r.secret, PackedByteArray(c[2]))


func test_codes_never_use_look_alike_letters() -> void:
	for i in 40:
		var code := InviteCode.make("198.51.100.%d" % i, 7777, Crypto.new().generate_random_bytes(4))
		for bad in ["I", "L", "O", "U"]:
			assert_true(not code.contains(bad), code)


func test_typed_codes_forgive_case_spaces_and_look_alikes() -> void:
	var code := InviteCode.make("203.0.113.7", 7777, PackedByteArray([9, 8, 7, 6]))
	var messy := " " + code.to_lower().replace("-", " ") + " "
	var r := InviteCode.parse(messy)
	assert_true(r.ok)
	assert_eq(r.host, "203.0.113.7")
	# A 0 read as O and a 1 read as I or L still parse to the same thing.
	var typed := code.replace("0", "O").replace("1", "l")
	assert_eq(InviteCode.parse(typed).secret, PackedByteArray([9, 8, 7, 6]))


func test_bad_codes_fail_closed_with_a_message() -> void:
	for bad in ["", "ABCD", "ABCD-EFGH-JKMN-PQRS-TV", "ABCD-EFGH-JKMN-PQR#", "ABCD-EFGH-JKMN-PQRU"]:
		var r := InviteCode.parse(bad)
		assert_eq(r.ok, false, bad)
		assert_true(str(r.error) != "", bad)
	# All zeros decodes to address 0.0.0.0, port 0: not a real code.
	assert_eq(InviteCode.parse("0000-0000-0000-0000").ok, false)


func test_make_refuses_what_a_code_cannot_carry() -> void:
	var s := PackedByteArray([1, 2, 3, 4])
	assert_eq(InviteCode.make("2001:db8::1", 7777, s), "", "IPv6")
	assert_eq(InviteCode.make("203.0.113", 7777, s), "")
	assert_eq(InviteCode.make("203.0.113.300", 7777, s), "")
	assert_eq(InviteCode.make("203.0.113.7", 0, s), "")
	assert_eq(InviteCode.make("203.0.113.7", 70000, s), "")
	assert_eq(InviteCode.make("203.0.113.7", 7777, PackedByteArray([1, 2, 3])), "", "secret size")


func test_looks_like_tells_codes_from_addresses() -> void:
	assert_true(InviteCode.looks_like("K7QM-2D9X-4HRT-0BCA"))
	assert_true(InviteCode.looks_like("k7qm2d9x4hrt0bca"))
	assert_eq(InviteCode.looks_like("192.168.1.20"), false)
	assert_eq(InviteCode.looks_like("her-laptop.tail1234.ts.net"), false)
	assert_eq(InviteCode.looks_like("1.2.3.4:7777"), false)
