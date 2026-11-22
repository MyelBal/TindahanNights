class_name PetRules
extends RefCounted
## Store pets. They show up on their day, live in the store, and grow a bond (0-5) when petted
## three times in a day. Each pet's perk scales with its bond.

const ORDER := ["queenchie", "dog", "cat", "chick"]
const MAX_BOND := 5
const PETS_PER_DAY := 3
const PETS := {
	# Her real shih tzus: Queenchie (the light one) and Queenie (the dark one).
	"queenchie": {"name": "Queenchie", "kind": "Shih tzu", "unlock_day": 2, "perk": "Sweet greeter: customers wait longer (+5% patience per bond level)"},
	"dog": {"name": "Queenie", "kind": "Shih tzu", "unlock_day": 2, "perk": "Night guard: barks to freeze creatures and slows them at the store walls"},
	"cat": {"name": "Muning", "kind": "Cat", "unlock_day": 3, "perk": "Lucky tips: +₱1 on every tip per bond level"},
	"chick": {"name": "Sisiw", "kind": "Chick", "unlock_day": 4, "perk": "Lucky charm: +5% kill bounty per bond level"},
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


## Slow fraction the dog applies to creatures attacking the store (0 when no dog).
static func guard_slow(s: Dictionary) -> float:
	var b := bond(s, "dog")
	return 0.0 if not s.get("pets", {}).has("dog") else 0.15 + 0.07 * b
