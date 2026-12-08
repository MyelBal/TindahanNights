extends TestCase
## The plush feature's UI-side pure parts: effects that must stay out of a closed panel, the partner's news line,
## and the friend tables agreeing with each other.


func test_a_burst_outside_the_tree_does_nothing() -> void:
	var parent := Control.new()
	CuteFx.burst(parent, Vector2(10, 10), "heart", 20)
	CuteFx.money(parent, Vector2(10, 10), 12)
	assert_eq(parent.get_child_count(), 0, "nothing added to a parent that is not in the tree")
	parent.free()
	CuteFx.burst(null, Vector2.ZERO)   # and a null parent is no crash either
	assert_true(true)


func test_the_partner_hears_of_a_win_and_nothing_else() -> void:
	var win := {"action": "plush_grab", "result": "win", "id": "ubi"}
	assert_eq(PartnerNews.text(win, "Lara"), "Lara won Ubi!")
	for r in ["near", "miss", "money", "stale", "refused", "bad"]:
		assert_eq(PartnerNews.text({"action": "plush_grab", "result": r, "id": "ubi"}, "Lara"), "", "%s says nothing" % r)
	assert_eq(PartnerNews.text({"action": "plush_grab", "result": "win", "id": "nobody"}, "Lara"), "Lara won a friend!", "an unknown id reads safely")


func test_friends_order_and_pool_agree() -> void:
	assert_eq(PlushRules.ORDER.size(), PlushRules.FRIENDS.size())
	for id: String in PlushRules.ORDER:
		assert_true(PlushRules.FRIENDS.has(id), "%s is in FRIENDS" % id)
		assert_true(PlushRules.COLORS.has(PlushRules.FRIENDS[id].rarity), "%s has a rarity colour" % id)
	assert_eq(PlushRules.POOL.size(), 9)
	assert_true(not PlushRules.POOL.has("flan"), "Flan is never in the machine")
	for id: String in PlushRules.POOL:
		assert_true(PlushRules.ORDER.has(id))
		assert_true(PlushRules.WIDTH.has(PlushRules.FRIENDS[id].rarity), "%s has a grab width" % id)
	for id: String in PlushRules.START_LINE:
		assert_true(PlushRules.POOL.has(id))


func test_sound_falls_back_without_a_node_to_ask() -> void:
	CuteFx.sound(null, "claw_start", "click")   # no crash when nothing is in the tree
	assert_true(true)


func test_the_report_cards_show_each_seats_favourite() -> void:
	assert_eq(PlushFaves.wanted({}), [], "an old save: nothing")
	var s := {"day": 1, "date": {"d": 3}, "plush": {"own": {"keso": 3, "ubi": 1}, "fav": {"host": "ubi", "guest": "keso"}}}
	assert_eq(PlushFaves.wanted(s), [["ubi", false], ["keso", true]])
	s.plush.fav = {"guest": "halo"}
	assert_eq(PlushFaves.wanted(s), [], "a friend nobody owns is not shown")
