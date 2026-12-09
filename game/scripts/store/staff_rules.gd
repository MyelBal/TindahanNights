class_name StaffRules
extends RefCounted
## Hired help. The tindera serves customers you leave waiting: she claims the order, walks to each shelf,
## picks the items one by one into her own basket, walks to the window and takes the payment. She never
## touches an order while a player is working (tray not empty or a store action in the last few seconds),
## and a claimed order cannot be handed over by a player. The restocker refills low shelves.
## Hiring costs a fee; wages are paid every morning (staff leave if you can't pay).

const STAFF := {
	"tindera": {"name": "Ate Lorna", "role": "Tindera", "hire": 300, "wage": 80,
		"desc": "Serves customers you leave waiting. Usually spots fake receipts."},
	"restocker": {"name": "Kuya Ramon", "role": "Restocker", "hire": 200, "wage": 60,
		"desc": "Refills low shelves from the bodega."},
	"manager": {"name": "Ma'am Cora", "role": "Manager", "hire": 600, "wage": 120,
		"desc": "Keeps the staff moving faster and orders stock every morning."},
	# A grown store's extra windows (WindowLines) and a second restocker (StoreLayout.restockers).
	"tindera2": {"name": "Ate Bing", "role": "Tindera, window 2", "hire": 450, "wage": 90, "window": 1,
		"desc": "Opens the second window and serves its line on her own."},
	"restocker2": {"name": "Kuya Jun", "role": "Restocker", "hire": 300, "wage": 70, "restocker": 2,
		"desc": "A second pair of hands: refills a different shelf than Kuya Ramon."},
	"tindera3": {"name": "Ate Mila", "role": "Tindera, window 3", "hire": 500, "wage": 95, "window": 2,
		"desc": "Opens the third window and serves its line on her own."},
	"tindera4": {"name": "Ate Rose", "role": "Tindera, window 4", "hire": 550, "wage": 100, "window": 3,
		"desc": "Opens the fourth window and serves its line on her own."},
	"tindera5": {"name": "Ate Joy", "role": "Tindera, window 5", "hire": 600, "wage": 105, "window": 4,
		"desc": "Opens the fifth window and serves its line on her own."},
	"tindera6": {"name": "Ate Nena", "role": "Tindera, window 6", "hire": 650, "wage": 110, "window": 5,
		"desc": "Opens the sixth window and serves its line on her own."},
	"tindera7": {"name": "Ate Weng", "role": "Tindera, window 7", "hire": 700, "wage": 115, "window": 6,
		"desc": "Opens the seventh window and serves its line on her own."},
	"tindera8": {"name": "Ate Tess", "role": "Tindera, window 8", "hire": 750, "wage": 120, "window": 7,
		"desc": "Opens the eighth window and serves its line on her own."},
}
const ORDER := ["tindera", "restocker", "manager", "tindera2", "restocker2", "tindera3", "tindera4", "tindera5",
	"tindera6", "tindera7", "tindera8"]
## Uniform per store tier (the sari-sari store has none: everyone in their own clothes). Parody brands, in
## their brand colors: Dale purple, Osev red, PureG green, SN Save No navy and yellow. [shirt, trim/collar, pants].
const UNIFORM := {
	2: [Color("8a2c9c"), Color("f4f4f4"), Color("2b2433")],
	3: [Color("d8352f"), Color("ffd166"), Color("2b2b30")],
	4: [Color("2f9e3a"), Color("f7d117"), Color("24332a")],
	5: [Color("1c2a8c"), Color("ffd200"), Color("2b2b30")],
}
## What each kind of worker does, for the staff screen: [icon, title, line]. The icons are line art
## (UiKit.IconRect kinds "lift", "shelf", "serve", "cash", "eye", "clipboard", "speed", "window").
const SKILLS := {
	"cashier": [["serve", "Picks the orders", "Walks the shelves with a basket and picks every item."],
		["cash", "Takes the payment", "Cash, e-wallet and utang. Catches most fake receipts."]],
	"main": [["eye", "Watches for aswang", "Studies whoever reaches the window and warns you of an aswang. Better each time."]],
	"window": [["window", "Runs her own window", "Opens a window with its own line and serves it alone."]],
	"restocker": [["lift", "Carries the boxes", "Walks to the bodega and brings a box back."],
		["shelf", "Refills the shelves", "Empty shelves first, then what the line has ordered."]],
	"manager": [["clipboard", "Orders the stock", "Buys crates every morning and keeps ₱300 aside."],
		["speed", "Keeps everyone moving", "Every worker goes 35% faster while she is in."]],
}


## The position on a worker's name tag and over their head (the store calls them by their job).
static func position(who: String) -> String:
	if who == "manager":
		return "Store Manager"
	if who.begins_with("restocker"):
		return "Restocker"
	var info: Dictionary = STAFF.get(who, {})
	return "Cashier, window %d" % (int(info.window) + 1) if info.has("window") else "Cashier"


## The skills shown for `who` on the staff screen.
static func skills(who: String) -> Array:
	if who == "manager":
		return SKILLS.manager
	if who.begins_with("restocker"):
		return SKILLS.restocker
	var out: Array = (SKILLS.cashier as Array).duplicate()
	out.append_array(SKILLS.window if STAFF.get(who, {}).has("window") else SKILLS.main)
	return out


## The uniform colors at `tier`, or [] in the sari-sari store (own clothes).
static func uniform(tier: int) -> Array:
	return UNIFORM.get(clampi(tier, 1, 5), [])


## How `who` is dressed at `tier`: their own clothes in the sari-sari store, the brand's uniform (polo with
## a collar and a name badge) from Dale up. The manager's is a shade darker with a white collar.
static func look(who: String, tier: int) -> Dictionary:
	var lk := CharacterBuilder.random_look({"tindera": 777, "restocker": 4242, "manager": 909, "tindera2": 313,
		"tindera3": 525, "tindera4": 646, "tindera5": 1717, "tindera6": 2626, "tindera7": 3535, "tindera8": 4848,
		"restocker2": 8080}.get(who, 1))
	lk.skirt = not who.begins_with("restocker")
	lk.long_hair = not who.begins_with("restocker")
	var u := StaffRules.uniform(tier)
	if u.is_empty():
		lk.skirt = false   # own clothes: a plain shirt and trousers
		return lk
	lk.shirt = (u[0] as Color).darkened(0.3) if who == "manager" else u[0]
	lk.trim = Color("f4f4f4") if who == "manager" else u[1]
	lk.accent = u[1]
	lk.pants = u[2]
	lk.skirt = false
	lk.uniform = true
	return lk


## Hired, not on a day off, and the store has room for them (their window or second restocker spot).
static func working(s: Dictionary, who: String) -> bool:
	return bool(s.get("staff", {}).get(who, false)) and not day_off(s, who) and available(s, who)


static func day_off(s: Dictionary, who: String) -> bool:
	return bool(s.get("staff_off", {}).get(who, false))


## Send a hired worker home for a day off (no work, no wage) or bring them back. Returns the new state.
static func set_day_off(s: Dictionary, who: String, off: bool) -> bool:
	if not bool(s.get("staff", {}).get(who, false)):
		return false
	if not s.has("staff_off"):
		s["staff_off"] = {}
	if off:
		s.staff_off[who] = true
	else:
		s.staff_off.erase(who)
	return day_off(s, who)


## Can `who` be hired in this store? Extra tinderas need their window, a second restocker a big store.
static func available(s: Dictionary, who: String) -> bool:
	var info: Dictionary = STAFF.get(who, {})
	var tier := int(s.get("store_tier", 1))
	if info.has("window"):
		return StoreLayout.windows(tier) > int(info.window)
	if info.has("restocker"):
		return StoreLayout.restockers(tier) >= int(info.restocker)
	return not info.is_empty()


## The first store tier where `who` can be hired.
static func needs_tier(who: String) -> int:
	for t in range(1, 6):
		if available({"store_tier": t}, who):
			return t
	return 99
## With a manager the tindera and restocker work this much faster.
const MANAGER_SPEED := 1.35
## Money the manager never spends on her morning order.
const MANAGER_RESERVE := 300


static func speed(s: Dictionary) -> float:
	return MANAGER_SPEED if working(s, "manager") else 1.0


## The manager's morning order: crates for every product whose bodega and shelf together hold less than a
## full shelf at this tier, as long as the money stays above MANAGER_RESERVE. Returns what she spent.
static func manager_order(s: Dictionary) -> int:
	if not working(s, "manager"):
		return 0
	var spent := 0
	for pid in Catalog.unlocked(int(s.day), int(s.get("store_tier", 1))):
		var guard := 0
		while int(s.bodega.get(pid, 0)) + int(s.shelf.get(pid, 0)) < StoreTiers.shelf_max(s) and guard < 10:
			guard += 1
			var cost: int = StoreRules.crate_cost(s, pid)
			if int(s.money) - cost < MANAGER_RESERVE:
				break
			if not StoreRules.buy_crates(s, pid, 1):
				break
			spent += cost
	return spent
## The restocker's trip: seconds to reach the bodega, then seconds to carry the box to the shelf.
const RESTOCK_FETCH := 2.4
const RESTOCK_CARRY := 2.6


## What the restocker should fetch next, or "": only a shelf that is EMPTY, or that holds fewer than the
## customers in line have ordered (the front customer first), and only if the bodega has some.
static func restock_pick(s: Dictionary, skip := "") -> String:
	var shelf: Dictionary = s.get("shelf", {})
	var bodega: Dictionary = s.get("bodega", {})
	var demand := {}
	var front := {}
	var lines: Array = [s.get("queue", [])]
	for key in s.get("lines", {}):
		lines.append(s.lines[key])
	for queue: Array in lines:
		for i in queue.size():
			var c: Dictionary = queue[i]
			if c.get("disguised", false):
				continue
			for pid in c.get("order", {}):
				demand[pid] = int(demand.get(pid, 0)) + int(c.order[pid])
				if i == 0:
					front[pid] = int(front.get(pid, 0)) + int(c.order[pid])
	for want in [front, demand]:
		for pid in want:
			if pid != skip and int(shelf.get(pid, 0)) < int(want[pid]) and int(bodega.get(pid, 0)) > 0:
				return str(pid)
	for pid in Catalog.unlocked(int(s.get("day", 1)), int(s.get("store_tier", 1))):
		if pid != skip and int(shelf.get(pid, 0)) <= 0 and int(bodega.get(pid, 0)) > 0:
			return pid
	return ""


## Where the restocker is headed and whether he carries a box: {"goal": "bodega" | pid | "", "carry": bool}.
static func restocker_goal(s: Dictionary, key := "restock_job") -> Dictionary:
	var rj: Dictionary = s.get(key, {})
	if rj.is_empty():
		return {"goal": "", "carry": false}
	if float(rj.t) < RESTOCK_FETCH:
		return {"goal": "bodega", "carry": false}
	return {"goal": str(rj.pid), "carry": true}
const SERVE_AFTER := 2.0   # seconds a customer waits at the window before she steps in
const RESTOCK_EVERY := 3.0   # how often the restocker checks the shelves
const FAKE_SPOT := 0.85
const PICK_SEC := 1.4      # per item (walk to the shelf and take it)
const WALK_SEC := 1.6      # from the last shelf to the window
const PLAYER_IDLE := 5.0   # seconds a player must leave the store alone before she steps in
const GIVE_UP := 12.0      # waiting on an empty shelf this long: she puts things back and lets go
## The tindera learns to spot a disguised aswang: she studies whoever reaches the window for NOTICE_SEC,
## then catches it with a chance that grows with every aswang she has met (s.tindera_seen). While the window
## is the player's (she is switched off) she only warns: "she shouldnt touch my window even if theres aswang
## customer". While it is hers (serves_main) she rolls the shutter down herself and back up once the aswang has
## gone (user: "tindera should know how to shutter her own window"); s.tindera_shut marks a shutter she lowered.
const NOTICE_SEC := 2.0
const SPOT_BASE := 0.35
const SPOT_PER_SEEN := 0.2


static func spot_chance(seen: int) -> float:
	return minf(1.0, SPOT_BASE + SPOT_PER_SEEN * seen)


## True while a player touched the store recently (s.player_touch = day clock of the last action).
static func player_busy(s: Dictionary) -> bool:
	if not s.has("player_touch"):
		return false
	var since := (float(s.clock) - float(s.player_touch)) * StoreRules.DAY_SECONDS
	return since >= 0.0 and since < PLAYER_IDLE   # a touch from yesterday's clock (larger) does not count


## Click the tindera: she serves the window (on, the default) or stands aside so you serve (off).
## Returns the new state. Switching her on hands her the window: what is on the player's tray goes back on
## the shelves (she never takes over an order half picked by someone else).
## `seen_on` is what the player saw (two clicks, or both players clicking, are one change). Not while the front
## customer is paying: their goods are already sold, and clearing the tray would put them back on the shelf.
static func toggle_tindera(s: Dictionary, seen_on: bool) -> bool:
	if tindera_on(s) != seen_on or str(StoreRules.front(s).get("state", "")) == "paying":
		return tindera_on(s)
	var had := WindowLines.window_of(s, "tindera")   # off, she served a free window of her own
	s["tindera_on"] = not tindera_on(s)
	if s.tindera_on:
		for pid in s.get("tray", {}):
			s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(s.tray[pid])
		s.tray = {}
		if had > 0:   # back to the main window: her half-picked order goes back, her line walks to another window
			var ln := WindowLines.line(s, had)
			if not ln.is_empty() and (ln[0] as Dictionary).has("job"):
				WindowLines._give_back(s, ln[0].job)
				(ln[0] as Dictionary).erase("job")
			WindowLines.rehome(s, had)
	else:
		_release(s)   # her basket back on the shelves: the order is yours now
	return bool(s.tindera_on)


## The main window is the tindera's alone: she is at work, on, and has no window of her own (the sari-sari
## store's one window). The players at the main window then do not serve it (user: "when i buy tindera ...
## why our orders get mixed i just let tindera do"): click her to take it back.
static func serves_main(s: Dictionary) -> bool:
	return working(s, "tindera") and tindera_on(s) and WindowLines.window_of(s, "tindera") < 0


static func tindera_on(s: Dictionary) -> bool:
	return bool(s.get("tindera_on", true))


## Where the tindera is headed: a product id (its shelf), "window", or "" (her spot at the counter).
static func tindera_goal(s: Dictionary) -> String:
	return str(s.get("tindera_job", {}).get("goal", ""))


static func _release(s: Dictionary) -> void:
	var job: Dictionary = s.get("tindera_job", {})
	for pid in job.get("got", {}):
		s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(job.got[pid])
	for c in s.queue:
		if int(c.id) == int(job.get("id", -1)):
			c.claimed = false
	s.tindera_job = {}


static func hire(s: Dictionary, who: String) -> String:
	if not STAFF.has(who):
		return "bad"
	if not s.has("staff"):
		s.staff = {}
	if s.staff.get(who, false):
		return "hired"
	if not available(s, who):
		return "tier"
	if int(s.money) < int(STAFF[who].hire):
		return "money"
	s.money -= int(STAFF[who].hire)
	s.staff[who] = true
	return "ok"


## Morning payroll. Returns the staff who left because the wage could not be paid.
## Today's wage for `who` (the Good boss perk lowers it).
static func wage(s: Dictionary, who: String) -> int:
	return int(round(int(STAFF[who].wage) * (1.0 - CampaignRules.bonus(s, "wages"))))


static func pay_wages(s: Dictionary) -> Array[String]:
	var left: Array[String] = []
	for who in s.get("staff", {}).keys():
		if not s.staff[who] or day_off(s, who):
			continue   # nobody is paid for a day off
		var w := wage(s, who)
		if int(s.money) >= w:
			s.money -= w
		else:
			s.staff[who] = false
			left.append(who)
	return left


## Host, every frame during the day. Returns events ("staff_served", "staff_restocked").
static func tick(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	var staff: Dictionary = s.get("staff", {})
	if s.phase != "day" or staff.is_empty():
		return ev
	dt *= speed(s)   # a manager keeps everyone moving
	if working(s, "restocker"):
		ev.append_array(_restocker(s, dt, "restock_job", "restock_t", str(s.get("restock_job2", {}).get("pid", ""))))
	if working(s, "restocker2"):
		ev.append_array(_restocker(s, dt, "restock_job2", "restock_t2", str(s.get("restock_job", {}).get("pid", ""))))
	ev.append_array(WindowLines.serve(s, dt, rng))
	if working(s, "tindera"):
		ev.append_array(_watch_for_aswang(s, dt, rng))   # she keeps an eye on the main window either way
		if WindowLines.window_of(s, "tindera") < 0:
			ev.append_array(_tindera(s, dt, rng))   # no window of her own: she helps at the main one
	return ev


## One restocker's work (job in s[key]): he walks to the bodega, takes a box, carries it to the shelf: it
## fills when he gets there. `skip`: the product the other restocker is already on.
static func _restocker(s: Dictionary, dt: float, key: String, timer: String, skip: String) -> Array[String]:
	var ev: Array[String] = []
	var rj: Dictionary = s.get(key, {})
	if not rj.is_empty():
		rj.t = float(rj.t) + dt
		if float(rj.t) >= RESTOCK_FETCH + RESTOCK_CARRY:
			var pid: String = rj.pid
			var moved := mini(StoreTiers.shelf_max(s) - int(s.shelf.get(pid, 0)), int(s.bodega.get(pid, 0)))
			if moved > 0:
				s.shelf[pid] = int(s.shelf.get(pid, 0)) + moved
				s.bodega[pid] = int(s.bodega[pid]) - moved
				ev.append("staff_restocked")
			s[key] = {}
	else:
		s[timer] = float(s.get(timer, 0.0)) + dt
		if float(s[timer]) >= RESTOCK_EVERY:
			s[timer] = 0.0
			var pid := restock_pick(s, skip)
			if pid != "":
				s[key] = {"pid": pid, "t": 0.0}
	return ev


## The tindera's eye on the main window: an aswang she spots is shut out (her window) or reported (yours).
static func _watch_for_aswang(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	var c := StoreRules.front(s)
	var hers := serves_main(s)
	if bool(s.get("tindera_shut", false)):
		# She lowered it: up again once the aswang has gone, or as soon as the window is the player's again.
		if hers and not c.is_empty() and c.get("disguised", false):
			return ev
		s.tindera_shut = false
		if bool(s.get("shutter", false)):
			StoreRules.toggle_shutter(s)
			ev.append("staff_open")
	if bool(s.get("shutter", false)):
		return ev
	if c.is_empty() or not c.get("disguised", false) or float(c.get("walk", 0.0)) > 0.0 or c.get("eyed", false):
		return ev
	c.eye_t = float(c.get("eye_t", 0.0)) + dt
	if float(c.eye_t) < NOTICE_SEC:
		return ev
	c.eyed = true
	var seen := int(s.get("tindera_seen", 0))
	s.tindera_seen = seen + 1
	if rng.randf() < spot_chance(seen):
		if hers:
			StoreRules.toggle_shutter(s)
			s.tindera_shut = true
			ev.append("staff_shut")
		else:
			ev.append("staff_spotted")
	else:
		ev.append("staff_missed")
	return ev


static func _tindera(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var ev: Array[String] = []
	var c := StoreRules.front(s)
	var job: Dictionary = s.get("tindera_job", {})
	if job.is_empty():
		# She serves whenever she is on (click her to switch), except an order you are already picking.
		if c.is_empty() or c.state != "waiting" or c.get("claimed", false) or c.get("disguised", false) or int(s.cashier) != 0 \
				or not s.tray.is_empty() or not tindera_on(s) or float(c.get("walk", 0.0)) > 0.0:
			s.serve_t = 0.0
			return ev
		s.serve_t = float(s.get("serve_t", 0.0)) + dt
		if s.serve_t < SERVE_AFTER:
			return ev
		s.serve_t = 0.0
		var plan := []
		for pid in c.order:
			for i in int(c.order[pid]):
				plan.append(pid)
		c.claimed = true
		s.tindera_job = {"id": int(c.id), "plan": plan, "got": {}, "t": 0.0, "wait": 0.0, "goal": plan[0]}
		ev.append("staff_claim")
		return ev
	if c.is_empty() or int(c.id) != int(job.id):
		_release(s)  # the customer left: put everything back
		return ev
	job.t = float(job.t) + dt
	if not job.plan.is_empty():
		if job.t < PICK_SEC:
			return ev
		var pid: String = job.plan[0]
		if int(s.shelf.get(pid, 0)) > 0:
			s.shelf[pid] = int(s.shelf[pid]) - 1
			job.got[pid] = int(job.got.get(pid, 0)) + 1
			job.plan.pop_front()
			job.t = 0.0
			job.wait = 0.0
			job.goal = job.plan[0] if not job.plan.is_empty() else "window"
		else:
			job.wait = float(job.wait) + dt
			if job.wait > GIVE_UP:
				_release(s)
				ev.append("staff_stuck")
		return ev
	if job.t < WALK_SEC:
		return ev
	# At the window: hand over her basket (the player's own tray is kept aside and put back).
	var player_tray: Dictionary = s.tray
	s.tray = job.got.duplicate()
	c.claimed = false
	var hand := StoreRules.handover(s, -1)
	if hand == "exact":  # paid exact cash: already done
		s.tindera_job = {}
		s.tray = player_tray
		ev.append("staff_served")
		return ev
	if hand != "paying":
		s.tray = player_tray
		_release(s)
		return ev
	s.tindera_job = {}
	if true:
		match c.pay:
			"cash":
				StoreRules.resolve_cash(s, int(c.paid) - int(c.total))
			"ewallet":
				var legit := Receipts.is_legit(c.receipt, int(c.total), s.date)
				var judged := legit if rng.randf() < FAKE_SPOT else not legit
				StoreRules.resolve_ewallet(s, judged)
			"utang":
				StoreRules.resolve_utang(s, true)
		s.tray = player_tray
		ev.append("staff_served")
	return ev
