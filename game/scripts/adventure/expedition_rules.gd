class_name ExpeditionRules
extends RefCounted
## The expedition world beyond the portal: an endless seeded forest split into 16 m chunks.
## Each chunk may hold a loot chest, a "lot for sale" marker or a shrine. Chests open once per expedition.

const CHUNK := 16.0
const ORIGIN := Vector3(-1000, 0, 0)


static func start(s: Dictionary) -> void:
	s.phase = "expedition"
	s.expedition = {"seed": int(s.day) * 7919 + 13, "opened": [], "coins": 0, "kills": 0}


## Creatures in one forest ambush: more of them, and tougher kinds, on later days.
static func ambush_types(day: int, rng: RandomNumberGenerator) -> Array[String]:
	var pool := ["runner", "walker", "walker", "brute"]
	var top := mini(pool.size() - 1, 1 + day / 2)
	var out: Array[String] = []
	for i in 1 + day / 3:
		out.append(pool[rng.randi_range(0, top)])
	return out


## Most creatures alive at once in the forest.
static func ambush_cap(day: int) -> int:
	return 3 + day / 2


## A forest creature fell: its bounty (with pet perks) goes straight to the wallet.
static func ambush_kill(s: Dictionary, type: String) -> int:
	var coins := int(round(StoreRules.BOUNTY.get(type, 5) * PetRules.bounty_mult(s)))
	var e: Dictionary = s.expedition
	e.coins = int(e.coins) + coins
	e.kills = int(e.get("kills", 0)) + 1
	s.money += coins
	return coins


## What sits in chunk (cx, cz): {"kind": "chest"|"lot"|"shrine"|"", "pos": Vector3 (local to ORIGIN), "id": String}.
static func feature(seed_value: int, cx: int, cz: int) -> Dictionary:
	if cx == 0 and cz == 0:
		return {"kind": "", "pos": Vector3.ZERO, "id": ""}
	var h := absi(hash(Vector3i(cx, cz, seed_value)))
	var roll := h % 100
	var kind := ""
	if roll < 38:
		kind = "chest"
	elif roll < 46:
		kind = "lot"
	elif roll < 52:
		kind = "shrine"
	var ox := float((h / 100) % 9) - 4.0
	var oz := float((h / 900) % 9) - 4.0
	return {"kind": kind, "pos": Vector3(cx * CHUNK + CHUNK * 0.5 + ox, 0, cz * CHUNK + CHUNK * 0.5 + oz), "id": "%d_%d" % [cx, cz]}


## Coins in a chest: grows with distance from the portal (exploring further pays more).
static func chest_coins(seed_value: int, cx: int, cz: int) -> int:
	var dist := Vector2(cx, cz).length()
	return 20 + int(dist * 12.0) + absi(hash(Vector2i(cx * 31 + seed_value, cz))) % 30


static func open_chest(s: Dictionary, cx: int, cz: int) -> int:
	var e: Dictionary = s.expedition
	var id := "%d_%d" % [cx, cz]
	if feature(int(e.seed), cx, cz).kind != "chest" or e.opened.has(id):
		return 0
	var coins := chest_coins(int(e.seed), cx, cz)
	e.opened.append(id)
	e.coins = int(e.coins) + coins
	s.money += coins
	return coins
