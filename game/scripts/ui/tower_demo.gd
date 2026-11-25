class_name TowerDemo
extends Node3D
## A little looping diorama for the loadout screen (its own world in a SubViewport): one tower at a given
## level on a lane, creatures walking past, and the tower doing its thing (shots, lobbed bombs, pulses,
## fire, a ramming jeepney, a jet, tanods, a fence). Pure show: no game rules, nothing leaves this world.

const LANE_Z := 1.7
const LANE_X := 4.6
const WALKERS := ["walker", "runner", "walker"]

var type := "turret"
var level := 1
var branch := "a"

var _head: Node3D
var _muzzle: Node3D
var _spin: Array = []
var _model: Node3D
var _walkers: Array = []   # {node, x, speed, hit_t, stop}
var _cd := 0.6
var _t := 0.0
var _extra: Node3D          # the jeepney, jet, tanods or fence (per tower)
var _extra_x := -LANE_X
var _cam: Camera3D
var _color := Color("ffd166")


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1d1630")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8f86b8")
	e.ambient_light_energy = 0.9
	e.glow_enabled = true
	e.glow_intensity = 0.6
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.light_color = Color("ffe2c0")
	sun.shadow_enabled = true
	add_child(sun)
	StaffDemo.tune_light(e, sun)
	_box(self, Vector3(0, -0.15, 0.4), Vector3(11, 0.3, 6.5), Color("3e6b34"))       # grass
	_box(self, Vector3(0, 0.005, LANE_Z), Vector3(11, 0.02, 1.4), Color("8a6a46"))    # the lane
	for i in 9:   # lane arrows
		var a := _box(self, Vector3(-4.0 + i, 0.02, LANE_Z), Vector3(0.28, 0.02, 0.12), Color("c7a777"))
		a.rotation.y = 0.0
	_cam = Camera3D.new()
	_cam.fov = 42.0
	add_child(_cam)
	for i in WALKERS.size():
		var r: Dictionary = FolkloreModels.build(WALKERS[i])
		var n: Node3D = r.model
		n.scale = Vector3.ONE * 0.85
		add_child(n)
		_walkers.append({"node": n, "x": -LANE_X - i * 3.1, "speed": 1.1 if WALKERS[i] == "walker" else 1.7, "hit_t": 0.0,
			"legs": [r.get("leg_l"), r.get("leg_r")]})
	show_tower(type, level, branch)


## Rebuild the diorama for a tower at a level (and branch for level 3).
func show_tower(t: String, lv: int, br := "a") -> void:
	if _model and t == type and lv == level and br == branch:
		return   # already showing it: a rebuild would restart its fire cooldown
	type = t
	level = lv
	branch = br
	if not is_inside_tree():
		return
	if _model:
		_model.queue_free()
	if _extra:
		_extra.queue_free()
		_extra = null
	var r := TowerModels.build(t, lv, br)
	_model = r.root
	_head = r.head
	_muzzle = r.muzzle
	_spin = r.spin
	_model.position = Vector3(0, 0, -0.4)
	add_child(_model)
	_color = TowerModels.evolve_color(t, br) if lv >= 3 else TowerModels.ACCENT.get(t, Color("ffd166"))
	_cd = 0.5
	match t:
		"garage":
			_extra = _box(self, Vector3(-LANE_X, 0.35, LANE_Z), Vector3(0.9, 0.55, 0.55), Color("e8b64a") if lv < 3 else Color("6b7a4a"))
			_box(_extra, Vector3(0.15, 0.4, 0), Vector3(0.45, 0.3, 0.5), Color("bfe3ef"))
			_extra_x = -LANE_X - 2.0
		"airfield":
			_extra = _box(self, Vector3(0, 3.0, 0), Vector3(0.3, 0.12, 1.0), Color("9aa7b8"))
			_box(_extra, Vector3(0, 0, 0.1), Vector3(1.2, 0.05, 0.3), Color("7f8c9c"))
		"barracks":
			_extra = Node3D.new()
			add_child(_extra)
			for k in (5 if br == "b" and lv >= 3 else (3 if lv >= 2 else 1)):
				var tn := _box(_extra, Vector3(0.6 + k * 0.45, 0.45, LANE_Z + (k % 2) * 0.35 - 0.15), Vector3(0.28, 0.9, 0.28), Color("3b6fb0"))
				_box(tn, Vector3(0, 0.55, 0), Vector3(0.24, 0.24, 0.24), Color("e0b48a"))
		"bakod":
			_extra = Node3D.new()
			add_child(_extra)
			for k in 5:
				_box(_extra, Vector3(1.2, 0.4, LANE_Z - 0.6 + k * 0.3), Vector3(0.14, 0.8 + (k % 2) * 0.15, 0.14),
					Color("c9b26a") if not (lv >= 3 and br == "a") else Color("b8a47a"))
			_box(_extra, Vector3(1.2, 0.55, LANE_Z), Vector3(0.08, 0.08, 1.5), Color("8f7a44"))


func _process(delta: float) -> void:
	_t += delta
	if _model == null:
		return
	# The camera sways a little around the scene.
	var a := sin(_t * 0.25) * 0.35
	_cam.position = Vector3(sin(a) * 8.6, 5.2, 2.0 + cos(a) * 8.6)
	_cam.look_at(Vector3(0, 0.6, 0.7))
	for i in _spin.size():
		(_spin[i] as Node3D).rotation.y += delta * (1.6 if i % 2 == 0 else -2.2)
	if type == "lechon" and _muzzle:
		_muzzle.rotation.x += delta * 1.2
	_walk(delta)
	_special(delta)
	_cd -= delta
	if _cd <= 0.0:
		var st := TowerRules.stats(type, level, branch)
		_cd = clampf(1.0 / maxf(0.05, float(st.get("rate", 1.0))), 0.25, 2.2)
		_fire(st)


func _walk(delta: float) -> void:
	for w in _walkers:
		var n: Node3D = w.node
		w.hit_t = maxf(0.0, float(w.hit_t) - delta)
		var stop: bool = type == "bakod" and float(w.x) > 0.55 and float(w.x) < 0.95   # held up at the fence
		if type == "barracks" and float(w.x) > 0.1 and float(w.x) < 0.45:
			stop = true   # held by the tanods
		var slow := 1.0
		if type == "salt" or type == "parol":
			if absf(float(w.x)) < float(TowerRules.stats(type, level, branch).range) * 0.4:
				slow = 1.0 - float(TowerRules.stats(type, level, branch).get("slow", 0.0))
		if not stop:
			w.x = float(w.x) + float(w.speed) * slow * delta * (0.0 if float(w.hit_t) > 0.25 and type == "kampana" else 1.0)
		if float(w.x) > LANE_X + 0.5:
			w.x = -LANE_X - 1.5
		n.position = Vector3(float(w.x), absf(sin(_t * 7.0 + float(w.speed))) * 0.05, LANE_Z)
		n.rotation.y = PI * 0.5
		var sw := sin(_t * 8.0 * float(w.speed)) * (0.0 if stop else 0.6)
		for k in 2:
			var leg = (w.legs as Array)[k]
			if leg is Node3D:
				(leg as Node3D).rotation.x = sw * (1.0 if k == 0 else -1.0)
		n.scale = Vector3.ONE * (0.85 * (1.0 + 0.18 * float(w.hit_t)))


## The walker this tower would aim at: the furthest along that is on the visible lane.
func _target() -> Dictionary:
	var best := {}
	for w in _walkers:
		if absf(float(w.x)) < LANE_X - 0.4 and (best.is_empty() or float(w.x) > float(best.x)):
			best = w
	return best


func _fire(st: Dictionary) -> void:
	var w := _target()
	if w.is_empty():
		return
	var to: Vector3 = (w.node as Node3D).position + Vector3(0, 0.6, 0)
	if _head and type not in ["salt", "kampana", "parol", "lechon", "bakod"]:
		var d := to - _head.global_position
		_head.global_rotation.y = atan2(d.x, d.z)
	var from := _muzzle.global_position if _muzzle else Vector3(0, 1.4, -0.4)
	match type:
		"cannon", "bomb":
			_lob(from, to, float(st.get("splash", 1.5)))
			_hit_all_near(to, float(st.get("splash", 1.5)), int(st.dmg))
			if st.has("cluster"):
				for k in int(st.cluster):
					var p := to + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-0.4, 0.4))
					get_tree().create_timer(0.5 + k * 0.06).timeout.connect(func() -> void: _flash(p, _color, 0.5))
		"salt", "kampana", "parol":
			_pulse(Vector3(0, 0.1, -0.4), float(st.range) * 0.45)
			if type != "parol":
				_hit_all_near(Vector3(0, 0, LANE_Z), float(st.range) * 0.45, int(st.dmg))
		"lechon":
			for k in 6:
				_ember(to + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.6), randf_range(-0.2, 0.2)))
			_hit(w, int(st.get("fire", st.dmg)))
		"railgun":
			_streak(from, to, _color, 0.09, 0.55)
			if st.has("split"):
				for o in _walkers:
					if o != w and absf(float(o.x)) < LANE_X - 0.4:
						_streak(to, (o.node as Node3D).position + Vector3(0, 0.6, 0), _color.lightened(0.3), 0.05, 0.5)
			_hit(w, int(st.dmg))
		"garage", "airfield", "barracks", "bakod":
			pass   # their show is in _special
		_:
			_streak(from, to, _color, 0.05 if type == "turret" else 0.08, 0.12)
			_flash(to, _color, 0.35)
			_hit(w, int(st.dmg))
			if st.has("chain"):
				var last := to
				for o in _walkers:
					if o != w and absf(float(o.x)) < LANE_X - 0.4:
						var p2: Vector3 = (o.node as Node3D).position + Vector3(0, 0.6, 0)
						_streak(last, p2, _color.lightened(0.3), 0.04, 0.18)
						_hit(o, int(st.dmg))
						last = p2


## Towers whose show is not a shot: the jeepney rams down the lane, the jet loops and strafes, the tanods
## swing at whoever reaches them.
func _special(delta: float) -> void:
	if _extra == null:
		return
	var st := TowerRules.stats(type, level, branch)
	match type:
		"garage":
			_extra_x += delta * 3.0
			_extra.position = Vector3(_extra_x, 0.35, LANE_Z)
			_extra.rotation.y = 0.0
			for w in _walkers:
				if absf(float(w.x) - _extra_x) < 0.5 and float(w.hit_t) <= 0.0:
					_hit(w, int(st.dmg))
					_flash((w.node as Node3D).position + Vector3(0, 0.5, 0), Color("ffb347"), 0.5)
			if _extra_x > LANE_X + 1.0:
				_flash(_extra.position, Color("ff7a3a"), 0.9)
				_extra_x = -LANE_X - 4.0
		"airfield":
			var k := _t * 0.9
			var p := Vector3(sin(k) * 3.2, 2.6, LANE_Z - 0.4 + sin(k * 2.0) * 1.0)
			var nxt := Vector3(sin(k + 0.05) * 3.2, 2.6, LANE_Z - 0.4 + sin((k + 0.05) * 2.0) * 1.0)
			_extra.position = p
			_extra.look_at(nxt + (nxt - p) * 10.0, Vector3.UP)
			if fmod(_t, 0.5) < delta:
				var w := _target()
				if not w.is_empty() and absf(float(w.x) - p.x) < 2.0:
					var to: Vector3 = (w.node as Node3D).position + Vector3(0, 0.5, 0)
					_streak(p, to, _color, 0.05, 0.15)
					_hit(w, int(st.dmg))
		"barracks":
			for i in _extra.get_child_count():
				var tn := _extra.get_child(i) as Node3D
				tn.rotation.z = sin(_t * 9.0 + i) * 0.25
			if fmod(_t, 0.8) < delta:
				for w in _walkers:
					if float(w.x) > 0.0 and float(w.x) < 0.6:
						_hit(w, int(st.dmg))
		"bakod":
			if fmod(_t, 1.0) < delta and int(st.get("dmg", 0)) > 0:
				for w in _walkers:
					if float(w.x) > 0.5 and float(w.x) < 1.0:
						_hit(w, int(st.dmg))


func _hit(w: Dictionary, dmg: int) -> void:
	w.hit_t = 0.5
	if dmg <= 0:
		return
	var l := Label3D.new()
	l.text = str(dmg)
	l.font_size = 64
	l.outline_size = 12
	l.pixel_size = 0.006
	l.modulate = Color("fff4d6")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	add_child(l)
	l.position = (w.node as Node3D).position + Vector3(randf_range(-0.2, 0.2), 1.3, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.6, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)


func _hit_all_near(at: Vector3, r: float, dmg: int) -> void:
	for w in _walkers:
		if absf(float(w.x) - at.x) <= r:
			var wait := 0.45 if type in ["cannon", "bomb"] else 0.0
			get_tree().create_timer(wait).timeout.connect(func() -> void: _hit(w, dmg))


# ------------------------------------------------------------------ effects (local to this little world)

func _mat(c: Color, glow := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = glow
	return m


func _streak(a: Vector3, b: Vector3, c: Color, thick: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, maxf(0.01, a.distance_to(b)))
	var m := _mat(c)
	bm.material = m
	mi.mesh = bm
	add_child(mi)
	mi.position = (a + b) * 0.5
	if a.distance_to(b) > 0.01:
		mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_callback(mi.queue_free)


func _flash(at: Vector3, c: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size * 0.5
	sm.height = size
	var m := _mat(c, 6.0)
	sm.material = m
	mi.mesh = sm
	add_child(mi)
	mi.position = at
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.8, 0.3)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(mi.queue_free)


func _lob(a: Vector3, b: Vector3, splash: float) -> void:
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.material = _mat(_color, 3.0)
	ball.mesh = sm
	add_child(ball)
	ball.position = a
	var tw := ball.create_tween()
	tw.tween_method(func(k: float) -> void:
		ball.position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 1.6, 0), 0.0, 1.0, 0.45)
	tw.tween_callback(func() -> void:
		_flash(b, _color, splash)
		_flash(b, Color("fff4d6"), splash * 0.5)
		ball.queue_free())


func _pulse(at: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	var m := _mat(_color, 3.0)
	tm.material = m
	mi.mesh = tm
	add_child(mi)
	mi.position = at
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(r, 1.0, r), 0.6)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(mi.queue_free)


func _ember(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.09
	var m := _mat(Color("ff8a2a"), 5.0)
	bm.material = m
	mi.mesh = bm
	add_child(mi)
	mi.position = at
	var tw := mi.create_tween()
	tw.tween_property(mi, "position:y", at.y + 0.7, 0.6)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(mi.queue_free)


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
