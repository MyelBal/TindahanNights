shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

// The next night's creature path (LanePaths): warm light pulsing along it toward the store. UV.x is how far
// along the path's own stretch the cell is (0 at the town, 1 out in the hills), so the pulses run toward 0.

void fragment() {
	float wave = 0.5 + 0.5 * sin(TIME * 3.0 + UV.x * 40.0);
	ALBEDO = vec3(1.0, 0.35, 0.2);
	// Dimmer than a real path, and broken into dashes, so nobody mistakes it for one.
	float dash = step(0.5, fract(UV.x * 24.0 - TIME * 0.6));
	ALPHA = (0.05 + 0.2 * wave * wave) * (0.35 + 0.65 * dash);
}
