shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Round effects on a quad that always faces the camera (half side = radius). The fireball's hot-to-smoke ramp
// follows GLSL Studies vfx_realistic/01 (MIT, res://licenses/glsl-studies.txt).
#include "res://shaders/fx_noise.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;
instance uniform float kind = 0.0;   // FxKit.ORB
instance uniform float seed = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec3 c = tint.rgb;
	vec3 col = c;
	float al = 0.0;
	int k = int(kind + 0.5);
	if (k == 0) {   // magic orb: a swirling ball in a soft halo
		float s = atan(p.y, p.x) + 3.0 * r + TIME * 7.0 + seed;
		float n = fx_noise(vec2(cos(s), sin(s)) * 2.0 + r * 4.0);
		float ball = 1.0 - smoothstep(0.42, 0.55, r);
		col = mix(c * (0.6 + n * 0.8), vec3(1.0), (1.0 - smoothstep(0.0, 0.3, r)) * 0.7);
		al = max(ball, exp(-r * r * 5.0) * 0.65 * (1.0 - smoothstep(0.75, 1.0, r)));
	} else if (k == 1) {   // fire orb: flames licking round a hot core
		float n = fx_fbm(p * 3.2 + vec2(seed, TIME * 4.0));
		float edge = 0.5 + n * 0.45;
		col = mix(c, vec3(1.0, 0.92, 0.55), (1.0 - smoothstep(0.1, 0.5, r)) * 0.8) * (0.8 + n * 0.4);
		al = (1.0 - smoothstep(edge - 0.22, edge, r)) * (1.0 - smoothstep(0.8, 1.0, r));
	} else if (k == 2) {   // flash: a four-point star that collapses
		float star = exp(-abs(p.x) * 26.0 - abs(p.y) * 4.5) + exp(-abs(p.y) * 26.0 - abs(p.x) * 4.5);
		float core = exp(-r * r * 22.0);
		col = mix(c, vec3(1.0, 0.98, 0.92), core * 0.7);
		al = (star * 0.8 + core) * (1.0 - t) * (1.0 - smoothstep(0.8, 1.0, r));
	} else if (k == 3) {   // fireball: swells fast, tears open, burns down to smoke
		float n = fx_fbm(p * 2.6 + seed + vec2(0.0, t * 1.8));
		float n2 = fx_fbm(p * 3.8 - seed + vec2(0.0, t * 2.6));
		float grow = 1.0 - pow(1.0 - min(t * 2.2, 1.0), 3.0);
		float shape = grow * (0.55 + n * 0.5);
		float heat = clamp(1.1 - t * 1.25 - r * 0.6 + (n2 - 0.45) * 0.7, 0.0, 1.0);
		col = mix(vec3(0.10, 0.085, 0.08), c * 0.95, smoothstep(0.05, 0.4, heat));
		col = mix(col, vec3(1.0, 0.84, 0.42), smoothstep(0.5, 0.95, heat));
		al = (1.0 - smoothstep(shape - 0.16, shape, r)) * (1.0 - smoothstep(0.55, 1.0, t + (1.0 - n2) * 0.25)) * 0.95;
		al *= 1.0 - smoothstep(0.25, 0.7, p.y);   // it stands on the ground: no hard cut where the quad goes under
	} else if (k == 5) {   // flame: tongues licking upward off whatever burns, deep orange, never white
		float up = 0.5 - p.y * 0.5;   // 0 at the foot, 1 at the top
		float n = fx_fbm(vec2(p.x * 2.4 + seed, p.y * 2.2 + TIME * 2.6));
		float n2 = fx_noise(vec2(p.x * 5.0 - seed, p.y * 4.0 + TIME * 4.5));
		float w = 1.3 * sqrt(up) * (1.0 - up);   // a teardrop: round at the foot, drawn out to a tip
		float body = w - abs(p.x + (n - 0.5) * 1.1 * up) + (n2 - 0.5) * 0.7 * up;
		float heat = clamp(body * 2.4 + (1.0 - up) * 0.25, 0.0, 1.0);
		col = mix(vec3(c.r * 0.45, c.g * 0.15, 0.0), vec3(1.25, 0.3, 0.015), heat * heat);
		al = smoothstep(0.0, 0.22, body) * (0.35 + 0.6 * heat);
	} else {   // ember: a glowing puff that shrinks as it fades
		float edge = (0.95 - 0.5 * t) * (0.65 + fx_noise(p * 2.5 + seed) * 0.35);
		col = c * (1.1 - 0.6 * t);
		al = (1.0 - smoothstep(edge * 0.45, edge, r)) * (1.0 - t);
	}
	ALBEDO = col;
	ALPHA = clamp(al, 0.0, 1.0) * tint.a;
}
