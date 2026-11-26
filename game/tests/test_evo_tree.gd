extends TestCase
## The armory's evolution tree (EvoTree): Level 1 over Level 2, which forks into Evolve A (left) and B (right).


func test_the_tree_reads_top_down_and_forks_left_and_right() -> void:
	for area in [Vector2(340, 300), Vector2(340, 520), Vector2(260, 240)]:
		var r := EvoTree.node_rects(area)
		assert_eq(r.size(), 4)
		assert_true(r[0].end.y < r[1].position.y, "Level 1 above Level 2")
		assert_true(r[1].end.y < r[2].position.y, "Level 2 above the evolve forms")
		assert_eq(r[2].position.y, r[3].position.y, "A and B side by side")
		assert_true(r[2].end.x < r[3].position.x, "A left of B, apart")
		assert_true(absf(r[0].get_center().x - area.x * 0.5) < 0.5 and absf(r[1].get_center().x - area.x * 0.5) < 0.5, "the trunk centered")
		for n in r:
			assert_true(Rect2(Vector2.ZERO, area).encloses(n), "every node inside the box %s: %s" % [area, n])


func test_links_join_each_node_to_its_parent() -> void:
	var r := EvoTree.node_rects(Vector2(340, 400))
	var ls := EvoTree.links(r)
	assert_eq(ls.size(), 3)
	var pairs := [[0, 1], [1, 2], [1, 3]]
	for i in ls.size():
		var from: int = pairs[i][0]
		var to: int = pairs[i][1]
		assert_eq(ls[i][0], Vector2(r[from].get_center().x, r[from].end.y), "starts under its parent")
		assert_eq(ls[i][ls[i].size() - 1], Vector2(r[to].get_center().x, r[to].position.y), "ends on top of its child")


func test_the_ladder_gives_the_tree_its_four_forms() -> void:
	for t in TowerRules.ALL:
		var rows := TowerRules.ladder(t)
		assert_eq(rows.size(), 4, t)
		assert_eq([rows[2].branch, rows[3].branch], ["a", "b"], t)
		assert_true(LootRules.BRANCH_BP.has(t), t + " has a branch B blueprint for the tree's lock tag")
