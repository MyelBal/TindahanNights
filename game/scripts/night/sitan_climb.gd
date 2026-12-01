class_name SitanClimb
extends RefCounted
## How the final boss climbs out of the pit: his staff thrusts up through the fire and stabs the rim, a claw
## follows, he hauls himself up between them (slipping once), looks up, pushes over the rim, plants a foot,
## rises over it, takes two heavy steps and roars. Pure: pose_at(c) is his whole body `c` seconds after the
## ground breaks, the same on every peer. Zombie applies it, FinalScene plays IMPACTS and the camera.
##
## Every limb is one piece, so a planted hand or foot fixes the limb's angle: with the shoulder `h` metres over
## the rim, an arm of length ARM reaches down to it at acos(h / ARM) from straight down (and so straight up at
## h = -ARM: hanging from it). His body goes where that puts it. Metres at his size; z runs out of the pit toward
## the town, 0 at the rim, and y is up, 0 at the rim.

const U := 0.225                # one of his voxels (FolkloreModels.V * his scale)
const HIP := 14.0 * U           # his hips' height standing, which is also a leg's length
const TORSO := 13.0 * U         # hips to shoulders
const ARM := 19.0 * U           # shoulder to palm
const STAFF_GRIP := 7.0 * U     # his hand on the staff is this far over its foot

const GRIP_Z := 0.3             # where his claw plants on the rim
const FOOT_Z := 0.75            # where his first foot plants
const REST_Z := 5.6             # where he ends, standing (the host stands him there: FinalBossRules.REST_OUT)

# The moments, seconds after the burst.
const STAFF_HIT := 1.35
const CLAW_HIT := 2.15
const SLIP := 2.95
const LOOK := 3.75
const FOOT_HIT := 5.0
const FOOT2_HIT := 6.1
const STEP1_HIT := 6.85
const STEP2_HIT := 7.6
const ROAR := 8.45
const ROAR_END := 9.75
const PLANT_HIT := 10.1
const END := 10.4

## What lands when: [time, kind, side (-1 his left, 1 his right, 0 the middle), z].
const IMPACTS := [
	[STAFF_HIT, "staff", 1, 0.3], [CLAW_HIT, "claw", -1, 0.3], [SLIP, "slip", 0, 0.0], [LOOK, "look", 0, 0.0],
	[FOOT_HIT, "foot", -1, 0.75], [FOOT2_HIT, "foot", 1, 1.0], [STEP1_HIT, "foot", -1, 3.2], [STEP2_HIT, "foot", 1, 5.0],
	[ROAR, "roar", 0, 5.6], [PLANT_HIT, "staff", 1, 7.0],
]

## His shoulders' height over the rim while his hands hold him: hanging, hauling, the slip, hauling again, and
## the push up over straight arms.
const SHOULDER := [[0.0, -12.0, "s"], [0.45, -12.0, "s"], [STAFF_HIT - 0.1, -2.75, "o"], [CLAW_HIT, -2.6, "s"], [SLIP - 0.12, -0.6, "s"],
	[SLIP + 0.1, -1.5, "i"], [LOOK, 0.9, "o"], [LOOK + 0.35, 1.1, "s"], [FOOT_HIT - 0.15, 4.12, "s"], [99.0, 4.12, "s"]]
## How far he leans forward.
const LEAN := [[0.0, 0.0, "s"], [STAFF_HIT, 0.05, "s"], [CLAW_HIT, 0.12, "s"], [SLIP - 0.12, 0.3, "s"], [SLIP + 0.1, 0.1, "o"], [LOOK, 0.42, "s"],
	[FOOT_HIT, 0.62, "s"], [FOOT2_HIT - 0.25, 0.4, "s"], [FOOT2_HIT, 0.16, "o"], [FOOT2_HIT + 0.12, 0.26, "o"], [STEP1_HIT, 0.14, "s"], [STEP1_HIT + 0.12, 0.24, "o"],
	[STEP2_HIT, 0.14, "s"], [STEP2_HIT + 0.12, 0.26, "o"], [ROAR - 0.12, 0.62, "s"], [ROAR + 0.1, -0.28, "i"], [ROAR_END, -0.22, "s"],
	[PLANT_HIT - 0.12, -0.12, "s"], [PLANT_HIT, 0.22, "i"], [END, 0.05, "o"], [99.0, 0.05, "s"]]


## A track's value at `c`: keys are [time, value, how it gets there] ("s" eased both ends, "i" starts slow and
## slams in, "o" starts fast and settles).
static func track(keys: Array, c: float) -> float:
	if c <= float(keys[0][0]):
		return float(keys[0][1])
	for i in range(1, keys.size()):
		if c <= float(keys[i][0]):
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var k := (c - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
			match str(b[2]):
				"i": k = k * k * k
				"o": k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
				_: k = k * k * (3.0 - 2.0 * k)
			return lerpf(float(a[1]), float(b[1]), k)
	return float(keys[keys.size() - 1][1])


## The angle from straight down at which a limb of length `len` reaches a point `h` below its joint (0 down,
## PI straight up when the point is that far above).
static func reach(h: float, len: float) -> float:
	return acos(clampf(h / len, -1.0, 1.0))


static func _ease(a: float, b: float, c: float) -> float:
	return smoothstep(a, b, c)


## His body at `c` seconds after the burst: y and z of his feet's origin (model), and the parts' angles.
static func pose_at(c: float) -> Dictionary:
	var lean := track(LEAN, c)
	var sh := track(SHOULDER, c)
	var claw := reach(sh, ARM)
	# Hanging from his hands: the shoulders are where the planted claw puts them, the hips under them.
	var hang_y := sh - TORSO * cos(lean)
	var hang_z := GRIP_Z - ARM * sin(reach(maxf(sh, -2.75), ARM)) - TORSO * sin(lean)   # out of reach: straight under where he will hang
	# Over his first foot: the hips turn about it until he stands on it.
	var rise := _ease(FOOT_HIT - 0.02, FOOT2_HIT, c)
	var away := reach(clampf(hang_y, 0.2, HIP), HIP) if c < FOOT_HIT else _foot_angle() * (1.0 - rise)
	var up_y := HIP * cos(away)
	var up_z := FOOT_Z - HIP * sin(away)
	var over := _ease(FOOT_HIT - 0.4, FOOT_HIT + 0.15, c)
	var hip_y := lerpf(hang_y, up_y, over)
	var hip_z := lerpf(hang_z, up_z, over)
	# Two heavy steps, dipping onto each foot; a crouch before the roar.
	hip_z += (REST_Z - FOOT_Z) * (0.5 * _ease(FOOT2_HIT + 0.1, STEP1_HIT, c) + 0.5 * _ease(STEP1_HIT + 0.1, STEP2_HIT, c))
	var dip := 0.0
	for t in [FOOT2_HIT, STEP1_HIT, STEP2_HIT]:
		dip += 0.28 * _pulse(c, t, 0.07, 0.3)
	dip += 0.5 * _ease(STEP2_HIT + 0.3, ROAR - 0.1, c) * (1.0 - _ease(ROAR - 0.1, ROAR + 0.1, c))
	dip += 0.3 * _pulse(c, PLANT_HIT, 0.07, 0.25)
	hip_y -= dip
	var out := {"y": hip_y - HIP, "z": hip_z, "lean": lean}

	# Arms. Right (staff): hidden, thrust straight up out of the fire, stabbed down on the rim, planted; left: up
	# beside it, slammed down, planted. `free` lets go of the rim as he rises over his foot.
	var free := _ease(FOOT_HIT + 0.1, FOOT_HIT + 0.75, c)
	var planted_l := -claw - lean
	var planted_r := -reach(sh - STAFF_GRIP, ARM) - lean
	var l := lerpf(-3.05, planted_l, _slam(c, CLAW_HIT))
	l = lerpf(-0.4, l, _ease(CLAW_HIT - 0.75, CLAW_HIT - 0.3, c))
	var r := lerpf(-3.1, planted_r, _slam(c, STAFF_HIT))
	var walk := _walk(c)
	var fl := track([[FOOT2_HIT, -0.75, "s"], [STEP1_HIT, 0.3, "s"], [STEP2_HIT, -0.35, "s"], [ROAR - 0.12, -1.35, "s"], [ROAR + 0.12, -0.55, "i"],
		[ROAR_END, -0.5, "s"], [END, 0.05, "s"]], c)
	var fr := track([[FOOT2_HIT, -0.9, "s"], [STEP1_HIT, -0.45, "s"], [STEP2_HIT, -0.75, "s"], [ROAR - 0.12, -1.2, "s"], [ROAR + 0.12, -0.6, "i"],
		[ROAR_END, -0.6, "s"], [PLANT_HIT - 0.2, -2.3, "s"], [PLANT_HIT, -0.55, "i"], [END, -0.35, "s"]], c)
	out["arm_l"] = lerpf(l, fl, free)
	out["arm_r"] = lerpf(r, fr, free)
	var spread := _ease(ROAR - 0.06, ROAR + 0.12, c) * (1.0 - _ease(ROAR_END - 0.15, ROAR_END + 0.2, c))
	out["arm_lz"] = -0.06 - 0.06 * _slam(c, CLAW_HIT) * (1.0 - free) - 1.0 * spread
	out["arm_rz"] = 0.04 + 0.85 * spread
	# The staff stands upright whatever the arm does, also in the roar.
	out["staff"] = -(float(out.arm_r) + lean) + 0.25 * (1.0 - _slam(c, STAFF_HIT))
	out["staff_z"] = -float(out.arm_rz) - 0.22 * spread   # upright, a little out to his side in the roar

	# Legs. They hang and kick in the pit; the left swings up over the rim and plants, the right is dragged after.
	var kick := sin(c * 7.0) * 0.22 * (1.0 - _ease(LOOK, LOOK + 0.6, c))
	var swing := _ease(LOOK + 0.45, FOOT_HIT - 0.12, c)
	var ll := lerpf(kick, -1.5, swing)
	ll = lerpf(ll, -away, _slam(c, FOOT_HIT))
	out["leg_l"] = ll + walk
	var drag := track([[FOOT_HIT, 0.1, "s"], [FOOT_HIT + 0.45, 0.6, "s"], [FOOT2_HIT - 0.2, -0.45, "s"], [FOOT2_HIT, 0.0, "i"]], c)
	out["leg_r"] = lerpf(-kick, drag, _ease(FOOT_HIT - 0.1, FOOT_HIT + 0.1, c)) - walk

	# Head: bowed to the work; snaps up at LOOK (the eyes); down as he pushes; thrown back in the roar, shaking.
	out["head"] = track([[0.0, 0.5, "s"], [CLAW_HIT, 0.4, "s"], [SLIP, 0.55, "s"], [LOOK - 0.22, 0.62, "s"], [LOOK, -0.5, "i"], [LOOK + 0.5, -0.42, "s"],
		[FOOT_HIT, 0.12, "s"], [FOOT2_HIT, -0.1, "s"], [STEP2_HIT, 0.05, "s"], [ROAR - 0.12, 0.5, "s"], [ROAR + 0.1, -0.3, "i"], [ROAR_END, -0.24, "s"], [END, 0.05, "s"]], c)
	var strain := _ease(CLAW_HIT, CLAW_HIT + 0.3, c) * (1.0 - _ease(FOOT_HIT, FOOT_HIT + 0.4, c))
	out["head_y"] = 0.16 * sin(c * 2.3) * strain + 0.1 * spread * sin(c * 24.0)
	# He rolls from hand to hand as he hauls and from foot to foot as he walks; strain and the roar tremble.
	out["roll"] = 0.09 * sin((c - CLAW_HIT) * 3.6) * strain + 0.025 * sin(c * 31.0) * strain + 0.03 * sin(c * 37.0) * spread
	out["roll"] += 0.12 * (_pulse(c, FOOT_HIT, 0.25, 0.5) - _pulse(c, FOOT2_HIT, 0.25, 0.4) + _pulse(c, STEP1_HIT, 0.25, 0.35) - _pulse(c, STEP2_HIT, 0.25, 0.4))
	out["yaw"] = -0.14 * _pulse(c, CLAW_HIT, 0.5, 0.5) + 0.14 * _pulse(c, STAFF_HIT, 0.4, 0.5) + 0.07 * sin((c - CLAW_HIT) * 3.6 + 0.8) * strain
	return out


## The leg's angle the moment his first foot lands: his hips where the straight arms hold them.
static func _foot_angle() -> float:
	return reach(clampf(4.12 - TORSO * cos(track(LEAN, FOOT_HIT)), 0.2, HIP), HIP)


## 0 before a blow, accelerating to 1 as it lands at `at`.
static func _slam(c: float, at: float) -> float:
	var k := clampf((c - at + 0.24) / 0.24, 0.0, 1.0)
	return k * k * k


## A bump that peaks at `at`, `before` and `after` seconds wide.
static func _pulse(c: float, at: float, before: float, after: float) -> float:
	var k := 1.0 - (at - c) / before if c < at else 1.0 - (c - at) / after
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## The swing of his legs in the two steps (left forward, then right), still between them.
static func _walk(c: float) -> float:
	var a := sin(PI * clampf((c - FOOT2_HIT - 0.1) / (STEP1_HIT - FOOT2_HIT - 0.1), 0.0, 1.0))
	var b := sin(PI * clampf((c - STEP1_HIT - 0.1) / (STEP2_HIT - STEP1_HIT - 0.1), 0.0, 1.0))
	return -0.5 * a + 0.5 * b
