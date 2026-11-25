extends TestCase
## SnapshotPacer: urgent snapshots go out the same frame, soft ones at most every 0.1 s.


func test_urgent_goes_out_at_once_every_time() -> void:
	var p := SnapshotPacer.new()
	for i in 5:
		assert_eq(p.decide(true, false, 0.016), SnapshotPacer.URGENT)


func test_nothing_set_sends_nothing() -> void:
	var p := SnapshotPacer.new()
	assert_eq(p.decide(false, false, 1.0), SnapshotPacer.WAIT)


func test_soft_after_quiet_goes_out_then_waits_for_the_interval() -> void:
	var p := SnapshotPacer.new()
	assert_eq(p.decide(false, true, 0.5), SnapshotPacer.SOFT, "after a quiet spell: at once")
	var sent := 0
	for i in 60:   # one second of 60 fps with a soft change every frame
		if p.decide(false, true, 1.0 / 60.0) == SnapshotPacer.SOFT:
			sent += 1
	assert_true(sent >= 8 and sent <= 10, "about 10 a second, got %d" % sent)


func test_an_urgent_send_restarts_the_soft_wait() -> void:
	var p := SnapshotPacer.new()
	p.decide(false, true, 1.0)
	assert_eq(p.decide(true, true, 0.01), SnapshotPacer.URGENT, "urgent wins and covers the soft change")
	assert_eq(p.decide(false, true, 0.05), SnapshotPacer.WAIT, "soft waits after any send")
	assert_eq(p.decide(false, true, 0.06), SnapshotPacer.SOFT)
