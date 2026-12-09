class_name Tower
extends Node3D
## One tower on a pad. Every peer builds the same node (name "Tower_<pad>") from GameState.s.towers;
## the host picks targets and applies damage, and broadcasts shot effects to everyone.

const ENEMIES_PATH := "Enemies"

var pad := 0
var type := "turret"
var level := 1
var branch := "a"
var dealt := 0  # damage dealt (host)
var _st: Dictionary
var _head: Node3D
var _muzzle: Node3D
## A cannon's barrel (levels 1-2): tilted up to each lob's launch angle (TowerModels.lob_pitch).
var _barrel: Node3D
var _spin: Array = []
var _cd := 0.0
var _freeze_cd := 0.0
var _t := 0.0
# Kulog Coil (host): charging, then a bolt for _beam_left seconds, hitting every BEAM_TICK.
const BEAM_TICK := 0.2
var _charge := 1.5
var _beam_left := 0.0
var _beam_tick := 0.0
var _beam_send := 0.0
# Railgun visuals (every peer): the beam's points (muzzle, then each target), refreshed by beam() rpcs.
var _beam_pts := PackedVector3Array()
var _beam_seen := 9.0
var _beam_lv := 1
var _beam_vis: Node3D
var _arc_t := 0.0
# Jeepney Garage: its vehicles on the lane, {id: {node, route, seg, along, hp, shell}} (every peer moves the
# node; the host also rams and blows them up).
var _vehicles := {}
var _vehicle_id := 0
# Tanod Outpost: its tanods ({node, hp, home, cd, down_t}), every peer shows them; the host fights.
var _troops: Array = []
static var _tanod_seq := 0   # each tanod's body has its own key in ModelTemplates' line
static var _kali: CylinderMesh
var _rally := Vector3.INF
static var LOG := OS.get_cmdline_user_args().has("--log")   # read once (the call builds an array each time)
var _rally_dir := Vector3.FORWARD   # down the lane, toward the entrance
var _lamp: OmniLight3D
# Air Base: its jets (every peer flies them from the same clock; the host strafes or bombs).
var _jets: Array = []
var _jet_t := 0.0
# Parol Beacon boost on this tower's damage (host, refreshed twice a second from the beacons around it).
var _boost := 1.0
var _boost_t := 0.0
# Kampanaryo: how hard the bell is still swinging (every peer, from the ring fx).
var _swing := 0.0
# Bakod: its fence across the lane (every peer shows it; the host tracks its health and the rebuild).
var _fence: Node3D
var _fence_down := 0.0
var _fence_hp_seen := 0
var _thorn_cd := 0.0
## Final-boss statuses (FinalBossRules: stun, blight, ward seconds left). Every peer applies them through
## afflict() and purify_fx(); the host's copy decides the shots, the others only draw them.
var status := {}
var _purify_cd := 0.0       # a Parol/Kampana: seconds until it can purify again
var _purify_full := 1.0     # that cooldown's whole length (the icon's sweep)
var _purify_scan := 0.0
var _purify_glow := 0.0
var _icon: MeshInstance3D   # the purify skill's icon over a Parol/Kampana (night only)
var _icon_secs: Label3D
var _sicon: MeshInstance3D  # a stunned or blighted tower's icon
var _sicon_kind := ""
var _zz: Label3D             # "Z z" over a tower a Batibat has put to sleep
var _sdisc: MeshInstance3D  # and the dark ring at its foot
## The armory's diorama (TowerDemo) when this tower stands in it, else null. In a stage the tower runs its own
## targeting on the stage's creatures (no network, no game state) and its effects, vehicles, jets, tanods and
## fence go into the stage: the preview is the game's own code, so it looks exactly like the night.
var stage: TowerDemo = null


func setup(pad_index: int, t: String, lv: int, br := "a") -> void:
	pad = pad_index
	type = t
	branch = br
	_lift_root = Node3D.new()
	_lift_root.name = "Lift"
	add_child(_lift_root)
	_roof = TowerRules.is_roof(pad)
	if _roof:
		_lift_root.position.y = -ROOF_PIVOT
		_lift_root.add_child(TowerHatch.roof_lid())
	_set_level(lv, false)


# ---------------------------------------------------------------- the lift (TowerLift)

## The tower's form rides this node: down its pad's shaft by day, or flipped under its rooftop panel.
var _lift_root: Node3D
var _roof := false
const ROOF_PIVOT := TowerHatch.LID_HALF   # the rooftop panel turns about its middle
## How far down the shaft the tower waits: its own height and a little more, so nothing pokes out of the doors.
var _depth := 3.0
## 0 = down (hidden), 1 = up; `doors` 0 shut .. 1 open; `lift_busy` while a move runs (the hatch lamp blinks).
var lift := 1.0
var doors := 1.0
var lift_busy := false
var _lift_up := true
var _lift_t := 99.0


## Every peer: start rising (up) or sinking after `delay` seconds; `instant` puts it there now (a loaded game).
func lift_to(up: bool, delay := 0.0, instant := false) -> void:
	if instant or stage != null:
		_lift_up = up or stage != null   # the armory's stage is always a night
		_lift_t = 99.0
		_apply_lift(TowerLift.at(_lift_up, _lift_t))
		return
	if up == _lift_up:
		return
	_lift_up = up
	_lift_t = -delay


func _lift_step(delta: float) -> void:
	if TowerLift.done(_lift_up, _lift_t) and _lift_t > 90.0:
		return   # settled
	var was_done := TowerLift.done(_lift_up, _lift_t)
	_lift_t += delta
	var st := TowerLift.at(_lift_up, _lift_t)
	_apply_lift(st)
	if _lift_up and _lift_t >= TowerLift.LIFT_FROM and _lift_t - delta < TowerLift.LIFT_FROM:
		_snd("build", global_position)   # the lift starts: a clank
	if _lift_up and TowerLift.done(true, _lift_t) and not was_done:
		_burst(global_position + Vector3(0, 0.15, 0), Color("cfd6dd"), 10)   # dust as it locks in place
	if TowerLift.done(_lift_up, _lift_t):
		_lift_t = 99.0


func _apply_lift(st: Dictionary) -> void:
	lift = float(st.lift)
	doors = float(st.doors)
	lift_busy = bool(st.busy)
	var up := lift >= 0.99
	if _roof:
		_lift_root.rotation.x = PI * (1.0 - lift)
		if _model:
			_model.visible = _lift_root.rotation.x < PI * 0.55   # under the panel: inside the roof
	else:
		_lift_root.position.y = -(1.0 - lift) * _depth
		_lift_root.visible = lift > 0.001
	if _ring_root:
		_ring_root.visible = up
	for j in _jets:
		(j as Node3D).visible = up
	if _fence:
		_fence.visible = up


## Level passed to effects: 4 = evolved branch B (its own colors).
func _fx_lv() -> int:
	return 4 if level >= 3 and branch == "b" else level


var _model: Node3D   # the tower's current form (TowerModels)


func _set_level(lv: int, celebrate: bool) -> void:
	level = lv
	_st = TowerRules.stats(type, level, branch)
	# Take the old form out of the tree now, not at the end of the frame: queue_free alone left it named
	# "Model", so the new one became "Model2", and the next upgrade (looking for "Model") never freed it:
	# the previous form stayed inside the new one (user: "when upgrading tower their previous form isnt
	# replaced").
	if _model and is_instance_valid(_model):
		_model.get_parent().remove_child(_model)
		_model.queue_free()
	var r := TowerModels.build(type, level, branch)
	var model: Node3D = r.root
	model.name = "Model"
	_lift_root.add_child(model)
	_model = model
	if _roof:
		model.position.y = ROOF_PIVOT   # stands on the panel's top face
		var deck := model.get_node_or_null(TowerModels.DECK) as Node3D
		if deck:
			deck.visible = false   # the panel is its deck up here
	_depth = TowerModels.height(model) + 0.4
	_apply_lift(TowerLift.at(_lift_up, _lift_t))
	_head = r.head
	_muzzle = r.muzzle
	_barrel = r.get("barrel")
	_spin = r.spin
	_build_coal_ring()
	if celebrate:
		model.scale = Vector3.ONE * 0.2
		var tw := model.create_tween()
		tw.tween_property(model, "scale", Vector3.ONE * (1.25 if level == 3 else 1.1), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(model, "scale", Vector3.ONE, 0.2)
		_burst(global_position + Vector3(0, 1.0, 0), Color("ffd166") if level < 3 else TowerModels.evolve_color(type, branch), 18 if level < 3 else 40)
		_snd("evolve" if level == 3 else "build", global_position)


## Lechon Pit, every peer: a ring of glowing coals on the ground at the edge of its range, with flames
## dancing on it (user: "burn flames from the charcoal going around its range"), so you see where it burns.
var _ring_root: Node3D
var _ring_flames: MultiMeshInstance3D
const COAL_GAP := 0.34   # m of ring per coal


func _build_coal_ring() -> void:
	if _ring_root and is_instance_valid(_ring_root):
		_ring_root.queue_free()
	_ring_root = null
	_ring_flames = null
	if type != "lechon":
		return
	_ring_root = Node3D.new()
	_ring_root.name = "CoalRing"
	add_child(_ring_root)
	var r := float(_st.range)
	var n := int(r * TAU / COAL_GAP)
	var coal := StandardMaterial3D.new()
	coal.albedo_color = Color("3a1a12")
	coal.emission_enabled = true
	coal.emission = Color("ff4a1a")
	coal.emission_energy_multiplier = 1.6
	var coals := _ring_mm(BoxMesh.new(), Vector3(0.26, 0.1, 0.22), coal, n)
	# The glowing bed under the coals: one thin ring all the way round, so the edge reads as a line of fire.
	var bed := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.16
	tm.outer_radius = r + 0.16
	tm.rings = 96
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff5a1f")
	glow.emission_enabled = true
	glow.emission = Color("ff3a0a")
	glow.emission_energy_multiplier = 2.2
	tm.material = glow
	bed.mesh = tm
	bed.scale = Vector3(1, 0.15, 1)
	bed.position.y = 0.02
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_root.add_child(bed)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color("ffb347")
	fire.emission_enabled = true
	fire.emission = Color("ff7a1a")
	fire.emission_energy_multiplier = 3.5
	fire.vertex_color_use_as_albedo = true
	_ring_flames = _ring_mm(BoxMesh.new(), Vector3(0.16, 0.5, 0.16), fire, n, true)
	for i in n:
		var a := i * TAU / n + sin(i * 12.9898) * 0.04
		var rr := r + sin(i * 78.233) * 0.12
		coals.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a * 3.0), Vector3(cos(a) * rr, 0.05, sin(a) * rr)))
	_coal_flicker()


func _ring_mm(mesh: BoxMesh, size: Vector3, mat: Material, n: int, colors := false) -> MultiMeshInstance3D:
	mesh.size = size
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors   # (before instance_count: the buffer layout is fixed then)
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_root.add_child(mi)
	return mi


## The flames rise, shrink and start again low, each on its own beat (about 20 times a second).
var _flicker_t := 0.0


func _coal_flicker() -> void:
	if _ring_flames == null:
		return
	if is_inside_tree():
		_ring_root.position.y = _ground().y - global_position.y   # on the ground under a raised model
	var mm := _ring_flames.multimesh
	var r := float(_st.range)
	for i in mm.instance_count:
		var a := i * TAU / mm.instance_count
		var ph := fmod(_t * 1.7 + float(i) * 0.618, 1.0)
		var s := (1.0 - ph) * (0.7 + 0.3 * sin(_t * 13.0 + i))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s * 1.3, s)), Vector3(cos(a) * r, 0.2 + ph * 0.6, sin(a) * r)))
		mm.set_instance_color(i, Color("ffd25a").lerp(Color("ff5a1a"), ph))   # yellow at the root, red as it rises


func set_level(lv: int, br := "a") -> void:
	if lv != level or br != branch:
		branch = br
		_set_level(lv, true)


var _aim_t := 0.0
var _aim_at := Vector3.INF
var _scan_t := 0.0   # seconds until a shooting tower with no target looks again


## Every peer: turn the head toward the creature this tower would shoot (cosmetic, smoothed), so towers
## visibly track their target between shots.
func _track(delta: float) -> void:
	if _head == null or type == "salt":
		return
	_aim_t -= delta
	if _aim_t <= 0.0:
		_aim_t = 0.2
		_aim_at = Vector3.INF
		var enemies := _enemies()
		if enemies.is_empty():
			return   # nobody to track: skip building the list and the mode lookup
		var gs := get_tree().root.get_node_or_null("GameState")
		var mode: String = gs.s.towers.get(str(pad), {}).get("mode", "first") if gs else "first"
		var i := _pick_snap(float(_st.range), mode, TowerRules.hits_air(type))
		if i >= 0 and is_instance_valid(enemies[i]):   # the list is this frame's snapshot: it may have died since
			_aim_at = (enemies[i] as Node3D).global_position
	if _aim_at == Vector3.INF:
		return
	var to := _aim_at - _head.global_position
	to.y = 0.0
	if to.length() < 0.1:
		return
	# The head looks along -Z after look_at(..., true) in fx(); match that convention.
	var want := atan2(to.x, to.z)
	var cur := _head.global_rotation.y
	var ny := lerp_angle(cur, want, 1.0 - exp(-8.0 * delta))
	_head.global_rotation.y = ny


func _process(delta: float) -> void:
	var pt := Prof.begin()
	_process_tower(delta)
	Prof.end("tower process", pt)


func _process_tower(delta: float) -> void:
	_t += delta
	_lift_step(delta)
	_status_show(delta)
	_track(delta)
	_boost_star(delta)
	if type == "railgun":
		_draw_beam(delta)
	if type == "garage":
		_drive(delta)
	if type == "airfield" and lift >= 0.99:
		_fly(delta)   # the jets take off once the base is up
	if type == "barracks":
		if _is_night():
			_troops_show(delta)
		elif not _troops.is_empty():
			_clear_troops()
	if type == "garage" and not _is_night() and not _vehicles.is_empty():
		_exit_tree_vehicles()   # a vehicle still out when the night ended
		_vehicles.clear()
	if type == "bakod" and lift >= 0.99:
		_fence_show()
	if type == "lechon" and _muzzle:   # the pig turns on its spit
		_muzzle.rotation.x += delta * 1.2
	if type == "lechon":
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			_flicker_t = 0.05
			_coal_flicker()
	if type == "kampana" and _muzzle:
		_swing = maxf(0.0, _swing - delta * 0.5)
		_muzzle.rotation.x = sin(_t * 10.0) * 0.55 * _swing
	for i in _spin.size():
		(_spin[i] as Node3D).rotation.y += delta * (1.6 if i % 2 == 0 else -2.2)


func _physics_process(delta: float) -> void:
	if stage == null and not multiplayer.is_server():
		return
	var pt := Prof.begin()
	_host_tower(delta)
	Prof.end("tower host", pt)


func _host_tower(delta: float) -> void:
	if lift < 0.98 and stage == null:
		return   # still down its shaft (or on the way): nothing to aim from
	# Blighted: it reloads at BLIGHT_RATE (its damage share is in _beacon_boost).
	_cd -= delta * (FinalBossRules.BLIGHT_RATE if float(status.get("blight", 0.0)) > 0.0 else 1.0)
	_freeze_cd -= delta
	_boost_t -= delta
	if _boost_t <= 0.0:
		_boost_t = 0.5
		_boost = _beacon_boost()
	if float(status.get("sleep", 0.0)) > 0.0:
		return   # a Batibat sits by it: nothing at all, the purify skill neither
	if FinalBossRules.PURIFIERS.has(type):
		_purify_host(delta)   # a skill, not a shot: it works even while this tower is stunned (and frees itself)
	if float(status.get("stun", 0.0)) > 0.0:
		return   # stunned: no shots, no rings, no troops, no vehicles
	if type == "parol":
		_parol_host()
		return
	if type == "kampana":
		_bell_host()
		return
	if type == "bakod":
		_fence_host(delta)
		return
	if type == "lechon":
		_pit_host()
		return
	if type == "salt":
		_aura()
		return
	if type == "railgun":
		_railgun(delta)
		return
	if type == "garage":
		_garage_host(delta)
		return
	if type == "airfield":
		_air_host()
		return
	if type == "barracks":
		_troops_host(delta)
		return
	if _cd > 0.0:
		return
	# Nothing was in range a moment ago: look again every 0.1 s, not every physics frame (builds a list per creature).
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	var enemies := _enemies()
	if enemies.is_empty():
		_scan_t = 0.1
		return
	var mode: String = GameState.s.towers.get(str(pad), {}).get("mode", "first") if get_tree().root.has_node("GameState") else "first"
	var i := _pick_snap(float(_st.range), mode, TowerRules.hits_air(type))
	if i < 0:
		_scan_t = 0.1
		return
	_cd = 1.0 / float(_st.rate)
	var target: Node3D = enemies[i]
	var to: Vector3 = target.aim_point()
	var from := _muzzle.global_position
	match type:
		"turret":
			_hit(target, int(_st.dmg), to)
			_send(&"fx", ["tracer", from, to, _fx_lv()])
		"wizard":
			if _st.has("chain"):
				var chain := _chain_targets(target, enemies, int(_st.chain))
				var pts := [from]
				for e in chain:
					_hit(e, int(_st.dmg), e.global_position + Vector3(0, 0.9, 0))
					pts.append(e.global_position + Vector3(0, 0.9, 0))
				_send(&"fx_chain", [PackedVector3Array(pts)])
			else:
				_send(&"fx", ["orb", from, to, _fx_lv()])
				get_tree().create_timer(0.3).timeout.connect(_splash.bind(to, int(_st.dmg), float(_st.splash), float(_st.get("burn", 0.0))))
		"bomb":
			_fire_bomb(from, to)
		"paputok":
			_fire_paputok(from, to)
		"cannon":
			if _fx_lv() == 3:
				# Meteor Caller: the rock falls out of the sky onto the target.
				_send(&"fx", ["meteor", to + Vector3(3.0, 16.0, 2.0), to, 3])
				get_tree().create_timer(0.7).timeout.connect(_splash.bind(to, int(_st.dmg), float(_st.splash), float(_st.get("burn", 0.0))))
			else:
				_send(&"fx", ["ball", from, to, _fx_lv()])
				if _fx_lv() == 4:
					for k in 2:
						var off := Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
						get_tree().create_timer(0.12 * (k + 1)).timeout.connect(func() -> void: _send(&"fx", ["ball", from, to + off, 4]))
				get_tree().create_timer(0.55).timeout.connect(_splash.bind(to, int(_st.dmg), float(_st.splash), float(_st.get("burn", 0.0))))


## Kulog Coil (host): charge, then a thunderbolt for st.beam seconds dealing st.dmg per second and setting
## what it holds alight; every BEAM_TICK it re-aims, so the moment a creature dies the bolt leaps to the next
## (one creature at a time; Forked Kulog holds st.split; Storm Lance burns along its whole line).
func _railgun(delta: float) -> void:
	var lv := _fx_lv()
	if _beam_left <= 0.0:
		_charge -= delta
		if _charge > 0.0:
			return
		if _pick_beam_targets().is_empty():
			return
		_beam_left = float(_st.beam)
		_beam_tick = 0.0
		_snd("zap", global_position, -2.0)
	_beam_left -= delta
	_beam_tick -= delta
	_beam_send -= delta
	# The targets are only used when the beam hits (every BEAM_TICK) or is sent (every 0.05 s): pick then, not every frame.
	var targets: Array = _pick_beam_targets() if (_beam_tick <= 0.0 or (_beam_send <= 0.0 and _beam_left > 0.0)) else []
	var from := _muzzle.global_position
	var pierce: bool = _st.get("pierce", false)
	# Each ray's far end: its creature, or (piercing) on past it out to the full range.
	var ends: Array[Vector3] = []
	for e in targets:
		ends.append(TowerRules.beam_end(from, e.aim_point(), float(_st.range)) if pierce else e.aim_point())
	if _beam_tick <= 0.0:
		_beam_tick = BEAM_TICK
		var tick := maxi(1, int(round(float(_st.dmg) * BEAM_TICK)))
		var burned: Array = targets
		if pierce:   # everything along each ray's line, once per tick
			burned = []
			for e in _enemies():
				if not _alive(e) or e in burned:
					continue
				for end in ends:
					if TowerRules.on_beam(from, end, (e as Node3D).global_position):
						burned.append(e)
						break
		for e in burned:
			_hit(e, tick, e.aim_point())
		for e in targets:   # the creature the bolt holds catches fire (the lance's line only singes)
			if _alive(e):
				e.apply_status("burn", float(_st.dmg) * TowerRules.KULOG_BURN * _boost, TowerRules.FIRE_SEC, TowerRules.shooter_id(pad))
	if _beam_send <= 0.0 or _beam_left <= 0.0:
		_beam_send = 0.05
		var pts := PackedVector3Array()
		if _beam_left > 0.0 and not targets.is_empty():
			pts.append(from)
			for end in ends:
				pts.append(end)
		_send(&"beam", [pts, lv])
	if _beam_left <= 0.0:
		_charge = float(_st.charge)


func _pick_beam_targets() -> Array:
	var enemies := _enemies()
	var gs := get_tree().root.get_node_or_null("GameState")
	var mode: String = gs.s.towers.get(str(pad), {}).get("mode", "first") if gs else "first"
	var out: Array = []
	var taken := {}   # snapshot indices already used: a creature is not picked twice
	var split := int(_st.get("split", 1))
	for k in split:
		var i := _pick_snap(float(_st.range), mode, true, taken)
		if i < 0:
			break
		out.append(enemies[i])
		taken[i] = true
	return out


## Every peer: the beam's latest points (empty = off).
@rpc("authority", "call_local", "unreliable")
func beam(pts: PackedVector3Array, lv: int) -> void:
	_beam_pts = pts
	_beam_lv = lv
	_beam_seen = 0.0
	if pts.size() >= 2 and _head:
		var flat := Vector3(pts[1].x, _head.global_position.y, pts[1].z)
		if flat.distance_to(_head.global_position) > 0.1:
			_head.look_at(flat, Vector3.UP, true)


const BEAM_COLORS := TowerModels.KULOG_AMBER_BY_LV
const BEAM_WIDTH := {1: 0.45, 2: 0.55, 3: 0.72, 4: 0.5}   # the glow's width; the white-hot core is a quarter of it
const BOLT_REDRAW := 0.05   # seconds between re-jagging the bolt


## Every peer, every frame: the thunderbolt (user's reference: a wide jagged bolt, not a straight laser).
## Each ray is a zigzag from the orb to its creature, re-jagged every BOLT_REDRAW, drawn as one mesh
## of crossed ribbons (fx_bolt.gdshader: a white-hot thread in a glow); from level 2 short forks crackle off
## it. Lights at both ends flicker with it.
func _draw_beam(delta: float) -> void:
	_beam_seen += delta
	var on := _beam_seen < 0.2 and _beam_pts.size() >= 2
	if not on:
		if _beam_vis:
			_beam_vis.queue_free()
			_beam_vis = null
		return
	var lv := _beam_lv
	var c: Color = BEAM_COLORS.get(lv, BEAM_COLORS[1])
	if _beam_vis == null:
		_beam_vis = Node3D.new()
		_beam_vis.name = "Beam_%d" % pad
		_fx_add(_beam_vis)
		for k in 2:
			var l := OmniLight3D.new()
			l.name = "L%d" % k
			l.omni_range = 9.0 if k == 0 else 5.0
			l.shadow_enabled = false
			_beam_vis.add_child(l)
		var bolt := FxKit.bolt([], c, 1.0)
		bolt.name = "Bolt"
		_beam_vis.add_child(bolt)
		_arc_t = 0.0
	_arc_t -= delta
	if _arc_t <= 0.0:
		_arc_t = BOLT_REDRAW
		var bolts: Array = []
		var from := _beam_pts[0]
		for i in range(1, _beam_pts.size()):
			var pts := TowerRules.bolt_points(from, _beam_pts[i], randi())
			bolts.append(pts)
			if lv >= 2:   # forks: short jagged spurs off the bolt
				for f in (1 if lv == 2 else 2):
					var at: Vector3 = pts[randi_range(2, pts.size() - 3)]
					var out := Vector3(randf_range(-1, 1), randf_range(-0.8, 0.4), randf_range(-1, 1)).normalized()
					bolts.append(TowerRules.bolt_points(at, at + out * randf_range(1.0, 2.2), randi(), 4))
		var mi := _beam_vis.get_node("Bolt") as MeshInstance3D
		mi.mesh = FxKit.ribbons(bolts, float(BEAM_WIDTH.get(lv, 0.3)) * 1.6)   # the sheath thins toward the ribbon's edge
		mi.set_instance_shader_parameter("tint", c)
		if lv >= 3:
			_flash(_beam_pts[1], c, 0.2)
	var flick := 0.7 + 0.3 * sin(_t * 53.0) * sin(_t * 31.0)
	var l0 := _beam_vis.get_node("L0") as OmniLight3D
	l0.global_position = _beam_pts[1]
	l0.light_color = c
	l0.light_energy = (3.0 + lv * 1.2) * flick
	var l1 := _beam_vis.get_node("L1") as OmniLight3D
	l1.global_position = _beam_pts[0]
	l1.light_color = c
	l1.light_energy = (2.0 + lv) * flick


func _exit_tree() -> void:
	if _beam_vis and is_instance_valid(_beam_vis):
		_beam_vis.queue_free()
	_exit_tree_vehicles()
	for j in _jets:
		if is_instance_valid(j):
			(j as Node3D).queue_free()
	for tr in _troops:
		_drop_troop(tr)
	if _lamp and is_instance_valid(_lamp):
		_lamp.queue_free()
	if _fence and is_instance_valid(_fence):
		_fence.queue_free()


## Jeepney Garage (host): send a vehicle down the nearest open lane every 1/rate seconds; ram what it meets;
## blow it up when spent or at the entrance; the tank also shells creatures ahead.
func _garage_host(delta: float) -> void:
	for id in _vehicles.keys():
		var v: Dictionary = _vehicles[id]
		if not is_instance_valid(v.node):
			continue
		var at: Vector3 = (v.node as Node3D).global_position
		for e in _enemies():
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			if e.flyer or int(v.hp) <= 0:
				continue
			if (e as Node3D).global_position.distance_to(at) < 1.1:
				var r := RamRules.ram(int(v.hp), int(e.health.hp))
				v.hp = int(r.left)
				_send(&"vehicle_hp", [id, maxi(0, int(v.hp))])
				if is_instance_valid(e) and e.has_method("apply_hit"):
					dealt += int(r.dealt)
					e.apply_hit(int(r.dealt), TowerRules.shooter_id(pad), at + Vector3(0, 0.8, 0), true)
		if _st.has("shell"):
			v.shell = float(v.get("shell", 0.0)) - delta
			if float(v.shell) <= 0.0:
				var fwd := (v.node as Node3D).global_transform.basis.z
				for e in _enemies():
					if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
					var to_e: Vector3 = (e as Node3D).global_position - at
					if not e.flyer and to_e.length() < 7.0 and to_e.normalized().dot(fwd) > 0.6:
						v.shell = 1.0
						var aim: Vector3 = (e as Node3D).global_position + Vector3(0, 0.9, 0)
						_send(&"fx", ["shell", at + Vector3(0, 1.0, 0), aim, 3])
						get_tree().create_timer(SHELL_SEC).timeout.connect(_splash.bind(aim, int(_st.shell), SHELL_SPLASH, 0.0))
						break
		if int(v.hp) <= 0 or bool(v.get("done", false)):
			_boom(id, at)
	if _cd > 0.0:
		return
	# Every vehicle comes up out of the hatch by the store and drives a random open lane all the way out to
	# the cave its creatures come from.
	var lanes: Array = [] if stage else GameState.s.get("night", {}).get("lanes", [])
	if (lanes.is_empty() and stage == null) or _enemies().is_empty():
		return
	var route: PackedVector3Array
	if stage:
		route = stage.sortie_route()
	else:
		var lane: String = lanes[randi() % lanes.size()]
		route = RamRules.sortie(LaneMap.path(lane), CaveMouth.spawn_point(lane))
	_cd = 1.0 / float(_st.rate)
	_vehicle_id += 1
	_send(&"send_vehicle", [_vehicle_id, route, _fx_lv()])


## The spent vehicle explodes: splash damage with knockback around it.
func _boom(id: int, at: Vector3) -> void:
	var r := float(_st.radius)
	for e in _enemies():
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		if not e.flyer and (e as Node3D).global_position.distance_to(at) <= r:
			dealt += int(_st.blast * _boost)
			e.apply_hit(int(_st.blast * _boost), TowerRules.shooter_id(pad), at, true)
	_send(&"vehicle_boom", [id, at])


## Every peer: a vehicle sets off along `route` (it moves the same way everywhere).
@rpc("authority", "call_local", "reliable")
func send_vehicle(id: int, route: PackedVector3Array, lv: int) -> void:
	var node := _vehicle_model(lv)
	_fx_add(node)
	node.global_position = route[0] + Vector3(0, -EMERGE_DEPTH, 0)   # it rises out of the hatch
	var bar := HpBar3D.new().setup(1.3, "", 0.0045)   # its ramming left: how far it will get
	bar.position.y = 2.1
	node.add_child(bar)
	bar.set_hp(int(_st.dmg), int(_st.dmg))
	_vehicles[id] = {"node": node, "route": route, "seg": 1, "hp": int(_st.dmg), "shell": 0.5, "lv": lv, "bar": bar}
	_hatch().set_meta("open_until", Time.get_ticks_msec() + 3000)
	_snd("build", route[0], -6.0)


## Every peer: a vehicle's bar (the host keeps what it has left).
@rpc("authority", "call_local", "reliable")
func vehicle_hp(id: int, hp: int) -> void:
	var v: Dictionary = _vehicles.get(id, {})
	if is_instance_valid(v.get("bar")):
		(v.bar as HpBar3D).set_hp(hp, int(_st.dmg))


@rpc("authority", "call_local", "reliable")
func vehicle_boom(id: int, at: Vector3) -> void:
	var v: Dictionary = _vehicles.get(id, {})
	if not v.is_empty() and is_instance_valid(v.node):
		(v.node as Node3D).queue_free()
	_vehicles.erase(id)
	_explosion(at + Vector3(0, 0.6, 0), Color("ffb347"), float(_st.get("radius", 2.0)), true)
	_snd("thud", at, 0.0)


## Every peer: drive each vehicle along its route at the tower's speed (bouncing a little on its wheels).
func _drive(delta: float) -> void:
	_hatch_anim(delta)
	for id in _vehicles.keys():
		var v: Dictionary = _vehicles[id]
		var n: Node3D = v.node
		if not is_instance_valid(n):
			continue
		var route: PackedVector3Array = v.route
		var seg := int(v.seg)
		if seg >= route.size():
			v.done = true
			continue
		var target := route[seg]
		var to := target - n.global_position
		to.y = 0.0
		var step := float(_st.get("speed", 6.0)) * delta
		if n.global_position.y < -0.02:   # still coming up the hatch ramp: creep while it rises
			n.global_position.y = move_toward(n.global_position.y, 0.0, 1.1 * delta)
			step *= 0.22
		if to.length() <= step:
			n.global_position = Vector3(target.x, n.global_position.y, target.z)
			v.seg = seg + 1
		else:
			n.global_position += to.normalized() * step
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
		(n.get_child(0) as Node3D).position.y = absf(sin(_t * 18.0 + id)) * 0.03


const EMERGE_DEPTH := 1.4
## The tank's shell (user: "fast, straight shot to the enemy and explodes same as the airplanes"): it flies
## straight in SHELL_SEC and blows up like the Bomber Wing's bombs, hurting all within SHELL_SPLASH m.
const SHELL_SEC := 0.16
const SHELL_SPLASH := 1.8


## The garage hatch in front of the store (one, shared by every garage): a dark pit with hazard-striped
## edges and two doors that swing up while a vehicle comes out. It forms each night and is gone by day.
func _hatch() -> Node3D:
	var root := _fx_root()
	var h := root.get_node_or_null("GarageHatch") as Node3D
	if h:
		return h
	h = Node3D.new()
	h.name = "GarageHatch"
	root.add_child(h)
	h.global_position = stage.hatch_pos() if stage else RamRules.HATCH
	h.scale = Vector3(0.05, 1, 0.05)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("07070a")
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box_child(h, Vector3(0, -0.7, 0), Vector3(1.9, 1.4, 2.8), dark)          # the pit
	var glow := StandardMaterial3D.new()   # a ramp lit from below
	glow.albedo_color = Color("ffb347")
	glow.emission_enabled = true
	glow.emission = Color("ffb347")
	glow.emission_energy_multiplier = 1.5
	_box_child(h, Vector3(0, -1.2, -0.6), Vector3(1.4, 0.05, 1.2), glow)
	for side in [-1, 1]:   # hazard-striped rims
		for k in 7:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("ffd166") if k % 2 == 0 else Color("1f1a1a")
			_box_child(h, Vector3(side * 1.05, 0.03, -1.5 + k * 0.5), Vector3(0.2, 0.08, 0.5), m)
			_box_child(h, Vector3(-1.05 + (k / 6.0) * 2.1, 0.03, side * 1.5), Vector3(0.32, 0.08, 0.2), m)
	var door := StandardMaterial3D.new()
	door.albedo_color = Color("5b6168")
	door.metallic = 0.6
	door.roughness = 0.4
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "Door%d" % (side + 1)
		pivot.position = Vector3(side * 0.95, 0.06, 0)
		h.add_child(pivot)
		_box_child(pivot, Vector3(-side * 0.475, 0, 0), Vector3(0.95, 0.06, 2.8), door)
	var light := OmniLight3D.new()
	light.light_color = Color("ffb347")
	light.light_energy = 0.0
	light.omni_range = 4.0
	light.position = Vector3(0, 0.3, 0)
	light.name = "Light"
	h.add_child(light)
	return h


func _box_child(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Every peer: the hatch grows open at night (shrinks away by day); its doors swing up while a vehicle
## comes out, with a warm light from the pit.
func _hatch_anim(delta: float) -> void:
	var h := _hatch()
	var night: bool = stage != null or GameState.s.get("phase", "") == "night"
	var k := 1.0 - exp(-3.0 * delta)
	h.scale = h.scale.lerp(Vector3.ONE if night else Vector3(0.05, 1, 0.05), k)
	h.visible = night or h.scale.x > 0.1
	var open := night and Time.get_ticks_msec() < int(h.get_meta("open_until", 0))
	for side in [-1, 1]:
		var d := h.get_node("Door%d" % (side + 1)) as Node3D
		d.rotation.z = lerp_angle(d.rotation.z, (-side * 1.9) if open else 0.0, 1.0 - exp(-6.0 * delta))
	(h.get_node("Light") as OmniLight3D).light_energy = lerpf((h.get_node("Light") as OmniLight3D).light_energy, 2.5 if open else 0.0, k)


## Car (level 1), jeepney (2), tank (Tangke), giant painted jeepney (Monster Jeep): boxes, facing +Z.
func _vehicle_model(lv: int) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var parts: Array = []
	match lv:
		1:   # a little red car
			parts = [[Vector3(0, 0.35, 0), Vector3(0.9, 0.35, 1.5), Color("d8352f")], [Vector3(0, 0.65, -0.1), Vector3(0.8, 0.3, 0.8), Color("bfe3f2")]]
		2:   # a jeepney: long, chrome front, a colorful roof sign
			parts = [[Vector3(0, 0.5, 0), Vector3(1.1, 0.6, 2.4), Color("f2c94c")], [Vector3(0, 0.9, -0.1), Vector3(1.15, 0.2, 2.2), Color("3a7bd5")],
				[Vector3(0, 0.55, 1.22), Vector3(1.0, 0.4, 0.1), Color("d9d9d9")], [Vector3(0, 1.08, 0.9), Vector3(0.9, 0.18, 0.1), Color("d8352f")]]
		3:   # Tangke: an olive tank with a turret and a long barrel
			parts = [[Vector3(0, 0.4, 0), Vector3(1.4, 0.5, 2.2), Color("5b6340")], [Vector3(0, 0.85, -0.1), Vector3(0.9, 0.4, 1.0), Color("4a5233")],
				[Vector3(0, 0.88, 0.9), Vector3(0.14, 0.14, 1.4), Color("2b2f37")], [Vector3(-0.72, 0.25, 0), Vector3(0.18, 0.4, 2.3), Color("2b2f37")],
				[Vector3(0.72, 0.25, 0), Vector3(0.18, 0.4, 2.3), Color("2b2f37")]]
		_:   # Monster Jeep: a giant armored jeepney on huge wheels
			parts = [[Vector3(0, 1.0, 0), Vector3(1.8, 0.9, 3.4), Color("3a7bd5")], [Vector3(0, 1.55, -0.1), Vector3(1.85, 0.25, 3.2), Color("ffd166")],
				[Vector3(0, 1.0, 1.75), Vector3(1.7, 0.6, 0.15), Color("d9d9d9")], [Vector3(0, 1.75, 1.2), Vector3(1.4, 0.25, 0.1), Color("7dff9a")]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = p[2]
		mat.roughness = 0.5
		bm.material = mat
		mi.mesh = bm
		mi.position = p[0]
		body.add_child(mi)
	var wheel_y := 0.18 if lv < 4 else 0.45
	var wheel_r := 0.18 if lv < 4 else 0.45
	if lv != 3:
		for x in [-0.5, 0.5]:
			for z in [-0.6, 0.6]:
				var w := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = wheel_r
				cm.bottom_radius = wheel_r
				cm.height = 0.16
				var wm := StandardMaterial3D.new()
				wm.albedo_color = Color("1f1a1a")
				cm.material = wm
				w.mesh = cm
				w.rotation.z = PI * 0.5
				w.position = Vector3(x * (1.0 if lv < 4 else 2.0), wheel_y, z * (1.0 if lv < 4 else 2.2))
				body.add_child(w)
	var light := OmniLight3D.new()   # headlights on the lane
	light.light_color = Color("fff1c2")
	light.light_energy = 1.5
	light.omni_range = 4.0
	light.position = Vector3(0, 0.6, 1.4)
	body.add_child(light)
	return root


## The tanods go home when the night ends (user: "tanods ... get stuck and bugged out even on morning, clean
## them up when night is over"): every peer drops them and their lamp; the next night musters them again.
func _clear_troops() -> void:
	if not _troops.is_empty():
		print("TROOPS cleared %d at %s" % [_troops.size(), GameState.s.get("phase", "")])   # playtest log: none left at dawn
	for tr in _troops:
		_drop_troop(tr)
	_troops.clear()
	if _lamp and is_instance_valid(_lamp):
		_lamp.queue_free()
	_lamp = null
	_rally = Vector3.INF


## Puts a tanod's body on once the worker has built it: true when it is on. The kali stick goes in its right
## fist.
func _dress_troop(tr: Dictionary) -> bool:
	if tr.model != null:
		return true
	var m := ModelTemplates.take(str(tr.body)) as Node3D
	if m == null:
		return false
	m.scale = Vector3.ONE * 0.95
	var stick := MeshInstance3D.new()
	stick.mesh = _kali_mesh()
	stick.rotation.x = -PI * 0.5   # out of the fist forward (the Gun pivot is turned half round): up and forward as the arm rises
	stick.position = Vector3(0, 0, 0.24)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.get_node("Torso/ArmR/Gun").add_child(stick)
	(tr.node as Node3D).add_child(m)
	tr.model = m
	return true


## A tanod leaves: its node goes, and its body too if the worker is still on it (nobody will take it).
func _drop_troop(tr: Dictionary) -> void:
	if tr.model == null:
		ModelTemplates.forget(str(tr.body))
	if is_instance_valid(tr.node):
		(tr.node as Node3D).queue_free()


## The rattan kali stick, one mesh for every tanod.
static func _kali_mesh() -> CylinderMesh:
	if _kali == null:
		_kali = CylinderMesh.new()
		_kali.top_radius = 0.022
		_kali.bottom_radius = 0.026
		_kali.height = 0.62
		_kali.radial_segments = 6
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("9a6a32")
		_kali.material = sm
	return _kali


## Night (or the armory's stage, always a night): the tanods, vehicles and lamps only exist then.
func _is_night() -> bool:
	return stage != null or str(GameState.s.get("phase", "")) == "night"


func _exit_tree_vehicles() -> void:
	for id in _vehicles:
		if is_instance_valid(_vehicles[id].node):
			(_vehicles[id].node as Node3D).queue_free()


## The lane spot the tanods hold: the nearest open lane point within range (on every peer the same).
func _rally_point() -> Vector3:
	var r: Dictionary = stage.rally(global_position, float(_st.range)) if stage \
		else RamRules.rally(GameState.s.get("night", {}).get("lanes", []), global_position, float(_st.range))
	if r.pos != Vector3.INF:
		_rally_dir = r.dir
	return r.pos


## Every peer: keep one tanod per troop slot, standing in a short line across the lane at the rally point
## (stepping to their creature when fighting), facing down the lane; hidden while down.
func _troops_show(delta: float) -> void:
	var n := int(_st.get("troops", 1))
	if _rally == Vector3.INF or Engine.get_process_frames() % 60 == 0:
		_rally = _rally_point()
	while _troops.size() < n:
		# Barangay tanods: men in white shirts, navy caps, some with a mustache, a rattan kali stick in the
		# right hand (user: "tanods should look like tanod males with stick or what you call kali stick").
		var look := CharacterBuilder.random_look(pad * 31 + _troops.size() * 7)
		look.shirt = Color("f4f4f4")
		look.trim = Color("1f2a4a")
		look.long_hair = false
		look.skirt = false
		look.cap = Color("1f2a4a")
		look.mustache = _troops.size() % 2 == 0
		# The body is built on ModelTemplates' worker (a person is 15-25 ms on a PC, far more on a phone, and a
		# barracks musters up to five at once: at every dusk, and when one is built or upgraded mid-night). The
		# tanod stays hidden until it is on (_dress_troop), a frame or two.
		_tanod_seq += 1
		var body := "tanod:%d" % _tanod_seq
		ModelTemplates.order(body, CharacterBuilder.build_look.bind(look))
		var t := Node3D.new()
		t.visible = false
		var vest := MeshInstance3D.new()   # a TANOD vest
		var vb := BoxMesh.new()
		vb.size = Vector3(0.68, 0.44, 0.4)
		var vm := StandardMaterial3D.new()
		vm.albedo_color = Color("2f5d43")
		vb.material = vm
		vest.mesh = vb
		vest.position = Vector3(0, 0.74, 0)
		t.add_child(vest)
		t.add_to_group(_blockers())
		t.set_meta("hp", int(_st.hp))
		var bar := HpBar3D.new().setup(0.8, "", 0.004)   # every peer: how long this tanod holds
		bar.position.y = 2.05
		t.add_child(bar)
		bar.set_hp(int(_st.hp), int(_st.hp))
		_fx_add(t)
		t.global_position = global_position
		_troops.append({"node": t, "hp": int(_st.hp), "cd": 0.0, "down": 0.0, "slot": _troops.size(), "bar": bar,
				"body": body, "model": null})
	while _troops.size() > n:
		_drop_troop(_troops.pop_back())
	for tr in _troops:
		if is_instance_valid(tr.node) and _dress_troop(tr):
			(tr.node as Node3D).visible = float(tr.down) <= 0.0
	if _rally == Vector3.INF:
		return
	if _lamp == null:   # a warm post lamp so the squad reads at night
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color("ffe2a8")
		_lamp.light_energy = 2.2
		_lamp.omni_range = 5.5
		_fx_add(_lamp)
	_lamp.global_position = _rally + Vector3(0, 2.6, 0)
	var across := Vector3(-_rally_dir.z, 0, _rally_dir.x)
	for tr in _troops:
		var node: Node3D = tr.node
		if not is_instance_valid(node) or tr.model == null:
			continue   # its body is not on yet
		var spot := _rally + across * ((float(tr.slot) - (n - 1) * 0.5) * 0.9)
		var goal: Vector3 = tr.get("fight", spot)
		var to := goal - node.global_position
		to.y = 0.0
		var face := _rally_dir
		if to.length() > 0.05:
			node.global_position += to.normalized() * minf(to.length(), 3.5 * delta)
			if to.length() > 0.3:
				face = to
		node.rotation.y = lerp_angle(node.rotation.y, atan2(face.x, face.z), 1.0 - exp(-10.0 * delta))
		var model: Node3D = tr.model
		var arm := model.get_node_or_null("Torso/ArmR") as Node3D
		var off := model.get_node_or_null("Torso/ArmL") as Node3D
		if arm:
			# One swing per attack; each tanod a little out of step so the squad does not chop in unison.
			var fighting: bool = tr.has("fight")
			var swing := TowerRules.kali_swing(_t * float(_st.rate) + float(tr.slot) * 0.37) if fighting else -0.35
			arm.rotation.x = swing if fighting else lerpf(arm.rotation.x, swing, 1.0 - exp(-8.0 * delta))
			if off:
				off.rotation.x = lerpf(off.rotation.x, -0.7 if fighting else 0.0, 1.0 - exp(-8.0 * delta))   # guard hand up


## Host: tanods fight the nearest creature within 1.6 m of their post (creatures stop for them: they are in
## the "troops" group the creatures target); a tanod with no health falls and returns after RESPAWN.
func _troops_host(delta: float) -> void:
	var enemies := _enemies()
	for tr in _troops:
		var node: Node3D = tr.node
		if not is_instance_valid(node):
			continue
		if float(tr.down) > 0.0:
			tr.down = float(tr.down) - delta
			if float(tr.down) <= 0.0:
				tr.hp = int(_st.hp)
				node.set_meta("hp", tr.hp)
				node.global_position = global_position
				_send(&"troop_state", [int(tr.slot), true])
				_send(&"troop_hp", [int(tr.slot), int(tr.hp)])
			continue
		var was := int(tr.hp)
		tr.hp = int(node.get_meta("hp", tr.hp))
		if int(tr.hp) < was:   # creatures do attack the tanods: show every blow (user: "the mobs they should attack bakod or tanods")
			_send(&"fx", ["blockhit", node.global_position, node.global_position, 1])
			_send(&"troop_hp", [int(tr.slot), maxi(0, int(tr.hp))])
		if int(tr.hp) <= 0:
			tr.down = TowerRules.RESPAWN
			tr.erase("fight")
			_send(&"troop_state", [int(tr.slot), false])
			continue
		var best: Node3D = null
		var bd := 2.4
		for e in enemies:
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			var d := (e as Node3D).global_position.distance_to(node.global_position)
			if d < bd and not e.flyer:
				bd = d
				best = e
		if best == null:
			tr.erase("fight")
			continue
		tr.fight = best.global_position - (best.global_position - node.global_position).normalized() * 0.8
		tr.cd = float(tr.cd) - delta
		if bd < 1.5 and float(tr.cd) <= 0.0:
			tr.cd = 1.0 / float(_st.rate)
			_hit(best, int(_st.dmg), best.global_position + Vector3(0, 1.0, 0))


## Every peer: a tanod's health bar (the host keeps its health).
@rpc("authority", "call_local", "reliable")
func troop_hp(slot: int, hp: int) -> void:
	for tr in _troops:
		if int(tr.slot) == slot and is_instance_valid(tr.get("bar")):
			(tr.bar as HpBar3D).set_hp(hp, int(_st.hp))


## Every peer: a tanod falls (poof) or comes back.
@rpc("authority", "call_local", "reliable")
func troop_state(slot: int, up: bool) -> void:
	for tr in _troops:
		if int(tr.slot) == slot:
			tr.down = 0.0 if up else TowerRules.RESPAWN
			if is_instance_valid(tr.node):
				_burst((tr.node as Node3D).global_position + Vector3(0, 0.8, 0), Color("7ee081") if up else Color("d8d2c4"), 10)


## Every peer: the jets loop the figure-eight (evenly spaced along it), banking into the turns.
func _fly(delta: float) -> void:
	var n := int(_st.get("jets", 1))
	while _jets.size() < n:
		var j := _jet_model(_fx_lv())
		_fx_add(j)
		_jets.append(j)
	while _jets.size() > n:
		(_jets.pop_back() as Node3D).queue_free()
	_jet_t += AirRules.rate(float(_st.speed), float(_st.range)) * delta
	for k in _jets.size():
		var j: Node3D = _jets[k]
		var t := _jet_t + TAU * k / float(n)
		var p := global_position + AirRules.lemniscate(t, float(_st.range)) + Vector3(0, AirRules.ALTITUDE + k * 0.6, 0)
		var ahead := global_position + AirRules.lemniscate(t + 0.05, float(_st.range)) + Vector3(0, AirRules.ALTITUDE + k * 0.6, 0)
		j.global_position = p
		var dir := ahead - p
		if dir.length() > 0.001:
			j.look_at(ahead, Vector3.UP, true)
			j.rotate_object_local(Vector3(0, 0, 1), clampf(-dir.normalized().cross(Vector3.UP).y * 3.0, -0.7, 0.7))


## Every peer: this Air Base's jets (TowerManager draws each one's reach under it while selected).
func jets() -> Array:
	return _jets


## Host: each jet hits the nearest creature within its reach (AirRules.ENGAGE) or, as the Bomber Wing,
## fires a missile barrage at it.
func _air_host() -> void:
	if _cd > 0.0:
		return
	_cd = 1.0 / float(_st.rate)
	var enemies := _enemies()
	for j in _jets:
		var under: Vector3 = (j as Node3D).global_position
		var best: Node3D = null
		var bd := INF
		for e in enemies:
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			if not AirRules.in_reach(under, (e as Node3D).global_position):
				continue
			var d := Vector2((e as Node3D).global_position.x - under.x, (e as Node3D).global_position.z - under.z).length()
			if d < bd:
				bd = d
				best = e
		if best == null:
			continue
		var aim: Vector3 = best.aim_point()
		if _st.has("splash"):   # Bomber Wing: a barrage of the tank's fast shells, a beat apart
			var spots := TowerRules.barrage_spots(aim, int(_st.get("missiles", 1)), 1.4)
			for k in spots.size():
				get_tree().create_timer(0.01 + 0.08 * k).timeout.connect(_missile.bind(under, spots[k]))
		else:
			_hit(best, int(_st.dmg), aim)
			_send(&"fx", ["tracer", under, aim, 3 if level >= 3 else 1])


## Host: one Bomber Wing missile from `from` (the jet), flying straight like the tank's shell, exploding at `to`.
func _missile(from: Vector3, to: Vector3) -> void:
	if not is_inside_tree():
		return
	_send(&"fx", ["shell", from, to, 3])
	get_tree().create_timer(SHELL_SEC).timeout.connect(_splash.bind(to, int(_st.dmg), float(_st.splash), 0.0))


## A small jet (gull wings, tail fin, a glowing engine), or a fat bomber, nose along +Z.
func _jet_model(lv: int) -> Node3D:
	var root := Node3D.new()
	var bomber := lv == 4
	var c := Color("ff8a5a") if bomber else Color("8fd3ff")
	var body := Color("c9ced6") if not bomber else Color("5b6340")
	var parts := [[Vector3(0, 0, 0), Vector3(0.3, 0.3, 1.6 if not bomber else 2.0), body],
		[Vector3(0, 0, -0.1), Vector3(1.8 if not bomber else 2.6, 0.06, 0.5), body],
		[Vector3(0, 0.25, -0.7), Vector3(0.06, 0.45, 0.35), body],
		[Vector3(0, 0, -0.84 if not bomber else -1.04), Vector3(0.22, 0.22, 0.1), c]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		bm.material = _emissive(p[2], 3.0) if p[2] == c else null
		if p[2] != c:
			var m := StandardMaterial3D.new()
			m.albedo_color = p[2]
			bm.material = m
		mi.mesh = bm
		mi.position = p[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## Big Bomb: one huge bomb (or, as the Cluster Bomb, five bomblets scattered around the target).
func _fire_bomb(from: Vector3, to: Vector3) -> void:
	_send(&"fx", ["bomb", from, to, _fx_lv()])
	if _st.has("cluster"):
		for k in int(_st.cluster):
			var a := TAU * k / float(_st.cluster)
			var spot := to + Vector3(cos(a), 0, sin(a)) * 2.0
			get_tree().create_timer(1.05 + 0.08 * k).timeout.connect(func() -> void:
				_send(&"fx", ["bomblet", to, spot, 4])
				get_tree().create_timer(0.3).timeout.connect(_splash.bind(spot, int(_st.dmg), float(_st.splash), 0.0)))
	get_tree().create_timer(0.95).timeout.connect(_splash.bind(to, int(_st.dmg), float(_st.splash), float(_st.get("burn", 0.0))))


## Paputok Rack: a lit string flies to the target and bursts into st.pops blasts around it, a beat apart.
func _fire_paputok(from: Vector3, to: Vector3) -> void:
	_send(&"fx", ["string", from, to, _fx_lv()])
	var spots := TowerRules.pop_spots(to, int(_st.pops), float(_st.get("scatter", 1.4)))
	for k in spots.size():
		get_tree().create_timer(0.45 + 0.07 * k).timeout.connect(_pop.bind(spots[k]))


func _pop(at: Vector3) -> void:
	if not is_inside_tree():
		return
	_send(&"fx", ["pop", at, at, _fx_lv()])
	_splash(at, int(_st.dmg), float(_st.splash), float(_st.get("burn", 0.0)))


func _aura() -> void:
	if _cd > 0.0:
		return
	_cd = 1.0 / float(_st.rate)
	var hit_any := false
	var pulse_freeze: bool = _st.has("freeze") and _freeze_cd <= 0.0
	for e in _enemies():
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		if e.global_position.distance_to(_ground()) <= float(_st.range):
			hit_any = true
			e.apply_status("slow", float(_st.slow), 1.2)
			if pulse_freeze:
				e.apply_status("freeze", 0.0, float(_st.freeze))
			_hit(e, int(_st.dmg), e.global_position + Vector3(0, 1.0, 0))
	if hit_any:
		if pulse_freeze:
			_freeze_cd = float(_st.freeze_every)
		_send(&"fx", ["pulse", global_position, global_position, _fx_lv()])


var _star: Label3D
var _star_t := 0.0


## Every peer: a little gold star floats over a tower while a Parol Beacon boosts it (twinkling).
func _boost_star(delta: float) -> void:
	_star_t -= delta
	if _star_t <= 0.0:
		_star_t = 0.5
		if not multiplayer.is_server():   # the host refreshes _boost in _physics_process
			_boost = _beacon_boost()
	var on := _boost > 1.001 and type != "parol"
	if on and _star == null:
		if LOG:
			print("BOOSTED %s pad %d x%.2f" % [type, pad, _boost])
		_star = Label3D.new()
		_star.text = "★"
		_star.font_size = 56
		_star.outline_size = 8
		_star.pixel_size = 0.006
		_star.modulate = Color("ffd166")
		_star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_star.position = Vector3(0, 2.6, 0)
		add_child(_star)
	if _star:
		_star.visible = on
		if on:
			_star.modulate.a = 0.7 + 0.3 * sin(_t * 4.0 + pad)
			_star.position.y = 2.6 + sin(_t * 1.6 + pad) * 0.08


## The damage boost from the parol beacons around this tower (not itself).
func _beacon_boost() -> float:
	var beacons: Array = []
	for t in get_parent().get_children():
		if t != self and t is Tower and (t as Tower).type == "parol":
			var st: Dictionary = (t as Tower)._st
			beacons.append({"pos": (t as Node3D).global_position, "range": float(st.range), "buff": float(st.buff)})
	var blight := FinalBossRules.BLIGHT_DMG if float(status.get("blight", 0.0)) > 0.0 else 1.0
	return TowerRules.boost(beacons, global_position) * blight


## Every peer: build the fence across the lane at the rally point (bamboo poles or sandbags, thorns on the
## Thorn Fence); it is a "troops" target the creatures stop to break (its hp meta).
func _fence_show() -> void:
	if _rally == Vector3.INF or Engine.get_process_frames() % 90 == 0:
		_rally = _rally_point()
	if _rally == Vector3.INF:
		return
	var lv := _fx_lv()
	if _fence and int(_fence.get_meta("lv", 0)) != lv:
		_fence.queue_free()
		_fence = null
	if _fence == null:
		_fence = Node3D.new()
		_fence.set_meta("lv", lv)
		_fence.add_to_group(_blockers())
		_fence.set_meta("hp", int(_st.hp))
		_fence.set_meta("wall", true)
		var sand := lv == 3
		for i in range(-4, 5):
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var mat := StandardMaterial3D.new()
			if sand:
				bm.size = Vector3(0.42, 0.9, 0.5)
				mat.albedo_color = Color("c9b48a").darkened(0.06 * (absi(i) % 2))
				post.position = Vector3(i * 0.4, 0.45, 0)
			else:
				bm.size = Vector3(0.12, 1.25 + 0.12 * (absi(i) % 2), 0.12)
				mat.albedo_color = Color("b5a05a").darkened(0.05 * (absi(i) % 3))
				post.position = Vector3(i * 0.34, bm.size.y * 0.5, 0)
			bm.material = mat
			post.mesh = bm
			_fence.add_child(post)
		if not sand:
			for y in [0.35, 0.9]:   # cross rails
				var rail := MeshInstance3D.new()
				var rb := BoxMesh.new()
				rb.size = Vector3(3.1, 0.08, 0.1)
				var rm := StandardMaterial3D.new()
				rm.albedo_color = Color("8a7a40")
				rb.material = rm
				rail.mesh = rb
				rail.position = Vector3(0, y, 0.08)
				_fence.add_child(rail)
		if lv == 4:   # Thorn Fence: spikes out toward the creatures
			for i in range(-4, 5):
				var sp := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.05
				cm.height = 0.5
				var sm := StandardMaterial3D.new()
				sm.albedo_color = Color("e8e0c0")
				cm.material = sm
				sp.mesh = cm
				sp.rotation.x = PI * 0.5
				sp.position = Vector3(i * 0.34, 0.7, 0.3)
				_fence.add_child(sp)
		# Its health over it, like the tanods and the vehicles (user: "the barricade should have health bar").
		var bar := HpBar3D.new().setup(2.2, "", 0.0045)
		bar.name = "Bar"
		bar.position = Vector3(0, 1.75, 0)
		_fence.add_child(bar)
		bar.set_hp(int(_st.hp), int(_st.hp))
		_fx_add(_fence)
	_fence.global_position = _rally
	_fence.rotation.y = atan2(_rally_dir.x, _rally_dir.z)   # spikes face down the lane, toward the entrance
	_fence.visible = _fence_down <= 0.0


## Host: the fence breaks at 0 health (dust, a crack) and is rebuilt after `rebuild` s; the Thorn Fence
## pricks the creatures hitting it.
func _fence_host(delta: float) -> void:
	if _fence == null:
		return
	if _fence_down > 0.0:
		_fence_down -= delta
		if _fence_down <= 0.0:
			_fence.set_meta("hp", int(_st.hp))
			_send(&"fence_state", [true])
			_send(&"fence_hp", [int(_st.hp)])
		return
	var hp := int(_fence.get_meta("hp", 0))
	if hp <= 0:
		_fence_down = float(_st.rebuild)
		_send(&"fence_state", [false])
		return
	if hp < _fence_hp_seen:
		_send(&"fx", ["blockhit", _fence.global_position, _fence.global_position, 0])
		_send(&"fence_hp", [hp])
	_thorn_cd -= delta
	if int(_st.dmg) > 0 and hp < _fence_hp_seen and _thorn_cd <= 0.0:
		_thorn_cd = 1.0
		for e in _enemies():
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			if not e.flyer and (e as Node3D).global_position.distance_to(_fence.global_position) < 1.8:
				_hit(e, int(_st.dmg), (e as Node3D).global_position + Vector3(0, 0.9, 0))
	_fence_hp_seen = hp


## Every peer: the fence's health bar.
@rpc("authority", "call_local", "reliable")
func fence_hp(hp: int) -> void:
	var bar := _fence.get_node_or_null("Bar") as HpBar3D if _fence else null
	if bar:
		bar.set_hp(hp, int(_st.hp))


## Every peer: the fence breaks (splinters) or stands again (a little dust).
@rpc("authority", "call_local", "reliable")
func fence_state(up: bool) -> void:
	_fence_down = 0.0 if up else float(_st.rebuild)
	if LOG:
		print("FENCE %s t=%.1f" % ["up" if up else "broken", Time.get_ticks_msec() / 1000.0])
	if _fence:
		_fence.visible = up
		_burst(_fence.global_position + Vector3(0, 0.6, 0), Color("b5a05a") if not up else Color("d8d2c4"), 14)
		_snd("thud" if not up else "build", _fence.global_position, -2.0)


## Lechon Pit (host): once a second, singe and ignite every ground creature in range; with `spread`, any
## burning creature also ignites the creatures within `spread` meters of it.
func _pit_host() -> void:
	if _cd > 0.0:
		return
	_cd = 1.0 / float(_st.rate)
	var enemies := _enemies()
	var lit: Array = []
	for e in enemies:
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		var g := (e as Node3D).global_position
		if Vector2(g.x - _ground().x, g.z - _ground().z).length() <= float(_st.range):
			lit.append(e)   # everything inside the coal ring catches fire, flyers too (user: "anything within will burn")
	if _st.has("spread"):
		var burning: Array = enemies.filter(func(e): return _alive(e) and not e.flyer and float(e.get("_burn_t")) > 0.0)
		for e in enemies:
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			if e.flyer or e in lit:
				continue
			for b in burning:
				if b != e and (b as Node3D).global_position.distance_to((e as Node3D).global_position) <= float(_st.spread):
					lit.append(e)
					break
	for e in lit:
		e.apply_status("burn", float(_st.fire) * _boost, TowerRules.FIRE_SEC, TowerRules.shooter_id(pad))
		if not e.flyer and (e as Node3D).global_position.distance_to(_ground()) <= float(_st.range):
			_hit(e, int(_st.dmg), (e as Node3D).global_position + Vector3(0, 0.9, 0))
	if not lit.is_empty():
		_send(&"fx", ["embers", global_position, (lit[0] as Node3D).global_position, _fx_lv()])


## Kampanaryo (host): ring when a ground creature is in range: every ground creature in range is hit,
## stunned and thrown back (TowerRules.bell_push). _thrown counts the rings each creature has taken here.
var _thrown := {}


func _bell_host() -> void:
	if _cd > 0.0:
		return
	var hit: Array = []
	for e in _enemies():
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		if not e.flyer and (e as Node3D).global_position.distance_to(_ground()) <= float(_st.range):
			hit.append(e)
	if hit.is_empty():
		return
	_cd = 1.0 / float(_st.rate)
	for e in hit:
		e.apply_status("freeze", 0.0, float(_st.stun))
		var d := int(round(int(_st.dmg) * _boost))
		dealt += d
		e.apply_hit(d, TowerRules.shooter_id(pad), e.aim_point())   # the number shows on the creature
		# Thrown back down its lane: the whole way for its first `repels` rings here, then only a nudge.
		var id: int = e.get_instance_id()
		var n := int(_thrown.get(id, 0))
		var m := TowerRules.bell_push(_st, float(e._s["knock"]), n)
		e.knock_back(m, global_position)
		if LOG:
			print("BELL %s ring %d on it: thrown %.1f m" % [e.type, n + 1, m])
		_thrown[id] = n + 1
	_send(&"fx", ["bell", global_position, global_position, _fx_lv()])


## Parol Beacon (host): once a second its glow slows flyers in range (from level 3).
func _parol_host() -> void:
	if _cd > 0.0 or not _st.has("slow"):
		return
	_cd = 1.0
	for e in _enemies():
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		if e.flyer and (e as Node3D).global_position.distance_to(_ground()) <= float(_st.range):
			e.apply_status("slow", float(_st.slow), 1.3)


func _hit(e: Node3D, dmg: int, at: Vector3) -> void:
	dmg = int(round(dmg * _boost))
	if is_instance_valid(e) and e.has_method("apply_hit"):
		dealt += dmg
		e.apply_hit(dmg, TowerRules.shooter_id(pad), at)


func _splash(at: Vector3, dmg: int, radius: float, burn: float) -> void:
	for e in _enemies():
		if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
		if e.flyer and not TowerRules.hits_air(type):
			continue
		if e.aim_point().distance_to(at) <= radius:   # a flyer's body, not its node far below it
			_hit(e, dmg, e.global_position + Vector3(0, 1.0, 0))
			if burn > 0.0:
				e.apply_status("burn", burn, 3.0, TowerRules.shooter_id(pad))


func _chain_targets(first: Node3D, enemies: Array, count: int) -> Array:
	var out := [first]
	var last := first
	while out.size() < count:
		var best: Node3D = null
		var bd := 3.2
		for e in enemies:
			if not _alive(e): continue   # killed earlier this frame (the snapshot is shared)
			if e in out:
				continue
			var d: float = e.global_position.distance_to(last.global_position)
			if d < bd:
				bd = d
				best = e
		if best == null:
			break
		out.append(best)
		last = best
	return out


## One shared list of live, visible creatures per (process, physics) frame: every tower used to scan the
## Enemies node and allocate its own. Towers only read the list; a creature that dies during the frame
## (a tower killed it) makes the next caller rebuild it, so nobody aims at a corpse.
static var _snap: Array = []
## The same creatures as plain arrays (positions, progress, hp, flyer flag), so picking a target reads
## numbers instead of building a Dictionary per creature per tower.
static var _snap_pos := PackedVector3Array()
static var _snap_prog := PackedFloat64Array()
static var _snap_hp := PackedFloat64Array()
static var _snap_air := PackedByteArray()
static var _snap_frame := Vector2i(-1, -1)


## Built once per (render, physics) frame pair and shared by every tower. A creature that dies or is freed after that
## is skipped when picking (see _pick_snap), so nobody aims at a corpse.
func _enemies() -> Array:
	if stage:
		return stage.creatures()
	var frame := Vector2i(Engine.get_process_frames(), Engine.get_physics_frames())   # a pair: render-frame callers must not see nodes freed since
	if frame == _snap_frame:
		return _snap
	var root := get_tree().current_scene.get_node_or_null(ENEMIES_PATH)
	var out := []
	var pos := PackedVector3Array()
	var prog := PackedFloat64Array()
	var hp := PackedFloat64Array()
	var air := PackedByteArray()
	if root:
		for e in root.get_children():
			if e.visible and e.get("health") and not e.health.is_dead() and not e.untargetable and not e.veiled:
				out.append(e)
				pos.append(e.global_position)
				prog.append(float(e.progress))
				hp.append(float(e.health.hp))
				air.append(1 if e.flyer else 0)
	_snap = out
	_snap_pos = pos
	_snap_prog = prog
	_snap_hp = hp
	_snap_air = air
	_snap_frame = frame
	return out


## Is this snapshot entry still a live creature? The snapshot is built once per frame, so anything that
## iterates it must skip the ones killed (or freed) since: use this in every loop over _enemies().
static func _alive(e: Variant) -> bool:   # untyped: a typed parameter refuses a freed object before the check
	return is_instance_valid(e) and not e.health.is_dead()


const NO_TAKEN := {}   # shared empty default for _pick_snap (no allocation per call)


## The target choice (TowerRules.pick_target_arrays) over the shared snapshot. `taken` holds snapshot indices
## to leave out. A creature that died or was freed since the snapshot is never chosen: the next best is.
func _pick_snap(range_m: float, mode: String, air_ok: bool, taken := NO_TAKEN) -> int:
	if stage:
		return stage.pick(_ground(), range_m, mode, air_ok, taken)
	_enemies()
	var skip: Dictionary = taken
	var own := false   # `skip` is a private copy once a dead winner has to be added to it
	while true:
		var i := TowerRules.pick_target_arrays(_snap_pos, _snap_prog, _snap_hp, _snap_air, _ground(), range_m, mode, air_ok, skip)
		if i < 0 or _alive(_snap[i]):
			return i
		if not own:
			skip = taken.duplicate()
			own = true
		skip[i] = true
	return -1


# ------------------------------------------------------------------ effects (every peer)

@rpc("authority", "call_local", "unreliable")
func fx(kind: String, from: Vector3, to: Vector3, lv: int) -> void:
	if _head and kind not in ["pulse", "orb", "blockhit", "shell"]:
		var flat := Vector3(to.x, _head.global_position.y, to.z)
		if flat.distance_to(_head.global_position) > 0.1:
			_head.look_at(flat, Vector3.UP, true)
	match kind:
		"tracer":
			var c := Color("9dff6a") if lv == 4 else (Color("3ff7ff") if lv == 3 else Color("ffd27a"))
			_streak(from, to, c, 0.1 if lv == 4 else (0.07 if lv == 3 else 0.05), 0.12 if lv == 4 else 0.06)
			_flash(from, c, 0.22 if lv == 4 else 0.14)
			_snd("shoot", from, -6.0 if lv == 4 else (-12.0 if lv < 3 else -14.0))
		"orb":
			_projectile(from, to, Color("ff8a2a") if lv == 4 else Color("c58bff"), 0.24 if lv == 4 else 0.18, 0.3, false)
			_snd("magic", from, -8.0)
		"ball":
			if _barrel:   # the barrel points up the arc the ball is about to fly
				_barrel.rotation.x = -TowerModels.lob_pitch(from.distance_to(to))
			_projectile(from, to, Color("1d1b1f") if lv < 3 else (Color("ff5a1a") if lv == 4 else Color("ff6a1a")), 0.22 if lv != 3 else 0.35, 0.55, true)
			_flash(from, Color("ffb347"), 0.25 if lv < 4 else 0.4)
		"meteor":
			_projectile(from, to, Color("ff6a1a"), 0.6, 0.7, false, true)
			_snd("magic", to, -4.0)
		"bomb":
			_projectile(from, to, Color("1a1a20") if lv < 3 else Color("ff3d2e"), 0.32 + 0.08 * lv, 0.95, true, lv >= 3)
			_flash(from, Color("ffb347"), 0.35)
			_snd("thud", from, -2.0)
		"bomblet":
			_projectile(from, to, Color("ffd166"), 0.16, 0.3, true)
		"string":   # the lit firecracker string, lobbed
			_projectile(from, to, Color("e0302a"), 0.14, 0.45, true)
			_snd("shoot", from, -14.0)
		"pop":   # one firecracker: a small flash and red and gold sparks
			_flash(to, Color("ffd166") if lv >= 3 else Color("ffb347"), 0.3)
			_burst(to + Vector3(0, 0.3, 0), Color("ff3b2e") if (int(to.x * 10.0) % 2) == 0 else Color("ffd166"), 5)
			_snd("shoot", to, -16.0)
		"shell":   # the tank: a muzzle blast, a straight fast round with a hot trail, a bomb's explosion
			_flash(from, Color("ffd27a"), 0.35)
			_streak(from, to, Color("ffd27a"), 0.06, 0.12)
			_projectile(from, to, Color("ffb347"), 0.13, SHELL_SEC, false, false, SHELL_SPLASH)
			_snd("thud", from, -4.0)
		"embers":   # sparks fly from the coals to the creature
			_burst(from + Vector3(0, 0.6, 0), Color("ff7a1a") if lv < 3 else Color("ffd23a"), 8)
			_burst(to + Vector3(0, 0.9, 0), Color("ff5a1a"), 6)
			_snd("zap", from, -18.0)
		"bell":   # a ring: the bell swings, two golden shockwaves roll out
			_swing = 1.0
			var c := TowerModels.evolve_color("kampana", "b" if lv == 4 else "a") if lv >= 3 else Color("ffd166")
			_pulse(from, c, float(_st.range))
			get_tree().create_timer(0.18).timeout.connect(_pulse.bind(from, c.lightened(0.3), float(_st.range) * 0.7))
			_snd("bell", from, -2.0 if lv == 4 else -6.0)
			_snd("thud", from, -10.0)
		"blockhit":   # a creature landed a blow on a tanod (lv 1) or the fence (lv 0): splinters or a blue flash
			_burst(to + Vector3(0, 0.8, 0), Color("c9b26a") if lv == 0 else Color("6fa8ff"), 5)
			_snd("thud", to, -14.0)
		"pulse":
			_pulse(from, Color("b6ff8f") if lv == 4 else (Color("8fe3ff") if lv == 3 else Color("fff8e8")), float(_st.range))
			_snd("chime", from, -12.0)


@rpc("authority", "call_local", "unreliable")
func fx_chain(points: PackedVector3Array) -> void:
	_snd("zap", points[0], -6.0)
	var lines: Array = []
	for i in range(1, points.size()):
		lines.append(TowerRules.bolt_points(points[i - 1], points[i], randi()))
		_flash(points[i], Color("bff4ff"), 0.32)
		_light(points[i], Color("7df9ff"), 2.5, 0.18)
	var mi := FxKit.bolt(lines, Color("3fd8ff"), 0.5)
	_fx_add(mi)
	FxKit.play(mi, 0.18)


func _fx_root() -> Node:
	return stage.fx_root() if stage else get_tree().current_scene


## Network effects: an RPC to every peer in the game, a plain call in the armory's stage (nothing to send).
func _send(method: StringName, args: Array) -> void:
	if stage:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


## A sound at `at` in the game's world; in the stage, a quieter one with no place (the stage is not that world).
func _snd(name: String, at: Variant = null, volume_db := 0.0) -> void:
	Snd.play(self, name, null if stage else at, volume_db - (8.0 if stage else 0.0))


## The group creatures attack on their way (tanods, fences). A stage's own group, so the night's creatures
## never go for the armory's tanods.
func _blockers() -> String:
	return "stage_troops" if stage else "troops"


## Adds an effect (projectile, flash, vehicle, beam) to the scene; on Smooth graphics it casts no shadow.
func _fx_add(n: Node) -> void:
	FxShadows.trim(n)
	_fx_root().add_child(n)


func _emissive(c: Color, energy := 5.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


func _streak(a: Vector3, b: Vector3, c: Color, thick: float, life: float) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var mi := FxKit.tracer(c, 1.0, 1.0)
	_fx_add(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP if absf((b - a).y / length) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(thick * 3.0, thick * 3.0, length)   # the bright thread is about a third of the ribbon
	FxKit.play(mi, life)


func _flash(at: Vector3, c: Color, size: float) -> void:
	var mi := FxKit.orb("flash", c, size * 2.4)
	_fx_add(mi)
	mi.global_position = at
	FxKit.play(mi, 0.12)


const DARK_BALL := 0.2   # a projectile color darker than this is an iron ball or a bomb, not a glowing orb


## `boom_r` > 0: on arrival it explodes like a bomb with that radius, whatever its flight.
func _projectile(a: Vector3, b: Vector3, c: Color, size: float, travel: float, arc: bool, meteor := false, boom_r := 0.0) -> void:
	var mi: MeshInstance3D
	if c.get_luminance() < DARK_BALL:   # iron balls and bombs: the solid ball itself, with a lit fuse
		mi = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = size
		sm.height = size * 2.0
		sm.material = _emissive(c, 3.0)
		mi.mesh = sm
		var fuse := FxKit.orb("fire", Color("ff9a3a"), size * 0.9)
		fuse.position = Vector3(0, size, 0)
		mi.add_child(fuse)
	else:
		mi = FxKit.orb("fire" if meteor or c.h < 0.14 or c.h > 0.95 else "magic", c, size * 2.0)
	_fx_add(mi)
	mi.global_position = a
	var tw := mi.create_tween()
	var last := [0.0]
	tw.tween_method(func(t: float) -> void:
		var p := a.lerp(b, t)
		if arc:
			p.y += sin(t * PI) * TowerModels.lob_height(a.distance_to(b))
		mi.global_position = p
		# A trail of embers (fire for arcs and meteors, sparkles for magic).
		if t - last[0] > 0.06:
			last[0] = t
			_ember(p, c if not arc else Color("ffb347"), size * (1.4 if meteor else 0.9)), 0.0, 1.0, travel)
	tw.tween_callback(func() -> void:
		if boom_r > 0.0:
			_explosion(b, c, boom_r, true)
		elif arc or meteor:
			_explosion(b, c, size * (5.0 if meteor else 3.2), meteor or level >= 3)
		else:
			_burst(b, Color("e3c7ff"), 8)
			_pulse(b, c, 0.9)
		mi.queue_free())


## A fading glowing puff left behind a projectile.
func _ember(at: Vector3, c: Color, size: float) -> void:
	var mi := FxKit.orb("ember", c, size)
	_fx_add(mi)
	mi.global_position = at
	FxKit.play(mi, 0.35)


## A short burst of light (explosions, lightning).
func _light(at: Vector3, c: Color, energy: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = 6.0
	_fx_add(l)
	l.global_position = at + Vector3(0, 0.6, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(l.queue_free)


## A real explosion: a fireball that swells and fades, a shockwave ring, flying debris, a flash of light,
## a boom and screen shake; `scorch` leaves a burnt patch on the ground for a few seconds.
func _explosion(at: Vector3, c: Color, radius: float, scorch: bool) -> void:
	_snd("boom", at, -2.0 if scorch else -4.0)
	var w := _fx_root()
	if w and w.has_method("shake_at"):
		w.shake_at(at, 0.9 if scorch else 0.4)
	var hot := c if c.get_luminance() >= DARK_BALL else Color("ff8a2a")   # an iron ball's blast is fire, not iron
	var ball := FxKit.orb("fireball", hot, radius * 1.15)
	_fx_add(ball)
	ball.global_position = at + Vector3(0, radius * 0.45, 0)
	FxKit.play(ball, 0.6)
	_pulse(at - Vector3(0, 0.75, 0), hot.lightened(0.3), radius * 1.4)
	_burst(at, hot.lightened(0.2), 26 if scorch else 16)
	_burst(at, Color("3a332e"), 10)   # smoke and dirt
	_light(at, hot, 6.0 if scorch else 3.5, 0.35)
	if scorch:
		var burn := FxKit.ground("scorch", Color("ff5a1a"), radius)
		_fx_add(burn)
		burn.global_position = Vector3(at.x, 0.03, at.z)
		FxKit.play(burn, 4.0)


## Little cubes flying out (explosions, level-ups).
func _burst(at: Vector3, c: Color, n: int) -> void:
	var mi := FxKit.bits(c, n)
	_fx_add(mi)
	mi.global_position = at
	mi.rotation.y = randf() * TAU
	FxKit.play(mi, 0.45)


func _pulse(at: Vector3, c: Color, radius: float) -> void:
	var mi := FxKit.ground("shock", c, radius)
	_fx_add(mi)
	mi.global_position = at + Vector3(0, 0.15, 0)
	FxKit.play(mi, 0.55)


# ------------------------------------------------------------------ the final boss's statuses and purify

## Every peer, from the host: one of the final boss's skills landed on this tower (a ward shrugs it off).
@rpc("authority", "call_local", "reliable")
func afflict(skill: String) -> void:
	if LOG:
		print("AFFLICT %s pad %d %s ward=%.1f" % [type, pad, skill, float(status.get("ward", 0.0))])
	if FinalBossRules.afflict(status, skill):
		_burst(global_position + Vector3(0, 1.6, 0), Color("6a3fa0") if status.has("stun") else Color("5f8f2a"), 8)
		_snd("thud", global_position, -6.0)


## Every peer, from the host's Batibat: asleep for `sec` more seconds (0 or less wakes it now).
@rpc("authority", "call_local", "reliable")
func doze(sec: float) -> void:
	BatibatBrain.set_sleep(status, sec)


## Every peer: while asleep, "Z z" bobbing over it and its meshes dimmed.
func _sleep_show(asleep: bool) -> void:
	if asleep != (_zz != null):
		if asleep:
			_zz = Label3D.new()
			_zz.text = "Z z"
			_zz.font_size = 96
			_zz.outline_size = 16
			_zz.pixel_size = 0.008
			_zz.modulate = Color("bfe3ff")
			_zz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_zz.no_depth_test = true
			add_child(_zz)
		else:
			_zz.queue_free()
			_zz = null
		_dim(asleep)
	if _zz:
		_zz.position = Vector3(sin(_t * 1.5) * 0.15, 2.9 + sin(_t * 2.5) * 0.12, 0)


func _dim(on: bool) -> void:
	if _model == null:
		return
	var shade: StandardMaterial3D = null
	if on:
		shade = _status_disc_mat("sleep")
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = shade


## Host, a Parol or Kampana: when ready and a tower in its reach is stunned or blighted, cleanse them all.
func _purify_host(delta: float) -> void:
	_purify_scan -= delta
	if _purify_cd > 0.0 or _purify_scan > 0.0 or stage:
		return
	_purify_scan = 0.25
	var mgr := get_parent()
	if mgr == null or not mgr.has_method("afflicted_towers"):
		return
	var pads := FinalBossRules.purify_targets(_ground(), float(_st.range), mgr.afflicted_towers())
	if not pads.is_empty():
		_send(&"purify_fx", [PackedInt32Array(pads), FinalBossRules.purify_cd(level)])


## Every peer: this purifier cleansed the towers on `pads` (their statuses gone, warded a moment) and its
## cooldown of `cd` seconds starts. A ray of light from it to each one, then a burst there.
@rpc("authority", "call_local", "reliable")
func purify_fx(pads: PackedInt32Array, cd: float) -> void:
	_purify_cd = cd
	_purify_full = maxf(0.1, cd)
	_purify_glow = 1.0
	if LOG:
		print("PURIFY %s pad %d cleansed %s, cooldown %.0f s" % [type, pad, pads, cd])
	var bell := type == "kampana"
	var c := Color("ffe9a8") if not bell else Color("ffd166")
	var from := global_position + Vector3(0, 2.4, 0)
	_pulse(global_position, c, float(_st.range))
	_flash(from, c, 0.5)
	_light(from, c, 4.0, 0.5)
	_snd("bell" if bell else "chime", global_position, -2.0)
	var mgr := get_parent()
	for p in pads:
		var tw: Tower = mgr.tower_at(p) if mgr and mgr.has_method("tower_at") else null
		if tw == null:
			continue
		FinalBossRules.cleanse(tw.status)
		var to := tw.global_position + Vector3(0, 1.4, 0)
		if tw != self:
			_streak(from, to, c, 0.08, 0.4)
		_burst(to, c, 10)


## Every peer: count the statuses down and show them (an icon over the tower, a dark ring at its foot), and
## over a Parol or Kampana at night, its purify skill's icon with the cooldown sweeping off it.
func _status_show(delta: float) -> void:
	if not status.is_empty():
		FinalBossRules.tick_status(status, delta)
	_sleep_show(float(status.get("sleep", 0.0)) > 0.0)
	var kind := "stun" if float(status.get("stun", 0.0)) > 0.0 else ("blight" if float(status.get("blight", 0.0)) > 0.0 else "")
	if kind != _sicon_kind:
		_sicon_kind = kind
		if is_instance_valid(_sicon):
			_sicon.queue_free()
			_sdisc.queue_free()
		_sicon = null
		if kind != "":
			_sicon = PurifyIcons.make(kind, 0.75)
			_sicon.position = Vector3(0, 2.75, 0)
			add_child(_sicon)
			_sdisc = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.1
			cm.bottom_radius = 1.1
			cm.height = 0.04
			cm.material = _status_disc_mat(kind)
			_sdisc.mesh = cm
			_sdisc.position = Vector3(0, 0.08, 0)
			_sdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_sdisc)
	if _sicon:
		_sicon.position.y = 2.75 + sin(_t * 3.0) * 0.06
	if not FinalBossRules.PURIFIERS.has(type) or stage:
		return
	_purify_cd = maxf(0.0, _purify_cd - delta)
	_purify_glow = maxf(0.0, _purify_glow - delta * 2.0)
	var show := _is_night()
	if show and _icon == null:
		_icon = PurifyIcons.make(str(FinalBossRules.PURIFIERS[type].icon), 0.9)
		_icon.position = Vector3(0, 3.6, 0)
		add_child(_icon)
		_icon_secs = Label3D.new()
		_icon_secs.font_size = 60
		_icon_secs.outline_size = 10
		_icon_secs.pixel_size = 0.006
		_icon_secs.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_icon_secs.no_depth_test = true
		_icon_secs.render_priority = 1
		_icon_secs.position = Vector3(0, 3.6, 0)
		add_child(_icon_secs)
	if _icon:
		_icon.visible = show
		_icon_secs.visible = show and _purify_cd > 0.0
		if show:
			_icon.set_instance_shader_parameter("cd", _purify_cd / _purify_full)
			_icon.set_instance_shader_parameter("glow", _purify_glow)
			if _purify_cd > 0.0:
				_icon_secs.text = str(int(ceil(_purify_cd)))


static var _disc_mats := {}


static func _status_disc_mat(kind: String) -> StandardMaterial3D:
	if not _disc_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.35, 0.15, 0.6, 0.45) if kind == "stun" else Color(0.3, 0.45, 0.1, 0.45)
		if kind == "sleep":   # the dimming laid over an asleep tower's own meshes
			m.albedo_color = Color(0.02, 0.04, 0.14, 0.42)
		_disc_mats[kind] = m
	return _disc_mats[kind]


## Where reach is measured from: the ground under the tower (a tower on the store's roof reaches as far
## as one on the street).
func _ground() -> Vector3:
	return Vector3(global_position.x, minf(global_position.y, 0.25), global_position.z)
