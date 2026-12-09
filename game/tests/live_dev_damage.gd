extends LiveCase
## The command center's damage switch on a real creature in the real world: a player's hit does at least
## DevRules.CHEAT_DAMAGE, a tower's keeps its own, and the switch off changes nothing.


func _foe(hp: float) -> Node:
	var z: Node = (load("res://scenes/zombie.tscn") as PackedScene).instantiate()
	z.type = "walker"
	z.hold = true
	z.hp_mult = hp / 52.0
	z.position = Vector3(0.0, 0.0, 9.0)
	world.get_node("Enemies").add_child(z, true)
	return z


func test_the_switch_makes_a_players_hit_9999_and_leaves_towers_alone() -> void:
	await open_world(false)
	var z := _foe(5000.0)
	var full: int = z.health.hp
	z.apply_hit(1, 1, z.global_position)
	assert_eq(int(z.health.hp), full - 1, "switch off: a hit of 1 takes 1")
	gs.dev_damage = true
	z.apply_hit(1, TowerRules.shooter_id(0), z.global_position)
	assert_eq(int(z.health.hp), full - 2, "a tower's hit keeps its own damage")
	z.apply_hit(1, 1, z.global_position)
	assert_true(z.health.is_dead(), "a player's hit of 1 does %d: dead" % DevRules.CHEAT_DAMAGE)
	gs.dev_damage = false
	await close_world()
