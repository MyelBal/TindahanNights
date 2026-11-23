extends TestCase


func test_pets_arrive_on_their_day() -> void:
	var s := {"day": 1}
	assert_eq(PetRules.new_day(s).size(), 0)
	s.day = 2
	var got := PetRules.new_day(s)
	assert_eq(got, ["queenchie", "dog"])
	assert_eq(PetRules.new_day(s).size(), 0)


func test_three_pets_a_day_raise_bond_once() -> void:
	var s := {"day": 2}
	PetRules.new_day(s)
	assert_eq(PetRules.pet(s, "queenchie"), "ok")
	assert_eq(PetRules.pet(s, "queenchie"), "ok")
	assert_eq(PetRules.pet(s, "queenchie"), "bond_up")
	assert_eq(PetRules.pet(s, "queenchie"), "happy")
	assert_eq(PetRules.bond(s, "queenchie"), 1)
	s.day = 3
	PetRules.new_day(s)
	assert_eq(PetRules.pet(s, "queenchie"), "ok")


func test_perks_scale_with_bond() -> void:
	var s := {"day": 4}
	PetRules.new_day(s)
	assert_eq(PetRules.tip_bonus(s), 0)
	s.pets.cat.bond = 3
	s.pets.chick.bond = 2
	assert_eq(PetRules.tip_bonus(s), 3)
	assert_almost(PetRules.bounty_mult(s), 1.1)
	assert_true(PetRules.guard_slow(s) > 0.1)
	assert_eq(PetRules.pet(s, "parrot"), "none")


func test_queenchie_makes_customers_patient() -> void:
	var s := {"day": 2}
	PetRules.new_day(s)
	assert_almost(PetRules.patience_mult(s), 1.0)
	s.pets.queenchie.bond = 4
	assert_almost(PetRules.patience_mult(s), 1.2)
	assert_eq(PetRules.PETS.queenchie.name, "Queenchie")
	assert_eq(PetRules.PETS.dog.name, "Queenie")


func test_shih_tzu_models_build_for_both_dogs() -> void:
	for which in ["queenchie", "queenie"]:
		var r := ShihTzuModel.build(which)
		var body: Node3D = r[0]
		assert_true(body.get_child_count() >= 2, which + " has meshes and a tail")
		var verts := 0
		for ch in body.get_children():
			if ch is MeshInstance3D:
				verts += (ch as MeshInstance3D).mesh.get_faces().size()
		assert_true(verts > 3000, which + " is a detailed model (%d)" % verts)
		body.free()



func test_every_pet_has_a_night_role_that_grows_with_bond() -> void:
	var s := {"day": 5}
	PetRules.new_day(s)
	for pid in PetRules.ORDER:
		assert_true(PetRules.FIGHT.has(pid), pid + " has a night role")
		var weak := PetRules.fight_power(s, pid)
		s.pets[pid].bond = 4
		assert_true(PetRules.fight_power(s, pid) > weak, pid + "'s move grows with bond")
		assert_true(weak > 0.0)


func test_pets_pick_the_nearest_creature_in_reach() -> void:
	var pts := [Vector3(6, 0, 0), Vector3(2, 5, 1), Vector3(-1, 0, 0.5)]
	assert_eq(PetRules.nearest_within(Vector3.ZERO, pts, 5.0), 2, "closest on the ground, height ignored")
	assert_eq(PetRules.nearest_within(Vector3.ZERO, [Vector3(9, 0, 0)], 5.0), -1, "nothing in reach")



func test_accessories_unlock_with_bond_and_cycle() -> void:
	var s := {"day": 5}
	PetRules.new_day(s)
	assert_eq(PetRules.unlocked_acc(s, "dog").size(), 0)
	assert_eq(PetRules.next_acc(s, "dog"), "", "nothing to wear yet")
	s.pets.dog.bond = 2
	assert_eq(PetRules.unlocked_acc(s, "dog"), ["bow", "bandana"])
	assert_eq(PetRules.next_acc(s, "dog"), "bow")
	assert_eq(PetRules.next_acc(s, "dog"), "bandana")
	assert_eq(PetRules.next_acc(s, "dog"), "", "back to none")
	assert_eq(PetRules.wearing(s, "dog"), "")
	assert_eq(PetRules.next_acc(s, "nobody"), "")



func test_carry_a_pet_and_put_it_down() -> void:
	var s := {"day": 5}
	PetRules.new_day(s)
	assert_eq(PetRules.pick_up(s, "queenchie", 1), "ok")
	assert_eq(PetRules.carrying(s, 1), "queenchie")
	assert_eq(PetRules.pick_up(s, "queenchie", 2), "busy", "your partner cannot grab her from your arms")
	assert_eq(PetRules.pick_up(s, "dog", 1), "full", "one pet at a time")
	assert_eq(PetRules.put_down(s, 1, Vector3(0.5, 1.0, -4.3)), "queenchie")
	assert_eq(PetRules.carrying(s, 1), "")
	var pp: Array = s.pet_place.queenchie.pos
	assert_vec_almost(Vector3(pp[0], pp[1], pp[2]), Vector3(0.5, 1.0, -4.3), 0.001, "on the counter")
	assert_eq(int(s.pet_place.queenchie.n), 1)
	assert_eq(PetRules.put_down(s, 1, Vector3.ZERO), "", "nothing to put down")
	assert_eq(PetRules.pick_up(s, "nobody", 1), "none")
