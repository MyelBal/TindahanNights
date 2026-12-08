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
static func tick(s: Dictionary, _rng: RandomNumberGenerator) -> Array:
	var out := []
	_sync_gift_ready(s)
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
