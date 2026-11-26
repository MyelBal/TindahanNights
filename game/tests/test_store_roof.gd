extends TestCase
## The store roof you fight from: its deck matches the roof that is built, the ladder sits outside the
## store beside its right wall, and F climbs only near the ladder's foot or head.


func test_the_sari_sari_deck_is_the_flat_top_of_its_roof() -> void:
	var dk := StoreRoof.deck(1)
	var r: Rect2 = dk.rect
	assert_true(absf(float(dk.y) - 4.5) < 0.001, "the flat top's height: %f" % float(dk.y))
	assert_true(absf(r.position.x + 4.75) < 0.001 and absf(r.end.x - 4.75) < 0.001, "x span %s" % r)
	assert_true(absf(r.position.y + 11.75) < 0.001 and absf(r.end.y + 4.25) < 0.001, "z span %s" % r)


func test_every_tier_has_a_deck_inside_its_footprint_and_a_ladder_outside_it() -> void:
	for t in range(1, StoreTiers.TIERS.size() + 1):
		if t >= 2 and StoreLayout.build(t).is_empty():
			continue
		var fp := StoreLayout.footprint(t).grow(1.0)   # the sari-sari roof overhangs its walls
		var dk := StoreRoof.deck(t)
		assert_true(fp.encloses(dk.rect), "tier %d deck inside the building" % t)
		var l := StoreRoof.ladder(t)
		var foot: Vector3 = l.foot
		assert_true(not StoreLayout.footprint(t).has_point(Vector2(foot.x, foot.z)), "tier %d ladder foot outside" % t)
		var head: Vector3 = l.head
		assert_true((dk.rect as Rect2).has_point(Vector2(head.x, head.z)), "tier %d ladder head on the deck" % t)
		assert_true(StoreRoof.on_roof(StoreRoof.climb_to("up", t), t), "tier %d climbing up lands on the roof" % t)
		assert_true(not StoreRoof.on_roof(StoreRoof.climb_to("down", t), t), "tier %d climbing down leaves it" % t)


func test_the_ladder_head_keeps_clear_of_the_roof_tower_pads() -> void:
	var pads := StoreLayout.roof_pads()
	for t in range(2, StoreTiers.TIERS.size() + 1):
		var head: Vector3 = StoreRoof.ladder(t).head
		for i in pads.size():
			if StoreLayout.roof_open(i, t):
				assert_true(Vector2(head.x - pads[i].x, head.z - pads[i].z).length() >= StoreRoof.PAD_GAP - 0.01, "tier %d pad %d" % [t, i])


func test_f_climbs_only_at_the_ladder() -> void:
	var l := StoreRoof.ladder(1)
	assert_eq(StoreRoof.action_at(l.foot, 1), "up")
	assert_eq(StoreRoof.action_at(StoreRoof.climb_to("up", 1), 1), "down")
	assert_eq(StoreRoof.action_at(Vector3(0, 0, 2), 1), "", "out on the road")
	assert_eq(StoreRoof.action_at((l.foot as Vector3) + Vector3(0, 4.5, 0), 1), "", "above the foot (on the roof edge) is not the foot")
