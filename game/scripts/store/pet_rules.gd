class_name PetRules
extends RefCounted
## Store pets. They show up on their day, live in the store, and grow a bond (0-5) when petted
## three times in a day. Each pet's perk scales with its bond.

const ORDER := ["queenchie", "dog", "cat", "chick"]
const MAX_BOND := 5
const PETS_PER_DAY := 3
const PETS := {
	# Her real shih tzus: Queenchie (the light one) and Queenie (the dark one).
	"queenchie": {"name": "Queenchie", "kind": "Shih tzu", "unlock_day": 2, "perk": "Sweet greeter: customers wait longer (+5% patience per bond level). At night: dashes at creatures and slows them"},
	"dog": {"name": "Queenie", "kind": "Shih tzu", "unlock_day": 2, "perk": "Night guard: barks to freeze creatures and slows them at the store walls"},
	"cat": {"name": "Muning", "kind": "Cat", "unlock_day": 3, "perk": "Lucky tips: +₱1 on every tip per bond level. At night: pounces on creatures"},
	"chick": {"name": "Sisiw", "kind": "Chick", "unlock_day": 4, "perk": "Lucky charm: +5% kill bounty per bond level. At night: chirps to heal players nearby"},
}


## On a new day: new pets arrive, daily petting resets. Returns the pets that just arrived.
static func new_day(s: Dictionary) -> Array[String]:
	if not s.has("pets"):
		s.pets = {}
	var arrived: Array[String] = []
	for pid in ORDER:
		if int(PETS[pid].unlock_day) <= int(s.day) and not s.pets.has(pid):
			s.pets[pid] = {"bond": 0, "today": 0}
			arrived.append(pid)
	for pid in s.pets:
		s.pets[pid].today = 0
	return arrived


## Pet once. "bond_up" when this petting raised the bond, "ok" otherwise, "happy" when done for today.
static func pet(s: Dictionary, pid: String) -> String:
	if not s.get("pets", {}).has(pid):
		return "none"
	var p: Dictionary = s.pets[pid]
	if int(p.today) >= PETS_PER_DAY:
		return "happy"
	p.today = int(p.today) + 1
	if int(p.today) == PETS_PER_DAY and int(p.bond) < MAX_BOND:
		p.bond = int(p.bond) + 1
		return "bond_up"
	return "ok"


static func bond(s: Dictionary, pid: String) -> int:
	return int(s.get("pets", {}).get(pid, {"bond": 0}).bond)


static func patience_mult(s: Dictionary) -> float:
	return 1.0 + 0.05 * bond(s, "queenchie")


static func tip_bonus(s: Dictionary) -> int:
	return bond(s, "cat")


static func bounty_mult(s: Dictionary) -> float:
	return 1.0 + 0.05 * bond(s, "chick")


## Accessories, unlocked by bond level; right-click a pet in the store to switch (PetRules.next_acc).
const ACCESSORIES := {
	"bow": {"name": "Pink bow", "bond": 1},
	"bandana": {"name": "Red bandana", "bond": 2},
	"sunnies": {"name": "Sunglasses", "bond": 3},
	"party_hat": {"name": "Party hat", "bond": 4},
	"crown": {"name": "Little crown", "bond": 5},
}
const ACC_ORDER := ["bow", "bandana", "sunnies", "party_hat", "crown"]


static func unlocked_acc(s: Dictionary, pid: String) -> Array:
	var out := []
	for a in ACC_ORDER:
		if bond(s, pid) >= int(ACCESSORIES[a].bond):
			out.append(a)
	return out


static func wearing(s: Dictionary, pid: String) -> String:
	return str(s.get("pets", {}).get(pid, {}).get("acc", ""))


## Put on the next unlocked accessory (none -> first -> ... -> none). Returns what the pet wears now.
static func next_acc(s: Dictionary, pid: String) -> String:
	if not s.get("pets", {}).has(pid):
		return ""
	var opts := [""] + unlocked_acc(s, pid)
	var i := opts.find(wearing(s, pid))
	var nxt: String = opts[(i + 1) % opts.size()]
	s.pets[pid]["acc"] = nxt   # a String key (s.pets[pid].acc = ... would add a StringName key)
	return nxt


## Carrying pets in the store (P): s.pet_carry = {pid: peer} while held; putting one down records where
## (s.pet_place = {pid: {"pos": [x, y, z], "n": count}}), so every peer shows it there.
static func carrying(s: Dictionary, peer: int) -> String:
	for pid in s.get("pet_carry", {}):
		if int(s.pet_carry[pid]) == peer:
			return pid
	return ""


## Pick up `pid`. "ok", "busy" (someone else holds it), "full" (your hands are full) or "none".
static func pick_up(s: Dictionary, pid: String, peer: int) -> String:
	if not s.get("pets", {}).has(pid):
		return "none"
	if not s.has("pet_carry"):
		s["pet_carry"] = {}
	if s.pet_carry.has(pid):
		return "busy" if int(s.pet_carry[pid]) != peer else "ok"
	if carrying(s, peer) != "":
		return "full"
	s.pet_carry[pid] = peer
	return "ok"


## Put down the pet `peer` holds at `pos`. Returns its id, or "" when not holding one.
static func put_down(s: Dictionary, peer: int, pos: Vector3) -> String:
	var pid := carrying(s, peer)
	if pid == "":
		return ""
	s.pet_carry.erase(pid)
	if not s.has("pet_place"):
		s["pet_place"] = {}
	var n := int(s.pet_place.get(pid, {}).get("n", 0)) + 1
	s.pet_place[pid] = {"pos": [pos.x, pos.y, pos.z], "n": n}
	return pid


## Night roles: every pet that follows its owner at night has a job in the fight.
## - Queenchie "distract": dashes at the nearest creature and slows everything around it.
## - Queenie "bark": barks to freeze creatures close to her.
## - Muning (cat) "pounce": leaps at the nearest creature and scratches it.
## - Sisiw (chick) "cheer": chirps to heal the players near it.
const FIGHT := {
	"queenchie": {"role": "distract", "label": "Distract", "range": 8.0, "cooldown": 5.0},
	"dog": {"role": "bark", "label": "Bark", "range": 4.0, "cooldown": 6.0},
	"cat": {"role": "pounce", "label": "Pounce", "range": 5.0, "cooldown": 7.0},
	"chick": {"role": "cheer", "label": "Cheer", "range": 6.0, "cooldown": 10.0},
}


## How strong a pet's night move is at its bond: slow fraction (distract), freeze seconds (bark),
## damage (pounce) or HP healed (cheer).
static func fight_power(s: Dictionary, pid: String) -> float:
	var b := bond(s, pid)
	match str(FIGHT.get(pid, {}).get("role", "")):
		"distract":
			return 0.35 + 0.05 * b
		"bark":
			return 0.6 + 0.1 * b
		"pounce":
			return 12.0 + 4.0 * b
		"cheer":
			return 6.0 + 2.0 * b
	return 0.0


## The index of the closest point within `reach` of `from` (ground distance), or -1.
static func nearest_within(from: Vector3, points: Array, reach: float) -> int:
	var best := -1
	var bd := reach
	for i in points.size():
		var p: Vector3 = points[i]
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d <= bd:
			bd = d
			best = i
	return best


## Slow fraction the dog applies to creatures attacking the store (0 when no dog).
static func guard_slow(s: Dictionary) -> float:
	var b := bond(s, "dog")
	return 0.0 if not s.get("pets", {}).has("dog") else 0.15 + 0.07 * b
