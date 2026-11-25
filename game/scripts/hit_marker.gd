class_name HitMarker
extends RefCounted
## The crosshair's hit marker: four short diagonal ticks that flash when your own shot lands and fade out.
## Pure state and numbers (drawn by the HUD's reticle), so it is easy to test.

## Seconds the marker takes to fade out.
const FADE := 0.12
const KINDS := ["body", "head", "kill"]


## What the marker shows: a kill wins over a headshot, which wins over a plain hit.
static func kind_for(zone: String, killed: bool) -> String:
	if killed:
		return "kill"
	return "head" if zone == "head" else "body"


## Opacity `age` seconds after the hit: full at once, then a straight fade to nothing.
static func alpha(age: float) -> float:
	return clampf(1.0 - age / FADE, 0.0, 1.0)


## Size multiplier of the ticks: a headshot and a kill are a little bigger.
static func scale_of(kind: String) -> float:
	return 1.0 if kind == "body" or kind == "" else 1.3


## Tick color: cream for a hit, gold for a headshot, red for a kill.
static func color_of(kind: String) -> Color:
	match kind:
		"kill":
			return Color("ff4d4d")
		"head":
			return Color("ffd166")
		_:
			return Color("fff4d6")
