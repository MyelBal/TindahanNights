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
	{"title": "One week together", "perk": "stronger_together", "goal": "simbang", "target": 7, "reward": 500, "text": "Survive %d Simbang Gabi nights"},
	{"title": "Open all night", "perk": "night_market", "goal": "tier", "target": 4, "reward": 800, "text": "Upgrade the store to PureG"},
	{"title": "Forever partners", "perk": "forever", "goal": "finale", "target": 1, "reward": 1000, "text": "Survive the Noche Buena siege"},
]


## Harbor town's chapters (town 2, TownRules): the same goal kinds, its own perks.
const HARBOR_CHAPTERS := [
	{"title": "A stall on the pier", "perk": "sea_breeze", "goal": "served", "target": 30, "reward": 300, "text": "Serve %d customers"},
	{"title": "First tide", "perk": "harbor_watch", "goal": "nights", "target": 1, "reward": 300, "text": "Survive %d night"},
	{"title": "Hold the docks", "perk": "lantern_eyes", "goal": "towers", "target": 5, "reward": 350, "text": "Have %d towers standing"},
	{"title": "The hopping dead", "perk": "jade_charm", "goal": "bosses", "target": 1, "reward": 450, "text": "Defeat %d boss"},
	{"title": "Night market", "perk": "haggler", "goal": "served", "target": 150, "reward": 450, "text": "Serve %d customers"},
	{"title": "Regulars at sea", "perk": "fisher_friends", "goal": "suki", "target": 4, "reward": 400, "text": "Earn %d suki (regular customers)"},
	{"title": "A second stall", "perk": "trade_route", "goal": "branches", "target": 1, "reward": 500, "text": "Open a branch"},
	{"title": "Lantern festival", "perk": "lucky_lanterns", "goal": "simbang", "target": 7, "reward": 700, "text": "Survive %d lantern nights"},
	{"title": "Year of the couple", "perk": "good_fortune", "goal": "finale", "target": 1, "reward": 1500, "text": "Survive the Lunar New Year siege"},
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
	"sea_breeze": {"name": "Sea breeze", "kind": "pace", "value": 0.05, "text": "Customers come 5% more often"},
	"harbor_watch": {"name": "Harbor watch", "kind": "store_hp", "value": 60, "text": "+60 store HP"},
	"lantern_eyes": {"name": "Lantern eyes", "kind": "bounty", "value": 0.1, "text": "+10% coins per creature"},
	"jade_charm": {"name": "Jade charm", "kind": "boss_dmg", "value": 0.15, "text": "Bosses take 15% more damage"},
	"haggler": {"name": "Haggler", "kind": "crate", "value": 0.1, "text": "Wholesale boxes cost 10% less"},
	"fisher_friends": {"name": "Fisher friends", "kind": "tip", "value": 2, "text": "+₱2 on every tip"},
	"trade_route": {"name": "Trade route", "kind": "branch", "value": 0.2, "text": "Branches earn 20% more"},
	"lucky_lanterns": {"name": "Lucky lanterns", "kind": "repair", "value": 0.2, "text": "Dawn repairs cost 20% less"},
	"good_fortune": {"name": "Good fortune", "kind": "tip", "value": 3, "text": "+₱3 on every tip"},
}


## Map 1's calendar (docs/STAGES.md): night N is December N, in three acts and a finale. Each act ends on
## its boss night (`last`); the next act starts at a dawn on or after it only once the act's gate is met
## (gate_met), so a couple who is not ready plays "advent" nights at the same difficulty until they are and
## never loses progress. `chapters`: the CHAPTERS the act holds, for showing (chapters still finish in
## CHAPTERS order, so an old save's `done` count keeps its meaning).
## `gate`: what opens the next act, as data: "kill" a boss type, a store "tier", "chapters" (every chapter
## up to this act's last one done); several keys must all hold; empty never opens (the finale).
const ACTS := [
	{"name": "Sari-sari", "last": 6, "boss": "boss_kapre", "chapters": [0, 1, 2, 3, 4], "gate": {"kill": "boss_kapre"}, "gate_text": "the Kapre Lord defeated"},
	{"name": "Moving up", "last": 15, "boss": "boss_aswang", "chapters": [5, 6, 7, 8, 9, 11], "gate": {"tier": 3}, "gate_text": "the store at Osev"},
	{"name": "Simbang Gabi", "last": 23, "boss": "boss", "chapters": [10, 12, 13], "gate": {"tier": 4, "chapters": true}, "gate_text": "PureG and every Simbang Gabi chapter"},
	{"name": "Christmas Eve", "last": 24, "boss": "", "chapters": [14], "gate": {}, "gate_text": ""},
]
## Harbor town's acts (its own bosses: the harbor's folklore).
const HARBOR_ACTS := [
	{"name": "The pier", "last": 6, "boss": "boss_jiangshi", "chapters": [0, 1, 2, 3], "gate": {"kill": "boss_jiangshi"}, "gate_text": "the Jiangshi Elder defeated"},
	{"name": "Night market", "last": 15, "boss": "boss_penanggalan", "chapters": [4, 5, 6], "gate": {"chapters": true}, "gate_text": "every Night market chapter"},
	{"name": "Lanterns", "last": 23, "boss": "boss_pontianak", "chapters": [7], "gate": {"chapters": true}, "gate_text": "every Lanterns chapter"},
	{"name": "Lunar New Year", "last": 24, "boss": "", "chapters": [8], "gate": {}, "gate_text": ""},
]
const HARBOR_BOSSES := ["boss_jiangshi", "boss_penanggalan", "boss_pontianak"]
## The index of the finale act: reached, the next night is the Noche Buena siege.
const FINALE := 3
## After the siege is survived: the barangay's endless nights (the ending and the Stay / Move on choice).
const AFTER := 4
## The finale's last wave brings every act's boss.
const FINALE_BOSSES := ["boss_kapre", "boss_aswang", "boss"]


## The current town's chapters, acts and finale bosses (TownRules).
static func chapters(s: Dictionary) -> Array:
	return HARBOR_CHAPTERS if TownRules.id(s) == "harbor" else CHAPTERS


static func acts(s: Dictionary) -> Array:
	return HARBOR_ACTS if TownRules.id(s) == "harbor" else ACTS


static func finale_bosses(s: Dictionary) -> Array:
	return (HARBOR_BOSSES if TownRules.id(s) == "harbor" else FINALE_BOSSES).duplicate()


## How many waves a night brings, by the calendar: [from this night on, waves]. The nights grow with the month (the
## user, 2026-12-09: "not necessary and forced 10 waves each nights"): short ones to learn on, a step up after every
## boss, nine on the eve, and TEN ONLY on Sitan's night. WaveDirector sizes the night to its waves (night_sec, amount).
const WAVE_PLAN := [[1, 4], [6, 5], [7, 6], [15, 7], [20, 8], [23, 9]]
const FINALE_WAVES := 10
## The endless nights after the finale, and the fewest in a later town (the couple arrives strong).
const AFTER_WAVES := 8
const LATER_TOWN_WAVES := 6


## The waves of calendar night `n` (1-based) when every act is on time.
static func waves_of(n: int) -> int:
	var finale := int(ACTS[FINALE].last)
	if n >= finale:
		return FINALE_WAVES if n == finale else AFTER_WAVES
	var out := int(WAVE_PLAN[0][1])
	for step in WAVE_PLAN:
		if n >= int(step[0]):
			out = int(step[1])
	return out


## Tonight's waves. An act held past its boss night (an advent night) stays at that night's count; a finale without
## a final boss of its own has as many as its eve.
static func wave_count(s: Dictionary) -> int:
	var a := act(s)
	if a >= AFTER:
		return AFTER_WAVES
	var last := int(acts(s)[a].last)
	if a == FINALE:
		return FINALE_WAVES if FinalBossRules.boss_for(s) != "" else waves_of(last - 1)
	var n := waves_of(mini(TownRules.night(s), last))
	return n if int(TownRules.info(s).harder) == 0 else maxi(LATER_TOWN_WAVES, n)


## The barangay's calendar date of its night `day` (night 1 is December 1); Christmas Eve and Day by name.
static func date_text(day: int) -> String:
	return TownRules.date_text({}, day)


## The act in progress (0-based; FINALE once the finale is next, AFTER once it is survived).
static func act(s: Dictionary) -> int:
	return clampi(int(data(s).get("act", 0)), 0, AFTER)


## Whether act `a`'s gate to the next act is met: every key of its gate holds. An empty gate (the finale)
## or an unknown key is never met (fail closed).
static func gate_met(s: Dictionary, a: int) -> bool:
	var all := acts(s)
	if a < 0 or a >= all.size():
		return false
	var g: Dictionary = all[a].gate
	if g.is_empty():
		return false
	for k in g:
		match str(k):
			"kill":
				if stat(s, "k_" + str(g.kill)) < 1:
					return false
			"tier":
				if int(s.get("store_tier", 1)) < int(g.tier):
					return false
			"chapters":
				if current(s) <= int(all[a].chapters.max()):
					return false
			_:
				return false
	return true


## What tonight is: "normal", "boss" (the act's boss night), "advent" (past the boss night, the gate not
## met yet) or "finale". After the finale every night is "normal" (endless).
static func night_kind(s: Dictionary) -> String:
	var a := act(s)
	if a >= AFTER:
		return "normal"
	if a == FINALE:
		return "finale"
	var day := TownRules.night(s)
	var last := int(acts(s)[a].last)
	return "normal" if day < last else ("boss" if day == last else "advent")


## Host, at a survived night's dawn: start every act whose boss night has passed and whose gate is met
## (an old save past several boss nights catches up at once); a survived finale counts the siege and
## leaves the calendar for the endless nights. Returns true when the act changed.
static func advance(s: Dictionary) -> bool:
	var c := data(s)
	var a := act(s)
	var start := a
	if a == FINALE:
		add_stat(s, "finale")
		a = AFTER
	while a < FINALE and TownRules.night(s) >= int(acts(s)[a].last) and gate_met(s, a):
		a += 1
	c.act = a
	return a != start


## The night number the waves are built for (WaveDirector) on the town's night `n`: `n`, except that advent
## nights hold their act's boss night difficulty (a couple who is not ready is not crushed while catching up)
## and the siege is always the finale night's; plus the town's `harder` nights (TownRules).
static func wave_night(s: Dictionary, n: int) -> int:
	var a := act(s)
	var extra := int(TownRules.info(s).harder)
	if a >= AFTER:
		return n + extra
	return mini(n, int(acts(s)[a].last)) + extra


## The bosses tonight must bring (the WaveDirector adds any missing to the last wave): the act's boss on
## its boss night and advent nights, all three on the siege.
static func night_bosses(s: Dictionary) -> Array:
	match night_kind(s):
		"boss", "advent":
			return [str(acts(s)[act(s)].boss)]
		"finale":
			return finale_bosses(s)
	return []


## The bosses the barangay's night `n` brings when every act's gate is met on time (the simulations:
## tests/sim_economy.gd, tests/td_nights.gd): an act's boss on its last night, every boss on the finale.
static func bosses_on_time(n: int) -> Array:
	for a in ACTS.size():
		if int(ACTS[a].last) == n:
			return FINALE_BOSSES.duplicate() if a == FINALE else [str(ACTS[a].boss)]
	return []


## "December 9 · Act 2: Moving up" (the finale reads "Finale: Christmas Eve", after it "The barangay").
static func calendar_line(s: Dictionary) -> String:
	var a := act(s)
	var t := TownRules.info(s)
	var where := str(t.name) if a >= AFTER else ("Finale: %s" % t.finale if a == FINALE else "Act %d: %s" % [a + 1, acts(s)[a].name])
	return "%s · %s" % [TownRules.date_text(s, TownRules.night(s)), where]


## The ways on after the finale: stay in this town (endless nights, nothing lost) or move to the next town
## with your progress (TownRules.move).
const ENDINGS := ["stay", "move"]


## Whether `choice` can be taken now: staying always; moving only when the next town is built (TownRules).
static func ending_open(s: Dictionary, choice: String) -> bool:
	return choice == "stay" or (choice == "move" and TownRules.can_move(s))


## Whether the ending (Christmas morning, the credits, the choice) is waiting to be shown: the siege is
## survived and no choice is made yet.
static func ending_due(s: Dictionary) -> bool:
	return act(s) >= AFTER and str(data(s).get("ending", "")) == ""


## Host: record the couple's choice after the finale. "ok"; "dup" when a choice already stands (the
## partner's press, a retry); "early" before the finale is won; "closed" for a town not open yet; "bad"
## for anything else.
static func choose_ending(s: Dictionary, choice: String) -> String:
	if not ENDINGS.has(choice):
		return "bad"
	if act(s) < AFTER:
		# Just after a move the new town is at act 0: the partner's second press is a duplicate, not early.
		return "dup" if choice == "move" and TownRules.just_moved(s) else "early"
	if str(data(s).get("ending", "")) != "":
		return "dup"
	if not ending_open(s, choice):
		return "closed"
	data(s).ending = choice
	if choice == "move":
		var r := TownRules.move(s, TownRules.next_town(s))
		if r != "ok":   # can_move held just above, so this is a rules bug: undo rather than leave a half choice
			data(s).ending = ""
			return r
	return "ok"


## What tonight holds when it is not a plain night, for the HUD ("" on a normal night).
static func tonight_text(s: Dictionary) -> String:
	var a := act(s)
	match night_kind(s):
		"boss":
			return "Tonight: the %s comes" % str(FolkloreModels.NAMES.get(str(acts(s)[a].boss), "boss"))
		"advent":
			return "Advent night: %s needs %s" % [acts(s)[a + 1].name, str(acts(s)[a].gate_text)]
		"finale":
			return "Tonight: %s" % TownRules.info(s).siege
	return ""


## The perks of every finished chapter, in order: those carried from earlier towns, then this town's.
static func perks(s: Dictionary) -> Array:
	var out: Array = (data(s).get("carried", []) as Array).duplicate()
	var chs := chapters(s)
	for i in mini(current(s), chs.size()):
		out.append(str(chs[i].perk))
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


## Index of the chapter in progress, or chapters(s).size() when the town's campaign is complete.
static func current(s: Dictionary) -> int:
	return int(data(s).done)


static func goal_text(ch: Dictionary) -> String:
	var t: String = ch.text
	return t % int(ch.target) if t.contains("%d") else t


## HUD text: the chapter in progress, with a first line for tonight when it is not a plain night
## (tonight_text: the boss, the gate an advent night waits on, the finale).
static func hud_line(s: Dictionary) -> String:
	var i := current(s)
	var line := "Campaign complete. Thank you for playing together."
	var chs := chapters(s)
	if i < chs.size():
		var ch: Dictionary = chs[i]
		line = "Chapter %d: %s   %s  %d/%d" % [i + 1, ch.title, goal_text(ch), mini(progress(s, ch.goal), int(ch.target)), ch.target]
	var tonight := tonight_text(s)
	return line if tonight == "" else tonight + "\n" + line


## Host: complete every chapter whose goal is met, in order. Pays rewards. Returns the finished chapters.
static func check(s: Dictionary) -> Array:
	var out := []
	var c := data(s)
	var chs := chapters(s)
	while int(c.done) < chs.size():
		var ch: Dictionary = chs[int(c.done)]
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
				if act(s) == 2:   # the nights of the Simbang Gabi act, advent nights included
					add_stat(s, "simbang")
				advance(s)
			return true
		"kill":
			if str(d.get("type", "")).begins_with("boss"):
				add_stat(s, "bosses")
				add_stat(s, "k_" + str(d.type))   # which boss, for the act gates
				return true
		"result":
			if d.get("action", "") == "upgrade" and d.get("result", "") == "evolved":
				add_stat(s, "evolves")
				return true
			if d.get("action", "") == "chest" and int(d.get("coins", 0)) > 0:
				add_stat(s, "chests")
				return true
	return false
