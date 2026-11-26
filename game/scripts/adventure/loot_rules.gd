class_name LootRules
extends RefCounted
## Rarity drops from expedition chests: materials and blueprints. Blueprints unlock things: the second
## evolution of each tower (branch B), the rifle, and vehicles. The further from the portal a chest is,
## the better the odds of rare things. s.blueprints = {id: true}, s.materials = {id: count}.

const RARITIES := ["common", "rare", "epic", "legendary", "mythical"]
const COLORS := {"common": Color("d8d2c4"), "rare": Color("5fb0ff"), "epic": Color("c37bff"),
	"legendary": Color("ffb84a"), "mythical": Color("ff5c8a")}
## Base weights at the portal; distance shifts weight toward the rarer end.
const WEIGHTS := [70.0, 22.0, 6.0, 1.7, 0.3]

const BLUEPRINTS := {
	"bp_rifle": {"name": "Rifle blueprint", "rarity": "rare", "unlocks": "Buy the Rifle in the armory (Character)"},
	"bp_bawang": {"name": "Bawang Ward blueprint", "rarity": "rare", "unlocks": "Asin Shrine evolves into Bawang Ward"},
	"bp_sniper": {"name": "Sumpit Sniper blueprint", "rarity": "epic", "unlocks": "Turret evolves into Sumpit Sniper"},
	"bp_babaylan": {"name": "Babaylan Flame blueprint", "rarity": "epic", "unlocks": "Albularyo evolves into Babaylan Flame"},
	"bp_cluster": {"name": "Cluster Bomb blueprint", "rarity": "legendary", "unlocks": "Big Bomb Tower evolves into Cluster Bomb"},
	"bp_railgun": {"name": "Railgun Laser blueprint", "rarity": "mythical", "unlocks": "Unlock the Railgun Laser tower in the Armory"},
	"bp_prism": {"name": "Prism Array blueprint", "rarity": "legendary", "unlocks": "Railgun Laser evolves into Prism Array"},
	"bp_monster": {"name": "Monster Jeep blueprint", "rarity": "epic", "unlocks": "Jeepney Garage evolves into Monster Jeep"},
	"bp_bomber": {"name": "Bomber Wing blueprint", "rarity": "legendary", "unlocks": "Air Base evolves into Bomber Wing"},
	"bp_brigade": {"name": "Bayanihan Brigade blueprint", "rarity": "rare", "unlocks": "Tanod Outpost evolves into Bayanihan Brigade"},
	"bp_balangiga": {"name": "Bells of Balangiga blueprint", "rarity": "legendary", "unlocks": "Kampanaryo evolves into Bells of Balangiga"},
	"bp_mayon": {"name": "Mayon Pit blueprint", "rarity": "epic", "unlocks": "Lechon Pit evolves into Mayon Pit"},
	"bp_thorn": {"name": "Thorn Fence blueprint", "rarity": "rare", "unlocks": "Bakod evolves into Thorn Fence"},
	"bp_judas": {"name": "Judas Belt blueprint", "rarity": "epic", "unlocks": "Paputok Rack evolves into Judas Belt"},
	"bp_star": {"name": "Star of Bethlehem blueprint", "rarity": "epic", "unlocks": "Parol Beacon evolves into Star of Bethlehem"},
	"bp_battery": {"name": "Vulcan blueprint", "rarity": "legendary", "unlocks": "Lantaka evolves into Vulcan"},
	"bp_motor": {"name": "Motorbike blueprint", "rarity": "epic", "unlocks": "Build the motorbike in the Garage"},
	"bp_sportbike": {"name": "Sportbike blueprint", "rarity": "legendary", "unlocks": "Build the sportbike in the Garage"},
	"bp_sportscar": {"name": "Sports car blueprint", "rarity": "mythical", "unlocks": "Build the sports car in the Garage"},
}
const MATERIALS := {
	"scrap": {"name": "Scrap metal", "rarity": "common"},
	"bamboo": {"name": "Bamboo", "rarity": "common"},
	"anting": {"name": "Anting-anting charm", "rarity": "rare"},
	"moonstone": {"name": "Moonstone", "rarity": "epic"},
	"diwata_tear": {"name": "Diwata's tear", "rarity": "legendary"},
}
## Tower branch B forms and the blueprint each needs.
const BRANCH_BP := {"turret": "bp_sniper", "wizard": "bp_babaylan", "cannon": "bp_battery", "salt": "bp_bawang", "bomb": "bp_cluster",
	"railgun": "bp_prism", "garage": "bp_monster", "airfield": "bp_bomber", "barracks": "bp_brigade", "parol": "bp_star", "kampana": "bp_balangiga", "lechon": "bp_mayon", "bakod": "bp_thorn", "paputok": "bp_judas"}


## Rarity weights for a chest `dist` chunks from the portal.
static func weights(dist: float) -> Array:
	var k := clampf(dist / 8.0, 0.0, 3.0)
	var out := []
	for i in WEIGHTS.size():
		out.append(float(WEIGHTS[i]) * pow(1.0 + k, float(i)) if i > 0 else float(WEIGHTS[i]) / (1.0 + k * 0.4))
	return out


static func roll_rarity(dist: float, roll: float) -> String:
	var w := weights(dist)
	var total := 0.0
	for x in w:
		total += float(x)
	var t := roll * total
	for i in w.size():
		t -= float(w[i])
		if t <= 0.0:
			return RARITIES[i]
	return RARITIES[RARITIES.size() - 1]


## Host: a chest's extra drop. 35% of chests drop something; blueprints only if not owned yet.
## Returns {kind: "blueprint"|"material"|"", id, rarity}.
static func chest_drop(s: Dictionary, dist: float, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() > 0.35:
		return {"kind": ""}
	var rarity := roll_rarity(dist, rng.randf())
	if not s.has("blueprints"):
		s.blueprints = {}
	if not s.has("materials"):
		s.materials = {}
	var bps := []
	for id in BLUEPRINTS:
		if BLUEPRINTS[id].rarity == rarity and not s.blueprints.has(id):
			bps.append(id)
	if not bps.is_empty() and rng.randf() < 0.6:
		var id: String = bps[rng.randi() % bps.size()]
		s.blueprints[id] = true
		return {"kind": "blueprint", "id": id, "rarity": rarity}
	var mats := []
	for id in MATERIALS:
		if MATERIALS[id].rarity == rarity:
			mats.append(id)
	if mats.is_empty():
		mats = ["scrap"]
	var mid: String = mats[rng.randi() % mats.size()]
	s.materials[mid] = int(s.materials.get(mid, 0)) + 1
	return {"kind": "material", "id": mid, "rarity": MATERIALS[mid].rarity}


static func has_bp(s: Dictionary, id: String) -> bool:
	return bool(s.get("blueprints", {}).get(id, false))


static func item_name(id: String) -> String:
	if BLUEPRINTS.has(id):
		return BLUEPRINTS[id].name
	return MATERIALS.get(id, {"name": id}).name


## What a material is for, on its inventory card.
const MATERIAL_USE := "Crafting material: the Garage builds rides from these."


## The bag, for the inventory screen: every material held (with its count) and every blueprint found, rarest
## first, then by name. Each row: {id, kind: "material"|"blueprint", name, rarity, count, text}.
static func inventory(s: Dictionary) -> Array:
	var out := []
	var mats: Dictionary = s.get("materials", {})
	for id in mats:
		if MATERIALS.has(id) and int(mats[id]) > 0:
			out.append({"id": id, "kind": "material", "name": MATERIALS[id].name, "rarity": MATERIALS[id].rarity,
				"count": int(mats[id]), "text": MATERIAL_USE})
	var bps: Dictionary = s.get("blueprints", {})
	for id in bps:
		if BLUEPRINTS.has(id) and bool(bps[id]):
			out.append({"id": id, "kind": "blueprint", "name": BLUEPRINTS[id].name, "rarity": BLUEPRINTS[id].rarity,
				"count": 1, "text": BLUEPRINTS[id].unlocks})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := RARITIES.find(a.rarity)
		var rb := RARITIES.find(b.rarity)
		return ra > rb if ra != rb else str(a.name) < str(b.name))
	return out
