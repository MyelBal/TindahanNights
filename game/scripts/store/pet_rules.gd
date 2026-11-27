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


## Pets that get lost in the forest on their day: found and rescued on an expedition (they come home with
## a bond of RESCUE_BOND), or they find their own way to the store RESCUE_GRACE days later.
const RESCUE := ["cat", "chick"]
const RESCUE_GRACE := 2
const RESCUE_BOND := 1


## Lost pets waiting in the forest right now.
static func lost(s: Dictionary) -> Array:
	return RESCUE.filter(func(pid): return int(PETS[pid].unlock_day) <= int(s.get("day", 1)) and not s.get("pets", {}).has(pid))


## Rescue a lost pet: "ok", "none" (not lost).
static func rescue(s: Dictionary, pid: String) -> String:
	if not lost(s).has(pid):
		return "none"
	if not s.has("pets"):
		s.pets = {}
	s.pets[pid] = {"bond": RESCUE_BOND, "today": 0}
	return "ok"


## On a new day: new pets arrive, daily petting resets. Returns the pets that just arrived.
static func new_day(s: Dictionary) -> Array[String]:
	if not s.has("pets"):
		s.pets = {}
	var arrived: Array[String] = []
	for pid in ORDER:
		var due := int(PETS[pid].unlock_day) + (RESCUE_GRACE if RESCUE.has(pid) else 0)
		if due <= int(s.day) and not s.pets.has(pid):
			s.pets[pid] = {"bond": 0, "today": 0, "acc": str(START_ACC.get(pid, ""))}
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
## The red heart headband was built into Queenchie's model; since round 6 it is an accessory any pet can wear
## (user test 2026-11-27 round 6), and Queenchie wears it by default.
const ACCESSORIES := {
	"heart_band": {"name": "Red heart headband", "bond": 0},
	"bow": {"name": "Pink bow", "bond": 1},
	"bandana": {"name": "Red bandana", "bond": 2},
	"sunnies": {"name": "Sunglasses", "bond": 3},
	"party_hat": {"name": "Party hat", "bond": 4},
	"crown": {"name": "Little crown", "bond": 5},
}
const ACC_ORDER := ["heart_band", "bow", "bandana", "sunnies", "party_hat", "crown"]
## What a pet wears the day it arrives.
const START_ACC := {"queenchie": "heart_band"}
## s.pet_acc_v: 2 once the old built-in headband (pets.queenchie.headband) became the heart_band accessory.
const ACC_VERSION := 2


## Saves from before round 6: Queenchie's built-in headband ("headband", on unless taken off) becomes the
## heart_band accessory when she wears nothing else, so she still wears her heart. Idempotent.
static func migrate(s: Dictionary) -> void:
	if int(s.get("pet_acc_v", 1)) >= ACC_VERSION:
		return
	for pid in s.get("pets", {}):
		var p: Dictionary = s.pets[pid]
		if pid == "queenchie" and bool(p.get("headband", true)) and str(p.get("acc", "")) == "":
			p["acc"] = "heart_band"
		p.erase("headband")
	s["pet_acc_v"] = ACC_VERSION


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


# ------------------------------------------------------------------ the pet panel (right-click a pet)

## A pet's name as shown everywhere (renamed in the pet panel, or its own).
static func display_name(s: Dictionary, pid: String) -> String:
	var n := str(s.get("pet_names", {}).get(pid, ""))
	return n if n != "" else str(PETS.get(pid, {}).get("name", pid))


## Rename a pet (1 to 14 printable characters; empty = back to its own name). Returns the name now shown.
static func rename(s: Dictionary, pid: String, new_name: String) -> String:
	if not PETS.has(pid):
		return ""
	var clean := ""
	for ch in new_name.strip_edges():
		if ch.unicode_at(0) >= 32 and clean.length() < 14:
			clean += ch
	if not s.has("pet_names"):
		s["pet_names"] = {}
	if clean == "":
		s.pet_names.erase(pid)
	else:
		s.pet_names[pid] = clean
	return display_name(s, pid)


## Wear one accessory ("" = none). "ok", "locked" (bond too low) or "none".
static func set_acc(s: Dictionary, pid: String, acc: String) -> String:
	if not s.get("pets", {}).has(pid):
		return "none"
	if acc != "" and not unlocked_acc(s, pid).has(acc):
		return "locked"
	s.pets[pid]["acc"] = acc
	return "ok"


const POSES := ["stand", "sit", "lie", "beg"]
const POSE_NAMES := {"stand": "Standing", "sit": "Sitting", "lie": "Lying down", "beg": "Paws up"}


## The pose a pet strikes when it rests (and in the showroom).
static func pose(s: Dictionary, pid: String) -> String:
	return str(s.get("pets", {}).get(pid, {}).get("pose", "sit"))


static func set_pose(s: Dictionary, pid: String, p: String) -> String:
	if not s.get("pets", {}).has(pid) or not POSES.has(p):
		return "none"
	s.pets[pid]["pose"] = p
	return "ok"


## Tricks a pet learns as its bond grows; "Do it" in the panel makes it perform in the store too.
const TRICKS := {
	"spin": {"name": "Spin", "bond": 0},
	"sit_pretty": {"name": "Sit pretty", "bond": 1},
	"roll": {"name": "Roll over", "bond": 2},
	"high_five": {"name": "High five", "bond": 3},
	"play_dead": {"name": "Play dead", "bond": 5},
}
const TRICK_ORDER := ["spin", "sit_pretty", "roll", "high_five", "play_dead"]


static func tricks(s: Dictionary, pid: String) -> Array:
	var b := bond(s, pid)
	return TRICK_ORDER.filter(func(t): return b >= int(TRICKS[t].bond))


## Grooming styles (the coat cut): each changes the model shape a little (width, height, fluff).
const GROOM := {
	"natural": {"name": "Natural coat", "scale": Vector3(1.0, 1.0, 1.0)},
	"puppy": {"name": "Puppy cut", "scale": Vector3(0.9, 0.92, 0.95)},
	"teddy": {"name": "Teddy bear cut", "scale": Vector3(1.06, 0.96, 1.0)},
	"fluffy": {"name": "Fresh blow-dry", "scale": Vector3(1.12, 1.06, 1.06)},
}
const GROOM_ORDER := ["natural", "puppy", "teddy", "fluffy"]


static func groom(s: Dictionary, pid: String) -> String:
	return str(s.get("pets", {}).get(pid, {}).get("groom", "natural"))


static func set_groom(s: Dictionary, pid: String, g: String) -> String:
	if not s.get("pets", {}).has(pid) or not GROOM.has(g):
		return "none"
	s.pets[pid]["groom"] = g
	return "ok"


## Coat colors for the shih tzus (a salon treatment; the real colors are "natural"). Unlocked by bond.
const COAT_SKINS := {
	"natural": {"name": "Natural colors", "bond": 0},
	"sunkissed": {"name": "Sun-kissed", "bond": 1},
	"cocoa": {"name": "Cocoa", "bond": 2},
	"snow": {"name": "Snow white", "bond": 3},
	"berry": {"name": "Berry tips (salon dye)", "bond": 4},
}
const COAT_ORDER := ["natural", "sunkissed", "cocoa", "snow", "berry"]
## Pets that have coat colors (the shih tzus).
const COAT_PETS := ["queenchie", "dog"]
static func coat(s: Dictionary, pid: String) -> String:
	return str(s.get("pets", {}).get(pid, {}).get("coat", "natural"))


## "ok", "none" (no such pet, or one without coat colors), "bond" (not close enough yet).
static func set_coat(s: Dictionary, pid: String, c: String) -> String:
	if not s.get("pets", {}).has(pid) or not COAT_SKINS.has(c) or not COAT_PETS.has(pid):
		return "none"
	if bond(s, pid) < int(COAT_SKINS[c].bond):
		return "bond"
	s.pets[pid]["coat"] = c
	return "ok"


# ------------------------------------------------------------------ treats (bought in the shop)

const TREATS := {
	"dog_treat": {"name": "Dog biscuit", "price": 15, "for": ["queenchie", "dog"]},
	"cat_treat": {"name": "Fish snack", "price": 12, "for": ["cat"]},
	"chick_feed": {"name": "Chick feed", "price": 8, "for": ["chick"]},
}
const TREAT_ORDER := ["dog_treat", "cat_treat", "chick_feed"]
const TREATS_PER_BOND := 3   # every third treat a pet gets raises its bond


static func treats(s: Dictionary, kind: String) -> int:
	return int(s.get("treats", {}).get(kind, 0))


## The most treats one press may buy (the shop sells packs of 5).
const MAX_TREAT_BUY := 20
## Treat-buy ids remembered, so a resent press is not bought twice (as StoreRules.BULK_IDS_KEPT).
const TREAT_BUY_IDS_KEPT := 20


## A fresh id for one press of Buy (peer, microseconds, a random number: two peers or two presses never share one).
static func new_buy_id(peer: int) -> String:
	return "%d-%d-%d" % [peer, Time.get_ticks_usec(), randi()]


## Buy n treats of a kind. `buy_id` is made once per press of Buy: the same id again is a resend of that press
## and buys nothing. "ok", "dup", "bad" (no id, unknown kind, n outside 1..MAX_TREAT_BUY: fail closed) or "money".
static func buy_treat(s: Dictionary, buy_id: String, kind: String, n := 1) -> String:
	if buy_id == "" or not TREATS.has(kind) or n < 1 or n > MAX_TREAT_BUY:
		return "bad"
	var done: Array = s.get("treat_buy_ids", [])
	if done.has(buy_id):
		return "dup"
	var cost := int(TREATS[kind].price) * n
	if int(s.money) < cost:
		return "money"
	s.money = int(s.money) - cost
	if not s.has("treats"):
		s["treats"] = {}
	s.treats[kind] = treats(s, kind) + n
	done.append(buy_id)
	while done.size() > TREAT_BUY_IDS_KEPT:
		done.pop_front()
	s.treat_buy_ids = done
	return "ok"


## Hold up a treat (in that player's hand) or put it away ("" or the same kind again). Returns what is held.
static func hold_treat(s: Dictionary, peer: int, kind: String) -> String:
	if not s.has("treat_hold"):
		s["treat_hold"] = {}
	var key := str(peer)
	if kind == "" or str(s.treat_hold.get(key, "")) == kind or treats(s, kind) <= 0:
		s.treat_hold.erase(key)
		return ""
	s.treat_hold[key] = kind
	return kind


## Which player (peer id) holds a treat this pet wants, or 0.
static func treat_holder(s: Dictionary, pid: String) -> int:
	for key in s.get("treat_hold", {}):
		var kind := str(s.treat_hold[key])
		if TREATS.has(kind) and (TREATS[kind]["for"] as Array).has(pid):
			return int(key)
	return 0


## Give the held treat to `pid`: "ok", "bond_up", "wrong" (not its treat), "none" (holding nothing).
static func give_treat(s: Dictionary, peer: int, pid: String) -> String:
	var kind := str(s.get("treat_hold", {}).get(str(peer), ""))
	if kind == "" or treats(s, kind) <= 0 or not s.get("pets", {}).has(pid):
		return "none"
	if not (TREATS[kind]["for"] as Array).has(pid):
		return "wrong"
	s.treats[kind] = treats(s, kind) - 1
	s.treat_hold.erase(str(peer))
	var p: Dictionary = s.pets[pid]
	p["fed"] = int(p.get("fed", 0)) + 1
	if int(p.fed) % TREATS_PER_BOND == 0 and int(p.bond) < MAX_BOND:
		p.bond = int(p.bond) + 1
		return "bond_up"
	return "ok"
