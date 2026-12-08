extends TestCase
## The blessing cards (BlessHud): every description stays inside its card.


func test_every_charm_text_wraps_inside_the_card() -> void:
	for id in BlessRules.CHARMS:
		var l := BlessHud.body_label(str(BlessRules.CHARMS[id].text))
		tree.root.add_child(l)
		assert_true(l.size.x <= BlessHud.CARD.x - 24.0, "%s is %d px wide" % [id, l.size.x])
		assert_true(l.get_line_count() <= 2, "%s needs %d lines" % [id, l.get_line_count()])
		l.free()
