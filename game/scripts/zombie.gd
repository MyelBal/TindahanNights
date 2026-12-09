class_name Zombie
extends CharacterBody3D
## Night enemy (scene res://scenes/zombie.tscn), spawned by the host through a MultiplayerSpawner.
## Set `type` and `store_pos` before adding it to the tree.
## Host: picks a target, moves, attacks, takes hits (apply_hit from Bullet) and frees it on death.
## Clients: get position / rotation:y / state / type from the MultiplayerSynchronizer and only
## play cosmetics (shuffle walk, hit flash, death poof), which run on every peer.

signal hit_store(dmg: int)  # host only, every ATTACK_COOLDOWN while at the store
signal killed(type: String, by: int)  # host only, shooter peer id

enum State { WALK, ATTACK, DEAD }

## hp, speed (m/s), dmg per hit, scale (model and collision), knock (knockback taken),
## reach (attack range multiplier on ATTACK_RANGE; bigger bodies reach further).
const STATS := {
	"walker": {"hp": 52, "speed": 2.3, "dmg": 8, "scale": 1.0, "knock": 1.0, "reach": 1.0},
	"runner": {"hp": 32, "speed": 4.4, "dmg": 6, "scale": 0.8, "knock": 1.3, "reach": 1.0},
	"brute": {"hp": 200, "speed": 1.45, "dmg": 20, "scale": 1.45, "knock": 0.35, "reach": 1.25},
	"boss": {"hp": 1200, "speed": 1.8, "dmg": 30, "scale": 2.6, "knock": 0.05, "reach": 1.8},
	"boss_aswang": {"hp": 600, "speed": 2.4, "dmg": 18, "scale": 1.8, "knock": 0.1, "reach": 1.4},
	"boss_kapre": {"hp": 900, "speed": 1.5, "dmg": 28, "scale": 2.2, "knock": 0.05, "reach": 1.7},
	"flyer": {"hp": 85, "speed": 3.1, "dmg": 10, "scale": 1.15, "knock": 0.6, "reach": 1.2},
	# Late waves: swarming duwende, flying santelmo fire spirits, armored sigbin.
	"duwende": {"hp": 20, "speed": 4.8, "dmg": 4, "scale": 0.75, "knock": 1.4, "reach": 0.9},
	"santelmo": {"hp": 45, "speed": 3.9, "dmg": 9, "scale": 0.9, "knock": 0.9, "reach": 1.1},
	"sigbin": {"hp": 150, "speed": 3.0, "dmg": 14, "scale": 1.1, "knock": 0.45, "reach": 1.1},
	# Harbor town (TownRules.ROSTER swaps the barangay's kinds for these, role for role).
	"pontianak": {"hp": 58, "speed": 2.4, "dmg": 9, "scale": 1.0, "knock": 0.9, "reach": 1.05},
	"toyol": {"hp": 22, "speed": 5.0, "dmg": 4, "scale": 0.75, "knock": 1.4, "reach": 0.9},
	"jiangshi": {"hp": 190, "speed": 1.9, "dmg": 18, "scale": 1.2, "knock": 0.3, "reach": 1.2},
	"penanggalan": {"hp": 70, "speed": 3.4, "dmg": 10, "scale": 1.1, "knock": 0.7, "reach": 1.2},
	"krasue": {"hp": 50, "speed": 3.9, "dmg": 9, "scale": 1.0, "knock": 0.9, "reach": 1.1},
	"boss_jiangshi": {"hp": 1000, "speed": 1.7, "dmg": 28, "scale": 2.2, "knock": 0.05, "reach": 1.7},
	"boss_penanggalan": {"hp": 750, "speed": 2.3, "dmg": 22, "scale": 2.0, "knock": 0.1, "reach": 1.5},
	"boss_pontianak": {"hp": 1300, "speed": 1.9, "dmg": 30, "scale": 2.4, "knock": 0.05, "reach": 1.8},
	# The finale's final boss (FinalBossRules): one slow giant; its HP is FinalBossRules.hp through hp_mult.
	"boss_sitan": {"hp": 9000, "speed": 0.8, "dmg": 90, "scale": 3.6, "knock": 0.0, "reach": 3.2},
	# Action update: a laughing giant, a healing mound, and the serpent that eats the moon (BakunawaEvent: no `boss`
	# prefix on purpose, that brings the pillar, the crown and the boss music).
	"bungisngis": {"hp": 260, "speed": 1.3, "dmg": 18, "scale": 1.5, "knock": 0.25, "reach": 1.3},
	"nuno": {"hp": 110, "speed": 2.2, "dmg": 6, "scale": 1.0, "knock": 0.0, "reach": 0.9},
	# Wave 2: a tree spirit who sits towers to sleep.
	"batibat": {"hp": 280, "speed": 1.2, "dmg": 20, "scale": 1.55, "knock": 0.15, "reach": 1.3},
	"balbal": {"hp": 102, "speed": 2.8, "dmg": 11, "scale": 1.2, "knock": 0.5, "reach": 1.2},
	"bakunawa": {"hp": 700, "speed": 0.0, "dmg": 0, "scale": 1.6, "knock": 0.0, "reach": 1.0},
}
## Flyers (Manananggal) hover this high and fly straight over houses to the store.
const HOVER := 1.5
const ATTACK_RANGE := 1.2
const ATTACK_COOLDOWN := 1.0
const WaveDirector := preload("res://scripts/wave_director.gd")
const ATTACK_WINDUP := 0.35
const AGGRO_RANGE := 8.0
## While walking a lane, creatures only leave it for players this close.
const LANE_AGGRO := 4.0
const GRAVITY := 20.0
const KNOCKBACK := 5.0
const KNOCK_DECAY := 18.0
const FLASH_SEC := 0.12

const SKIN := Color("8fa37a")
const SKIN_DARK := Color("6d8160")
const PANTS := Color("3f4656")
const EYE := Color("c8ff5a")
const BOSS_EYE := Color("ff4a3d")
const SHIRTS := {
	"walker": Color("6b7f99"),
	"runner": Color("a35656"),
	"brute": Color("5b6340"),
	"boss": Color("3f2f52"),
}

@export var type := "walker":
	set = _set_type
@export var state: State = State.WALK
## World position the zombie walks to when no player is within aggro range.
@export var store_pos := Vector3.ZERO
## Distance from store_pos that counts as "at the store".
@export var store_reach := 1.5
## The store's footprint (x, z), a little grown: creatures never go inside it, and a player standing in it
## is out of their reach (they keep to the path and hit the store from the front). Empty = no limit.
@export var keep_out := Rect2()

## Lane waypoints (host only). The creature walks them, then attacks the store at store_pos.
var path := PackedVector3Array()
## Meters walked along the lane (towers target the creature that got furthest).
var progress := 0.0
var health: Health
## Where the host has this creature: NetFeed packs every creature into the network tick, 15 times a second
## (each creature's own engine sync, on its own timer, made a packet almost every frame and swamped a slow
## Tailscale relay, user tests 2026-11-27). Clients glide to it (_follow_net). The Sync node carries these and
## position/rotation only at spawn.
@export var net_pos := Vector3.ZERO
@export var net_yaw := 0.0
## The host's number for this creature, synced at spawn: how NetFeed's packets name it on both machines.
@export var net_id := 0
static var by_net_id := {}    # net_id -> the creature, on every machine (NetFeed reads and writes through it)
static var _last_net_id := 0
const NET_SMOOTH := 12.0   # 1/s: how fast a client's creature closes on net_pos
const NET_SNAP := 4.0      # m: further off than this (a teleport, a knockback) it jumps there
## Elite: tougher, glowing aura, double bounty. Set before adding to the tree (synced at spawn).
@export var elite := false
## Late-night toughness (set before adding to the tree; synced at spawn).
@export var hp_mult := 1.0
## Manananggal: flies straight to the store over everything; cannons cannot hit it.
var flyer := false
## Expedition ambusher (host only): hunts the nearest player at any distance, never attacks the store.
var hunter := false
## Host: the final boss during his entrance: towers skip him and hits do nothing (FinalBossRules "summon").
var untargetable := false
## Host: towers do not see it (a Sigbin in the dark); bullets still hit it.
var veiled := false
var _brain: CreatureBrain
## Host: stands where it is (the final boss waits in the cave, then stops to speak).
var hold := false
## Host: walking-speed multiplier (the final boss strides out of his cave faster than he fights).
var stride := 1.0
## Every peer: the final boss's cutscene pose: "speak", "raise" (arms up) or "" (none).
var pose := ""
## Every peer: the final boss climbing out of his pit, seconds since the ground broke (-1: not; SitanClimb).
var climb := -1.0
## Every peer: how far under the ground its body is drawn (FinalScene: climbing out of the pit). Looks only.
var sunk := 0.0
var _sunk_drawn := 0.0
var _ability_t := 0.0
var _lunge := 0.0
var _wp := 0
var _chasing := false   # last frame it went for a player or a tanod (off the lane)
var _slow := 0.0
var _slow_t := 0.0
var _frozen_t := 0.0
var _burn_dps := 0.0
var _burn_t := 0.0
var _burn_by := -2   # who lit the fire (a tower's shooter id), credited for burn damage
var _burn_acc := 0.0
var _hp_fg: MeshInstance3D
var _hp_root: Node3D
var _s: Dictionary = STATS["walker"]
var _knock := Vector3.ZERO
var _hit_slow := 0.0
var _hit_slow_t := 0.0
var _attack_cd := 0.0
var _t := 0.0
var _atk_t := 0.0
var _last_u := 0.0
var _recoil := 0.0
var _flash := 0.0
var _last_pos := Vector3.ZERO
var _moving := false
var _model: Node3D
var _body: Node3D
var _head: Node3D
var _arm_l: Node3D
var _hops := false   # a Jiangshi: hops feet together (FolkloreModels.HOPPING)
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _staff: Node3D   # the final boss's staff (FolkloreModels "staff"): his own walk, strike and death
var _mats: Array = []  # MeshInstance3D parts; hit flash via the voxel shader's `flash` instance uniform


# --- Pure helpers (tested) ---------------------------------------------------------

static func stats(t: String) -> Dictionary:
	return STATS.get(t, STATS["walker"])


## Nearest player within aggro_range (ground distance, y ignored), else the store.
static func pick_target(from: Vector3, players: Array[Vector3], store: Vector3, aggro_range := AGGRO_RANGE) -> Vector3:
	var best := store
	var best_d := aggro_range
	var flat_from := Vector2(from.x, from.z)
	for p in players:
		var d := flat_from.distance_to(Vector2(p.x, p.z))
		if d <= best_d:
			best_d = d
			best = p
	return best


## `p` moved to the nearest edge of `rect` if it is inside (else unchanged).
static func outside(p: Vector2, rect: Rect2) -> Vector2:
	if not rect.has_area() or not rect.has_point(p):
		return p
	var d := [p.x - rect.position.x, rect.end.x - p.x, p.y - rect.position.y, rect.end.y - p.y]
	var m := d.find(d.min())
	match m:
		0: return Vector2(rect.position.x - 0.01, p.y)
		1: return Vector2(rect.end.x + 0.01, p.y)
		2: return Vector2(p.x, rect.position.y - 0.01)
	return Vector2(p.x, rect.end.y + 0.01)


## Where a move from `from` to `to` may end when `rect` (the store, grown a little) is solid: unchanged when
## `to` is outside it; else the move is undone along the axis that crossed the wall, so the creature slides
## along it and never comes out on the other side. A creature already inside (the store grew round it) leaves
## by the nearest edge.
static func slide_out(from: Vector2, to: Vector2, rect: Rect2) -> Vector2:
	if not rect.has_area():
		return to
	if not rect.has_point(to):
		return from if _crosses(from, to, rect) else to   # a step (or a knock-back) clean across the store
	if rect.has_point(from):
		return outside(to, rect)
	var keep_z := Vector2(from.x, to.y)
	if not rect.has_point(keep_z):
		return keep_z
	var keep_x := Vector2(to.x, from.y)
	if not rect.has_point(keep_x):
		return keep_x
	return from


static func _crosses(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false


## The waypoint to walk to after a chase took the creature off its lane: the end of the lane leg nearest to
## `pos`, never a leg behind `cur` (no walking back up the lane), so every creature still reaches the store's
## front by its lane.
static func rejoin_index(lane: PackedVector3Array, pos: Vector3, cur: int) -> int:
	if cur < 1 or cur >= lane.size():
		return cur
	var best := cur
	var best_d := INF
	var p := Vector2(pos.x, pos.z)
	for i in range(cur, lane.size()):
		var d := LaneMap.seg_dist(p, Vector2(lane[i - 1].x, lane[i - 1].z), Vector2(lane[i].x, lane[i].z))
		if d < best_d - 0.01:
			best_d = d
			best = i
	return best


# --- Lifecycle ---------------------------------------------------------------------

func _enter_tree() -> void:
	if multiplayer.is_server():   # placed before add_child: the spawn sync carries it, not (0, 0, 0)
		net_pos = position
		net_yaw = rotation.y
		if net_id == 0:
			_last_net_id += 1
			net_id = _last_net_id
	_register()


func _exit_tree() -> void:
	if by_net_id.get(net_id) == self:
		by_net_id.erase(net_id)


## Into by_net_id. On a client the spawn state (net_id with it) lands after _enter_tree, when the Sync child
## enters, and before _ready: both call this, so a creature is found whichever came first.
func _register() -> void:
	if net_id != 0:
		by_net_id[net_id] = self


func _ready() -> void:
	_register()
	collision_layer = 4
	collision_mask = 1
	health = Health.new()
	add_child(health)
	_apply_type()
	_last_pos = position
	_t = randf() * 10.0  # desync the shuffle between zombies (cosmetic)
	if type.begins_with("boss") and not FinalBossRules.NAMES.has(type):   # the final boss has his own cutscene
		_entrance.call_deferred()   # after the spawner has placed it (every peer)


## A boss arrives: a blood-red pillar of light where it stands, the ground cracks open in a ring, a roar
## and a long shake.
func _entrance() -> void:
	var host := _fx_parent()
	if host == null or not is_inside_tree():
		return
	var at := global_position
	Snd.play(self, "scream", at, 2.0)
	Snd.play(self, "boom", at, 0.0)
	var w := get_tree().current_scene
	if w and w.has_method("shake_at"):
		w.shake_at(at, 1.2, 40.0)
	var pillar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4
	cm.bottom_radius = 1.8
	cm.height = 30.0
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.15, 0.1, 0.5)
	pm.emission_enabled = true
	pm.emission = Color("ff2a1a")
	pm.emission_energy_multiplier = 4.0
	cm.material = pm
	pillar.mesh = cm
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(pillar)
	pillar.global_position = at + Vector3(0, 15.0, 0)
	if BossEntranceCam.is_claimed():   # behind it, as a backdrop: around it the pillar veils the close shot
		pillar.global_position += CaveMouth.out_dir(BossCamPath.lane_of(at)) * 1.5
	pillar.scale = Vector3(0.2, 1.0, 0.2)
	var pt := pillar.create_tween()
	pt.tween_property(pillar, "scale", Vector3(1.0, 1.0, 1.0), 0.25).set_ease(Tween.EASE_OUT)
	pt.tween_property(pm, "albedo_color:a", 0.0, 1.6)
	pt.tween_callback(pillar.queue_free)
	for k in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color("ff4a2a") if k == 0 else Color("3a1410")
		rm.emission_enabled = k == 0
		rm.emission = Color("ff4a2a")
		tm.material = rm
		ring.mesh = tm
		host.add_child(ring)
		ring.global_position = at + Vector3(0, 0.08, 0)
		ring.scale = Vector3(0.5, 1, 0.5)
		var rt := ring.create_tween()
		rt.tween_interval(0.15 * k)
		rt.tween_property(ring, "scale", Vector3(9.0, 1, 9.0), 0.9).set_ease(Tween.EASE_OUT)
		rt.tween_callback(ring.queue_free)
	var l := OmniLight3D.new()
	l.light_color = Color("ff3a2a")
	l.light_energy = 8.0
	l.omni_range = 14.0
	host.add_child(l)
	l.global_position = at + Vector3(0, 2, 0)
	var lt := l.create_tween()
	lt.tween_property(l, "light_energy", 0.0, 1.5)
	lt.tween_callback(l.queue_free)


func _set_type(v: String) -> void:
	type = v if STATS.has(v) else "walker"
	if health:  # already set up: rebuild for the new type
		_apply_type()


func _apply_type() -> void:
	_s = stats(type)
	_brain = null
	flyer = type in FolkloreModels.FLYING
	_hops = type in FolkloreModels.HOPPING
	if flyer:
		collision_mask = 0  # passes over houses, trees and fences
	if elite:
		_s = _s.duplicate()
		_s.hp = int(_s.hp * 2.5)
		_s.scale = float(_s.scale) * 1.15
		_s.dmg = int(_s.dmg * 1.4)
	if hp_mult != 1.0:
		_s = _s.duplicate()
		_s.hp = int(round(_s.hp * hp_mult))
	health.max_hp = _s["hp"]
	health.reset()
	var sc: float = _s["scale"]
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35 * sc if not flyer else 0.45
		cap.height = 1.7 * sc if not flyer else 2.8
		col.shape = cap
		col.position = Vector3(0, 0.85 * sc if not flyer else 1.45, 0)
	if _model:
		remove_child(_model)
		_model.queue_free()
	_build_model()
	_fit_hitbox()
	_build_hp_bar(sc)
	if elite or type.begins_with("boss"):
		var aura := OmniLight3D.new()
		aura.light_color = Color("ff3b6b") if type.begins_with("boss") else Color("b46bff")
		aura.light_energy = 2.0
		aura.omni_range = 2.5 * sc
		aura.position = Vector3(0, 1.0 * sc, 0)
		_model.add_child(aura)
	_brain = CreatureBrain.make(self)


## Test runs log creature events (--log). Read once: get_cmdline_user_args() builds a new array per call, and a
## crowd held at the store wall asked every frame.
static var LOG := OS.get_cmdline_user_args().has("--log")
static var _cand_frame := -1
static var _cand_scene := 0   # the scene the candidate lists were built for (a new scene in the same frame, as in tests, rebuilds)
static var _cand_players: Array[Node3D] = []
static var _cand_troops: Array[Node3D] = []
const FAR_ANIM_SQ := 45.0 * 45.0   # beyond this camera distance (m) limbs animate at a quarter rate
static var _pace_frame := -1
static var _pace_all := 1.0
var _anim_dt := 0.0
var _far_t := 0.0
var _far := false
var _cam_d2 := 0.0
const HALF_SLIDE_SQ := 25.0 * 25.0   # beyond this camera distance (m) a walking creature slides every other tick
var _slide_owed := false   # skipped this tick's slide: the next one covers both
var _pace := 1.0   # 2 at 2x speed (lane creatures move, attack and animate twice as fast; statuses stay real-time)


func _physics_process(delta: float) -> void:
	if _pace_frame != Engine.get_physics_frames():   # the same for every creature: look it up once a frame
		_pace_frame = Engine.get_physics_frames()
		_pace_all = WaveDirector.pace(get_tree().root.get_node_or_null("GameState"))
	_pace = 1.0 if hunter else _pace_all
	var real_dt := delta
	delta *= _pace
	_t += delta
	if state != State.DEAD and multiplayer.is_server():
		var pt := Prof.begin()
		_host_step(delta)
		Prof.end("creature logic", pt)
	if not multiplayer.is_server() and state != State.DEAD:
		_follow_net(real_dt)
	if _doom_on:
		_tick_doom(real_dt)
	# Far from the camera nobody sees the limbs: pose them every 4th frame with the time they missed.
	# Movement, attacks and damage above always run every frame.
	_anim_dt += delta
	_far_t -= delta
	if _far_t <= 0.0:
		_far_t = 0.25
		var cam := get_viewport().get_camera_3d()
		_cam_d2 = cam.global_position.distance_squared_to(global_position) if cam else 0.0
		_far = _cam_d2 > FAR_ANIM_SQ
	if _far and _flash <= 0.0 and _status_t <= 0.0 and not _doom_on and (Engine.get_physics_frames() + get_instance_id()) % 4 != 0:
		return
	var pa := Prof.begin()
	if _model:   # _animate eases the height from where it was: take the last offset off first
		_model.position.y += _sunk_drawn
	_animate(_anim_dt)
	if _model:
		_model.position.y -= sunk
		_sunk_drawn = sunk
	Prof.end("creature animate", pa)
	_anim_dt = 0.0


## Clients: glide to where the host last said this creature is.
func _follow_net(dt: float) -> void:
	if net_pos == Vector3.ZERO:
		return   # nothing from the host yet: the spawn position stands
	if position.distance_to(net_pos) > NET_SNAP:
		position = net_pos
	else:
		position = position.lerp(net_pos, 1.0 - exp(-NET_SMOOTH * dt))
	rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-NET_SMOOTH * dt))


# --- Host logic --------------------------------------------------------------------

func _host_step(delta: float) -> void:
	_refresh_targets()
	var players: Array[Node3D] = _tgt_air_nodes if flyer else _tgt_gnd_nodes
	var positions: Array[Vector3] = _tgt_air_pos if flyer else _tgt_gnd_pos
	if keep_out.has_area() and not hunter:
		for q in positions:
			if keep_out.has_point(Vector2(q.x, q.z)):
				# Someone is inside the store (not theirs to chase): this creature uses filtered copies (rare).
				players = []
				var kept: Array[Vector3] = []
				for i in positions.size():
					if not keep_out.has_point(Vector2(positions[i].x, positions[i].z)):
						players.append((_tgt_air_nodes if flyer else _tgt_gnd_nodes)[i])
						kept.append(positions[i])
				positions = kept
				break
	_tick_status(delta / _pace)
	if _doom_on and _doom_flee:
		_flee(delta)
		return
	if hold:
		velocity = Vector3.ZERO
		return
	if _brain and _brain.host_step(delta / _pace):   # rooted this tick (laughing, dazed, a mound)
		velocity = Vector3.ZERO
		state = State.WALK
		return
	_boss_ability(delta)
	var store_leg := path.is_empty() or _wp >= path.size()
	var goal := store_pos if store_leg else path[_wp]
	var aggro: float = INF if hunter else (AGGRO_RANGE if store_leg else LANE_AGGRO)
	if flyer and not hunter:
		aggro = -1.0  # flyers only want the store
	var target := pick_target(global_position, positions, goal, aggro)
	var idx := positions.find(target)
	var target_node: Node3D = players[idx] if idx >= 0 else null
	if target_node == null and _chasing and not store_leg:
		# The chase is over: back onto the lane at the nearest leg ahead, then on along it to the store's front.
		_wp = rejoin_index(path, global_position, _wp)
		target = path[_wp] if _wp < path.size() else store_pos
	_chasing = target_node != null
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	var steer := _steer_point(target, delta)
	var to_steer := steer - global_position
	to_steer.y = 0.0
	if target_node == null and not store_leg and dist < 0.6:
		_wp += 1
	var reach: float = ATTACK_RANGE * float(_s["reach"]) if target_node else (store_reach if store_leg and not hunter else -1.0)
	var in_range := dist <= reach

	var move := Vector3.ZERO
	if not in_range and dist > 0.01 and to_steer.length() > 0.01:
		# Lurching gait: surges forward, then drags a step.
		var lurch := 0.6 + 0.4 * absf(sin(_t * float(_s["speed"]) * 1.3))
		var mult := (1.0 - maxf(_slow, _hit_slow)) * (0.0 if _frozen_t > 0.0 else 1.0) * (1.0 + _lunge * 2.2) * stride
		move = to_steer.normalized() * float(_s["speed"]) * lurch * mult
		if _unstick_t > 0.0:
			move = move.rotated(Vector3.UP, _unstick_side * 1.2)
		progress += move.length() * delta
	velocity.x = move.x + _knock.x
	velocity.z = move.z + _knock.z
	velocity.y = 0.0 if (is_on_floor() or flyer) else velocity.y - GRAVITY * delta
	_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	var before := global_position
	# A creature standing still (the crowd beating on the store) has nothing to slide: skip the physics query.
	# Ground ones must still land, so only when on the floor (or flying).
	var standing := move == Vector3.ZERO and _knock == Vector3.ZERO and (flyer or is_on_floor())
	var ps := Prof.begin()
	if standing:
		_slide_owed = false
	elif _cam_d2 > HALF_SLIDE_SQ and not hunter and not _slide_owed:
		# Far from the camera nobody sees 30 steps a second instead of 60: skip, and cover the distance next tick.
		# The slide against the town's walls was the costliest part of a 200-creature night.
		_slide_owed = true
	else:
		var v := velocity
		if _slide_owed:
			velocity = Vector3(v.x * 2.0, v.y, v.z * 2.0)
		move_and_slide()
		if _slide_owed:
			velocity = Vector3(velocity.x * 0.5, velocity.y, velocity.z * 0.5)
		_slide_owed = false
	Prof.end("creature move_and_slide", ps)
	if not hunter and not standing:   # flyers too: nothing passes through the store
		var out := slide_out(Vector2(before.x, before.z), Vector2(global_position.x, global_position.z), keep_out)
		if out.x != global_position.x or out.y != global_position.z:
			global_position = Vector3(out.x, global_position.y, out.y)
			if LOG and not _told_keepout:   # once per creature: a crowd at the wall printed thousands of lines
				_told_keepout = true
				print("KEEPOUT %s held at the wall (%.1f, %.1f)" % [type, out.x, out.y])
	if dist > 0.01:
		var face := move if move.length() > 0.01 else to
		rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), clampf(delta * 8.0, 0.0, 1.0))

	_attack_cd -= delta
	if in_range:
		if state != State.ATTACK:
			state = State.ATTACK
			_attack_cd = maxf(_attack_cd, ATTACK_WINDUP)
		if _attack_cd <= 0.0:
			_attack_cd = ATTACK_COOLDOWN
			var dmg: int = _s["dmg"]
			if target_node != null:
				# The target may have died or been freed earlier this frame (a tanod another creature just killed).
				if not is_instance_valid(target_node):
					pass
				elif target_node.has_method("apply_damage"):
					target_node.apply_damage(dmg)
				elif target_node.is_in_group("troops") and int(target_node.get_meta("hp", 0)) > 0:
					target_node.set_meta("hp", int(target_node.get_meta("hp", 0)) - dmg)
					if LOG:
						print("BLOCKHIT %s hits %s for %d (hp %d)" % [type, target_node.name, dmg, int(target_node.get_meta("hp", 0))])
			else:
				hit_store.emit(dmg)
	else:
		state = State.WALK


var _told_keepout := false
var _nav_path := PackedVector3Array()
var _nav_i := 0
var _nav_goal := Vector3.INF
## Navmesh re-plans: every REPATH_EVERY seconds, or sooner when the goal moved, but never within REPATH_MIN of
## the last one. Each creature starts at a random point of the cycle so a wave's re-plans spread over time
## instead of all landing in one physics frame.
const REPATH_EVERY := 0.5
const REPATH_MIN := 0.4
var _repath_t := randf() * REPATH_EVERY
var _since_repath := 1.0
var _stuck_t := 0.0
var _unstick_t := 0.0
var _unstick_side := 1.0
var _last_host_pos := Vector3.ZERO


## Whether to ask the navmesh for a new path: the timer ran out, or the goal moved and the last plan is at
## least REPATH_MIN old.
static func should_repath(timer_left: float, since_last: float, goal_moved: bool) -> bool:
	return timer_left <= 0.0 or (goal_moved and since_last >= REPATH_MIN)


## Where to walk next toward `target`: the next corner of a navmesh path around obstacles (re-planned
## every half second or when the target moves), or straight at it for flyers / before the mesh is baked.
## If the creature barely moves for a second while trying to walk, it sidesteps for a moment.
func _steer_point(target: Vector3, delta: float) -> Vector3:
	_unstick_t -= delta
	var moved := global_position.distance_to(_last_host_pos)
	_last_host_pos = global_position
	if state == State.WALK and _frozen_t <= 0.0 and moved < 0.25 * delta:
		_stuck_t += delta
		if _stuck_t > 1.0:
			_stuck_t = 0.0
			_unstick_t = 0.7
			_unstick_side = -_unstick_side
			_repath_t = 0.0
			if LOG:
				print("STUCK %s at (%.1f, %.1f) goal (%.1f, %.1f) leg=%s" % [type, global_position.x, global_position.z,
					target.x, target.z, "store" if path.is_empty() or _wp >= path.size() else "lane"])
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta)
	if flyer:
		return target
	_repath_t -= delta
	_since_repath += delta
	if should_repath(_repath_t, _since_repath, _nav_goal.distance_to(target) > 1.0):
		_repath_t = REPATH_EVERY * randf_range(0.8, 1.2)   # spread: a wave spawned together must not re-plan in lockstep
		_since_repath = 0.0
		_nav_goal = target
		var map := get_world_3d().navigation_map
		var pn := Prof.begin()
		_nav_path = NavigationServer3D.map_get_path(map, global_position, target, true)
		Prof.end("creature nav path", pn)
		_nav_i = 1
		# Off the mesh (expedition forest) or no route: walk straight.
		if _nav_path.size() < 2 or _nav_path[_nav_path.size() - 1].distance_to(target) > 2.5:
			_nav_path = PackedVector3Array()
	if _nav_path.is_empty():
		return target
	while _nav_i < _nav_path.size() - 1 and Vector2(_nav_path[_nav_i].x - global_position.x, _nav_path[_nav_i].z - global_position.z).length() < 0.45:
		_nav_i += 1
	return _nav_path[mini(_nav_i, _nav_path.size() - 1)]


## Once per physics frame: the nodes and positions every creature chases, ground creatures (players and tanods)
## and flyers (players only). Shared by all creatures, so steering allocates nothing per creature.
static var _tgt_frame := -1
static var _tgt_scene := 0
static var _tgt_gnd_nodes: Array[Node3D] = []
static var _tgt_gnd_pos: Array[Vector3] = []
static var _tgt_air_nodes: Array[Node3D] = []
static var _tgt_air_pos: Array[Vector3] = []


func _refresh_targets() -> void:
	var frame := Engine.get_physics_frames()
	var scene_id := _scene_id()
	if frame == _tgt_frame and scene_id == _tgt_scene:
		return
	_tgt_frame = frame
	_tgt_scene = scene_id
	_refresh_cands()
	_tgt_gnd_nodes.clear()
	_tgt_gnd_pos.clear()
	_tgt_air_nodes.clear()
	_tgt_air_pos.clear()
	var scene := get_tree().current_scene
	if _cand_players.is_empty() and scene and scene.get_node_or_null("Players") == null:
		return
	for p in _cand_players:
		_tgt_air_nodes.append(p)
		_tgt_air_pos.append(p.global_position)
		_tgt_gnd_nodes.append(p)
		_tgt_gnd_pos.append(p.global_position)
	for t in _cand_troops:   # the Tanod Outpost's tanods block the lane (ground creatures only)
		if is_instance_valid(t) and t.visible and int(t.get_meta("hp", 0)) > 0:
			_tgt_gnd_nodes.append(t)
			_tgt_gnd_pos.append(t.global_position)


func _scene_id() -> int:
	var scene := get_tree().current_scene
	return scene.get_instance_id() if scene else 0


func _refresh_cands() -> void:
	var frame := Engine.get_physics_frames()
	var scene_id := _scene_id()
	if frame != _cand_frame or scene_id != _cand_scene:   # the players and tanod nodes are the same for every creature this frame
		_cand_frame = frame
		_cand_scene = scene_id
		_cand_players.clear()
		_cand_troops.clear()
		var scene := get_tree().current_scene
		var root := scene.get_node_or_null("Players") if scene else null
		if root:
			for c in root.get_children():
				if c is Node3D and c.visible and not c.get("downed"):
					_cand_players.append(c)
		for t in get_tree().get_nodes_in_group("troops"):
			_cand_troops.append(t as Node3D)


func _player_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	_refresh_cands()
	if _cand_players.is_empty() and get_tree().current_scene and get_tree().current_scene.get_node_or_null("Players") == null:
		return out
	out.append_array(_cand_players)
	if not flyer:   # the Tanod Outpost's tanods block the lane
		for t in _cand_troops:
			if is_instance_valid(t) and t.visible and int(t.get_meta("hp", 0)) > 0:
				out.append(t)
	return out


## Boss Aswang lunges forward every few seconds; Boss Kapre slams the ground and hurts nearby players.
func _boss_ability(delta: float) -> void:
	_lunge = move_toward(_lunge, 0.0, delta * 1.5)
	if not type.begins_with("boss"):
		return
	_ability_t -= delta
	if _ability_t > 0.0:
		return
	match type:
		"boss_aswang", "boss_penanggalan", "boss_pontianak":
			_ability_t = 5.0
			_lunge = 1.0
			_roar.rpc("lunge")
		"boss_sitan":
			_ability_t = 999.0   # his skills are the NightDirector's (they target towers, on a cycle)
		"boss_kapre", "boss", "boss_jiangshi":   # the Jiangshi Elder's slam is a landing hop
			_ability_t = 7.0 if type != "boss" else 9.0
			for p in _player_nodes():
				if p.global_position.distance_to(global_position) < 3.5 and p.has_method("apply_damage"):
					p.apply_damage(int(_s.dmg * 0.6))
			_roar.rpc("slam")


@rpc("authority", "call_local", "unreliable")
func _roar(kind: String) -> void:
	Snd.play(self, "boom" if kind == "slam" else "hurt", global_position, -2.0)
	var w := get_tree().current_scene
	if w and w.has_method("shake_at"):
		w.shake_at(global_position, 0.9 if kind == "slam" else 0.3, 16.0)
	if kind == "slam":
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.0
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("ff7a3d")
		tm.material = m
		ring.mesh = tm
		get_tree().current_scene.add_child(ring)
		ring.global_position = global_position + Vector3(0, 0.1, 0)
		ring.scale = Vector3(0.5, 1, 0.5)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector3(3.5, 1, 3.5), 0.4)
		tw.tween_callback(ring.queue_free)


## Host only: towers slow, freeze or burn. `amount` = slow fraction or burn damage per second.
func apply_status(kind: String, amount: float, dur: float, by := -2) -> void:
	if not multiplayer.is_server() or health.is_dead():
		return
	match kind:
		"slow":
			_slow = maxf(_slow, amount)
			_slow_t = maxf(_slow_t, dur)
		"freeze":
			_frozen_t = maxf(_frozen_t, dur)
		"burn":
			_burn_dps = maxf(_burn_dps, amount)
			_burn_t = maxf(_burn_t, dur)
			if by != -2:
				_burn_by = by
	_show_status.rpc(kind)


## Every peer, from the host: a moment in a special creature's behaviour (CreatureBrain.fx).
@rpc("authority", "call_local", "reliable")
func brain_fx(kind: String, at: Vector3) -> void:
	if _brain:
		_brain.fx(kind, at)


func _tick_status(delta: float) -> void:
	_hit_slow_t -= delta
	if _hit_slow_t <= 0.0:
		_hit_slow = 0.0
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow = 0.0
	_frozen_t -= delta
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_acc += _burn_dps * delta
		if _burn_acc >= 1.0:
			var d := int(_burn_acc)
			_burn_acc -= d
			apply_hit(d, _burn_by, global_position + Vector3(0, 1, 0))


@rpc("authority", "call_local", "unreliable")
func _show_status(kind: String) -> void:
	_status_tint = {"slow": Color("9fd8ff"), "freeze": Color("c9f1ff"), "burn": Color("ff8a3d")}.get(kind, Color.WHITE)
	_status_t = 0.6
	if kind == "burn":
		_burn_vis = TowerRules.FIRE_SEC   # flames on the body until the burn would run out


## Host: thrown back down its own lane `meters` (the Kampanaryo): toward the waypoint it came from (so the
## throw follows the road, never across it into a wall), else straight away from `from`.
func knock_back(meters: float, from: Vector3) -> void:
	if not multiplayer.is_server() or health.is_dead() or meters <= 0.0:
		return
	var dir := Vector3.ZERO
	if _wp > 0 and _wp - 1 < path.size():
		dir = path[_wp - 1] - global_position
	if Vector2(dir.x, dir.z).length() < 0.3:
		dir = global_position - from
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_knock = dir.normalized() * sqrt(2.0 * KNOCK_DECAY * meters)   # decays to a stop after `meters`


## Sunrise (NightDirector.sunrise): the sun catches every creature left. Most stop where they stand and burn
## away; some turn and run for the trees and burn on the way. Every peer plays it; nothing can hit them now
## and they hit nothing; the host frees the bodies when the night director stops.
const DOOM_SEC := 2.4
const FLEE_SPEED := 1.8
var _doom_on := false
var _doom_flee := false
var _doom := 0.0   # seconds since the sun caught it (below 0: still waiting its turn)


@rpc("authority", "call_local", "reliable")
func sunrise(flee: bool, delay: float) -> void:
	if state == State.DEAD or _doom_on:
		return
	_doom_on = true
	_doom_flee = flee
	_doom = -delay
	untargetable = true
	hold = true


func _tick_doom(dt: float) -> void:
	var was := _doom
	_doom += dt
	if _doom < 0.0 or not visible:
		return
	if was < 0.0:   # the light reaches it: a flinch
		_flash = FLASH_SEC
	_burn_vis = 1.0   # flames up the body (BurnFlames), kept lit until it is gone
	var k := clampf(_doom / DOOM_SEC, 0.0, 1.0)
	if not _doom_flee or k > 0.6:   # the ones that ran sink only at the end of their run
		sunk = float(_s["scale"]) * 1.3 * k * k
	if _flash <= 0.0:
		for mi: MeshInstance3D in _mats:
			mi.set_instance_shader_parameter("flash", 0.25 + 0.5 * k + 0.12 * sin(_t * 31.0))
	if _doom >= DOOM_SEC:
		visible = false
		_poof(global_position + Vector3(0, 0.6, 0))
		if get_instance_id() % 2 == 0:
			Snd.play(self, "kill", global_position, -12.0)


## Host: running from the light, straight away from the store, toward the trees.
func _flee(delta: float) -> void:
	var away := global_position - store_pos
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.RIGHT
	away = away.normalized()
	velocity = away * float(_s["speed"]) * FLEE_SPEED
	if not flyer:
		velocity.y = -GRAVITY * 0.1
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(away.x, away.z), clampf(delta * 10.0, 0.0, 1.0))
	state = State.WALK


## Every peer: little flames licking up the body while it burns (BurnFlames).
var _burn_vis := 0.0
var _flames: Array[MeshInstance3D] = []


func _burn_fx(delta: float) -> void:
	_burn_vis = maxf(0.0, _burn_vis - delta)
	if _burn_vis <= 0.0 and _flames.is_empty():
		return
	if _flames.is_empty():
		_flames = BurnFlames.build(self)
	BurnFlames.pose(_flames, _t, float(_s["scale"]), _burn_vis > 0.0)


var _status_tint := Color.WHITE
var _status_t := 0.0


## Host only (called by Bullet on the host). Bullets and towers slow the creature (stronger hits slow
## more); only `knock` hits (the walis sweep) push it back.
func apply_hit(amount: int, shooter: int, at: Vector3, knock := false, zone := "") -> void:
	if not multiplayer.is_server() or health.is_dead() or untargetable:
		return
	var gs := get_tree().root.get_node_or_null("GameState")   # the autoload by path: tests load this script without it
	if type.begins_with("boss") and gs:   # the Giant slayer perk
		amount = int(round(amount * (1.0 + CampaignRules.bonus(gs.s, "boss_dmg"))))
	if _brain:   # the creature's own answer to a hit first (a shield, a weak spot)
		amount = _brain.on_hit(amount, zone)
	amount = BlessHooks.scale(self, amount, shooter)
	if shooter > 0 and gs and gs.dev_damage:   # the command center's cheat: a player's hit, not a tower's
		amount = maxi(amount, DevRules.CHEAT_DAMAGE)
	var killed_now := health.take_damage(amount)
	if knock:
		var push := global_position - at
		push.y = 0.0
		if push.length() > 0.01:
			_knock += push.normalized() * KNOCKBACK * float(_s["knock"])
	else:
		_hit_slow = maxf(_hit_slow, GunRules.hit_slow(amount, health.max_hp, float(_s["knock"])))
		_hit_slow_t = GunRules.HIT_SLOW_SEC
	show_hit.rpc(health.hp, amount, at, shooter, zone)
	if killed_now:
		_die_now(shooter)


## Host: the command center's Clear. Dies as a kill with no shooter (counted, so the wave and the night move
## on), through any shield or burrow.
func dev_kill() -> void:
	if not multiplayer.is_server() or health.is_dead():
		return
	health.take_damage(health.hp)
	show_hit.rpc(health.hp, 0, global_position, 0, "")
	_die_now(0)


func _die_now(shooter: int) -> void:
	state = State.DEAD
	collision_layer = 0
	killed.emit(type, shooter)
	BalbalBrain.smell(self)
	BlessHooks.killed(self, shooter)
	die.rpc(global_position)
	# Short delay so the death rpc reaches clients before the spawner despawns the node.
	get_tree().create_timer(0.25).timeout.connect(queue_free)


# --- Broadcast cosmetics -----------------------------------------------------------

## Unreliable (round 6): a hit is a flash, a sound and the health bar, and the next hit or the death (reliable)
## corrects a lost one. Reliable, every pellet's hit queued behind a relay stall and came out in a burst.
@rpc("authority", "call_local", "unreliable_ordered")
func show_hit(hp: int, amount: int, at: Vector3, shooter: int = 0, zone := "") -> void:
	health.hp = hp
	_update_hp_bar()
	if amount > 0:
		_flash = FLASH_SEC
		_recoil = minf(1.0, _recoil + 0.6)
		Snd.play(self, "hit", at, -8.0)
		# A guest's own gun hits get their marker and number from the host's confirmation (World._hits), so they
		# are not shown twice; here: the host's own hits (its rounds mark themselves), other own hits (a pet,
		# a whirl, a slipper) and the tower you have selected.
		var mine := shooter != 0 and shooter == multiplayer.get_unique_id()
		var confirmed := mine and not multiplayer.is_server() and zone != ""   # only gun rounds name a zone
		if mine and not confirmed and hp <= 0:   # your kill: the red crosshair marker
			var scene := get_tree().current_scene
			var killer := scene.get_node_or_null("Players/%d" % shooter) if scene else null
			if killer and killer.has_method("mark_hit"):
				killer.mark_hit(zone, true)
		if (mine and not confirmed) or (shooter != 0 and shooter == TowerRules.focus_shooter):
			_popup(("HEAD %d" % amount) if zone == "head" else str(amount), at)
			if zone == "head":
				Snd.play(self, "coin", at, -10.0)   # a crisp ding for a headshot


@rpc("authority", "call_local", "reliable")
func die(at: Vector3) -> void:
	state = State.DEAD
	if _brain:
		_brain.died()
	if _staff:
		_hand_over_corpse()
		return
	visible = false
	Snd.play(self, "kill", at, -3.0)
	_poof(at)
	_coin_pop(at)


## The final boss fell: his body leaves this node (freed in a moment) for the FinalScene, which plays his
## death on it. With no scene (a test without one) it bursts like any boss.
func _hand_over_corpse() -> void:
	var fs := get_tree().get_first_node_in_group(&"final_scene")
	if fs == null or _model == null:
		visible = false
		_poof(global_position)
		return
	var xf := _model.global_transform
	var corpse := _model
	remove_child(corpse)
	fs.add_child(corpse)
	corpse.global_transform = xf
	_model = null
	visible = false
	fs.take_corpse(corpse, {"body": _body, "head": _head, "arm_l": _arm_l, "arm_r": _arm_r, "leg_l": _leg_l,
		"leg_r": _leg_r, "staff": _staff, "meshes": _mats, "scale": float(_s["scale"])})


## The bounty: a few gold coins pop up out of it (DeathFx).
func _coin_pop(at: Vector3) -> void:
	var host := _fx_parent()
	if host:
		DeathFx.coin_pop(host, at, global_position.y, type.begins_with("boss"))


# --- Cosmetics (every peer) --------------------------------------------------------

func _animate(delta: float) -> void:
	if _model == null:
		return
	var pos := global_position
	var step := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
	_last_pos = pos
	_moving = state == State.WALK and step > 0.0005
	var speed: float = _s["speed"]
	var f := _t * (2.0 + speed * 1.6)
	var k := clampf(delta * 10.0, 0.0, 1.0)

	if _staff:
		_animate_sitan(delta, k, f)
		return
	if flyer:
		_animate_flyer(delta, k)
	elif state == State.ATTACK:
		# Wind-up (lean back, claws raised), strike (lunge, claws slam down), recover. Strikes line up
		# with the host's hits: the first after ATTACK_WINDUP, then every ATTACK_COOLDOWN.
		_atk_t += delta
		var u := fmod(_atk_t - ATTACK_WINDUP + ATTACK_COOLDOWN * 4.0, ATTACK_COOLDOWN) / ATTACK_COOLDOWN
		if _last_u > 0.8 and u < 0.2:
			_slash_fx()
		_last_u = u
		var arms := 0.0
		var lean := 0.0
		var lunge := 0.0
		if u < 0.14:          # strike follow-through
			var t := u / 0.14
			arms = lerpf(-2.8, -0.35, ease(t, 0.3))
			lean = lerpf(-0.2, 0.55, t)
			lunge = sin(t * PI * 0.5) * 0.35
		elif u < 0.6:         # recover
			var t := (u - 0.14) / 0.46
			arms = lerpf(-0.35, -1.4, t)
			lean = lerpf(0.55, 0.18, t)
			lunge = lerpf(0.35, 0.0, t)
		else:                 # wind-up
			var t := (u - 0.6) / 0.4
			arms = lerpf(-1.4, -2.8, ease(t, 2.0))
			lean = lerpf(0.18, -0.2, t)
		_arm_l.rotation.x = arms
		_arm_r.rotation.x = arms + 0.15
		_body.rotation.x = lean
		_head.rotation.x = 0.1 + (0.25 if u < 0.14 else 0.0)  # bite on the strike
		_model.position.z = lunge * float(_s["scale"])
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.25 if u < 0.3 else 0.1, k)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.3 if u < 0.3 else -0.05, k)
	else:
		_atk_t = 0.0
		_last_u = 0.0
		_model.position.z = lerpf(_model.position.z, 0.0, k)
		var amp := 0.55 if _moving else 0.0
		if _hops:   # feet together, arms straight out; the hop itself is below
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, k)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, k)
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.55, k)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.55, k)
		else:
			# One stiff leg drags behind: the shuffle.
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, sin(f) * amp, k)
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -sin(f) * amp * 0.45, k)
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.35 + sin(f * 0.5) * 0.12, k)
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.25 - sin(f * 0.5 + 1.0) * 0.12, k)
		_body.rotation.x = lerpf(_body.rotation.x, 0.12, k)
		_head.rotation.x = lerpf(_head.rotation.x, 0.0, k)
		if pose != "" or _arm_l.rotation.z != 0.0:
			_animate_pose(k)
	# Hit recoil: a quick jolt backward that settles.
	_recoil = move_toward(_recoil, 0.0, delta * 4.0)
	_body.rotation.x -= _recoil * 0.35
	# Side-to-side lurch and lolling head on every peer.
	if not flyer:
		_body.rotation.z = sin(f * 0.5) * (0.14 if _moving else 0.05)
		_head.rotation.z = 0.22 + sin(_t * 1.7) * 0.08
		var bob := (0.32 if _hops else 0.07) * absf(sin(f * (0.5 if _hops else 1.0)))
		_model.position.y = bob if _moving else lerpf(_model.position.y, 0.0, k)

	if sunk > 0.05 and _staff == null:   # scrambling up over the pit's rim: hand over hand, chest to the ground
		_arm_l.rotation.x = -2.2 + sin(_t * 13.0) * 0.8
		_arm_r.rotation.x = -2.2 - sin(_t * 13.0) * 0.8
		_leg_l.rotation.x = sin(_t * 13.0) * 0.6
		_leg_r.rotation.x = -sin(_t * 13.0) * 0.6
		_body.rotation.x = 0.55
		_head.rotation.x = -0.5

	var sc: float = _s["scale"]
	_burn_fx(delta)
	if _status_t > 0.0 and _flash <= 0.0:
		_status_t -= delta
		for mi: MeshInstance3D in _mats:
			mi.set_instance_shader_parameter("flash", 0.35 * clampf(_status_t / 0.6, 0.0, 1.0))
	if _flash > 0.0:
		_flash -= delta
		var w := clampf(_flash / FLASH_SEC, 0.0, 1.0)
		for mi: MeshInstance3D in _mats:
			mi.set_instance_shader_parameter("flash", w * 0.85)
		_model.scale = Vector3(sc * (1.0 + w * 0.18), sc * (1.0 - w * 0.12), sc * (1.0 + w * 0.18))
		if _flash <= 0.0:
			for mi: MeshInstance3D in _mats:
				mi.set_instance_shader_parameter("flash", 0.0)
	else:
		_model.scale = Vector3.ONE * sc
	if _brain:
		_brain.animate(delta)


var _lift := 0.0
var _lift_goal := 0.0
var _lift_t := 0.0


## Manananggal: hovering, wings beat, body bobs; dives a little when attacking.
## The final boss: no zombie arms. He walks heavy and upright, swinging his free arm, his staff planted
## beside him each stride; he strikes by raising the staff overhead and slamming it down; he stands breathing
## when he waits. Hits do not make him flinch or swell (user: "make him wont buldge in bullets"): only a
## faint flash. The cutscene poses ("speak", "raise") override the arms.
func _animate_sitan(delta: float, k: float, f: float) -> void:
	if climb >= 0.0:
		_animate_climb()
		return
	var leg := 0.0
	var arm_l := 0.05
	var arm_r := -0.35
	var staff := 0.35   # cancels the arm's tilt: the staff stands upright
	var lean := 0.05 + sin(_t * 1.2) * 0.02
	var head := 0.05 + sin(_t * 0.7) * 0.04
	var rate := k * 0.5
	if state == State.ATTACK and pose == "":
		_atk_t += delta
		var u := fmod(_atk_t - ATTACK_WINDUP + ATTACK_COOLDOWN * 4.0, ATTACK_COOLDOWN) / ATTACK_COOLDOWN
		if _last_u > 0.8 and u < 0.2:
			_slam_fx()
		_last_u = u
		rate = k * 1.6
		if u < 0.14:          # the slam
			var t := u / 0.14
			arm_r = lerpf(-2.9, -0.75, ease(t, 0.3))
			staff = lerpf(0.2, 1.35, t)
			arm_l = lerpf(-1.1, 0.35, t)
			lean = lerpf(-0.15, 0.35, t)
			head = 0.3
		elif u < 0.6:         # recover
			var t := (u - 0.14) / 0.46
			arm_r = lerpf(-0.75, -0.5, t)
			staff = lerpf(1.35, 0.5, t)
			arm_l = lerpf(0.35, -0.2, t)
			lean = lerpf(0.35, 0.1, t)
		else:                 # raise it overhead
			var t := (u - 0.6) / 0.4
			arm_r = lerpf(-0.5, -2.9, ease(t, 2.0))
			staff = lerpf(0.5, 0.2, t)
			arm_l = lerpf(-0.2, -1.1, t)
			lean = lerpf(0.1, -0.15, t)
			head = -0.2
	else:
		_atk_t = 0.0
		_last_u = 0.0
		if _moving:
			var s := sin(f * 0.8)
			leg = s * 0.42
			arm_l = -s * 0.32
			arm_r = -0.35 + s * 0.14
			staff = 0.35 - s * 0.14
			lean = 0.1
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, leg, rate)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -leg, rate)
	_body.rotation.x = lerpf(_body.rotation.x, lean, rate)
	_body.rotation.z = sin(f * 0.4) * (0.05 if _moving else 0.015)
	if pose != "" or _arm_l.rotation.z != 0.0:
		_animate_pose(k)
		if pose in ["raise", "cast"]:
			# Cancel the raised arm's whole turn so the staff stands above his hand; with 0 it was carried
			# upside down and hung through his body (two dark bars crossing below him).
			_staff.quaternion = _staff.quaternion.slerp(_arm_r.basis.get_rotation_quaternion().inverse(), k * 0.25)
		else:
			_staff.rotation.x = lerpf(_staff.rotation.x, 0.35, k * 0.25)
			_staff.rotation.y = lerpf(_staff.rotation.y, 0.0, k * 0.25)
			_staff.rotation.z = lerpf(_staff.rotation.z, 0.0, k * 0.25)
	else:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arm_l, rate)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_r, rate)
		_staff.rotation.x = lerpf(_staff.rotation.x, staff, rate)
		_staff.rotation.y = lerpf(_staff.rotation.y, 0.0, rate)
		_staff.rotation.z = lerpf(_staff.rotation.z, 0.0, rate)
		_head.rotation.x = lerpf(_head.rotation.x, head, rate)
	var sc: float = _s["scale"]
	_model.position.y = 0.04 * sc * absf(sin(f * 0.8)) if _moving else lerpf(_model.position.y, 0.0, k)
	_model.position.z = 0.0
	_model.scale = Vector3.ONE * sc
	_burn_fx(delta)
	if _flash > 0.0:
		_flash -= delta
		for mi: MeshInstance3D in _mats:
			mi.set_instance_shader_parameter("flash", 0.3 * clampf(_flash / FLASH_SEC, 0.0, 1.0))


## The final boss on his way out of the pit. The node stands where he ends; the pose's z counts from the rim.
func _animate_climb() -> void:
	var p := SitanClimb.pose_at(climb)
	_model.position = Vector3(0, float(p.y), float(p.z) - SitanClimb.REST_Z)
	_model.scale = Vector3.ONE * float(_s["scale"])
	_body.rotation = Vector3(float(p.lean), float(p.yaw), float(p.roll))
	_head.rotation = Vector3(float(p.head), float(p.head_y), 0.0)
	_arm_l.rotation = Vector3(float(p.arm_l), 0.0, float(p.arm_lz))
	_arm_r.rotation = Vector3(float(p.arm_r), 0.0, float(p.arm_rz))
	_staff.rotation = Vector3(float(p.staff), 0.0, float(p.staff_z))
	_leg_l.rotation.x = float(p.leg_l)
	_leg_r.rotation.x = float(p.leg_r)


## The final boss in his cutscene: "speak" (arms low, head down at the town, nodding with the words),
## "raise" (arms high and wide, head back), "cast" (his staff thrust up, the free hand out over the towers,
## trembling with it); back to the walk when the pose clears.
func _animate_pose(k: float) -> void:
	var slow := k * 0.25
	var arms_x := _arm_l.rotation.x
	var arms_z := 0.0
	var head := _head.rotation.x
	if pose == "cast":
		slow = k * 0.4
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.85 + sin(_t * 23.0) * 0.04, slow)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.2, slow)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.45, slow)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -0.45, slow)
		_head.rotation.x = lerpf(_head.rotation.x, -0.3, slow)
		return
	match pose:
		"speak":
			arms_x = -0.45
			arms_z = 0.15
			head = 0.14 + sin(_t * 5.0) * 0.05
		"raise":
			arms_x = -2.75
			arms_z = 0.55
			head = -0.4
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arms_x, slow)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arms_x, slow)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -arms_z, slow)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arms_z, slow)
	if pose == "" and absf(_arm_l.rotation.z) < 0.01:   # settled: stop posing
		_arm_l.rotation.z = 0.0
		_arm_r.rotation.z = 0.0
	_head.rotation.x = lerpf(_head.rotation.x, head, slow)


func _animate_flyer(delta: float, k: float) -> void:
	var beat := sin(_t * 9.0)
	_arm_l.rotation.z = -0.25 + beat * 0.7
	_arm_r.rotation.z = 0.25 - beat * 0.7
	var dive := 0.0
	if state == State.ATTACK:
		_atk_t += delta
		dive = maxf(0.0, sin(fmod(_atk_t, ATTACK_COOLDOWN) / ATTACK_COOLDOWN * TAU)) * 0.5
	else:
		_atk_t = 0.0
	_body.rotation.x = lerpf(_body.rotation.x, 0.3 + dive, k)
	_head.rotation.z = sin(_t * 1.3) * 0.1
	# Rise over whatever is below (roofs, houses, trees) instead of flying through it.
	_lift_t -= delta
	if _lift_t <= 0.0 and is_inside_tree():
		_lift_t = 0.1
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 8, 0), global_position + Vector3(0, -0.2, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_lift_goal = clampf(float(hit.position.y) - global_position.y + 0.4, 0.0, 6.0) if not hit.is_empty() else 0.0
	_lift = move_toward(_lift, _lift_goal, delta * (6.0 if _lift < _lift_goal else 2.5))
	_model.position.y = HOVER + _lift + sin(_t * 4.5) * 0.12 - dive * 0.6
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col:
		col.position.y = _model.position.y + _hit_off   # the hitbox stays on the body as it rises over roofs


## Where towers and the lightning aim: the body's middle. A manananggal's body flies above its node (HOVER, plus
## _lift up to 6 m over roofs and trees, bobbing and diving), so a fixed height missed it whenever it rose
## (user: "the railgun in manananggal it doesnt align its shot").
func aim_point() -> Vector3:
	if flyer and _model:
		return _model.global_position + Vector3(0, 0.9, 0)
	return global_position + Vector3(0, 0.9, 0)


## The final boss's blow: where the staff lands (the wall he stands at) a blast, a shock over the ground, stones
## and a shake. Every peer plays it from its own copy of the strike.
func _slam_fx() -> void:
	var host := _fx_parent()
	if host == null or not is_inside_tree():
		return
	var ahead := global_basis.z * 2.2
	var ground := global_position + ahead
	Snd.play(self, "boom", ground, 0.0)
	Snd.play(self, "thud", ground, 3.0)
	var w := get_tree().current_scene
	if w and w.has_method("shake_at"):
		w.shake_at(ground, 0.8, 45.0)
	var ring := FxKit.ground("shock", Color("b04bff"), 6.0)
	host.add_child(ring)
	ring.global_position = ground + Vector3(0, 0.14, 0)
	FxKit.play(ring, 0.55)
	var crack := FxKit.ground("scorch", Color("ff5a2a"), 2.6)
	host.add_child(crack)
	crack.global_position = ground + Vector3(0, 0.1, 0)
	FxKit.play(crack, 2.5)
	var blast := FxKit.orb("fireball", Color("e2482a"), 2.6)
	host.add_child(blast)
	blast.global_position = ground + Vector3(0, 1.8, 0)
	FxKit.play(blast, 0.7)
	for c in [Color("3b3532"), Color("ff7a3a")]:
		var bits := FxKit.bits(c, 28)
		bits.scale = Vector3.ONE * 3.0
		bits.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
		host.add_child(bits)
		bits.global_position = ground + Vector3(0, 1.0, 0)
		FxKit.play(bits, 0.7)


## A pale claw-swipe arc in front of the creature when it strikes.
func _slash_fx() -> void:
	var arc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	var sc := float(_s["scale"])
	tm.inner_radius = 0.42 * sc
	tm.outer_radius = 0.5 * sc
	tm.rings = 24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.85, 0.85)
	tm.material = mat
	arc.mesh = tm
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arc)
	arc.position = Vector3(0, 1.0 * sc, 0.55 * sc)
	arc.rotation = Vector3(PI * 0.5, 0, 0.6)
	arc.scale = Vector3(1.0, 0.08, 0.6)
	var tw := arc.create_tween()
	tw.tween_property(arc, "rotation:z", -0.6, 0.12)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.tween_callback(arc.queue_free)


func _build_model() -> void:
	# Filipino folklore look (walker = Aswang, runner = Tiyanak, brute = Kapre, boss = Tikbalang).
	var r := FolkloreModels.build(type)
	_model = r.model
	_model.scale = Vector3.ONE * float(_s["scale"])   # as _animate keeps it, so the hitbox is measured at full size
	add_child(_model)
	_body = r.body
	_head = r.head
	_arm_l = r.arm_l
	_arm_r = r.arm_r
	_leg_l = r.leg_l
	_leg_r = r.leg_r
	_mats = r.meshes
	_staff = r.get("staff")
	FxShadows.trim(_model)   # Smooth graphics: creatures cast no shadow
	if not flyer and _staff == null:
		_arm_l.rotation.x = -1.35
		_arm_r.rotation.x = -1.25


## The hitbox is as tall as the model really is (head, hair, horns), measured from its meshes: the old capsule was
## a fixed 1.7 m times the scale, and a Kapre's head stood above it, so shots there passed through (user: "the
## kapre sometimes when i shoot its head the bullet is just passing through"). The width stays the walking
## width (the navmesh's agent size). A manananggal's hitbox rides with its body (_animate_flyer).
var _hit_off := 0.0   # flyer: the hitbox centre above the model's origin


func _fit_hitbox() -> void:
	var col := get_node_or_null("Collision") as CollisionShape3D
	var cap := col.shape as CapsuleShape3D if col else null
	if cap == null or _model == null:
		return
	var box := FolkloreModels.mesh_box(_model)
	if box.size.y <= 0.1:
		return
	if not flyer and box.position.y > 0.0:   # a walker that floats (the Penanggalan Mother): hittable down to the ground
		box = box.merge(AABB(Vector3(box.position.x, 0.0, box.position.z), Vector3.ZERO))
	cap.height = maxf(box.size.y, cap.radius * 2.0 + 0.1)
	var mid := box.position.y + box.size.y * 0.5   # in the model's own space
	_hit_off = mid
	col.position.y = _model.position.y + mid


func _build_hp_bar(sc: float) -> void:
	if _hp_root:
		_hp_root.queue_free()
	if FinalBossRules.NAMES.has(type):
		return   # the final boss's health is the FinalBossBar across the top of the screen
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0, 2.25 * sc + 0.2 + (HOVER + 0.4 if flyer else 0.0), 0)
	add_child(_hp_root)
	var w := 0.9 if type != "boss" else 2.2
	var bg := _bar_quad(Vector2(w + 0.06, 0.14), Color(0.08, 0.05, 0.08, 0.85), 0)
	_hp_root.add_child(bg)
	_hp_fg = _bar_quad(Vector2(w, 0.09), Color("7ee081"), 1)
	_hp_root.add_child(_hp_fg)
	_hp_root.visible = false


func _bar_quad(size: Vector2, c: Color, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.render_priority = priority
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _update_hp_bar() -> void:
	if _hp_fg == null:
		return
	var f := clampf(float(health.hp) / float(health.max_hp), 0.0, 1.0)
	_hp_root.visible = f < 1.0 and f > 0.0
	var q := _hp_fg.mesh as QuadMesh
	var full := 0.9 if type != "boss" else 2.2
	q.size.x = full * f
	q.center_offset.x = -full * (1.0 - f) * 0.5
	(q.material as StandardMaterial3D).albedo_color = Color("ff5a5a").lerp(Color("7ee081"), f)


static func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


func _fx_parent() -> Node:
	if is_inside_tree() and get_tree().current_scene:
		return get_tree().current_scene
	return get_parent()


func _popup(text: String, at: Vector3) -> void:
	# On the body: some hits report where they came from (a bell's ring, a whirl), not where they landed.
	HitPopup.show(_fx_parent(), text, at if at.distance_to(aim_point()) < 1.6 else aim_point())


## Voxel debris burst, spirit wisp and dust puff (DeathFx). Lives in the world, so it survives this node.
func _poof(at: Vector3) -> void:
	var host := _fx_parent()
	if host == null:
		return
	var pd := Prof.begin()
	DeathFx.poof(host, at, global_position.y, float(_s["scale"]), DeathFx.palette(type), type.begins_with("boss"))
	Prof.end("death fx", pd)
