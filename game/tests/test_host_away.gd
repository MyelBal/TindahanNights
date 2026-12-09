extends TestCase
## The hosting phone leaves the screen (HostAway). The two-machine proof is a pair.sh run with --fake-away.


func test_only_a_host_with_a_partner_tells_anyone() -> void:
	assert_true(HostAway.should_tell(true, 1))
	assert_true(not HostAway.should_tell(true, 0), "solo or alone in the lobby")
	assert_true(not HostAway.should_tell(false, 1), "a guest phone that leaves stops nobody")


func test_the_guest_waits_a_minute_and_no_longer() -> void:
	assert_true(not HostAway.waited_out(-1, 999999), "nobody stepped away")
	assert_true(not HostAway.waited_out(1000, 1000 + HostAway.WAIT_MS - 1))
	assert_true(HostAway.waited_out(1000, 1000 + HostAway.WAIT_MS))


func test_the_link_outlasts_the_wait() -> void:
	assert_true(HostAway.PATIENT_MIN_MS > HostAway.WAIT_MS)
	assert_true(HostAway.PATIENT_MAX_MS >= HostAway.PATIENT_MIN_MS)


func test_the_engine_refuses_these_calls_from_a_guest() -> void:
	var config: Dictionary = (load("res://scripts/net/host_away.gd") as Script).get_rpc_config()
	for m in ["_stepped_away", "_came_back"]:
		assert_eq(config[StringName(m)].rpc_mode, MultiplayerAPI.RPC_MODE_AUTHORITY, m)
