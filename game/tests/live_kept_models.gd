extends LiveCase
## Pets and the loading screen's diorama are copies of templates the worker builds at boot, so tapping Play or
## Continue no longer freezes the menu while the loading screen builds its cliff, people and Queenchie. (Live:
## PetActor needs the autoloads.)

const PET := "res://scripts/store/pet_actor.gd"


func test_pets_are_copies_with_their_own_tail_head_and_lids() -> void:
	var pet: GDScript = load(PET)
	var a: Array = pet._build("cat")
	var b: Array = pet._build("cat")
	var body: Node3D = a[0]
	assert_true(body != b[0], "two pets, two bodies")
	assert_true(body.is_ancestor_of(a[1]) and body.is_ancestor_of(a[2]), "the tail and the head are this copy's")
	assert_true((a[3] as Array).size() > 0, "it has eyelids")
	for lid in a[3]:
		assert_true(body.is_ancestor_of(lid) and not (b[3] as Array).has(lid), "each lid is this copy's")
	var ma := body.find_children("*", "MeshInstance3D", true, false)
	var mb := (b[0] as Node).find_children("*", "MeshInstance3D", true, false)
	assert_true(ma.size() > 0 and (ma[0] as MeshInstance3D).mesh == (mb[0] as MeshInstance3D).mesh, "sharing one mesh")
	var chick: Array = pet._build("chick")
	assert_eq(chick[1], null, "the chick has no tail, copy or not")
	for n in [a[0], b[0], chick[0]]:
		(n as Node).free()


func test_a_pet_builds_on_the_worker_while_waited_for() -> void:
	ModelTemplates.drain()
	ModelTemplates.queue("test:queenchie", (load(PET) as GDScript)._template.bind("queenchie"))
	ModelTemplates.tick()   # the worker starts on it
	var c := ModelTemplates.copy_of("test:queenchie", func() -> Dictionary: return {}, "body")
	assert_true(c.body != null and (c.body as Node).is_ancestor_of(c.head), "built off the main thread, parts remapped")
	(c.body as Node).free()


## Everything the loading screen builds is lined up at boot: once the worker is done, putting the diorama
## together builds no template on the spot.
func test_the_loading_screen_builds_nothing_once_its_models_are_lined_up() -> void:
	LoadingScene.prebuild()
	for i in 400:
		if ModelTemplates.pending() == 0:
			break
		ModelTemplates.tick()
		ModelTemplates.drain()
	assert_eq(ModelTemplates.pending(), 0, "the worker finished the line")
	var kept := ModelTemplates._store.size()
	var view := SubViewport.new()
	view.own_world_3d = true
	tree.root.add_child(view)
	var t := Time.get_ticks_usec()
	var scene := LoadingScene.new()
	view.add_child(scene)   # _ready builds the diorama
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("  loading diorama built in %.1f ms" % ms)
	assert_eq(ModelTemplates._store.size(), kept, "no template was built on the spot")
	assert_true(scene.get_child_count() > 50, "the diorama is all there")
	view.free()


func test_staff_wear_copies_of_one_body_per_role_and_tier() -> void:
	var a := StoreInterior._staff_body("tindera", 2)
	var b := StoreInterior._staff_body("tindera", 2)
	var ma := a.find_children("*", "MeshInstance3D", true, false)
	assert_true(a != b and (ma[0] as MeshInstance3D).mesh == (b.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, "two of her, one mesh")
	var other := StoreInterior._staff_body("tindera", 3)
	assert_true((other.find_children("*", "MeshInstance3D", true, false)[1] as MeshInstance3D).mesh != (ma[1] as MeshInstance3D).mesh, "another tier, another uniform")
	assert_eq(StoreInterior._staff_key("manager", 9), StoreInterior._staff_key("manager", 5), "past the last uniform, the same body")
	for n in [a, b, other]:
		(n as Node).free()


## Every role's body for the store's tier is lined up for the worker, and each hire's for the next tier: hiring
## and the upgrade's re-dressing copy, they do not build.
func test_the_store_lines_up_staff_bodies_for_now_and_the_next_tier() -> void:
	await open_world(false)
	var tier := int(gs.s.get("store_tier", 1))
	gs.s.staff = {"tindera": true, "restocker": true}
	gs.touch()
	await frames(3)
	for who in StaffRules.ORDER:
		var k := "character:" + StoreInterior._staff_key(who, tier)
		assert_true(ModelTemplates.has(k) or ModelTemplates._queued(k) >= 0 or ModelTemplates._task_key == k, k + " lined up")
	for who in ["tindera", "restocker"]:
		var k := "character:" + StoreInterior._staff_key(who, tier + 1)
		assert_true(ModelTemplates.has(k) or ModelTemplates._queued(k) >= 0 or ModelTemplates._task_key == k, k + " lined up")
	var mgr := "character:" + StoreInterior._staff_key("manager", tier + 1)
	assert_true(ModelTemplates._queued(mgr) < 0 and not ModelTemplates.has(mgr), "not the next uniform of someone not hired")
	gs.s.staff = {}
	await close_world()
