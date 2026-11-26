extends TestCase
## Towns (TownRules) and the per-town campaign: the move after a finale, what it carries, and each town's
## own nights, calendar, chapters and acts.


func _s() -> Dictionary:
	return {"day": 1, "money": 0, "log": {"served": 0}, "towers": {}, "store_tier": 1, "pets": {}}


## A barangay save whose Christmas Eve siege is won (act AFTER), with every chapter done.
func _after_finale() -> Dictionary:
	var s := _s()
	s.day = 25
	s.campaign = {"done": CampaignRules.CHAPTERS.size(), "act": CampaignRules.AFTER, "stats": {"served": 0}}
	s.towers = {"0": {"type": "turret", "spent": 100}, "1": {"type": "cannon", "spent": 300}}
	s.branches = [{"id": "a"}]
	s.money = 1000
	return s


## Runs `body` with the harbor open or closed (a town is closed while its map is not built).
func _with_harbor(is_open: bool, body: Callable) -> void:
	var was: bool = TownRules.open.harbor
	TownRules.open.harbor = is_open
	body.call()
	TownRules.open.harbor = was


func _with_harbor_open(body: Callable) -> void:
	_with_harbor(true, body)


func test_the_harbor_is_open() -> void:
	assert_true(TownRules.can_move(_after_finale()), "5c built the harbor: a won finale may move on")


func test_unknown_town_fails_closed_to_the_barangay() -> void:
	assert_eq(TownRules.id({}), "barangay")
	assert_eq(TownRules.id({"town": "atlantis"}), "barangay")
	assert_eq(TownRules.id({"town": "harbor"}), "harbor")
	assert_eq(CampaignRules.chapters({"town": "atlantis"}), CampaignRules.CHAPTERS)


func test_each_town_counts_its_own_nights_and_dates() -> void:
	assert_eq(TownRules.night({"day": 5}), 5)
	assert_eq(TownRules.date_text({}, 1), "December 1")
	assert_eq(TownRules.date_text({}, 24), "Christmas Eve")
	assert_eq(TownRules.date_text({}, 32), "January 1")
	var h := {"town": "harbor", "day": 30, "town_day0": 26}
	assert_eq(TownRules.night(h), 5)
	assert_eq(TownRules.date_text(h, 1), "January 13")
	assert_eq(TownRules.date_text(h, 20), "February 1")
	assert_eq(TownRules.date_text(h, 24), "Lunar New Year's Eve")
	# The barangay's old date_text keeps its meaning.
	assert_eq(CampaignRules.date_text(25), "Christmas Day")


func test_move_is_refused_before_the_finale_and_while_the_harbor_is_closed() -> void:
	var s := _s()
	assert_eq(TownRules.move(s, "harbor"), "early")
	assert_eq(CampaignRules.choose_ending(s, "move"), "early")
	var done := _after_finale()
	_with_harbor(false, func() -> void:
		assert_eq(TownRules.move(done, "harbor"), "closed")
		assert_eq(CampaignRules.choose_ending(done, "move"), "closed"))
	assert_eq(str(done.get("town", "barangay")), "barangay", "nothing moved")
	assert_eq(done.towers.size(), 2, "nothing refunded")
	_with_harbor_open(func() -> void:
		assert_eq(TownRules.move(_s(), "harbor"), "early")
		assert_eq(TownRules.move(_after_finale(), "barangay"), "bad", "only the next town")
		assert_eq(TownRules.move(_after_finale(), "atlantis"), "bad"))


func test_moving_refunds_towers_carries_perks_and_starts_the_town_fresh() -> void:
	_with_harbor_open(func() -> void:
		var s := _after_finale()
		var perks_before := CampaignRules.perks(s)
		var tip_before := CampaignRules.bonus(s, "tip")
		assert_true(perks_before.size() == CampaignRules.CHAPTERS.size())
		assert_eq(CampaignRules.choose_ending(s, "move"), "ok")
		assert_eq(TownRules.id(s), "harbor")
		assert_eq(s.money, 1000 + TowerRules.sell_refund(100) + TowerRules.sell_refund(300))
		assert_eq(s.towers.size(), 0)
		assert_eq(s.branches.size(), 0)
		assert_eq(s.town_day0, 26, "the next day is the harbor's night 1")
		assert_eq(CampaignRules.act(s), 0)
		assert_eq(CampaignRules.current(s), 0)
		assert_eq(CampaignRules.perks(s), perks_before, "every barangay perk comes along")
		assert_almost(CampaignRules.bonus(s, "tip"), tip_before)
		assert_eq(str(s.towns_done.barangay.campaign.ending), "move")
		assert_true(not CampaignRules.ending_due(s), "the harbor's ending is not waiting")
		# The partner's press (or a retry) lands after the move: a duplicate, and nothing moves twice.
		var money: int = s.money
		assert_eq(CampaignRules.choose_ending(s, "move"), "dup")
		assert_eq(s.money, money)
		assert_eq(TownRules.id(s), "harbor"))


func test_harbor_chapters_and_acts_are_its_own() -> void:
	_with_harbor_open(func() -> void:
		var s := _after_finale()
		CampaignRules.choose_ending(s, "move")
		s.day = 26
		assert_eq(CampaignRules.chapters(s), CampaignRules.HARBOR_CHAPTERS)
		assert_eq(CampaignRules.calendar_line(s), "January 13 · Act 1: The pier")
		# Barangay lifetime stats do not finish harbor chapters: they start from zero.
		assert_eq(CampaignRules.check(s).size(), 0)
		assert_true(CampaignRules.hud_line(s).begins_with("Chapter 1: A stall on the pier"))
		# Night 6 is the Jiangshi Elder's; the harbor waves start 10 nights harder.
		s.day = 26 + 5
		assert_eq(CampaignRules.night_kind(s), "boss")
		assert_eq(CampaignRules.night_bosses(s), ["boss_jiangshi"])
		assert_eq(CampaignRules.wave_night(s, TownRules.night(s)), 16)
		# Its gate: the Jiangshi Elder defeated. Until then the nights after are advent nights.
		s.day = 26 + 6
		assert_eq(CampaignRules.night_kind(s), "advent")
		assert_true(CampaignRules.tonight_text(s).contains("the Jiangshi Elder defeated"))
		CampaignRules.observe(s, "kill", {"type": "boss_jiangshi"})
		CampaignRules.advance(s)
		assert_eq(CampaignRules.act(s), 1)
		# The finale: the harbor's own three bosses and siege.
		s.campaign.act = CampaignRules.FINALE
		assert_eq(CampaignRules.night_bosses(s), CampaignRules.HARBOR_BOSSES)
		assert_eq(CampaignRules.tonight_text(s), "Tonight: the Lunar New Year siege"))


func test_staying_then_moving_is_a_duplicate() -> void:
	_with_harbor_open(func() -> void:
		var s := _after_finale()
		assert_eq(CampaignRules.choose_ending(s, "stay"), "ok")
		assert_eq(CampaignRules.choose_ending(s, "move"), "dup")
		assert_eq(TownRules.id(s), "barangay"))


func test_the_last_town_has_nowhere_to_move() -> void:
	var s := {"town": "harbor", "day": 50, "town_day0": 26, "campaign": {"done": 9, "act": CampaignRules.AFTER, "stats": {}}}
	assert_eq(TownRules.next_town(s), "")
	assert_true(not TownRules.can_move(s))
	assert_eq(TownRules.move(s, "harbor"), "closed")
	assert_eq(TownRules.move(s, ""), "closed")
