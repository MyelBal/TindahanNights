class_name ComboRules
extends RefCounted
## The suki combo: one streak of good sales shared by both players (only players' sales count, never the
## tindera's). A better streak pays a bonus on each sale; fast sales and tag teams fill a fever bar that
## makes a short stretch of the day extra generous and forgiving.
## State: s.combo = {"day", "n", "best", "pips", "last_seat", "last_clock", "fever_until"} (clock values, so nothing
## changes per tick). The line may be empty through no fault of theirs, so there is no time decay.

const FEVER_PIPS := 8
const FEVER_SEC := 20.0
const TAG_SEC := 12.0
## Pesos per sale for multipliers 1..5, before the store tier's price.
const BONUS := [0, 0, 3, 6, 10, 15]
const FEVER_MIN := 3


## The combo of today's day, made (or the line reset for a new day). Pips ride over midnight: a full bar from
## the daily gift opened at the summary is still full in the morning.
static func state(s: Dictionary) -> Dictionary:
	var c: Dictionary = s.get("combo", {})
	if c.is_empty() or int(c.get("day", -1)) != int(s.get("day", 0)):
		c = {"day": int(s.get("day", 0)), "n": 0, "best": int(c.get("best", 0)), "pips": int(c.get("pips", 0)),
			"last_seat": "", "last_clock": -1.0, "fever_until": 0.0}
		s["combo"] = c
	return c


## 1..5 from the streak.
static func mult(n: int) -> int:
	if n >= 15:
		return 5
	if n >= 10:
		return 4
	if n >= 6:
		return 3
	if n >= 3:
		return 2
	return 1


## Is the fever running? Read-only: it never makes a combo.
static func fever(s: Dictionary) -> bool:
	var c: Dictionary = s.get("combo", {})
	return int(c.get("day", -1)) == int(s.get("day", 0)) and float(s.get("clock", 0.0)) < float(c.get("fever_until", 0.0))


## How a request went: "good", "fast", "bad", or "" for anything that is not a sale and not a mistake (fail
## closed: an unknown action or result changes nothing). `r.result` is not always text (`buy` returns a bool).
static func judge(action: String, r: Dictionary) -> String:
	var res := str(r.get("result", ""))
	match action:
		"cash":
			if res == "ok":
				return "fast" if int(r.get("tip", 0)) > 0 else "good"
			return "bad" if res == "short" or res == "over" else ""
		"handover":
			if res == "exact":
				return "fast"
			return "bad" if res == "wrong" or res == "revealed" else ""
		"ewallet":
			if res == "ok":
				return "fast" if int(r.get("tip", 0)) > 0 else "good"
			if res == "caught":
				return "good"
			return "bad" if res == "scammed" or res == "wrongly_refused" else ""
		"utang":
			return "good" if res == "listed" else ""
	return ""


## A sale (or a shooed aswang) of the verdict "good" or "fast", or a mistake ("bad"). `seat` is who did it ("" =
## nobody in particular: never a tag team). `steps` is how far a sale climbs (2 in Bingo Hour).
## Returns {} when nothing changed, else {"n", "mult", "pesos", "tag", "fever" (just started), "broke" (the
## streak that was lost, 0 if none)}. The pesos are already in s.money and s.log.tips.
static func score(s: Dictionary, verdict: String, seat: String, steps := 1) -> Dictionary:
	if verdict != "good" and verdict != "fast" and verdict != "bad":
		return {}
	var c := state(s)
	var in_fever := fever(s)
	if verdict == "bad":
		var lost := int(c.n)
		if in_fever or lost == 0:
			return {}   # in fever a mistake does not break the streak
		c.n = 0
		return {"n": 0, "mult": 1, "pesos": 0, "tag": false, "fever": false, "broke": lost}
	var clock := float(s.get("clock", 0.0))
	var tag: bool = seat != "" and str(c.last_seat) != "" and str(c.last_seat) != seat \
		and clock - float(c.last_clock) <= TAG_SEC / StoreRules.DAY_SECONDS
	c.n = int(c.n) + maxi(1, steps) + (1 if tag else 0)
	c.best = maxi(int(c.best), int(c.n))
	c.last_seat = seat
	c.last_clock = clock
	var m := mult(int(c.n))
	var pay := int(BONUS[m])
	if in_fever:
		pay = maxi(FEVER_MIN, maxi(1, pay) * 3)
	var pesos := int(roundf(float(pay) * float(StoreTiers.tier(s).price)))
	if in_fever and pesos < FEVER_MIN:
		pesos = FEVER_MIN
	if pesos > 0:
		s.money = int(s.money) + pesos
		if s.has("log"):
			s.log["tips"] = int(s.log.get("tips", 0)) + pesos
	var started := false
	if not in_fever:
		c.pips = int(c.pips) + (1 if verdict == "fast" else 0) + (1 if tag else 0)
		if int(c.pips) >= FEVER_PIPS:
			c.pips = 0
			c.fever_until = clock + FEVER_SEC / StoreRules.DAY_SECONDS
			started = true
	return {"n": int(c.n), "mult": m, "pesos": pesos, "tag": tag, "fever": started, "broke": 0}


## A customer left angry: the streak is halved (rounded down). Nothing changes in fever, or at 0.
static func halve(s: Dictionary) -> Dictionary:
	var c := state(s)
	var lost := int(c.n)
	if fever(s) or lost == 0:
		return {}
	c.n = lost / 2
	return {"n": int(c.n), "mult": mult(int(c.n)), "pesos": 0, "tag": false, "fever": false, "broke": lost}


## The seventh daily gift: a full fever bar. The next good sale starts the fever.
static func fill_bar(s: Dictionary) -> void:
	state(s).pips = FEVER_PIPS
