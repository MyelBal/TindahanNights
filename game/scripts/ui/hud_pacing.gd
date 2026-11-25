class_name HudPacing
extends RefCounted
## Pure helpers for how often the combat HUD repaints, kept out of CombatHud so they can be tested without the
## game's autoloads.


## Quantizes `v` (0..1) to `steps` steps, so a progress bar that moves smoothly only forces a redraw when it
## crosses a step.
static func quantize(v: float, steps: int) -> int:
	return int(floor(clampf(v, 0.0, 1.0) * steps))


## True when the HUD must repaint: what it shows changed (`sig` differs from `prev`), or `since` seconds have
## passed at the capped rate (the lock brackets, the arrows and the pulses move with the camera and the clock).
static func redraw_due(prev: Array, sig: Array, since: float, hz: float) -> bool:
	return prev != sig or since >= 1.0 / hz
