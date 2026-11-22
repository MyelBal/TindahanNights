class_name CampaignRules
extends RefCounted
## The couple's campaign: chapters with one goal each, done in order. Progress comes from lifetime stats
## (s.campaign.stats, fed by host events) plus live state (towers, tiers, pets). Finishing a chapter pays
## its reward into the shared wallet.

const CHAPTERS := [
	{"title": "Open for business", "goal": "served", "target": 10, "reward": 100, "text": "Serve %d customers"},
	{"title": "The first night", "goal": "nights", "target": 1, "reward": 150, "text": "Survive %d night"},
	{"title": "Build a defense", "goal": "towers", "target": 4, "reward": 150, "text": "Have %d towers standing"},
	{"title": "Into the forest", "goal": "chests", "target": 3, "reward": 200, "text": "Open %d expedition chests"},
	{"title": "Giant in the tree", "goal": "bosses", "target": 1, "reward": 250, "text": "Defeat %d boss"},
	{"title": "Evolution", "goal": "evolves", "target": 1, "reward": 250, "text": "Evolve %d tower"},
	{"title": "Little family", "goal": "pets", "target": 3, "reward": 200, "text": "Bond with %d pets"},
	{"title": "Moving up", "goal": "tier", "target": 2, "reward": 300, "text": "Upgrade the store to Dale"},
	{"title": "Second home", "goal": "branches", "target": 1, "reward": 300, "text": "Open a branch on a forest lot"},
	{"title": "Suki", "goal": "suki", "target": 2, "reward": 250, "text": "Earn %d suki (regular customers)"},
	{"title": "Barangay favorite", "goal": "served", "target": 100, "reward": 300, "text": "Serve %d customers"},
	{"title": "Bright lights", "goal": "tier", "target": 3, "reward": 400, "text": "Upgrade the store to Osev"},
	{"title": "One week together", "goal": "nights", "target": 7, "reward": 500, "text": "Survive %d nights"},
	{"title": "Open all night", "goal": "tier", "target": 4, "reward": 800, "text": "Upgrade the store to Sebin Evelyn"},
	{"title": "Forever partners", "goal": "nights", "target": 14, "reward": 1000, "text": "Survive %d nights"},
]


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
		out.append({"index": int(c.done), "title": ch.title, "reward": int(ch.reward)})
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
