extends TestCase
## The pure part of the grass presets: which spots a density share keeps.


func _spots() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for x in 40:
		for z in 40:
			pts.append(Vector3((x + 0.5) * 0.25, 0.0, (z + 0.5) * 0.25))
	return pts


func _kept(d: float) -> Dictionary:
	var kept := {}
	for p in _spots():
		if GrassField.keeps_spot(p, d):
			kept[p] = true
	return kept


func test_a_lower_density_is_a_subset_of_a_higher_one() -> void:
	var low := _kept(0.45)
	var mid := _kept(0.7)
	for p in low:
		assert_true(mid.has(p), "spot %s kept at 0.45 stays at 0.7" % p)
	assert_true(mid.size() > low.size())


func test_full_density_keeps_every_spot_and_shares_are_close() -> void:
	var total := _spots().size()
	assert_eq(_kept(1.0).size(), total)
	assert_eq(_kept(0.0).size(), 0)
	assert_true(absf(float(_kept(0.45).size()) / total - 0.45) < 0.06, "0.45 keeps about 45 percent")
	assert_true(absf(float(_kept(0.7).size()) / total - 0.7) < 0.06, "0.7 keeps about 70 percent")


func test_thin_fields_get_two_blades() -> void:
	assert_eq(GrassField.blades_for(3, 0.45), 2)
	assert_eq(GrassField.blades_for(3, 0.7), 3)
	assert_eq(GrassField.blades_for(3, 1.0), 3)
	assert_eq(GrassField.blades_for(2, 0.45), 2)
