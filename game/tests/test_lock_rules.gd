extends TestCase
## The chained lock-on (LockRules.next_target): same lane first, nearest the view's centre, never a creature
## behind the camera or out of reach.

const C := Vector2(800, 450)


func test_the_next_on_the_same_lane_beats_a_nearer_one_elsewhere() -> void:
	var cands := [
		{"screen": Vector2(810, 450), "lane": "east", "ok": true},
		{"screen": Vector2(1300, 300), "lane": "north", "ok": true},
		{"screen": Vector2(1000, 450), "lane": "north", "ok": true},
	]
	assert_eq(LockRules.next_target(cands, "north", C), 2, "nearest the centre on the dead one's lane")


func test_with_the_lane_empty_the_nearest_to_the_centre() -> void:
	var cands := [
		{"screen": Vector2(300, 450), "lane": "east", "ok": true},
		{"screen": Vector2(760, 470), "lane": "west", "ok": true},
	]
	assert_eq(LockRules.next_target(cands, "north", C), 1)
	assert_eq(LockRules.next_target(cands, "", C), 1, "a client (no lanes): nearest the centre")


func test_out_of_reach_or_behind_is_never_picked() -> void:
	var cands := [
		{"screen": Vector2(800, 450), "lane": "north", "ok": false},
		{"screen": Vector2(1500, 800), "lane": "east", "ok": true},
	]
	assert_eq(LockRules.next_target(cands, "north", C), 1)
	assert_eq(LockRules.next_target([{"screen": C, "lane": "north", "ok": false}], "north", C), -1)
	assert_eq(LockRules.next_target([], "north", C), -1)


func test_the_first_on_the_lane_wins_even_when_found_late() -> void:
	var cands := [
		{"screen": Vector2(800, 451), "lane": "east", "ok": true},
		{"screen": Vector2(805, 450), "lane": "east", "ok": true},
		{"screen": Vector2(1590, 890), "lane": "south", "ok": true},
	]
	assert_eq(LockRules.next_target(cands, "south", C), 2)
