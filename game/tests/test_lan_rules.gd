extends TestCase


func test_reply_round_trip() -> void:
	var r := LanRules.parse_reply(LanRules.reply(7777, 12, LanRules.version(), "Myel"), "192.168.1.20")
	assert_eq(r.ip, "192.168.1.20")
	assert_eq(r.port, 7777)
	assert_eq(r.day, 12)
	assert_eq(r.name, "Myel")
	assert_true(r.same_version)


func test_reply_name_cannot_break_the_format() -> void:
	var r := LanRules.parse_reply(LanRules.reply(7777, 1, "1.0.0", "a|b|c"), "10.0.0.5")
	assert_eq(r.name, "a b c")


func test_other_version_is_flagged() -> void:
	var r := LanRules.parse_reply("TNLAN1|7777|3|0.9.0|Bal".to_utf8_buffer(), "192.168.0.7")
	assert_eq(r.version, "0.9.0")
	assert_eq(r.same_version, LanRules.version() == "0.9.0")


func test_parse_rejects_bad_packets() -> void:
	var ip := "192.168.1.9"
	assert_eq(LanRules.parse_reply(PackedByteArray(), ip), {})
	assert_eq(LanRules.parse_reply("hello".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN2|7777|1|1.0.0|x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|port|1|1.0.0|x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|0|1|1.0.0|x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|70000|1|1.0.0|x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|7777|-1|1.0.0|x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|7777|1||x".to_utf8_buffer(), ip), {})
	assert_eq(LanRules.parse_reply("TNLAN1|7777|1|1.0.0|x|y".to_utf8_buffer(), ip), {})
	var big := ("TNLAN1|7777|1|1.0.0|" + "x".repeat(LanRules.MAX_REPLY)).to_utf8_buffer()
	assert_eq(LanRules.parse_reply(big, ip), {})


func test_parse_rejects_outside_addresses() -> void:
	var ok := LanRules.reply(7777, 1, "1.0.0", "x")
	assert_eq(LanRules.parse_reply(ok, "8.8.8.8"), {})
	assert_eq(LanRules.parse_reply(ok, "100.101.1.1"), {})   # Tailscale: version 1 is one network only
	assert_eq(LanRules.parse_reply(ok, "fe80::1"), {})
	assert_eq(LanRules.parse_reply(ok, "::ffff:192.168.1.4").ip, "192.168.1.4")


func test_broadcast_targets() -> void:
	var t := LanRules.broadcast_targets(PackedStringArray(["192.168.1.20", "100.64.0.3", "10.0.0.8", "192.168.1.30"]))
	assert_eq(t, PackedStringArray(["255.255.255.255", "192.168.1.255", "10.0.0.255"]))


func test_sweep_targets() -> void:
	var t := LanRules.sweep_targets("192.168.43.5")
	assert_eq(t.size(), 253)
	assert_true(not t.has("192.168.43.5"))
	assert_true(t.has("192.168.43.1"))
	assert_true(t.has("192.168.43.254"))
	assert_eq(LanRules.sweep_targets("8.8.8.8").size(), 0)
	assert_eq(LanRules.sweep_targets("nope").size(), 0)


func test_address_for() -> void:
	assert_eq(LanRules.address_for({"ip": "192.168.1.2", "port": 7777}, 7777), "192.168.1.2")
	assert_eq(LanRules.address_for({"ip": "192.168.1.2", "port": 9000}, 7777), "192.168.1.2:9000")


func test_is_lan() -> void:
	assert_true(NetLanKind.is_lan("192.168.0.1"))
	assert_true(NetLanKind.is_lan("172.20.1.1"))
	assert_true(not NetLanKind.is_lan("172.32.1.1"))
	assert_true(not NetLanKind.is_lan("100.64.0.1"))
	assert_true(not NetLanKind.is_lan("192.168.1.300"))
