extends TestCase
## The Talaan: every kind has a page, kills are counted once each, the first pays once, old saves load.


func test_every_creature_has_a_page() -> void:
	for kind in Zombie.STATS:
		assert_true(BookRules.ENTRIES.has(kind), "a page for " + kind)
	for kind in BookRules.ENTRIES:
		assert_true(Zombie.STATS.has(kind), "a creature for the page " + kind)
		assert_true(FolkloreModels.NAMES.has(kind), "a name for " + kind)
		assert_eq(BookRules.ENTRIES[kind].size(), 2)


func test_the_first_kill_pays_once() -> void:
	var s := {"money": 10}   # an old save: no book at all
	assert_eq(BookRules.kills(s, "walker"), 0)
	assert_true(BookRules.record(s, "walker"))
	assert_eq(int(s.money), 60)
	assert_true(not BookRules.record(s, "walker"), "the same kind again is not new")
	assert_eq(int(s.money), 60)
	assert_eq(BookRules.kills(s, "walker"), 2)
	assert_eq(BookRules.found(s), 1)


func test_it_fails_closed() -> void:
	var s := {"money": 0}
	assert_true(not BookRules.record(s, "dragon"))
	assert_true(not s.has("book"))
	assert_eq(BookRules.kills({"book": "nonsense"}, "walker"), 0)
	assert_eq(BookRules.kills({"book": {"walker": "many"}}, "walker"), 0)
	var bad := {"book": 7}
	assert_true(BookRules.record(bad, "walker"))
	assert_eq(BookRules.kills(bad, "walker"), 1)
	var loaded := {"book": {"walker": 3.0}, "money": 0}   # numbers come back from a save as floats
	assert_true(not BookRules.record(loaded, "walker"))
	assert_eq(BookRules.kills(loaded, "walker"), 4)


func test_the_siege_writes_nothing() -> void:
	var s := {"mode": SiegeRules.MODE, "money": 0}
	assert_true(not BookRules.record(s, "walker"))
	assert_true(not s.has("book"))
	assert_eq(int(s.money), 0)
