class_name TowerRules
extends RefCounted
## Tower defense rules: four tower lines, three levels each (level 3 = EVOLVE into a new form),
## costs paid from the shared money (kill bounties + store earnings), targeting, build / upgrade / sell.

## The shooter id of the tower whose damage numbers are shown (0 = none). Set by the local selection.
static var focus_shooter := 0

## The five classic lines (saves from before STARTERS had all five from the start).
const ORDER := ["turret", "wizard", "cannon", "salt", "bomb"]
## A new game starts with two lines: the Turret and the Albularyo Tower. Every other line is unlocked in the
## Armory (UNLOCKS: money, a day, sometimes a blueprint from expedition chests) and fills one of the empty
## hotbar slots. You bring a LOADOUT of up to five.
const STARTERS := ["turret", "wizard"]
## Saves from towers_v 2 started with the Cannon instead of the Turret: they keep it (and that loadout).
const STARTERS_V2 := ["cannon", "wizard"]
## Save format: < 2 keeps the five classics owned, 2 keeps STARTERS_V2's cannon, 3 is today's.
const TOWERS_V := 3
## Every tower line.
const ALL := ["turret", "wizard", "cannon", "salt", "bomb", "bakod", "barracks", "parol", "lechon", "kampana", "garage", "airfield", "railgun", "paputok"]
const LOADOUT_SIZE := 5
## How long a Lechon Pit's fire keeps burning a creature after it leaves the coals.
const FIRE_SEC := 3.0
## The Kulog Coil's bolt sets what it holds alight: fire damage a second as a share of its own damage.
const KULOG_BURN := 0.12
## A fallen tanod comes back after this many seconds.
const RESPAWN := 9.0
const UNLOCKS := {
	"cannon": {"cost": 300, "day": 1},
	"salt": {"cost": 250, "day": 1},
	"bomb": {"cost": 450, "day": 2},
	"bakod": {"cost": 300, "day": 2},
	"barracks": {"cost": 600, "day": 3},
	"parol": {"cost": 750, "day": 4},
	"lechon": {"cost": 700, "day": 4},
	"kampana": {"cost": 1100, "day": 6},
	"garage": {"cost": 900, "day": 5},
	"airfield": {"cost": 1400, "day": 7},
	"railgun": {"cost": 2500, "day": 8, "bp": "bp_railgun"},
	# Harbor town's own tower (#35 step 5d): unlocked only while the store is in that town ("town"), then kept.
	"paputok": {"cost": 1200, "day": 1, "town": "harbor"},
}
## The railgun's blueprint can also be bought in the Armory, at a steep price (if no chest gives it).
const BP_PRICE := {"bp_railgun": 6000}
## Each tower line's grade, 1 to 5 stars (user: "towers must be categorized highlighted with grade like 1 star
## tower up to 5 stars"): how strong and how late the line is. The loadout grid is sorted by it and each tile
## wears its grade's color and stars.
const GRADE := {
	"turret": 1, "wizard": 1, "salt": 1,
	"cannon": 2, "bomb": 2, "bakod": 2,
	"barracks": 3, "parol": 3, "lechon": 3,
	"kampana": 4, "garage": 4, "airfield": 4,
	"railgun": 5,
	"paputok": 3,
}
const GRADE_NAMES := ["", "Common", "Uncommon", "Rare", "Epic", "Legendary"]
const GRADE_COLORS := [Color("8a8290"), Color("c9c1b6"), Color("7ee081"), Color("6ab8ff"), Color("c58bff"), Color("ffd166")]
const MAX_LEVEL := 3
const REFUND := 0.7

## dmg per hit, rate = shots per second, range in meters. Optional: splash (radius), chain (targets),
## slow (fraction), freeze (seconds) every freeze_every seconds, burn (damage per second for 3 s).
const TOWERS := {
	"turret": {
		"name": "Turret", "desc": "Rapid fire. A solid all-rounder.", "cost": 120,
		"levels": [
			{"dmg": 7, "rate": 4.0, "range": 7.0},
			{"dmg": 11, "rate": 5.0, "range": 7.5, "cost": 110},
			{"dmg": 9, "rate": 13.0, "range": 8.5, "cost": 320, "evolve": "Plasma Gatling"},
		],
	},
	"wizard": {
		"name": "Albularyo Tower", "desc": "Magic bolts that splash.", "cost": 170,
		"levels": [
			{"dmg": 20, "rate": 0.9, "range": 8.0, "splash": 1.4},
			{"dmg": 32, "rate": 1.0, "range": 8.5, "splash": 1.7, "cost": 150},
			{"dmg": 40, "rate": 1.3, "range": 9.5, "chain": 5, "cost": 380, "evolve": "Tesla Albularyo"},
		],
	},
	"cannon": {
		"name": "Lantaka Cannon", "desc": "Slow, heavy splash damage.", "cost": 200,
		"levels": [
			{"dmg": 42, "rate": 0.45, "range": 9.0, "splash": 2.0},
			{"dmg": 66, "rate": 0.5, "range": 10.0, "splash": 2.3, "cost": 170},
			{"dmg": 150, "rate": 0.42, "range": 13.0, "splash": 3.2, "burn": 15, "cost": 450, "evolve": "Meteor Caller"},
		],
	},
	"salt": {
		"name": "Asin Shrine", "desc": "Salt and garlic slow everything nearby.", "cost": 100,
		"levels": [
			{"dmg": 2, "rate": 1.0, "range": 4.0, "slow": 0.35},
			{"dmg": 4, "rate": 1.0, "range": 4.6, "slow": 0.45, "cost": 90},
			{"dmg": 8, "rate": 1.0, "range": 5.5, "slow": 0.55, "freeze": 1.2, "freeze_every": 4.0, "cost": 280, "evolve": "Holy Spring"},
		],
	},
	# Bakod (barricade): a bamboo fence across the nearest lane point (within `range`). Creatures must stop
	# and break it (`hp`); once broken it is rebuilt after `rebuild` s. The Thorn Fence also pricks every
	# creature hitting it for `dmg` once a second.
	"bakod": {
		"name": "Bakod", "desc": "A bamboo fence across the lane: creatures must stop and break it.", "cost": 140,
		"levels": [
			{"dmg": 0, "rate": 1.0, "range": 8.0, "hp": 260, "rebuild": 18.0},
			{"dmg": 0, "rate": 1.0, "range": 9.0, "hp": 520, "rebuild": 15.0, "cost": 160},
			{"dmg": 0, "rate": 1.0, "range": 10.0, "hp": 1100, "rebuild": 12.0, "cost": 420, "evolve": "Sandbag Wall"},
		],
	},
	# Tanod Outpost: `troops` barangay tanods hold the nearest lane point (within `range`): creatures stop to
	# fight them (they block and distract); each hits for `dmg` `rate` times a second and has `hp` health;
	# a fallen tanod comes back after RESPAWN seconds.
	"barracks": {
		"name": "Tanod Outpost", "desc": "Barangay tanods hold the lane: creatures must stop and fight them.", "cost": 220,
		"levels": [
			{"dmg": 7, "rate": 1.0, "range": 8.0, "troops": 1, "hp": 70},
			{"dmg": 9, "rate": 1.1, "range": 9.0, "troops": 2, "hp": 90, "cost": 200},
			{"dmg": 16, "rate": 1.2, "range": 10.0, "troops": 3, "hp": 160, "cost": 520, "evolve": "Tanod Squad"},
		],
	},
	# Parol Beacon: a support tower. Every other tower within `range` deals `buff` more damage (the best
	# beacon counts, they do not stack); from level 3 its glow also slows flyers in range by `slow`.
	"parol": {
		"name": "Parol Beacon", "desc": "A giant Christmas lantern: towers in its glow hit harder.", "cost": 260,
		"levels": [
			{"dmg": 0, "rate": 1.0, "range": 6.0, "buff": 0.2},
			{"dmg": 0, "rate": 1.0, "range": 7.0, "buff": 0.3, "cost": 240},
			{"dmg": 0, "rate": 1.0, "range": 8.0, "buff": 0.4, "slow": 0.3, "cost": 560, "evolve": "Grand Parol"},
		],
	},
	# Lechon Pit: glowing coals under a roasting pig. Every 1/rate seconds each ground creature in `range`
	# is singed for `dmg` and set on FIRE for `fire` damage a second over FIRE_SEC; from level 3 (`spread`)
	# the fire jumps from burning creatures to their neighbors.
	"lechon": {
		"name": "Lechon Pit", "desc": "A ring of burning coals: everything inside catches fire and keeps burning as it walks.", "cost": 240,
		"levels": [
			{"dmg": 5, "rate": 1.0, "range": 5.0, "fire": 10},
			{"dmg": 8, "rate": 1.0, "range": 5.5, "fire": 18, "cost": 220},
			{"dmg": 12, "rate": 1.0, "range": 6.0, "fire": 30, "spread": 2.0, "cost": 520, "evolve": "Inihaw Inferno"},
		],
	},
	# Kampanaryo: a bell tower; every 1/rate seconds it rings: a shockwave that hits every ground creature in
	# `range` for `dmg`, stuns it for `stun` seconds and throws it back down its own lane `push` meters (times
	# its weight: a duwende flies, a boss barely moves). The first `repels` rings on a creature throw it the
	# whole way; after that only a nudge, so a creature gets past a max-level bell on its third try.
	"kampana": {
		"name": "Kampanaryo", "desc": "A church bell: each ring stuns and knocks back creatures around it.", "cost": 300,
		"levels": [
			{"dmg": 10, "rate": 0.25, "range": 5.5, "stun": 0.8, "push": 2.5, "repels": 0},
			{"dmg": 18, "rate": 0.27, "range": 6.2, "stun": 1.0, "push": 4.5, "repels": 1, "cost": 260},
			{"dmg": 30, "rate": 0.3, "range": 7.0, "stun": 2.0, "push": 7.0, "repels": 2, "cost": 600, "evolve": "Angelus"},
		],
	},
	# Jeepney Garage: every 1/rate seconds a vehicle with `dmg` health drives the nearest open lane (within
	# `range`) toward the entrance, ramming creatures (RamRules), and explodes when spent (blast, radius).
	"garage": {
		"name": "Jeepney Garage", "desc": "Vehicles roll up out of a hatch by the store and drive a lane out to the caves, ramming creatures; spent ones explode.", "cost": 300,
		"levels": [
			{"dmg": 30, "rate": 0.125, "range": 9.0, "speed": 6.0, "blast": 20, "radius": 2.0},
			{"dmg": 80, "rate": 0.11, "range": 10.0, "speed": 6.5, "blast": 45, "radius": 2.4, "cost": 280},
			{"dmg": 220, "rate": 0.085, "range": 11.0, "speed": 4.2, "blast": 90, "radius": 3.0, "shell": 40, "cost": 650, "evolve": "Tangke"},
		],
	},
	# Air Base: `jets` jets fly a figure-eight (AirRules.lemniscate) of half-width `range` over the base and
	# strafe a creature under them (within STRAFE m) `rate` times a second; they hit flyers too.
	"airfield": {
		"name": "Air Base", "desc": "A jet loops a figure-eight above, strafing whatever is under it.", "cost": 450,
		"levels": [
			{"dmg": 5, "rate": 9.0, "range": 8.5, "speed": 5.0, "jets": 1},
			{"dmg": 7, "rate": 11.0, "range": 10.0, "speed": 5.5, "jets": 1, "cost": 380},
			{"dmg": 8, "rate": 14.0, "range": 11.5, "speed": 6.0, "jets": 2, "cost": 800, "evolve": "Sky Lancers"},
		],
	},
	# Kulog Coil (kulog: thunder; the user's "railgun", rebranded after their reference: "this type of laser
	# and more wider ... one enemy at a time (unless multi shot variation in its evolved form)"): charges for
	# `charge` seconds, then a thunderbolt locked on one creature for `beam` seconds that deals `dmg` per
	# second, sets it alight (KULOG_BURN) and leaps to the next creature the moment one dies. The hardest tower to unlock, and the strongest at
	# every level (user: "make the dps of railgun lvl 1 and 2 and so on higher and make them fire for longer
	# times ... its the most powerful weapon"): its beam outlasts its charge (test_tower_rules).
	"railgun": {
		"name": "Kulog Coil", "desc": "Charges, then a thunderbolt locked on one creature that sets it alight; it jumps to the next when that one falls.", "cost": 700,
		"levels": [
			{"dmg": 120, "rate": 1.0, "range": 14.0, "charge": 2.5, "beam": 5.0},
			{"dmg": 190, "rate": 1.0, "range": 16.0, "charge": 2.2, "beam": 6.0, "cost": 650},
			# The strongest tower (user: "railgun should be the most powerful it has largest range and can clear a
			# whole wave in one go if max even on night 10 but it will still struggle the more the night goes"):
			# its lance pierces everything along its line out to the full range (test_tower_rules).
			{"dmg": 360, "rate": 1.0, "range": 20.0, "charge": 2.0, "beam": 7.0, "arcs": true, "pierce": true, "cost": 1300, "evolve": "Storm Lance"},
		],
	},
	# Paputok Rack: Harbor town's Lunar New Year firecrackers. Each shot throws a lit string at the target that
	# bursts into `pops` small blasts (each `dmg` within `splash` m) scattered `scatter` m around it
	# (TowerRules.pop_spots), so one string covers a knot of creatures.
	"paputok": {
		"name": "Paputok Rack", "desc": "A rack of red firecracker strings: each one lands and pops all around the creature.", "cost": 320,
		"levels": [
			{"dmg": 8, "rate": 0.8, "range": 9.0, "splash": 1.3, "pops": 4, "scatter": 1.4},
			{"dmg": 12, "rate": 0.85, "range": 10.0, "splash": 1.4, "pops": 5, "scatter": 1.6, "cost": 260},
			{"dmg": 18, "rate": 0.9, "range": 11.0, "splash": 1.6, "pops": 6, "scatter": 1.8, "burn": 8, "cost": 600, "evolve": "Dragon Dance"},
		],
	},
	"bomb": {
		"name": "Big Bomb Tower", "desc": "Lobs one huge bomb. Slow, but the blast is enormous.", "cost": 260,
		"levels": [
			{"dmg": 70, "rate": 0.3, "range": 10.0, "splash": 3.0},
			{"dmg": 115, "rate": 0.33, "range": 11.0, "splash": 3.4, "cost": 230},
			{"dmg": 260, "rate": 0.3, "range": 12.0, "splash": 4.6, "burn": 10, "cost": 520, "evolve": "Mega Bomb"},
		],
	},
}


## Second EVOLVE branch per tower line (level 3, branch "b"). Branch "a" is levels[2] above.
const BRANCH_B := {
	# User: "the sniper upgrade for turret can be wide range and high damage": the longest reach after the
	# railgun (which stays the longest) and the hardest single hit of the early towers.
	"turret": {"dmg": 220, "rate": 0.6, "range": 18.0, "cost": 320, "evolve": "Sumpit Sniper",
		"blurb": "One huge dart from very far away: wide range, heavy damage."},
	"wizard": {"dmg": 46, "rate": 1.3, "range": 10.0, "splash": 2.8, "burn": 14, "cost": 380, "evolve": "Babaylan Flame",
		"blurb": "Wide fire splash that keeps burning."},
	"cannon": {"dmg": 58, "rate": 1.5, "range": 10.5, "splash": 1.8, "burn": 6, "cost": 450, "evolve": "Vulcan",
		"blurb": "Three molten barrels: fast volleys of lava bombs that scorch the ground."},
	"salt": {"dmg": 14, "rate": 1.0, "range": 7.5, "slow": 0.45, "cost": 280, "evolve": "Bawang Ward",
		"blurb": "A huge garlic ring that slows and hurts."},
	"bomb": {"dmg": 70, "rate": 0.4, "range": 11.5, "splash": 2.4, "cluster": 5, "cost": 520, "evolve": "Cluster Bomb",
		"blurb": "The bomb bursts into five bomblets that blanket the lane."},
	"bakod": {"dmg": 14, "rate": 1.0, "range": 10.0, "hp": 700, "rebuild": 12.0, "cost": 420, "evolve": "Thorn Fence",
		"blurb": "Bamboo spikes: everything that hits it bleeds."},
	"barracks": {"dmg": 10, "rate": 1.2, "range": 10.0, "troops": 5, "hp": 95, "cost": 520, "evolve": "Bayanihan Brigade",
		"blurb": "Five neighbors with brooms and bolos: a wall across the lane."},
	"parol": {"dmg": 0, "rate": 1.0, "range": 11.5, "buff": 0.3, "slow": 0.3, "cost": 560, "evolve": "Star of Bethlehem",
		"blurb": "A blazing star: a smaller boost over a huge area."},
	"lechon": {"dmg": 10, "rate": 1.0, "range": 10.0, "fire": 20, "spread": 2.0, "cost": 520, "evolve": "Mayon Pit",
		"blurb": "A little volcano: lava bombs set a huge area ablaze."},
	"kampana": {"dmg": 110, "rate": 0.25, "range": 7.0, "stun": 0.7, "push": 8.0, "repels": 2, "cost": 600, "evolve": "Bells of Balangiga",
		"blurb": "Three bells, one thunderous peal: each ring hits hard."},
	"garage": {"dmg": 420, "rate": 0.075, "range": 11.0, "speed": 7.5, "blast": 140, "radius": 3.4, "cost": 650, "evolve": "Monster Jeep",
		"blurb": "A giant armored jeepney that plows through a whole wave."},
	# User: "in bomb mode use the same fast projectile missiles like the tank use barrage it": each volley is
	# `missiles` tank shells fanned around the creature (TowerRules.barrage_spots), each splashing `splash` m.
	"airfield": {"dmg": 34, "rate": 1.4, "range": 11.5, "speed": 5.0, "jets": 1, "splash": 1.8, "missiles": 3, "cost": 800, "evolve": "Bomber Wing",
		"blurb": "A heavy gunship: barrages of fast missiles that blow up the lane below."},
	"paputok": {"dmg": 10, "rate": 0.9, "range": 11.0, "splash": 1.3, "pops": 12, "scatter": 2.8, "cost": 600, "evolve": "Judas Belt",
		"blurb": "A belt of twelve firecrackers: pops all over the lane."},
	"railgun": {"dmg": 170, "rate": 1.0, "range": 18.0, "charge": 2.0, "beam": 6.5, "split": 3, "cost": 1300, "evolve": "Forked Kulog",
		"blurb": "The bolt forks in three, each fork locked on its own creature."},
}
const BLURB_A := {
	"turret": "Spins up a storm of plasma.",
	"wizard": "A tesla coil: lightning chains through 5 creatures.",
	"cannon": "Calls giant meteors down from the sky that set the ground on fire.",
	"salt": "Holy water that freezes creatures solid.",
	"bomb": "One gigantic bomb with a blast you can feel.",
	"railgun": "A white-hot thunderbolt that burns through every creature in its line.",
	"garage": "A tank: rams, and fires a shell at creatures ahead every second.",
	"airfield": "Two jets loop the figure-eight, twice the strafing.",
	"barracks": "Three veteran tanods, tough as nails.",
	"bakod": "Sandbags stacked chest-high: four times the bamboo.",
	"parol": "The biggest boost, and flyers crawl through its light.",
	"kampana": "The evening bell: creatures freeze for two whole seconds.",
	"lechon": "The hottest coals: the fire leaps from creature to creature.",
	"paputok": "A golden dragon of firecrackers: six blasts that set creatures burning.",
}


static func branch_of(t: Dictionary) -> String:
	return "b" if t.get("branch", "a") == "b" else "a"


static func build_cost(type: String) -> int:
	return int(TOWERS[type].cost)


## Cost to go from `level` to `level + 1`; -1 when already at max.
static func upgrade_cost(type: String, level: int) -> int:
	if level >= MAX_LEVEL:
		return -1
	return int(TOWERS[type].levels[level].cost)


static func stats(type: String, level: int, branch := "a") -> Dictionary:
	if level >= MAX_LEVEL and branch == "b":
		return BRANCH_B[type]
	return TOWERS[type].levels[clampi(level, 1, MAX_LEVEL) - 1]


## How far one ring throws a creature back (m): the bell's push times the creature's weight factor
## (Zombie STATS knock: duwende 1.4 ... boss 0.05); a creature already thrown `repels` times only gets a nudge.
const BELL_NUDGE := 0.2


static func bell_push(st: Dictionary, knock: float, times_thrown: int) -> float:
	var full := float(st.get("push", 0.0)) * clampf(knock, 0.0, 1.5)
	return full if times_thrown < int(st.get("repels", 0)) else full * BELL_NUDGE


## A thunderbolt from `a` to `b` as a zigzag polyline (the Kulog Coil's bolt): `n` points (by its length when
## 0), the ends fixed, the inner points thrown sideways at random (seeded) up to BOLT_JAG of the length, most
## in the middle.
const BOLT_JAG := 0.09


static func bolt_points(a: Vector3, b: Vector3, seed_v: int, n := 0) -> Array:
	var span := a.distance_to(b)
	if n <= 0:
		n = clampi(int(span / 1.2) + 4, 6, 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var d := (b - a) / maxf(span, 0.001)
	var side := d.cross(Vector3.UP)
	if side.length() < 0.1:
		side = d.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(d).normalized()
	var out := [a]
	for i in range(1, n - 1):
		var t := float(i) / float(n - 1)
		var amp := span * BOLT_JAG * sin(t * PI)
		out.append(a.lerp(b, t) + side * rng.randf_range(-amp, amp) + up * rng.randf_range(-amp, amp) * 0.6)
	out.append(b)
	return out


## A piercing beam (railgun "pierce"): it runs from `from` through `aim` on to `reach` meters (on the ground plan),
## and burns whatever stands within BEAM_HALF_W of that line.
const BEAM_HALF_W := 1.0


static func beam_end(from: Vector3, aim: Vector3, reach: float) -> Vector3:
	var d := Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	if d.length() < 0.01:
		return aim
	var end := from + d.normalized() * reach
	return Vector3(end.x, aim.y, end.z)


static func on_beam(from: Vector3, end: Vector3, at: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(end.x, end.z)
	var p := Vector2(at.x, at.z)
	var ab := b - a
	var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * k) <= BEAM_HALF_W


static func display_name(type: String, level: int, branch := "a") -> String:
	var st := stats(type, level, branch)
	return st.get("evolve", TOWERS[type].name)


static func blurb(type: String, branch: String) -> String:
	return BRANCH_B[type].blurb if branch == "b" else BLURB_A[type]


static func dps(type: String, level: int, branch := "a") -> float:
	var st := stats(type, level, branch)
	if st.has("buff"):
		return 0.0
	if st.has("rebuild"):   # a wall: only the thorns hurt
		return float(st.dmg)
	if st.has("fire"):   # the singe plus the burn it keeps up
		return float(st.dmg) * float(st.rate) + float(st.fire)
	if st.has("troops"):
		return float(st.dmg) * float(st.rate) * float(st.troops)
	if st.has("jets"):
		# A jet engages anything within AirRules.ENGAGE of it, so over a lane it fires ~90% of the loop;
		# a Bomber Wing volley is `missiles` shells.
		return float(st.dmg) * float(st.rate) * float(st.jets) * 0.9 * float(st.get("missiles", 1))
	if st.has("beam"):   # beam damage per second, averaged over the charge
		return float(st.dmg) * float(st.beam) / (float(st.beam) + float(st.charge)) * float(st.get("split", 1))
	# The Cluster Bomb's bomblets each deal the bomb's damage too.
	# The Cluster Bomb's bomblets each deal the bomb's damage too; so does each firecracker pop.
	return float(st.dmg) * float(st.rate) * float(st.get("chain", 1)) * (1.0 + float(st.get("cluster", 0))) * float(st.get("pops", 1))


## One line about what a tower does at this level: "DPS 40", or for a support tower "+30% damage nearby".
static func power(type: String, level: int, branch := "a") -> String:
	var st := stats(type, level, branch)
	if st.has("rebuild"):
		return "Wall %d HP" % int(st.hp) + (("  thorns %d" % int(st.dmg)) if int(st.dmg) > 0 else "")
	if st.has("buff"):
		return "+%d%% tower damage" % int(round(float(st.buff) * 100.0))
	return "DPS %d" % int(dps(type, level, branch))


## A tower line's grade, 1 to 5 stars (GRADE); 0 for an unknown line, so nothing unknown passes as graded.
static func grade(type: String) -> int:
	return int(GRADE.get(type, 0))


## "3-star Rare".
static func grade_text(type: String) -> String:
	var g := grade(type)
	return "%d-star %s" % [g, GRADE_NAMES[g]] if g > 0 else ""


## Every line, weakest grade first (ALL's order inside a grade): how the loadout grid lists them.
static func by_grade() -> Array:
	var out: Array = ALL.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		return grade(a) < grade(b) if grade(a) != grade(b) else ALL.find(a) < ALL.find(b))
	return out


## Where a firecracker string's `n` pops land around `aim`: a sunflower spiral out to `scatter` m (no
## randomness, so host and test agree), the first one closest to the creature.
static func pop_spots(aim: Vector3, n: int, scatter: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in maxi(n, 0):
		var a := k * 2.39996   # the golden angle
		out.append(aim + Vector3(cos(a), 0.0, sin(a)) * scatter * sqrt((k + 0.5) / float(n)))
	return out


## Where a Bomber Wing volley of `n` missiles lands: the first on `aim`, the rest in a ring of radius `r`
## around it, so one barrage covers the creature and those beside it.
static func barrage_spots(aim: Vector3, n: int, r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in maxi(n, 0):
		if k == 0:
			out.append(aim)
		else:
			var a := TAU * (k - 1) / float(n - 1)
			out.append(aim + Vector3(cos(a), 0.0, sin(a)) * r)
	return out


## The damage multiplier at `at` from parol beacons (each {pos, range, buff}): the best one in range counts.
## What a level's stats do beyond damage and range, in short words: "splash 1.4 m, burns 15/s".
static func effects_text(st: Dictionary) -> String:
	var out: Array[String] = []
	if st.has("troops"):
		out.append("%d tanods, %d HP each" % [int(st.troops), int(st.get("hp", 0))])
	elif st.has("rebuild"):
		out.append("wall %d HP, rebuilt in %d s" % [int(st.hp), int(st.rebuild)])
		if int(st.get("dmg", 0)) > 0:
			out.append("thorns %d" % int(st.dmg))
	if st.has("buff"):
		out.append("+%d%% damage to towers nearby" % int(round(float(st.buff) * 100.0)))
	if st.has("splash"):
		out.append("splash %.1f m" % float(st.splash))
	if st.has("chain"):
		out.append("chains to %d" % int(st.chain))
	if st.has("cluster"):
		out.append("%d bomblets" % int(st.cluster))
	if st.has("pops"):
		out.append("%d pops over %.1f m" % [int(st.pops), float(st.get("scatter", 1.0))])
	if st.has("slow"):
		out.append("slows %d%%" % int(round(float(st.slow) * 100.0)))
	if st.has("freeze"):
		out.append("freezes %.1f s every %d s" % [float(st.freeze), int(st.get("freeze_every", 4.0))])
	if st.has("stun"):
		out.append("stuns %.1f s" % float(st.stun))
	if st.has("burn"):
		out.append("burns %d/s" % int(st.burn))
	if st.has("fire"):
		out.append("sets fire %d/s" % int(st.fire))
	if st.has("spread"):
		out.append("fire spreads %.1f m" % float(st.spread))
	if st.has("blast"):
		out.append("explodes for %d in %.1f m" % [int(st.blast), float(st.get("radius", 2.0))])
	if st.has("jets"):
		out.append("%d jet%s" % [int(st.jets), "" if int(st.jets) == 1 else "s"])
	if st.has("missiles"):
		out.append("%d-missile barrages" % int(st.missiles))
	if st.has("charge"):
		out.append("charges %.1f s, beams %.1f s" % [float(st.charge), float(st.get("beam", 1.0))])
	if st.has("split"):
		out.append("splits into %d rays" % int(st.split))
	if st.get("pierce", false):
		out.append("pierces its whole line")
	return ", ".join(out)


## Every step of a tower line for the loadout screen: Level 1, Level 2, then both evolutions. Each row:
## {tag, name, power, range, cost (to build or to upgrade into it), effects, blurb, branch, level}.
static func ladder(type: String) -> Array:
	var info: Dictionary = TOWERS[type]
	var rows: Array = []
	for lv in [1, 2]:
		var st := stats(type, lv)
		rows.append({"tag": "Level %d" % lv, "name": str(info.name), "power": power(type, lv), "range": float(st.range),
			"cost": build_cost(type) if lv == 1 else upgrade_cost(type, 1), "effects": effects_text(st),
			"blurb": str(info.desc) if lv == 1 else "Stronger and farther.", "branch": "a", "level": lv})
	for br in ["a", "b"]:
		var st := stats(type, MAX_LEVEL, br)
		rows.append({"tag": "Evolve " + br.to_upper(), "name": display_name(type, MAX_LEVEL, br), "power": power(type, MAX_LEVEL, br),
			"range": float(st.range), "cost": int(st.get("cost", upgrade_cost(type, 2))), "effects": effects_text(st),
			"blurb": blurb(type, br), "branch": br, "level": MAX_LEVEL})
	return rows


static func boost(beacons: Array, at: Vector3) -> float:
	var best := 0.0
	for b in beacons:
		var d := Vector2(at.x - (b.pos as Vector3).x, at.z - (b.pos as Vector3).z).length()
		if d <= float(b.range):
			best = maxf(best, float(b.buff))
	return 1.0 + best


## Does the player own this tower line (free ones always)?
static func owned(s: Dictionary, type: String) -> bool:
	if not UNLOCKS.has(type):
		return true
	var v := int(s.get("towers_v", 1))
	if ORDER.has(type) and v < 2:
		return true   # an older save: the classics were free then
	if v == 2 and STARTERS_V2.has(type):
		return true   # a save that started with the cannon keeps it
	return (s.get("tower_owned", []) as Array).has(type)


## The short line under a locked tower in the armory grid: what stands between the player and it right now
## ("Day 4", "Needs blueprint", or its price), so the next unlocks read at a glance. "" when owned.
static func lock_tag(s: Dictionary, type: String) -> String:
	if owned(s, type) or not UNLOCKS.has(type):
		return ""
	var u: Dictionary = UNLOCKS[type]
	if u.has("town") and TownRules.id(s) != str(u.town):
		return str(TownRules.TOWNS[u.town].name)
	if int(s.get("day", 1)) < int(u.get("day", 1)):
		return "Day %d" % int(u.day)
	if u.has("bp") and not LootRules.has_bp(s, str(u.bp)):
		return "Needs blueprint"
	return "Unlock ₱%d" % int(u.cost)


## What it takes to unlock a line: "ok" (now owned), "owned", "town" (only in another town), "day" (too early),
## "blueprint", "money", "bad".
static func unlock(s: Dictionary, type: String) -> String:
	if not ALL.has(type):
		return "bad"
	if owned(s, type):
		return "owned"
	var u: Dictionary = UNLOCKS[type]
	if u.has("town") and TownRules.id(s) != str(u.town):
		return "town"
	if int(s.get("day", 1)) < int(u.get("day", 1)):
		return "day"
	if u.has("bp") and not LootRules.has_bp(s, str(u.bp)):
		return "blueprint"
	if int(s.money) < int(u.cost):
		return "money"
	s.money = int(s.money) - int(u.cost)
	if not s.has("tower_owned"):
		s["tower_owned"] = []
	s.tower_owned.append(type)
	fill_slot(s, type)
	return "ok"


## Buy a tower blueprint outright (BP_PRICE): "ok", "owned", "money", "bad".
static func buy_bp(s: Dictionary, bp: String) -> String:
	if not BP_PRICE.has(bp):
		return "bad"
	if LootRules.has_bp(s, bp):
		return "owned"
	if int(s.money) < int(BP_PRICE[bp]):
		return "money"
	s.money = int(s.money) - int(BP_PRICE[bp])
	if not s.has("blueprints"):
		s["blueprints"] = {}
	s.blueprints[bp] = true
	return "ok"


## Each player brings their own loadout; the towers owned, the wallet and the stock are shared. A loadout belongs
## to a seat, not a peer id (the id is new on every join): the host's, or the partner's (user 2026-11-27: "load
## out can be different from the two i can choose exactly different towers while she too can").
const SEATS := ["host", "guest"]


static func seat(peer_id: int) -> String:
	return "host" if peer_id == 1 else "guest"


## The towers `seat` brings to the night (the hotbar, keys 1-5; up to five, the rest of the bar is empty).
## A seat that never picked starts from the save's shared loadout (saves before 2026-11-27), else the starters.
static func loadout(s: Dictionary, seat_name := "host") -> Array:
	var own: Array = s.get("loadouts", {}).get(seat_name, [])
	if not own.is_empty():
		return own
	var l: Array = s.get("loadout", [])
	if not l.is_empty():
		return l
	var v := int(s.get("towers_v", 1))
	return (STARTERS if v >= TOWERS_V else STARTERS_V2 if v == 2 else ORDER).duplicate()


static func _set_loadout(s: Dictionary, seat_name: String, l: Array) -> void:
	if not s.has("loadouts"):
		s["loadouts"] = {}
	s.loadouts[seat_name] = l


## A line just unlocked (for both: owned towers are shared) goes straight into the first empty hotbar slot of
## each player's loadout, if there is one.
static func fill_slot(s: Dictionary, type: String) -> void:
	for st in SEATS:
		var l := loadout(s, st).duplicate()
		if l.has(type) or l.size() >= LOADOUT_SIZE:
			continue
		l.append(type)
		_set_loadout(s, st, l)


## Put `type` in `seat_name`'s loadout: in slot `slot` (swapping out what was there), or "" to take it out.
static func equip(s: Dictionary, type: String, slot: int, seat_name := "host") -> String:
	if not seat_name in SEATS:
		return "bad"
	var l := loadout(s, seat_name).duplicate()
	if type != "" and not TOWERS.has(type):
		return "bad"
	if type != "" and not owned(s, type):
		return "locked"
	if slot < 0 or slot >= LOADOUT_SIZE:
		return "bad"
	var at := l.find(type)
	if at >= 0 and type != "":
		l.remove_at(at)   # moving it: no duplicates
	while l.size() <= slot:
		l.append("")
	l[slot] = type
	l = l.filter(func(t): return str(t) != "")
	if l.is_empty():
		return "empty"
	_set_loadout(s, seat_name, l)
	return "ok"


static func sell_refund(spent: int) -> int:
	return int(spent * REFUND)


## Shooter id used in damage events for the tower on `pad` (negative, never a peer id).
static func shooter_id(pad: int) -> int:
	return -1000 - pad


const MODES := ["first", "strong", "near"]
const MODE_NAMES := {"first": "First", "strong": "Strongest", "near": "Nearest"}


## Index of the enemy to shoot, -1 if none in range. Modes: "first" (furthest along its lane),
## "strong" (most HP), "near" (closest to the tower).
## Cannons (`hits_air` false) skip flyers ("air": true).
static func pick_target(tower_pos: Vector3, range_m: float, enemies: Array, mode := "first", hits_air := true) -> int:
	var pos := PackedVector3Array()
	var prog := PackedFloat64Array()
	var hp := PackedFloat64Array()
	var air := PackedByteArray()
	for e in enemies:
		pos.append(e.pos)
		prog.append(float(e.progress))
		hp.append(float(e.get("hp", 0)))
		air.append(1 if e.get("air", false) else 0)
	return pick_target_arrays(pos, prog, hp, air, tower_pos, range_m, mode, hits_air)


## The one targeting rule, over parallel arrays (position, progress along the lane, hp, flyer flag; the shared
## creature snapshot in Tower keeps them this way to avoid a Dictionary per creature). `taken` holds indices to
## leave out. Returns the index, or -1 if none is in range; ties go to the lowest index.
static func pick_target_arrays(pos: PackedVector3Array, prog: PackedFloat64Array, hp: PackedFloat64Array, air: PackedByteArray, from: Vector3, range_m: float, mode := "first", air_ok := true, taken := {}) -> int:
	var best := -1
	var best_score := -INF
	for i in pos.size():
		if (not air_ok and air[i] == 1) or taken.has(i):
			continue
		var d := Vector2(pos[i].x - from.x, pos[i].z - from.z).length()
		if d > range_m:
			continue
		var score := prog[i]
		if mode == "strong":
			score = hp[i]
		elif mode == "near":
			score = -d
		if score > best_score:
			best_score = score
			best = i
	return best


static func hits_air(type: String) -> bool:
	if type == "railgun":
		return true
	if type == "garage":
		return false
	if type == "airfield":
		return true
	if type == "barracks":
		return false
	if type == "bakod":
		return false
	if type == "parol":
		return false
	if type == "kampana":
		return false
	if type == "lechon":
		return false
	if type == "paputok":   # firecrackers pop on the ground
		return false
	return type != "cannon" and type != "bomb"


static func cycle_mode(s: Dictionary, pad: int) -> String:
	var t: Dictionary = s.towers.get(str(pad), {})
	if t.is_empty():
		return ""
	var i := MODES.find(t.get("mode", "first"))
	t.mode = MODES[(i + 1) % MODES.size()]
	return t.mode


# ------------------------------------------------------------------ state ops (host)

## Every pad's position (the town's pads, then StoreLayout.lot_pads()); set when the town is built.
static var pad_positions := PackedVector3Array()
## Pads from this index on are lot pads (open only while the store's building does not cover them).
static var lot_from := 1 << 30
## Pads from this index on sit on the grown store's roof (StoreLayout.ROOF_PADS, open from their tier).
static var roof_from := 1 << 30
## Towers that send things out onto the ground (a fence, tanods, a jeep) cannot stand on the roof.
const NOT_ON_ROOF := ["bakod", "barracks", "garage"]
## Version of the pad layout. Saves below it may hold towers whose pad index now points somewhere else.
const PADS_V := 2
## A tower whose pad is this close (m, XZ) to its saved spot has not moved.
const SAME_SPOT := 0.3
## How far (m, XZ) a tower may slide to the nearest free pad when its own spot is gone.
const MOVE_RANGE := 3.0
## Pads closer than this in height (m) count as the same level (ground or roof).
const SAME_LEVEL := 1.0
## Height of a ground pad, for a saved spot that has no height.
const GROUND_Y := 0.25


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)



static func is_roof(pad: int) -> bool:
	return pad >= roof_from and pad < pad_positions.size()


## Can `type` stand on `pad`? Everything can, except NOT_ON_ROOF up on the roof.
static func fits(pad: int, type: String) -> bool:
	return not (is_roof(pad) and type in NOT_ON_ROOF)


## Can a tower stand on `pad` now? Town pads always; lot pads while the store has not grown over them.
static func pad_usable(s: Dictionary, pad: int) -> bool:
	if is_roof(pad):
		return StoreLayout.roof_open(pad - roof_from, int(s.get("store_tier", 1)))
	if pad < 0 or (not pad_positions.is_empty() and pad >= pad_positions.size()):
		return false   # no such pad
	if pad < lot_from or pad_positions.is_empty():
		return true
	return StoreLayout.pad_open(pad_positions[pad], int(s.get("store_tier", 1)))


## The store grew over some lot pads: their towers are packed up and fully refunded. Returns the refund.
static func clear_covered(s: Dictionary) -> int:
	var back := 0
	for key in s.get("towers", {}).keys():
		if not pad_usable(s, int(key)):
			back += int(s.towers[key].get("spent", 0))
			s.towers.erase(key)
	s.money = int(s.money) + back
	return back


static func build(s: Dictionary, pad: int, type: String) -> String:
	if not TOWERS.has(type):
		return "bad"
	if not owned(s, type):
		return "locked"
	if not pad_usable(s, pad) or not LaneReveal.pad_open(s, pad):
		return "closed"   # also a pad whose path has not risen yet (it is still in the ground)
	if not fits(pad, type):
		return "roof"
	if s.towers.has(str(pad)):
		return "taken"
	var cost := build_cost(type)
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	var made := {"type": type, "level": 1, "spent": cost}
	if pad < pad_positions.size():
		made["at"] = [pad_positions[pad].x, pad_positions[pad].z, pad_positions[pad].y]   # where it stands, so a re-laid-out town can find the spot again
	s.towers[str(pad)] = made
	return "ok"


## `branch` ("a" or "b") picks the evolution when going from level 2 to 3. Branch B needs its blueprint
## (LootRules.BRANCH_BP, found in expedition chests): returns "blueprint" without it.
## `seen` is the level the player saw (-1 = any, for tests): a repeat of the same click is "stale" and free.
static func upgrade(s: Dictionary, pad: int, branch := "a", seen := -1) -> String:
	var t: Dictionary = s.towers.get(str(pad), {})
	if t.is_empty():
		return "none"
	if seen >= 0 and seen != int(t.level):
		return "stale"
	var cost := upgrade_cost(t.type, int(t.level))
	if cost < 0:
		return "max"
	if branch == "b" and int(t.level) == MAX_LEVEL - 1 and not LootRules.has_bp(s, LootRules.BRANCH_BP.get(t.type, "")):
		return "blueprint"
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	t.level = int(t.level) + 1
	t.spent = int(t.spent) + cost
	if t.level == MAX_LEVEL:
		t.branch = "b" if branch == "b" else "a"
	return "evolved" if t.level == MAX_LEVEL else "ok"


static func sell(s: Dictionary, pad: int) -> int:
	var t: Dictionary = s.towers.get(str(pad), {})
	if t.is_empty():
		return 0
	var refund := sell_refund(int(t.spent))
	s.money += refund
	s.towers.erase(str(pad))
	return refund


## The town's layout changed, and towers follow their SPOT, not their pad index. Called by the world right
## after pad_positions is set on load. A tower saved without "at" (before this version) cannot be placed,
## so it is packed up at full price. One with "at" stays if its pad is still there, else it slides to the
## nearest free, usable pad within MOVE_RANGE, else it is packed up too. Height counts: a roof pad can sit
## right above a ground pad in XZ, so a tower only keeps or moves to pads within SAME_LEVEL m of its saved
## height (an "at" with no height is a ground tower). Returns the total refunded.
static func relayout(s: Dictionary) -> int:
	if pad_positions.is_empty():
		return 0
	var old: Dictionary = s.get("towers", {})
	if old.is_empty():
		s["pads_v"] = PADS_V
		return 0
	var legacy := int(s.get("pads_v", 1)) < PADS_V
	var back := 0
	var kept := {}
	var moving: Array = []   # [tower, at] pairs that need a new pad
	for key in old.keys():
		var t: Dictionary = old[key]
		if not t.has("at"):
			if legacy:
				back += int(t.get("spent", 0))
			else:
				kept[key] = t
			continue
		var at := Vector3(float(t.at[0]), float(t.at[2]) if t.at.size() > 2 else GROUND_Y, float(t.at[1]))
		var pad := int(key)
		if pad >= 0 and pad < pad_positions.size() and _flat(pad_positions[pad]).distance_to(_flat(at)) <= SAME_SPOT and absf(pad_positions[pad].y - at.y) < SAME_LEVEL:
			kept[key] = t
		else:
			moving.append([t, at])
	for m in moving:
		var t: Dictionary = m[0]
		var at: Vector3 = m[1]
		var best := -1
		var best_d := MOVE_RANGE + 0.0001
		for i in pad_positions.size():
			if kept.has(str(i)) or not pad_usable(s, i) or not fits(i, str(t.get("type", ""))):
				continue
			if absf(pad_positions[i].y - at.y) >= SAME_LEVEL:
				continue
			var d := _flat(pad_positions[i]).distance_to(_flat(at))
			if d < best_d:
				best_d = d
				best = i
		if best < 0:
			back += int(t.get("spent", 0))
			continue
		t["at"] = [pad_positions[best].x, pad_positions[best].z, pad_positions[best].y]
		kept[str(best)] = t
	old.clear()
	for key in kept.keys():
		old[key] = kept[key]
	s["pads_v"] = PADS_V
	if back > 0:
		s.money = int(s.get("money", 0)) + back
		s["relayout_refund"] = back
	return back


## A built tower's reach in build mode: a grey dashed circle (user: "all range must be round and circle all
## towers must be like that"); TowerManager draws it.
const DASH := 0.45
const DASH_GAP := 0.35
const RING_SIDES := 96   # the circle as a polygon: fine enough that no dash shows a corner


## The dashes of a circle of radius `r` round the origin (on the ground plane): [from, to] pairs.
static func range_dashes(r: float, dash := DASH, gap := DASH_GAP) -> Array:
	if r <= 0.0:
		return []
	var pts := []
	for i in RING_SIDES:
		var a := TAU * float(i) / float(RING_SIDES)
		pts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	return outline_dashes(pts, dash, gap)


## The dashes along the closed outline `pts` (ground plane): [from, to] pairs, `dash` of line then `gap` of
## none, all the way round. A dash crossing a corner of the outline comes out as two pieces.
static func outline_dashes(pts: Array, dash := DASH, gap := DASH_GAP) -> Array:
	var out := []
	if pts.size() < 2 or dash <= 0.0:
		return out
	var phase := 0.0   # metres into the current dash + gap cycle
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		var side := a.distance_to(b)
		if side <= 0.0:
			continue
		var dir := (b - a) / side
		var t := 0.0
		while t < side:
			var step: float
			if phase < dash:
				step = minf(dash - phase, side - t)
				out.append([a + dir * t, a + dir * (t + step)])
			else:
				step = minf(dash + gap - phase, side - t)
			t += step
			phase = fmod(phase + step, dash + gap)
	return out


## A tanod's kali (rattan stick) swing, as the striking arm's rotation.x for the moment `p` (0..1) of one
## swing; a swing lasts one attack (1 / rate). Wind up over the head (the stick back over the shoulder),
## snap down onto the creature, ease back to guard (user: "they should also attack properly swinging their
## stick"). Arm angles: -PI/2 points the arm forward, -PI straight up.
const KALI_GUARD := -1.0
const KALI_RAISE := -2.8
const KALI_STRIKE := -0.55
const KALI_WINDUP := 0.4    # share of the swing spent winding up
const KALI_SNAP := 0.12     # the strike itself: fast


static func kali_swing(p: float) -> float:
	var q := fposmod(p, 1.0)
	if q < KALI_WINDUP:
		return lerpf(KALI_GUARD, KALI_RAISE, smoothstep(0.0, 1.0, q / KALI_WINDUP))
	if q < KALI_WINDUP + KALI_SNAP:
		var k := (q - KALI_WINDUP) / KALI_SNAP
		return lerpf(KALI_RAISE, KALI_STRIKE, k * k)   # accelerates into the blow
	return lerpf(KALI_STRIKE, KALI_GUARD, smoothstep(0.0, 1.0, (q - KALI_WINDUP - KALI_SNAP) / (1.0 - KALI_WINDUP - KALI_SNAP)))
