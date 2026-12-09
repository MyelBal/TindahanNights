class_name DevRules
extends RefCounted
## The command center (developer mode): open any December night, see what each night brings (its act,
## waves, bosses and memories), skip what is on screen. Pure rules; DevPanel draws them, the host applies them.
## A jump plays on its own save (SAVE), so the real town is never touched.

## The last date a jump offers: the finale is the 24th, the 25th the first night after it.
const LAST_DAY := 25
## The Monthsary is a date, not a night's memory (ChapterRules.MONTHSARY, NeighbourWatch).
const MONTHSARY_DAY := 9
## Coins a jump adds for each day skipped: a late night on the first day's purse cannot be built for.
const COINS_PER_DAY := 700
const SAVE := "user://save_dev.dat"
const MEMORY_FILE := "res://data/memory_chapter%d.json"
const MAX_MEMORY := 12
## The cheat a dev can switch on: every player hit does at least this much (towers keep their own damage).
const CHEAT_DAMAGE := 9999


## The act December `n` falls in when every act is on time (CampaignRules.ACTS): each act ends on its boss night.
static func act_for_day(n: int) -> int:
	for a in CampaignRules.ACTS.size():
		if n <= int(CampaignRules.ACTS[a].last):
			return a
	return CampaignRules.AFTER


## The date a memory plays (ChapterRules.chapter_due): memory `ch` at the dawn after night `ch`, the Monthsary
## on the 9th.
static func memory_day(ch: int) -> int:
	return MONTHSARY_DAY if ch == ChapterRules.MONTHSARY else ch


## The memories in the data, {chapter id: "Memory 2: The Spark"}.
static func memory_titles() -> Dictionary:
	var out := {}
	for ch in range(1, MAX_MEMORY + 1):
		var path := MEMORY_FILE % ch
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			var sub := str(d.get("subtitle", ""))
			out[ch] = str(d.get("title", "Memory %d" % ch)) + (": " + sub if sub != "" else "")
	return out


## Make the new game `s` start on December `day`: the acts before it done, the memories before it seen (that
## night's own memory still plays at its dawn), coins for the days skipped. `night`: it opens at nightfall
## (GameState.begin reads a closing-time phase as "open the night").
static func jump(s: Dictionary, day: int, night: bool, memories: Array) -> void:
	day = clampi(day, 1, LAST_DAY)
	s.day = day
	var a := act_for_day(day)
	var c := CampaignRules.data(s)
	c.act = a
	if a < CampaignRules.ACTS.size() and not CampaignRules.ACTS[a].chapters.is_empty():
		c.done = int(CampaignRules.ACTS[a].chapters[0])   # the chapters of the acts before it are done
	var seen: Array = []
	for ch in memories:
		if memory_day(int(ch)) < day:
			seen.append(int(ch))
	s.memories = seen
	s.money = int(s.get("money", 0)) + COINS_PER_DAY * (day - 1)
	s.phase = "summary" if night else "day"
	# The dawn voices (OmenRules) of the nights before it were heard at those dawns, not at this one.
	var omens: Array = []
	for o in OmenRules.OMENS.get(FinalBossRules.boss_for(s), []):
		var after := str(o.after)
		if (after == "" and day > 1) or (after != "" and _boss_act(after) < a):
			omens.append(str(o.id))
	c["omens"] = omens
	unlock_all(s)


## The act whose boss night `kind` comes on; past the calendar when no act has it.
static func _boss_act(kind: String) -> int:
	for i in CampaignRules.ACTS.size():
		if str(CampaignRules.ACTS[i].boss) == kind:
			return i
	return CampaignRules.ACTS.size()


## Every gun owned (levels already bought kept) and every tower line, their blueprints too: a dev tests any
## of them on any night.
static func unlock_all(s: Dictionary) -> void:
	var guns: Dictionary = s.get("guns", {})
	for g in GunRules.GUNS:
		if not guns.has(g):
			guns[g] = {"level": 1}
	s.guns = guns
	var bps: Dictionary = s.get("blueprints", {})
	for bp in GunRules.BLUEPRINT.values() + TowerRules.BP_PRICE.keys():
		bps[bp] = true
	s.blueprints = bps
	var towers: Array = s.get("tower_owned", [])
	for t in TowerRules.ALL:
		if not towers.has(t):
			towers.append(t)
	s.tower_owned = towers


## One row per December night: {day, act, waves, bosses (names), memories (titles)}.
static func calendar(titles: Dictionary) -> Array:
	var rows := []
	for n in range(1, LAST_DAY + 1):
		var a := act_for_day(n)
		var act_name := "After the finale"
		if a < CampaignRules.ACTS.size():
			act_name = "Act %d: %s" % [a + 1, CampaignRules.ACTS[a].name] if a < CampaignRules.FINALE else "Finale: %s" % CampaignRules.ACTS[a].name
		var bosses: Array = []
		for b in CampaignRules.bosses_on_time(n):
			bosses.append(boss_name(str(b)))
		if a == CampaignRules.FINALE and FinalBossRules.BOSS.has("barangay"):
			bosses.append(boss_name(str(FinalBossRules.BOSS.barangay)) + " (after the last wave)")
		var mems: Array = []
		for ch in titles:
			if memory_day(int(ch)) == n:
				mems.append(str(titles[ch]))
		rows.append({"day": n, "act": act_name, "waves": CampaignRules.waves_of(n), "bosses": bosses, "memories": mems})
	return rows


## The bosses a dev can call in at night (the act bosses and the final boss).
static func boss_kinds() -> Array:
	var out: Array = CampaignRules.FINALE_BOSSES.duplicate()
	out.append(str(FinalBossRules.BOSS.get("barangay", "")))
	return out.filter(func(k: Variant) -> bool: return str(k) != "")


static func boss_name(kind: String) -> String:
	return str(FolkloreModels.NAMES.get(kind, kind))


## What the quick Skip button does in `phase` ("" when there is nothing to skip).
static func skip_label(phase: String) -> String:
	match phase:
		"day":
			return "Skip day"
		"summary":
			return "To the night"
		"night":
			return "Skip night"
		"dawn":
			return "Next morning"
		"memory":
			return "Skip memory"
		"expedition":
			return "Go home"
	return ""
