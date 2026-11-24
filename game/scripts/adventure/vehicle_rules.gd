class_name VehicleRules
extends RefCounted
## The Garage: the bike shop opens after the first memory (the bike lesson). Later vehicles need their
## blueprint (chest drops) plus materials and money. Vehicles are shared; each player rides the best one
## owned (X toggles riding) outside the store. s.vehicles = {id: true}.

const VEHICLES := {
	"bike": {"name": "Bike", "speed": 1.4, "cost": 800, "bp": "", "mats": {}},
	"motor": {"name": "Motorbike", "speed": 1.7, "cost": 1500, "bp": "bp_motor", "mats": {"scrap": 3}},
	"sportbike": {"name": "Sportbike", "speed": 1.95, "cost": 2600, "bp": "bp_sportbike", "mats": {"scrap": 4, "moonstone": 1}},
	"sportscar": {"name": "Sports car", "speed": 2.25, "cost": 4500, "bp": "bp_sportscar", "mats": {"scrap": 6, "diwata_tear": 1}},
}
const ORDER := ["bike", "motor", "sportbike", "sportscar"]


static func shop_open(s: Dictionary) -> bool:
	return s.get("memories", []).has(1)


static func owned(s: Dictionary, id: String) -> bool:
	return bool(s.get("vehicles", {}).get(id, false))


## Why it cannot be bought yet ("" when it can): "owned", "shop", "blueprint", "materials", "money".
static func blocker(s: Dictionary, id: String) -> String:
	var v: Dictionary = VEHICLES[id]
	if owned(s, id):
		return "owned"
	if not shop_open(s):
		return "shop"
	if v.bp != "" and not LootRules.has_bp(s, v.bp):
		return "blueprint"
	for m in v.mats:
		if int(s.get("materials", {}).get(m, 0)) < int(v.mats[m]):
			return "materials"
	if int(s.money) < int(v.cost):
		return "money"
	return ""


static func buy(s: Dictionary, id: String) -> String:
	if not VEHICLES.has(id):
		return "bad"
	var why := blocker(s, id)
	if why != "":
		return why
	var v: Dictionary = VEHICLES[id]
	s.money -= int(v.cost)
	for m in v.mats:
		s.materials[m] = int(s.materials[m]) - int(v.mats[m])
	if not s.has("vehicles"):
		s.vehicles = {}
	s.vehicles[id] = true
	return "ok"


## The best vehicle owned ("" for none).
static func best(s: Dictionary) -> String:
	var b := ""
	for id in ORDER:
		if owned(s, id):
			b = id
	return b


## X pressed by `peer` (a player's node name). Riding your own ride toggles; but standing next to your
## partner (`partner_near`) while they ride and you do not, you hop on behind them instead (angkas), and X
## again hops off. Stopping your ride drops whoever rode with you. Returns {"riding": bool} or {"angkas": bool}.
static func toggle(s: Dictionary, peer: String, partner: String, partner_near: bool) -> Dictionary:
	if not s.has("riding"):
		s.riding = {}
	if not s.has("angkas"):
		s.angkas = {}
	if s.angkas.has(peer):
		s.angkas.erase(peer)
		return {"angkas": false}
	var me_riding := bool(s.riding.get(peer, false))
	if not me_riding and partner != "" and partner_near and bool(s.riding.get(partner, false)) and not s.angkas.has(partner):
		s.angkas[peer] = partner
		return {"angkas": true}
	s.riding[peer] = not me_riding and best(s) != ""
	if not bool(s.riding[peer]):
		for p in s.angkas.keys():
			if str(s.angkas[p]) == peer:
				s.angkas.erase(p)
	return {"riding": s.riding[peer]}


## Whose ride `peer` sits on as a passenger ("" for none).
static func driver_of(s: Dictionary, peer: String) -> String:
	return str(s.get("angkas", {}).get(peer, ""))


static func speed(id: String) -> float:
	return float(VEHICLES.get(id, {"speed": 1.0}).speed) if id != "" else 1.0
