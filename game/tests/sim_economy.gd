extends SceneTree
## Economy simulation (round 6, docs/STRATEGY.md): plays the campaign's days on the real rule functions
## (StoreRules day loop, WindowLines windows, restock plan, StoreTiers upgrade, WaveDirector night queues and
## StoreRules.night_kill bounties) with two serving bots, and prints money per day and the day each tier was
## bought. Not part of the test suite (its name does not start with test_); it takes about a minute.
##   godot --headless --path game -s res://tests/sim_economy.gd [-- --skill=efficient|average --seed=N]
##
## The bots: each player serves their own window (or both at the main one before Dale). Every action (take an
## item, hand over, take payment, restock a shelf from the bodega) costs ACT seconds of that player's time;
## an "average" player is slower and makes change mistakes. What the sim leaves out (so the real game earns a
## little more): chapter rewards, branches, pet bonuses, tips beyond StoreRules', forest coins. What it charges
## as a flat share instead of playing it: towers and repairs (defense_share of the night's bounty), and guns,
## armor, skills, pets and vehicles (gear_share of the day's profit, what a couple puts into getting stronger).

const DAYS := 24              # the finale is night 24 (CampaignRules.ACTS: Christmas Eve, last 24)
const DT := 0.1
const SKILL := {
	"efficient": {"act": 0.8, "change_err": 0.02, "wallet_err": 0.02, "defense_share": 0.35, "gear_share": 0.25, "reserve": 400},
	"average": {"act": 1.6, "change_err": 0.10, "wallet_err": 0.10, "defense_share": 0.55, "gear_share": 0.35, "reserve": 600},
}

var _rng := RandomNumberGenerator.new()
var _busy := {}   # window -> seconds the player serving it is still busy


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var skills: Array = [str(args.skill)] if args.has("skill") else ["efficient", "average"]
	for skill in skills:
		_run(skill, int(args.get("seed", "7")))
	quit()


func _run(skill: String, seed: int) -> void:
	var k: Dictionary = SKILL[skill]
	_rng.seed = seed
	var s := StoreRules.new_game()
	s.peers = [1, 2]
	StoreRules.start_day(s)
	var waves = load("res://scripts/wave_director.gd").new()
	waves.calendar = true   # the December calendar decides the bosses (every gate met on time)
	var bought := {}
	print("SIM %s (seed %d)" % [skill, seed])
	print("SIM day tier money_start day_net night_bounty defense restock money_end rep (gear spending is taken off money_end)")
	for day in range(1, DAYS + 1):
		var m0 := int(s.money)
		_play_day(s, k)
		var day_net := int(s.money) - m0
		var lg: Dictionary = s.log
		var day_rep := int(s.rep)
		# Summary: restock what sold (the closing screen's suggestion), then move up a tier when there is
		# money for it and a reserve for tomorrow's stock.
		var plan := StoreRules.restock_plan(s)
		var restock := StoreRules.bulk_cost(s, plan)
		if restock > 0 and restock <= int(s.money):
			StoreRules.bulk_order(s, "sim%d" % day, plan)
		else:
			restock = 0
		var nt := StoreTiers.next_tier(s)
		if not nt.is_empty() and not nt.get("soon", false) and int(s.money) >= int(nt.cost) + int(k.reserve):
			if StoreTiers.upgrade(s) == "ok":
				bought[s.store_tier] = day
		# Night: every creature of the real spawn queue killed (a defended night), bounty paid by night_kill.
		StoreRules.night_start(s, waves.total_for(day))
		s.night.pay = waves.pay(waves.total_for(day))
		var bounty := 0
		waves.must_bosses = CampaignRules.bosses_on_time(day)
		for spawn in waves.build_spawn_queue(day, 2, seed + day):
			bounty += StoreRules.night_kill(s, str(spawn.type))
		var defense := int(round(bounty * float(k.defense_share)))
		s.money = maxi(0, int(s.money) - defense)
		var gear := maxi(0, int(round((day_net - restock + bounty - defense) * float(k.gear_share))))
		s.money = maxi(0, int(s.money) - gear)
		StoreRules.night_end(s)
		print("SIM %2d %d %6d %6d %6d %6d %6d %6d %3d | served %d angry %d caught %d lost_change %d lost_fake %d utang %d rep_day_end %d revealed %d shooed %d" % [
			day, int(s.store_tier), m0, day_net, bounty, defense, restock, int(s.money), int(s.rep), int(lg.served),
			int(lg.angry), int(lg.caught), int(lg.lost_change), int(lg.lost_fake), int(lg.utang), day_rep, int(lg.get("revealed", 0)), int(lg.get("shooed", 0))])
		if day < DAYS:
			StoreRules.next_day(s)
	waves.free()
	var tiers := PackedStringArray()
	for t in range(2, StoreTiers.TIERS.size() + 1):
		tiers.append("%s day %s" % [StoreTiers.TIERS[t - 1].name, str(bought.get(t, "-"))])
	print("SIM %s tiers: %s" % [skill, ", ".join(tiers)])


func _play_day(s: Dictionary, k: Dictionary) -> void:
	_busy.clear()
	var guard := 0
	while s.phase == "day" and guard < 200000:
		guard += 1
		StoreRules.tick(s, DT, _rng)
		var windows: Array = WindowLines.plan(s).keys()
		if windows.size() < 2:
			windows = [0, 0]   # before Dale both serve the main window (one serves, one restocks)
		for i in windows.size():
			var w := int(windows[i])
			var slot := "%d:%d" % [w, i]
			_busy[slot] = float(_busy.get(slot, 0.0)) - DT
			if _busy[slot] > 0.0:
				continue
			if _act(s, w, k, i + 1):
				_busy[slot] = float(k.act) * _rng.randf_range(0.8, 1.2)


## One action at window w for player `peer`, as the storebot does it. Returns whether it did something.
func _act(s: Dictionary, w: int, k: Dictionary, peer: int) -> bool:
	return WindowLines.as_window(s, w, func() -> Variant:
		var c := StoreRules.front(s)
		if bool(s.get("shutter", false)) and (c.is_empty() or not c.get("disguised", false)):
			StoreRules.toggle_shutter(s)
			return true
		if c.is_empty():
			return false
		if c.get("disguised", false):
			if not bool(s.get("shutter", false)):
				StoreRules.toggle_shutter(s)
			return true
		if c.state == "waiting":
			if not StoreRules.missing(s, c).is_empty():
				StoreRules.apologize(s)   # sold out: say sorry rather than hand over a short order
				return true
			for pid in s.tray:   # an extra item on the tray (two players at one window) goes back first
				if int(s.tray[pid]) > int(c.order.get(pid, 0)):
					StoreRules.return_item(s, pid)
					return true
			for pid in c.order:
				if int(s.tray.get(pid, 0)) < int(c.order[pid]):
					if int(s.shelf.get(pid, 0)) == 0:
						StoreRules.grab_crate(s, peer, pid)
						StoreRules.stock_shelf(s, peer, pid)
						return true
					StoreRules.take_item(s, pid)
					return true
			StoreRules.handover(s, peer)
			return true
		if c.state == "paying":
			match str(c.pay):
				"cash":
					var change := int(c.paid) - int(c.total)
					if _rng.randf() < float(k.change_err):
						change += 5
					StoreRules.resolve_cash(s, change)
				"ewallet":
					var legit := Receipts.is_legit(c.receipt, int(c.total), s.date)
					StoreRules.resolve_ewallet(s, legit if _rng.randf() >= float(k.wallet_err) else not legit)
				_:
					StoreRules.resolve_utang(s, true)
			return true
		return false)
