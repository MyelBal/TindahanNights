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
