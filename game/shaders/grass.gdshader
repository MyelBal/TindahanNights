shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled;

// Wind-blown voxel grass. Instance color = ground color (sRGB). Blade mesh height is 0..1 in VERTEX.y
// before the instance transform scales it.

uniform float wind_strength = 0.12;
uniform float wind_speed = 1.4;
uniform vec2 wind_dir = vec2(0.8, 0.35);
uniform vec4 players[4];
uniform float bend_radius = 1.1;
uniform float tip_light = 1.18;
uniform float base_dark = 0.8;

// Graphics level 0..3 (GfxGlobals): Smooth (0) skips wind and bending past 15 m from the camera and the
// backlight / AO tricks, which is most of the grass cost on integrated graphics.
global uniform int gfx_level;
// The final boss's rot (see voxel_body.gdshaderinc): blades inside it wilt and go dead brown.
global uniform vec3 rot_origin;
global uniform float rot_radius;

varying float h;
varying vec3 base;
varying float rot;

void vertex() {
	h = clamp(UV.y, 0.0, 1.0);
	base = pow(COLOR.rgb, vec3(2.2));   // once per vertex (the color is the same on a whole blade), not per pixel
	float near = 1.0;
	if (gfx_level == 0) {
		near = 1.0 - smoothstep(12.0, 15.0, distance(VERTEX, INV_VIEW_MATRIX[3].xyz));
	}
	if (near > 0.0) {
		vec2 w = normalize(wind_dir);
		float phase = dot(VERTEX.xz, w) * 0.45 - TIME * wind_speed;
		float gust = sin(phase) * 0.6 + sin(phase * 2.3 + VERTEX.x * 0.7) * 0.25 + 0.35;
		float bend = h * h;
		VERTEX.xz += w * gust * wind_strength * bend * near;
		for (int i = 0; i < 4; i++) {
			if (players[i].w > 0.5) {
				vec2 d = VERTEX.xz - players[i].xz;
				float dist = length(d);
				float push = 1.0 - smoothstep(0.0, bend_radius, dist);
				VERTEX.xz += normalize(d + vec2(0.0001)) * push * 0.32 * bend * near;
				VERTEX.y -= push * 0.14 * h * near;
			}
		}
	}
	rot = 0.0;
	if (rot_radius > 0.0) {
		float d = distance(VERTEX.xz, rot_origin.xz) + sin(VERTEX.x * 0.37) * sin(VERTEX.z * 0.29) * 3.0;
		rot = clamp((rot_radius - d) / 6.0, 0.0, 1.0);
		VERTEX.y -= rot * h * h * 0.18;           // wilted: the tips sag
		VERTEX.xz += vec2(0.7, 0.4) * rot * h * h * 0.12;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(base, vec3(0.075, 0.05, 0.035), rot * 0.85) * mix(base_dark, tip_light, h);
	ROUGHNESS = 0.85;
	if (gfx_level > 0) {
		BACKLIGHT = vec3(0.25, 0.35, 0.1) * h;
		AO = mix(0.55, 1.0, h);
		AO_LIGHT_AFFECT = 0.6;
	}
}
