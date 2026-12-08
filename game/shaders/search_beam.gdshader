shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// A searchlight's shaft: brightest down its middle, gone at its silhouette (so there is no hard
// edge), strongest near the lamp and dying out toward the far end (so the cut end shows no disc).
uniform vec4 tint : source_color = vec4(0.55, 0.62, 0.85, 1.0);
uniform float strength = 0.26;
uniform float level = 1.0;          // 0..1, the scene dims the beams with this
uniform float height = 60.0;        // the cone mesh's length, to turn local Y into 0 (lamp) .. 1 (far end)
uniform float near_fade_start = 2.0;
uniform float near_fade_end = 12.0;
varying float along;

void vertex() {
	along = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));   // 1 down the middle, 0 at the silhouette
	float edge = pow(face, 2.2);
	float lamp = smoothstep(0.0, 0.1, along);
	float tail = 1.0 - smoothstep(0.25, 0.95, along);
	float near = smoothstep(near_fade_start, near_fade_end, length(VERTEX));
	ALBEDO = tint.rgb;
	ALPHA = strength * level * edge * lamp * tail * near;
}
