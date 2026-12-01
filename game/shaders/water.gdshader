shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never;

// River, lake and paddy water: small travelling ripples that bend the light, and bright glints on the crests.
// The ripple function is adapted from GLSL Studies liquids/15 "river riffle over cobbles" (MIT, see
// res://licenses/glsl-studies.txt). It runs on world x and z, so it is seamless over every water mesh.
#include "res://shaders/fx_noise.gdshaderinc"

uniform vec4 water : source_color = vec4(0.25, 0.55, 0.72, 0.7);
uniform vec4 glow : source_color = vec4(0.11, 0.30, 0.42, 1.0);
uniform float ripple = 1.0;   // 1 = flowing river, less = calmer
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float height(vec2 p) {
	float flow = p.y + TIME * 0.55;
	return 0.016 * sin(flow * 2.6 + 3.2 * fx_noise(p * vec2(0.6, 0.4) + TIME * 0.12))
		+ 0.010 * sin(flow * 4.3 + p.x * 1.9 + 1.3 * sin(1.1 * p.x))
		+ 0.030 * fx_noise(p * 1.7 + vec2(TIME * 0.25, TIME * 0.4));
}

void fragment() {
	vec2 p = world_pos.xz;
	// Far away a ripple is smaller than a pixel and would shimmer: fade it out.
	float near = 1.0 - smoothstep(18.0, 70.0, -VERTEX.z);
	float e = 0.06;
	float h = height(p);
	vec2 slope = vec2(height(p + vec2(e, 0.0)) - h, height(p + vec2(0.0, e)) - h) / e * ripple * near;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (up.y > 0.5) {   // the voxel meshes also have sides: only the surface ripples
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float glint = smoothstep(0.030, 0.046, h) * ripple * near;
	ALBEDO = mix(water.rgb, water.rgb * 1.35 + 0.04, glint);
	EMISSION = glow.rgb * 0.3 + vec3(0.5, 0.7, 0.8) * glint * 0.12;
	ROUGHNESS = 0.06;
	METALLIC = 0.25;
	ALPHA = clamp(water.a + fres * 0.25 + glint * 0.1, 0.0, 1.0);
}
