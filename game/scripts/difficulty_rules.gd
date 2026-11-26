class_name DifficultyRules
extends RefCounted
## How hard the nights are, picked by the host on the host screen (HostSetup): creature HP and the damage they
## do to the store and the houses (NightDirector multiplies both). s.difficulty; an unknown level reads as
## normal (fail closed to the designed game, never to an easier or harder one by accident).

const ORDER := ["easy", "normal", "hard"]
const LEVELS := {
	"easy": {"name": "Easy", "hp": 0.75, "dmg": 0.75, "blurb": "Creatures have less HP and hit the store softer. For learning the nights."},
	"normal": {"name": "Normal", "hp": 1.0, "dmg": 1.0, "blurb": "The nights as designed."},
	"hard": {"name": "Hard", "hp": 1.3, "dmg": 1.25, "blurb": "Creatures have 30% more HP and hit the store harder."},
}


static func id(s: Dictionary) -> String:
	var d := str(s.get("difficulty", "normal"))
	return d if LEVELS.has(d) else "normal"


static func hp_mult(s: Dictionary) -> float:
	return float(LEVELS[id(s)].hp)


static func dmg_mult(s: Dictionary) -> float:
	return float(LEVELS[id(s)].dmg)


## Host: set the level. "ok", or "bad" for an unknown one (nothing changes).
static func set_level(s: Dictionary, level: String) -> String:
	if not LEVELS.has(level):
		return "bad"
	s.difficulty = level
	return "ok"
