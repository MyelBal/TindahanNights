extends LiveCase
## A barracks' tanods get their bodies from ModelTemplates' worker: each stays hidden until its body is on, then
## stands with the kali stick in its right fist. A tanod that leaves before its body is done leaves nothing behind.


func _tanod_keys() -> int:
	var n := 0
	for k in ModelTemplates._store:
		if str(k).begins_with("tanod:"):
			n += 1
	for q in ModelTemplates._queue:
		if str(q[0]).begins_with("tanod:"):
			n += 1
	return n


func test_tanods_muster_with_bodies_built_off_the_main_thread() -> void:
	await open_night(1, 0, false, false)
	gs.s.towers["0"] = {"type": "barracks", "level": 3, "spent": 0}
	gs.touch()
	var tower: Tower = null
	for i in 30:
		await frames(1)
		tower = world._towers._towers.get(0)
		if tower != null and not tower._troops.is_empty():
			break
	assert_true(tower != null, "the barracks stands")
	assert_eq(tower._troops.size(), 3, "three tanods at level 3")
	var all_on := false
	for i in 90:
		all_on = true
		for tr in tower._troops:
			if tr.model == null:
				all_on = false
				assert_true(not (tr.node as Node3D).visible, "unseen until the body is on")
		if all_on:
			break
		await frames(1)
	assert_true(all_on, "every body arrives within a second and a half")
	for tr in tower._troops:
		var model: Node3D = tr.model
		assert_true((tr.node as Node3D).visible, "then the tanod is seen")
		assert_true(model.get_parent() == tr.node, "its body on its node")
		assert_true(model.has_node("Torso/ArmR") and model.has_node("LegL"), "with the joints the swing uses")
		var gun := model.get_node("Torso/ArmR/Gun")
		assert_true(gun.get_child_count() > 0 and (gun.get_child(gun.get_child_count() - 1) as MeshInstance3D).mesh == Tower._kali_mesh(), "the kali stick in the right fist")
	assert_eq(_tanod_keys(), 0, "every body was handed over")
	# Down to one: the two that leave go, bodies and all.
	gs.s.towers["0"].level = 1
	gs.touch()
	await frames(3)
	assert_eq(tower._troops.size(), 1, "one tanod at level 1")
	# One that leaves while its body is still being built: it is never handed over, nor kept.
	tower._troops_show(0.0)   # musters nothing new (one slot, one tanod)
	tower._tanod_seq += 1
	var key := "tanod:%d" % tower._tanod_seq
	ModelTemplates.order(key, CharacterBuilder.build_look.bind(CharacterBuilder.random_look(5)))
	tower._drop_troop({"node": Node3D.new(), "body": key, "model": null})
	for i in 10:
		ModelTemplates.tick()
		ModelTemplates.drain()
	assert_true(not ModelTemplates.has(key) and _tanod_keys() == 0, "a dropped tanod's body is freed, not kept")
	await close_world()
