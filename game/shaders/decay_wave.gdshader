// Sitan's decay (DecayWave): a screen-space pass. Each pixel's world spot is rebuilt from the depth buffer; inside
// the ring that has grown from him the world turns to ash and rust with glowing cracks, and the ring's front burns.
// Works on the Forward+ and Mobile renderers. It must draw before the other transparent things (render_priority).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 origin;
uniform float radius = 0.0;
uniform float amount = 1.0;
uniform float detail = 1.0; // 0 on Smooth graphics: no cracks, no torn edge

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 at = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec3 result = col;
	if (depth > 0.0 && radius > 0.1) {
		float flat_d = distance(at.xz, origin.xz);
		float d = flat_d;
		float torn = 0.5;
		if (detail > 0.5) {
			torn = noise(at.xz * 0.32 + at.y * 0.21);
			d += (torn - 0.5) * 6.0 + (noise(at.xz * 1.6 + at.y) - 0.5) * 1.4;
		}
		float inside = 1.0 - smoothstep(radius - 1.6, radius, d);
		float lum = dot(col, vec3(0.3, 0.59, 0.11));
		vec3 rust = mix(vec3(0.55, 0.50, 0.50), vec3(1.15, 0.36, 0.14), smoothstep(0.35, 0.7, noise(at.xz * 0.14 + 9.0)));
		vec3 dead = rust * (lum * 0.85 + 0.006);
		if (detail > 0.5) {
			// peeling blotches, then cracks that still burn
			dead *= 0.65 + 0.7 * smoothstep(0.3, 0.7, noise(at.xz * 1.3 + at.y * 1.7 + 31.0));
			float vein = abs(noise(at.xz * 0.75 + torn * 1.5) - 0.5);
			float crack = 1.0 - smoothstep(0.008, 0.026, vein);
			float pulse = 0.65 + 0.35 * sin(TIME * 5.0 - flat_d * 0.6);
			dead = mix(dead, vec3(1.5, 0.16, 0.02) * pulse, crack * smoothstep(0.45, 0.75, torn));
		}
		float behind = radius - d;
		float line = exp(-behind * behind * 3.2);
		float heat = exp(-max(behind, 0.0) * 0.55) * step(0.0, behind);
		result = mix(col, dead, inside * amount * smoothstep(2.5, 5.0, flat_d));
		result += (vec3(2.6, 0.34, 0.05) * line + vec3(0.5, 0.05, 0.02) * heat) * amount * smoothstep(1.0, 3.0, radius);
	}
	ALBEDO = result;
}
