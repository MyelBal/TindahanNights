class_name BranchRules
extends RefCounted
## Branch stores on forest lots. Buy a LOT FOR SALE during an expedition and a little branch opens there:
## it stays on that spot in every later expedition, pays income each morning, and upgrades to level 3.
## s.branches = [{"id": "cx_cz", "x": float, "z": float, "level": 1..3, "name": String}] (positions local
## to ExpeditionRules.ORIGIN).

const MAX := 3
const NAMES := ["Kanto Branch", "Bukid Branch", "Ilog Branch"]
const INCOME := [0, 90, 160, 260]          # per morning, by level
const UPGRADE := [0, 450, 800]             # cost to go from level i to i + 1


## Each branch's warp stone (forest-local): beside its door. Step on it and press F to hop to the next
## branch, and from the last one back to the HOME portal (a portal network between the branches).
static func warp_spot(b: Dictionary) -> Vector3:
	return Vector3(float(b.x) + 3.2, 0, float(b.z) + 2.4)


## Where the stone at branch `from_id` sends you: {"id": next branch id or "home", "name", "pos" (local)}.
static func warp_next(list: Array, from_id: String) -> Dictionary:
	var i := -1
	for k in list.size():
		if str(list[k].id) == from_id:
			i = k
	if i < 0 or i + 1 >= list.size():
		return {"id": "home", "name": "the HOME portal", "pos": Vector3(0, 0, 7.5)}
	var nb: Dictionary = list[i + 1]
	return {"id": str(nb.id), "name": str(nb.name), "pos": warp_spot(nb) + Vector3(0, 0, 1.6)}


static func list(s: Dictionary) -> Array:
	if not s.has("branches"):
		s.branches = []
	return s.branches


static func find(s: Dictionary, id: String) -> Dictionary:
	for b in list(s):
		if b.id == id:
			return b
	return {}


## Price of the next lot: each branch you own makes the next one dearer.
static func lot_price(s: Dictionary) -> int:
	return 700 + 500 * list(s).size()


static func income(level: int) -> int:
	return INCOME[clampi(level, 0, INCOME.size() - 1)]


static func upgrade_cost(level: int) -> int:
	return -1 if level >= 3 else UPGRADE[level]


static func daily_income(s: Dictionary) -> int:
	var t := 0
	for b in list(s):
		t += income(int(b.level))
	return int(round(t * (1.0 + CampaignRules.bonus(s, "branch"))))


## Host: buy the lot `id` at local position `pos`. Returns "ok", "max", "owned" or "money".
static func buy(s: Dictionary, id: String, pos: Vector3) -> String:
	var l := list(s)
	if l.size() >= MAX:
		return "max"
	if not find(s, id).is_empty():
		return "owned"
	var price := lot_price(s)
	if int(s.money) < price:
		return "money"
	s.money -= price
	l.append({"id": id, "x": pos.x, "z": pos.z, "level": 1, "name": NAMES[l.size() % NAMES.size()]})
	return "ok"


## Host: upgrade a branch from the level the player saw (-1 = any). Returns "ok", "none", "stale", "max" or "money".
static func upgrade(s: Dictionary, id: String, seen := -1) -> String:
	var b := find(s, id)
	if b.is_empty():
		return "none"
	if seen >= 0 and seen != int(b.level):
		return "stale"
	var cost := upgrade_cost(int(b.level))
	if cost < 0:
		return "max"
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	b.level = int(b.level) + 1
	return "ok"


## Host, each morning: pay every branch's income into the wallet. Returns the total.
static func payout(s: Dictionary) -> int:
	var t := daily_income(s)
	s.money = int(s.money) + t
	return t


## Chunk that holds a branch.
static func chunk_of(b: Dictionary) -> Vector2i:
	return Vector2i(floori(float(b.x) / ExpeditionRules.CHUNK), floori(float(b.z) / ExpeditionRules.CHUNK))
