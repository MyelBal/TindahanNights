shader_type spatial;
// A skill's round icon over a tower, always facing the camera. `cd` darkens a clockwise sweep from the top
// (the share of the cooldown still to wait); `glow` brightens it for a moment when the skill fires.
// One material per icon picture; cd and glow are per instance, so every tower shares it.
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, blend_mix;

uniform sampler2D icon : source_color, filter_linear;
instance uniform float cd = 0.0;
instance uniform float glow = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(icon, UV);
	vec2 d = UV - 0.5;
	float a = fract(atan(d.x, -d.y) / 6.2831853 + 1.0);   // 0 at the top, growing clockwise
	if (a < cd) {
		c.rgb = mix(c.rgb, vec3(0.04, 0.03, 0.07), 0.72);
	}
	c.rgb += glow * vec3(1.0, 0.9, 0.6) * c.a;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
