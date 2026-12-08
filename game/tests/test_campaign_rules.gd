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
	assert_eq(int(s.night.repair_hp), 100, "the dawn line names the HP the bill paid for, not the hit count (0 here)")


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


# --- Calendar and acts (docs/STAGES.md, #35 step 1) ---

func test_night_n_is_december_n() -> void:
	assert_eq(CampaignRules.date_text(1), "December 1")
	assert_eq(CampaignRules.date_text(16), "December 16")
	assert_eq(CampaignRules.date_text(24), "Christmas Eve")
	assert_eq(CampaignRules.date_text(25), "Christmas Day")
	assert_eq(CampaignRules.date_text(31), "December 31")
	assert_eq(CampaignRules.date_text(32), "January 1")
	assert_eq(CampaignRules.date_text(0), "December 1", "a broken day number still reads as a date")


func test_acts_cover_every_chapter_once_and_end_on_ordered_boss_nights() -> void:
	var seen := []
	var last := 0
	for a in CampaignRules.ACTS:
		assert_true(int(a.last) > last, "boss nights in calendar order")
		last = int(a.last)
		for i in a.chapters:
			assert_true(not seen.has(i), "chapter %d in one act only" % i)
			seen.append(i)
	assert_eq(seen.size(), CampaignRules.CHAPTERS.size())
	assert_eq(int(CampaignRules.ACTS[CampaignRules.FINALE].last), 24, "the finale is Christmas Eve")


func test_act_one_boss_night_then_advent_until_the_kapre_lord_falls() -> void:
	var s := _s()
	assert_eq(CampaignRules.act(s), 0)
	assert_eq(CampaignRules.night_kind(s), "normal")
	s.day = 6
	assert_eq(CampaignRules.night_kind(s), "boss")
	assert_true(CampaignRules.tonight_text(s).contains("Kapre Lord"), CampaignRules.tonight_text(s))
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), 0, "the gate is not met: no Kapre Lord defeated")
	s.day = 7
	assert_eq(CampaignRules.night_kind(s), "advent")
	assert_eq(CampaignRules.tonight_text(s), "Advent night: Moving up needs the Kapre Lord defeated")
	CampaignRules.observe(s, "kill", {"type": "boss_kapre"})
	CampaignRules.observe(s, "dawn", {"destroyed": true})
	assert_eq(CampaignRules.act(s), 0, "a lost night does not open the next act")
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), 1)
	assert_eq(CampaignRules.night_kind(s), "normal", "night 7 of act 2 is a plain night")
	assert_eq(CampaignRules.calendar_line(s), "December 7 · Act 2: Moving up")


func test_a_gate_met_early_still_waits_for_the_boss_night() -> void:
	var s := _s()
	CampaignRules.observe(s, "kill", {"type": "boss_kapre"})   # an endless night's rotation brought one early
	s.day = 4
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), 0)


func test_christmas_eve_needs_pureg_and_every_simbang_gabi_chapter() -> void:
	var s := _s()
	CampaignRules.data(s).act = 2
	s.day = 23
	assert_eq(CampaignRules.night_kind(s), "boss")
	s.store_tier = 4
	CampaignRules.data(s).done = 13   # "Open all night" (chapter 14) not finished yet
	assert_true(not CampaignRules.gate_met(s, 2))
	CampaignRules.data(s).done = 14
	assert_true(CampaignRules.gate_met(s, 2))
	s.store_tier = 3
	assert_true(not CampaignRules.gate_met(s, 2), "PureG is required")
	s.day = 24
	assert_eq(CampaignRules.tonight_text(s), "Advent night: Christmas Eve needs PureG and every Simbang Gabi chapter")
	s.store_tier = 4
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), CampaignRules.FINALE)
	assert_eq(CampaignRules.night_kind(s), "finale")
	assert_eq(CampaignRules.calendar_line(s), "Christmas Eve · Finale: Christmas Eve")


func test_simbang_gabi_nights_count_only_in_act_three() -> void:
	var s := _s()
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.stat(s, "simbang"), 0)
	CampaignRules.data(s).act = 2
	s.day = 16
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	CampaignRules.observe(s, "dawn", {"destroyed": true})
	assert_eq(CampaignRules.stat(s, "simbang"), 1)
	assert_eq(CampaignRules.CHAPTERS[12].goal, "simbang")


func test_an_old_save_past_several_boss_nights_catches_up_at_once() -> void:
	var s := _s()
	s.day = 20
	s.store_tier = 3
	CampaignRules.observe(s, "kill", {"type": "boss_kapre"})
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), 2)
	assert_eq(CampaignRules.night_kind(s), "normal", "day 20 is inside Simbang Gabi")


func test_unknown_gate_and_act_fail_closed() -> void:
	var s := _s()
	assert_true(not CampaignRules.gate_met(s, -1))
	assert_true(not CampaignRules.gate_met(s, 99))
	assert_true(not CampaignRules.gate_met(s, CampaignRules.FINALE), "the finale has no gate")
	CampaignRules.data(s).act = 42
	assert_eq(CampaignRules.act(s), CampaignRules.AFTER)
	CampaignRules.data(s).act = -3
	assert_eq(CampaignRules.act(s), 0)


func test_hud_line_puts_tonight_on_top() -> void:
	var s := _s()
	assert_true(not CampaignRules.hud_line(s).contains("\n"), "a plain night is one line")
	s.day = 6
	var lines := CampaignRules.hud_line(s).split("\n")
	assert_eq(lines.size(), 2)
	assert_true(lines[1].begins_with("Chapter 1:"))


# --- The finale and the advent rule (#35 step 3) ---

func test_advent_nights_hold_their_boss_night_difficulty() -> void:
	var s := _s()
	assert_eq(CampaignRules.wave_night(s, 3), 3)
	assert_eq(CampaignRules.wave_night(s, 6), 6)
	assert_eq(CampaignRules.wave_night(s, 11), 6, "act 1 not passed: night 11 plays like night 6")
	CampaignRules.data(s).act = 2
	assert_eq(CampaignRules.wave_night(s, 20), 20)
	assert_eq(CampaignRules.wave_night(s, 27), 23)
	CampaignRules.data(s).act = CampaignRules.FINALE
	assert_eq(CampaignRules.wave_night(s, 30), 24, "the siege is always Christmas Eve's")
	CampaignRules.data(s).act = CampaignRules.AFTER
	assert_eq(CampaignRules.wave_night(s, 30), 30, "after the finale the endless nights grow again")


func test_boss_and_advent_nights_bring_the_acts_boss_and_the_siege_all_three() -> void:
	var s := _s()
	assert_eq(CampaignRules.night_bosses(s), [])
	s.day = 15
	CampaignRules.data(s).act = 1
	assert_eq(CampaignRules.night_bosses(s), ["boss_aswang"])
	s.day = 17
	assert_eq(CampaignRules.night_bosses(s), ["boss_aswang"], "advent night")
	CampaignRules.data(s).act = CampaignRules.FINALE
	assert_eq(CampaignRules.night_bosses(s), CampaignRules.FINALE_BOSSES)
	CampaignRules.night_bosses(s).clear()
	assert_eq(CampaignRules.FINALE_BOSSES.size(), 3, "callers get a copy")


func test_surviving_the_siege_completes_forever_partners_and_opens_the_endless_nights() -> void:
	var s := _s()
	CampaignRules.data(s).act = CampaignRules.FINALE
	CampaignRules.data(s).done = CampaignRules.CHAPTERS.size() - 1
	s.day = 24
	assert_eq(CampaignRules.night_kind(s), "finale")
	CampaignRules.observe(s, "dawn", {"destroyed": true})
	assert_eq(CampaignRules.act(s), CampaignRules.FINALE, "a lost siege is fought again")
	assert_eq(CampaignRules.check(s).size(), 0)
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.act(s), CampaignRules.AFTER)
	var done := CampaignRules.check(s)
	assert_eq(done.size(), 1)
	assert_eq(done[0].title, "Forever partners")
	assert_eq(CampaignRules.night_kind(s), "normal")
	assert_eq(CampaignRules.tonight_text(s), "")
	s.day = 26
	assert_eq(CampaignRules.calendar_line(s), "December 26 · The barangay")
	CampaignRules.observe(s, "dawn", {"destroyed": false})
	assert_eq(CampaignRules.stat(s, "finale"), 1, "the endless nights are not sieges")


# --- The ending and the choice (#35 step 4) ---

func test_the_ending_waits_for_the_siege_and_the_first_choice_stands() -> void:
	var s := _s()
	assert_true(not CampaignRules.ending_due(s))
	assert_eq(CampaignRules.choose_ending(s, "stay"), "early", "no choosing before the finale is won")
	CampaignRules.data(s).act = CampaignRules.AFTER
	assert_true(CampaignRules.ending_due(s))
	var was: bool = TownRules.open.harbor
	TownRules.open.harbor = false
	assert_eq(CampaignRules.choose_ending(s, "move"), "closed", "the next town is not open yet")
	TownRules.open.harbor = was
	assert_eq(CampaignRules.choose_ending(s, "leave"), "bad")
	assert_eq(CampaignRules.choose_ending(s, ""), "bad")
	assert_true(CampaignRules.ending_due(s), "a refused choice changes nothing")
	# Double fire: both partners press Stay, or one press is retried.
	assert_eq(CampaignRules.choose_ending(s, "stay"), "ok")
	assert_eq(CampaignRules.choose_ending(s, "stay"), "dup")
	assert_eq(CampaignRules.choose_ending(s, "move"), "dup")
	assert_eq(str(CampaignRules.data(s).ending), "stay")
	assert_true(not CampaignRules.ending_due(s))


func test_the_boss_nights_when_every_gate_is_met_on_time() -> void:
	assert_eq(CampaignRules.bosses_on_time(6), ["boss_kapre"])
	assert_eq(CampaignRules.bosses_on_time(15), ["boss_aswang"])
	assert_eq(CampaignRules.bosses_on_time(23), ["boss"])
	assert_eq(CampaignRules.bosses_on_time(24), CampaignRules.FINALE_BOSSES)
	assert_eq(CampaignRules.bosses_on_time(2), [])
	CampaignRules.bosses_on_time(24).clear()
	assert_eq(CampaignRules.bosses_on_time(24).size(), 3, "a copy, never the constant")


func test_the_nights_grow_from_four_waves_to_sitans_ten() -> void:
	for n in range(1, 6):
		assert_eq(CampaignRules.waves_of(n), 4, "night %d" % n)
	assert_eq(CampaignRules.waves_of(15), 7, "the breakpoint")
	assert_eq(CampaignRules.waves_of(23), 9, "the eve")
	for n in range(1, 24):
		assert_true(CampaignRules.waves_of(n) <= CampaignRules.waves_of(n + 1), "night %d is never longer than the next" % n)
		assert_true(CampaignRules.waves_of(n) < 10, "only Sitan's night has ten")
	assert_eq(CampaignRules.waves_of(24), 10)
	assert_eq(CampaignRules.waves_of(25), 8, "the endless nights")


func test_tonights_waves_follow_the_act() -> void:
	var s := _s()
	s.day = 1
	assert_eq(CampaignRules.wave_count(s), 4)
	s.day = 11   # the first act is still held at its boss night (advent): that night's waves
	assert_eq(CampaignRules.act(s), 0)
	assert_eq(CampaignRules.wave_count(s), CampaignRules.waves_of(6))
	CampaignRules.data(s).act = CampaignRules.FINALE
	s.day = 24
	assert_eq(CampaignRules.wave_count(s), 10, "Sitan's night")
	CampaignRules.data(s).act = CampaignRules.AFTER
	s.day = 30
	assert_eq(CampaignRules.wave_count(s), 8)


func test_a_later_town_never_has_a_four_wave_night_and_no_ten_without_a_final_boss() -> void:
	var s := _s()
	s.town = "harbor"
	assert_eq(TownRules.id(s), "harbor")
	assert_eq(CampaignRules.wave_count(s), CampaignRules.LATER_TOWN_WAVES)
	CampaignRules.data(s).act = CampaignRules.FINALE
	assert_eq(CampaignRules.wave_count(s) == 10, FinalBossRules.boss_for(s) != "")
