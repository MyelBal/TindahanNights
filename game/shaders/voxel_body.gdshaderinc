// Shared by voxel.gdshader (full lighting) and voxel_lite.gdshader (Smooth: Lambert diffuse, no specular).
// Only the render_mode differs between the two; everything below is the one body. voxel_flash.gdshader and
// voxel_lite_flash.gdshader are the same two with FLASH defined (see VoxelMesher.SHADER_FULL_FLASH).

// Voxel world material: vertex colors (sRGB, AO already baked in) plus a dithered
// see-through hole wherever geometry sits between the camera and a player.

uniform vec4 targets[2];          // xy = player screen UV, z = player view depth, w = hide strength 0..1
uniform float hole_radius = 0.13;  // in screen heights
uniform float min_world_y = 1.6;   // never cut the ground or low props
#ifdef FLASH
instance uniform float flash = 0.0; // hit flash for creatures, the couple and houses (0..1): voxel_flash, voxel_lite_flash
#endif

// Graphics level 0..3 (GfxGlobals). Smooth (0): a polynomial sRGB-to-linear instead of pow, and a hard-edged
// see-through hole instead of the dithered one (no Bayer math per pixel). Medium and up are unchanged.
global uniform int gfx_level;

// The final boss's rot (FinalBossRules): everything within rot_radius of rot_origin (his cave) withers to a
// dead grey-brown, a smouldering red seam at its front. Only the town's own material sets rot_ok (World), so
// creatures, towers and players never rot. rot_radius 0 (every other night) costs one branch.
global uniform vec3 rot_origin;
global uniform float rot_radius;
uniform float rot_ok = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The 4x4 Bayer matrix (0, 8, 2, 10 / 12, 4, 14, 6 / 3, 11, 1, 9 / 15, 7, 13, 5) from bit math, not an
// array rebuilt for every pixel: the same values, less per-pixel work.
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int xy = x ^ y;
	int idx = (xy & 1) * 8 + (y & 1) * 4 + ((xy >> 1) & 1) * 2 + ((y >> 1) & 1);
	return (float(idx) + 0.5) / 16.0;
}

void fragment() {
	vec3 lin;
	if (gfx_level == 0) {
		lin = COLOR.rgb * (COLOR.rgb * (COLOR.rgb * 0.305306 + 0.682171) + 0.012523);   // sRGB to linear within 1 percent
	} else {
		lin = pow(COLOR.rgb, vec3(2.2));
	}
#ifdef FLASH
	ALBEDO = mix(lin, vec3(1.0), flash);
#else
	ALBEDO = lin;
#endif
	ROUGHNESS = 0.9;
	if (rot_radius > 0.0 && rot_ok > 0.0) {
		// A ragged front: the distance wobbles a few metres so it creeps in fingers, not a perfect circle.
		float d = distance(world_pos.xz, rot_origin.xz) + sin(world_pos.x * 0.37) * sin(world_pos.z * 0.29) * 3.0;
		float k = clamp((rot_radius - d) / 6.0, 0.0, 1.0);
		if (k > 0.0) {
			float lum = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
			ALBEDO = mix(ALBEDO, vec3(lum * 0.95 + 0.03, lum * 0.66 + 0.008, lum * 0.62 + 0.008), k);
			EMISSION = vec3(0.55, 0.06, 0.02) * k * (1.0 - k) * 2.4;
		}
	}
	if (world_pos.y > min_world_y) {
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		float depth = -VERTEX.z;
		for (int i = 0; i < 2; i++) {
			if (targets[i].w > 0.01 && depth < targets[i].z - 0.8) {
				vec2 d = (SCREEN_UV - targets[i].xy) * vec2(aspect, 1.0);
				float r = hole_radius * targets[i].w;
				float fade = 1.0 - smoothstep(r * 0.75, r, length(d));
				if (fade > (gfx_level == 0 ? 0.5 : bayer4(FRAGCOORD.xy))) {
					discard;
				}
			}
		}
	}
}
