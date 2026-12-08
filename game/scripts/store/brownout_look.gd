class_name BrownoutLook
extends RefCounted
## What a brownout does to the light: the sun, the sky and the fill sink, the store's own lamps do not, so the
## counter and whoever stands at it stay the bright spot. (A black veil over the screen dimmed them all alike.)

## What is left of each at full brownout.
const SUN := 0.22
const FILL := 0.3
const AMBIENT := 0.5
const SKY_DARKEN := 0.6
## Extra on the store's lamps, so they read as the only light left.
const LAMP_BOOST := 0.35


## The share of a light left `k` of the way into the brownout (0 power on, 1 out).
static func left(full: float, k: float) -> float:
	return lerpf(1.0, full, clampf(k, 0.0, 1.0))


## Multiplies on top of the look just written (day or dusk): call it only after that, never twice on one look.
static func apply(env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D, fill: DirectionalLight3D, k: float) -> void:
	if k <= 0.0:
		return
	sun.light_energy *= left(SUN, k)
	fill.light_energy *= left(FILL, k)
	env.ambient_light_energy *= left(AMBIENT, k)
	var dark := SKY_DARKEN * clampf(k, 0.0, 1.0)
	sky.sky_top_color = sky.sky_top_color.darkened(dark)
	sky.sky_horizon_color = sky.sky_horizon_color.darkened(dark)
	sky.ground_horizon_color = sky.ground_horizon_color.darkened(dark)
	env.volumetric_fog_albedo = env.volumetric_fog_albedo.darkened(dark)
