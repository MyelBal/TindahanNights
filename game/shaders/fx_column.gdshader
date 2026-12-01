shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Sitan's blink: a column of smoke that twists up and tears away (an open cylinder, UV.y 0 at the top).
#include "res://shaders/fx_noise.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;
instance uniform float seed = 0.0;

void fragment() {
	float h = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);   // a CylinderMesh's side uses the top half of the texture
	float a = UV.x * TAU + h * 4.0 - t * 5.0;
	vec2 w = vec2(cos(a), sin(a)) * 1.6;
	float n = fx_fbm(w + vec2(seed, h * 4.0 - t * 3.0));
	float n2 = fx_noise(w * 2.2 + vec2(h * 9.0 - t * 6.0, seed));
	float tear = smoothstep(t * 0.9, t * 0.9 + 0.35, n + (1.0 - h) * 0.25);
	ALBEDO = mix(vec3(0.05, 0.02, 0.08), tint.rgb, smoothstep(0.35, 0.8, n)) + tint.rgb * n2 * n2 * n2 * 0.8;
	float rim = smoothstep(0.0, 0.55, abs(dot(NORMAL, VIEW)));   // soft sides instead of a pipe's hard edge
	ALPHA = clamp(rim * tear * (0.35 + n * 0.6) * (1.0 - smoothstep(0.55, 1.0, h)) * smoothstep(0.0, 0.06, h) * (1.0 - t * t), 0.0, 1.0);
}
