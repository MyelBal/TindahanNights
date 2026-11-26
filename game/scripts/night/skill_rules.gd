class_name SkillRules
extends RefCounted
## Skill levels (user: "I cant target my lighting skill make it also upgradable like it will change width
## duration and quantity and color same as the railgun ... all skills should be upgradeable too"). Every skill
## has levels 1-3, shared by the couple (s.skill_lv), bought in the Armory's Character page. A level changes
## the skill's numbers and its colour, the way a gun's max level changes its rounds.
##
## Kidlat (L) is aimed: L opens a target marker that follows the middle of the screen and slides onto the
## creature nearest it; left click casts. Its levels widen the strike (every creature within `radius` of the
## marker is hit, the bolt is thicker), lengthen it (the stun, how long the bolt lingers, and how many times
## it strikes the same spot: `bolts`), add leaps (`chain`), and change its colour.

const MAX_LEVEL := 3
const ORDER := ["kidlat", "whirl", "tsinelas", "dash", "heal"]
## The skills bought before they can be used (the rest everyone has from the start).
const BOUGHT := {"kidlat": true, "tsinelas": true}

const SKILLS := {
	"kidlat": {"name": "Kidlat", "key": "L", "up": [600, 1100], "levels": [
		{"dmg": 80, "radius": 2.2, "chain": 3, "leap": 3.5, "stun": 1.0, "linger": 0.45, "bolts": 1, "cd": 25.0, "range": 18.0, "width": 1.0, "color": Color("8fd3ff"), "look": "Blue-white"},
		{"dmg": 105, "radius": 3.0, "chain": 5, "leap": 4.0, "stun": 1.6, "linger": 0.7, "bolts": 2, "cd": 21.0, "range": 21.0, "width": 1.7, "color": Color("c58bff"), "look": "Violet storm"},
		{"dmg": 140, "radius": 3.8, "chain": 7, "leap": 4.6, "stun": 2.3, "linger": 1.0, "bolts": 3, "cd": 17.0, "range": 24.0, "width": 2.6, "color": Color("ffd84a"), "look": "Golden wrath"},
	]},
	# The Ipo-ipo (V): multiplies the melee weapon's numbers (walis or bolo).
	"whirl": {"name": "Ipo-ipo", "key": "V", "up": [300, 650], "levels": [
		{"dmg_mul": 1.0, "range_mul": 1.0, "cd_mul": 1.0, "color": Color("fff5c7"), "look": "Dust"},
		{"dmg_mul": 1.35, "range_mul": 1.2, "cd_mul": 0.85, "color": Color("9ff3ff"), "look": "Sea wind"},
		{"dmg_mul": 1.8, "range_mul": 1.4, "cd_mul": 0.7, "color": Color("ffd166"), "look": "Golden typhoon"},
	]},
	"tsinelas": {"name": "Tsinelas", "key": "G", "up": [250, 500], "levels": [
		{"dmg": 26, "range": 14.0, "stun": 0.6, "charges": 3, "recharge": 6.0, "width": 0.9, "color": Color("3a7bd5"), "look": "Blue rubber"},
		{"dmg": 38, "range": 16.0, "stun": 1.0, "charges": 4, "recharge": 5.0, "width": 1.3, "color": Color("e8322a"), "look": "Red rubber"},
		{"dmg": 55, "range": 18.0, "stun": 1.5, "charges": 5, "recharge": 4.0, "width": 1.8, "color": Color("ffd166"), "look": "Golden"},
	]},
	"dash": {"name": "Dash", "key": "Shift", "up": [200, 450], "levels": [
		{"cd": 3.0, "time": 0.18, "speed": 22.0, "color": Color("dff6ff"), "look": "Wind"},
		{"cd": 2.4, "time": 0.22, "speed": 24.0, "color": Color("9ff3ff"), "look": "Sea spray"},
		{"cd": 1.8, "time": 0.26, "speed": 26.0, "color": Color("ffd166"), "look": "Gold streak"},
	]},
	"heal": {"name": "Heal pulse", "key": "H", "up": [300, 650], "levels": [
		{"amount": 30, "radius": 4.0, "cd": 20.0, "color": Color("7ee081"), "look": "Green"},
		{"amount": 45, "radius": 5.5, "cd": 16.0, "color": Color("5fe0d0"), "look": "Teal"},
		{"amount": 65, "radius": 7.0, "cd": 12.0, "color": Color("ffd166"), "look": "Golden"},
	]},
}
## Kidlat: the arm goes up and comes down before the bolt lands (the host waits this long), and the time
## between strikes on the same spot at higher levels.
const CAST_WINDUP := 0.28
const BOLT_GAP := 0.4


static func level(s: Dictionary, id: String) -> int:
	return clampi(int((s.get("skill_lv", {}) as Dictionary).get(id, 1)), 1, MAX_LEVEL)


static func stats_at(id: String, lv: int) -> Dictionary:
	return SKILLS[id].levels[clampi(lv, 1, MAX_LEVEL) - 1]


static func stats(s: Dictionary, id: String) -> Dictionary:
	return stats_at(id, level(s, id))


## What the next level costs from `lv` (0 at max).
static func up_cost(id: String, lv: int) -> int:
	if not SKILLS.has(id) or lv >= MAX_LEVEL:
		return 0
	return int(SKILLS[id].up[lv - 1])


static func owns(s: Dictionary, id: String) -> bool:
	return not BOUGHT.has(id) or (s.get("melee_owned", []) as Array).has(id)


## Up one level from the level the buyer saw (`from`): a repeated click finds the level moved on and answers
## "stale", charging nothing. "ok", "stale", "max", "money", "locked" (not bought yet) or "bad" (no such skill).
static func skill_up(s: Dictionary, id: String, from: int) -> String:
	if not SKILLS.has(id):
		return "bad"
	if not owns(s, id):
		return "locked"
	var lv := level(s, id)
	if from != lv:
		return "stale"
	if lv >= MAX_LEVEL:
		return "max"
	var cost := up_cost(id, lv)
	if int(s.money) < cost:
		return "money"
	s.money -= cost
	if not s.has("skill_lv"):
		s["skill_lv"] = {}
	s.skill_lv[id] = lv + 1
	return "ok"


## The melee weapon's numbers with the Ipo-ipo level on top.
static func whirl_stats(base: Dictionary, s: Dictionary) -> Dictionary:
	var w := stats(s, "whirl")
	var out := base.duplicate()
	out.dmg = int(round(float(base.dmg) * float(w.dmg_mul)))
	out.range = float(base.range) * float(w.range_mul)
	out.lift = float(base.lift) * float(w.range_mul)
	out.cd = float(base.cd) * float(w.cd_mul)
	out.color = w.color
	return out


## Where the Kidlat marker sits: the point the middle of the screen looks at (`hit`), pulled back within the
## skill's range of the caster, then slid onto the creature nearest it if one is within the strike radius.
## {"point": Vector3, "target": index into `targets` or -1}.
static func kidlat_aim(caster: Vector3, hit: Vector3, targets: Array, st: Dictionary) -> Dictionary:
	var flat := Vector3(hit.x - caster.x, 0, hit.z - caster.z)
	var reach := float(st.range)
	var p := hit
	if flat.length() > reach:
		p = caster + flat.normalized() * reach
		p.y = hit.y
	var best := -1
	var bd := float(st.radius)
	for i in targets.size():
		var t: Vector3 = targets[i]
		var d := Vector2(t.x - p.x, t.z - p.z).length()
		if d <= bd:
			bd = d
			best = i
	if best >= 0:
		p = targets[best]
	return {"point": p, "target": best}


## The creatures one strike at `aim` hits: every one within the strike radius (nearest first), then a leap
## from the last to the next nearest within `leap`, `chain` times (none twice).
static func kidlat_targets(aim: Vector3, targets: Array, st: Dictionary) -> Array:
	var near: Array = []
	for i in targets.size():
		var t: Vector3 = targets[i]
		var d := Vector2(t.x - aim.x, t.z - aim.z).length()
		if d <= float(st.radius):
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array = near.map(func(e: Array) -> int: return int(e[1]))
	if out.is_empty():
		return out
	for _k in int(st.chain):
		var last: Vector3 = targets[out[out.size() - 1]]
		var nx := -1
		var nd := float(st.leap)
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


## One line for the Armory: what the skill does at `lv`.
static func describe(id: String, lv: int) -> String:
	var st := stats_at(id, lv)
	match id:
		"kidlat":
			return "Aim with L, strike with left click: %d damage to every creature within %.1f m of the marker, %d strike%s, leaps to %d more, stuns %.1f s. Every %d s. %s." % [
				int(st.dmg), float(st.radius), int(st.bolts), "" if int(st.bolts) == 1 else "s", int(st.chain), float(st.stun), int(st.cd), st.look]
		"whirl":
			return "Ipo-ipo (V): the melee spin hits x%.2f harder, reaches x%.1f further, comes back x%.2f sooner. %s gust." % [
				float(st.dmg_mul), float(st.range_mul), float(st.cd_mul), st.look]
		"tsinelas":
			return "Throw (G): %d damage and a %.1f s stun on a %.1f m wide line, %d slippers coming back every %d s. %s." % [
				int(st.dmg), float(st.stun), float(st.width), int(st.charges), int(st.recharge), st.look]
		"dash":
			return "Dash (Shift): %.2f s burst, back every %.1f s. %s trail." % [float(st.time), float(st.cd), st.look]
		"heal":
			return "Heal pulse (H): +%d health for you and anyone within %.1f m, every %d s. %s." % [
				int(st.amount), float(st.radius), int(st.cd), st.look]
	return ""
