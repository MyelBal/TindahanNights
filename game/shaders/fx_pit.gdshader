shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// The pit Sitan breaks out of: a shaft of rock down to burning ground, traced inside a flat disc, so the terrain
// needs no hole. What is below the disc is hidden by it: he and his creatures climb out of it.
#include "res://shaders/fx_noise.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;      // 0 closed .. 1 open
const float PIT_DEPTH = 9.0;             // m

varying vec3 world;
varying float radius;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	radius = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float edge = t * (0.8 + 0.2 * fx_fbm(vec2(cos(a), sin(a)) * 2.6));
	float r = length(p);
	if (r > edge || t <= 0.01) {
		discard;
	}
	vec3 rd = normalize(world - CAMERA_POSITION_WORLD);
	rd.y = min(rd.y, -0.02);
	vec2 o = p * radius;
	float rc = edge * radius;
	// Where the line of sight meets the shaft's wall (a circle of radius rc, seen from inside).
	float qa = max(dot(rd.xz, rd.xz), 0.0001);
	float qb = dot(o, rd.xz);
	float qc = min(dot(o, o) - rc * rc, 0.0);
	float s = (-qb + sqrt(qb * qb - qa * qc)) / qa;
	float down = -rd.y * s;
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.62, 0.2), 0.45);
	vec3 col;
	if (down >= PIT_DEPTH) {   // the floor: black crust over a slow fire
		vec2 q = o + rd.xz * (PIT_DEPTH / -rd.y);
		float e = crack(q * 0.7 + (fx_noise(q * 0.9 + TIME * 0.15) - 0.5) * 0.7);
		float glow = exp(-e * 5.0);
		col = mix(tint.rgb * 0.22, hot * 1.5, glow) * (0.85 + 0.15 * sin(TIME * 2.0 + q.x));
	} else {   // the wall: ledges of rock, lit from below, with hot veins
		vec2 w = o + rd.xz * s;
		float wa = atan(w.y, w.x);
		vec2 ring = vec2(cos(wa), sin(wa)) * 3.0;
		float n = fx_fbm(ring * 1.6 + vec2(down * 0.9, down * 0.35));
		float ledge = 0.65 + 0.35 * step(0.5, fract(down * 0.55 + n * 0.6));
		float deep = down / PIT_DEPTH;
		vec3 rock = mix(vec3(0.07, 0.055, 0.055), vec3(0.2, 0.15, 0.14), n) * ledge;
		float vein = exp(-crack(ring * 1.4 + vec2(0.0, down * 0.8)) * 14.0) * smoothstep(0.25, 0.9, deep);
		col = rock * (0.45 + 0.3 * deep) + tint.rgb * deep * deep * 0.85 + hot * vein * 0.9;
	}
	float lip = smoothstep(edge - 0.07, edge, r);
	col = mix(col, hot * 1.1, lip * lip * (0.75 + 0.25 * sin(TIME * 3.0 + a * 5.0)));
	ALBEDO = col;
}
