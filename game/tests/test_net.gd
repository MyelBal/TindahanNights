extends TestCase

const NetScript := preload("res://autoload/net.gd")


func test_parse_address_ip() -> void:
	var r: Dictionary = NetScript.parse_address("100.64.1.2")
	assert_true(r.ok)
	assert_eq(r.host, "100.64.1.2")
	assert_eq(r.port, 7777)


func test_parse_address_ip_port() -> void:
	var r: Dictionary = NetScript.parse_address(" 192.168.1.5:9000 ")
	assert_true(r.ok)
	assert_eq(r.host, "192.168.1.5")
	assert_eq(r.port, 9000)


func test_parse_address_hostname() -> void:
	var r: Dictionary = NetScript.parse_address("her-laptop.tail1234.ts.net")
	assert_true(r.ok)
	assert_eq(r.host, "her-laptop.tail1234.ts.net")


func test_parse_address_empty() -> void:
	var r: Dictionary = NetScript.parse_address("   ")
	assert_eq(r.ok, false)
	assert_true(r.error != "")


func test_parse_address_bad_port() -> void:
	assert_eq(NetScript.parse_address("1.2.3.4:abc").ok, false)
	assert_eq(NetScript.parse_address("1.2.3.4:70000").ok, false)
	assert_eq(NetScript.parse_address("1.2.3.4:0").ok, false)


func test_parse_address_bad_chars() -> void:
	assert_eq(NetScript.parse_address("my laptop").ok, false)


func test_lan_addresses_come_first_and_are_labeled() -> void:
	var ips: PackedStringArray = NetScript.order_addresses(["100.80.1.2", "fe80::1", "127.0.0.1", "192.168.1.5", "169.254.3.3", "10.0.0.7", "172.20.1.1", "172.40.1.1"])
	assert_eq(Array(ips), ["192.168.1.5", "10.0.0.7", "172.20.1.1", "100.80.1.2", "172.40.1.1"])
	assert_eq(NetScript.address_kind("172.15.0.1"), "other")
	assert_eq(NetScript.address_kind("100.130.0.1"), "other")
	assert_eq(NetScript.describe_addresses(PackedStringArray(["192.168.1.5", "100.80.1.2"])), "Same Wi-Fi: 192.168.1.5   Tailscale: 100.80.1.2")
	assert_eq(NetScript.describe_addresses(PackedStringArray()), "no network")


func test_the_wifi_address_wins_over_virtual_adapters() -> void:
	var ifaces := [
		{"friendly": "vEthernet (WSL (Hyper-V firewall))", "addresses": ["192.168.80.1"]},
		{"friendly": "Ethernet", "addresses": ["169.254.9.9"]},
		{"friendly": "Bluetooth Network Connection", "addresses": ["192.168.44.1"]},
		{"friendly": "Wi-Fi", "addresses": ["fe80::1", "192.168.1.23"]},
		{"friendly": "vEthernet (Default Switch)", "addresses": ["192.168.112.1"]},
	]
	assert_eq(NetScript.pick_lan(ifaces), "192.168.1.23")
	assert_eq(NetScript.pick_lan([{"friendly": "Ethernet", "addresses": ["10.0.0.4"]}, {"friendly": "VirtualBox Host-Only", "addresses": ["192.168.56.1"]}]), "10.0.0.4")
	assert_eq(NetScript.pick_lan([{"friendly": "vEthernet (Default Switch)", "addresses": ["192.168.112.1"]}]), "", "only virtual adapters: none")
	assert_eq(NetScript.pick_lan([]), "")


func test_parse_join_takes_an_invite_code() -> void:
	var code := InviteCode.make("203.0.113.7", 7777, PackedByteArray([1, 2, 3, 4]))
	var r: Dictionary = NetScript.parse_join(code)
	assert_true(r.ok)
	assert_true(r.code)
	assert_eq(r.host, "203.0.113.7")
	assert_eq(r.port, 7777)
	assert_eq(r.secret, PackedByteArray([1, 2, 3, 4]))


func test_parse_join_takes_a_plain_address_without_a_secret() -> void:
	var r: Dictionary = NetScript.parse_join("192.168.1.20:9000")
	assert_true(r.ok)
	assert_eq(r.code, false)
	assert_eq(r.host, "192.168.1.20")
	assert_eq(r.port, 9000)
	assert_eq(r.secret, PackedByteArray())


func test_parse_join_rejects_a_broken_code() -> void:
	var r: Dictionary = NetScript.parse_join("K7QM-2D9X-4HRT-0BC#")
	assert_eq(r.ok, false)
	assert_true(str(r.error) != "")
