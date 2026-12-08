class_name PlushRules
extends RefCounted
## The Merienda Friends (dessert plushies), the Sungkit Machine that gives them, and Flan's secret. Pure rules on
## one key of the shared state, s.plush: the host changes it (GameState requests), every peer reads it.

const FRIENDS := {
	"keso": {"name": "Keso", "what": "Puto lamb", "rarity": "common", "line": "Soft all the way through. Falls asleep mid-sentence."},
	"panpan": {"name": "Panpan", "what": "Buko pandan frog", "rarity": "common", "line": "Jiggles when nervous. Always nervous."},
	"pali": {"name": "Pali", "what": "Palitaw seal", "rarity": "common", "line": "Floats to the top of every problem."},
	"bibi": {"name": "Bibi", "what": "Bibingka turtle", "rarity": "common", "line": "Slow to warm up, then warm forever."},
	"ubi": {"name": "Ubi", "what": "Ube halaya bunny", "rarity": "sweet", "line": "Will not share the spoon. Will share the bowl."},
	"sago": {"name": "Sago", "what": "Taho kitten", "rarity": "sweet", "line": "Wakes the whole street at six, sweetly."},
	"ronron": {"name": "Ronron", "what": "Turon fox", "rarity": "sweet", "line": "Crunchy outside. Do not tell anyone about the inside."},
	"halo": {"name": "Halo", "what": "Halo-halo penguin", "rarity": "rare", "line": "A little bit of everything, all at once."},
	"kutsi": {"name": "Kutsi", "what": "Kutsinta capybara", "rarity": "rare", "line": "Has never once been in a hurry."},
	"flan": {"name": "Flan", "what": "Leche flan puppy", "rarity": "secret", "line": "Came for the eggs. Stayed for us."},
}
## The book's order. The machine gives POOL; Flan is never in it.
const ORDER := ["keso", "panpan", "pali", "bibi", "ubi", "sago", "ronron", "halo", "kutsi", "flan"]
const POOL := ["keso", "panpan", "pali", "bibi", "ubi", "sago", "ronron", "halo", "kutsi"]
const COLORS := {"common": Color("c9f2b0"), "sweet": Color("ff9cc2"), "rare": Color("ffd166"), "secret": Color("ffb36b")}
const WEIGHT := {"common": 6, "sweet": 4, "rare": 2}
## Half the width of a sure grab, by rarity; a drop up to NEAR outside it slips.
const WIDTH := {"common": 0.15, "sweet": 0.12, "rare": 0.09}
const NEAR := 0.06
const SLOTS := [-0.8, -0.4, 0.0, 0.4, 0.8]
const START_LINE := ["keso", "ubi", "panpan", "halo", "bibi"]
const OPEN := ["day", "summary", "dawn"]
const PRICE := 20
const BACK := 10          # what a duplicate gives back
const LUCKY := 3          # pity hearts that make the next grab sure
const PLAY_SEC := 8.0     # then the claw drops by itself
const PATS := 9           # pats on Flan's plate
const GOLDEN := 3         # this many of one friend and it turns golden
const HOME := 10          # the plate's step once Flan lives there


# ------------------------------------------------------------------ reading (never changes the state)

static func _part(s: Dictionary, key: String) -> Dictionary:
	var p: Variant = s.get("plush", {})
	if not (p is Dictionary):
		return {}
	var v: Variant = p.get(key, {})
	return v if v is Dictionary else {}


static func count(s: Dictionary, id: String) -> int:
	return int(_part(s, "own").get(id, 0))


static func owns(s: Dictionary, id: String) -> bool:
	return count(s, id) > 0


## How many of the machine's nine friends are found.
static func found(s: Dictionary) -> int:
	var n := 0
	for id: String in POOL:
		n += 1 if owns(s, id) else 0
	return n


static func plays(s: Dictionary, seat: String) -> int:
	return int(_part(s, "n").get(seat, 0))


static func hearts(s: Dictionary, seat: String) -> int:
	return clampi(int(_part(s, "hearts").get(seat, 0)), 0, LUCKY)


static func lucky(s: Dictionary, seat: String) -> bool:
	return hearts(s, seat) >= LUCKY


## The friend this seat carries on their head ("" for none).
static func fav(s: Dictionary, seat: String) -> String:
	var id := str(_part(s, "fav").get(seat, ""))
	return id if FRIENDS.has(id) and owns(s, id) else ""


## The gifts this seat has made to the partner (also the "seen" guard of a gift).
static func gifts(s: Dictionary, seat: String) -> int:
	return int(_gift(s, seat)[0])


static func gave_today(s: Dictionary, seat: String) -> bool:
	return gifts(s, seat) > 0 and int(_gift(s, seat)[1]) == int(s.get("day", 1))


## [gifts made, the game day of the last one]
static func _gift(s: Dictionary, seat: String) -> Array:
	var rec: Variant = _part(s, "gifts").get(seat, [])
	return rec if rec is Array and rec.size() == 2 else [0, 0]


## The five in this seat's machine. One this version cannot read becomes the first five again.
static func line(s: Dictionary, seat: String) -> Array:
	var l: Variant = _part(s, "line").get(seat, START_LINE)
	if not (l is Array) or l.size() != SLOTS.size():
		return START_LINE
	for id: Variant in l:
		if not POOL.has(id):
			return START_LINE
	return l


## Free plays a day: one, two once Flan lives here.
static func free_a_day(s: Dictionary) -> int:
	return 2 if owns(s, "flan") else 1


static func free_used(s: Dictionary, seat: String) -> int:
	var rec: Variant = _part(s, "free").get(seat, [])
	if rec is Array and rec.size() == 2 and int(rec[0]) == int(s.get("day", 1)):
		return int(rec[1])
	return 0


static func free_left(s: Dictionary, seat: String) -> int:
	return maxi(0, free_a_day(s) - free_used(s, seat))


static func cost(s: Dictionary, seat: String) -> int:
	return 0 if free_left(s, seat) > 0 else PRICE


## Flan's plate: 0 empty, 1 an egg, 2..9 the egg and 1..8 pats, HOME once Flan lives there.
static func plate_step(s: Dictionary) -> int:
	if owns(s, "flan"):
		return HOME
	var p: Variant = s.get("plush", {})
	return clampi(int(p.get("flan", 0)), 0, PATS) if p is Dictionary else 0


## Where the claw is `t` seconds into a play, -1..1: one sweep takes 1.6 s at first and 1.0 s at the end.
static func sweep_x(t: float) -> float:
	var cycles := 0.3125 * t + 0.0117 * t * t
	return 1.0 - 4.0 * absf(fposmod(cycles, 1.0) - 0.5)


## What a drop at `x` does to the five `ids`: {"result": "win", "near" or "miss", "slot": the nearest one}.
static func catch_at(ids: Array, x: float, sure := false) -> Dictionary:
	var slot := 0
	for i in SLOTS.size():
		if absf(x - float(SLOTS[i])) < absf(x - float(SLOTS[slot])):
			slot = i
	var d := absf(x - float(SLOTS[slot]))
	var w := float(WIDTH.get(FRIENDS[ids[slot]].rarity, 0.0))
	if sure or d <= w:
		return {"result": "win", "slot": slot}
	return {"result": "near" if d <= w + NEAR else "miss", "slot": slot}


## The prompt for a "plush" thing in the store: `pid` is "machine", "plate", or a friend on the shelf.
static func prompt(s: Dictionary, pid: String) -> String:
	if pid == "machine":
		return "[Click] Sungkit Machine   (%d/%d friends found)" % [found(s), POOL.size()]
	if pid == "buddy":
		return "[Click] Pet Flan ♥"
	if pid == "plate":
		var st := plate_step(s)
		if st == 0:
			return "An empty little plate. It smells of caramel."
		if st == HOME:
			return "[Click] Say hi to Flan ♥"
		return "[Click] Pat the plate   ♥ %d/%d" % [st - 1, PATS]
	return ("[Click] Squish %s" % str(FRIENDS[pid].name)) if FRIENDS.has(pid) else ""


# ------------------------------------------------------------------ the host's changes

static func _write(s: Dictionary) -> Dictionary:
	if not (s.get("plush") is Dictionary):
		s["plush"] = {}
	var p: Dictionary = s["plush"]
	for k in ["own", "line", "n", "hearts", "free", "fav", "gifts"]:
		if not (p.get(k) is Dictionary):
			p[k] = {}
	return p


## One drop of the claw. `seen`: how many plays this player had seen, so a double press is one play.
static func grab(s: Dictionary, seat: String, seen: int, x: float, rng: RandomNumberGenerator) -> Dictionary:
	if not TowerRules.SEATS.has(seat) or not is_finite(x):
		return {"result": "bad"}
	if seen != plays(s, seat):
		return {"result": "stale"}
	var price := cost(s, seat)
	if int(s.money) < price:
		return {"result": "money"}
	var ids := line(s, seat)
	var hit := catch_at(ids, clampf(x, -1.0, 1.0), lucky(s, seat))
	var id := str(ids[int(hit.slot)])
	var had := hearts(s, seat)
	var p := _write(s)
	if price == 0:
		p["free"][seat] = [int(s.get("day", 1)), free_used(s, seat) + 1]
	s.money = int(s.money) - price
	p["n"][seat] = seen + 1
	var out := {"result": str(hit.result), "slot": int(hit.slot), "id": id, "cost": price, "new": false, "back": 0}
	match str(hit.result):
		"win":
			out["new"] = not owns(s, id)
			p["own"][id] = count(s, id) + 1
			if not bool(out["new"]):
				s.money = int(s.money) + BACK
				out["back"] = BACK
			p["hearts"][seat] = 0
			p["line"][seat] = deal(s, rng)
		"near":
			p["hearts"][seat] = mini(had + 2, LUCKY)
		_:
			p["hearts"][seat] = mini(had + 1, LUCKY)
	out["hearts"] = int(p["hearts"][seat])
	return out


## Five different friends: rare ones come less, missing ones twice as often, and at least one missing one.
static func deal(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var bag := POOL.duplicate()
	var out := []
	while out.size() < SLOTS.size():
		var total := 0
		for id: String in bag:
			total += _weight(s, id)
		var roll := rng.randi_range(1, total)
		var pick := str(bag[0])
		for id: String in bag:
			roll -= _weight(s, id)
			if roll <= 0:
				pick = id
				break
		out.append(pick)
		bag.erase(pick)
	var missing := []
	var shown := false
	for id: String in POOL:
		if not owns(s, id):
			missing.append(id)
			shown = shown or out.has(id)
	if not missing.is_empty() and not shown:
		out[rng.randi_range(0, out.size() - 1)] = missing[rng.randi_range(0, missing.size() - 1)]
	return out


static func _weight(s: Dictionary, id: String) -> int:
	return int(WEIGHT[FRIENDS[id].rarity]) * (1 if owns(s, id) else 2)


static func set_fav(s: Dictionary, seat: String, id: String) -> String:
	if not TowerRules.SEATS.has(seat) or (id != "" and not owns(s, id)):
		return "none"
	_write(s)["fav"][seat] = id
	return "ok"


## A spare friend for the partner, once a game day: it goes on their head and both lucks grow.
## `seen`: the gifts this player had seen, so a double press is one gift.
static func give(s: Dictionary, seat: String, seen: int, id: String, partner_here: bool) -> String:
	if not TowerRules.SEATS.has(seat):
		return "bad"
	if seen != gifts(s, seat):
		return "stale"
	if not partner_here:
		return "alone"
	if not FRIENDS.has(id) or count(s, id) < 2:
		return "none"
	if gave_today(s, seat):
		return "day"
	var other: String = TowerRules.SEATS[1 - TowerRules.SEATS.find(seat)]
	var p := _write(s)
	p["own"][id] = count(s, id) - 1
	p["fav"][other] = id
	for k: String in [seat, other]:
		p["hearts"][k] = mini(hearts(s, k) + 1, LUCKY)
	p["gifts"][seat] = [seen + 1, int(s.get("day", 1))]
	return "ok"


## A click on Flan's plate. `seen`: the step the player saw; `carrying`: the box they hold; `ninth`: is_ninth().
static func plate(s: Dictionary, seen: int, carrying: String, ninth: bool) -> String:
	var st := plate_step(s)
	if seen != st:
		return "stale"
	if st == HOME:
		return "boop"
	if st == 0:
		if carrying != "itlog" and not ninth:
			return "empty"
		_write(s)["flan"] = 1
		return "egg"
	if st < PATS:
		_write(s)["flan"] = st + 1
		return "pat"
	_write(s)["own"]["flan"] = 1
	return "flan"


## Golden: three or more of a friend; Flan, who is only ever one, on a ninth.
static func golden(s: Dictionary, id: String, real_day: int) -> bool:
	return count(s, id) >= GOLDEN or (id == "flan" and owns(s, id) and is_ninth(s, real_day))


## golden() on this machine's calendar, as the plate reads it.
static func golden_now(s: Dictionary, id: String) -> bool:
	return golden(s, id, int(Time.get_date_dict_from_system().day))


## Is it a ninth, on the real calendar (`real_day`) or in the game's?
static func is_ninth(s: Dictionary, real_day: int) -> bool:
	return real_day == 9 or int(s.get("date", {}).get("d", 0)) == 9
