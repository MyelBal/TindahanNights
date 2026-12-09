extends TestCase
## ModelTemplates: models are built once (in the background when lined up) and handed out as copies.
## Keys here start with "test:" so the game's own templates never collide with them.


func _tree() -> Dictionary:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var head := Node3D.new()
	body.add_child(head)
	var arm := Node3D.new()
	body.add_child(arm)
	return {"root": root, "head": head, "spin": [arm, head], "none": null, "size": 3}


## Child indexes from `root` down to `n` (copies get new generated names, so names cannot be compared).
func _place(root: Node, n: Node) -> Array:
	var out := []
	while n != root:
		out.push_front(n.get_index())
		n = n.get_parent()
	return out


func test_a_copy_points_at_its_own_nodes_in_the_same_places() -> void:
	var t := _tree()
	var c := ModelTemplates.copy(t, "root")
	assert_true(c.root != t.root, "a new root")
	assert_true((c.root as Node).is_ancestor_of(c.head), "the head is inside the copy")
	assert_eq(_place(c.root, c.head), _place(t.root, t.head), "in the same place")
	assert_true(c.spin[0] != t.spin[0] and (c.root as Node).is_ancestor_of(c.spin[0]), "arrays of nodes are remapped")
	assert_true(c.spin[1] == c.head, "a node listed twice stays one node")
	assert_eq(c.none, null)
	assert_eq(c.size, 3, "plain values are kept")
	(t.root as Node).free()
	(c.root as Node).free()


func test_a_template_is_built_once() -> void:
	var calls := [0]
	var maker := func() -> Dictionary:
		calls[0] += 1
		return _tree()
	var a := ModelTemplates.copy_of("test:once", maker, "root")
	var b := ModelTemplates.copy_of("test:once", maker, "root")
	assert_eq(calls[0], 1, "the second copy reuses the template")
	assert_true(a.root != b.root, "each caller gets its own model")
	(a.root as Node).free()
	(b.root as Node).free()


func test_a_queued_template_is_built_by_the_worker() -> void:
	var main_thread := OS.get_thread_caller_id()
	var built_on := [main_thread]
	ModelTemplates.drain()
	ModelTemplates.queue("test:worker", func() -> Dictionary:
		built_on[0] = OS.get_thread_caller_id()
		return _tree())
	assert_true(not ModelTemplates.has("test:worker"), "nothing is built by queue() itself")
	ModelTemplates.tick()
	ModelTemplates.drain()
	assert_true(ModelTemplates.has("test:worker"), "adopted once the worker is done")
	assert_true(built_on[0] != main_thread, "built off the main thread")
	var calls := [0]
	var c := ModelTemplates.copy_of("test:worker", func() -> Dictionary:
		calls[0] += 1
		return _tree(), "root")
	assert_eq(calls[0], 0, "the copy comes from the worker's template")
	(c.root as Node).free()


func test_a_copy_needed_while_the_worker_builds_it_waits_for_it() -> void:
	ModelTemplates.drain()
	var worker_calls := [0]
	ModelTemplates.queue("test:busy", func() -> Dictionary:
		OS.delay_msec(30)
		worker_calls[0] += 1
		return _tree())
	ModelTemplates.tick()   # the worker starts on it
	var main_calls := [0]
	var c := ModelTemplates.copy_of("test:busy", func() -> Dictionary:
		main_calls[0] += 1
		return _tree(), "root")
	assert_eq(worker_calls[0], 1, "the worker's build was waited for")
	assert_eq(main_calls[0], 0, "and not built a second time")
	(c.root as Node).free()


func test_a_copy_needed_while_still_in_line_is_built_now_and_not_again() -> void:
	ModelTemplates.drain()
	ModelTemplates.queue("test:blocker", func() -> Dictionary:
		OS.delay_msec(10)
		return _tree())
	var line_calls := [0]
	ModelTemplates.queue("test:line", func() -> Dictionary:
		line_calls[0] += 1
		return _tree())
	ModelTemplates.tick()   # the worker takes the blocker; "test:line" waits in line
	var c := ModelTemplates.copy_of("test:line", _tree, "root")
	assert_true(ModelTemplates.has("test:line"), "built on the spot")
	ModelTemplates.drain()
	ModelTemplates.tick()   # the line moves on: the built one is skipped
	ModelTemplates.drain()
	assert_eq(line_calls[0], 0, "the queued maker never runs for a template that exists")
	assert_eq(ModelTemplates.pending(), 0)
	(c.root as Node).free()


func test_a_real_creature_and_tower_mesh_on_the_worker() -> void:
	ModelTemplates.drain()
	ModelTemplates.queue("test:nuno", func() -> Dictionary: return FolkloreModels._make("nuno"))
	ModelTemplates.queue("test:bakod", func() -> Dictionary: return TowerModels._make("bakod", 3, "b"))
	for i in 2:
		ModelTemplates.tick()
		ModelTemplates.drain()
	assert_true(ModelTemplates.has("test:nuno") and ModelTemplates.has("test:bakod"), "both built off the main thread")
	var n := ModelTemplates.copy_of("test:nuno", func() -> Dictionary: return {}, "model")
	var meshes := (n.model as Node).find_children("*", "MeshInstance3D", true, false)
	assert_true(meshes.size() > 0, "the creature has its meshes")
	assert_true((meshes[0] as MeshInstance3D).mesh.get_surface_count() > 0, "and they hold geometry")
	assert_true((n.model as Node).is_ancestor_of(n.head), "its parts point into the copy")
	var t := ModelTemplates.copy_of("test:bakod", func() -> Dictionary: return {}, "root")
	assert_true((t.root as Node).find_children("*", "MeshInstance3D", true, false).size() > 0, "the tower has its meshes")
	(n.model as Node).free()
	(t.root as Node).free()


func test_tower_models_hand_out_copies_of_one_form() -> void:
	var a := TowerModels.build("salt", 2)
	var b := TowerModels.build("salt", 2)
	assert_true(a.root != b.root, "two towers, two models")
	var ma := (a.root as Node).find_children("*", "MeshInstance3D", true, false)
	var mb := (b.root as Node).find_children("*", "MeshInstance3D", true, false)
	assert_eq(ma.size(), mb.size())
	assert_true((ma[0] as MeshInstance3D).mesh == (mb[0] as MeshInstance3D).mesh, "sharing one mesh")
	(a.root as Node).free()
	(b.root as Node).free()


func test_a_one_off_jumps_the_line_and_is_handed_over_once() -> void:
	ModelTemplates.drain()
	ModelTemplates.tick()
	ModelTemplates.drain()   # nothing left from the tests before
	var order := []
	ModelTemplates.queue("test:later", func() -> Dictionary:
		order.append("later")
		return _tree())
	ModelTemplates.order("test:now", func() -> Node3D:
		order.append("now")
		return Node3D.new())
	for i in 3:
		ModelTemplates.tick()
		ModelTemplates.drain()
	assert_eq(order, ["now", "later"], "the one-off is built first")
	var got = ModelTemplates.take("test:now")
	assert_true(got is Node3D, "handed over")
	assert_eq(ModelTemplates.take("test:now"), null, "only once: it is not kept")
	(got as Node).free()


func test_a_forgotten_one_off_is_never_built_or_is_freed() -> void:
	ModelTemplates.drain()
	var made := []
	var maker := func() -> Node3D:
		var n := Node3D.new()
		made.append(n)
		return n
	ModelTemplates.queue("test:blocker2", func() -> Dictionary:
		OS.delay_msec(10)
		return _tree())
	ModelTemplates.tick()   # the worker is busy: the order waits in line
	ModelTemplates.order("test:gone_in_line", maker)
	ModelTemplates.forget("test:gone_in_line")
	ModelTemplates.drain()
	ModelTemplates.tick()
	ModelTemplates.drain()
	assert_eq(made.size(), 0, "forgotten in line: never built")
	ModelTemplates.order("test:gone_building", func() -> Node3D:
		OS.delay_msec(10)
		return maker.call())
	ModelTemplates.forget("test:gone_building")   # the worker has it now
	ModelTemplates.drain()
	assert_eq(made.size(), 1)
	assert_true(not is_instance_valid(made[0]), "forgotten while built: freed when done")
	assert_eq(ModelTemplates.take("test:gone_building"), null)
	ModelTemplates.order("test:gone_built", maker)
	ModelTemplates.drain()
	assert_true(ModelTemplates.has("test:gone_built"))
	ModelTemplates.forget("test:gone_built")
	assert_true(not ModelTemplates.has("test:gone_built") and not is_instance_valid(made[1]), "forgotten after: freed")



func test_products_are_copies_of_one_template_per_town() -> void:
	var was := Catalog.town
	Catalog.town = "barangay"
	var a := Catalog.build_model("sardinas")
	var b := Catalog.build_model("sardinas")
	assert_true(a != b, "two units, two nodes")
	var ma := a.find_children("*", "MeshInstance3D", true, false)
	assert_true(ma.size() > 0 and (ma[0] as MeshInstance3D).mesh == (b.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, "one shared mesh")
	assert_eq(a.name, "Product_sardinas")
	Catalog.town = "harbor"   # the harbor's Canned Lychee: another look, so another template
	var h := Catalog.build_model("sardinas")
	assert_true((h.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh != (ma[0] as MeshInstance3D).mesh, "each town its own")
	Catalog.town = was
	for n in [a, b, h]:
		(n as Node).free()


func test_him_and_her_are_copies_of_one_person_each() -> void:
	var a := CharacterBuilder.build("her")
	var b := CharacterBuilder.build("her")
	var fresh := CharacterBuilder.build_look(CharacterBuilder.LOOKS["her"])
	assert_true(a != b, "two people, two nodes")
	assert_eq(a.name, "Model")
	# The player, the cutscenes and the loading screen find the joints by these paths.
	for path in ["LegL", "LegR", "Torso", "Torso/ArmL", "Torso/ArmR", "Torso/ArmR/Gun", "Torso/Head"]:
		assert_true(a.get_node_or_null(path) != null, path + " is there")
		assert_eq((a.get_node(path) as Node3D).transform, (fresh.get_node(path) as Node3D).transform, path + " in its place")
	var ma := a.find_children("*", "MeshInstance3D", true, false)
	var mb := b.find_children("*", "MeshInstance3D", true, false)
	var mf := fresh.find_children("*", "MeshInstance3D", true, false)
	assert_eq(ma.size(), mf.size(), "every part")
	for i in ma.size():
		assert_true((ma[i] as MeshInstance3D).mesh == (mb[i] as MeshInstance3D).mesh, "sharing one mesh")
		assert_eq(((ma[i] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0), ((mf[i] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0), "the same voxels as a fresh build")
	var nobody := CharacterBuilder.build("nobody")
	var him := CharacterBuilder.build("him")
	assert_true((nobody.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh == (him.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, "an unknown id is him")
	for n in [a, b, fresh, nobody, him]:
		(n as Node).free()


## The main thread waits on the worker mid-build (copy_of of the template being built). A build that read
## anything back from the RenderingServer would hang here: the worker would wait for the main thread forever.
func test_kept_people_and_the_cliff_build_on_the_worker_while_waited_for() -> void:
	ModelTemplates.drain()
	var makers := {
		"test:cliff": LoadingScene._cliff_model,
		"test:her": CharacterBuilder._template.bind(CharacterBuilder.LOOKS["her"], true),
		"test:suki": CharacterBuilder._template.bind(CharacterBuilder.random_look(LoadingScene.SUKI[0]), false),
	}
	for key in makers:
		ModelTemplates.queue(key, makers[key])
		ModelTemplates.tick()   # the worker starts on it
		var root_key := "root" if key == "test:cliff" else "model"
		var c := ModelTemplates.copy_of(key, func() -> Dictionary: return {}, root_key)
		var model: Node = c[root_key]
		assert_true(model != null and model.find_children("*", "MeshInstance3D", true, false).size() > 0, key + " built by the worker, with its meshes")
		model.free()
	assert_eq(ModelTemplates.pending(), 0)
