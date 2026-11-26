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
	"spotlights": 1.5,  # the town's spotlights wake and sweep toward the cave
	"rumble": 5.0,      # the ground shakes, dust pours from the cave
	"burst": 7.5,       # the cave mouth breaks open
	"emerge": 8.5,      # he walks out
	"speak": 11.0,      # his three lines
	"bleed": 21.5,      # he raises his arms: the sky turns red, the rot begins
	"awake": 24.0,      # letterbox out, his name, the fight
}
const LINE_SEC := 3.5   # each line's share of the "speak" beat

const HP_BASE := 9000   # Zombie STATS hp for boss_sitan, before the night's scaling
const HP_PER_PLAYER := 0.5   # each player past the first adds half again

## His skills. `r`: reach from him (m); `cd`: seconds between casts; `stun`/`blight`: seconds applied; `one`:
## only the highest-level tower in reach. WARN seconds of a ground ring come before each one lands.
const SKILLS := {
	"gaze": {"name": "Gaze of the Pit", "r": 12.0, "cd": 14.0, "stun": 5.0},
	"blight": {"name": "Blight", "r": 18.0, "cd": 20.0, "blight": 10.0},
	"unmaking": {"name": "Unmaking", "r": 25.0, "cd": 26.0, "stun": 7.0, "blight": 10.0, "one": true},
}
const SKILL_ORDER := ["gaze", "blight", "unmaking"]
const FIRST_CAST := {"gaze": 4.0, "blight": 9.0, "unmaking": 16.0}   # seconds after awake
const WARN := 1.0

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
## dawn it heals back in HEAL_SEC.
const ROT_SPEED := 3.0
const ROT_EDGE := 6.0
const ROT_MAX := 140.0
const HEAL_SEC := 6.0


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


## His lane: the cave the last sub-boss came out of, else the first of the night's open lanes.
static func pick_lane(last_boss_lane: String, open_lanes: Array) -> String:
	if last_boss_lane != "" and (open_lanes.is_empty() or open_lanes.has(last_boss_lane)):
		return last_boss_lane
	return str(open_lanes[0]) if not open_lanes.is_empty() else "south_w"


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
