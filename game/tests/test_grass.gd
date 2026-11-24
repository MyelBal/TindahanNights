extends TestCase


func test_one_grass_palette_runs_across_the_town_edge() -> void:
	# Just inside and just outside the town's edge, away from any biome tint: plain palette colors.
	for z in [-2.0, 0.0, 3.0]:
		var inside := TerrainRules.grass_color(TerrainRules.TOWN_HALF - 0.1, z)
		var outside := TerrainRules.grass_color(TerrainRules.TOWN_HALF + 0.1, z)
		assert_true(TerrainRules.GRASS.has(inside) and TerrainRules.GRASS.has(outside), "the same palette both sides")
	var outskirts := Outskirts.ground_color("hills", 50, 10, 25.0, 5.0)
	assert_eq(outskirts, TerrainRules.grass_color(25.0, 5.0), "outskirts hills use it too")


func test_biome_tints_fade_in_smoothly() -> void:
	# Walking into the bamboo grove the green deepens step by step, no hard edge.
	var last := -1.0
	for d: float in [12.0, 8.0, 6.0, 4.0, 2.0, 0.0, -3.0]:
		var x: float = TerrainRules.BAMBOO.end.x + d
		var t := TerrainRules.biome_tint(x, -60.0).x
		assert_true(t >= last, "never less tinted as you walk in (%.2f m out: %.2f)" % [d, t])
		assert_true(t - last <= 0.51 or last < 0.0, "no jump")
		last = t
	assert_eq(last, 1.0, "fully tinted inside the grove")
	assert_eq(TerrainRules.biome_tint(TerrainRules.BAMBOO.end.x + 20.0, -60.0).x, 0.0, "none far away")
	assert_eq(TerrainRules.grass_color(-40.0, -60.0), TerrainRules.grass_color(-40.0, -60.0), "deterministic")


func test_streamed_grass_grows_only_on_green_ground() -> void:
	var some := 0
	for key in [Vector2i(4, 0), Vector2i(-5, -7), Vector2i(5, -8), Vector2i(0, 0), Vector2i(-6, 5)]:
		var d := GrassStreamer.cell_points(key)
		var pts: PackedVector3Array = d.points
		some += pts.size()
		for p in pts:
			# The terrain voxel the blade stands on (the mesher samples voxel centers).
			var cx := (floorf(p.x / GrassStreamer.V) + 0.5) * GrassStreamer.V
			var cz := (floorf(p.z / GrassStreamer.V) + 0.5) * GrassStreamer.V
			assert_true(TerrainRules.outside(cx, cz) > 0.0, "never in the town (it has its own grass)")
			assert_true(not TerrainRules.in_lake(cx, cz), "not in the lake")
			var b := TerrainRules.biome(cx, cz)
			assert_true(b in GrassStreamer.GREEN, "on green ground, not %s" % b)
			var top := roundf(TerrainRules.height(cx, cz) / GrassStreamer.V) * GrassStreamer.V
			assert_true(absf(p.y - top) < 0.01, "standing on the terrain voxels")
	assert_true(GrassStreamer.cell_points(Vector2i(0, 0)).points.is_empty(), "the town square: none")
	assert_true(some > 100, "plenty out on the hills (%d)" % some)


func test_grass_buffer_matches_the_blades() -> void:
	var pts := PackedVector3Array([Vector3(30, 0, 30), Vector3(30.25, 0, 30)])
	var cols := PackedColorArray([Color("5b8a3a"), Color("679644")])
	var buf := GrassField.buffer(pts, cols, 2, 5)
	assert_eq(buf.size(), 4 * 16, "16 floats per blade, 2 blades per spot")
	assert_true(absf(buf[3] - 30.0) < 0.2 and absf(buf[11] - 30.0) < 0.2, "origin near its spot")


func test_a_light_patch_is_a_subset_of_the_full_one() -> void:
	var key := Vector2i(4, 1)
	var full := GrassStreamer.cell_points(key, GrassStreamer.DENSITY)
	var light := GrassStreamer.cell_points(key, GrassStreamer.DENSITY * GrassStreamer.FAR_DENSITY)
	var fp: PackedVector3Array = full.points
	var lp: PackedVector3Array = light.points
	assert_true(lp.size() < fp.size() and lp.size() > 0, "lighter (%d of %d)" % [lp.size(), fp.size()])
	for p in lp:
		assert_true(fp.has(p), "every light spot is in the full patch")
	# A spot's blades do not depend on its neighbors: upgrading adds blades, none move.
	var one := GrassField.buffer(PackedVector3Array([lp[0]]), PackedColorArray([Color.GREEN]), 2, 9)
	var both := GrassField.buffer(PackedVector3Array([fp[0], lp[0]]) if fp[0] != lp[0] else PackedVector3Array([lp[0]]), PackedColorArray([Color.GREEN, Color.GREEN]), 2, 9)
	var off := 32 if fp[0] != lp[0] else 0
	for k in 12:
		assert_true(absf(one[k] - both[off + k]) < 0.0001, "same blade transform")
