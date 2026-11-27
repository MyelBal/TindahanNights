extends TestCase
## PartnerNews: one line for what the partner did with the shared wallet; nothing for a failure or the unknown.


func test_the_order_and_purchases_are_told() -> void:
	assert_eq(PartnerNews.text({"action": "bulk_order", "result": "ok", "boxes": 8, "cost": 420}, "Lara"),
		"Lara placed tomorrow's order: 8 boxes (₱420).")
	assert_eq(PartnerNews.text({"action": "gun_buy", "result": "ok", "gun": "smg"}, "Lara"), "Lara bought the SMG.")
	assert_eq(PartnerNews.text({"action": "upgrade", "result": "evolved", "name": "Big Turret"}, "Lara"),
		"Lara evolved a tower into Big Turret.")


func test_failures_and_unknown_actions_say_nothing() -> void:
	assert_eq(PartnerNews.text({"action": "bulk_order", "result": "money"}, "Lara"), "")
	assert_eq(PartnerNews.text({"action": "gun_buy", "result": "owned", "gun": "smg"}, "Lara"), "")
	assert_eq(PartnerNews.text({"action": "take", "result": "ok"}, "Lara"), "")
	assert_eq(PartnerNews.text({"action": "buy", "result": true, "pid": "not_a_product"}, "Lara"), "")
	assert_eq(PartnerNews.text({}, "Lara"), "")
