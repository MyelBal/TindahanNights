class_name GrassStreamer
extends Node3D
## The town's swaying grass blades out on the mainland too (hills, bamboo, palm country), streamed around
## the player: CELL x CELL m patches are built on a worker thread (the terrain math) and only handed to the
## renderer on the main thread, one patch at a time, nearest first. Within NEAR they are full density; out to
## RADIUS (as far as the camera's grass fade reaches) a lighter density, upgraded to full as you come
## close; patches beyond KEEP are freed. Each patch is a GrassField chunk: culled against the view on its own
## and faded with camera distance, so turning fast or walking never shows a patch popping in.

const CELL := 8.0
const NEAR := 22.0
const RADIUS := 46.0
const KEEP := RADIUS + 8.0
const FAR_DENSITY := 0.45      # share of the full density past NEAR
const V := 0.5                 # the outskirts voxel size (Outskirts.V)
const DENSITY := 0.6           # share of 0.25 m spots with blades
const BLADES := 2
const GREEN := ["hills", "bamboo", "palms"]

## Live settings, set from the graphics level (set_quality). They start at the consts above.
var _radius := RADIUS
var _near_m := NEAR
var _keep := KEEP
var _density := 1.0            # multiplies DENSITY for every patch built from now on
var _gen := 0                  # bumped by set_quality; a patch finished from an older generation is discarded
var _task_gen := 0

var _cells := {}               # Vector2i -> {"node": MultiMeshInstance3D or null (no grass there), "full": bool}
var _task := -1
var _task_key := Vector2i.ZERO
var _task_full := true
var _task_out := PackedFloat32Array()


## Graphics level: `density` scales DENSITY (1.0 = full) and `radius` replaces RADIUS (NEAR can't exceed it,
## KEEP is 8 m beyond it). A change frees every built patch and the nearest ones rebuild first at the new
## settings, as usual; the same values again do nothing.
func set_quality(density: float, radius: float) -> void:
	if is_equal_approx(density, _density) and is_equal_approx(radius, _radius):
		return
	_density = density
	_radius = radius
	_near_m = minf(NEAR, radius)
	_keep = radius + 8.0
	_gen += 1
	for key: Vector2i in _cells.keys():
		var n = _cells[key].get("node")
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_cells.clear()


func _ready() -> void:
	name = "GrassStreamer"
	# Warm the static noise and lanes on the main thread before any worker reads them.
	TerrainRules.height(30.0, 30.0)
	TerrainRules.grass_color(30.0, 30.0)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Call every frame with the positions grass should surround (the local player).
func update(focus: PackedVector3Array) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _task_gen != _gen:
			return   # built at settings that have since changed: drop it, the patch is rebuilt next
		var old: Dictionary = _cells.get(_task_key, {})
		if old.get("node") != null and is_instance_valid(old.node):
			(old.node as Node).queue_free()   # a light patch replaced by the full one
		var mi: MultiMeshInstance3D = null
		if not _task_out.is_empty():
			mi = GrassField.make_instance(_task_out)
			add_child(mi)
		_cells[_task_key] = {"node": mi, "full": _task_full}
		if mi != null:
			if OS.get_cmdline_user_args().has("--log"):
				print("GRASS cell %s: %d blades, %d cells kept" % [_task_key, _task_out.size() / 16, _cells.size()])
	if focus.is_empty():
		return
	for key: Vector2i in _cells.keys():
		if not _near(key, focus, _keep):
			var n = _cells[key].get("node")
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
			_cells.erase(key)
	# The nearest patch that is missing, or light but now within NEAR.
	var best := Vector2i.ZERO
	var bd := INF
	var best_full := true
	var r := int(ceil(_radius / CELL))
	for f in focus:
		var fc := Vector2i(floori(f.x / CELL), floori(f.z / CELL))
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var key := fc + Vector2i(dx, dz)
				var d := _center(key).distance_to(Vector2(f.x, f.z))
				if d >= _radius or d >= bd:
					continue
				var want_full := d < _near_m
				if _cells.has(key) and (bool(_cells[key].full) or not want_full):
					continue
				bd = d
				best = key
				best_full = want_full
	if bd < INF:
		_task_key = best
		_task_full = best_full
		_task_gen = _gen
		_task = WorkerThreadPool.add_task(_job.bind(best, best_full), false, "grass cell")


func _job(key: Vector2i, full: bool) -> void:
	var d := cell_points(key, DENSITY * _density if full else DENSITY * _density * FAR_DENSITY)
	_task_out = GrassField.buffer(d.points, d.colors, BLADES, hash(key)) if not (d.points as PackedVector3Array).is_empty() else PackedFloat32Array()


## Patches built so far (for tests and the log).
func cell_count() -> int:
	return _cells.size()


static func _center(key: Vector2i) -> Vector2:
	return Vector2((key.x + 0.5) * CELL, (key.y + 0.5) * CELL)


static func _near(key: Vector2i, focus: PackedVector3Array, dist: float) -> bool:
	for f in focus:
		if _center(key).distance_to(Vector2(f.x, f.z)) < dist:
			return true
	return false


## Blade spots in one patch: green mainland ground only (not the town, lake, river, banks, paddies or
## trails, not the sandy specks of palm country), on top of the terrain voxels, colored like the ground.
static func cell_points(key: Vector2i, density := DENSITY) -> Dictionary:
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + 99
	var n := int(CELL / V)
	for ix in n:
		for iz in n:
			var x := key.x * CELL + (ix + 0.5) * V
			var z := key.y * CELL + (iz + 0.5) * V
			if not TerrainRules.in_ring(x, z) or TerrainRules.in_lake(x, z):
				continue
			var b := TerrainRules.biome(x, z)
			if not (b in GREEN) or TerrainRules.on_trail(x, z):
				continue
			var vx := floori(x / V)
			var vz := floori(z / V)
			if b == "palms" and absi(hash(Vector2i(vx / 3, vz / 3))) % 7 == 0:
				continue   # a sandy speck
			var y := roundf(TerrainRules.height(x, z) / V) * V
			var col := Outskirts.ground_color(b, vx, vz, x, z)
			for sx in 2:
				for sz in 2:
					if rng.randf() < density:
						pts.append(Vector3(x - 0.125 + sx * 0.25, y, z - 0.125 + sz * 0.25))
						cols.append(col)
	return {"points": pts, "colors": cols}
