class_name StoreUpgrades
extends RefCounted
## Store upgrades bought at closing time (Store & staff tab): six lines of three levels, each changing a rule
## you can feel the next day or night. Level 1 is open from the sari-sari store; level 2 needs Dale (tier 2)
## and level 3 Osev (tier 3), so growing the store also opens better upgrades. Levels live in s.upgrades.

const LINES := {
	"shelves": {"name": "Deeper shelves", "icon": "build", "costs": [250, 600, 1200],
		"text": "Every shelf holds %d more units (fewer trips to the bodega)"},
	"fan": {"name": "Electric fan", "icon": "power", "costs": [200, 500, 1000],
		"text": "Customers wait %d%% longer before they leave"},
	"tipjar": {"name": "Tip jar", "icon": "coin", "costs": [150, 400, 900],
		"text": "+₱%d on every tip"},
	"grills": {"name": "Window grills", "icon": "lock", "costs": [300, 700, 1500],
		"text": "+%d store HP at night (and its repair at dawn)"},
	"signboard": {"name": "Lit signboard", "icon": "screen", "costs": [250, 650, 1400],
		"text": "Customers come %d%% more often"},
	"wire": {"name": "Barbed wire", "icon": "bakod", "costs": [350, 800, 1600],
		"text": "A creature takes %d damage per hit on the store"},
}
const ORDER := ["shelves", "fan", "tipjar", "grills", "signboard", "wire"]
const MAX_LEVEL := 3

const SHELF_PER := 4
const PATIENCE_PER := 0.15
const TIP_PER := 2
const HP_PER := 60
const PACE_PER := 0.1
## Barbed wire: damage back to a creature for each hit on the store, by level (a walker has 60 HP:
## three hits at the top level, so the wire thins a crowd but never replaces the towers).
const WIRE_DMG := [0, 6, 12, 20]


static func level(s: Dictionary, id: String) -> int:
	return clampi(int(s.get("upgrades", {}).get(id, 0)), 0, MAX_LEVEL)


## The next level's price, or -1 at the top.
static func cost(s: Dictionary, id: String) -> int:
	var lv := level(s, id)
	return -1 if lv >= MAX_LEVEL or not LINES.has(id) else int(LINES[id].costs[lv])


## The store tier the next level needs (level n needs tier n).
static func needs_tier(s: Dictionary, id: String) -> int:
	return level(s, id) + 1


## Buy the next level of `id`. `expected` is the level the buyer saw: a repeated click (or a retry) arriving
## after the first one went through no longer matches and changes nothing ("stale"), so one intent is charged
## once. Unknown lines are refused.
static func buy(s: Dictionary, id: String, expected: int) -> String:
	if not LINES.has(id):
		return "bad"
	var lv := level(s, id)
	if lv != expected:
		return "stale"
	if lv >= MAX_LEVEL:
		return "max"
	if int(s.get("store_tier", 1)) < lv + 1:
		return "tier"
	var c := int(LINES[id].costs[lv])
	if int(s.money) < c:
		return "money"
	s.money = int(s.money) - c
	if not s.has("upgrades"):
		s["upgrades"] = {}
	s.upgrades[id] = lv + 1
	if id == "grills" and s.get("phase", "day") != "night":
		s.store_hp = int(s.get("store_hp", 0)) + HP_PER   # the new grills are up before tonight
	return "ok"


## What level `lv` of `id` gives, as a line for the card.
static func describe(id: String, lv: int) -> String:
	if id == "wire":
		return str(LINES[id].text) % int(WIRE_DMG[clampi(lv, 0, MAX_LEVEL)])
	var per := {"shelves": SHELF_PER, "fan": int(round(PATIENCE_PER * 100)), "tipjar": TIP_PER, "grills": HP_PER, "signboard": int(round(PACE_PER * 100))}
	return str(LINES[id].text) % (int(per[id]) * lv)


static func shelf_bonus(s: Dictionary) -> int:
	return SHELF_PER * level(s, "shelves")


static func patience_mult(s: Dictionary) -> float:
	return 1.0 + PATIENCE_PER * level(s, "fan")


static func tip_bonus(s: Dictionary) -> int:
	return TIP_PER * level(s, "tipjar")


static func hp_bonus(s: Dictionary) -> int:
	return HP_PER * level(s, "grills")


## What a creature takes back for one hit on the store (0 without barbed wire).
static func wire_damage(s: Dictionary) -> int:
	return int(WIRE_DMG[level(s, "wire")])


## Customers arrive this many times as often.
static func pace_mult(s: Dictionary) -> float:
	return 1.0 + PACE_PER * level(s, "signboard")
