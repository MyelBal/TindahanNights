class_name GunRules
extends RefCounted
## Player guns: magazine, reload, fire rate, damage, spread, pellets, pierce. Owned guns and their levels are
## shared by the couple (s.guns). Levels 1-3: +30% damage, +25% magazine, -10% reload per level.

const ORDER := ["pistol", "smg", "shotgun", "rifle", "autorifle"]
const MAX_LEVEL := 3

const GUNS := {
	"pistol": {"name": "Pistol", "cost": 0, "up": 150, "dmg": 12, "rate": 4.0, "mag": 12, "reload": 1.1, "spread": 2.0, "pellets": 1, "pierce": 0},
	"smg": {"name": "SMG", "cost": 350, "up": 220, "dmg": 7, "rate": 11.0, "mag": 32, "reload": 1.6, "spread": 6.0, "pellets": 1, "pierce": 0},
	"shotgun": {"name": "Shotgun", "cost": 450, "up": 260, "dmg": 9, "rate": 1.3, "mag": 6, "reload": 2.0, "spread": 18.0, "pellets": 7, "pierce": 0},
	"rifle": {"name": "Rifle", "cost": 600, "up": 300, "dmg": 40, "rate": 1.6, "mag": 8, "reload": 1.8, "spread": 0.5, "pellets": 1, "pierce": 2},
	# The best gun: full auto (hold to fire), hard-hitting, piercing; sold once the Rifle is owned.
	"autorifle": {"name": "Automatic Rifle", "cost": 1400, "up": 520, "dmg": 17, "rate": 9.5, "mag": 30, "reload": 1.9, "spread": 1.2, "pellets": 1, "pierce": 1},
}
## Guns sold only after another one is owned.
const NEEDS := {"autorifle": "rifle"}
## Guns sold only once their blueprint is found (expedition chests, LootRules).
const BLUEPRINT := {"rifle": "bp_rifle"}


## The look of each gun's rounds: {"core", "tail" (tracer length m), "size"}; at max level each gun gets
## its own special form (golden pistol, plasma SMG, dragon's-breath shotgun, lightning rifle).
const LOOKS := {
	"pistol": {"core": Color("ffb347"), "tail": 1.4, "size": 0.12},
	"smg": {"core": Color("ff8a3d"), "tail": 0.9, "size": 0.09},
	"shotgun": {"core": Color("ffd27a"), "tail": 0.6, "size": 0.08},
	"rifle": {"core": Color("ff4a2a"), "tail": 2.8, "size": 0.12},
	"autorifle": {"core": Color("ffcf3a"), "tail": 1.8, "size": 0.1},
}
const MAX_LOOKS := {
	"pistol": {"core": Color("ffe066"), "tail": 1.8, "size": 0.15, "name": "Golden"},
	"smg": {"core": Color("3ff7ff"), "tail": 1.2, "size": 0.1, "name": "Plasma"},
	"shotgun": {"core": Color("ff5a1a"), "tail": 0.9, "size": 0.1, "name": "Dragon's breath"},
	"rifle": {"core": Color("bff4ff"), "tail": 4.0, "size": 0.14, "name": "Lightning"},
	"autorifle": {"core": Color("ff8ad8"), "tail": 2.2, "size": 0.12, "name": "Starfire"},
}


static func look(gun: String, level: int) -> Dictionary:
	if level >= MAX_LEVEL and MAX_LOOKS.has(gun):
		return MAX_LOOKS[gun]
	return LOOKS.get(gun, LOOKS.pistol)


## Armor: damage reduction per tier (0 = none). Bought in the armory's Character page, shared by the couple.
const ARMOR := [
	{"name": "No armor", "cost": 0, "reduce": 0.0},
	{"name": "Barong vest", "cost": 300, "reduce": 0.15},
	{"name": "Anting-anting", "cost": 650, "reduce": 0.3},
	{"name": "Agimat of the Moon", "cost": 1200, "reduce": 0.45},
]
const MELEE_DMG := 22
const MELEE_RANGE := 3.6
const MELEE_COOLDOWN := 0.9
## Melee weapons (V), shared by the couple: the walis tingting everyone starts with, and the bolo (bought in
## the Armory). V is the Ipo-ipo (whirlwind): a full spin with the weapon held out that hits every creature
## around you within `range` m (flyers too, up to `lift` m above), knocks them all back away from you and
## leaves a gust ring; the space-maker when you are swarmed. The bolo hits harder and reaches further.
const MELEES := {
	"walis": {"name": "Walis tingting", "cost": 0, "dmg": MELEE_DMG, "range": MELEE_RANGE, "cd": MELEE_COOLDOWN, "lift": 2.6},
	"bolo": {"name": "Bolo", "cost": 450, "dmg": 46, "range": 4.4, "cd": 1.0, "lift": 3.0},
}
const WHIRL_SEC := 0.38   # how long the spin takes


## Is a creature at `pos` inside the whirl of a player standing at `origin` with melee stats `ms`?
static func in_whirl(origin: Vector3, pos: Vector3, ms: Dictionary) -> bool:
	var flat := Vector2(pos.x - origin.x, pos.z - origin.z)
	return flat.length() <= float(ms.range) and pos.y - origin.y <= float(ms.lift) and pos.y - origin.y >= -1.5
## The tsinelas throw (G): bought once; up to `charges` slippers that come back one every `recharge` s;
## each flies straight up to `range` m and smacks the first creature on its line: `dmg` and a short stun.
const TSINELAS := {"name": "Tsinelas", "cost": 250, "dmg": 26, "range": 14.0, "stun": 0.6, "charges": 3, "recharge": 6.0, "width": 0.9}


## Kidlat (L): call down lightning on the nearest creature within `range` m (flyers too); it leaps to up
## to `chain` more within `leap` m of the last. Each is hit for `dmg` and stunned `stun` s. Long cooldown.
const KIDLAT := {"name": "Kidlat", "cost": 800, "dmg": 80, "range": 12.0, "chain": 3, "leap": 3.5, "stun": 1.0, "cd": 25.0}


static func has_kidlat(s: Dictionary) -> bool:
	return (s.get("melee_owned", []) as Array).has("kidlat")


## Indices of the creatures a bolt from `origin` strikes: the nearest within range, then each next nearest
## within `leap` of the last (none twice). Empty when nothing is in range.
static func kidlat_targets(origin: Vector3, targets: Array) -> Array:
	var out: Array = []
	var best := -1
	var bd := float(KIDLAT.range)
	for i in targets.size():
		var d := Vector2((targets[i] as Vector3).x - origin.x, (targets[i] as Vector3).z - origin.z).length()
		if d <= bd:
			bd = d
			best = i
	if best < 0:
		return out
	out.append(best)
	while out.size() < 1 + int(KIDLAT.chain):
		var last: Vector3 = targets[out[out.size() - 1]]
		var nx := -1
		var nd := float(KIDLAT.leap)
		for i in targets.size():
			if out.has(i):
				continue
			var d2 := (targets[i] as Vector3).distance_to(last)
			if d2 <= nd:
				nd = d2
				nx = i
		if nx < 0:
			break
		out.append(nx)
	return out


## The melee weapon the couple fights with (the best they own).
static func melee(s: Dictionary) -> String:
	return "bolo" if (s.get("melee_owned", []) as Array).has("bolo") else "walis"


static func melee_stats(s: Dictionary) -> Dictionary:
	return MELEES[melee(s)]


## Buy a melee weapon ("bolo") or the tsinelas: "ok", "owned", "money", "bad".
static func buy_extra(s: Dictionary, id: String) -> String:
	var cost := 0
	if MELEES.has(id) and id != "walis":
		cost = int(MELEES[id].cost)
	elif id == "tsinelas":
		cost = int(TSINELAS.cost)
	elif id == "kidlat":
		cost = int(KIDLAT.cost)
	else:
		return "bad"
	if not s.has("melee_owned"):
		s["melee_owned"] = []
	if (s.melee_owned as Array).has(id):
		return "owned"
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	s.melee_owned.append(id)
	return "ok"


static func has_tsinelas(s: Dictionary) -> bool:
	return (s.get("melee_owned", []) as Array).has("tsinelas")


## Index of the first creature hit by a slipper thrown from `origin` along `dir` (ground plane): the
## nearest one within `width` m of the line and `range` m ahead; -1 if none. `targets` are positions.
static func throw_hit(origin: Vector3, dir: Vector3, targets: Array) -> int:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var best := -1
	var bd := float(TSINELAS.range)
	for i in targets.size():
		var to: Vector3 = targets[i] - origin
		to.y = 0
		var along := to.dot(d)
		if along <= 0.0 or along > bd:
			continue
		if (to - d * along).length() <= float(TSINELAS.width):
			bd = along
			best = i
	return best
const DASH_COOLDOWN := 3.0
const HEAL_COOLDOWN := 20.0
const HEAL_AMOUNT := 30


## Hits slow creatures instead of pushing them: the slow fraction grows with the share of max HP the hit
## took, scaled by the creature's resistance (`knock` stat: bosses barely slow). Lasts HIT_SLOW_SEC.
const HIT_SLOW_SEC := 0.45


static func hit_slow(dmg: int, max_hp: int, resist: float) -> float:
	if dmg <= 0 or max_hp <= 0:
		return 0.0
	var share := float(dmg) / float(max_hp)
	return clampf((0.12 + share * 1.6) * clampf(resist, 0.0, 1.2), 0.0, 0.65)


## Up one armor tier, from the tier the buyer saw (`from`): a repeated click finds the tier moved on and answers
## "stale", charging nothing. "ok", "stale", "max" or "money".
static func armor_up(s: Dictionary, from: int) -> String:
	var t := int(s.get("armor", 0))
	if from != t:
		return "stale"
	if t >= ARMOR.size() - 1:
		return "max"
	var cost := int(ARMOR[t + 1].cost)
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	s.armor = t + 1
	return "ok"


static func reduced(dmg: int, armor_tier: int) -> int:
	return maxi(1, int(round(dmg * (1.0 - float(ARMOR[clampi(armor_tier, 0, ARMOR.size() - 1)].reduce)))))


static func default_guns() -> Dictionary:
	return {"pistol": {"level": 1}}


## Stats for a gun at a level (damage, magazine and reload scale with level).
static func stats(gun: String, level: int) -> Dictionary:
	var g: Dictionary = GUNS.get(gun, GUNS["pistol"]).duplicate()
	var lv := clampi(level, 1, MAX_LEVEL) - 1
	g.dmg = int(round(float(g.dmg) * (1.0 + 0.3 * lv)))
	g.mag = int(round(float(g.mag) * (1.0 + 0.25 * lv)))
	g.reload = float(g.reload) * pow(0.9, lv)
	return g


static func dps(gun: String, level: int) -> float:
	var st := stats(gun, level)
	return float(st.dmg) * float(st.pellets) * float(st.rate)


static func upgrade_cost(gun: String, level: int) -> int:
	return -1 if level >= MAX_LEVEL else int(GUNS[gun].up) * level


## What stands between the player and a gun they do not own, for the hotbar slot: "" when owned,
## "Blueprint" (still to find), "Needs Rifle" when another gun comes first, else its price ("₱350").
static func lock_tag(s: Dictionary, gun: String) -> String:
	if s.get("guns", {}).has(gun):
		return ""
	if not has_blueprint(s, gun):
		return "Blueprint"
	if NEEDS.has(gun) and not s.get("guns", {}).has(NEEDS[gun]):
		return "Needs %s" % GUNS[NEEDS[gun]].name
	return "₱%d" % int(GUNS[gun].cost)


static func has_blueprint(s: Dictionary, gun: String) -> bool:
	return not BLUEPRINT.has(gun) or bool(s.get("blueprints", {}).get(BLUEPRINT[gun], false))


static func buy(s: Dictionary, gun: String) -> String:
	if not GUNS.has(gun):
		return "bad"
	if s.guns.has(gun):
		return "owned"
	if not has_blueprint(s, gun):
		return "blueprint"
	if NEEDS.has(gun) and not s.guns.has(NEEDS[gun]):
		return "locked"
	var cost := int(GUNS[gun].cost)
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	s.guns[gun] = {"level": 1}
	return "ok"


## Up one level, from the level the buyer saw (`from`): a repeated click answers "stale" and charges nothing.
## "ok", "stale", "none" (not owned), "max" or "money".
static func upgrade(s: Dictionary, gun: String, from: int) -> String:
	if not s.guns.has(gun):
		return "none"
	var lv := int(s.guns[gun].level)
	if from != lv:
		return "stale"
	var cost := upgrade_cost(gun, lv)
	if cost < 0:
		return "max"
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	s.guns[gun].level = lv + 1
	return "ok"


## Aim model. Hip fire sprays in a cone (degrees, per gun); aiming (first person: right mouse; third person:
## a Ctrl lock) narrows it to ADS_MULT, never to zero; each upgrade level steadies it by LEVEL_STEADY;
## moving widens it by MOVE_MULT. The shotgun's cone is where its whole pellet fan points.
const HIP := {"pistol": 1.2, "smg": 2.0, "shotgun": 2.5, "rifle": 1.4, "autorifle": 1.3}
const ADS_MULT := 0.25
const LEVEL_STEADY := 0.15
const MOVE_MULT := 1.2
const MIN_CONE := 0.1
## Recoil per shot: [vertical kick, max sideways] in radians. It moves only the view (a separate offset the
## camera adds on top of where you aim), never the aim itself, so it cannot walk upward during sustained fire.
const RECOIL := {"pistol": [0.008, 0.003], "smg": [0.004, 0.002], "shotgun": [0.020, 0.005], "rifle": [0.016, 0.003], "autorifle": [0.005, 0.002]}
## Damage by where a bullet lands on a creature (fraction of its body height from the feet).
const ZONES := {"head": 2.0, "body": 1.0, "legs": 0.65}


static func cone(gun: String, level: int, aimed: bool, moving: bool) -> float:
	var c := float(HIP.get(gun, 3.0)) * (ADS_MULT if aimed else 1.0) * (1.0 - LEVEL_STEADY * (clampi(level, 1, MAX_LEVEL) - 1))
	return maxf(MIN_CONE, c * (MOVE_MULT if moving else 1.0))


## Recoil of one shot: Vector2(vertical, max sideways), smaller when aimed and with upgrades.
static func recoil(gun: String, level: int, aimed: bool) -> Vector2:
	var r: Array = RECOIL.get(gun, RECOIL.pistol)
	var k := (0.6 if aimed else 1.0) * (1.0 - 0.12 * (clampi(level, 1, MAX_LEVEL) - 1))
	return Vector2(float(r[0]), float(r[1])) * k


## `dir` nudged to a random direction inside a cone of `cone_deg` (half-angle), evenly over the disc.
static func jitter(dir: Vector3, cone_deg: float, rng: RandomNumberGenerator) -> Vector3:
	var d := dir.normalized()
	var side := d.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(d).normalized()
	var r := tan(deg_to_rad(cone_deg)) * sqrt(rng.randf())
	var a := rng.randf() * TAU
	return (d + side * cos(a) * r + up * sin(a) * r).normalized()


## Which zone a hit at height `hit_y` is on a body standing from `foot_y` and `height` tall.
static func zone(hit_y: float, foot_y: float, height: float) -> String:
	var f := (hit_y - foot_y) / maxf(0.1, height)
	if f >= 0.8:
		return "head"
	if f < 0.38:
		return "legs"
	return "body"


## Pellet directions: scattered over a round cone `spread_deg` across (a disc in the view, up and down as
## well as sideways, like a real shotgun's pattern), never a flat line. Sunflower spacing keeps them spread
## evenly over the disc; a random turn and a little jitter per pellet make every blast different.
static func spread_dirs(dir: Vector3, pellets: int, spread_deg: float, rng: RandomNumberGenerator = null) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var aim := dir.normalized()   # keeps its pitch: shots can go up and down
	if pellets <= 1:
		out.append(aim)
		return out
	var side := aim.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := side.cross(aim).normalized()
	var r_max := tan(deg_to_rad(spread_deg * 0.5))
	var turn := rng.randf() * TAU if rng else 0.0
	for i in pellets:
		var k := sqrt((float(i) + 0.5) / float(pellets))
		var a := turn + float(i) * 2.39996323   # the golden angle
		if rng:
			k = clampf(k + rng.randf_range(-0.12, 0.12), 0.0, 1.0)
			a += rng.randf_range(-0.35, 0.35)
		out.append((aim + (side * cos(a) + up * sin(a)) * k * r_max).normalized())
	return out


## The view offset recoil may build up to (radians): about 2 degrees up and 0.7 degrees to the side, however
## long you hold the trigger.
const RECOIL_CAP := Vector2(0.035, 0.012)
## How fast the view settles back to the aim (per second, exponential): back in about 0.3 s after you stop.
const RECOIL_RECOVER := 9.0


## The view offset (pitch, yaw) after one more shot: `kick` is GunRules.recoil(), `side` in -1..1 picks the
## sideways direction. Clamped to RECOIL_CAP so a long burst never climbs past it.
static func add_kick(off: Vector2, kick: Vector2, side: float) -> Vector2:
	var n := off + Vector2(kick.x, kick.y * side)
	return Vector2(clampf(n.x, -RECOIL_CAP.x, RECOIL_CAP.x), clampf(n.y, -RECOIL_CAP.y, RECOIL_CAP.y))


## The view offset after `delta` seconds without a shot: it eases back toward zero.
static func recover(off: Vector2, delta: float) -> Vector2:
	return off * exp(-RECOIL_RECOVER * delta)
