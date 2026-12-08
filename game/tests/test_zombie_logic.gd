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


func test_slide_out_keeps_creatures_on_their_side_of_the_wall() -> void:
	var r := Rect2(-5.0, -12.0, 10.0, 8.0)   # the store, front wall at z -4, back wall at z -12
	assert_eq(Zombie.slide_out(Vector2(0, -14), Vector2(0, -13), r), Vector2(0, -13), "outside: unchanged")
	var back := Zombie.slide_out(Vector2(0.5, -12.1), Vector2(0.3, -11.8), r)
	assert_almost(back.y, -12.1, 0.001, "into the back wall: stays behind it")
	assert_almost(back.x, 0.3, 0.001, "slides along it")
	var corner := Zombie.slide_out(Vector2(-5.1, -12.1), Vector2(-4.9, -11.9), r)
	assert_true(not r.has_point(corner), "into a corner: held outside")
	# A long step that would jump across the store never lands on the far side.
	var jump := Zombie.slide_out(Vector2(0, -12.5), Vector2(0, -3.5), r)
	assert_true(jump.y < -11.9, "no tunnelling to the front: %s" % jump)
	assert_eq(Zombie.slide_out(Vector2(1, 1), Vector2(2, 2), Rect2()), Vector2(2, 2), "no store: no limit")


func test_after_a_chase_creatures_rejoin_their_lane_ahead_never_behind() -> void:
	var lane := LaneMap.path("north_w")
	var cur := 3   # walking the west side, toward (-11.8, 0.5)
	assert_eq(Zombie.rejoin_index(lane, Vector3(-12.0, 0, -6.0), cur), 3, "still by its leg: same waypoint")
	var far := Zombie.rejoin_index(lane, Vector3(-8.0, 0, 8.0), cur)
	assert_true(far > cur, "dragged down the lane: the leg there, not back up")
	assert_true(Zombie.rejoin_index(lane, Vector3(-12.3, 0, -20.0), cur) >= cur, "never a leg behind")
	assert_eq(Zombie.rejoin_index(lane, Vector3(5, 0, 5), 0), 0, "before the lane starts: unchanged")


## Every creature's hitbox reaches the top of its head: a shot at a Kapre's head used to pass over the old fixed
## 1.7 m x scale capsule (its model, scaled, stands about 3 m). Checked against the model built on its own.
func test_every_hitbox_covers_the_whole_model_head_included() -> void:
	for kind in Zombie.STATS:
		var z: Node = load("res://scenes/zombie.tscn").instantiate()
		z.type = kind
		z._ready()
		var col := z.get_node("Collision") as CollisionShape3D
		var cap := col.shape as CapsuleShape3D
		var model := z.get_node("Model") as Node3D
		var bare: Node3D = FolkloreModels.build(kind).model
		var head_top := model.position.y + FolkloreModels.mesh_box(bare).end.y * float(Zombie.stats(kind)["scale"])
		var top := col.position.y + cap.height * 0.5
		assert_true(top >= head_top - 0.02, "%s: hitbox top %.2f, head top %.2f" % [kind, top, head_top])
		assert_true(top <= head_top + 0.3, "%s: hitbox not far above the head" % kind)
		assert_true(col.position.y - cap.height * 0.5 <= model.position.y + 0.1, "%s: hitbox reaches its feet" % kind)
		bare.free()
		z.free()


func test_a_death_bursts_releases_its_wisp_and_drops_coins() -> void:
	# The armory's creatures die with the same DeathFx as the night's (user: "they dont show kill animation
	# their ghost and such").
	var host := Node3D.new()
	tree.root.add_child(host)   # effects are placed in world space
	DeathFx.poof(host, Vector3(1, 0, 2), 0.0, 1.0, [Color.RED, Color.BLUE], false)
	var n := host.get_child_count()
	assert_true(n >= 3 and n <= 5, "two bursts, a flash and a wisp, cheap enough for a whole wave: %d" % n)
	assert_eq(host.find_children("*", "OmniLight3D", false, false).size(), 0, "no light for an ordinary creature")
	DeathFx.poof(host, Vector3(1, 0, 2), 0.0, 2.0, DeathFx.palette("boss"), true)
	assert_eq(host.find_children("*", "OmniLight3D", false, false).size(), 1, "a boss lights the ground")
	var after := host.get_child_count()
	DeathFx.coin_pop(host, Vector3(1, 0, 2), 0.0, true)   # not the game's world: no purse, nothing happens
	assert_eq(host.get_child_count(), after, "coins fly on the HUD, never as nodes here")
	host.free()
