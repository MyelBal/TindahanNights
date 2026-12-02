class_name FogRules
extends RefCounted
## How thick the mist over the town and its creature paths is (user: "make sure the fog at night or morning can
## also cover the caves like it will worsen at night and by the start of the waves it will clear out a little
## bit that you may see the source ... and will much be cleared out at morning"; and of a morning view: the far
## horizon "needs heavy fog at morning so it doesnt look plain", the middle distance "moderate or light fog").
##
## Each moment has a look: the distance fog (none BEGIN m from the camera, `density` at its thickest by END m,
## rising along `curve`: above 1 keeps the middle distance light and the horizon heavy) and `mist`, how strong
## the mist banks round the store land and its caves are (TownMist). It rolls in through the build phase and
## hides the caves, thickets and balete trees; when the waves start it lifts enough to show where the creatures
## come from; by morning the town is clear, the fields light and the horizon lost in haze. World eases toward
## the look of the phase every peer sees. Pure rules: no nodes, no network.

## The looks. The town's edge is ~26-34 m from the store and the origins ~44-47 m, with the camera ~23 m back.
const BUILD := {"begin": 14.0, "end": 62.0, "density": 0.95, "curve": 1.0, "mist": 1.0}
const WAVES := {"begin": 14.0, "end": 70.0, "density": 0.75, "curve": 1.3, "mist": 0.55}
const DAWN := {"begin": 20.0, "end": 95.0, "density": 0.88, "curve": 1.7, "mist": 0.45}
const DAY := {"begin": 26.0, "end": 105.0, "density": 0.9, "curve": 2.2, "mist": 0.35}
## The forest has its own light; the menu and memories are elsewhere.
const NONE := {"begin": 26.0, "end": 105.0, "density": 0.0, "curve": 2.2, "mist": 0.0}
const KEYS := ["begin", "end", "density", "curve", "mist"]
## The looks are set for the camera this far from the player (CameraRig's usual distance); World moves the fog
## out by however much further the camera is zoomed.
const CAMERA_DIST := 23.0

## Seconds to cover most of the way to a new look: the mist rolls in slowly, lifts quicker.
const THICKEN_SEC := 14.0
const THIN_SEC := 5.0


## The look the mist is heading for now.
static func target(s: Dictionary) -> Dictionary:
	match str(s.get("phase", "")):
		"night":
			return BUILD if int(s.get("night", {}).get("prep", 0)) > 0 else WAVES
		"dawn":
			return DAWN
		"day":
			return DAY
	return NONE


## One step of the easing from look `now` toward `goal` over `delta` seconds (a new dictionary).
static func step(now: Dictionary, goal: Dictionary, delta: float) -> Dictionary:
	var sec := THICKEN_SEC if float(goal.mist) > float(now.mist) else THIN_SEC
	var k := 1.0 - exp(-3.0 * delta / sec)
	var out := {}
	for key in KEYS:
		out[key] = lerpf(float(now[key]), float(goal[key]), k)
	return out


## How much of what lies `metres` from the camera the distance fog hides in look `l` (0..1), as Godot's depth
## fog draws it (scene shader: smoothstep(begin, end, distance) ^ curve * density; the distance is radial, so
## the fog's edge is a ring round the camera, never a straight line).
static func hidden(l: Dictionary, metres: float) -> float:
	return float(l.density) * pow(smoothstep(float(l.begin), float(l.end), metres), float(l.curve))
