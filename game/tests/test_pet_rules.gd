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
