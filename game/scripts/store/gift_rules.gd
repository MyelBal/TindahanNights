class_name GiftRules
extends RefCounted
## The daily gift: one per real calendar day, for both players. The host's clock decides (a guest's own clock
## must not), and "today is later than the last opening" means that winding the clock back gives nothing.
## State: s.gift = {"last": "YYYY-MM-DD", "n": gifts opened so far}. A missed day costs nothing: n just continues.

## What the gift is, by position in the week (the 1st, 2nd ... 7th since the count began).
const PESOS := {1: 150, 3: 250, 4: 300, 6: 400, 7: 700}
const TREATS_EACH := {2: 3, 5: 5}
const NINTH_PESOS := 999
const NINTH_HEARTS := 9


## A real "YYYY-MM-DD": anything else is not a date, so nothing is ever due on it (fail closed).
static func is_date(text: String) -> bool:
	if text.length() != 10 or text[4] != "-" or text[7] != "-":
		return false
	var y := text.substr(0, 4)
	var m := text.substr(5, 2)
	var d := text.substr(8, 2)
	if not (y.is_valid_int() and m.is_valid_int() and d.is_valid_int()):
		return false
	var mi := int(m)
	var di := int(d)
	return int(y) >= 2000 and mi >= 1 and mi <= 12 and di >= 1 and di <= 31


static func count(s: Dictionary) -> int:
	return maxi(0, int(s.get("gift", {}).get("n", 0)))


static func due(s: Dictionary, today: String) -> bool:
	if not is_date(today):
		return false
	var last := str(s.get("gift", {}).get("last", ""))
	return not is_date(last) or today > last


static func is_ninth(today: String) -> bool:
	return is_date(today) and today.substr(8, 2) == "09"


## The gift that opening number `n` (1-based) holds, before the store tier's multiplier.
static func slot(n: int) -> int:
	return (maxi(1, n) - 1) % 7 + 1


static func tier_mult(s: Dictionary) -> float:
	return 1.0 + 0.5 * float(maxi(1, int(s.get("store_tier", 1))) - 1)


## Opens today's gift. `seen`: the count the player saw on the button, so two taps (or both players at once) open
## one: the second finds the count moved on and gets "stale". "none": nothing is due.
## {"result": "ok"|"stale"|"none", "n": new count, "pesos", "treats": {kind: n}, "ninth", "fever"}
static func open(s: Dictionary, seen: int, today: String) -> Dictionary:
	if seen != count(s):
		return {"result": "stale"}
	if not due(s, today):
		return {"result": "none"}
	var n := count(s) + 1
	var ninth := is_ninth(today)
	var k := slot(n)
	var pesos := 0
	var treats := {}
	if ninth:
		pesos = NINTH_PESOS
	elif PESOS.has(k):
		pesos = int(roundf(float(PESOS[k]) * tier_mult(s)))
	if not ninth and TREATS_EACH.has(k):
		for kind in PetRules.TREAT_ORDER:
			treats[kind] = int(TREATS_EACH[k])
	s.money = int(s.get("money", 0)) + pesos
	if not treats.is_empty():
		if not s.has("treats"):
			s["treats"] = {}
		for kind in treats:
			s.treats[kind] = PetRules.treats(s, kind) + int(treats[kind])
	s["gift"] = {"last": today, "n": n}
	var full_bar := k == 7 and not ninth
	if full_bar:
		ComboRules.fill_bar(s)
	return {"result": "ok", "n": n, "pesos": pesos, "treats": treats, "ninth": ninth, "fever": full_bar}
