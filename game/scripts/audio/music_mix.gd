class_name MusicMix
extends RefCounted
## How loud each night layer should be (0..1) for what is going on. Pure: AudioDirector reads the world and
## asks here 4 times a second.

## Layer -> its level in dB when fully up.
const TRIM_DB := {"tension": -13.0, "drums": -11.0, "danger": -10.0}
const RISE := 0.8    # level per second coming in
const FALL := 0.35   # and going away


## ctx = {phase, prep (seconds left), near (creatures), bosses, finale, hp (store hearts 0..1), quiet}.
static func mix(ctx: Dictionary) -> Dictionary:
	var out := {"tension": 0.0, "drums": 0.0, "danger": 0.0}
	if str(ctx.get("phase", "")) != "night" or bool(ctx.get("quiet", false)):
		return out
	var prep := float(ctx.get("prep", 0.0))
	if prep > 0.0:
		out.tension = clampf(1.0 - (prep - 10.0) / 50.0, 0.25, 1.0)
		return out
	var drums := clampf(float(ctx.get("near", 0)) / 6.0, 0.0, 1.0)
	if int(ctx.get("bosses", 0)) > 0 or bool(ctx.get("finale", false)):
		drums *= 0.35   # those tracks have drums of their own
	out.drums = drums
	out.danger = clampf((0.45 - float(ctx.get("hp", 1.0))) / 0.3, 0.0, 1.0)
	return out


static func smooth(level: float, target: float, delta: float) -> float:
	return move_toward(level, target, (RISE if target > level else FALL) * delta)
