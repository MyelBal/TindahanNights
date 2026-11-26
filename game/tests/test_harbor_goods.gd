extends TestCase
## Harbor town's goods and regulars (#35 step 5d): the harbor swaps some of the barangay's goods for its own,
## shelf for shelf, and its customers are the pier's people with their own lines. Catalog.town is a static:
## every test that sets it puts the barangay back before it ends.


func test_the_harbor_sells_its_own_goods_on_the_same_shelves() -> void:
	Catalog.town = "harbor"
	assert_eq(str(Catalog.info("pandesal").name), "Hopia")
	assert_eq(int(Catalog.info("tinapay").price), 60)
	assert_eq(int(Catalog.info("pandesal").unlock_day), int(Catalog.PRODUCTS.pandesal.unlock_day), "a swap keeps the unlock day")
	assert_eq(Catalog.tier_of("tinapay"), 3, "and the tier (the shelf it sits on)")
	assert_eq(str(Catalog.info("softdrinks").name), "Softdrinks", "goods it does not swap stay")
	Catalog.town = "barangay"
	assert_eq(str(Catalog.info("pandesal").name), "Pandesal")


func test_every_harbor_good_swaps_a_real_product_and_sells_at_a_profit() -> void:
	for town in Catalog.TOWN_GOODS:
		for pid in Catalog.TOWN_GOODS[town]:
			assert_true(Catalog.PRODUCTS.has(pid), "%s swaps a real product" % pid)
			var g: Dictionary = Catalog.TOWN_GOODS[town][pid]
			assert_true(int(g.price) > int(g.cost), "%s %s sells above cost" % [town, g.name])
			assert_eq((g.colors as Array).size(), 2, "%s has both model colours" % g.name)


func test_the_swap_does_not_touch_the_barangay_table() -> void:
	Catalog.town = "harbor"
	var hopia := Catalog.info("pandesal")
	hopia.name = "changed by a caller"
	assert_eq(str(Catalog.PRODUCTS.pandesal.name), "Pandesal")
	assert_eq(str(Catalog.info("pandesal").name), "Hopia")
	Catalog.town = "barangay"


func test_an_unknown_town_sells_the_barangay_goods() -> void:
	Catalog.town = "atlantis"
	assert_eq(str(Catalog.info("pandesal").name), "Pandesal")
	Catalog.town = "barangay"


func test_the_host_charges_the_harbor_price() -> void:
	Catalog.town = "harbor"
	assert_eq(StoreRules.order_total({"tinapay": 2, "softdrinks": 1}), 60 * 2 + 25)
	Catalog.town = "barangay"


func test_harbor_customers_are_the_pier_regulars() -> void:
	var s := StoreRules.new_game()
	s.town = "harbor"
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 30:
		var c := StoreRules.make_customer(s, rng)
		assert_true(CustomerTalk.names("harbor").has(str(c.name)), str(c.name) + " is a harbor regular")
	s.town = "barangay"
	var c2 := StoreRules.make_customer(s, rng)
	assert_true(CustomerTalk.names("barangay").has(str(c2.name)))


func test_harbor_lines_replace_kind_for_kind_and_the_rest_fall_back() -> void:
	var harbor: Array = CustomerTalk.TOWN_LINES.harbor.order
	assert_true(harbor.has(CustomerTalk.line("order", 3, false, "harbor")))
	assert_true(CustomerTalk.LINES.cash.has(CustomerTalk.line("cash", 3, false, "harbor")), "no harbor cash lines: the barangay's")
	assert_true(CustomerTalk.LINES.order.has(CustomerTalk.line("order", 3)), "the barangay by default")
	assert_true(CustomerTalk.TOWN_LINES.harbor.order_suki.has(CustomerTalk.line("order", 3, true, "harbor")))
	assert_eq(CustomerTalk.names("atlantis"), CustomerTalk.names("barangay"))
