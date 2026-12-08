class_name StreakRules
extends RefCounted
## Kill streaks and the couple's Perfect Pair: the numbers and choices. Pure; the host counts (ActionFeel), so
## both screens agree and a client cannot invent a streak.

const WINDOW := 4.0
const NIGHT_CAP := 300
const PAIR_PAY := 25
const PAIR_CD := 20.0
const PAIR_WINDOW := 3.0
const PAIR_MIN := 6
## Past the last tier it is paid and shown again every this many kills.
const LEGEND_EVERY := 10
const TIERS := [
	{"n": 2, "text": "Double!", "color": Color("fff4d6"), "pay": 0},
	{"n": 3, "text": "Triple!", "color": Color("ffe08a"), "pay": 0},
	{"n": 5, "text": "Rampage!", "color": Color("ffd166"), "pay": 10},
	{"n": 8, "text": "Unstoppable!", "color": Color("ff9a3c"), "pay": 20},
	{"n": 12, "text": "Night Guard!", "color": Color("ff6b6b"), "pay": 35},
	{"n": 16, "text": "Tanod Captain!", "color": Color("ff7ad9"), "pay": 50},
	{"n": 20, "text": "BARANGAY LEGEND!", "color": Color("7df9ff"), "pay": 100},
]


## A player's kill at `now` (s). `book`: {by: {"n", "t"}}, changed in place. Returns the streak's length.
static func add(book: Dictionary, by: int, now: float) -> int:
	var e: Dictionary = book.get(by, {})
	var n := 1
	if not e.is_empty() and now - float(e.t) <= WINDOW:
		n = int(e.n) + 1
	book[by] = {"n": n, "t": now}
	return n


## The place in TIERS reached at exactly `n` kills, or -1 (30, 40... are the last tier again).
static func tier_index(n: int) -> int:
	var last := TIERS.size() - 1
	if n > int(TIERS[last].n):
		return last if (n - int(TIERS[last].n)) % LEGEND_EVERY == 0 else -1
	for i in TIERS.size():
		if int(TIERS[i].n) == n:
			return i
	return -1


static func tier_at(n: int) -> Dictionary:
	var i := tier_index(n)
	return TIERS[i] if i >= 0 else {}


## Two players both killing just now, with enough between them. (The caller keeps PAIR_CD.)
static func pair(book: Dictionary, now: float) -> bool:
	var players := 0
	var total := 0
	for e: Dictionary in book.values():
		if now - float(e.t) <= PAIR_WINDOW:
			players += 1
			total += int(e.n)
	return players >= 2 and total >= PAIR_MIN


## What may still be paid tonight out of `pay`.
static func allowed(paid: int, pay: int) -> int:
	return clampi(pay, 0, maxi(0, NIGHT_CAP - paid))
