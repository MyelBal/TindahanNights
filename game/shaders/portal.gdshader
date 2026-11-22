shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Swirling portal disc: spiral arms that rotate inward, pink to cyan, glowing rim.
uniform vec4 color_a : source_color = vec4(1.0, 0.36, 0.6, 1.0);
uniform vec4 color_b : source_color = vec4(0.3, 0.95, 1.0, 1.0);
uniform float speed = 1.6;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float spiral = sin(a * 4.0 + r * 10.0 - TIME * speed * 3.0) * 0.5 + 0.5;
	float core = smoothstep(0.55, 0.0, r);
	float rim = smoothstep(0.78, 0.98, r) * (1.0 - smoothstep(0.98, 1.0, r));
	vec3 col = mix(color_a.rgb, color_b.rgb, spiral * (1.0 - r));
	float alpha = clamp(spiral * 0.55 * (1.0 - r * 0.7) + core * 0.6 + rim * 1.2, 0.0, 1.0);
	ALBEDO = col * (1.2 + core * 2.0 + rim * 2.5);
	ALPHA = alpha;
}
