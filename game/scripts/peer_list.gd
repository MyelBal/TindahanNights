class_name PeerList
extends RefCounted
## The players in a game, as GameState keeps them in s.peers: the host first (id 1), then the connected peers in
## id order, then the pretend test peers (--test-peers). Each player gets a window of their own (WindowLines.plan).
## Kept apart from the GameState autoload so tests can load it without the other autoloads.


## `away`: players whose link dropped, kept in their place (their window) for a while (GameState).
static func of(real: Array, test_peers: Array, away: Array = []) -> Array:
	var others := real.duplicate()
	others.sort()
	var ps: Array = [1]
	ps.append_array(others)
	ps.append_array(away.filter(func(id): return not others.has(id)))
	ps.append_array(test_peers)
	return ps


## A dropped player came back under a new peer id (round 6: reconnecting after a relay stall): everything the
## game keeps by peer id moves to the new one, so they get their window, their line, the crate, treat or pet
## they held and their ride back.
static func remap(s: Dictionary, old: int, new: int) -> void:
	var o := str(old)
	var n := str(new)
	var ps: Array = s.get("peers", [])
	var i := ps.find(old)
	if i >= 0:
		ps[i] = new
	for key in ["carrying", "treat_hold", "riding", "angkas"]:
		var d: Dictionary = s.get(key, {})
		if d.has(o):
			d[n] = d[o]
			d.erase(o)
		for k in d:
			if str(d[k]) == o and key == "angkas":
				d[k] = n
	var carry: Dictionary = s.get("pet_carry", {})
	for pid in carry:
		if carry[pid] != null and int(carry[pid]) == old:
			carry[pid] = new
	if int(s.get("cashier", 0)) == old:
		s.cashier = new
	var cs: Dictionary = s.get("cashiers", {})
	for k in cs:
		if int(cs[k]) == old:
			cs[k] = new
