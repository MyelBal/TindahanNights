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
	var s := {"day": 6}   # by day 6 even un-rescued pets are home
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
	var s := {"day": 6}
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
	assert_eq(PetRules.unlocked_acc(s, "dog"), ["heart_band"], "only the heart headband at bond 0 (round 6)")
	assert_eq(PetRules.next_acc(s, "dog"), "heart_band")
	assert_eq(PetRules.next_acc(s, "dog"), "", "back to none")
	s.pets.dog.bond = 2
	assert_eq(PetRules.unlocked_acc(s, "dog"), ["heart_band", "bow", "bandana"])
	assert_eq(PetRules.next_acc(s, "dog"), "heart_band")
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


func test_pet_panel_rules() -> void:
	var s := {"day": 9, "money": 500}
	PetRules.new_day(s)
	assert_eq(PetRules.rename(s, "dog", "  Queenie Bear  "), "Queenie Bear")
	assert_eq(PetRules.display_name(s, "dog"), "Queenie Bear")
	assert_eq(PetRules.rename(s, "dog", "A very very long pet name"), "A very very lo", "14 characters at most")
	assert_eq(PetRules.rename(s, "dog", ""), PetRules.PETS.dog.name, "empty: its own name again")
	assert_eq(PetRules.set_acc(s, "dog", "crown"), "locked", "the crown needs bond 5")
	s.pets.dog.bond = 5
	assert_eq(PetRules.set_acc(s, "dog", "crown"), "ok")
	assert_eq(PetRules.wearing(s, "dog"), "crown")
	assert_eq(PetRules.set_pose(s, "dog", "lie"), "ok")
	assert_eq(PetRules.pose(s, "dog"), "lie")
	assert_eq(PetRules.set_pose(s, "dog", "fly"), "none")
	assert_eq(PetRules.tricks(s, "dog").size(), PetRules.TRICK_ORDER.size(), "bond 5 knows every trick")
	s.pets.cat.bond = 0
	assert_eq(PetRules.tricks(s, "cat"), ["spin"], "a new friend knows one trick")
	assert_eq(PetRules.set_groom(s, "dog", "teddy"), "ok")
	assert_eq(PetRules.groom(s, "dog"), "teddy")


func test_a_resent_treat_press_buys_once_and_new_presses_buy_again() -> void:
	var s := {"day": 9, "money": 200}
	PetRules.new_day(s)
	var press := PetRules.new_buy_id(2)
	assert_eq(PetRules.buy_treat(s, press, "dog_treat", 5), "ok")
	assert_eq(PetRules.buy_treat(s, press, "dog_treat", 5), "dup", "sequential double fire: the same press again")
	assert_eq(int(s.money), 200 - 75, "charged once")
	assert_eq(PetRules.treats(s, "dog_treat"), 5)
	assert_true(PetRules.new_buy_id(2) != press, "the next press is a new purchase")
	assert_eq(PetRules.buy_treat(s, PetRules.new_buy_id(2), "dog_treat", 5), "ok")
	assert_eq(int(s.money), 200 - 150)


func test_two_peers_firing_the_same_treat_press_buy_it_once() -> void:
	# The host handles requests one at a time: two copies arriving together (concurrent double fire) still
	# meet the remembered id on the second.
	var s := {"day": 9, "money": 200}
	PetRules.new_day(s)
	var results := [PetRules.buy_treat(s, "same", "cat_treat", 5), PetRules.buy_treat(s, "same", "cat_treat", 5)]
	assert_eq(results, ["ok", "dup"])
	assert_eq(int(s.money), 200 - 60)


func test_a_treat_buy_outside_the_rules_buys_nothing() -> void:
	var s := {"day": 9, "money": 200}
	PetRules.new_day(s)
	for bad in [["", "dog_treat", 5], ["x", "bone", 5], ["y", "dog_treat", 0], ["z", "dog_treat", -5],
			["w", "dog_treat", PetRules.MAX_TREAT_BUY + 1]]:
		assert_eq(PetRules.buy_treat(s, bad[0], bad[1], bad[2]), "bad", str(bad))
	assert_eq(int(s.money), 200, "fail closed: nothing charged, a negative count gives no money")
	for i in PetRules.TREAT_BUY_IDS_KEPT + 5:
		s.money = 200
		PetRules.buy_treat(s, "id%d" % i, "chick_feed", 1)
	assert_eq((s.treat_buy_ids as Array).size(), PetRules.TREAT_BUY_IDS_KEPT, "the id list stays bounded")


func test_treats_bring_pets_close_and_build_bond() -> void:
	var s := {"day": 9, "money": 100}
	PetRules.new_day(s)
	assert_eq(PetRules.hold_treat(s, 1, "dog_treat"), "", "nothing to hold yet")
	assert_eq(PetRules.buy_treat(s, "b1", "dog_treat", 3), "ok")
	assert_eq(int(s.money), 100 - 45)
	assert_eq(PetRules.buy_treat(s, "b2", "dog_treat", 10), "money")
	assert_eq(PetRules.hold_treat(s, 1, "dog_treat"), "dog_treat")
	assert_eq(PetRules.treat_holder(s, "queenchie"), 1, "the dogs want it")
	assert_eq(PetRules.treat_holder(s, "cat"), 0, "the cat does not")
	assert_eq(PetRules.give_treat(s, 1, "cat"), "wrong")
	s.pets.dog.bond = 0
	assert_eq(PetRules.give_treat(s, 1, "dog"), "ok")
	assert_eq(PetRules.treat_holder(s, "dog"), 0, "the treat is gone from the hand")
	PetRules.hold_treat(s, 1, "dog_treat")
	PetRules.give_treat(s, 1, "dog")
	PetRules.hold_treat(s, 1, "dog_treat")
	assert_eq(PetRules.give_treat(s, 1, "dog"), "bond_up", "the third treat raises the bond")
	assert_eq(PetRules.treats(s, "dog_treat"), 0)


func test_coat_colors_unlock_by_bond_for_the_shih_tzus() -> void:
	var s := StoreRules.new_game()
	if not s.get("pets", {}).has("queenchie"):
		s["pets"] = s.get("pets", {})
		s.pets["queenchie"] = {"bond": 0}
	s.pets.queenchie.bond = 0
	assert_eq(PetRules.coat(s, "queenchie"), "natural", "the real colors first")
	assert_eq(PetRules.set_coat(s, "queenchie", "snow"), "bond", "snow white needs bond 3")
	s.pets.queenchie.bond = 3
	assert_eq(PetRules.set_coat(s, "queenchie", "snow"), "ok")
	assert_eq(PetRules.coat(s, "queenchie"), "snow")
	assert_eq(PetRules.set_coat(s, "queenchie", "plaid"), "none")
	s.pets["cat"] = {"bond": 5}
	assert_eq(PetRules.set_coat(s, "cat", "snow"), "none", "only the shih tzus")
	var nat := ShihTzuModel.skinned("queenie", "natural")
	var snow := ShihTzuModel.skinned("queenie", "snow")
	assert_true((snow.fur as Color).v > (nat.fur as Color).v + 0.5, "the black coat goes white")
	assert_eq(snow.harness, nat.harness, "the harness keeps its color")


func test_cat_and_chick_get_lost_and_can_be_rescued() -> void:
	var s := {"day": 3}
	PetRules.new_day(s)
	assert_true(not s.pets.has("cat"), "Muning is lost in the forest on her day")
	assert_eq(PetRules.lost(s), ["cat"])
	assert_eq(PetRules.rescue(s, "cat"), "ok")
	assert_eq(PetRules.bond(s, "cat"), PetRules.RESCUE_BOND, "rescued pets trust you a little already")
	assert_eq(PetRules.rescue(s, "cat"), "none")
	s.day = 4
	PetRules.new_day(s)
	assert_eq(PetRules.lost(s), ["chick"])
	s.day = 6
	PetRules.new_day(s)
	assert_true(s.pets.has("chick"), "never rescued: Sisiw finds the way home after two days")
	assert_eq(PetRules.bond(s, "chick"), 0)
	var a := ExpeditionRules.stray_pos("cat")
	assert_eq(a, ExpeditionRules.stray_pos("cat"), "the same clearing every time")
	assert_true(Vector2(a.x, a.z).length() > ExpeditionRules.CHUNK, "out in the forest, not at the portal")


func test_queenchie_arrives_wearing_her_heart_headband_and_any_pet_can_wear_it() -> void:
	var s := StoreRules.new_game()
	s.day = 2
	PetRules.new_day(s)
	assert_eq(PetRules.wearing(s, "queenchie"), "heart_band")
	assert_eq(PetRules.wearing(s, "dog"), "")
	assert_eq(PetRules.set_acc(s, "dog", "heart_band"), "ok", "no bond needed")
	assert_eq(PetRules.set_acc(s, "queenchie", ""), "ok", "it comes off like any accessory")


func test_old_saves_keep_queenchies_heart() -> void:
	var s := {"pets": {"queenchie": {"bond": 2}, "dog": {"bond": 1, "acc": "bow"}}}
	PetRules.migrate(s)
	assert_eq(PetRules.wearing(s, "queenchie"), "heart_band", "it was on by default")
	assert_eq(PetRules.wearing(s, "dog"), "bow")
	var off := {"pets": {"queenchie": {"bond": 2, "headband": false}}}
	PetRules.migrate(off)
	assert_eq(PetRules.wearing(off, "queenchie"), "", "taken off stays off")
	assert_true(not off.pets.queenchie.has("headband"))
	var hat := {"pets": {"queenchie": {"bond": 5, "acc": "crown"}}}
	PetRules.migrate(hat)
	assert_eq(PetRules.wearing(hat, "queenchie"), "crown", "what she chose stays")
	PetRules.set_acc(s, "queenchie", "")
	PetRules.migrate(s)
	assert_eq(PetRules.wearing(s, "queenchie"), "", "once migrated, a later load does not put it back")
	assert_eq(int(StoreRules.new_game().pet_acc_v), PetRules.ACC_VERSION, "a new game needs no migration")


func test_every_accessory_builds_a_small_model_at_its_anchor() -> void:
	for a in PetRules.ACC_ORDER:
		var n := PetAccModels.build(a)
		var box := FolkloreModels.mesh_box(n)
		assert_true(box.size.length() > 0.05 and box.size.length() < 0.6, "%s is accessory-sized: %s" % [a, box.size])
		assert_true(box.get_center().length() < 0.2, "%s sits on its anchor" % a)
		n.free()
