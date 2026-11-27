class_name StoreTiers
extends RefCounted
## Store upgrade path: Sari-sari Store -> Dale -> Osev -> PureG -> SN Save No -> WalkerMart (coming soon).
## Parody names only, no real brands. Each tier raises prices, brings customers faster and grows the store
## outside (StoreInterior._tier_exterior): sliding glass doors, a light-box pole sign, a warehouse annex and
## awning, then a tall facade. A bigger store draws tougher creatures at night (night_mult).

## Costs from the economy simulation (tests/sim_economy.gd, docs/STRATEGY.md), round 6: at the old prices
## (1500/4000/5500/7000) an efficient couple had the top store by day 10 of 24 and nothing left to save for.
## SN Save No also opens only on day 22 ("day"), the week before Christmas Eve: a careful couple buys it then,
## one or two nights before the finale, and an average couple saves up for it by the finale itself (the sim
## puts them 2.2x apart in savings, too far apart for a price alone to time both).
const TIERS := [
	{"name": "Sari-sari Store", "sign": "SARI-SARI STORE", "cost": 0, "rep": 0, "price": 1.0, "pace": 1.0,
		"board": Color("c7362f"), "band": Color("c7362f"), "text": Color("fff4d6")},
	{"name": "Dale", "sign": "DALE  discount mart", "cost": 1500, "rep": 55, "price": 1.08, "pace": 0.9,
		"board": Color("c81d7e"), "band": Color("f7e1ee"), "text": Color("ffffff")},   # magenta with white letters
	{"name": "Osev", "sign": "OSEV  mini-mart", "cost": 5000, "rep": 65, "price": 1.16, "pace": 0.8,
		"board": Color("d8231f"), "band": Color("ffd23b"), "text": Color("ffffff")},   # red with white letters
	{"name": "PureG", "sign": "PureG  grocery", "cost": 10000, "rep": 72, "price": 1.25, "pace": 0.7,
		"board": Color("f7d117"), "band": Color("1f8a34"), "text": Color("17702a")},   # green walls, yellow board, green letters
	{"name": "SN Save No", "sign": "SN SAVE NO  supermarket", "cost": 22000, "rep": 80, "day": 22, "price": 1.33, "pace": 0.62,
		"board": Color("ffd200"), "band": Color("1c2a8c"), "text": Color("1c2a8c")},   # yellow facade, navy letters
	{"name": "WalkerMart", "sign": "WALKERMART", "cost": 0, "rep": 0, "price": 1.4, "pace": 0.55, "soon": true,
		"board": Color("2f3442"), "band": Color("ffd166"), "text": Color("ffd166")},
]


static func tier(s: Dictionary) -> Dictionary:
	return TIERS[clampi(int(s.get("store_tier", 1)), 1, TIERS.size()) - 1]


## Next tier's info, or {} at max.
static func next_tier(s: Dictionary) -> Dictionary:
	var i := int(s.get("store_tier", 1))
	return TIERS[i] if i < TIERS.size() else {}


## Units each product's shelf holds at this tier: 8 in the sari-sari store, 4 more per tier (the overflow
## sits on the west wing's racks from Dale on).
static func shelf_max(s: Dictionary) -> int:
	return Catalog.SHELF_MAX + 4 * (clampi(int(s.get("store_tier", 1)), 1, TIERS.size()) - 1) + StoreUpgrades.shelf_bonus(s) + int(CampaignRules.bonus(s, "shelf"))


## The west wing (more floor and racks) opens from Dale (tier 2).
static func has_wing(s: Dictionary) -> bool:
	return int(s.get("store_tier", 1)) >= 2


## A bigger store draws tougher creatures: creature health multiplier at this tier.
static func night_mult(s: Dictionary) -> float:
	return 1.0 + 0.06 * (clampi(int(s.get("store_tier", 1)), 1, TIERS.size()) - 1)


## `seen`: the tier the player saw when they pressed Upgrade; the request upgrades only from that tier, so a
## double click (or a resent request) never buys two tiers. -1 skips the check (tests, the simulation).
## Returns "ok", "stale", "max", "soon", "day" (opens on a later day), "rep" or "money".
static func upgrade(s: Dictionary, seen := -1) -> String:
	if seen >= 0 and seen != int(s.get("store_tier", 1)):
		return "stale"
	var nt := next_tier(s)
	if nt.is_empty():
		return "max"
	if nt.get("soon", false):
		return "soon"
	if int(s.get("day", 1)) < int(nt.get("day", 0)):
		return "day"
	if int(s.rep) < int(nt.rep):
		return "rep"
	if int(s.money) < int(nt.cost):
		return "money"
	s.money -= int(nt.cost)
	s.store_tier = int(s.get("store_tier", 1)) + 1
	# The new shelves come stocked: a starter crate of each new product, half of it on the shelf.
	# Towers on the lot the new building covers are packed up and refunded in full.
	if s.has("towers"):
		var back := TowerRules.clear_covered(s)
		if back > 0:
			s["tier_refund"] = back
	if s.has("bodega") and s.has("shelf"):
		for pid in Catalog.new_at(int(s.store_tier)):
			s.bodega[pid] = int(s.bodega.get(pid, 0)) + Catalog.CRATE_UNITS / 2
			s.shelf[pid] = int(s.shelf.get(pid, 0)) + Catalog.CRATE_UNITS / 2
	return "ok"
