extends LiveCase
## The special nights end by themselves: the Bakunawa (killed, escaped, still flying when the store falls), the
## finale (lost, and won by felling the final boss) and five waves of the Endless Siege. gd.sh tests GAME soak_special


## Night 3 with the serpent called 5 s after the first wave. `mode`: "" , "win" (BakunawaEvent's own test kill) or
## "tough" (too much health to be killed, so it has to leave).
func _serpent(mode: String, money: int, shoot: bool) -> String:
	await open_night(3, money, shoot, money > 0)
	var bak: Node = world._night.bakunawa
	bak._flag_left = 5.0
	bak._test = mode
	var on_start := func(name: String, _data: Dictionary) -> void:
		if name != "bakunawa_start":
			return
		bak._flag_armed = false   # the flag stays armed after dawn and would call a second serpent
		if mode == "tough":
			bak._z.health.max_hp = 100000000
			bak._z.health.hp = 100000000
	gs.event.connect(on_start)
	var how: String = await play_night("bakunawa %s money=%d" % [mode, money])
	gs.event.disconnect(on_start)
	print("SOAK   serpent stage '%s', started %s, ended-event %s" % [BakunawaRules.stage(gs.s), heard.has("bakunawa_start"), heard.has("bakunawa_end")])
	return how


func test_bakunawa_killed() -> void:
	var how: String = await _serpent("win", 20000, true)
	assert_true(how != "STUCK")
	assert_eq(BakunawaRules.stage(gs.s), "won")
	await close_world()


func test_bakunawa_gets_away() -> void:
	var how: String = await _serpent("tough", 20000, false)
	assert_true(how != "STUCK")
	assert_eq(BakunawaRules.stage(gs.s), "gone")
	await close_world()


func test_store_falls_while_the_serpent_flies() -> void:
	var how: String = await _serpent("", 0, false)
	assert_eq(how, "store_fell")
	assert_true(BakunawaRules.stage(gs.s) not in BakunawaRules.LIVE, BakunawaRules.stage(gs.s))
	await close_world()


## The finale of a short campaign: act FINALE on night 3, the real waves, then the final boss. With `fell`,
## he takes a killing blow 10 s after he wakes.
func _finale(fell: bool) -> String:
	await open_night(3, 60000, true)
	CampaignRules.data(gs.s)["act"] = CampaignRules.FINALE
	world._night.start(TownRules.night(gs.s), 1)   # again: the director reads the act when the night starts
	var kill := Callable()
	if fell:
		kill = func(name: String, _data: Dictionary) -> void:
			if name == "final_awake":
				tree.create_timer(10.0).timeout.connect(func() -> void:
					var boss: Node = world._night._final
					if is_instance_valid(boss):
						boss.apply_hit(100000000, 1, boss.global_position))
		gs.event.connect(kill)
	var how: String = await play_night("finale fell=%s" % fell)
	if fell:
		gs.event.disconnect(kill)
	print("SOAK   final boss summoned %s, awake %s, down %s" % [heard.has("final_boss"), heard.has("final_awake"), heard.has("final_down")])
	return how


func test_finale_ends_with_towers_alone_against_him() -> void:
	var how: String = await _finale(false)
	assert_true(how != "STUCK")
	assert_true(heard.has("final_boss"), "he was summoned")
	await close_world()


func test_finale_ends_when_he_falls() -> void:
	var how: String = await _finale(true)
	assert_true(how != "STUCK")
	assert_true(heard.has("final_down"), "he fell")
	await close_world()


func test_five_siege_waves_and_the_end_screen() -> void:
	await open_world(true)
	gs.s.money = 6000
	world.get("_me").bot = true
	world._args["storebot"] = ""
	world._args["autopay"] = ""
	world._args["hold-dawn"] = ""
	var how: String = await play_night("siege to wave 6", func() -> bool: return int(gs.s.night.get("wave", 0)) >= 6)
	assert_true(how != "STUCK", "wave 6 never came")
	if str(gs.s.phase) == "night":   # still standing: let the store go and the end screen must come
		world.get("_me").bot = false
		gs.s.store_hp = 1
		how = await play_night("siege, the store let go")
	assert_eq(how, "store_fell")
	assert_eq(str(gs.s.phase), "dawn")
	await frames(30)
	assert_true(not world.find_children("*", "SiegeOver", true, false).is_empty(), "the end screen is up")
	await close_world()
