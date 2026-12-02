shader_type spatial;
render_mode cull_back;

// A creature path's dirt rising out of the ground (LanePaths). UV.x: how far along the path's own stretch the
// cell is (0 at the town, 1 out in the hills); UV.y: a per-cell random. Cells behind `reveal` are up; the ones
// within `band` ahead of it are on their way (they overshoot a little, then settle); the rest wait under the
// ground, where the ground hides them.

uniform float reveal = 2.0;
uniform float band = 0.12;

void vertex() {
	float k = clamp((reveal - UV.x) / band, 0.0, 1.0);
	float up = 1.0 - pow(1.0 - k, 3.0);
	float pop = sin(k * 3.14159) * 0.07 * (0.5 + UV.y);
	VERTEX.y += (up - 1.0) * 0.45 + pop;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
