extends TestCase

const Zombie := preload("res://scripts/zombie.gd")
const STORE := Vector3(0, 0, 0)


func test_stats_values() -> void:
	assert_eq(Zombie.stats("walker")["hp"], 52)
	assert_almost(Zombie.stats("walker")["speed"], 2.3)
	assert_eq(Zombie.stats("walker")["dmg"], 8)
	assert_eq(Zombie.stats("runner")["hp"], 32)
	assert_almost(Zombie.stats("runner")["speed"], 4.4)
	assert_eq(Zombie.stats("runner")["dmg"], 6)
	assert_eq(Zombie.stats("brute")["hp"], 200)
	assert_almost(Zombie.stats("brute")["speed"], 1.45)
	assert_eq(Zombie.stats("brute")["dmg"], 20)
	assert_eq(Zombie.stats("boss")["hp"], 1200)
	assert_almost(Zombie.stats("boss")["speed"], 1.8)
	assert_eq(Zombie.stats("boss")["dmg"], 30)


func test_stats_sizes() -> void:
	assert_true(Zombie.stats("brute")["scale"] > Zombie.stats("walker")["scale"])
	assert_true(Zombie.stats("boss")["scale"] > Zombie.stats("brute")["scale"])


func test_stats_unknown_falls_back_to_walker() -> void:
	assert_eq(Zombie.stats("ghost"), Zombie.stats("walker"))


func test_pick_target_no_players_goes_to_store() -> void:
	var players: Array[Vector3] = []
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE), STORE)


func test_pick_target_out_of_range_goes_to_store() -> void:
	var players: Array[Vector3] = [Vector3(30, 0, 0)]
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE), STORE)


func test_pick_target_nearest_in_range() -> void:
	var players: Array[Vector3] = [Vector3(16, 0, 0), Vector3(12, 0, 1)]
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE), Vector3(12, 0, 1))


func test_pick_target_custom_range() -> void:
	var players: Array[Vector3] = [Vector3(13, 0, 0)]
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE, 2.0), STORE)
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE, 3.5), Vector3(13, 0, 0))


func test_pick_target_ignores_height() -> void:
	var players: Array[Vector3] = [Vector3(12, 1.0, 0)]
	assert_vec_almost(Zombie.pick_target(Vector3(10, 0, 0), players, STORE, 2.5), Vector3(12, 1.0, 0))


func test_zombie_scene_loads() -> void:
	var z: Node = load("res://scenes/zombie.tscn").instantiate()
	assert_true(z is CharacterBody3D)
	assert_eq((z as CharacterBody3D).collision_layer, 4)
	assert_true(z.get_node_or_null("Sync") is MultiplayerSynchronizer)
	z.free()


## The runner has no live SceneTree yet (it runs in SceneTree._init), so _ready is called by hand.
func test_zombie_builds_typed_model() -> void:
	var z: Node = load("res://scenes/zombie.tscn").instantiate()
	z.type = "brute"
	z._ready()
	assert_eq(z.health.max_hp, 200)
	assert_eq(z.health.hp, 200)
	assert_eq(z.collision_layer, 4)
	assert_eq(z.collision_mask, 1)
	assert_true(z.get_node_or_null("Model") != null, "model built")
	var cap := (z.get_node("Collision") as CollisionShape3D).shape as CapsuleShape3D
	assert_almost(cap.radius, 0.35 * Zombie.stats("brute")["scale"])
	z.type = "nonsense"
	assert_eq(z.type, "walker", "unknown type falls back")
	assert_eq(z.health.max_hp, 52)
	z.free()


func test_outside_pushes_to_nearest_edge() -> void:
	var r := Rect2(-5.0, -12.0, 10.0, 8.0)   # store footprint, front edge at z -4
	assert_eq(Zombie.outside(Vector2(0, 2), r), Vector2(0, 2))          # outside: unchanged
	var front := Zombie.outside(Vector2(0.3, -4.3), r)                 # just inside the front wall
	assert_true(front.y > -4.0 and absf(front.x - 0.3) < 0.001)
	var west := Zombie.outside(Vector2(-4.8, -8.0), r)                 # just inside the west wall
	assert_true(west.x < -5.0)
	assert_eq(Zombie.outside(Vector2(1, 1), Rect2()), Vector2(1, 1))     # no limit


func test_lane_end_is_outside_the_store() -> void:
	var fp := StoreLayout.footprint(1).grow(0.45)
	for lane in LaneMap.ORDER:
		var p := LaneMap.path(lane)
		var end := p[p.size() - 1]
		assert_true(not fp.has_point(Vector2(end.x, end.z)), lane)
	var big := StoreLayout.footprint(4).grow(0.45)
	var e := LaneMap.TRUNK[2] as Vector3
	assert_true(not big.has_point(Vector2(e.x, e.z)))


func test_repath_waits_at_least_the_minimum_even_when_the_goal_moves() -> void:
	var z = load("res://scripts/zombie.gd")
	assert_true(z.should_repath(0.0, 5.0, false), "the timer ran out")
	assert_true(z.should_repath(0.3, 0.5, true), "goal moved and the plan is old enough")
	assert_true(not z.should_repath(0.3, 0.2, true), "goal moved but the last plan is too fresh")
	assert_true(not z.should_repath(0.3, 5.0, false), "nothing changed")
