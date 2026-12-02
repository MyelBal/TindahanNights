extends TestCase


func _s() -> Dictionary:
	return {"day": 1, "money": 0, "log": {"served": 0}, "towers": {}, "store_tier": 1, "pets": {},
		"night": {"destroyed": false}}


func _dawn(s: Dictionary, destroyed := false) -> String:
	s.night = {"destroyed": destroyed}
	OmenRules.at_dawn(s)
	return str(s.night.get("omen", ""))


func _line(id: String) -> String:
	for o in OmenRules.OMENS.boss_sitan:
		if o.id == id:
			return str(o.text)
	return "?"


func test_the_first_survived_night_brings_the_first_line_once() -> void:
	var s := _s()
	assert_eq(_dawn(s), _line("first"))
	assert_eq(_dawn(s), "", "never twice, and the next line waits for the Kapre Lord")


func test_a_wrecked_night_brings_no_line() -> void:
	var s := _s()
	assert_eq(_dawn(s, true), "")
	assert_eq(_dawn(s), _line("first"), "it waits for a survived dawn")


func test_each_act_boss_brings_its_line_in_order() -> void:
	var s := _s()
	_dawn(s)
	CampaignRules.add_stat(s, "k_boss_kapre")
	assert_eq(_dawn(s), _line("kapre"))
	CampaignRules.add_stat(s, "k_boss_aswang")
	assert_eq(_dawn(s), _line("aswang"))
	CampaignRules.add_stat(s, "k_boss")
	assert_eq(_dawn(s), _line("king"))
	assert_eq(_dawn(s), "", "all four said")
	assert_eq(CampaignRules.data(s).omens, ["first", "kapre", "aswang", "king"])


func test_an_old_save_past_every_boss_hears_them_one_dawn_at_a_time() -> void:
	var s := _s()
	for b in ["k_boss_kapre", "k_boss_aswang", "k_boss"]:
		CampaignRules.add_stat(s, b)
	var heard := []
	for i in 6:
		heard.append(_dawn(s))
	assert_eq(heard, [_line("first"), _line("kapre"), _line("aswang"), _line("king"), "", ""])


func test_a_later_boss_does_not_skip_an_earlier_line() -> void:
	var s := _s()
	_dawn(s)
	CampaignRules.add_stat(s, "k_boss_aswang")   # the Kapre Lord not beaten yet
	assert_eq(_dawn(s), "")


func test_no_lines_on_the_finale_or_after_it() -> void:
	var s := _s()
	CampaignRules.data(s).act = CampaignRules.FINALE
	assert_eq(_dawn(s), "", "his entrance speaks for itself on the siege")
	CampaignRules.data(s).act = CampaignRules.AFTER
	assert_eq(_dawn(s), "")


func test_a_town_without_a_final_boss_has_no_voice() -> void:
	var s := _s()
	s.town = "harbor"
	assert_eq(_dawn(s), "")


func test_a_new_night_clears_the_last_line() -> void:
	var s := _s()
	assert_eq(_dawn(s), _line("first"))
	StoreRules.night_start(s, 10)
	assert_eq(str(s.night.get("omen", "")), "", "the dawn screen only shows it at its own dawn")
