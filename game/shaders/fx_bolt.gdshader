shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

// Lightning and tracers, on ribbons: UV.y is 0..1 across; UV.x is metres along (lightning) or 0..1 from tail to
// head (tracer). A white-hot thread in a coloured sheath that crackles along its length.
#include "res://shaders/fx_noise.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float t = 0.0;      // 0 fresh .. 1 gone
instance uniform float kind = 0.0;   // 0 lightning, 1 tracer

void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float al;
	vec3 col;
	if (kind < 0.5) {
		float n = fx_noise(vec2(UV.x * 3.0 - TIME * 22.0, UV.y * 2.0));
		float core = exp(-d * d * 70.0);
		float sheath = exp(-d * d * 7.0) * (0.35 + 0.65 * n) * (1.0 - smoothstep(0.8, 1.0, d));
		col = mix(tint.rgb * 0.9, vec3(1.0, 0.98, 0.9), core * 0.8);
		al = min(sheath + core, 1.0);
	} else {
		float core = exp(-d * d * 16.0);
		col = mix(tint.rgb, vec3(1.0), core * 0.5 * UV.x) * 1.5;
		al = (core + exp(-d * d * 4.0) * 0.4) * smoothstep(0.0, 0.9, UV.x) * (1.0 - smoothstep(0.85, 1.0, d));
	}
	ALBEDO = col;
	ALPHA = clamp(al * (1.0 - t) * tint.a, 0.0, 1.0);
}
