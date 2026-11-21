shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Voxel world material: vertex colors (sRGB, AO already baked in) plus a dithered
// see-through hole wherever geometry sits between the camera and a player.

uniform vec4 targets[2];          // xy = player screen UV, z = player view depth, w = hide strength 0..1
uniform float hole_radius = 0.13;  // in screen heights
uniform float min_world_y = 1.6;   // never cut the ground or low props
instance uniform float flash = 0.0; // hit flash for creatures and players (0..1)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	ALBEDO = mix(pow(COLOR.rgb, vec3(2.2)), vec3(1.0), flash);
	ROUGHNESS = 0.9;
	if (world_pos.y > min_world_y) {
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		float depth = -VERTEX.z;
		for (int i = 0; i < 2; i++) {
			if (targets[i].w > 0.01 && depth < targets[i].z - 0.8) {
				vec2 d = (SCREEN_UV - targets[i].xy) * vec2(aspect, 1.0);
				float r = hole_radius * targets[i].w;
				float fade = 1.0 - smoothstep(r * 0.75, r, length(d));
				if (fade > bayer4(FRAGCOORD.xy)) {
					discard;
				}
			}
		}
	}
}
