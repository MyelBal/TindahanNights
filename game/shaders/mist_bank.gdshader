shader_type spatial;
// A bank of mist round a creature path's origin (LanePaths, FogRules): a camera-facing card of soft, slowly
// drifting cloud. `amount` (0..1) is the mist level; each card has its own `seed` (instance uniform) so the
// banks do not drift in step. The card fades where it meets the ground and the hills (depth), so it never
// shows a hard edge.
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/fx_noise.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tint : source_color = vec3(0.42, 0.46, 0.62);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
instance uniform float seed = 0.0;

varying float v_fade;

void vertex() {
	// Face the camera fully: the night camera looks steeply down, and an upright card would show edge-on.
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 world = MODEL_MATRIX[3].xyz + right * VERTEX.x * scale.x + up * VERTEX.y * scale.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	// Close to the camera a bank would fill the screen: it thins out instead.
	v_fade = smoothstep(4.0, 14.0, distance(world, CAMERA_POSITION_WORLD));
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float t = TIME * 0.035;
	vec2 p = UV * vec2(2.2, 1.4) + vec2(seed * 3.1 + t, seed * 1.7 - t * 0.6);
	float cloud = fx_fbm(p) * 1.45 - 0.08;
	// Soft round edge, heavier toward the bottom of the card.
	float edge = 1.0 - smoothstep(0.35, 1.0, length(uv * vec2(1.0, 1.15)));
	float low = mix(1.0, 0.55, smoothstep(-0.6, 1.0, -uv.y));
	// Soft where it meets the scene behind it.
	float scene = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 sp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float soft = clamp((-sp.z / sp.w + VERTEX.z) / 1.5, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = clamp(cloud, 0.0, 1.0) * edge * low * soft * v_fade * pow(amount, 0.8);
}
