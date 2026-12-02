class_name FogRules
extends RefCounted
## How thick the mist over the town and its creature paths is (user: "make sure the fog at night or morning can
## also cover the caves like it will worsen at night and by the start of the waves it will clear out a little
## bit that you may see the source ... and will much be cleared out at morning").
##
## One level, 0 (clear) .. 1 (thickest), from the phase every peer sees: it rolls in through the build phase
## and hides the caves, thickets and balete trees; when the waves start it lifts enough to show where the
## creatures come from; by morning it is a thin haze. World eases toward it (distance fog, every graphics
## level) and LanePaths fades the mist banks round each origin by it. Pure rules: no nodes, no network.

const BUILD := 1.0     # the build phase: the paths' far ends lost in the mist
const WAVES := 0.55    # the fight: the sources show through it
const DAWN := 0.3      # the dawn report
const DAY := 0.1       # the store open: a morning haze
const NONE := 0.0      # the forest has its own light; the menu and memories are elsewhere

## Seconds to cover most of the way to a new level: the mist rolls in slowly, lifts quicker.
const THICKEN_SEC := 14.0
const THIN_SEC := 5.0

## The distance fog: none BEGIN m from the camera, at its thickest by END m; the level sets how thick that is
## (DENSITY at level 1). The town's edge is ~26 m from the store and the origins ~44-47 m, with the camera ~23 m
## back: the build phase hides about half of a cave 40 m off, the fight a quarter, the morning almost nothing.
const BEGIN := 14.0
const END := 62.0
const DENSITY := 0.95


## The level the mist is heading for now.
static func target(s: Dictionary) -> float:
	match str(s.get("phase", "")):
		"night":
			return BUILD if int(s.get("night", {}).get("prep", 0)) > 0 else WAVES
		"dawn":
			return DAWN
		"day":
			return DAY
	return NONE


## One step of the easing from `now` toward `goal` over `delta` seconds.
static func step(now: float, goal: float, delta: float) -> float:
	var sec := THICKEN_SEC if goal > now else THIN_SEC
	return lerpf(now, goal, 1.0 - exp(-3.0 * delta / sec))


## The distance fog at `level`: {"begin", "end", "density"} for Environment's depth fog.
static func depth(level: float) -> Dictionary:
	return {"begin": BEGIN, "end": END, "density": DENSITY * clampf(level, 0.0, 1.0)}
