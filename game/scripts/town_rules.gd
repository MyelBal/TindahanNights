class_name TownRules
extends RefCounted
## The towns of the campaign (docs/STAGES.md): each has its own calendar, acts, chapters and finale
## (CampaignRules reads them through here). After a town's finale the couple may move on to the next one.
##
## What a move carries: money, unlocked towers and their levels, guns, armor, gear, pets, staff, the store
## tier and every chapter perk earned so far. What starts fresh: placed towers (refunded at TowerRules.REFUND,
## as if sold), branches, the neighbors' houses, the town's chapters and stats. The day count keeps running
## (unlock days and wages read it); each town counts its own nights from `s.town_day0`.
##
## s.town: the town id (an unknown one reads as the first town: fail closed). s.towns_done: {id: {campaign}}.

const ORDER := ["barangay", "harbor"]
## `start`: the calendar date of its night 1 [month index in MONTHS, day]. `named`: dates read by name.
## `harder`: extra nights of difficulty on top of its own night (the couple arrives strong).
const TOWNS := {
	"barangay": {"name": "The barangay", "start": [0, 1], "harder": 0,
		"named": {24: "Christmas Eve", 25: "Christmas Day"}, "finale": "Christmas Eve", "siege": "the Noche Buena siege"},
	"harbor": {"name": "Harbor town", "start": [1, 13], "harder": 10,
		"named": {24: "Lunar New Year's Eve", 25: "Lunar New Year"}, "finale": "Lunar New Year's Eve", "siege": "the Lunar New Year siege"},
}
## Which towns are playable: a town whose map is not built yet is listed but cannot be moved to. A static var,
## not part of TOWNS, only so tests can open a town before its map exists.
static var open := {"barangay": true, "harbor": true}
## Each town's creatures, role for role, in place of the barangay's (WaveDirector.swap_roster); bosses too.
const ROSTER := {
	"harbor": {"walker": "pontianak", "runner": "toyol", "duwende": "toyol", "brute": "jiangshi", "sigbin": "jiangshi",
		"flyer": "penanggalan", "santelmo": "krasue", "bungisngis": "jiangshi", "nuno": "toyol",
		"batibat": "jiangshi", "balbal": "penanggalan",
		"boss_kapre": "boss_jiangshi", "boss_aswang": "boss_penanggalan", "boss": "boss_pontianak"},
}
const MONTHS := [["December", 31], ["January", 31], ["February", 28], ["March", 31]]


static func roster(s: Dictionary) -> Dictionary:
	return ROSTER.get(id(s), {})


## The current town's id.
static func id(s: Dictionary) -> String:
	var t := str(s.get("town", "barangay"))
	return t if TOWNS.has(t) else "barangay"


static func info(s: Dictionary) -> Dictionary:
	return TOWNS[id(s)]


## This town's night number (1 on its first night), from the running day count.
static func night(s: Dictionary) -> int:
	return maxi(1, int(s.get("day", 1)) - int(s.get("town_day0", 1)) + 1)


## The date of this town's night `n` ("January 20"; by name where the town names it).
static func date_text(s: Dictionary, n: int) -> String:
	var t := info(s)
	var named: Dictionary = t.named
	if named.has(n):
		return str(named[n])
	var m := int(t.start[0])
	var d := int(t.start[1]) + maxi(1, n) - 1
	while m < MONTHS.size():
		if d <= int(MONTHS[m][1]):
			return "%s %d" % [MONTHS[m][0], d]
		d -= int(MONTHS[m][1])
		m += 1
	return "Night %d" % n


## Whether the couple arrived in this town today (its first day, before its first night): a repeated move
## request then is a duplicate.
static func just_moved(s: Dictionary) -> bool:
	return id(s) != "barangay" and int(s.get("day", 1)) < int(s.get("town_day0", 1))


## The town after this one ("" after the last).
static func next_town(s: Dictionary) -> String:
	var i := ORDER.find(id(s))
	return ORDER[i + 1] if i >= 0 and i + 1 < ORDER.size() else ""


## Whether the couple can move on now: the town's finale is won and the next town is open.
static func can_move(s: Dictionary) -> bool:
	var nxt := next_town(s)
	return nxt != "" and bool(open.get(nxt, false)) and CampaignRules.act(s) >= CampaignRules.AFTER


## Host: move to the next town. "ok"; "early" before the finale is won; "closed" when the next town is not
## open yet (or there is none); "bad" for any other town than the next one.
static func move(s: Dictionary, to: String) -> String:
	var nxt := next_town(s)
	if nxt == "":
		return "closed"
	if to != nxt:
		return "bad"
	if CampaignRules.act(s) < CampaignRules.AFTER:
		return "early"
	if not bool(open.get(nxt, false)):
		return "closed"
	var refund := 0
	for k in s.get("towers", {}):
		refund += TowerRules.sell_refund(int(s.towers[k].get("spent", 0)))
	s.money = int(s.get("money", 0)) + refund
	s.towers = {}
	s.branches = []
	s.houses = {}
	s.night = {}
	if not s.has("towns_done"):
		s.towns_done = {}
	var old := CampaignRules.data(s)
	s.towns_done[id(s)] = {"campaign": old.duplicate(true)}
	var carried: Array = CampaignRules.perks(s)
	s.campaign = {"done": 0, "act": 0, "carried": carried, "stats": {"served": 0, "nights": 0, "chests": 0, "bosses": 0, "evolves": 0}}
	s.town = to
	s.town_day0 = int(s.get("day", 1)) + 1   # the next day is the new town's first
	return "ok"
