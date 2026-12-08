extends TestCase
## The ten plush friends' models and the Sungkit corner's place in the store.


func test_every_friend_is_a_real_model() -> void:
	for id: String in PlushRules.ORDER:
		var m := PlushModels.voxels(id)
		assert_true(m.count() > 400, "%s has %d voxels" % [id, m.count()])
		var lo := Vector3i(1000, 1000, 1000)
		var hi := Vector3i(-1000, -1000, -1000)
		for c: Vector3i in m.voxels():
			lo = Vector3i(mini(lo.x, c.x), mini(lo.y, c.y), mini(lo.z, c.z))
			hi = Vector3i(maxi(hi.x, c.x), maxi(hi.y, c.y), maxi(hi.z, c.z))
		var size := hi - lo + Vector3i.ONE
		assert_true(maxi(size.x, maxi(size.y, size.z)) <= 28, "%s is %s voxels" % [id, str(size)])
		assert_eq(lo.y, 0, "%s stands on y 0" % id)
		assert_almost(PlushModels.mesh(id).get_aabb().size.y, 1.0, 0.02, "%s mesh height" % id)


func test_no_two_friends_are_the_same_shape() -> void:
	var seen := {}
	for id: String in PlushRules.ORDER:
		var key := str(PlushModels.voxels(id).voxels().keys().hash())
		assert_true(not seen.has(key), "%s repeats %s" % [id, str(seen.get(key, ""))])
		seen[key] = id


func test_an_unknown_friend_is_keso() -> void:
	assert_eq(PlushModels.mesh("nobody"), PlushModels.mesh("keso"))
	assert_eq(PlushToy.make("flan").id, "flan")


func test_the_corner_stands_clear_in_the_small_store() -> void:
	var t := PlushCorner.spot({}, false)
	for r: Rect2 in StoreNav.SOLIDS:
		assert_true(not r.has_point(Vector2(t.origin.x, t.origin.z)), "inside the solid %s" % str(r))


func test_the_corner_stands_clear_in_every_grown_store() -> void:
	for tier in [2, 3, 4, 5]:
		var layout := StoreLayout.build(tier)
		var at := PlushCorner.spot(layout, true).origin
		assert_true(not StoreLayout.blocked(layout, at), "tier %d: the machine is inside a shelf" % tier)
		for k: String in layout.nodes:
			var node: Vector3 = layout.nodes[k]
			assert_true(Vector2(node.x, node.z).distance_to(Vector2(at.x, at.z)) > 0.55, "tier %d: the walkway node %s is under the machine" % [tier, k])


func test_a_camera_frames_every_friend_whole() -> void:
	for id: String in PlushRules.ORDER:
		var box := PlushModels.bounds(id)
		assert_almost(box.size.y, 1.0, 0.02, "%s bounds height" % id)
		assert_almost(box.get_center().x, 0.0, 0.08, "%s is centred on x" % id)
		var cam := Camera3D.new()
		cam.fov = 30.0
		PlushToy.frame(cam, id, 1.0, 1.0, 1.1)
		# the top and the bottom of the toy must both land inside the picture
		var mid := Vector3(0, 0.5, 0)
		var to_mid := (mid - cam.position).length()
		assert_true(to_mid * tan(deg_to_rad(15.0)) > 0.5, "%s does not fit the view (%.2f m away)" % [id, to_mid])
		cam.free()
