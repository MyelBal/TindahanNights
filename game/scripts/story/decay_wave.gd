class_name DecayWave
extends Node3D
## Sitan's first entrance: a ring of decay grows from him over the whole town. Behind its front the world is ash and
## rust (decay_wave.gdshader and the finale's own rot), things shake loose and burn away, and the sky goes to the
## finale's nightmare. Looks only: no collision or path changes. It outlives the camera: what it took away stays away
## until the fight ends, then everything is given back.

const BORN := 0.6          # seconds into the wave before the ring leaves his feet
const SHAKE := 0.35
const FLY := 2.8           # seconds a loosened thing takes to rise and burn out
const PIECES := 40
const PIECES_SMOOTH := 14
const LAG := 3.0           # metres behind the front a thing lifts: in the glare itself it cannot be seen
const CALM := 0.12         # the nightmare's strength before the wave: the ordinary night it is about to take
const RESTORE_EVENTS := ["final_down", "dawn", "day_start", "memory_start", "capsule_open", "expedition_start"]
const RUBBLE := [Color("6a3a2a"), Color("3a322e"), Color("8a4a24"), Color("57514c")]

var _world: Node3D
var _scene: Node                   # FinalScene: it drives the sky and the rot once the wave lets go
var _origin := Vector3.ZERO
var _to_town := Vector3.BACK
var _side := Vector3.RIGHT
var _smooth := false
var _u := 0.0
var _own_clock := false            # true once the camera is gone
var _mat: ShaderMaterial
var _post: MeshInstance3D
var _flakes: Array[CPUParticles3D] = []
var _pieces: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _clumps: Array[ArrayMesh] = []   # one per rubble colour: a few torn planks merged, one draw per clump


## How far the front is from him at `u` seconds: slow enough to watch at first, then it takes the town.
static func radius(u: float) -> float:
	var t := maxf(0.0, u - BORN)
	return 8.5 * t + 1.4 * t * t


func setup(world: Node3D, final_scene: Node, origin: Vector3, smooth_graphics: bool) -> void:
	_world = world
	_scene = final_scene
	_origin = origin
	_smooth = smooth_graphics
	var to := Vector3(-origin.x, 0.0, -origin.z)
	_to_town = to.normalized() if to.length() > 1.0 else Vector3.BACK
	_side = _to_town.cross(Vector3.UP).normalized()
	_rng.seed = 90909


func _ready() -> void:
	process_priority = 90   # after FinalScene, whose sky and rot this overrides while the wave runs
	_build_post()
	if not _smooth:
		_flakes.append(_make_flakes(Color("ff6a1a"), 3.0, 0.07))
		_flakes.append(_make_flakes(Color("2a2326"), 0.0, 0.16))
	_pick_pieces.call_deferred()
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs:
		gs.event.connect(_on_event)
	tick(0.0)


## The camera of the wave at `u`: it starts at him, flies ahead of the front looking back, then sweeps the town.
func camera(u: float) -> Transform3D:
	var ahead := _origin + _to_town * (radius(3.1) + 9.0)
	var town := Vector3(0, 0, -2.0)
	var times := [0.0, 1.6, 3.1, 4.7, 6.4]
	var eyes := [
		_origin + _to_town * 15.0 + _side * 6.0 + Vector3(0, 4.5, 0),
		_origin + _to_town * 24.0 + _side * 8.0 + Vector3(0, 11.0, 0),
		ahead + _side * 7.0 + Vector3(0, 13.0 - _origin.y, 0),
		town + _to_town * 16.0 + _side * 20.0 + Vector3(0, 27.0, 0),
		town + _to_town * 24.0 + _side * 6.0 + Vector3(0, 33.0, 0),
	]
	var looks := [
		_origin + Vector3(0, 4.5, 0),
		_origin + _to_town * 3.0 + Vector3(0, 2.5, 0),
		_origin + _to_town * 15.0,
		town - _to_town * 8.0,
		town,
	]
	return Transform3D(Basis.IDENTITY, _curve(times, eyes, u)).looking_at(_curve(times, looks, u), Vector3.UP)


static func _curve(times: Array, pts: Array, u: float) -> Vector3:
	var last := times.size() - 1
	var i := 0
	while i < last - 1 and u >= float(times[i + 1]):
		i += 1
	var a: Vector3 = pts[i]
	var b: Vector3 = pts[i + 1]
	var t0: float = times[i]
	var span: float = times[i + 1] - t0
	var pre: Vector3 = pts[maxi(i - 1, 0)]
	var post: Vector3 = pts[mini(i + 2, last)]
	var tpre: float = times[maxi(i - 1, 0)] - t0
	var tpost: float = times[mini(i + 2, last)] - t0
	# an end point repeated as its own neighbour needs a time of its own, or the curve divides by zero
	return a.cubic_interpolate_in_time(b, pre, post, clampf((u - t0) / span, 0.0, 1.0), span,
			tpre if i > 0 else -span, tpost if i + 2 <= last else span * 2.0)


## Everything the wave does at `u` seconds.
func tick(u: float) -> void:
	_u = u
	var r := radius(u)
	var fade := 1.0 - BossCamPath.smooth((u - (BossCamPath.WAVE - 1.5)) / 1.3)
	if _mat != null:
		_mat.set_shader_parameter("radius", r)
		_mat.set_shader_parameter("amount", fade)
	_post.visible = fade > 0.0
	if is_instance_valid(_world):
		# the sky turns red as the screen tint lets go, so the two never stack
		_world.nightmare(lerpf(CALM, 1.0, BossCamPath.smooth((u - 3.2) / 3.0)))
	RenderingServer.global_shader_parameter_set("rot_origin", _origin)
	RenderingServer.global_shader_parameter_set("rot_radius", r)
	for p in _flakes:
		p.global_position = _origin + _to_town * r + Vector3(0, maxf(0.0, -_origin.y * clampf(r / 40.0, 0.0, 1.0)) + 0.4, 0)
		p.emitting = r > 1.0 and u < BossCamPath.WAVE - 0.8
	_move_pieces(u, r)


## The entrance is over (or was skipped): the rot stays where the front got to. A skip gives the pieces straight
## back; otherwise they stay gone until the fight ends.
func let_go(skipped: bool) -> void:
	if is_instance_valid(_scene):
		_scene.set("rot_floor", maxf(radius(_u), radius(BossCamPath.WAVE)))
	if skipped or _u < BossCamPath.WAVE - 0.5:
		restore()
		return
	_own_clock = true
	_post.visible = false
	for p in _flakes:
		p.emitting = false


func _process(delta: float) -> void:
	if _own_clock:
		_u += delta
		_move_pieces(_u, radius(_u))


func restore() -> void:
	for piece in _pieces:
		_give_back(piece)
	_pieces.clear()
	queue_free()


func _exit_tree() -> void:
	for piece in _pieces:
		_give_back(piece)
	_pieces.clear()


func _give_back(piece: Dictionary) -> void:
	if is_instance_valid(piece.source):
		(piece.source as Node3D).visible = true
	if is_instance_valid(piece.copy):
		(piece.copy as Node3D).queue_free()


func _on_event(event_name: String, _data: Dictionary) -> void:
	if event_name in RESTORE_EVENTS:
		restore()


# ------------------------------------------------------------------ the things it takes

func _pick_pieces() -> void:
	var want := PIECES_SMOOTH if _smooth else PIECES
	var found: Array = []
	var store := _world.get("_store") as Node
	for n in _world.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.get_child_count() > 0 or is_ancestor_of(m):
			continue
		if _is_kept(m, store):
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		var wide := maxf(box.size.x, box.size.z)
		if wide < 0.5 or wide > 5.0 or box.size.y < 0.4 or box.size.y > 5.0:
			continue
		var at := box.get_center()
		var d := Vector2(at.x - _origin.x, at.z - _origin.z).length()
		# those near the flight, so they are seen going
		var off := absf((at - _origin).dot(_side))
		if d > 7.0 and d < radius(BossCamPath.WAVE - 2.0) and off < 18.0:
			found.append({"node": m, "d": d, "off": off})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.off < b.off)
	for f in found.slice(0, want / 2):
		var m: MeshInstance3D = f.node
		var copy := MeshInstance3D.new()
		copy.mesh = m.mesh
		copy.material_override = m.material_override
		add_child(copy)
		copy.global_transform = m.global_transform
		copy.visible = false
		_add_piece(m, copy, f.d)
	var torn := _pieces.size()
	_pick_roofs(want - torn)
	if (_world.get("_args") as Dictionary).has("log"):
		print("DECAY pieces %d things, %d rubble" % [torn, _pieces.size() - torn])


## Characters, towers, the players' own store and the finale's props never come apart, nor anything that is not in
## this 3D world at all (the HUD's little previews have viewports of their own).
func _is_kept(n: Node, store: Node) -> bool:
	if n.get_viewport() != _world.get_viewport():
		return true
	var p := n
	while p != null and p != _world:
		if p == store or p == _scene or p is CharacterBody3D or p is BossShowcase or p.name in ["Enemies", "Players", "Towers"]:
			return true
		p = p.get_parent()
	return false


## The town is a few big merged meshes, so most of what tears off it is rubble lifted from where a ray finds a roof.
func _pick_roofs(n: int) -> void:
	var space := get_world_3d().direct_space_state
	var reach := Vector2(_origin.x, _origin.z).length()
	var tops: Array[Vector3] = []
	for i in n * 6:
		var along := _rng.randf_range(reach - 28.0, reach + 16.0)
		var at := _origin + _to_town * along + _side * _rng.randf_range(-18.0, 18.0)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 30.0, at.z), Vector3(at.x, -4.0, at.z))
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit.position as Vector3).y > 9.0:
			continue
		var top: Vector3 = hit.position
		# keep off the players' store
		if not (absf(top.x) < 10.0 and top.z > -21.0 and top.z < -3.0):
			tops.append(top)
	tops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)   # roofs first
	var taken: Array[Vector3] = []
	for top in tops:
		if taken.size() >= n:
			break
		if taken.any(func(other: Vector3) -> bool: return other.distance_squared_to(top) < 9.0):
			continue
		taken.append(top)
		var clump := _rubble()
		add_child(clump)
		clump.global_position = top + Vector3(0, 0.3, 0)
		clump.rotation.y = _rng.randf_range(-PI, PI)
		clump.scale = Vector3.ONE * (1.5 if top.y > 2.0 else 1.0)
		clump.visible = false
		_add_piece(null, clump, Vector2(top.x - _origin.x, top.z - _origin.z).length())


## A few torn sheets and planks, as one thing. Dark, so it reads against the burning front.
func _rubble() -> MeshInstance3D:
	if _clumps.is_empty():
		var plank := BoxMesh.new()
		for c: Color in RUBBLE:
			var st := SurfaceTool.new()
			for i in 7:
				var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-PI, PI), _rng.randf_range(-0.7, 0.7)))
				var size := Vector3(_rng.randf_range(1.1, 2.6), _rng.randf_range(0.14, 0.3), _rng.randf_range(0.4, 1.1))
				st.append_from(plank, 0, Transform3D(turn.scaled_local(size), Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0.0, 0.9), _rng.randf_range(-0.9, 0.9))))
			var mat := StandardMaterial3D.new()
			mat.albedo_color = c.darkened(0.5)
			var mesh := st.commit()
			mesh.surface_set_material(0, mat)
			_clumps.append(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = _clumps[_rng.randi() % _clumps.size()]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _add_piece(source: Node3D, copy: Node3D, dist: float) -> void:
	_pieces.append({"source": source, "copy": copy, "d": dist, "hit": -1.0, "home": copy.global_transform,
			"spin": Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-3.0, 3.0), _rng.randf_range(-2.0, 2.0)),
			"rise": _rng.randf_range(8.0, 15.0)})


func _move_pieces(u: float, r: float) -> void:
	for piece in _pieces:
		if not is_instance_valid(piece.copy):
			continue
		if float(piece.hit) < 0.0:
			if r < float(piece.d) + LAG:
				continue
			piece.hit = u
			(piece.copy as Node3D).visible = true
			if is_instance_valid(piece.source):
				(piece.source as Node3D).visible = false
		var t := u - float(piece.hit)
		var copy := piece.copy as Node3D
		var home: Transform3D = piece.home
		var lift := maxf(0.0, t - SHAKE)
		var k := lift / FLY
		if k >= 1.0:
			copy.visible = false
			continue
		var jitter := Vector3(sin(t * 61.0), sin(t * 47.0), sin(t * 53.0)) * 0.07 * float(t < SHAKE)
		var spin: Vector3 = piece.spin
		var turned := Basis.from_euler(spin * lift) * home.basis.scaled(Vector3.ONE * (1.0 - k * k))
		copy.global_transform = Transform3D(turned, home.origin + jitter + Vector3(0, float(piece.rise) * k * k + k, 0) - _to_town * k * 1.5)


# ------------------------------------------------------------------ the pass and the ash

func _build_post() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/decay_wave.gdshader")
	_mat.render_priority = -100
	_mat.set_shader_parameter("origin", _origin)
	_mat.set_shader_parameter("detail", 0.0 if _smooth else 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_post = MeshInstance3D.new()
	_post.mesh = quad
	_post.material_override = _mat
	_post.extra_cull_margin = 16384.0
	_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post.set_meta("cine_keep", true)   # the screen pass itself is not clutter
	add_child(_post)


## Embers or ash lifting off the front where it crosses the camera's way.
func _make_flakes(c: Color, glow: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size * 0.4, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = glow
	bm.material = mat
	p.mesh = bm
	p.amount = 56
	p.lifetime = 1.8
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16.0, 0.3, 0.8)
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 3.5
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.angle_max = 360.0
	p.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 14, 40))
	add_child(p)
	p.basis = Basis.looking_at(_to_town, Vector3.UP)
	return p
