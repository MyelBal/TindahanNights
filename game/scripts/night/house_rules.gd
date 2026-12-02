class_name HouseRules
extends RefCounted
## The neighbors' houses around the store. From night RAID_FROM some creatures break off their lane to
## attack the nearest standing house. A house that falls costs reputation; at dawn the store pays to patch
## every house back up (₱1 per missing HP). s.houses = {"0": {"hp": int}, ...}.

const HOUSES := [
	{"name": "Aling Nena's house", "rect": Rect2(-23.0, -12.0, 5.0, 4.0)},
	{"name": "Mang Kanor's house", "rect": Rect2(14.5, -13.0, 6.0, 4.5)},
	{"name": "Lola Pilar's house", "rect": Rect2(-18.0, 7.0, 4.5, 4.5)},
	{"name": "Kuya Ben's house", "rect": Rect2(12.0, 8.0, 5.0, 4.0)},
]
const HP := 150
const RAID_FROM := 2
## Houses further than this from every waypoint of a lane are left alone by that lane's creatures.
const MAX_DETOUR := 14.0
const FALL_REP := 6
const REPAIR_PER_HP := 1


## Share of a night's creatures (not bosses, not flyers) that go for a house.
static func raid_chance(night: int) -> float:
	if night < RAID_FROM:
		return 0.0
	return minf(0.3, 0.12 + 0.04 * (night - RAID_FROM))


static func ensure(s: Dictionary) -> void:
	if not s.has("houses") or s.houses.size() != HOUSES.size():
		s.houses = {}
		for i in HOUSES.size():
			s.houses[str(i)] = {"hp": HP}


static func hp(s: Dictionary, id: int) -> int:
	ensure(s)
	return int(s.houses[str(id)].hp)


static func name_of(id: int) -> String:
	return HOUSES[id].name


static func center(id: int) -> Vector3:
	var r: Rect2 = HOUSES[id].rect
	return Vector3(r.get_center().x, 0, r.get_center().y)


## Where a creature coming from `from` stands to hit house `id`: the nearest wall point, 0.9 m out.
static func attack_point(id: int, from: Vector3) -> Vector3:
	var r: Rect2 = HOUSES[id].rect
	var c := Vector2(clampf(from.x, r.position.x, r.end.x), clampf(from.z, r.position.y, r.end.y))
	var out := Vector2(from.x, from.z) - c
	if out.length() < 0.01:
		out = c - r.get_center()
	c += out.normalized() * 0.9
	return Vector3(c.x, 0, c.y)


## A raid plan for a creature on `lane`: {"id", "wp" (last lane waypoint to walk), "point"}, or {} when no
## standing house is close enough to that lane.
static func target_for_lane(s: Dictionary, lane: String) -> Dictionary:
	ensure(s)
	var p := LaneMap.path(lane)
	var best := {}
	var best_d := MAX_DETOUR
	for id in HOUSES.size():
		if hp(s, id) <= 0:
			continue
		for wp in p.size():
			var pt := attack_point(id, p[wp])
			var d := Vector2(p[wp].x, p[wp].z).distance_to(Vector2(pt.x, pt.z))
			if d < best_d:
				best_d = d
				best = {"id": id, "wp": wp, "point": pt}
	return best


## Host: a creature hit house `id`. Returns "hit", "fell" (just went down) or "none" (already down).
static func hit(s: Dictionary, id: int, dmg: int) -> String:
	ensure(s)
	var h: Dictionary = s.houses[str(id)]
	if int(h.hp) <= 0:
		return "none"
	h.hp = maxi(0, int(h.hp) - dmg)
	if s.has("night") and s.night is Dictionary:
		s.night.house_damage = int(s.night.get("house_damage", 0)) + dmg
	if int(h.hp) == 0:
		s.rep = clampi(int(s.rep) - FALL_REP, 0, 100)
		if s.has("night") and s.night is Dictionary:
			s.night.houses_lost = int(s.night.get("houses_lost", 0)) + 1
		return "fell"
	return "hit"


## Dawn: patch every house back to full. The store pays what it can, at most `budget` (-1: no limit; the rest
## is the barangay's bayanihan, StoreRules.BILL_SHARE). Returns {cost: the whole bill, paid: what the store paid}.
static func night_end(s: Dictionary, budget := -1) -> Dictionary:
	ensure(s)
	var cost := 0
	for k in s.houses:
		cost += (HP - int(s.houses[k].hp)) * REPAIR_PER_HP
		s.houses[k].hp = HP
	var paid := mini(cost, int(s.money))
	if budget >= 0:
		paid = mini(paid, budget)
	s.money = int(s.money) - paid
	if s.has("night") and s.night is Dictionary:
		s.night.house_repair = paid
	return {"cost": cost, "paid": paid}
