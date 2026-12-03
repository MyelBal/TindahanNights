extends TestCase
## The Join screen (JoinSetup) in version 1: the games LanBeacon found, one button each.


func _screen() -> JoinSetup:
	var j := JoinSetup.new()
	j.lan_only = true
	j.player_name = "Myel"
	j._ready()   # the test tree is not running, so build it by hand
	j._beacon.stop()   # no real search in the suite
	return j


func _found_buttons(j: JoinSetup) -> Array:
	return j._found.get_children().filter(func(n: Node) -> bool: return n is Button and not n.is_queued_for_deletion())


func test_each_found_game_is_a_button_and_a_tap_joins_it() -> void:
	var j := _screen()
	j._beacon.hosts = {
		"192.168.1.20:7777": {"ip": "192.168.1.20", "port": 7777, "day": 5, "version": LanRules.version(),
			"name": "Bal", "same_version": true, "seen": 0.0},
	}
	j._list_found()
	var bs := _found_buttons(j)
	assert_eq(bs.size(), 1)
	assert_true((bs[0] as Button).text.contains("Bal"))
	assert_true((bs[0] as Button).text.contains("Day 5"))
	var got := []
	j.join.connect(func(a: String, n: String) -> void: got.append([a, n]))
	(bs[0] as Button).pressed.emit()
	(bs[0] as Button).pressed.emit()   # a second tap while joining does nothing
	assert_eq(got, [["192.168.1.20", "Myel"]])
	j.free()


func test_another_version_cannot_be_joined() -> void:
	var j := _screen()
	j._beacon.hosts = {
		"192.168.1.20:9000": {"ip": "192.168.1.20", "port": 9000, "day": 0, "version": "0.0.1",
			"name": "Bal", "same_version": false, "seen": 0.0},
	}
	j._list_found()
	var b: Button = _found_buttons(j)[0]
	assert_true(b.disabled)
	assert_true(b.text.contains("0.0.1"))
	j.free()


func test_no_name_yet_fills_the_address_and_waits() -> void:
	var j := _screen()
	j._name_edit.text = ""
	var got := []
	j.join.connect(func(a: String, _n: String) -> void: got.append(a))
	j._join_found("192.168.1.20:9000")
	assert_eq(got, [])
	assert_eq(j._addr_edit.text, "192.168.1.20:9000")
	j.free()


func test_last_address_from_another_network_starts_empty() -> void:
	for pair in [["100.80.1.2", ""], ["K7QM-2D9X-4HRT-0BCA", ""], ["192.168.1.20:9000", "192.168.1.20:9000"]]:
		var j := JoinSetup.new()
		j.lan_only = true
		j.address = pair[0]
		j._ready()
		j._beacon.stop()
		assert_eq(j._addr_edit.text, pair[1], pair[0])
		j.free()
