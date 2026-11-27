extends TestCase
## PeerList.of: the host first, connected peers in id order, then away partners, then the pretend test peers;
## PeerList.remap: a partner back under a new id.


func test_host_first_then_sorted_peers_then_test_peers() -> void:
	assert_eq(PeerList.of([], []), [1])
	assert_eq(PeerList.of([9, 3], []), [1, 3, 9])
	assert_eq(PeerList.of([7], [2, 3]), [1, 7, 2, 3])


func test_the_inputs_are_not_changed() -> void:
	var real := [9, 3]
	PeerList.of(real, [])
	assert_eq(real, [9, 3], "sorting works on a copy")


# Round 6: a partner whose link dropped keeps her place (her window is her index in s.peers) while away.
func test_an_away_partner_keeps_her_place() -> void:
	assert_eq(PeerList.of([], [], [5]), [1, 5])
	assert_eq(PeerList.of([5], [], [5]), [1, 5], "back already: listed once")
	assert_eq(PeerList.of([], [2], [5]), [1, 5, 2], "before the pretend test peers")


func test_a_partner_back_under_a_new_id_gets_everything_back() -> void:
	var s := {
		"peers": [1, 5],
		"carrying": {"5": "crate"},
		"treat_hold": {"5": "biscuit", "1": "bone"},
		"riding": {"5": "trike"},
		"angkas": {"1": "5"},
		"pet_carry": {"queenchie": 5, "cat": 1, "chick": null},
		"cashier": 5,
		"cashiers": {"1": 5, "2": 1},
	}
	PeerList.remap(s, 5, 9)
	assert_eq(s.peers, [1, 9])
	assert_eq(s.carrying, {"9": "crate"})
	assert_eq(s.treat_hold, {"9": "biscuit", "1": "bone"})
	assert_eq(s.riding, {"9": "trike"})
	assert_eq(s.angkas, {"1": "9"}, "the host's passenger is her again")
	assert_eq(s.pet_carry, {"queenchie": 9, "cat": 1, "chick": null})
	assert_eq(s.cashier, 9)
	assert_eq(s.cashiers, {"1": 9, "2": 1})


func test_remap_on_a_fresh_state_does_nothing() -> void:
	var s := {"peers": [1]}
	PeerList.remap(s, 5, 9)
	assert_eq(s, {"peers": [1]})
