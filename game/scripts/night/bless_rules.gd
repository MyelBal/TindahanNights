class_name BlessRules
extends RefCounted
## Blessings: the charms each player picks, a card at a time, while a night's fight goes on (BlessDirector deals the
## cards, BlessHud shows them, BlessHooks makes the host-side ones work). Pure: every function reads `s.bless`
## (`s.get("bless", {})`: an old save, a menu or a bad seat answers "no charm") and the host alone writes it.
##   s.bless = {"round": int, "got": {seat: {id: stacks}}, "offer": {seat: {"n": int, "ids": [..]}}, "jack": int}
## Seats ("host" / "guest", TowerRules.seat) keep a player's charms over a reconnect.

## Seconds to choose before the host picks the rarest card.
const PICK_SEC := 10.0
const ORDER: Array[String] = [
	"sharp", "quick", "pockets", "barong", "coins", "lugaw", "eagle",
	"santelmo", "icecandy", "bamboo", "cracker", "parol", "hands",
	"twin", "thunder", "angel", "hearts",
]
## The charm ids live only in s.bless: "santelmo" is also a creature, so never use these in a creature match.
const CHARMS := {
	"sharp": {"name": "Sharp Rounds", "rarity": "common", "max": 5, "text": "+18% gun damage", "icon": "bullet"},
	"quick": {"name": "Quick Fingers", "rarity": "common", "max": 4, "text": "+14% fire rate", "icon": "clock"},
	"pockets": {"name": "Deep Pockets", "rarity": "common", "max": 3, "text": "+35% magazine, faster reload", "icon": "reload"},
	"barong": {"name": "Thick Barong", "rarity": "common", "max": 4, "text": "10% less damage taken", "icon": "lock"},
	"coins": {"name": "Lucky Coins", "rarity": "common", "max": 4, "text": "Your kills pay +20%", "icon": "coin"},
	"lugaw": {"name": "Warm Lugaw", "rarity": "common", "max": 3, "text": "Heal 4 HP on your kill", "icon": "heal"},
	"eagle": {"name": "Eagle Eye", "rarity": "common", "max": 4, "text": "8% chance of a x2.5 hit", "icon": "target"},
	"santelmo": {"name": "Santelmo Rounds", "rarity": "rare", "max": 3, "text": "Bullets burn: 8 a second, 3 s", "icon": "lechon"},
	"icecandy": {"name": "Ice Candy", "rarity": "rare", "max": 3, "text": "Bullets slow 20% (+10% a stack)", "icon": "snow"},
	"bamboo": {"name": "Piercing Bamboo", "rarity": "rare", "max": 2, "text": "Bullets pass through 1 more", "icon": "bolo"},
	"cracker": {"name": "Firecracker Heart", "rarity": "rare", "max": 3, "text": "Your kills explode", "icon": "paputok"},
	"parol": {"name": "Parol Light", "rarity": "rare", "max": 3, "text": "All towers +12% damage", "icon": "parol"},
	"hands": {"name": "Helping Hands", "rarity": "rare", "max": 3, "text": "Your kill repairs the store 1 HP", "icon": "build"},
	"twin": {"name": "Twin Shot", "rarity": "epic", "max": 2, "text": "One more bullet per shot", "icon": "burst"},
	"thunder": {"name": "Thunder Charm", "rarity": "epic", "max": 2, "text": "Every 8th hit calls lightning", "icon": "kidlat"},
	"angel": {"name": "Guardian Angel", "rarity": "epic", "max": 2, "text": "Once a night, get up at half HP", "icon": "wizard"},
	"hearts": {"name": "Two Hearts", "rarity": "epic", "max": 1, "text": "Both hit 25% harder when near", "icon": "heart"},
}
## What the two of you hold together (both seats added) wakes these.
const SYNERGIES := {
	"fireworks": {"needs": ["santelmo", "cracker"], "name": "Fiesta Fireworks", "text": "Explosions stronger, wider, burning"},
	"halohalo": {"needs": ["icecandy", "thunder"], "name": "Halo-halo Storm", "text": "Lightning freezes and leaps more"},
	"jackpot": {"needs": ["coins", "eagle"], "name": "Jackpot", "text": "Every critical hit drops a peso"},
	"homecook": {"needs": ["lugaw", "hands"], "name": "Home Cooking", "text": "Your kill heal reaches your partner"},
}
const RARITIES := ["common", "rare", "epic"]
## The creatures' HP grows this much per round past the first (boss excluded): the charms must not make late nights soft.
const FOE_STEP := 0.03
const JACKPOT_MAX := 80
const SEATS := ["host", "guest"]
## This machine's 1-3 keys are picking a card: the gun keys wait (BlessHud sets it).
static var keys_busy := false


static func fresh() -> Dictionary:
	return {"round": 0, "got": {}, "offer": {}, "jack": 0}


## Does a card round start at this wave? Only in the Endless Siege, every wave. The story's nights deal no cards
## (user 2026-12-08: "I don't like these here, maybe in a different game mode").
static func round_due(s: Dictionary, wave: int) -> bool:
	return wave >= 1 and s.get("mode", "") is String and s.get("mode", "") == "siege"


## Who plays: the host, and the guest when two are in.
static func seats(s: Dictionary) -> Array:
	var out: Array = ["host"]
	var peers = s.get("peers", [])
	if peers is Array and (peers as Array).size() > 1:
		out.append("guest")
	return out


static func _bless(s: Dictionary) -> Dictionary:
	var b = s.get("bless", {})
	return b if b is Dictionary else {}


static func stacks(s: Dictionary, seat: String, id: String) -> int:
	if not CHARMS.has(id) or not SEATS.has(seat):
		return 0
	var got = _bless(s).get("got", {})
	if not (got is Dictionary) or not (got as Dictionary).has(seat) or not (got[seat] is Dictionary):
		return 0
	return clampi(int(got[seat].get(id, 0)), 0, int(CHARMS[id].max))


## Both seats added.
static func team(s: Dictionary, id: String) -> int:
	return stacks(s, "host", id) + stacks(s, "guest", id)


static func synergy(s: Dictionary, id: String) -> bool:
	if not SYNERGIES.has(id):
		return false
	for need in SYNERGIES[id].needs:
		if team(s, need) <= 0:
			return false
	return true


static func rarity_rank(id: String) -> int:
	return RARITIES.find(str(CHARMS.get(id, {}).get("rarity", "common")))


static func round_no(s: Dictionary) -> int:
	return int(_bless(s).get("round", 0))


## Up to three different cards for `seat`: odds 60 / 30 / 10 (45 / 37 / 18 from round 5), round 5 always holds a rare or
## epic when one is left, and a charm at its maximum is never offered.
static func make_offer(s: Dictionary, seat: String, round_n: int, rng: RandomNumberGenerator) -> Array:
	var weights := [45, 37, 18] if round_n >= 5 else [60, 30, 10]
	var left: Array[String] = []
	for id in ORDER:
		if stacks(s, seat, id) < int(CHARMS[id].max):
			left.append(id)
	var out: Array = []
	while out.size() < 3 and not left.is_empty():
		var pick := _draw(left, weights, rng)
		out.append(pick)
		left.erase(pick)
	if round_n == 5 and not out.is_empty() and not out.any(func(id: String) -> bool: return rarity_rank(id) > 0):
		var better := left.filter(func(id: String) -> bool: return rarity_rank(id) > 0)
		if not better.is_empty():
			out[out.size() - 1] = better[rng.randi_range(0, better.size() - 1)]
	return out


## One card out of `pool`: a rarity by `weights` among those the pool still has, then a random card of it.
static func _draw(pool: Array[String], weights: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for r in RARITIES.size():
		if pool.any(func(id: String) -> bool: return rarity_rank(id) == r):
			total += int(weights[r])
	var roll := rng.randi_range(0, maxi(0, total - 1))
	var rank := 0
	for r in RARITIES.size():
		if not pool.any(func(id: String) -> bool: return rarity_rank(id) == r):
			continue
		if roll < int(weights[r]):
			rank = r
			break
		roll -= int(weights[r])
	var of_rank := pool.filter(func(id: String) -> bool: return rarity_rank(id) == rank)
	return of_rank[rng.randi_range(0, of_rank.size() - 1)]


## A new round: every seat gets its own three cards under the round's number.
static func open_round(s: Dictionary, rng: RandomNumberGenerator) -> void:
	if not (s.get("bless", null) is Dictionary):
		s["bless"] = fresh()
	var b: Dictionary = s.bless
	b["round"] = int(b.get("round", 0)) + 1
	b["offer"] = {}
	if not (b.get("got", null) is Dictionary):
		b["got"] = {}
	for seat in seats(s):
		var ids := make_offer(s, seat, int(b.round), rng)
		if not ids.is_empty():
			b.offer[seat] = {"n": int(b.round), "ids": ids}


## `seat`'s open offer, or {}.
static func offer(s: Dictionary, seat: String) -> Dictionary:
	var o = _bless(s).get("offer", {})
	if not (o is Dictionary) or not (o as Dictionary).has(seat):
		return {}
	var mine = o[seat]
	if not (mine is Dictionary) or not (mine.get("ids", null) is Array):
		return {}
	return mine


## Take card `index` of offer `n`. "stale": no such open offer (a second tap lands here, because picking erases it),
## "bad": the seat or the card is not real. `synergy` names a synergy this very pick completed ("" otherwise).
static func pick(s: Dictionary, seat: String, n: int, index: int) -> Dictionary:
	if not SEATS.has(seat):
		return {"result": "bad", "id": "", "stacks": 0, "synergy": ""}
	var o := offer(s, seat)
	if o.is_empty() or int(o.get("n", -1)) != n:
		return {"result": "stale", "id": "", "stacks": 0, "synergy": ""}
	var ids: Array = o.ids
	if index < 0 or index >= ids.size() or not CHARMS.has(str(ids[index])):
		return {"result": "bad", "id": "", "stacks": 0, "synergy": ""}
	return _take(s, seat, str(ids[index]))


## Give `seat` one stack of `id` and close its offer.
static func _take(s: Dictionary, seat: String, id: String) -> Dictionary:
	var before := {}
	for k in SYNERGIES:
		before[k] = synergy(s, k)
	var b: Dictionary = s.bless
	if not (b.get("got", null) is Dictionary):
		b["got"] = {}
	if not (b.got.get(seat, null) is Dictionary):
		b.got[seat] = {}
	var now := mini(int(CHARMS[id].max), stacks(s, seat, id) + 1)
	b.got[seat][id] = now
	(b.offer as Dictionary).erase(seat)
	var made := ""
	for k in SYNERGIES:
		if not before[k] and synergy(s, k):
			made = k
	return {"result": "ok", "id": id, "stacks": now, "synergy": made}


## Index of the rarest card, the leftmost on a tie (the host's pick for a player who did not choose). -1 for none.
static func auto_index(ids: Array) -> int:
	var best := -1
	var rank := -1
	for i in ids.size():
		var r := rarity_rank(str(ids[i]))
		if r > rank:
			rank = r
			best = i
	return best


## Close every open offer by picking for whoever has not chosen. Returns [[seat, pick result], ...] for the "ok" ones.
static func auto_all(s: Dictionary) -> Array:
	var out: Array = []
	for seat in SEATS:
		var o := offer(s, seat)
		if o.is_empty():
			continue
		var i := auto_index(o.ids)
		var r := pick(s, seat, int(o.n), i) if i >= 0 else {"result": "bad"}
		if r.result != "ok":
			(s.bless.offer as Dictionary).erase(seat)   # never leave a broken offer standing
		else:
			out.append([seat, r])
	return out


## Would taking `id` complete a synergy for the couple? Its id, else "" (the card's gold COMBO line).
static func completes(s: Dictionary, seat: String, id: String) -> String:
	if stacks(s, seat, id) >= int(CHARMS.get(id, {}).get("max", 0)):
		return ""
	for k in SYNERGIES:
		if synergy(s, k) or not (SYNERGIES[k].needs as Array).has(id):
			continue
		var other := str(SYNERGIES[k].needs[1] if SYNERGIES[k].needs[0] == id else SYNERGIES[k].needs[0])
		if team(s, other) > 0:
			return k
	return ""


# --- What the charms do ---------------------------------------------------------------

## `st` (GunRules.stats) with `peer`'s charms on: damage, rate, magazine, reload, pierce and the twin's extra bullet.
## Edits and returns `st`; no charm, or a peer that is no player, leaves it as it was.
static func gun(s: Dictionary, peer: int, st: Dictionary) -> Dictionary:
	if peer <= 0 or not (s.get("bless", null) is Dictionary):
		return st
	var seat := TowerRules.seat(peer)
	var sharp := stacks(s, seat, "sharp")
	var quick := stacks(s, seat, "quick")
	var pockets := stacks(s, seat, "pockets")
	var twin := stacks(s, seat, "twin")
	st.dmg = int(round(float(st.dmg) * (1.0 + 0.18 * sharp)))
	st.rate = float(st.rate) * (1.0 + 0.14 * quick)
	st.mag = int(round(float(st.mag) * (1.0 + 0.35 * pockets)))
	st.reload = float(st.reload) * pow(0.88, pockets)
	st.pierce = int(st.pierce) + stacks(s, seat, "bamboo")
	if twin > 0:   # each of the extra bullets is weaker: one shot's total is the old damage plus 45% a stack
		var p := int(st.pellets)
		st.pellets = p + twin
		st.dmg = maxi(1, int(round(float(st.dmg) * (p + 0.45 * twin) / float(p + twin))))
		st.spread = maxf(float(st.spread), 4.0)
	return st


## Damage a player takes with their Thick Barong on: never below 1.
static func hurt(s: Dictionary, peer: int, dmg: int) -> int:
	var b := stacks(s, TowerRules.seat(peer), "barong") if peer > 0 else 0
	return maxi(1, int(round(float(dmg) * (1.0 - 0.1 * b))))


## Creature HP: +3% a card round (bosses are left alone by the caller).
static func foe_mult(s: Dictionary) -> float:
	return 1.0 + FOE_STEP * maxi(0, round_no(s) - 1)


## A kill's pay with the killer's Lucky Coins; a tower or a trap (peer <= 0) pays the base.
static func coins(s: Dictionary, peer: int, base: int) -> int:
	if peer <= 0:
		return base
	return int(round(float(base) * (1.0 + 0.2 * stacks(s, TowerRules.seat(peer), "coins"))))


## The firecracker's explosion for `seat`: {"dmg", "radius", "burn"}; dmg 0 without the charm.
static func blast(s: Dictionary, seat: String, max_hp: int) -> Dictionary:
	var c := stacks(s, seat, "cracker")
	if c <= 0:
		return {"dmg": 0, "radius": 0.0, "burn": false}
	var dmg := minf(150.0, (10.0 + 0.2 * float(max_hp)) * (1.0 + 0.4 * (c - 1)))
	var radius := 2.5
	var fire := synergy(s, "fireworks")
	if fire:
		dmg = minf(150.0 * 1.5, dmg * 1.5)
		radius += 1.0
	return {"dmg": int(round(dmg)), "radius": radius, "burn": fire}


## Every Nth bullet hit calls lightning: 8, or 6 at two stacks.
static func thunder_every(st: int) -> int:
	return 6 if st >= 2 else 8


## Chance a bullet of this peer hits for x2.5 (Eagle Eye).
static func crit_chance(s: Dictionary, peer: int) -> float:
	return 0.08 * stacks(s, TowerRules.seat(peer), "eagle") if peer > 0 else 0.0


## Two Hearts: `mode` "near" (the two within 8 m: x1.25 for both), "alone" (a solo night: x1.12 always), else 1.
static func hearts_mult(s: Dictionary, mode: String) -> float:
	if team(s, "hearts") <= 0:
		return 1.0
	return 1.25 if mode == "near" else (1.12 if mode == "alone" else 1.0)


## The towers' damage with Parol Light (both seats' stacks).
static func tower_mult(s: Dictionary) -> float:
	return 1.0 + 0.12 * team(s, "parol")


## Santelmo's burn per second and Ice Candy's slow share for this peer (0 without the charm).
static func burn_dps(s: Dictionary, peer: int) -> float:
	return 8.0 * stacks(s, TowerRules.seat(peer), "santelmo") if peer > 0 else 0.0


static func slow_amount(s: Dictionary, peer: int) -> float:
	var c := stacks(s, TowerRules.seat(peer), "icecandy") if peer > 0 else 0
	return 0.1 + 0.1 * c if c > 0 else 0.0


## May the Jackpot drop another peso tonight?
static func jackpot_open(s: Dictionary) -> bool:
	return synergy(s, "jackpot") and int(_bless(s).get("jack", 0)) < JACKPOT_MAX
