extends TestCase
## PetCodec: the host's pets, drawn the same on every screen (round 6).


func _pet(pid: String) -> Dictionary:
	return {"pid": pid, "pos": Vector3(1.25, 0.4, -7.5), "yaw": 2.0, "head": Vector2(0.6, -0.2), "tilt": Vector2(-0.55, 0.0),
		"lift": 0.06, "height": 0.72, "flags": PetCodec.HEARTS | PetCodec.ZZZ}


func test_pets_round_trip() -> void:
	var data := PetCodec.encode(123456, [_pet("dog"), _pet("chick")])
	assert_eq(data.size(), PetCodec.HEAD + 2 * PetCodec.PET)
	assert_eq(PetCodec.PET, 22)   # 1 + 12 + 2 + 4 + 1 + 1 + 1: the size check in decode() must match encode()
	var d := PetCodec.decode(data)
	assert_eq(d.t, 123456)
	assert_eq(d.pets.size(), 2)
	var p: Dictionary = d.pets[0]
	assert_eq(p.pid, "dog")
	assert_vec_almost(p.pos, Vector3(1.25, 0.4, -7.5))
	assert_true(absf(angle_difference(float(p.yaw), 2.0)) < 0.001)
	assert_true(absf(p.head.x - 0.6) < 0.03 and absf(p.head.y + 0.2) < 0.03)
	assert_true(absf(p.tilt.x + 0.55) < 0.03)
	assert_almost(p.lift, 0.06)
	assert_almost(p.height, 0.72)
	assert_eq(p.flags, PetCodec.HEARTS | PetCodec.ZZZ)
	assert_eq(d.pets[1].pid, "chick")


func test_every_pet_fits_one_small_packet() -> void:
	var all := []
	for pid in PetRules.ORDER:
		all.append(_pet(pid))
	assert_true(PetCodec.encode(0, all).size() <= 200)


func test_an_unknown_pet_is_not_sent() -> void:
	assert_eq(PetCodec.decode(PetCodec.encode(1, [_pet("dragon")])).pets.size(), 0)


func test_broken_bytes_are_refused() -> void:
	var data := PetCodec.encode(1, [_pet("cat")])
	assert_eq(PetCodec.decode(data.slice(0, data.size() - 1)), {})
	var bad_pet := data.duplicate()
	bad_pet[5] = 77
	assert_eq(PetCodec.decode(bad_pet), {})
	var bad_flags := data.duplicate()
	bad_flags[data.size() - 1] = 200
	assert_eq(PetCodec.decode(bad_flags), {})
	assert_eq(PetCodec.decode(PackedByteArray()), {})
