extends TestCase


func _s() -> Dictionary:
	return {"day": 1, "money": 0, "log": {"served": 0}, "towers": {}, "store_tier": 1, "pets": {}}


func test_chapters_complete_in_order_and_pay() -> void:
	var s := _s()
	assert_eq(CampaignRules.current(s), 0)
	s.log.served = 10
	var done := CampaignRules.check(s)
	assert_eq(done.size(), 1)
	assert_eq(s.money, 100)
	assert_eq(CampaignRules.current(s), 1)
	# Chapter 3 (towers) is met early but waits for chapter 2 (first night).
	s.towers = {"0": {}, "1": {}, "2": {}, "3": {}}
	assert_eq(CampaignRules.check(s).size(), 0)
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	done = CampaignRules.check(s)
	assert_eq(done.size(), 2)
	assert_eq(CampaignRules.current(s), 3)


func test_served_counts_each_day_once() -> void:
	var s := _s()
	s.log.served = 7
	assert_eq(CampaignRules.progress(s, "served"), 7)
	CampaignRules.observe(s, "night_start", {})
	assert_eq(CampaignRules.progress(s, "served"), 7)
	CampaignRules.observe(s, "night_start", {})
	assert_eq(CampaignRules.progress(s, "served"), 7)
	s.day = 2
	s.log.served = 5
	assert_eq(CampaignRules.progress(s, "served"), 12)


func test_events_feed_stats() -> void:
	var s := _s()
	CampaignRules.observe(s, "kill", {"type": "walker"})
	CampaignRules.observe(s, "kill", {"type": "boss_kapre"})
	CampaignRules.observe(s, "result", {"action": "upgrade", "result": "evolved"})
	CampaignRules.observe(s, "result", {"action": "upgrade", "result": "ok"})
	CampaignRules.observe(s, "result", {"action": "chest", "coins": 40})
	CampaignRules.observe(s, "result", {"action": "chest", "coins": 0})
	CampaignRules.observe(s, "dawn", {"destroyed": true})
	assert_eq(CampaignRules.stat(s, "bosses"), 1)
	assert_eq(CampaignRules.stat(s, "evolves"), 1)
	assert_eq(CampaignRules.stat(s, "chests"), 1)
	assert_eq(CampaignRules.stat(s, "nights"), 0)


func test_hud_line_and_completion() -> void:
	var s := _s()
	assert_true(CampaignRules.hud_line(s).begins_with("Chapter 1: Open for business"))
	assert_true(CampaignRules.hud_line(s).ends_with("0/10"))
	CampaignRules.data(s).done = CampaignRules.CHAPTERS.size()
	assert_true(CampaignRules.hud_line(s).begins_with("Campaign complete"))
	assert_eq(CampaignRules.check(s).size(), 0)
	for ch in CampaignRules.CHAPTERS:
		assert_true(CampaignRules.goal_text(ch) != "")
