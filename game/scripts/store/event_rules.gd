class_name EventRules
extends RefCounted
## Town events: one or two short happenings a day, rolled by the host on the first tick of the day. Each one
## bends a rule for a minute (customers, patience, pay) and says in one line what to do. Pure: the state in,
## [[event name, data], ...] out for GameState to emit.
## State: s.event = {"id", "until" (clock), "cid" (lucky customer, -1 none yet, -2 settled), "who", "got"};
## s.event_plan = {"day", "at": [clocks still to start]}; s.event_last = the id that ran last.
## Events: town_event, town_event_mark, town_event_won, town_event_end.

const START_LATEST := 0.85   # no event starts this late: it would run into closing time
const LUCKY_PESOS := 60
const PAT_PESOS := 30
const FIRST_WINDOW := Vector2(0.25, 0.40)
const SECOND_WINDOW := Vector2(0.60, 0.72)
const SECOND_CHANCE := 0.6
const EVENTS := {
	"merienda": {"name": "Merienda Rush", "sec": 45.0, "weight": 3, "icon": "clock", "line": "Twice the customers. +₱3 a sale."},
	"brownout": {"name": "Brownout", "sec": 40.0, "weight": 2, "icon": "power", "line": "Lights out, patience lasts longer. +₱5 a sale."},
	"lucky": {"name": "Lucky Customer", "sec": 45.0, "weight": 3, "icon": "coin", "line": "Serve the lucky customer in time for a big tip."},
	"fiesta": {"name": "Barangay Fiesta", "sec": 60.0, "weight": 2, "icon": "flag", "line": "Nobody gets impatient. +₱6 a sale."},
	"bingo": {"name": "Bingo Hour", "sec": 45.0, "weight": 2, "icon": "burst", "line": "The suki combo climbs twice as fast."},
	"pat": {"name": "Belly Rub Break", "sec": 30.0, "weight": 2, "icon": "heart", "line": "Pat a pet for a bonus and a full fever bar."},
}


## The running event's id, or "" (none, over, or an id this version does not know: fail closed).
static func now(s: Dictionary) -> String:
	var ev: Dictionary = s.get("event", {})
	var id := str(ev.get("id", ""))
	if not EVENTS.has(id) or float(s.get("clock", 0.0)) >= float(ev.get("until", 0.0)):
		return ""
	return id


static func has_pets(s: Dictionary) -> bool:
	return not s.get("pets", {}).is_empty()


## Once a day: when today's events start. A new day clears yesterday's event.
static func plan(s: Dictionary, rng: RandomNumberGenerator) -> void:
	var day := int(s.get("day", 1))
	if int(s.get("event_plan", {}).get("day", -1)) == day:
		return
	s["event"] = {}
	var at := [rng.randf_range(FIRST_WINDOW.x, FIRST_WINDOW.y)]
	if day >= 2 and rng.randf() < SECOND_CHANCE:
		at.append(rng.randf_range(SECOND_WINDOW.x, SECOND_WINDOW.y))
	s["event_plan"] = {"day": day, "at": at}


## A weighted pick: day 1 is always the lucky customer, never the one that ran last, no belly rubs without a pet.
static func pick(s: Dictionary, rng: RandomNumberGenerator) -> String:
	if int(s.get("day", 1)) <= 1:
		return "lucky"
	var last := str(s.get("event_last", ""))
	var pool: Array = []
	var total := 0
	for id in EVENTS:
		if id == last or (id == "pat" and not has_pets(s)):
			continue
		pool.append(id)
		total += int(EVENTS[id].weight)
	var roll := rng.randi_range(1, total)
	for id in pool:
		roll -= int(EVENTS[id].weight)
		if roll <= 0:
			return id
	return "lucky"


## Begins `id` now (also the test flag's way in). An unknown id, or one already running, does nothing.
static func start(s: Dictionary, id: String, _rng: RandomNumberGenerator) -> Array:
	if not EVENTS.has(id) or now(s) != "":
		return []
	var e: Dictionary = EVENTS[id]
	var until := minf(1.0, float(s.get("clock", 0.0)) + float(e.sec) / StoreRules.DAY_SECONDS)
	s["event"] = {"id": id, "until": until, "cid": -1, "who": "", "got": 0}
	s["event_last"] = id
	return [["town_event", {"id": id, "name": e.name, "line": e.line, "until": until}]]


## Every host frame by day: plan, start what is due, follow the lucky customer, end on time.
static func tick(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	if str(s.get("phase", "")) != "day":
		return []
	plan(s, rng)
	var out := []
	var ev: Dictionary = s.get("event", {})
	if not ev.is_empty() and now(s) == "":
		out.append(["town_event_end", {"id": str(ev.get("id", "")), "got": int(ev.get("got", 0))}])
		s["event"] = {}
	elif now(s) == "lucky":
		out.append_array(_follow_lucky(s))
	var at: Array = s.event_plan.at
	var clock := float(s.get("clock", 0.0))
	if s.get("event", {}).is_empty() and not at.is_empty() and clock >= float(at[0]):
		at.pop_front()
		if clock < START_LATEST:
			out.append_array(start(s, pick(s, rng), rng))
	return out


## Whether `c` is the customer the running lucky event waits on (their "lucky" flag stays after the event ends).
static func is_lucky(s: Dictionary, c: Dictionary) -> bool:
	return now(s) == "lucky" and int(s.get("event", {}).get("cid", -1)) == int(c.get("id", -3))


## Marks the last customer waiting in the main line (never a disguised aswang), then watches how they leave:
## a happy leave pays, any other ends the event with nothing. s.gone keeps only the last ten, so every tick.
static func _follow_lucky(s: Dictionary) -> Array:
	var ev: Dictionary = s.event
	var cid := int(ev.get("cid", -1))
	if cid == -2:
		return []
	if cid == -1:
		for i in range(s.queue.size() - 1, -1, -1):
			var c: Dictionary = s.queue[i]
			if not c.get("disguised", false) and c.get("state", "") != "paying":
				ev.cid = int(c.id)
				ev.who = str(c.get("name", ""))
				c["lucky"] = true
				return [["town_event_mark", {"id": "lucky", "cid": int(c.id), "who": ev.who}]]
		return []
	if not s.get("gone", {}).has(cid):
		return []
	ev.cid = -2
	if not bool(s.gone[cid]):
		return [["town_event_end", {"id": "lucky", "got": 0}]]
	return _win(s, "lucky", LUCKY_PESOS)


## Pays `base` x the store tier's price and ends the event.
static func _win(s: Dictionary, id: String, base: int) -> Array:
	var pesos := int(roundf(float(base) * float(StoreTiers.tier(s).price)))
	s.money = int(s.get("money", 0)) + pesos
	if s.has("log"):
		s.log["tips"] = int(s.log.get("tips", 0)) + pesos
	s["event"] = {}
	return [["town_event_won", {"id": id, "pesos": pesos}], ["town_event_end", {"id": id, "got": pesos}]]


## A pet was patted. Belly Rub Break pays once, and fills the fever bar.
static func on_pet(s: Dictionary) -> Array:
	if now(s) != "pat" or not has_pets(s):
		return []
	ComboRules.fill_bar(s)
	return _win(s, "pat", PAT_PESOS)


## Customers come twice as often in a Merienda Rush.
static func pace_mult(s: Dictionary) -> float:
	return 0.5 if now(s) == "merienda" else 1.0


## How fast patience drains: not at all in a fever or a fiesta, slower in a brownout.
static func patience_rate(s: Dictionary) -> float:
	if ComboRules.fever(s):
		return 0.0
	match now(s):
		"fiesta":
			return 0.0
		"brownout":
			return 0.7
	return 1.0


## Pesos on top of every sale made by a player.
static func sale_bonus(s: Dictionary) -> int:
	match now(s):
		"merienda":
			return 3
		"brownout":
			return 5
		"fiesta":
			return 6
	return 0


## How far a sale climbs the combo: twice in Bingo Hour.
static func climb(s: Dictionary) -> int:
	return 2 if now(s) == "bingo" else 1
