class_name TouchUse
extends RefCounted
## What the phone's USE button says at night. USE is hidden in a fight on purpose (the owner wanted no stray
## button there), so it shows only when one of these is true. Any new prompt that needs `interact` at night
## must be added here, or a phone cannot press it.

## Creature this close hides "Pat" (a fight): Revive and the ladder stay, they are urgent or harmless.
const PAT_QUIET_DIST := 10.0


## `down_near`: a downed partner within reach. `roof`: StoreRoof.action_at ("up", "down" or "").
## `pat_near`: a standing partner within pat reach. `foe_dist`: metres to the nearest live creature (INF: none).
static func label(down_near: bool, roof: String, pat_near: bool, foe_dist: float) -> String:
	if down_near:
		return "Revive"
	if roof == "up":
		return "Climb"
	if roof == "down":
		return "Climb down"
	if pat_near and foe_dist > PAT_QUIET_DIST:
		return "Pat"
	return ""
