extends SceneTree
## Join handshake smoke test, in ONE headless process (the project allows one game launch at a time, so a host
## window plus a join window is not an option):
##   godot --headless --path game -s res://tests/net_auth_smoke.gd
## Two Net instances, each under its own SceneMultiplayer, talk over loopback ENet. Checks that the right
## secret and a plain home-network join get in and that a wrong secret is dropped. Not named test_*: the unit
## runner cannot wait for frames. Exit code 1 on failure.

const NetScript := preload("res://autoload/net.gd")
const PORT := 17777   # not the game's 7777, so a running copy of the game is never in the way

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case("right secret", func(host: Node) -> PackedByteArray: return host.secret, true)
	await _case("plain address from loopback (home network)", func(_h: Node) -> PackedByteArray: return PackedByteArray(), true)
	var wrong := func(host: Node) -> PackedByteArray:
		var bad: PackedByteArray = host.secret.duplicate()
		bad[0] = bad[0] ^ 0xFF
		return bad
	await _case("wrong secret", wrong, false)
	print("net auth smoke: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(1 if _failures > 0 else 0)


## One host and one joiner; `secret_for` picks what the joiner sends; `expect_in` whether it may join.
func _case(label: String, secret_for: Callable, expect_in: bool) -> void:
	var host := _net("Host")
	var guest := _net("Guest")
	await process_frame
	host.prepare_online("open")   # fake router: only the room secret is made, no port is opened
	await process_frame
	var err: Error = host.host(PORT)
	if err != OK:
		_fail(label, "host() returned %d" % err)
		return
	var result := {"joined": false, "failed": "", "host_saw": 0}
	guest.connected.connect(func() -> void: result.joined = true)
	guest.connection_failed.connect(func(why: String) -> void: result.failed = why)
	host.peer_joined.connect(func(_id: int) -> void: result.host_saw += 1)
	guest.join("127.0.0.1", PORT, secret_for.call(host))
	var t := 0.0
	while t < 6.0 and not result.joined and result.failed == "":
		await process_frame
		t += 1.0 / 60.0
		OS.delay_msec(16)
	var settle := 0
	while settle < 60 and result.joined and result.host_saw == 0:   # the host hears of it a frame or two later
		await process_frame
		settle += 1
		OS.delay_msec(16)
	if expect_in and not (result.joined and result.host_saw == 1):
		_fail(label, "expected to join; joined=%s host_saw=%d failed=%s" % [result.joined, result.host_saw, result.failed])
	elif not expect_in and (result.joined or result.host_saw > 0):
		_fail(label, "expected to be refused but got in")
	else:
		print("ok   ", label, "" if expect_in else "  (refused: %s)" % result.failed.left(40))
	guest.leave()
	host.leave()
	await process_frame
	host.queue_free()
	guest.queue_free()
	await process_frame


func _net(n: String) -> Node:
	var holder := Node.new()
	holder.name = n
	root.add_child(holder)
	set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var net: Node = NetScript.new()
	holder.add_child(net)
	return net


func _fail(label: String, why: String) -> void:
	_failures += 1
	print("FAIL ", label, ": ", why)
