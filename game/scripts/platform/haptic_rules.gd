class_name HapticRules
extends RefCounted
## What the phone's motor does at each moment (Touch.feel). A pattern is a list of pulses
## [delay_ms, length_ms, strength 0..1]; an unknown name is no pattern.

const PATTERNS := {
	"sale": [[0, 18, 0.35], [70, 28, 0.55]],
	"wrong": [[0, 45, 0.5]],
	"kill": [[0, 12, 0.3]],
	"store_hit": [[0, 40, 0.5]],
	"wave": [[0, 60, 0.4], [140, 60, 0.6]],
	"boss": [[0, 200, 0.9]],
	"dawn": [[0, 25, 0.3], [120, 25, 0.3], [240, 60, 0.5]],
	"love": [[0, 30, 0.4], [120, 45, 0.6]],
	"heartbeat": [[0, 28, 0.45], [110, 18, 0.3]],
	"scare": [[0, 420, 1.0]],
}
## Two patterns closer than this blur into one long buzz, so the later one is dropped.
const GAP_MS := 90
## The store is hit many times a second in a bad wave.
const STORE_HIT_GAP_MS := 1000


static func pattern(name: String) -> Array:
	return PATTERNS.get(name, [])


## The pattern a game event deserves on the phone of player `me` ("" for none).
static func for_event(name: String, data: Dictionary, me: int) -> String:
	match name:
		"kill":
			return "kill" if int(data.get("by", 0)) == me else ""
		"store_hit", "wave", "dawn":
			return name
		"boss_arrive", "final_boss":
			return "boss"
		"result":
			if int(data.get("peer", 0)) != me:
				return ""
			var result := str(data.get("result", ""))
			match str(data.get("action", "")):
				"cash", "ewallet":
					if result == "ok":
						return "sale"
					return "" if result in ["over", "caught", "refused"] else "wrong"
				"handover":
					return "wrong" if result == "wrong" else ""
				"pet":
					return "love" if result == "bond_up" else ""
	return ""
