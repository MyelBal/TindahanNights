extends TestCase
## PeerList.of: the host first, connected peers in id order, then the pretend test peers.


func test_host_first_then_sorted_peers_then_test_peers() -> void:
	assert_eq(PeerList.of([], []), [1])
	assert_eq(PeerList.of([9, 3], []), [1, 3, 9])
	assert_eq(PeerList.of([7], [2, 3]), [1, 7, 2, 3])


func test_the_inputs_are_not_changed() -> void:
	var real := [9, 3]
	PeerList.of(real, [])
	assert_eq(real, [9, 3], "sorting works on a copy")
