class_name PetLife
extends RefCounted
## How pets live outside the store (at night and in the forest), as pure rules: they stay near their
## owner, wandering on their own (walk, run, sniff, sit) while the owner stands still, and blink back to
## the owner when they end up too far away. Petting one too fast makes it grumpy for a while.

const ROAM := 3.5          # wander within this many meters of the owner
const BLINK := 12.0        # farther than this: blink back next to the owner
const RAGE_PATS := 15      # this many pats...
const RAGE_WINDOW := 10.0  # ...within this many seconds makes a pet grumpy
const RAGE_SEC := 6.0      # for this long
const ACTIVITIES := ["walk", "walk", "run", "sniff", "sit"]
## Each pet's own hobby outside, done now and then instead of a plain activity: Queenchie gets the zoomies
## (fast circles), Queenie digs, Muning pounces, Sisiw pecks the ground.
const HOBBY := {"queenchie": "zoomies", "dog": "dig", "cat": "pounce", "chick": "peck"}
const HOBBY_CHANCE := 0.25
## Fetch (Z outside): how fast each pet runs for the ball. The chick never goes; the cat only sometimes.
const FETCH_SPEED := {"queenchie": 6.5, "dog": 7.0, "cat": 6.0}
const CAT_FETCH := 0.4
const THROW := 8.0         # meters a ball flies
## The store's west wing (Dale and up): spots pets wander to, reached through its doorway (DOOR_IN then
## DOOR_OUT) and the hub at the front of its aisle, so they never walk through a wall or a rack.
const WING_SPOTS := [Vector3(-7.75, 0, -10.6), Vector3(-7.75, 0, -8.6), Vector3(-7.75, 0, -6.6), Vector3(-6.3, 0, -5.4), Vector3(-8.3, 0, -5.3)]
const DOOR_IN := Vector3(-4.3, 0, -5.4)
const DOOR_OUT := Vector3(-5.8, 0, -5.4)
const WING_HUB := Vector3(-7.75, 0, -5.8)


## Does this pet run after a thrown ball? Dogs always, the cat sometimes, the chick never.
static func wants_fetch(pid: String, rng: RandomNumberGenerator) -> bool:
	if not FETCH_SPEED.has(pid):
		return false
	return pid != "cat" or rng.randf() < CAT_FETCH


## Where a ball thrown from `from` facing `yaw` lands (before walls and the ground are checked).
static func throw_point(from: Vector3, yaw: float, dist := THROW) -> Vector3:
	return Vector3(from.x + sin(yaw) * dist, from.y, from.z + cos(yaw) * dist)


## A spot to wander to around the owner: on a ring between 1 m and ROAM.
static func roam_goal(owner: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var a := rng.randf() * TAU
	var r := rng.randf_range(1.0, ROAM)
	return owner + Vector3(cos(a) * r, 0, sin(a) * r)


## What to do next once a spot is reached: {"kind": walk/run/sniff/sit or the pet's hobby, "sec": how long}.
## Without a pet id there is no hobby.
static func next_activity(rng: RandomNumberGenerator, pid := "") -> Dictionary:
	var kind: String = ACTIVITIES[rng.randi() % ACTIVITIES.size()]
	if HOBBY.has(pid) and rng.randf() < HOBBY_CHANCE:
		kind = HOBBY[pid]
	var sec := 0.0
	match kind:
		"zoomies":
			sec = rng.randf_range(2.5, 4.0)
		"dig":
			sec = rng.randf_range(2.0, 3.5)
		"pounce":
			sec = 1.6
		"peck":
			sec = rng.randf_range(1.5, 3.0)
		"sniff":
			sec = rng.randf_range(1.2, 2.6)
		"sit":
			sec = rng.randf_range(2.5, 5.0)
		_:
			sec = rng.randf_range(0.3, 1.2)
	return {"kind": kind, "sec": sec}


static func move_speed(kind: String) -> float:
	return 4.2 if kind == "run" else 1.4


## Too far from the owner (ground distance): blink back.
static func must_blink(pet: Vector3, owner: Vector3) -> bool:
	return Vector2(pet.x - owner.x, pet.z - owner.z).length() > BLINK


## Record a pat at time `now` in `times` (kept short). True when this pat makes the pet grumpy.
static func pat(times: Array, now: float) -> bool:
	times.append(now)
	while not times.is_empty() and now - float(times[0]) > RAGE_WINDOW:
		times.pop_front()
	if times.size() >= RAGE_PATS:
		times.clear()
		return true
	return false


## In the store: what a pet does next. Mostly wanders; sometimes naps, comes over to beg at a player's
## legs (paws up, inviting play), and the cat scratches the wall. {"kind": ..., "sec": ...}
static func store_activity(pid: String, rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf()
	if r < 0.14:
		return {"kind": "nap", "sec": rng.randf_range(8.0, 14.0)}
	if r < 0.30 and pid != "chick":
		return {"kind": "beg", "sec": rng.randf_range(3.0, 5.0)}
	if r < 0.42 and pid == "cat":
		return {"kind": "scratch", "sec": rng.randf_range(2.5, 4.0)}
	return {"kind": "wander", "sec": rng.randf_range(1.5, 5.0)}


## Which player a pet stays with: pets are shared out between the players in PetRules.ORDER.
static func owner_index(pid: String, owners: int) -> int:
	return maxi(0, PetRules.ORDER.find(pid)) % maxi(1, owners)
