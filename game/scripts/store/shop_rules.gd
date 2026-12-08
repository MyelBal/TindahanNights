class_name ShopRules
extends RefCounted
## The walk-in shops in the neighbors' houses (user test 2026-11-27 round 6: "shops you walk into in the four
## houses, open by day, closed at night"). Each house sells one kind of thing through the purchase screen that
## already sells it, opened on just that kind: walk up to the door, [F] Enter. The closing screen's tabs and the
## armory still sell everything too. Houses still get raided at night (HouseRules); the shops are shut then.

## [house index in HouseRules.HOUSES, shop id, sign, what it sells]. The id picks the screen (StoreUI.open_shop).
const SHOPS := [
	{"house": 0, "id": "pets", "name": "Aling Nena's Pet Corner", "sells": "pet treats"},
	{"house": 1, "id": "guns", "name": "Mang Kanor's Armory", "sells": "guns, armor and gear"},
	{"house": 2, "id": "towers", "name": "Lola Pilar's Tower Works", "sells": "towers and blueprints"},
	{"house": 3, "id": "vehicles", "name": "Kuya Ben's Garage", "sells": "bikes and cars"},
]
## Short names for the map's legend.
const MAP_LABEL := {"pets": "Pets", "guns": "Guns", "towers": "Towers", "vehicles": "Garage"}
## The phases the shops are open in: by day (and at closing time) and at dawn. Any other phase, including one
## this list does not know, is closed (fail closed).
const OPEN_PHASES := ["day", "summary", "dawn"]
## The phases the players are in town (the doors and signs are there; at night they say closed).
const TOWN_PHASES := ["day", "summary", "dawn", "night"]
## How close to the door (metres, on the ground) the [F] prompt shows.
const DOOR_RANGE := 2.6
## The signboard's middle and its height (metres): the two lines (name, OPEN/CLOSED) sit between the door's top
## and every house's eave. Lola Pilar's walls stop at 2.5 m (TownBuilder.HOUSES: 10 voxels of 0.25 m); a sign
## centred at 2.45 m put the name line under her roof, so only OPEN showed.
const SIGN_Y := 2.17
const SIGN_H := 0.5
## The door drawn on the wall (metres): under the sign.
const DOOR_SIZE := Vector2(1.0, 1.85)
## The door stands this far out from the wall, on the side that faces the store.
const DOOR_OUT := 0.7


static func is_open(phase: String) -> bool:
	return OPEN_PHASES.has(phase)


## The shop's door: the middle of the house wall that faces the store (the town's centre), just outside it.
static func door(i: int) -> Vector3:
	var r: Rect2 = HouseRules.HOUSES[int(SHOPS[i].house)].rect
	var c := r.get_center()
	if absf(c.x) >= absf(c.y):   # east or west of the store: the door is on the wall facing x = 0
		var x := r.position.x + r.size.x + DOOR_OUT if c.x < 0.0 else r.position.x - DOOR_OUT
		return Vector3(x, 0.0, c.y)
	var z := r.position.y + r.size.y + DOOR_OUT if c.y < 0.0 else r.position.y - DOOR_OUT
	return Vector3(c.x, 0.0, z)


## The way shop i's door faces (a unit vector on the ground, out of the house toward the store).
static func facing(i: int) -> Vector3:
	var c: Vector2 = (HouseRules.HOUSES[int(SHOPS[i].house)].rect as Rect2).get_center()
	var d := door(i)
	if absf(c.x) >= absf(c.y):   # the same wall door() picks
		return Vector3(signf(d.x - c.x), 0.0, 0.0)
	return Vector3(0.0, 0.0, signf(d.z - c.y))


## The shop whose door `pos` stands at, or -1.
static func near(pos: Vector3) -> int:
	for i in SHOPS.size():
		var d := door(i)
		if Vector2(pos.x - d.x, pos.z - d.z).length() <= DOOR_RANGE:
			return i
	return -1


## Whether a look from `from` along `dir` (a unit vector) lands on shop i's door or the sign over it (a phone
## tap). A little wider than the door that is drawn: a thumb is not a mouse.
static func ray_hits_door(i: int, from: Vector3, dir: Vector3) -> bool:
	var f := facing(i)
	var face := door(i) - f * DOOR_OUT   # on the wall, at the ground
	var toward := -dir.dot(f)
	if toward < 0.05:   # looking along the wall or away from it
		return false
	var t := (from - face).dot(f) / toward
	if t <= 0.0:
		return false
	var at := from + dir * t - face
	var side := absf(at.dot(f.cross(Vector3.UP)))
	return side <= DOOR_SIZE.x * 0.5 + 0.4 and at.y >= -0.3 and at.y <= SIGN_Y + SIGN_H


## The shop with this id ({} if none).
static func by_id(id: String) -> Dictionary:
	for sh in SHOPS:
		if sh.id == id:
			return sh
	return {}


## The signboard over shop i's door.
static func sign_text(i: int, phase: String) -> String:
	return "%s\n%s" % [SHOPS[i].name, "OPEN" if is_open(phase) else "CLOSED"]


## What the prompt at shop i's door says in this phase.
static func prompt(i: int, phase: String) -> String:
	var sh: Dictionary = SHOPS[i]
	if is_open(phase):
		return "[F] Enter %s  (%s)" % [sh.name, sh.sells]
	return "%s: closed at night. Open by day." % sh.name


## What a walk-in shop says when it has nothing to sell right now, from the real rules: {} when it has stock,
## else {"title", "body"}. Pets: treats are for the pets that live in the store, and they move in on their
## unlock day (PetRules); the cat and the chick must be rescued from the forest or find their way home.
## Garage: opens after the first memory (VehicleRules.shop_open).
static func empty_state(id: String, s: Dictionary) -> Dictionary:
	match id:
		"pets":
			if not (s.get("pets", {}) as Dictionary).is_empty():
				return {}
			var first := 1 << 30
			for pid in PetRules.ORDER:
				first = mini(first, int(PetRules.PETS[pid].unlock_day))
			var names: Array = PetRules.ORDER.filter(func(p): return int(PetRules.PETS[p].unlock_day) == first) \
				.map(func(p): return str(PetRules.PETS[p].name))
			var rescue_names: Array = PetRules.RESCUE.map(func(p): return str(PetRules.PETS[p].name))
			return {"title": "No pets yet",
				"body": "%s move into the store on day %d. Then Aling Nena stocks treats for them. Strays like %s wait in the forest: rescue one on an expedition and it gets treats too." % [
					" and ".join(names), first, " and ".join(rescue_names)]}
		"vehicles":
			if VehicleRules.shop_open(s):
				return {}
			return {"title": "Not open yet", "body": "Kuya Ben rolls the bikes out after your first memory together."}
	return {}
