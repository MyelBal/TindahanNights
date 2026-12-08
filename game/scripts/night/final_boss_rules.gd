class_name FinalBossRules
extends RefCounted
## The finale's last act (docs/FINAL_BOSS.md): when every creature of the finale night is dead, the town's
## final boss is summoned with a cutscene, the town rots around him and dawn waits until he falls. He stuns
## and blights towers; only the Parol and the Kampana purify them. Pure rules (no scene): the stage machine,
## his lane, HP, the cutscene's beats, his skills and their targets, tower statuses and the purify trigger,
## and how far the rot has spread. NightDirector, Tower and the world's cutscene play what these decide.

## Each town's final boss (TownRules ids). A town without one ends its finale the old way.
const BOSS := {"barangay": "boss_sitan"}
const NAMES := {"boss_sitan": "Sitan, Lord of the Underworld"}
## What he says when he comes out, a line at a time (original words; "..." is a long pause in the voice).
const LINES := {"boss_sitan": [
	"So... this is the little light... that kept my children out of the dark.",
	"Twenty-four nights... you lit your stars... you rang your bells.",
	"Tonight... every light goes out.",
]}

## The stage machine on s.night.final: "" (none yet) -> "summon" (the cutscene) -> "awake" (the fight) -> "down".
const STAGES := ["", "summon", "awake", "down"]

## Cutscene beats (seconds from the summon), the same on every peer.
const BEATS := {
	"dark": 0.0,        # letterbox in, the lights die, the music stops
	"spotlights": 1.0,  # the town's spotlights wake and sweep toward the cave
	"rumble": 3.2,      # the caves shake, the ground between them cracks and glows
	"burst": 5.0,       # the caves blow apart, the pit opens and he climbs out of it (SitanClimb)
	"speak": 15.5,      # his three lines
	"bleed": 26.0,      # he raises his arms: the sky turns red, the rot begins
	"awake": 28.5,      # letterbox out, his name, the fight
}
const LINE_SEC := 3.5   # each line's share of the "speak" beat

## The caves that break when he comes: his lane's, and any other whose mouth is within TWIN_DIST of it (the two
## south caves stand side by side). A pit into the underworld opens in the middle of them, TWIN_R wide (metres
## from its middle) for a pair, ONE_R for a single cave. He climbs out over its town-side rim (SitanClimb) and
## ends REST_OUT beyond it, which is where the host stands him from the start.
const TWIN_DIST := 8.0
const TWIN_R := 5.0
const ONE_R := 3.8
const REST_OUT := SitanClimb.REST_Z

## What climbs out of the pit with him: a pack while he speaks, then GOON_PACK more every GOON_EVERY seconds of
## the fight, never more than GOON_ALIVE at once nor GOON_TOTAL in all. Light creatures: their HP together stays
## a small share of his (test_final_boss_rules), so they distract a defense but do not decide the fight.
const GOONS := {"boss_sitan": ["walker", "duwende", "runner", "duwende", "walker", "runner"]}
const GOON_FIRST := 6
const GOON_FIRST_AT := 8.4   # seconds into the cutscene: they scramble out round him while he hauls himself up
const GOON_GAP := 0.6
const GOON_PACK := 2
const GOON_EVERY := 14.0
const GOON_ALIVE := 10
const GOON_TOTAL := 30
const GOON_CLIMB := 1.1      # seconds each takes to climb over the rim (held and untargetable meanwhile)

## His death scene (seconds from his fall), the same on every peer: he sinks to his knees and says his last
## line, light cracks out of him, he bursts, the rot heals and the sky clears, VICTORY, then the dawn.
const DEATH_BEATS := {
	"kneel": 0.0,    # letterbox in, his staff falls, he drops to his knees, his last words
	"crack": 3.0,    # light splits him from inside, the ground shakes
	"burst": 5.0,    # a white flash: he is gone; the rot starts to heal
	"title": 6.5,    # VICTORY
	"end": 9.5,      # the camera and controls are handed back; the host ends the night (dawn)
}
const DEATH_LINE := {"boss_sitan": "The dark... always... comes back."}

## Tuned so only a strong defense wins (test_final_boss_rules: two evolved railguns with support beat him in
## his walk, a row of level-2 turrets does not).
const HP_BASE := 14000   # Zombie STATS hp for boss_sitan, before the night's scaling
const HP_PER_PLAYER := 0.5   # each player past the first adds half again

## His skills. `r`: reach from him (m); `cd`: seconds between casts; `stun`/`blight`: seconds applied; `one`:
## only the highest-level tower in reach. WARN seconds of a ground ring come before each one lands.
const SKILLS := {
	"gaze": {"name": "Gaze of the Pit", "r": 12.0, "cd": 14.0, "stun": 5.0},
	"blight": {"name": "Blight", "r": 18.0, "cd": 20.0, "blight": 10.0},
	"unmaking": {"name": "Unmaking", "r": 25.0, "cd": 26.0, "stun": 7.0, "blight": 10.0, "one": true},
	# Not in SKILL_ORDER: only a Bungisngis throws it (BungisngisBrain), the final boss never casts it.
	"rock": {"name": "Bungisngis rock", "r": 2.0, "cd": 7.0, "stun": 4.0},
}
const SKILL_ORDER := ["gaze", "blight", "unmaking"]
const FIRST_CAST := {"gaze": 4.0, "blight": 9.0, "unmaking": 16.0}   # seconds after awake
const WARN := 1.0

## User: "he will teleport or jump in front of these neighborhood to attack them then once all destroyed he
## will then teleport right at his starting point to now walk straight to the store". A blink takes BLINK_SEC
## (he sinks into smoke, is moved at the half, rises out of it): untargetable and still meanwhile.
const BLINK_SEC := 1.2
## User: "he can cast skills or spell but by doing so he is stalled and not moving for some time thats the
## main chance to rig him up". Each cast roots him CAST_SEC (the warning second included).
const CAST_SEC := 2.5

## Tower statuses: stunned towers do not fire; blighted ones deal BLIGHT_DMG of their damage at BLIGHT_RATE
## of their rate. A warded tower (just purified) shrugs both off.
const BLIGHT_DMG := 0.5
const BLIGHT_RATE := 0.6
const WARD_SEC := 3.0

## The towers that purify, the skill each one has, and its cooldown by tower level (3 = evolved).
const PURIFIERS := {
	"parol": {"name": "Star's Mercy", "icon": "star"},
	"kampana": {"name": "Angelus Toll", "icon": "bell"},
}
const PURIFY_CD := [18.0, 13.0, 8.0]

## The rot: its front leaves the cave at ROT_SPEED m/s (ROT_EDGE m soft band) and stops at ROT_MAX; at
## his death it heals back in HEAL_SEC, starting at the death scene's "burst".
const ROT_SPEED := 3.0
const ROT_EDGE := 6.0
const ROT_MAX := 140.0
const HEAL_SEC := 4.0


## The final boss of this town ("" when it has none).
static func boss_for(s: Dictionary) -> String:
	return str(BOSS.get(TownRules.id(s), ""))


## Should the cleared night summon him instead of ending? Only on the finale, only once, and only if this
## town has one. Fails closed: an unknown stage never summons again.
static func should_summon(s: Dictionary) -> bool:
	if boss_for(s) == "" or CampaignRules.night_kind(s) != "finale":
		return false
	return stage(s) == ""


static func stage(s: Dictionary) -> String:
	var f: Dictionary = s.get("night", {}).get("final", {})
	return str(f.get("stage", ""))


## Move the stage machine from `from` to `to`. Returns false (and changes nothing) unless the machine is at
## `from` and `to` is the very next stage: a doubled event or a late packet cannot replay a transition.
static func advance(s: Dictionary, from: String, to: String) -> bool:
	var i := STAGES.find(from)
	if i < 0 or i + 1 >= STAGES.size() or STAGES[i + 1] != to or stage(s) != from:
		return false
	if not s.has("night"):
		s["night"] = {}
	var f: Dictionary = s.night.get("final", {})
	f["stage"] = to
	s.night["final"] = f
	return true


## A player's vote to skip his speech, `t` seconds into it on the host's clock, `seen` the day they saw it on.
## "ok" (counted), "again" (already in) or "late" (he is not speaking any more, or it is another night's vote).
static func vote_skip(s: Dictionary, peer: int, seen: int, t: float) -> String:
	if stage(s) != "summon" or t >= float(BEATS.awake) or seen != int(s.get("day", 0)):
		return "late"
	var votes: Array = s.night.final.get("skip", [])
	if votes.has(peer):
		return "again"
	votes.append(peer)
	s.night.final["skip"] = votes
	return "ok"


## How many of `players` (those in the game now) have voted: a partner who left no longer counts.
static func skip_votes(s: Dictionary, players: Array) -> int:
	var votes: Array = s.get("night", {}).get("final", {}).get("skip", [])
	return players.reduce(func(n: int, p: Variant) -> int: return n + (1 if votes.has(int(p)) else 0), 0)


## Every player has voted and he still speaks: the host ends the speech now. False again once its clock stands
## at "awake", so it happens once.
static func skip_agreed(s: Dictionary, players: Array, t: float) -> bool:
	if stage(s) != "summon" or t >= float(BEATS.awake) or players.is_empty():
		return false
	return skip_votes(s, players) == players.size()


## The lanes whose caves break for him (his own first). Fails closed: an unknown lane breaks only its own.
static func broken_caves(lane: String) -> Array:
	var out := [lane]
	if not LaneMap.LANES.has(lane):
		return out
	var at := CaveMouth.spawn_point(lane)
	for other in LaneMap.ORDER:
		if other != lane and sqrt(_flat_d2(at, CaveMouth.spawn_point(other))) <= TWIN_DIST:
			out.append(other)
	return out


## The pit's middle (on the ground) and its radius.
static func pit_at(lane: String) -> Vector3:
	var lanes := broken_caves(lane)
	var sum := Vector3.ZERO
	for l in lanes:
		sum += CaveMouth.spawn_point(l)
	sum /= float(lanes.size())
	return Vector3(sum.x, 0.0, sum.z)


static func pit_r(lane: String) -> float:
	return TWIN_R if broken_caves(lane).size() > 1 else ONE_R


## A spot `from_rim` metres beyond the pit's rim on the town side (negative: inside it), turned `angle` radians
## round the pit.
static func pit_side(lane: String, from_rim: float, angle := 0.0) -> Vector3:
	var town := -CaveMouth.out_dir(lane)
	town.y = 0.0
	return pit_at(lane) + town.normalized().rotated(Vector3.UP, angle) * (pit_r(lane) + from_rim)


## The pack's creature number `i`: its type, its lane (the broken caves' in turn) and where it climbs out.
static func goon(boss: String, lane: String, i: int) -> Dictionary:
	var kinds: Array = GOONS.get(boss, [])
	if kinds.is_empty() or i < 0 or i >= GOON_TOTAL:
		return {}
	var lanes := broken_caves(lane)
	var angle := (float(i % GOON_FIRST) / float(GOON_FIRST - 1) - 0.5) * 2.2
	return {"type": str(kinds[i % kinds.size()]), "lane": str(lanes[i % lanes.size()]), "at": pit_side(lane, -0.3, angle)}


## How many of them are due in all `t` seconds into the cutscene, or `fight` seconds into the fight (-1: not yet).
static func goons_due(t: float, fight: float) -> int:
	if fight >= 0.0:
		return mini(GOON_TOTAL, GOON_FIRST + GOON_PACK * int(floor(fight / GOON_EVERY)))
	if t < GOON_FIRST_AT:
		return 0
	return mini(GOON_FIRST, 1 + int(floor((t - GOON_FIRST_AT) / GOON_GAP)))


## His lane: the cave the last sub-boss came out of, else the first of the night's open lanes.
static func pick_lane(last_boss_lane: String, open_lanes: Array) -> String:
	if last_boss_lane != "" and (open_lanes.is_empty() or open_lanes.has(last_boss_lane)):
		return last_boss_lane
	return str(open_lanes[0]) if not open_lanes.is_empty() else "south_w"


## His house tour (user: "sitan will destroy all neighbor first before going to the store"): every standing
## neighbor's house, nearest first from his cave and then from each ruin, as [{id, wp, point}]: `wp` is his
## lane's waypoint nearest the house (he walks the lane to it for the first one), `point` where he stands.
static func house_tour(s: Dictionary, lane: String) -> Array:
	HouseRules.ensure(s)
	var p := LaneMap.path(lane)
	var left := []
	for id in HouseRules.HOUSES.size():
		if HouseRules.hp(s, id) > 0:
			left.append(id)
	var out := []
	var at: Vector3 = p[0]
	while not left.is_empty():
		var best := -1
		var best_d := INF
		for id in left:
			var d := _flat_d2(at, HouseRules.center(id))
			if d < best_d:
				best_d = d
				best = id
		left.erase(best)
		var wp := 0
		var wd := INF
		for i in p.size():
			var d := _flat_d2(p[i], HouseRules.center(best))
			if d < wd:
				wd = d
				wp = i
		var from: Vector3 = p[wp] if out.is_empty() else at
		var point := HouseRules.attack_point(best, from)
		out.append({"id": best, "wp": wp, "point": point})
		at = point
	return out


## The share of his walk he spends rooted casting: each skill roots him CAST_SEC once per cooldown.
static func stall_share() -> float:
	var k := 0.0
	for sk in SKILL_ORDER:
		k += CAST_SEC / float(SKILLS[sk].cd)
	return minf(k, 0.9)


## Seconds from his waking to the store: a blink and `house_sec` of smashing per house on his tour, a blink
## back to his cave, then the whole lane at `speed`, slowed by the casts that root him.
static func fight_seconds(s: Dictionary, lane: String, speed: float, house_sec: float) -> float:
	var walk := walk_seconds(Array(LaneMap.path(lane)), speed) / (1.0 - stall_share())
	var n := house_tour(s, lane).size()
	if n > 0:
		walk += float(n) * (BLINK_SEC + house_sec) + BLINK_SEC
	return walk


## Seconds he needs to walk `points` in order at `speed` m/s (his lurch averages LURCH of his speed).
const LURCH := 0.8


static func walk_seconds(points: Array, speed: float) -> float:
	var d := 0.0
	for i in range(1, points.size()):
		d += sqrt(_flat_d2(points[i - 1], points[i]))
	return d / maxf(0.01, speed * LURCH)


## His HP for `players` at the night's HP multiplier (one boss: never cut by the crowd cap).
static func hp(night_mult: float, players: int) -> int:
	return int(round(HP_BASE * night_mult * (1.0 + HP_PER_PLAYER * maxi(0, players - 1))))


## Which beat the cutscene is in at `t` seconds (the last one whose time has come).
static func beat_at(t: float) -> String:
	var best := "dark"
	var best_t := -1.0
	for b in BEATS:
		var bt := float(BEATS[b])
		if t >= bt and bt > best_t:
			best = b
			best_t = bt
	return best


## Which beat of his death scene it is `t` seconds after he fell.
static func death_beat_at(t: float) -> String:
	var best := "kneel"
	var best_t := -1.0
	for b in DEATH_BEATS:
		var bt := float(DEATH_BEATS[b])
		if t >= bt and bt > best_t:
			best = b
			best_t = bt
	return best


## Every line he says, in order: his entrance lines, then his last (the voice is built for all of them at once).
static func all_lines(boss: String) -> Array:
	var out: Array = LINES.get(boss, []).duplicate()
	if DEATH_LINE.has(boss):
		out.append(DEATH_LINE[boss])
	return out


## The line being spoken at `t` seconds of the cutscene (-1 for none).
static func line_at(t: float, boss: String) -> int:
	var lines: Array = LINES.get(boss, [])
	var k := int(floor((t - float(BEATS.speak)) / LINE_SEC))
	return k if t >= float(BEATS.speak) and k >= 0 and k < lines.size() else -1


## The towers a skill lands on: `towers` is [{pad, pos: Vector3, level, warded: bool}], `at` his position.
## Returns the pads hit (warded towers are skipped; "one" picks the highest level, nearest on a tie).
static func skill_targets(skill: String, at: Vector3, towers: Array) -> Array:
	var sk: Dictionary = SKILLS.get(skill, {})
	if sk.is_empty():
		return []   # unknown skill: nothing (fail closed)
	var r2 := float(sk.r) * float(sk.r)
	var hits := []
	for t in towers:
		if bool(t.get("warded", false)):
			continue
		var d2 := _flat_d2(t.pos, at)
		if d2 <= r2:
			hits.append({"pad": int(t.pad), "lv": int(t.level), "d2": d2})
	if bool(sk.get("one", false)) and not hits.is_empty():
		hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.lv > b.lv or (a.lv == b.lv and a.d2 < b.d2))
		hits = [hits[0]]
	var out := []
	for h in hits:
		out.append(int(h.pad))
	return out


## Seconds between purifies for a purifier at tower `level` (1..3).
static func purify_cd(level: int) -> float:
	return float(PURIFY_CD[clampi(level, 1, PURIFY_CD.size()) - 1])


## Does a ready purifier at `at` with `reach` see a tower to cleanse? `afflicted`: [{pad, pos}] of the stunned
## or blighted towers. Returns the pads in reach (empty: stay ready).
static func purify_targets(at: Vector3, reach: float, afflicted: Array) -> Array:
	var out := []
	for t in afflicted:
		if _flat_d2(t.pos, at) <= reach * reach:
			out.append(int(t.pad))
	return out


## A tower's damage and rate multipliers with its status ({stun: s left, blight: s left}).
static func fire_mult(status: Dictionary) -> Dictionary:
	if float(status.get("stun", 0.0)) > 0.0:
		return {"dmg": 0.0, "rate": 0.0}
	if float(status.get("blight", 0.0)) > 0.0:
		return {"dmg": BLIGHT_DMG, "rate": BLIGHT_RATE}
	return {"dmg": 1.0, "rate": 1.0}


## Apply a skill's statuses to a tower's status dictionary (in place). A ward blocks it; longer wins.
static func afflict(status: Dictionary, skill: String) -> bool:
	if float(status.get("ward", 0.0)) > 0.0:
		return false
	var sk: Dictionary = SKILLS.get(skill, {})
	if sk.is_empty():
		return false
	for k in ["stun", "blight"]:
		if sk.has(k):
			status[k] = maxf(float(status.get(k, 0.0)), float(sk[k]))
	return true


## Purify a tower's status (in place): stun and blight gone, warded for WARD_SEC.
static func cleanse(status: Dictionary) -> void:
	status.erase("stun")
	status.erase("blight")
	status["ward"] = WARD_SEC


## Count a status down by `dt` (in place); returns true while anything is left.
static func tick_status(status: Dictionary, dt: float) -> bool:
	for k in status.keys():
		status[k] = float(status[k]) - dt
		if float(status[k]) <= 0.0:
			status.erase(k)
	return not status.is_empty()


static func afflicted(status: Dictionary) -> bool:
	return float(status.get("stun", 0.0)) > 0.0 or float(status.get("blight", 0.0)) > 0.0


## How far the rot has spread `t` seconds after the bleed beat (m from the cave), and at dawn, `heal`
## seconds into healing, how far it still reaches.
static func rot_radius(t: float) -> float:
	return clampf(t * ROT_SPEED, 0.0, ROT_MAX)


static func heal_radius(from_r: float, heal: float) -> float:
	return from_r * clampf(1.0 - heal / HEAL_SEC, 0.0, 1.0)


## How rotten a spot `d` metres from the cave is at front radius `r` (0 clean .. 1 fully rotten).
static func rot_at(d: float, r: float) -> float:
	if r <= 0.0:
		return 0.0
	return clampf((r - d) / ROT_EDGE, 0.0, 1.0)


static func _flat_d2(a: Vector3, b: Vector3) -> float:
	return (a.x - b.x) * (a.x - b.x) + (a.z - b.z) * (a.z - b.z)
