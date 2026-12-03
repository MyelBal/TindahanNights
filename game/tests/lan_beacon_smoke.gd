extends SceneTree
## Real-socket check of the Join screen's search (not in the headless suite: it needs a network adapter):
##   godot --headless --path game -s res://tests/lan_beacon_smoke.gd
## One LanBeacon serves, another finds, in this process; passes when the finder lists the server within 3 s.
## With "-- --serve=SEC" it only answers, as a host named "Smoke" on day 4, for SEC seconds (to look at a Join
## screen with a game in its list without hosting a real one).


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--serve="):
			_serve_only(float(a.trim_prefix("--serve=")))
			return
	var server := LanBeacon.new()
	var finder := LanBeacon.new()
	root.add_child(server)
	root.add_child(finder)
	if not server.serve(func() -> Dictionary: return {"port": 7777, "day": 4, "name": "Smoke"}):
		print("LAN SMOKE FAIL: UDP %d busy" % LanRules.LAN_PORT)
		quit(1)
		return
	finder.find()
	var t := 0.0
	while t < 3.0:
		server._process(0.05)
		finder._process(0.05)
		if not finder.hosts.is_empty():
			var h: Dictionary = finder.hosts.values()[0]
			var ok: bool = h.name == "Smoke" and h.day == 4 and h.port == 7777 and h.same_version
			print("LAN SMOKE %s: found %s day %d port %d" % ["PASS" if ok else "FAIL", h.name, h.day, h.port])
			quit(0 if ok else 1)
			return
		OS.delay_msec(50)
		t += 0.05
	print("LAN SMOKE FAIL: nothing found in 3 s")
	quit(1)


func _serve_only(sec: float) -> void:
	var server := LanBeacon.new()
	root.add_child(server)
	if not server.serve(func() -> Dictionary: return {"port": 7777, "day": 4, "name": "Smoke"}):
		quit(1)
		return
	var t := 0.0
	while t < sec:
		server._process(0.05)
		OS.delay_msec(50)
		t += 0.05
	quit(0)
