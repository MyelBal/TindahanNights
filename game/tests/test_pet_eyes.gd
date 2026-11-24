extends TestCase
## (PetActor uses autoloads, so it cannot load here: the shih tzu model is checked directly.)


func test_shihtzu_has_two_lids_hidden_until_a_blink() -> void:
	for which in ["queenchie", "queenie"]:
		var r := ShihTzuModel.build(which)
		assert_eq(r.size(), 4, which)
		var lids: Array = r[3]
		assert_eq(lids.size(), 2, which)
		for l in lids:
			assert_true(not (l as Node3D).visible, which)
		(r[0] as Node3D).free()


func test_lids_sit_in_front_of_the_eyes() -> void:
	# Eyes: front face at voxel z 16 (VS 1/32 m), centered at y 17.5, relative to the model origin.
	var r := ShihTzuModel.build("queenchie")
	var lid := r[3][0] as Node3D
	var p := lid.position + (lid.get_parent() as Node3D).position + (r[2] as Node3D).position
	assert_true(p.z > 0.5 and p.z < 0.53, "lid z %.3f" % p.z)
	assert_true(p.y > 0.52 and p.y < 0.57, "lid y %.3f" % p.y)
	(r[0] as Node3D).free()
