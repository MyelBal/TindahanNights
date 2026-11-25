class_name PeerList
extends RefCounted
## The players in a game, as GameState keeps them in s.peers: the host first (id 1), then the connected peers in
## id order, then the pretend test peers (--test-peers). Each player gets a window of their own (WindowLines.plan).
## Kept apart from the GameState autoload so tests can load it without the other autoloads.


static func of(real: Array, test_peers: Array) -> Array:
	var others := real.duplicate()
	others.sort()
	var ps: Array = [1]
	ps.append_array(others)
	ps.append_array(test_peers)
	return ps
