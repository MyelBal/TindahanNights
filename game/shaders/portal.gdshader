shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// A rift: two layers of spiral ribbons at different depths around a dark starry core, with a hot rim. Adapted
// from GLSL Studies vfx_palette/10 "arcane portal rift vortex" (MIT, see res://licenses/glsl-studies.txt): its
// raymarched room, runes and sparks are left out and the vortex is drawn on the portal's own quad.
#include "res://shaders/fx_noise.gdshaderinc"

uniform vec4 color_a : source_color = vec4(1.0, 0.36, 0.6, 1.0);
uniform vec4 color_b : source_color = vec4(0.3, 0.95, 1.0, 1.0);
uniform float speed = 1.6;

vec3 layer(vec2 q, float phase, float depth) {
	float r = length(q);
	float a = atan(q.y, q.x);
	float lr = log(max(r, 0.035));
	float s1 = a + (5.4 + depth * 1.1) * lr - phase + depth * 1.4;
	float s2 = a + (3.7 + depth * 0.7) * lr - phase * 0.5 - depth * 0.9;
	// The noise is read on a circle (cos, sin), so there is no seam where the angle wraps.
	float n1 = fx_fbm(vec2(cos(s1), sin(s1)) * (1.85 + r * 1.4) + vec2(r * 2.8, depth * 3.1));
	float n2 = fx_fbm(vec2(cos(s2), sin(s2)) * (2.6 + r * 1.8) - vec2(r * 2.2, depth * 1.7));
	// Where a ribbon gets thinner than a pixel (near the core, or far away) it would shimmer: fade to its average.
	float w = fwidth(lr) * (5.4 + depth * 1.1);
	float rib1 = mix(pow(0.5 + 0.5 * sin(s1 * 3.0 + n1 * 4.2), 4.5), 0.26, smoothstep(0.25, 0.8, w * 3.0));
	float rib2 = mix(pow(0.5 + 0.5 * sin(s2 * 5.0 + n2 * 3.4), 6.0), 0.23, smoothstep(0.25, 0.8, w * 3.5));
	float strand = mix(pow(0.5 + 0.5 * sin(s1 * 9.0 + n1 * 5.5), 9.0), 0.0, smoothstep(0.25, 0.8, w * 9.0));
	float ring = (1.0 - smoothstep(0.84, 1.0, r)) * smoothstep(0.26, 0.62, r);
	vec3 col = color_a.rgb * (0.35 * n1 + 0.75 * rib1) * smoothstep(0.15, 0.72, r);
	col += color_b.rgb * (rib1 * 0.35 + rib2 * 0.9) * ring;
	return col + mix(color_b.rgb, vec3(1.0), 0.6) * strand * ring * 0.8;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float phase = TIME * speed;
	// The back layer slides with the view direction, so the rift has depth.
	vec3 view_t = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(abs(dot(VIEW, NORMAL)), 0.3)));
	vec3 col = vec3(0.012, 0.008, 0.035) + layer(q, phase, 0.0) * 0.7;
	col += layer((q - vec2(view_t.x, -view_t.y) / view_t.z * 0.16) * 1.06, phase, 1.0) * 0.35;
	// Stars in the core.
	vec2 su = q * 16.0;
	vec2 cell = floor(su);
	float h = fx_hash(cell + vec2(19.3, 47.1));
	float star = (1.0 - smoothstep(0.01, 0.13, length(fract(su) - 0.5))) * step(0.84, h);
	col += vec3(0.9, 0.97, 1.0) * star * (0.5 + 0.5 * sin(TIME * 2.0 + h * 40.0)) * (1.0 - smoothstep(0.16, 0.62, r));
	float d = 0.93 - r;
	float pulse = 0.88 + 0.12 * sin(atan(q.y, q.x) * 4.0 - phase);
	float rim = exp(-d * d * 1400.0) + 0.5 * exp(-(d - 0.07) * (d - 0.07) * 9000.0);
	col += (mix(color_a.rgb, vec3(1.0, 0.95, 0.9), 0.55) * rim * 1.9 + color_a.rgb * exp(-abs(d) * 11.0) * 0.6) * pulse;
	ALBEDO = col;
	ALPHA = 1.0 - smoothstep(0.95, 1.0, r);
}
