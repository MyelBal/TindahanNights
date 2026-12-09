class_name StoreRules
extends RefCounted
## All tindahan game rules as pure functions over one state Dictionary (host runs them; snapshot syncs).
## No scene access, so everything here is unit-tested headless.

## The aswang jumpscare's beats in seconds (StoreInterior.reveal_fx): over the sill, across the counter,
## down to the floor, the lunge at your face, the moment its face fills the view. Its face is at yours in
## under half a second, too fast to look away from.
const SCARE := {"climb": 0.16, "cross": 0.12, "drop": 0.07, "lunge": 0.06, "hold": 0.12}


## Seconds from the start of the scare until its face is at yours.
static func scare_to_face() -> float:
	return float(SCARE.climb) + float(SCARE.cross) + float(SCARE.drop) + float(SCARE.lunge)


const DAY_SECONDS := 240.0       # 6:00 AM -> 6:00 PM
const LAST_CALL := 0.92          # no new customers after ~5:00 PM
const QUEUE_MAX := 3
## The longest a line gets when a shuttered window sends its customers over (WindowLines.rehome); new arrivals
## still stop at QUEUE_MAX. StoreInterior.QUEUE_POS has a spot for each.
const QUEUE_HOLD := 6
const START_MONEY := 500
## Seconds a new customer spends walking up to the window: no patience is lost on the way.
const WALK_IN_SEC := 6.5
const BILLS := [20, 50, 100, 200, 500, 1000]
const CHANGE_UNITS := [1, 5, 10, 20, 50, 100, 200, 500]


static func new_game() -> Dictionary:
	var s := {
		"day": 1, "phase": "menu", "clock": 0.0, "money": START_MONEY, "rep": 50,
		"shelf": {}, "bodega": {}, "queue": [], "next_id": 1, "tray": {}, "carrying": {},
		"listahan": [], "cashier": 0, "spawn_timer": 3.0, "log": {}, "date": {"y": 2026, "m": 12, "d": 1},
		"store_hp": 250, "store_tier": 1, "night": {}, "towers": {}, "guns": {"pistol": {"level": 1}}, "towers_v": TowerRules.TOWERS_V,
		"pet_acc_v": PetRules.ACC_VERSION,
	}
	for pid in Catalog.ORDER:
		s.shelf[pid] = 0
		s.bodega[pid] = 0
	for pid in Catalog.unlocked(1):
		s.shelf[pid] = 5
		s.bodega[pid] = Catalog.CRATE_UNITS
	return s


static func start_day(s: Dictionary) -> void:
	s.phase = "day"
	s.clock = 0.0
	s.queue = []
	s["lines"] = {}
	s["trays"] = {}
	s["cashiers"] = {}
	s.erase("took")   # every morning the cashiers have their own windows again (WindowLines.take_charge)
	s.tray = {}
	s.carrying = {}
	s.cashier = 0
	s.shutter = false   # every window opens in the morning (a shutter pulled at closing time stays up otherwise)
	s.erase("win_shut")
	s.erase("player_touch")   # yesterday's clock must not keep the tindera waiting
	s.spawn_timer = 3.0
	s.log = {"sales": 0, "tips": 0, "lost_fake": 0, "lost_change": 0, "utang": 0, "served": 0,
		"angry": 0, "caught": 0, "rep_start": s.rep}
	s.log.unlocked = []
	s.log.pets_new = PetRules.new_day(s)
	for pid in Catalog.unlocked(s.day, int(s.get("store_tier", 1))):
		if not s.shelf.has(pid):
			s.shelf[pid] = 0
		if Catalog.info(pid).unlock_day == s.day and s.day > 1:
			# New product line: the supplier sends a free starter crate.
			s.bodega[pid] = int(s.bodega.get(pid, 0)) + Catalog.CRATE_UNITS
			s.shelf[pid] = int(s.shelf.get(pid, 0)) + 4
			s.log.unlocked.append(pid)
	s.log.supplier_help = supplier_help(s)


## A store with nothing left to sell and no money to buy a box could never earn again (an overnight test run sat at
## ₱0 with empty shelves from day 10 to day 35). The supplier fronts a box of each of the HELP_KINDS cheapest goods
## on sale, free, on any morning that finds it so. Returns the products sent.
const HELP_KINDS := 2


static func supplier_help(s: Dictionary) -> Array:
	var on_sale := Catalog.unlocked(int(s.day), int(s.get("store_tier", 1)))
	if on_sale.is_empty():
		return []
	var cheapest := on_sale.duplicate()
	cheapest.sort_custom(func(a, b): return crate_cost(s, a) < crate_cost(s, b))
	if int(s.money) >= crate_cost(s, cheapest[0]):
		return []
	for pid in on_sale:
		if int(s.shelf.get(pid, 0)) > 0 or int(s.bodega.get(pid, 0)) > 0:
			return []
	var sent := cheapest.slice(0, HELP_KINDS)
	for pid in sent:
		s.bodega[pid] = int(s.bodega.get(pid, 0)) + Catalog.CRATE_UNITS
	return sent


## Seconds between customers: busier with reputation and later days; day 1 is 30% calmer.
static func spawn_interval(s: Dictionary, rng: RandomNumberGenerator) -> float:
	var base: float = 11.0 - s.rep * 0.05 - (s.day - 1) * 0.6
	var opening := 1.3 if int(s.day) <= 1 else 1.0  # soft opening: a calmer first day
	# Every open extra window (WindowLines) draws more customers.
	var windows := 1.0 + 0.6 * WindowLines.open(s).size()
	return clampf(base, 4.0, 12.0) * opening * float(StoreTiers.tier(s).pace) * rng.randf_range(0.8, 1.25) / windows / StoreUpgrades.pace_mult(s) / (1.0 + CampaignRules.bonus(s, "pace")) * EventRules.pace_mult(s)


## Disguised aswang: from day 2 a "customer" may be an aswang in disguise (pale, red eyes, twitchy, creepy
## lines). Roll down the steel shutter (s.shutter) and it gives up and leaves after SHUTTER_LEAVE_SEC.
## Serve it, or leave the window open while it stands at the front, and it reveals its true form: a
## jumpscare SCARE_MIN..SCARE_MAX s after it reaches the window (user: "make the aswang jumpscare you on
## random time between 5 to 15 seconds on not shuttering the window"); the store takes damage (weaker
## tonight) and every customer in line runs away.
const SHUTTER_LEAVE_SEC := 4.0
const SCARE_MIN := 5.0
const SCARE_MAX := 15.0
const REVEAL_STORE_DMG := 40
const REVEAL_REP := 10


static func disguise_chance(day: int) -> float:
	return 0.0 if day < 2 else minf(0.18, 0.07 + 0.01 * day)


static func toggle_shutter(s: Dictionary) -> bool:
	s.shutter = not bool(s.get("shutter", false))
	s.shutter_t = 0.0
	return s.shutter


## The aswang at the front shows its true form. Returns how many customers fled.
static func reveal(s: Dictionary) -> int:
	s.store_hp = maxi(1, int(s.get("store_hp", STORE_HP_MAX)) - REVEAL_STORE_DMG)
	_rep(s, -REVEAL_REP)
	var fled: int = s.queue.size() - 1 + WindowLines.total(s)
	for c in WindowLines.all(s):   # the other windows' lines run off too
		WindowLines._gone(s, c, false)
	s["lines"] = {}
	s.log.angry = int(s.log.angry) + fled
	s.tray = {}
	s.cashier = 0
	s.queue.clear()
	s.log.revealed = int(s.log.get("revealed", 0)) + 1
	return fled


## Advances the day clock, customer patience and spawning. Returns event strings for effects.
static func tick(s: Dictionary, dt: float, rng: RandomNumberGenerator) -> Array[String]:
	var events: Array[String] = []
	if s.phase != "day":
		return events
	s.clock = minf(1.0, s.clock + dt / DAY_SECONDS)
	s.spawn_timer -= dt
	var room := WindowLines.pick(s, {})   # the shortest line has room?
	var room_n: int = s.queue.size() if room == 0 else WindowLines.line(s, room).size()
	if s.spawn_timer <= 0.0 and s.clock < LAST_CALL and room_n < QUEUE_MAX:
		s.spawn_timer = spawn_interval(s, rng)
		var c := make_customer(s, rng)
		if not c.is_empty():
			var k := WindowLines.pick(s, c)
			if k == 0 and s.queue.size() < QUEUE_MAX:
				s.queue.append(c)
			elif k > 0:
				c.win = k
				WindowLines.line(s, k).append(c)
			events.append("arrive")
	var shut := bool(s.get("shutter", false))
	if shut:
		s.shutter_t = float(s.get("shutter_t", 0.0)) + dt
		var f0 := front(s)
		if not f0.is_empty() and f0.get("disguised", false) and float(s.shutter_t) >= SHUTTER_LEAVE_SEC:
			_leave(s, 0, false)
			s.log.shooed = int(s.log.get("shooed", 0)) + 1
			_rep(s, 2)
			events.append("aswang_left")
	for i in range(s.queue.size() - 1, -1, -1):
		var c: Dictionary = s.queue[i]
		if c.state == "paying":
			continue
		if float(c.get("walk", 0.0)) > 0.0:  # still walking up: they have not started waiting yet
			c.walk = float(c.walk) - dt
			continue
		if c.get("claimed", false):  # the tindera is fetching their order: they wait happily
			continue
		c.patience -= dt * (1.0 if i == 0 else 0.5) * (1.5 if shut else 1.0) * EventRules.patience_rate(s)
		if c.get("disguised", false) and i == 0 and not shut:
			c.scare_in = float(c.get("scare_in", SCARE_MAX)) - dt   # its fuse burns only while my window is open
		if c.get("disguised", false) and i == 0 and (c.patience <= 0.0 or float(c.get("scare_in", 1.0)) <= 0.0):
			reveal(s)
			events.append("aswang_reveal")
			break
		if c.patience <= 0.0:
			_leave(s, i, false)
			s.log.angry += 1
			_rep(s, -5)
			events.append("angry")
	events.append_array(WindowLines.patience(s, dt, QUEUE_MAX))
	if s.clock >= 1.0 and s.queue.is_empty() and WindowLines.total(s) == 0:
		s.phase = "summary"
		events.append("closed")
	return events


## What the front customer's order still lacks that the store cannot supply: {pid: units short}, counting
## what is on the tray, the shelves and the bodega. Empty when the order can be filled.
static func missing(s: Dictionary, c: Dictionary) -> Dictionary:
	var out := {}
	for pid in c.get("order", {}):
		var have := int(s.tray.get(pid, 0)) + int(s.shelf.get(pid, 0)) + int(s.bodega.get(pid, 0))
		var short := int(c.order[pid]) - have
		if short > 0:
			out[pid] = short
	return out


## Say sorry to the front customer: what they want is sold out. A suki understands (no reputation lost);
## anyone else leaves disappointed. Goods on the tray go back to the shelf. Returns "sorry_suki",
## "sorry" or "none".
static func apologize(s: Dictionary) -> String:
	var c := front(s)
	if c.is_empty() or c.state != "waiting":
		return "none"
	_return_tray(s)
	s.log.sold_out = int(s.log.get("sold_out", 0)) + 1
	s.last_sorry_id = int(c.id)  # the store shows the right goodbye line
	s.last_sorry = "sorry_suki" if c.get("suki", false) else "sorry"
	if c.get("suki", false):
		_leave(s, 0, true)
		return "sorry_suki"
	_rep(s, -2)
	_leave(s, 0, false)
	return "sorry"


## Products a customer can ask for: unlocked and physically in the store (shelf or bodega).
static func in_stock(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pid in Catalog.unlocked(s.day, int(s.get("store_tier", 1))):
		if int(s.shelf.get(pid, 0)) + int(s.bodega.get(pid, 0)) > 0:
			out.append(pid)
	return out


## Soft opening: day 1 orders are one product line, day 2 up to two, then up to three. Keeps the first
## day easy to learn and its income near ₱600 (the free starter stock alone is worth ~₱1400).
static func max_lines(day: int) -> int:
	return clampi(day, 1, 3)


static func make_customer(s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var avail := in_stock(s)
	if avail.is_empty():
		return {}
	var order := {}
	var lines := rng.randi_range(1, mini(max_lines(int(s.day)), avail.size()))
	for i in lines:
		var pid: String = avail[rng.randi() % avail.size()]
		order[pid] = int(order.get(pid, 0)) + rng.randi_range(1, 2 if pid != "bigas" else 1)
	var total := int(round(order_total(order) * float(StoreTiers.tier(s).price)))
	var roll := rng.randf()
	var pay := "cash"
	if bool(s.get("force_fake", false)):
		roll = 0.0  # e-wallet
	var fake_chance := clampf(0.2 + s.day * 0.05, 0.2, 0.45)
	if roll < 0.25 + s.day * 0.02:
		pay = "ewallet"
	elif roll > 0.9:
		pay = "utang"
	var regulars := CustomerTalk.names(TownRules.id(s))
	var c := {
		"id": s.next_id, "seed": rng.randi(), "name": regulars[rng.randi() % regulars.size()],
		"order": order, "total": total, "pay": pay, "state": "waiting",
		"patience": 40.0 + 10.0 * lines, "max_patience": 40.0 + 10.0 * lines, "served_at": 0.0,
		"walk": WALK_IN_SEC,
	}
	s.next_id += 1
	_note_demand(s, order, avail)
	if rng.randf() < disguise_chance(int(s.day)) or bool(s.get("force_aswang", false)):
		s.force_aswang = false
		c.disguised = true
		c.scare_in = rng.randf_range(SCARE_MIN, SCARE_MAX)
		c.pay = "cash"
		c.paid = cash_tendered(total, rng)
	c.name = NeighbourRules.guest(s, c)   # a neighbour with a story to tell (barangay only)
	c.suki = CustomerTalk.is_suki(s, c.name) and not c.get("disguised", false)
	c.patience = float(c.patience) * PetRules.patience_mult(s) * StoreUpgrades.patience_mult(s) * (1.0 + CampaignRules.bonus(s, "patience"))
	c.max_patience = c.patience
	if c.suki:
		c.patience = float(c.patience) * CustomerTalk.SUKI_PATIENCE
		c.max_patience = c.patience
	var forced_cash := bool(s.get("force_cash", false))  # test flag --cash: a cash customer who needs change
	if forced_cash:
		s.force_cash = false
		pay = "cash"
		c.pay = "cash"
	if pay == "cash":
		c.paid = cash_tendered(total, rng)
		if forced_cash and int(c.paid) == total:
			c.paid = int(ceil((total + 1) / 100.0)) * 100
	elif pay == "ewallet":
		var tells := 0
		if rng.randf() < fake_chance:
			tells = 1 if s.day < 3 or rng.randf() < 0.6 else 2
		if bool(s.get("force_fake", false)):  # test flag --fake-ewallet
			s.force_fake = false
			tells = 1
		c.receipt = Receipts.make(rng, total, s.date, tells)
	return c


static func order_total(order: Dictionary) -> int:
	var t := 0
	for pid in order:
		t += Catalog.info(pid).price * int(order[pid])
	return t


## A realistic bill the customer hands over: exact sometimes, else the next bill (or two) up.
static func cash_tendered(total: int, rng: RandomNumberGenerator) -> int:
	if rng.randf() < 0.15:
		return total
	for b in BILLS:
		if b > total:
			if rng.randf() < 0.25 and b < 1000:
				return BILLS[mini(BILLS.find(b) + 1, BILLS.size() - 1)]
			return b
	return int(ceil(total / 1000.0)) * 1000


static func front(s: Dictionary) -> Dictionary:
	return s.queue[0] if not s.queue.is_empty() else {}


## Take one unit from a shelf onto the counter tray.
## Marks that a carried box of `pid` was just put on its shelf (for the first-person restock animation).
static func mark_stocked(s: Dictionary, pid: String) -> void:
	s.last_stock = pid


static func take_item(s: Dictionary, pid: String) -> String:
	if s.phase != "day":
		return "closed"
	if str(front(s).get("state", "")) == "paying":
		return "busy"   # what is on the tray is sold already
	if int(s.shelf.get(pid, 0)) <= 0:
		return "empty"
	s.shelf[pid] -= 1
	s.tray[pid] = int(s.tray.get(pid, 0)) + 1
	return "ok"


static func return_item(s: Dictionary, pid: String) -> String:
	if int(s.tray.get(pid, 0)) <= 0:
		return "none"
	if str(front(s).get("state", "")) == "paying":
		return "busy"   # handed over: taking it back and still being paid would be free goods
	s.tray[pid] -= 1
	if s.tray[pid] == 0:
		s.tray.erase(pid)
	s.shelf[pid] = int(s.shelf.get(pid, 0)) + 1
	return "ok"


static func tray_matches(tray: Dictionary, order: Dictionary) -> bool:
	for pid in order:
		if int(tray.get(pid, 0)) != int(order[pid]):
			return false
	for pid in tray:
		if int(tray[pid]) > 0 and not order.has(pid):
			return false
	return true


## Hand the tray to the front customer. "paying" opens the payment step for `peer`.
static func handover(s: Dictionary, peer: int) -> String:
	var c := front(s)
	if c.is_empty():
		return "no_customer"
	if c.state == "paying":
		return "busy"
	if c.get("claimed", false) and peer != -1:
		return "staff"  # the tindera is already serving this customer
	if bool(s.get("shutter", false)):
		return "shutter"
	if c.get("disguised", false):
		reveal(s)
		return "revealed"
	if not tray_matches(s.tray, c.order):
		# Nothing left to complete the order: clicking the window means saying sorry, not a wrong handover.
		if not missing(s, c).is_empty():
			return apologize(s)
		_rep(s, -2)
		return "wrong"
	c.state = "paying"
	c.served_at = s.clock
	s.cashier = peer
	# Paid the exact amount in cash: nothing to count, the sale is done.
	if c.pay == "cash" and int(c.get("paid", -1)) == int(c.total):
		resolve_cash(s, 0)
		return "exact"
	return "paying"


## Cash: `given` is the change the player counted out.
static func resolve_cash(s: Dictionary, given: int) -> Dictionary:
	var c := front(s)
	if c.is_empty() or c.pay != "cash" or c.state != "paying":
		return {"result": "invalid"}
	var due: int = int(c.paid) - int(c.total)
	if given < due:
		_rep(s, -1)
		return {"result": "short", "diff": due - given}
	var over := given - due
	if int(s.money) + int(c.total) - over < 0:
		return {"result": "till", "diff": over}   # more change than there is money: nothing handed over
	s.money += int(c.total) - over
	s.log.sales += int(c.total)
	s.log.lost_change += over
	var tip := _finish_sale(s, c)
	return {"result": "ok" if over == 0 else "over", "diff": over, "tip": tip}


## E-wallet: the player accepts or rejects the receipt shown on the customer's phone.
static func resolve_ewallet(s: Dictionary, accepted: bool) -> Dictionary:
	var c := front(s)
	if c.is_empty() or c.pay != "ewallet" or c.state != "paying":
		return {"result": "invalid"}
	var legit := Receipts.is_legit(c.receipt, int(c.total), s.date)
	if accepted and legit:
		s.money += int(c.total)
		s.log.sales += int(c.total)
		return {"result": "ok", "tip": _finish_sale(s, c)}
	if accepted and not legit:
		s.log.lost_fake += int(c.total)
		_leave(s, 0, false)
		_rep(s, -1)
		return {"result": "scammed", "diff": int(c.total)}
	if not legit:
		s.log.caught += 1
		_return_tray(s)
		_leave(s, 0, false)
		_rep(s, 3)
		return {"result": "caught"}
	_return_tray(s)
	_leave(s, 0, false)
	_rep(s, -6)
	return {"result": "wrongly_refused"}


## Utang: allow (goods go out on the listahan, counted as today's loss) or politely refuse.
static func resolve_utang(s: Dictionary, allowed: bool) -> Dictionary:
	var c := front(s)
	if c.is_empty() or c.pay != "utang" or c.state != "paying":
		return {"result": "invalid"}
	if allowed:
		s.listahan.append({"name": c.name, "amount": int(c.total), "day": s.day})
		s.log.utang += int(c.total)
		s.tray = {}
		_leave(s, 0, true)
		s.log.served += 1
		_rep(s, 2)
		return {"result": "listed"}
	_return_tray(s)
	_leave(s, 0, false)
	_rep(s, -3)
	return {"result": "refused"}


## Pick up a box from the bodega (one product kind per player at a time).
static func grab_crate(s: Dictionary, peer: int, pid: String) -> String:
	if int(s.bodega.get(pid, 0)) <= 0:
		return "empty"
	s.carrying[str(peer)] = pid
	return "ok"


## Put the carried box back onto its bodega shelf, unopened (user: "i should be able to bring back the box to
## its shelf if i wanna cancel lifting it up"). "ok"; "none" when not carrying (a second click does nothing);
## "bad" when the click is on another product's shelf (the carried box stays in hand).
static func put_back(s: Dictionary, peer: int, pid: String) -> String:
	var carried: String = s.carrying.get(str(peer), "")
	if carried == "":
		return "none"
	if carried != pid:
		return "bad"
	s.carrying.erase(str(peer))
	mark_stocked(s, pid)   # the first-person box is pushed onto the shelf, not dropped
	return "ok"


## Put the carried box's units onto the matching shelf.
static func stock_shelf(s: Dictionary, peer: int, pid: String) -> int:
	var carried: String = s.carrying.get(str(peer), "")
	if carried != pid:
		return 0
	var space := StoreTiers.shelf_max(s) - int(s.shelf.get(pid, 0))
	var moved := mini(space, int(s.bodega.get(pid, 0)))
	s.shelf[pid] = int(s.shelf.get(pid, 0)) + moved
	s.bodega[pid] = int(s.bodega.get(pid, 0)) - moved
	s.carrying.erase(str(peer))
	return moved


## Buy wholesale crates during the summary. Returns false when money is short.
## What `crates` wholesale boxes of `pid` cost (the Supplier deal perk takes its share off).
static func crate_cost(s: Dictionary, pid: String, crates := 1) -> int:
	return int(round(Catalog.info(pid).cost * Catalog.CRATE_UNITS * crates * (1.0 - CampaignRules.bonus(s, "crate"))))


static func buy_crates(s: Dictionary, pid: String, crates: int) -> bool:
	if crates < 1 or crates > MAX_BULK_CRATES or not Catalog.PRODUCTS.has(pid):
		return false
	var cost: int = crate_cost(s, pid, crates)
	if cost > s.money or Catalog.info(pid).unlock_day > s.day + 1:
		return false
	s.money -= cost
	s.bodega[pid] = int(s.bodega.get(pid, 0)) + Catalog.CRATE_UNITS * crates
	return true


static func net_today(s: Dictionary) -> int:
	return s.log.sales + s.log.tips - s.log.lost_change


# ------------------------------------------------------------------ sales, demand and the bulk order
# (user: "when store closes how much per item is sold what is the demand ... manager ... bulk purchase")

## The most crates one product may take in a single bulk order.
const MAX_BULK_CRATES := 10
## Tomorrow's want = today's demand times this (a little ahead of the day).
const PLAN_AHEAD := 1.2
## Bulk order ids remembered, so a resent order is not bought twice.
const BULK_IDS_KEPT := 20


## Every customer's order counts as demand (s.log.asked). A product that is out of stock is never ordered,
## so each customer also names one product in turn (no randomness: the day's rolls stay the same); if it is
## not on sale right now, that one unit counts as demand the store missed.
static func _note_demand(s: Dictionary, order: Dictionary, avail: Array) -> void:
	if not s.has("log"):
		return
	var asked: Dictionary = s.log.get("asked", {})
	for pid in order:
		asked[pid] = int(asked.get(pid, 0)) + int(order[pid])
	var all := Catalog.unlocked(int(s.day), int(s.get("store_tier", 1)))
	var n := int(s.log.get("customers", 0))
	s.log.customers = n + 1
	if not all.is_empty():
		var want: String = all[n % all.size()]
		if not avail.has(want):
			asked[want] = int(asked.get(want, 0)) + 1
	s.log.asked = asked


## Products that can be ordered now: on sale today or tomorrow, and the store is big enough for them.
static func orderable(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pid in Catalog.ORDER:
		var info: Dictionary = Catalog.info(pid)
		if int(info.unlock_day) <= int(s.day) + 1 and Catalog.tier_of(pid) <= int(s.get("store_tier", 1)):
			out.append(pid)
	return out


## Today's sales report, one row per orderable product, the most wanted first: sold, asked (demand),
## missed (wanted but not sold: sold out, or customers who left), and stock on hand (shelf + bodega).
static func sales_report(s: Dictionary) -> Array:
	var lg: Dictionary = s.get("log", {})
	var rows := []
	for pid in orderable(s):
		var sold := int(lg.get("sold", {}).get(pid, 0))
		var asked := maxi(sold, int(lg.get("asked", {}).get(pid, 0)))
		rows.append({"pid": pid, "name": str(Catalog.info(pid).name), "sold": sold, "asked": asked,
			"missed": asked - sold, "stock": int(s.shelf.get(pid, 0)) + int(s.bodega.get(pid, 0))})
	rows.sort_custom(func(a, b): return a.asked > b.asked or (a.asked == b.asked and a.pid < b.pid))
	return rows


## The suggested order (the manager's, when one works): crates for each product so that stock on hand
## covers today's demand plus PLAN_AHEAD, never more than MAX_BULK_CRATES each. Products nobody asked for
## get none (a new product's free starter crate arrives on its own).
static func restock_plan(s: Dictionary) -> Dictionary:
	var plan := {}
	for row in sales_report(s):
		var short := int(ceil(int(row.asked) * PLAN_AHEAD)) - int(row.stock)
		if short > 0:
			plan[row.pid] = mini(MAX_BULK_CRATES, int(ceil(float(short) / Catalog.CRATE_UNITS)))
	return plan


## What a bulk order costs (0 for an empty or invalid one).
static func bulk_cost(s: Dictionary, order: Dictionary) -> int:
	if not _bulk_valid(s, order):
		return 0
	var total := 0
	for pid in order:
		total += crate_cost(s, pid, int(order[pid]))
	return total


## Buy a whole order of crates at once: {pid: crates}. "ok", "dup" (this order id was already bought:
## nothing charged), "bad" (an unknown product, one not on sale, or a count outside 0..MAX_BULK_CRATES:
## nothing bought), "empty", or "money" (short: nothing bought). All or nothing.
static func bulk_order(s: Dictionary, order_id: String, order: Dictionary, by := 0) -> String:
	if order_id == "":
		return "bad"
	var done: Array = s.get("bulk_ids", [])
	if done.has(order_id):
		return "dup"
	if not _bulk_valid(s, order):
		return "bad"
	var total := bulk_cost(s, order)
	if total <= 0:
		return "empty"
	if total > int(s.money):
		return "money"
	for pid in order:
		if int(order[pid]) > 0:
			s.money = int(s.money) - crate_cost(s, pid, int(order[pid]))
			s.bodega[pid] = int(s.bodega.get(pid, 0)) + Catalog.CRATE_UNITS * int(order[pid])
	done.append(order_id)
	while done.size() > BULK_IDS_KEPT:
		done.pop_front()
	s.bulk_ids = done
	# Today's orders, for both closing screens ("Lara ordered 8 boxes, ₱420"): who (peer id), boxes, cost.
	var orders: Array = s.log.get("orders", [])
	orders.append({"by": by, "boxes": order_boxes(order), "cost": total})
	s.log["orders"] = orders
	return "ok"


## Boxes in an order ({pid: crates}).
static func order_boxes(order: Dictionary) -> int:
	var n := 0
	for pid in order:
		n += maxi(0, int(order[pid]))
	return n


## Fail closed: every key a product on sale, every count a whole number from 0 to MAX_BULK_CRATES.
static func _bulk_valid(s: Dictionary, order: Dictionary) -> bool:
	var ok := orderable(s)
	for pid in order:
		if not (pid is String) or not ok.has(pid):
			return false
		var n = order[pid]
		if not (n is int) or int(n) < 0 or int(n) > MAX_BULK_CRATES:
			return false
	return true


## Continue on a loaded save: a save made at nightfall, or over the closing screen, holds a finished day,
## so the game opens that night again instead of replaying the day.
static func resumes_at_night(s: Dictionary) -> bool:
	return str(s.get("phase", "")) == "summary"


static func next_day(s: Dictionary) -> void:
	s.day += 1
	s.date.d += 1
	var left := StaffRules.pay_wages(s)
	start_day(s)
	s.log.staff_left = left
	s.log.manager_order = StaffRules.manager_order(s)
	# Branches pay every morning, whichever way the day was reached (dawn or the end of a memory chapter).
	s.log.branch_income = BranchRules.payout(s)


static func _finish_sale(s: Dictionary, c: Dictionary) -> int:
	s.tray = {}
	s.log.served += 1
	var sold: Dictionary = s.log.get("sold", {})
	for pid in c.get("order", {}):
		sold[pid] = int(sold.get(pid, 0)) + int(c.order[pid])
	s.log.sold = sold
	var wait: float = (s.clock - float(c.served_at)) * DAY_SECONDS
	var mood := float(c.patience) / float(c.max_patience)
	var tip := 0
	if mood > 0.5 and wait < 8.0:
		tip = [1, 2, 5, 5, 10][int(c.seed) % 5] + PetRules.tip_bonus(s) + StoreUpgrades.tip_bonus(s) + int(CampaignRules.bonus(s, "tip")) + (CustomerTalk.SUKI_TIP if c.get("suki", false) else 0)
		s.money += tip
		s.log.tips += tip
	_rep(s, 2 if mood > 0.5 else 1)
	if mood > 0.25:
		NeighbourRules.served(s, c.name)
	if mood > 0.25 and CustomerTalk.visit(s, c.name):
		if not s.log.has("new_suki"):
			s.log.new_suki = []
		s.log.new_suki.append(c.name)
	_leave(s, 0, true)
	return tip


static func _return_tray(s: Dictionary) -> void:
	for pid in s.tray.keys():
		s.shelf[pid] = int(s.shelf.get(pid, 0)) + int(s.tray[pid])
	s.tray = {}


## Removes queue[i]. Remembers how they left (s.gone[id] = happy) so the store can show a farewell line.
static func _leave(s: Dictionary, i: int, happy: bool) -> void:
	if i < 0 or i >= s.queue.size():   # already gone
		return
	if i == 0:
		s.cashier = 0
	if not s.has("gone"):
		s.gone = {}
	s.gone[int(s.queue[i].id)] = happy
	while s.gone.size() > 10:
		s.gone.erase(s.gone.keys()[0])
	s.queue.remove_at(i)


static func _rep(s: Dictionary, d: int) -> void:
	s.rep = clampi(s.rep + d, 0, 100)



# ------------------------------------------------------------------ night

const STORE_HP_MAX := 250


## The store's full HP: the base plus the window grills (StoreUpgrades).
static func store_hp_max(s: Dictionary) -> int:
	return STORE_HP_MAX + StoreUpgrades.hp_bonus(s) + int(CampaignRules.bonus(s, "store_hp"))
const STORE_DAMAGE_MULT := 0.65  # harder default (was 0.5)
const BOUNTY := {"walker": 10, "runner": 8, "brute": 35, "boss": 300, "boss_aswang": 180, "boss_kapre": 240, "flyer": 22,
	"duwende": 5, "santelmo": 15, "sigbin": 30, "bungisngis": 45, "nuno": 28, "bakunawa": 0, "batibat": 45, "balbal": 26,
	"pontianak": 11, "toyol": 5, "jiangshi": 38, "penanggalan": 22, "krasue": 16,
	"boss_jiangshi": 260, "boss_penanggalan": 220, "boss_pontianak": 320, "boss_sitan": 2000}
const REPAIR_PER_HP := 2


static func night_start(s: Dictionary, waves_total: int) -> void:
	s.phase = "night"
	s.night = {"wave": 0, "waves": waves_total, "kills": 0, "bounty": 0, "damage": 0, "by_type": {},
		"destroyed": false, "repair": 0, "house_damage": 0, "houses_lost": 0, "house_repair": 0}
	HouseRules.ensure(s)


## A creature died: pay its bounty (a night of few waves has fewer creatures that pay more: WaveDirector.pay).
## Returns the coins earned.
static func night_kill(s: Dictionary, type: String) -> int:
	var pay := 1.0 if type.begins_with("boss") else float(s.night.get("pay", 1.0))
	var coins: int = int(round(BOUNTY.get(type, 5) * pay * PetRules.bounty_mult(s) * (1.0 + CampaignRules.bonus(s, "bounty"))))
	s.night.kills += 1
	s.night.bounty += coins
	s.night.by_type[type] = int(s.night.by_type.get(type, 0)) + 1
	s.money += coins
	return coins


## A creature hit the store. Returns true when the store just fell.
static func night_store_hit(s: Dictionary, dmg: int) -> bool:
	if s.night.get("destroyed", false):
		return false
	dmg = mini(maxi(1, int(ceil(dmg * STORE_DAMAGE_MULT))), int(s.store_hp))   # the last blow takes only what is left
	s.store_hp = int(s.store_hp) - dmg
	s.night.damage += dmg
	if s.store_hp == 0:
		s.night.destroyed = true
		return true
	return false


## The store's barbed wire dealt `dealt` damage to a creature that hit it (and finished it off if `killed`).
static func night_wire(s: Dictionary, dealt: int, killed: bool) -> void:
	s.night["wire"] = int(s.night.get("wire", 0)) + maxi(0, dealt)
	s.night["wire_kills"] = int(s.night.get("wire_kills", 0)) + int(killed)


## Bayanihan: a dawn's repair bills (the store and the neighbors' houses) never take more than this share of
## the wallet; the barangay chips in the rest. A couple who lost the store used to pay a bill as big as a whole
## day's sales, had nothing left for stock or towers, lost the next night too and never got out (the overnight
## campaign bot, docs/OVERNIGHT_QA.md). A wrecked night still costs reputation and the bounty it never paid.
const BILL_SHARE := 0.5


## Dawn: repair the store (cost scales with damage; a fallen store also costs reputation).
static func night_end(s: Dictionary) -> void:
	var budget := int(floor(int(s.money) * BILL_SHARE))
	var missing := maxi(0, store_hp_max(s) - int(s.store_hp))   # never a refund: a store over its max (a test's HP) is just whole
	var repair := int(round(missing * REPAIR_PER_HP * (1.0 - CampaignRules.bonus(s, "repair"))))
	var paid := mini(repair, budget)
	s.money -= paid
	s.night.repair = paid
	s.night["repair_hp"] = missing   # what the bill is for: a raised max HP adds to tonight's damage
	s.store_hp = store_hp_max(s)
	if s.night.destroyed:
		_rep(s, -8)
	var houses := HouseRules.night_end(s, budget - paid)  # the neighbors' houses are patched up too
	s.night["bayanihan"] = (repair - paid) + (houses.cost - houses.paid)   # what the barangay covered
	s.phase = "dawn"
