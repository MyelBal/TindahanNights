// Value noise for the effect shaders, after GLSL Studies (MIT, Gokay Aydogan; res://licenses/glsl-studies.txt).
// The hash is done on integers: the studies' float hash magnified the rounding of its input, and two neighboring
// cells could disagree about the corner they share, which drew hard straight edges through the noise.

float fx_hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 0xffffu) / 65535.0;
}

float fx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_hash(i), fx_hash(i + vec2(1.0, 0.0)), u.x),
		mix(fx_hash(i + vec2(0.0, 1.0)), fx_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fx_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * fx_noise(p);
		p = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 2.03 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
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
