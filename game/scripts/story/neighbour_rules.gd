class_name NeighbourRules
extends RefCounted
## Three neighbours of the barangay who tell a little story, one step a day, when you serve them happily.
## Host-only state in GameState.s (all read with a default, so old saves load):
##   story_steps {id: 0..3}, story_days {id: day of the last step}, story_sent {id: day they were sent in},
##   story_keepsakes [ids]. Pure rules: the nodes that show the lines are in neighbour_watch.gd.

const FIRST_DAY := 2        # story i starts on game day FIRST_DAY + i
const STEPS := 3
const GIFT_PESOS := 150
const SPOT := 3             # one customer in SPOT (by id) is the neighbour, so no dice are rolled

const STORIES := [
	{"id": "radio", "name": "Lola Pilar", "keepsake": "radio", "lines": [
		"My little radio went quiet. It has played our song since the wedding.",
		"Mang Kanor opened it up. A gecko lives in there! One part to go.",
		"It sings again! I got a new one, so you keep this. A song needs two."]},
	{"id": "puppy", "name": "Totoy", "keepsake": "slipper", "lines": [
		"Something cries under our steps. Mama says aswang. But it wagged at me!",
		"It's a puppy! She ate my slipper. So her name is Tsinelas.",
		"Mama said she can stay! Tsinelas wants you to have the slipper."]},
	{"id": "crush", "name": "Kuya Ben", "keepsake": "caps", "lines": [
		"Two sodas, please. One is for... nobody. Do I look nervous?",
		"I gave Ate Joy the soda. She said thanks. She said MY NAME.",
		"She asked me to the plaza! Here: two bottle caps, one hers, one mine."]},
]

## Every keepsake, in the order they hang over the window: [id, name].
const KEEPSAKES := [
	["lantern", "Ninth-night lantern"], ["radio", "Lola's little radio"],
	["slipper", "The chewed slipper"], ["caps", "Two bottle caps"],
]


static func _dict(s: Dictionary, key: String) -> Dictionary:
	if not s.get(key, null) is Dictionary:
		s[key] = {}
	return s[key]


static func story_index(id: String) -> int:
	for i in STORIES.size():
		if STORIES[i].id == id:
			return i
	return -1


## Steps told so far for a story, clamped 0..3 (a broken save cannot run past the end).
static func steps(s: Dictionary, id: String) -> int:
	var d: Variant = s.get("story_steps", {})
	return clampi(int(d.get(id, 0)), 0, STEPS) if d is Dictionary else 0


static func _day_of(s: Dictionary, key: String, id: String) -> int:
	var d: Variant = s.get(key, {})
	return int(d.get(id, -1)) if d is Dictionary else -1


## True when story i has begun, is unfinished and has not moved today.
static func _can_move(s: Dictionary, i: int) -> bool:
	var day := int(s.get("day", 0))
	var id: String = STORIES[i].id
	return day >= FIRST_DAY + i and steps(s, id) < STEPS and _day_of(s, "story_days", id) != day


## The name a new customer should have: a neighbour with a story to tell (at most once a day each), else the
## name the customer already has. Harbor, disguised aswang and most customers keep their own.
static func guest(s: Dictionary, c: Dictionary) -> String:
	var own := str(c.get("name", ""))
	if bool(c.get("disguised", false)) or TownRules.id(s) != "barangay" or int(c.get("id", 1)) % SPOT != 0:
		return own
	var day := int(s.get("day", 0))
	for i in STORIES.size():
		var id: String = STORIES[i].id
		if _can_move(s, i) and _day_of(s, "story_sent", id) != day:
			_dict(s, "story_sent")[id] = day
			return STORIES[i].name
	return own


## Host: a happy visit by `name`. Moves that neighbour's story one step (once a day) and returns its id, else "".
## The third step hangs the keepsake and pays the gift, in this same call.
static func served(s: Dictionary, name: String) -> String:
	if TownRules.id(s) != "barangay":
		return ""
	for i in STORIES.size():
		if STORIES[i].name != name or not _can_move(s, i):
			continue
		var id: String = STORIES[i].id
		var n := steps(s, id) + 1
		_dict(s, "story_steps")[id] = n
		_dict(s, "story_days")[id] = int(s.get("day", 0))
		if n == STEPS:
			add_keepsake(s, str(STORIES[i].keepsake))
			s.money = int(s.get("money", 0)) + GIFT_PESOS
			if s.get("log", null) is Dictionary:   # counted as a tip so the closing screen's lines still add up
				s.log.tips = int(s.log.get("tips", 0)) + GIFT_PESOS
		return id
	return ""


static func add_keepsake(s: Dictionary, id: String) -> void:
	if not s.get("story_keepsakes", null) is Array:
		s.story_keepsakes = []
	if not s.story_keepsakes.has(id):
		s.story_keepsakes.append(id)


## The keepsake ids this save holds that we know (unknown ids are ignored), in the shelf's order.
static func keepsakes(s: Dictionary) -> Array:
	var have: Variant = s.get("story_keepsakes", [])
	var out := []
	if have is Array:
		for k in KEEPSAKES:
			if (have as Array).has(k[0]):
				out.append(k[0])
	return out


static func keepsake_name(id: String) -> String:
	for k in KEEPSAKES:
		if k[0] == id:
			return k[1]
	return ""
