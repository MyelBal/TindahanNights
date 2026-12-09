extends LiveCase
## A customer's body is built on ModelTemplates' worker: the customer stays hidden at the road's end until it is
## on, then walks in with every joint the walk drives (and the mouth that talks).


func test_a_customer_walks_in_with_a_body_built_off_the_main_thread() -> void:
	await open_world(false)
	var store: Node = world._store
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var c: Dictionary = StoreRules.make_customer(gs.s, rng)
	gs.s.queue.append(c)
	gs.touch()
	await frames(1)
	var node: Node3D = store._customers.get(c.id)
	assert_true(node != null, "the customer exists at once")
	var dressed := false
	for i in 60:
		if node.has_node("Model"):
			dressed = true
			break
		assert_true(not node.visible, "unseen until the body is on")
		await frames(1)
	assert_true(dressed, "the body arrives within a second")
	assert_true(node.visible, "and then they are seen")
	assert_true(node.has_node("Model/Torso/Head/Mouth") and node.has_node("Model/LegL") and node.has_node("Model/Torso/ArmR"), "with the joints the walk and the talk use")
	var x0 := node.position.x
	await seconds(0.5)
	assert_true(absf(node.position.x - x0) > 0.1, "and walks in")
	await close_world()
