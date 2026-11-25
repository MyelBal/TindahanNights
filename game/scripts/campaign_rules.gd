class_name CampaignRules
extends RefCounted
## The couple's campaign: chapters with one goal each, done in order. Progress comes from lifetime stats
## (s.campaign.stats, fed by host events) plus live state (towers, tiers, pets). Finishing a chapter pays
## its reward into the shared wallet and grants its perk for good (PERKS): a rule of the game that changes, so
## every chapter is felt in play (more customers, a tougher store, cheaper boxes, bigger bounties...).

const CHAPTERS := [
	{"title": "Open for business", "perk": "word_of_mouth", "goal": "served", "target": 10, "reward": 100, "text": "Serve %d customers"},
	{"title": "The first night", "perk": "night_watch", "goal": "nights", "target": 1, "reward": 150, "text": "Survive %d night"},
	{"title": "Build a defense", "perk": "sharp_eyes", "goal": "towers", "target": 4, "reward": 150, "text": "Have %d towers standing"},
	{"title": "Into the forest", "perk": "forager", "goal": "chests", "target": 3, "reward": 200, "text": "Open %d expedition chests"},
	{"title": "Giant in the tree", "perk": "giant_slayer", "goal": "bosses", "target": 1, "reward": 250, "text": "Defeat %d boss"},
	{"title": "Evolution", "perk": "spare_parts", "goal": "evolves", "target": 1, "reward": 250, "text": "Evolve %d tower"},
	{"title": "Little family", "perk": "calm_company", "goal": "pets", "target": 3, "reward": 200, "text": "Bond with %d pets"},
	{"title": "Moving up", "perk": "supplier_deal", "goal": "tier", "target": 2, "reward": 300, "text": "Upgrade the store to Dale"},
	{"title": "Second home", "perk": "branch_network", "goal": "branches", "target": 1, "reward": 300, "text": "Open a branch on a forest lot"},
	{"title": "Suki", "perk": "suki_card", "goal": "suki", "target": 2, "reward": 250, "text": "Earn %d suki (regular customers)"},
	{"title": "Barangay favorite", "perk": "barangay_pride", "goal": "served", "target": 100, "reward": 300, "text": "Serve %d customers"},
	{"title": "Bright lights", "perk": "good_boss", "goal": "tier", "target": 3, "reward": 400, "text": "Upgrade the store to Osev"},
	{"title": "One week together", "perk": "stronger_together", "goal": "nights", "target": 7, "reward": 500, "text": "Survive %d nights"},
	{"title": "Open all night", "perk": "night_market", "goal": "tier", "target": 4, "reward": 800, "text": "Upgrade the store to PureG"},
	{"title": "Forever partners", "perk": "forever", "goal": "nights", "target": 14, "reward": 1000, "text": "Survive %d nights"},
]


## What each chapter's perk does: `kind` names the rule it changes (bonus() sums them), `value` how much.
const PERKS := {
	"word_of_mouth": {"name": "Word of mouth", "kind": "pace", "value": 0.05, "text": "Customers come 5% more often"},
	"night_watch": {"name": "Night watch", "kind": "store_hp", "value": 40, "text": "+40 store HP"},
	"sharp_eyes": {"name": "Sharp eyes", "kind": "bounty", "value": 0.1, "text": "+10% coins per creature"},
	"forager": {"name": "Forager", "kind": "chest", "value": 0.25, "text": "+25% coins from expedition chests"},
	"giant_slayer": {"name": "Giant slayer", "kind": "boss_dmg", "value": 0.15, "text": "Bosses take 15% more damage"},
	"spare_parts": {"name": "Spare parts", "kind": "repair", "value": 0.25, "text": "Dawn repairs cost 25% less"},
	"calm_company": {"name": "Calm company", "kind": "patience", "value": 0.1, "text": "Customers wait 10% longer"},
	"supplier_deal": {"name": "Supplier deal", "kind": "crate", "value": 0.1, "text": "Wholesale boxes cost 10% less"},
	"branch_network": {"name": "Branch network", "kind": "branch", "value": 0.2, "text": "Branches earn 20% more"},
	"suki_card": {"name": "Suki card", "kind": "tip", "value": 2, "text": "+₱2 on every tip"},
	"barangay_pride": {"name": "Barangay pride", "kind": "shelf", "value": 4, "text": "Every shelf holds 4 more"},
	"good_boss": {"name": "Good boss", "kind": "wages", "value": 0.2, "text": "Staff wages 20% lower (they love working here)"},
	"stronger_together": {"name": "Stronger together", "kind": "store_hp", "value": 60, "text": "+60 store HP"},
	"night_market": {"name": "Night market", "kind": "bounty", "value": 0.15, "text": "+15% coins per creature"},
	"forever": {"name": "Forever partners", "kind": "tip", "value": 3, "text": "+₱3 on every tip"},
}


## The perks of every finished chapter, in order.
static func perks(s: Dictionary) -> Array:
	var out := []
	for i in mini(current(s), CHAPTERS.size()):
		out.append(str(CHAPTERS[i].perk))
	return out


## The sum of the finished chapters' perks of one kind (0 when none): a fraction for "pace", "bounty",
## "chest", "boss_dmg", "repair", "patience", "crate", "branch", "wages"; a count for "store_hp", "tip", "shelf".
static func bonus(s: Dictionary, kind: String) -> float:
	var t := 0.0
	for p in perks(s):
		if PERKS[p].kind == kind:
			t += float(PERKS[p].value)
	return t


## How each kind of perk reads once summed ("%d" gets the total; fractions are shown as percent).
const SUMMARY := [
	["pace", "+%d%% customers"], ["patience", "customers wait +%d%%"], ["tip", "+₱%d a tip"],
	["shelf", "+%d a shelf"], ["crate", "boxes -%d%%"], ["wages", "wages -%d%%"], ["branch", "branches +%d%%"],
	["store_hp", "+%d store HP"], ["repair", "repairs -%d%%"], ["bounty", "+%d%% bounty"],
	["boss_dmg", "bosses take +%d%%"], ["chest", "+%d%% chest coins"],
]
const COUNT_KINDS := ["store_hp", "tip", "shelf"]


## What the finished chapters' perks add up to, one short phrase per kind in effect (empty when none):
## two store HP perks read as one "+100 store HP", not two lines.
static func perk_summary(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for row in SUMMARY:
		var v := bonus(s, row[0])
		if v > 0.0:
			out.append(str(row[1]) % int(round(v if COUNT_KINDS.has(row[0]) else v * 100.0)))
	return out


static func data(s: Dictionary) -> Dictionary:
	if not s.has("campaign"):
		s.campaign = {"done": 0, "stats": {"served": 0, "nights": 0, "chests": 0, "bosses": 0, "evolves": 0}}
	return s.campaign


static func stat(s: Dictionary, key: String) -> int:
	return int(data(s).stats.get(key, 0))


static func add_stat(s: Dictionary, key: String, n := 1) -> void:
	var st: Dictionary = data(s).stats
	st[key] = int(st.get(key, 0)) + n


## Current value of a goal kind.
static func progress(s: Dictionary, goal: String) -> int:
	match goal:
		"served":
			var today := 0 if stat(s, "counted_day") == int(s.get("day", 0)) else int(s.get("log", {}).get("served", 0))
			return stat(s, "served") + today
		"towers":
			return s.get("towers", {}).size()
		"branches":
			return s.get("branches", []).size()
		"suki":
			return CustomerTalk.suki_count(s)
		"tier":
			return int(s.get("store_tier", 1))
		"pets":
			var n := 0
			for pid in PetRules.PETS:
				if PetRules.bond(s, pid) >= 1:
					n += 1
			return n
		_:
			return stat(s, goal)


## Index of the chapter in progress, or CHAPTERS.size() when the campaign is complete.
static func current(s: Dictionary) -> int:
	return int(data(s).done)


static func goal_text(ch: Dictionary) -> String:
	var t: String = ch.text
	return t % int(ch.target) if t.contains("%d") else t


## One-line HUD text for the chapter in progress.
static func hud_line(s: Dictionary) -> String:
	var i := current(s)
	if i >= CHAPTERS.size():
		return "Campaign complete. Thank you for playing together."
	var ch: Dictionary = CHAPTERS[i]
	return "Chapter %d: %s   %s  %d/%d" % [i + 1, ch.title, goal_text(ch), mini(progress(s, ch.goal), int(ch.target)), ch.target]


## Host: complete every chapter whose goal is met, in order. Pays rewards. Returns the finished chapters.
static func check(s: Dictionary) -> Array:
	var out := []
	var c := data(s)
	while int(c.done) < CHAPTERS.size():
		var ch: Dictionary = CHAPTERS[int(c.done)]
		if progress(s, ch.goal) < int(ch.target):
			break
		s.money = int(s.money) + int(ch.reward)
		c.done = int(c.done) + 1
		if PERKS[ch.perk].kind == "store_hp":   # the new HP is there at once (not charged as a repair at dawn)
			s.store_hp = int(s.get("store_hp", 0)) + int(PERKS[ch.perk].value)
		out.append({"index": int(c.done), "title": ch.title, "reward": int(ch.reward), "perk": PERKS[ch.perk].name, "perk_text": PERKS[ch.perk].text})
	return out


## Host: update lifetime stats from a game event. Returns true when something changed.
static func observe(s: Dictionary, name: String, d: Dictionary) -> bool:
	match name:
		"night_start":
			if stat(s, "counted_day") != int(s.get("day", 0)):
				add_stat(s, "served", int(s.get("log", {}).get("served", 0)))
				data(s).stats.counted_day = int(s.get("day", 0))
			return true
		"dawn":
			if not d.get("destroyed", false):
				add_stat(s, "nights")
			return true
		"kill":
			if str(d.get("type", "")).begins_with("boss"):
				add_stat(s, "bosses")
				return true
		"result":
			if d.get("action", "") == "upgrade" and d.get("result", "") == "evolved":
				add_stat(s, "evolves")
				return true
			if d.get("action", "") == "chest" and int(d.get("coins", 0)) > 0:
				add_stat(s, "chests")
				return true
	return false
