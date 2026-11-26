extends TestCase
## PortOpener's pure parts: what the router's answer means for the Host screen, and which addresses are public.
## The router itself is never asked in tests (a test launch must not open a port on the user's router).


func test_classify_covers_every_router_answer() -> void:
	assert_eq(PortOpener.classify(false, "", 0).state, "no_router")
	assert_eq(PortOpener.classify(true, "100.72.1.9", UPNP.UPNP_RESULT_SUCCESS).state, "cgnat")
	assert_eq(PortOpener.classify(true, "192.168.0.2", UPNP.UPNP_RESULT_SUCCESS).state, "cgnat", "double router")
	assert_eq(PortOpener.classify(true, "", UPNP.UPNP_RESULT_SUCCESS).state, "cgnat", "no address read")
	var refused := PortOpener.classify(true, "203.0.113.7", UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING)
	assert_eq(refused.state, "refused")
	assert_eq(refused.external_ip, "203.0.113.7")
	var open := PortOpener.classify(true, "203.0.113.7", UPNP.UPNP_RESULT_SUCCESS)
	assert_eq(open.state, "open")
	assert_eq(open.external_ip, "203.0.113.7")


func test_is_public() -> void:
	for ip in ["203.0.113.7", "8.8.8.8", "100.63.255.255", "100.128.0.1", "172.15.0.1", "172.32.0.1", "223.255.255.255"]:
		assert_true(PortOpener.is_public(ip), ip)
	for ip in ["10.1.2.3", "192.168.1.1", "172.16.0.1", "172.31.255.255", "100.64.0.1", "100.127.255.255",
			"127.0.0.1", "169.254.1.1", "0.0.0.0", "224.0.0.1", "255.255.255.255", "", "1.2.3", "a.b.c.d",
			"1.2.3.256", "2001:db8::1"]:
		assert_eq(PortOpener.is_public(ip), false, ip)


func test_every_fake_state_is_a_real_verdict() -> void:
	for k in PortOpener.FAKES:
		assert_eq(PortOpener.FAKES[k].state, k)
	assert_eq(PortOpener.is_public(PortOpener.FAKES.open.external_ip), true)


func test_a_fresh_opener_holds_nothing() -> void:
	var o := PortOpener.new()
	assert_eq(o.mapped, false)
	assert_eq(o.busy(), false)
	o.close()   # closing what never opened is a no-op, not a crash
	o.shutdown()
	assert_eq(o.mapped, false)
