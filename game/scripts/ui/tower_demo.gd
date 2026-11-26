class_name TowerDemo
extends Node3D
## The armory's live diorama (its own world in a SubViewport): a night lane from a cave mouth to a little
## store, creatures walking it, and one REAL Tower in its stage mode (Tower.stage = this). The tower runs its
## own targeting on these creatures and every shot, beam, vehicle, jet, tanod, fence and coal ring is the
## game's own code (user: "make sure that their bullets and projectiles are on same effects as in their
## in-game ... as if im seeing them ingame"). Nothing here touches the game's state or the network.

const LANE_Z := 2.2
const TOWER_POS := Vector3(0, 0, -0.6)
const GROUND := ["walker", "runner", "walker", "brute"]
const SPACING := 3.2       # m between creatures as they walk in

var type := "turret"
var level := 1
var branch := "a"

var _tower: Tower
var _act: Node3D           # the tower and everything it spawns: freed whole when the tower changes
var _creatures: Array[DemoCreature] = []
var _half := 8.0           # the lane runs from -_half (the cave) to +_half (the store)
var _cam: Camera3D
var _cam_dist := 11.0
var _t := 0.0


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("141026")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("7f78b0")
	e.ambient_light_energy = 0.8
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color("1d1736")
	e.fog_density = 0.006
	env.environment = e
	add_child(env)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, -30, 0)
	moon.light_energy = 0.9
	moon.light_color = Color("c9d2ff")
	moon.shadow_enabled = true
	add_child(moon)
	StaffDemo.tune_light(e, moon)
	_scenery()
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	show_tower(type, level, branch)


## The stage around the lane: grass, the dirt lane with its arrows, a cave mouth where the creatures come
## from, a little sari-sari store front they walk to, and two warm lamp posts.
func _scenery() -> void:
	_box(self, Vector3(0, -0.15, 0), Vector3(44, 0.3, 26), Color("2f5a2a"))
	_box(self, Vector3(0, 0.005, LANE_Z), Vector3(30, 0.02, 1.8), Color("7a5c3c"))
	for i in 13:
		_box(self, Vector3(-12.0 + i * 2.0, 0.02, LANE_Z), Vector3(0.36, 0.02, 0.14), Color("b8976a"))
	for i in 24:   # tufts and stones scattered off the lane (fixed pattern, not random each time)
		var x := -14.0 + fmod(i * 7.31, 28.0)
		var z := -9.0 + fmod(i * 5.17, 7.0) if i % 2 == 0 else LANE_Z + 1.6 + fmod(i * 3.7, 6.0)
		_box(self, Vector3(x, 0.08, z), Vector3(0.3, 0.16 + 0.1 * (i % 3), 0.3), Color("3d7234") if i % 3 else Color("6d6a64"))
	for side in [-1.0, 1.0]:
		var post := _box(self, Vector3(side * 5.5, 1.2, LANE_Z - 1.4), Vector3(0.14, 2.4, 0.14), Color("3a3442"))
		_box(post, Vector3(0, 1.25, 0), Vector3(0.36, 0.22, 0.36), Color("ffe2a8"))
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffd9a0")
		lamp.light_energy = 1.6
		lamp.omni_range = 6.5
		lamp.position = Vector3(0, 1.1, 0)
		post.add_child(lamp)


var _cave: Node3D
var _store: Node3D


## Cave and store sit at the lane's ends, which move with the tower's reach (_half).
func _ends() -> void:
	if _cave:
		_cave.queue_free()
		_store.queue_free()
	_cave = Node3D.new()
	add_child(_cave)
	_cave.position = Vector3(-_half - 1.6, 0, LANE_Z)
	_box(_cave, Vector3(0, 1.3, 0), Vector3(1.6, 2.6, 3.6), Color("4a4350"))
	_box(_cave, Vector3(0.35, 0.95, 0), Vector3(1.0, 1.9, 1.7), Color("07060a"))   # the dark mouth
	var glow := OmniLight3D.new()
	glow.light_color = Color("9a6bff")
	glow.light_energy = 1.2
	glow.omni_range = 4.0
	glow.position = Vector3(1.0, 1.0, 0)
	_cave.add_child(glow)
	_store = Node3D.new()
	add_child(_store)
	_store.position = Vector3(_half + 1.8, 0, LANE_Z)
	_box(_store, Vector3(0, 1.1, 0), Vector3(1.6, 2.2, 3.2), Color("e9dcc0"))
	_box(_store, Vector3(-0.85, 1.5, 0), Vector3(0.06, 0.8, 2.0), Color("2b1d2e"))          # the window
	_box(_store, Vector3(-1.0, 2.05, 0), Vector3(0.6, 0.08, 3.4), Color("c7362f"))          # the awning
	_box(_store, Vector3(-0.82, 2.45, 0), Vector3(0.06, 0.4, 2.6), Color("c7362f"))         # the sign
	var warm := OmniLight3D.new()
	warm.light_color = Color("ffcf8a")
	warm.light_energy = 1.4
	warm.omni_range = 4.5
	warm.position = Vector3(-1.4, 1.6, 0)
	_store.add_child(warm)


## Show a tower at a level (and branch from level 3). Unchanged: nothing happens (a rebuild would restart its
## fire cooldown, so a busy day never let it shoot).
func show_tower(t: String, lv: int, br := "a") -> void:
	if _tower and t == type and lv == level and br == branch:
		return
	type = t
	level = lv
	branch = br
	if not is_inside_tree():
		return
	if _act:
		_act.queue_free()
	var reach := float(TowerRules.stats(t, lv, br).get("range", 6.0))
	var half := clampf(reach + 3.0, 7.0, 13.0)
	if half != _half or _cave == null:
		_half = half
		_ends()
	_cam_dist = _half * 1.5 + 4.0
	_act = Node3D.new()
	_act.name = "Act"
	add_child(_act)
	_tower = Tower.new()
	_tower.stage = self
	_tower.position = TOWER_POS
	_act.add_child(_tower)
	_tower.setup(-1, t, lv, br)
	_cast(TowerRules.hits_air(t) or t == "parol")


## The creatures for this tower: the ground ones, plus a flyer for towers that deal with flyers.
func _cast(with_flyer: bool) -> void:
	for c in _creatures:
		c.queue_free()
	_creatures.clear()
	var kinds: Array = GROUND.duplicate()
	if with_flyer:
		kinds.insert(1, "flyer")
	for i in kinds.size():
		var c := DemoCreature.new()
		c.setup(kinds[i], LANE_Z, -_half, _half)
		add_child(c)
		c.place(-_half - i * SPACING)
		_creatures.append(c)


func _process(delta: float) -> void:
	_t += delta
	# The camera sways a little around the scene, far enough out to see the whole reach.
	var a := sin(_t * 0.22) * 0.35
	_cam.position = Vector3(sin(a) * _cam_dist, _cam_dist * 0.55, LANE_Z * 0.5 + cos(a) * _cam_dist)
	_cam.look_at(Vector3(0, 0.4, LANE_Z * 0.5))


# --- The stage interface Tower uses (Tower.stage) ------------------------------------------------------

## Where the tower's effects, vehicles, jets, tanods and fence go: freed with the tower.
func fx_root() -> Node3D:
	return _act


## The creatures standing: what Tower._enemies() returns in the game.
func creatures() -> Array:
	var out := []
	for c in _creatures:
		if c.visible and not c.health.is_dead():
			out.append(c)
	return out


## Tower._pick_snap: the same target choice as the game (TowerRules.pick_target_arrays) over creatures().
func pick(ground: Vector3, range_m: float, mode: String, air_ok: bool, taken: Dictionary) -> int:
	var cs := creatures()
	var pos := PackedVector3Array()
	var prog := PackedFloat64Array()
	var hp := PackedFloat64Array()
	var air := PackedByteArray()
	for c in cs:
		pos.append(c.global_position)
		prog.append(c.progress)
		hp.append(float(c.health.hp))
		air.append(1 if c.flyer else 0)
	return TowerRules.pick_target_arrays(pos, prog, hp, air, ground, range_m, mode, air_ok, taken)


## The garage hatch: on the lane by the store, like the game's in front of the store.
func hatch_pos() -> Vector3:
	return Vector3(_half - 1.2, 0, LANE_Z)


## A vehicle's sortie: up out of the hatch, then down the lane against the creatures to the cave.
func sortie_route() -> PackedVector3Array:
	return PackedVector3Array([hatch_pos(), Vector3(-_half - 1.0, 0, LANE_Z)])


## RamRules.rally for this stage: the lane point nearest `at` within `reach`, facing the cave.
func rally(at: Vector3, reach: float) -> Dictionary:
	var p := Vector3(clampf(at.x, -_half, _half), 0, LANE_Z)
	if Vector2(p.x - at.x, p.z - at.z).length() > reach:
		return {"pos": Vector3.INF, "dir": Vector3.LEFT}
	return {"pos": p, "dir": Vector3.LEFT}


static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
