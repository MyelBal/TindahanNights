class_name StoreTiers
extends RefCounted
## Store upgrade path: Sari-sari Store -> Dale -> Osev -> Sebin Evelyn (parody names; no real brands).
## Each tier raises prices, brings customers faster and changes the storefront.

const TIERS := [
	{"name": "Sari-sari Store", "sign": "SARI-SARI STORE", "cost": 0, "rep": 0, "price": 1.0, "pace": 1.0,
		"board": Color("c7362f"), "band": Color("c7362f"), "text": Color("fff4d6")},
	{"name": "Dale", "sign": "DALE  discount mart", "cost": 1500, "rep": 55, "price": 1.08, "pace": 0.9,
		"board": Color("1f4fa8"), "band": Color("ffd23b"), "text": Color("ffd23b")},
	{"name": "Osev", "sign": "OSEV  mini-mart", "cost": 4000, "rep": 65, "price": 1.16, "pace": 0.8,
		"board": Color("f4f4f4"), "band": Color("2fa84f"), "text": Color("1f7a3a")},
	{"name": "Sebin Evelyn", "sign": "SEBIN EVELYN  24/7", "cost": 9000, "rep": 75, "price": 1.25, "pace": 0.7,
		"board": Color("f4f4f4"), "band": Color("f07c2a"), "text": Color("d8352f")},
]


static func tier(s: Dictionary) -> Dictionary:
	return TIERS[clampi(int(s.get("store_tier", 1)), 1, TIERS.size()) - 1]


## Next tier's info, or {} at max.
static func next_tier(s: Dictionary) -> Dictionary:
	var i := int(s.get("store_tier", 1))
	return TIERS[i] if i < TIERS.size() else {}


static func upgrade(s: Dictionary) -> String:
	var nt := next_tier(s)
	if nt.is_empty():
		return "max"
	if int(s.rep) < int(nt.rep):
		return "rep"
	if int(s.money) < int(nt.cost):
		return "money"
	s.money -= int(nt.cost)
	s.store_tier = int(s.get("store_tier", 1)) + 1
	return "ok"
