extends TestCase


func _make(max_hp := 100) -> Health:
	var h := Health.new()
	h.max_hp = max_hp
	h.reset()
	return h


func test_health_damage_and_death() -> void:
	var h := _make()
	assert_eq(h.take_damage(60), false)
	assert_eq(h.take_damage(60), true)
	assert_eq(h.hp, 0)
	assert_true(h.is_dead())
	h.free()


func test_health_heal_clamps() -> void:
	var h := _make()
	h.take_damage(30)
	h.heal(500)
	assert_eq(h.hp, 100)
	h.free()


func test_health_dead_ignores_damage() -> void:
	var h := _make()
	h.take_damage(100)
	assert_eq(h.take_damage(10), false)
	assert_eq(h.hp, 0)
	h.free()


func test_health_dead_ignores_heal() -> void:
	var h := _make()
	h.take_damage(100)
	h.heal(50)
	assert_eq(h.hp, 0)
	h.free()
