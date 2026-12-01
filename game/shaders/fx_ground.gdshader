shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Effects that lie on the ground, on a flat quad whose half side is the effect's radius: r = 1 is exactly the
// reach. Patterns adapted from GLSL Studies (MIT, res://licenses/glsl-studies.txt): the void spiral
// (vfx_stylized/04), the cracked ground (vfx_stylized/06). All share one shader, so there is one to warm up.
#include "res://shaders/fx_noise.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;      // 0..1 through the effect; Sitan's marks: 0..1 the warning, 1..2 the landing
instance uniform float kind = 0.0;   // FxKit.GROUND
instance uniform float seed = 0.0;
varying float meters;

void vertex() {
	meters = length(MODEL_MATRIX[0].xyz);
}

// How far `x` is from the nearest edge between random cells (0 on a crack).
float crack(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 d = g + vec2(fx_hash(n + g), fx_hash(n + g + 57.0)) - f;
			float k = dot(d, d);
			if (k < d1) {
				d2 = d1;
				d1 = k;
			} else if (k < d2) {
				d2 = k;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

float sq(float x) {
	return x * x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	vec3 c = tint.rgb;
	vec3 col = c;
	float al = 0.0;
	int k = int(kind + 0.5);
	float fade = 1.0 - clamp(t, 0.0, 1.0);
	float front = 1.0 - fade * fade;
	if (k == 0) {   // shockwave: a thin front that rolls out, with wisps dragged behind it
		float d = front * 0.97 - r;
		float wisp = fx_fbm(vec2(cos(a), sin(a)) * 3.0 + vec2(r * 5.0, seed));
		float lead = exp(-d * d * 900.0);
		al = (lead + step(0.0, d) * exp(-d * 9.0) * wisp * 0.7) * fade;
		al *= smoothstep(0.4, 1.2, r * meters);   // nothing at the very middle: no white blob at a tower's foot
		col = c * (0.85 + 0.35 * lead);
	} else if (k <= 3) {   // Sitan's marks: the reach is outlined from the start and fills up over the warning
		float warn = clamp(t, 0.0, 1.0);
		float land = clamp(t - 1.0, 0.0, 1.0);
		float grow = warn * 1.06;
		float fill = 1.0 - smoothstep(grow - 0.06, grow, r);
		float edge = exp(-sq((1.0 - r) * meters / 0.3));
		float lead = exp(-sq((r - grow) * meters / 0.5)) * (1.0 - step(1.0, t));
		float body = 0.0;
		if (k == 1) {   // Gaze: a void spiral drawn into a black pit
			float lr = log(max(r, 0.03));
			float s = a + 4.2 * lr + TIME * 2.2;
			float n = fx_fbm(vec2(cos(s), sin(s)) * 2.2 + vec2(r * 3.0, seed));
			float rib = pow(0.5 + 0.5 * sin(s * 3.0 + n * 4.0), 3.5);
			float pit = 1.0 - smoothstep(0.16, 0.3, r);
			col = mix(c * (0.3 + n * 0.5), c * 0.6 + vec3(0.45, 0.3, 0.5), rib) * (1.0 - pit);
			body = max(0.4 + rib * 0.5, pit);
		} else if (k == 2) {   // Blight: a boiling, blotched pool
			vec2 q = p * meters * 0.35;
			float n = fx_fbm(q + fx_fbm(q * 1.7 - TIME * 0.3) * 1.6 + seed);
			float bubble = smoothstep(0.45, 0.9, crack(q * 2.2 + n + vec2(0.0, TIME * 0.25)));
			col = mix(c * 0.2, c * 1.05, smoothstep(0.3, 0.75, n)) + vec3(0.35, 0.4, 0.1) * bubble * 0.6;
			body = 0.35 + 0.45 * smoothstep(0.3, 0.6, n);
		} else {   // Unmaking: the ground splits along glowing cracks
			vec2 q = p * meters * 0.3;
			q += (fx_noise(q * 2.0 + seed) - 0.5) * 0.5;
			float e = crack(q + seed);
			float hot = exp(-e * 16.0);
			float glow = exp(-e * 5.0);
			col = mix(c * 0.12, c * 1.05, glow) + vec3(1.0, 0.62, 0.25) * hot * 0.8;
			body = 0.3 + 0.25 * glow + 0.5 * hot * (0.75 + 0.25 * sin(TIME * 9.0 - r * 20.0));
		}
		float flash = exp(-land * 9.0) * step(1.0, t);
		col += c * (edge * 0.6 + lead * 0.7 + flash * 0.5);
		al = max(fill * (body * 0.75 + flash * 0.35), max(edge * 0.95, lead * 0.8)) * (1.0 - land * land);
	} else if (k == 4) {   // heal: five-petal blossoms opening outward behind a soft ring
		float ring = exp(-sq((r - front * 0.95) * 16.0));
		float petal = 0.0;
		for (int i = 0; i < 2; i++) {
			float w = front * (0.85 - 0.38 * float(i));
			float lobe = w * (0.62 + 0.38 * abs(cos(a * 2.5 + float(i) * 0.6 + t * 1.2)));
			petal += (1.0 - smoothstep(lobe - 0.02, lobe + 0.001, r)) * smoothstep(lobe * 0.55, lobe, r);
		}
		col = mix(c, vec3(1.0), 0.25 * ring + 0.15 * min(petal, 1.0));
		al = min((ring * 0.9 + petal * 0.5) * fade * 1.4, 0.9);
	} else if (k == 5) {   // Ipo-ipo: wind ribbons that spin outward
		float s = a - t * 9.0 + r * 4.0;
		float n = fx_noise(vec2(cos(s), sin(s)) * 2.5 + vec2(r * 4.0, seed));
		float rib = pow(0.5 + 0.5 * sin(s * 3.0 + n * 2.0), 4.0);
		float band = smoothstep(front - 0.6, front, r) * (1.0 - smoothstep(front, front + 0.03, r));
		al = (rib * 0.75 + 0.05) * band * smoothstep(0.0, 0.25, fade) * smoothstep(0.5, 1.2, r * meters);
		col = mix(c, vec3(1.0), rib * 0.25);
	} else if (k == 6) {   // Kidlat: a ring and the branches the bolt burns into the ground
		float ring = exp(-sq((r - min(1.0, t * 4.0) * 0.96) * meters / 0.12));
		float s = a + (fx_fbm(p * 7.0 + seed) - 0.5) * 2.2;
		float br = pow(abs(cos(s * 3.5)), 60.0) * (1.0 - r) + exp(-r * 9.0) * 0.5;
		al = max(ring, min(br * 1.4, 1.0)) * fade;
		col = mix(c, vec3(1.0), br * 0.5 * fade);
	} else {   // scorch: charred ground whose cracks cool from hot to black
		float n = fx_fbm(p * meters * 1.6 + seed);
		float e = exp(-crack(p * meters * 1.1 + seed) * 12.0);
		float heat = max(0.0, 1.0 - t * 1.7);
		col = vec3(0.05, 0.04, 0.035) + c * e * heat * 1.1;
		al = (1.0 - smoothstep(0.45 + n * 0.4, 0.6 + n * 0.4, r)) * 0.85 * (1.0 - smoothstep(0.5, 1.0, t));
	}
	ALBEDO = col;
	ALPHA = clamp(al, 0.0, 1.0);
}
