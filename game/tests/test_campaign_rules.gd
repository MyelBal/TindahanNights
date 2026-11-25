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


func test_every_chapter_has_a_perk_that_changes_a_rule() -> void:
	var kinds := ["pace", "store_hp", "bounty", "chest", "boss_dmg", "repair", "patience", "crate", "branch", "tip", "shelf", "wages"]
	for ch in CampaignRules.CHAPTERS:
		assert_true(CampaignRules.PERKS.has(ch.perk), str(ch.title))
		assert_true(kinds.has(CampaignRules.PERKS[ch.perk].kind), str(ch.perk))


func test_finished_chapters_grant_their_perks_for_good() -> void:
	var s := StoreRules.new_game()
	s.money = 5000
	var hp0 := StoreRules.store_hp_max(s)
	var crate0 := StoreRules.crate_cost(s, "kape")
	var shelf0 := StoreTiers.shelf_max(s)
	assert_true(CampaignRules.perks(s).is_empty())
	CampaignRules.data(s).done = 2   # Open for business, The first night
	assert_eq(CampaignRules.perks(s), ["word_of_mouth", "night_watch"])
	assert_eq(StoreRules.store_hp_max(s), hp0 + 40, "Night watch")
	assert_almost(CampaignRules.bonus(s, "pace"), 0.05, 0.0001)
	CampaignRules.data(s).done = CampaignRules.CHAPTERS.size()
	assert_eq(StoreRules.store_hp_max(s), hp0 + 100, "Night watch + Stronger together")
	assert_almost(CampaignRules.bonus(s, "bounty"), 0.25, 0.0001, "Sharp eyes + Night market")
	assert_eq(StoreRules.crate_cost(s, "kape"), int(round(crate0 * 0.9)), "Supplier deal")
	assert_eq(StoreTiers.shelf_max(s), shelf0 + 4, "Barangay pride")
	assert_eq(StaffRules.wage(s, "tindera"), int(round(int(StaffRules.STAFF.tindera.wage) * 0.8)), "Good boss")
	s.night = {"kills": 0, "bounty": 0, "by_type": {}, "damage": 0, "destroyed": false, "repair": 0}
	var before := int(s.money)
	var coins := StoreRules.night_kill(s, "walker")
	assert_eq(coins, int(round(StoreRules.BOUNTY.get("walker", 5) * PetRules.bounty_mult(s) * 1.25)))
	assert_eq(int(s.money), before + coins)
	s.store_hp = StoreRules.store_hp_max(s) - 100
	before = int(s.money)
	StoreRules.night_end(s)
	assert_eq(before - int(s.money), int(round(100 * StoreRules.REPAIR_PER_HP * 0.75)), "Spare parts")


func test_chapter_done_event_names_the_perk() -> void:
	var s := StoreRules.new_game()
	s.campaign = {"done": 0, "stats": {"served": 10}}
	var out := CampaignRules.check(s)
	assert_eq(out[0].perk, "Word of mouth")
	assert_eq(out[0].perk_text, "Customers come 5% more often")


func test_a_store_hp_perk_is_granted_at_once_not_billed_as_a_repair() -> void:
	var s := StoreRules.new_game()
	s.campaign = {"done": 1, "stats": {"nights": 1}}   # The first night: Night watch +40
	var hp := int(s.store_hp)
	CampaignRules.check(s)
	assert_eq(CampaignRules.current(s), 2)
	assert_eq(int(s.store_hp), hp + 40)
	assert_eq(int(s.store_hp), StoreRules.store_hp_max(s), "full: nothing to repair")


func test_perk_summary_sums_each_kind_once() -> void:
	var s := StoreRules.new_game()
	assert_true(CampaignRules.perk_summary(s).is_empty())
	CampaignRules.data(s).done = 2
	assert_eq(CampaignRules.perk_summary(s), ["+5% customers", "+40 store HP"])
	CampaignRules.data(s).done = CampaignRules.CHAPTERS.size()
	var all := CampaignRules.perk_summary(s)
	assert_true(all.has("+100 store HP"), str(all))
	assert_true(all.has("+25% bounty"), str(all))
	assert_true(all.has("+₱5 a tip"), str(all))
	assert_eq(all.size(), CampaignRules.SUMMARY.size(), "every kind is in effect once all chapters are done")
	for kind in CampaignRules.PERKS.values().map(func(p: Dictionary) -> String: return p.kind):
		assert_true(CampaignRules.SUMMARY.any(func(r: Array) -> bool: return r[0] == kind), "%s has a summary line" % kind)
