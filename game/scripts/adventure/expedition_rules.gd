class_name ExpeditionRules
extends RefCounted
## The expedition world beyond the portal: an endless seeded forest split into 16 m chunks.
## Each chunk may hold a loot chest, a "lot for sale" marker or a shrine. Chests open once per expedition.

const CHUNK := 16.0
const ORIGIN := Vector3(-1000, 0, 0)


static func start(s: Dictionary) -> void:
	s.phase = "expedition"
	s.expedition = {"seed": int(s.day) * 7919 + 13, "opened": [], "coins": 0, "kills": 0, "t": 0.0}


## The forest's daylight: DAY_SEC seconds from the portal to sunset. From DUSK_AT of it the light turns
## orange and the forest gets dangerous (more ambushes, sooner, and the will-o'-wisps (santelmo) and
## duwende come out); at sunset the portal pulls everyone home.
const DAY_SEC := 180.0
const DUSK_AT := 0.62


## How far into dusk (0 = full day, 1 = sunset).
static func dusk(t: float) -> float:
	return clampf((t / DAY_SEC - DUSK_AT) / (1.0 - DUSK_AT), 0.0, 1.0)


## Seconds of daylight left.
static func left(t: float) -> float:
	return maxf(0.0, DAY_SEC - t)


static func is_sunset(t: float) -> bool:
	return t >= DAY_SEC


## Most creatures alive at once at time `t` (two more at dusk).
static func ambush_cap_at(day: int, t: float) -> int:
	return ambush_cap(day) + (2 if dusk(t) > 0.0 else 0)


## Seconds between ambushes: 10-18 by day, down to 5-9 at sunset.
static func ambush_gap(t: float, rng: RandomNumberGenerator) -> float:
	var k := 1.0 - 0.5 * dusk(t)
	return rng.randf_range(10.0, 18.0) * k


## One ambush at time `t`: the day's creatures, plus a wisp (santelmo) and a duwende at dusk.
static func ambush_types_at(day: int, t: float, rng: RandomNumberGenerator) -> Array[String]:
	var out := ambush_types(day, rng)
	if dusk(t) > 0.0:
		out.append("santelmo")
		out.append("duwende")
	return out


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


## What sits in chunk (cx, cz): {"kind": "chest"|"lot"|"shrine"|"picnic"|"carving"|"", "pos": Vector3 (local to
## ORIGIN), "id": String}. Picnic blankets and carved trees: ForestMoments.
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
	elif roll < 56:
		kind = "picnic"
	elif roll < 60:
		kind = "carving"
	var ox := float((h / 100) % 9) - 4.0
	var oz := float((h / 900) % 9) - 4.0
	return {"kind": kind, "pos": Vector3(cx * CHUNK + CHUNK * 0.5 + ox, 0, cz * CHUNK + CHUNK * 0.5 + oz), "id": "%d_%d" % [cx, cz]}


## Forest biomes by chunk: a meadow around the portal, then broad regions (seeded noise, so they join up)
## of bamboo grove, deep forest, rice paddies and kogon grass. Decoration only: walking is the same.
const BIOMES := ["meadow", "bamboo", "deep", "paddy", "kogon"]
static var _bnoise: FastNoiseLite


static func biome(seed_value: int, cx: int, cz: int) -> String:
	if maxi(absi(cx), absi(cz)) <= 1:
		return "meadow"
	if _bnoise == null or _bnoise.seed != seed_value:
		_bnoise = FastNoiseLite.new()
		_bnoise.seed = seed_value
		_bnoise.noise_type = FastNoiseLite.TYPE_CELLULAR
		_bnoise.frequency = 0.22
		_bnoise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var v := (_bnoise.get_noise_2d(cx, cz) + 1.0) * 0.5
	return BIOMES[clampi(int(v * BIOMES.size()), 0, BIOMES.size() - 1)]


## Where a lost pet waits: a clearing two chunks from the portal, in its own direction (the same every day).
static func stray_pos(pid: String) -> Vector3:
	var a := float(absi(hash(pid)) % 360) * PI / 180.0
	var cx := int(round(cos(a) * 2.0))
	var cz := int(round(sin(a) * 2.0))
	if cx == 0 and cz == 0:
		cx = 2
	return Vector3(cx * CHUNK + CHUNK * 0.5, 0, cz * CHUNK + CHUNK * 0.5)


## Coins in a chest: grows with distance from the portal (exploring further pays more).
static func chest_coins(seed_value: int, cx: int, cz: int) -> int:
	var dist := Vector2(cx, cz).length()
	return 20 + int(dist * 12.0) + absi(hash(Vector2i(cx * 31 + seed_value, cz))) % 30


static func open_chest(s: Dictionary, cx: int, cz: int) -> int:
	var e: Dictionary = s.expedition
	var id := "%d_%d" % [cx, cz]
	if feature(int(e.seed), cx, cz).kind != "chest" or e.opened.has(id):
		return 0
	var coins := int(round(chest_coins(int(e.seed), cx, cz) * (1.0 + CampaignRules.bonus(s, "chest"))))
	e.opened.append(id)
	e.coins = int(e.coins) + coins
	s.money += coins
	return coins
