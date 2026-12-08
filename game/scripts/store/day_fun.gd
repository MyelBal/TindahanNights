class_name DayFun
extends RefCounted
## The day's extras (daily gift, suki combo, town events) as the one class GameState calls. Pure: every function
## takes the state and returns [[event name, data], ...] for GameState to emit.

const GIFT_CHECK_MS := 2000

static var _gift_check_ms := -GIFT_CHECK_MS
## Tests and screenshots: pretend it is this date (empty = the real one).
static var test_today := ""


## The host's calendar day as "YYYY-MM-DD".
static func today() -> String:
	return test_today if test_today != "" else Time.get_date_string_from_system()


## Every host frame in the day.
static func tick(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out := []
	_sync_gift_ready(s)
	out.append_array(EventRules.tick(s, rng))
	return out


## What the gift button shows. Checked every 2 s at most and written only when it changes, so a snapshot is not
## made dirty for nothing.
static func _sync_gift_ready(s: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now - _gift_check_ms < GIFT_CHECK_MS:
		return
	_gift_check_ms = now
	var ready := GiftRules.due(s, today())
	if bool(s.get("gift_ready", false)) != ready:
		s["gift_ready"] = ready


## A request's outcome: a sale or a mistake of a player moves the suki combo. The tindera's own sales never come
## through a request, so only players' work counts.
static func on_result(s: Dictionary, action: String, r: Dictionary, peer: int) -> Array:
	if str(s.get("phase", "")) != "day" or peer <= 0:
		return []
	if action == "pet" and str(r.get("result", "")) in ["ok", "bond_up"]:
		return EventRules.on_pet(s)
	var verdict := ComboRules.judge(action, r)
	if verdict == "":
		return []
	var res := ComboRules.score(s, verdict, str(peer), _climb(s))
	if verdict != "bad":
		_add_event_bonus(s, res)
	return _combo_events(res, peer)


## A running event's extra pesos on a player's sale, shown with the combo's own ("+₱9").
static func _add_event_bonus(s: Dictionary, res: Dictionary) -> void:
	var bonus := EventRules.sale_bonus(s)
	if bonus <= 0 or res.is_empty():
		return
	s.money = int(s.money) + bonus
	if s.has("log"):
		s.log["tips"] = int(s.log.get("tips", 0)) + bonus
	res["pesos"] = int(res.pesos) + bonus


## What StoreRules.tick reported: an angry leaver halves the streak, a shooed aswang counts as a sale of nobody in
## particular, a revealed one as a mistake. (A served aswang comes back as handover "revealed" through
## on_result, and GameState emits that reveal itself, so it is judged once.)
static func on_tick_event(s: Dictionary, name: String) -> Array:
	match name:
		"angry":
			return _combo_events(ComboRules.halve(s), 0)
		"aswang_left":
			return _combo_events(ComboRules.score(s, "good", "", _climb(s)), 0)
		"aswang_reveal":
			return _combo_events(ComboRules.score(s, "bad", ""), 0)
	return []


## How far a sale climbs: more in Bingo Hour.
static func _climb(s: Dictionary) -> int:
	return EventRules.climb(s)


static func _combo_events(res: Dictionary, peer: int) -> Array:
	if res.is_empty():
		return []
	res["peer"] = peer
	return [["combo_break" if int(res.broke) > 0 else "combo_step", res.merged({"from": int(res.broke)})]]
