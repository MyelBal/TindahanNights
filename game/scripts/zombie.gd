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
	"walker": {"hp": 40, "speed": 2.2, "dmg": 8, "scale": 1.0, "knock": 1.0, "reach": 1.0},
	"runner": {"hp": 25, "speed": 4.2, "dmg": 6, "scale": 0.92, "knock": 1.3, "reach": 1.0},
	"brute": {"hp": 160, "speed": 1.4, "dmg": 20, "scale": 1.45, "knock": 0.35, "reach": 1.25},
	"boss": {"hp": 1200, "speed": 1.8, "dmg": 30, "scale": 2.6, "knock": 0.05, "reach": 1.8},
}
const ATTACK_RANGE := 1.2
const ATTACK_COOLDOWN := 1.0
const ATTACK_WINDUP := 0.35
const AGGRO_RANGE := 8.0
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

var health: Health
var _s: Dictionary = STATS["walker"]
var _knock := Vector3.ZERO
var _attack_cd := 0.0
var _t := 0.0
var _atk_t := 0.0
var _flash := 0.0
var _last_pos := Vector3.ZERO
var _moving := false
var _model: Node3D
var _body: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _mats: Array = []  # [[StandardMaterial3D, base Color], ...] for the hit flash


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


# --- Lifecycle ---------------------------------------------------------------------

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	health = Health.new()
	add_child(health)
	_apply_type()
	_last_pos = position
	_t = randf() * 10.0  # desync the shuffle between zombies (cosmetic)


func _set_type(v: String) -> void:
	type = v if STATS.has(v) else "walker"
	if health:  # already set up: rebuild for the new type
		_apply_type()


func _apply_type() -> void:
	_s = stats(type)
	health.max_hp = _s["hp"]
	health.reset()
	var sc: float = _s["scale"]
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35 * sc
		cap.height = 1.7 * sc
		col.shape = cap
		col.position = Vector3(0, 0.85 * sc, 0)
	if _model:
		remove_child(_model)
		_model.queue_free()
	_build_model()


func _physics_process(delta: float) -> void:
	_t += delta
	if state != State.DEAD and multiplayer.is_server():
		_host_step(delta)
	_animate(delta)


# --- Host logic --------------------------------------------------------------------

func _host_step(delta: float) -> void:
	var players := _player_nodes()
	var positions: Array[Vector3] = []
	for p in players:
		positions.append(p.global_position)
	var target := pick_target(global_position, positions, store_pos, AGGRO_RANGE)
	var idx := positions.find(target)
	var target_node: Node3D = players[idx] if idx >= 0 else null
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	var reach: float = ATTACK_RANGE * float(_s["reach"]) if target_node else store_reach
	var in_range := dist <= reach

	var move := Vector3.ZERO
	if not in_range and dist > 0.01:
		# Lurching gait: surges forward, then drags a step.
		var lurch := 0.6 + 0.4 * absf(sin(_t * float(_s["speed"]) * 1.3))
		move = to / dist * float(_s["speed"]) * lurch
	velocity.x = move.x + _knock.x
	velocity.z = move.z + _knock.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	move_and_slide()
	if dist > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 8.0, 0.0, 1.0))

	_attack_cd -= delta
	if in_range:
		if state != State.ATTACK:
			state = State.ATTACK
			_attack_cd = maxf(_attack_cd, ATTACK_WINDUP)
		if _attack_cd <= 0.0:
			_attack_cd = ATTACK_COOLDOWN
			var dmg: int = _s["dmg"]
			if target_node:
				if target_node.has_method("apply_damage"):
					target_node.apply_damage(dmg)
			else:
				hit_store.emit(dmg)
	else:
		state = State.WALK


func _player_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var scene := get_tree().current_scene
	var root := scene.get_node_or_null("Players") if scene else null
	if root == null:
		return out
	for c in root.get_children():
		if c is Node3D and c.visible:
			out.append(c)
	return out


## Host only (called by Bullet on the host).
func apply_hit(amount: int, shooter: int, at: Vector3) -> void:
	if not multiplayer.is_server() or health.is_dead():
		return
	var killed_now := health.take_damage(amount)
	var push := global_position - at
	push.y = 0.0
	if push.length() > 0.01:
		_knock += push.normalized() * KNOCKBACK * float(_s["knock"])
	show_hit.rpc(health.hp, amount, at)
	if killed_now:
		state = State.DEAD
		collision_layer = 0
		killed.emit(type, shooter)
		die.rpc(global_position)
		# Short delay so the death rpc reaches clients before the spawner despawns the node.
		get_tree().create_timer(0.25).timeout.connect(queue_free)


# --- Broadcast cosmetics -----------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func show_hit(hp: int, amount: int, at: Vector3) -> void:
	health.hp = hp
	if amount > 0:
		_flash = FLASH_SEC
		_popup(str(amount), at)


@rpc("authority", "call_local", "reliable")
func die(at: Vector3) -> void:
	state = State.DEAD
	visible = false
	_poof(at)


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

	if state == State.ATTACK:
		_atk_t += delta
		var ph := fmod(_atk_t, ATTACK_COOLDOWN) / ATTACK_COOLDOWN
		var swipe := sin(ph * TAU)
		_arm_l.rotation.x = -1.5 + swipe * 0.7
		_arm_r.rotation.x = -1.5 - swipe * 0.7
		_body.rotation.x = lerpf(_body.rotation.x, 0.25 + maxf(swipe, 0.0) * 0.2, k)
		_head.rotation.x = 0.15 + sin(ph * TAU * 2.0) * 0.12  # chomp
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, k)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, k)
	else:
		_atk_t = 0.0
		var amp := 0.55 if _moving else 0.0
		# One stiff leg drags behind: the shuffle.
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, sin(f) * amp, k)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -sin(f) * amp * 0.45, k)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.35 + sin(f * 0.5) * 0.12, k)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.25 - sin(f * 0.5 + 1.0) * 0.12, k)
		_body.rotation.x = lerpf(_body.rotation.x, 0.12, k)
		_head.rotation.x = lerpf(_head.rotation.x, 0.0, k)
	# Side-to-side lurch and lolling head on every peer.
	_body.rotation.z = sin(f * 0.5) * (0.14 if _moving else 0.05)
	_head.rotation.z = 0.22 + sin(_t * 1.7) * 0.08
	_model.position.y = absf(sin(f)) * 0.07 if _moving else lerpf(_model.position.y, 0.0, k)

	var sc: float = _s["scale"]
	if _flash > 0.0:
		_flash -= delta
		var w := clampf(_flash / FLASH_SEC, 0.0, 1.0)
		for m in _mats:
			m[0].albedo_color = m[1].lerp(Color.WHITE, w * 0.85)
		_model.scale = Vector3(sc * (1.0 + w * 0.18), sc * (1.0 - w * 0.12), sc * (1.0 + w * 0.18))
		if _flash <= 0.0:
			for m in _mats:
				m[0].albedo_color = m[1]
	else:
		_model.scale = Vector3.ONE * sc


func _build_model() -> void:
	var big := type == "brute" or type == "boss"
	var shirt: Color = SHIRTS.get(type, SHIRTS["walker"])
	var eye := BOSS_EYE if type == "boss" else EYE
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)

	# Legs pivot at the hip.
	_leg_l = _pivot(_model, Vector3(-0.15, 0.5, 0))
	_leg_r = _pivot(_model, Vector3(0.15, 0.5, 0))
	for leg in [_leg_l, _leg_r]:
		Player._box(leg, Vector3(0.22, 0.38, 0.25), Vector3(0, -0.19, 0), PANTS)
		Player._box(leg, Vector3(0.2, 0.12, 0.22), Vector3(0, -0.44, 0), SKIN_DARK)  # bare shin
	if type == "runner":  # torn shorts: more shin showing
		Player._box(_leg_l, Vector3(0.21, 0.2, 0.23), Vector3(0, -0.3, 0.005), SKIN)

	# Upper body pivots at the hip so it can hunch and lurch.
	_body = _pivot(_model, Vector3(0, 0.5, 0))
	var torso_w := 0.72 if big else 0.6
	Player._box(_body, Vector3(torso_w, 0.6, 0.34), Vector3(0, 0.3, 0), shirt)
	# Torn clothes: skin patches through holes, ragged hem, a dangling strip.
	Player._box(_body, Vector3(0.16, 0.14, 0.02), Vector3(0.12, 0.38, 0.175), SKIN)
	Player._box(_body, Vector3(0.1, 0.1, 0.02), Vector3(-0.16, 0.18, 0.175), SKIN_DARK)
	Player._box(_body, Vector3(0.12, 0.12, 0.02), Vector3(-0.1, 0.44, -0.175), SKIN)
	Player._box(_body, Vector3(0.14, 0.1, 0.35), Vector3(-0.18, -0.03, 0), shirt.darkened(0.2))
	Player._box(_body, Vector3(0.1, 0.16, 0.35), Vector3(0.2, -0.06, 0), shirt.darkened(0.2))
	Player._box(_body, Vector3(0.06, 0.2, 0.03), Vector3(0.05, -0.08, 0.17), shirt.darkened(0.35))
	if big:  # shoulder lumps
		Player._box(_body, Vector3(0.24, 0.2, 0.36), Vector3(-0.42, 0.52, 0), shirt.darkened(0.1))
		Player._box(_body, Vector3(0.24, 0.2, 0.36), Vector3(0.42, 0.52, 0), shirt.darkened(0.1))

	# Arms pivot at the shoulder and reach forward (+Z).
	var arm_x := 0.46 if big else 0.4
	_arm_l = _pivot(_body, Vector3(-arm_x, 0.52, 0))
	_arm_r = _pivot(_body, Vector3(arm_x, 0.52, 0))
	for arm in [_arm_l, _arm_r]:
		Player._box(arm, Vector3(0.19, 0.22, 0.21), Vector3(0, -0.1, 0), shirt.darkened(0.1))  # torn sleeve
		Player._box(arm, Vector3(0.16, 0.34, 0.18), Vector3(0, -0.36, 0), SKIN)
		Player._box(arm, Vector3(0.17, 0.08, 0.19), Vector3(0, -0.56, 0), SKIN_DARK)  # knuckles
	_arm_l.rotation.x = -1.35
	_arm_r.rotation.x = -1.25

	# Big cute head with glowing eyes, stitched mouth and a bandage.
	_head = _pivot(_body, Vector3(0, 0.62, 0.02))
	Player._box(_head, Vector3(0.54, 0.5, 0.5), Vector3(0, 0.25, 0), SKIN)
	Player._box(_head, Vector3(0.56, 0.1, 0.52), Vector3(0, 0.46, 0), SKIN_DARK)  # scalp shadow
	Player._box(_head, Vector3(0.14, 0.12, 0.03), Vector3(-0.12, 0.28, 0.255), Color("1b1f16"))
	Player._box(_head, Vector3(0.14, 0.12, 0.03), Vector3(0.12, 0.25, 0.255), Color("1b1f16"))
	_glow(Player._box(_head, Vector3(0.08, 0.07, 0.03), Vector3(-0.12, 0.28, 0.27), eye), eye)
	_glow(Player._box(_head, Vector3(0.08, 0.07, 0.03), Vector3(0.12, 0.25, 0.27), eye), eye)
	Player._box(_head, Vector3(0.24, 0.05, 0.03), Vector3(0, 0.1, 0.255), Color("2a1f1f"))  # mouth
	Player._box(_head, Vector3(0.04, 0.05, 0.03), Vector3(-0.05, 0.075, 0.265), Color("efe8d0"))  # tooth
	Player._box(_head, Vector3(0.04, 0.05, 0.03), Vector3(0.06, 0.125, 0.265), Color("efe8d0"))
	var bandage := Player._box(_head, Vector3(0.58, 0.08, 0.2), Vector3(0, 0.4, 0.17), Color("e7dcc4"))
	bandage.rotation.z = 0.25
	if type == "boss":
		var gold := Color("e8c547")
		Player._box(_head, Vector3(0.5, 0.1, 0.5), Vector3(0, 0.55, 0), gold)
		for x in [-0.18, 0.0, 0.18]:
			Player._box(_head, Vector3(0.1, 0.14, 0.1), Vector3(x, 0.66, 0.2), gold)
		Player._box(_body, Vector3(torso_w + 0.04, 0.5, 0.08), Vector3(0, 0.2, -0.22), Color("7a1f2b"))  # cape

	_mats.clear()
	_collect_mats(_model)


static func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


static func _glow(mi: MeshInstance3D, c: Color) -> void:
	var mat := (mi.mesh as BoxMesh).material as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 3.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _collect_mats(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mat := (c.mesh as BoxMesh).material as StandardMaterial3D
			if mat:
				_mats.append([mat, mat.albedo_color])
		_collect_mats(c)


func _fx_parent() -> Node:
	if is_inside_tree() and get_tree().current_scene:
		return get_tree().current_scene
	return get_parent()


func _popup(text: String, at: Vector3) -> void:
	var host := _fx_parent()
	if host == null:
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = Color("c8ff5a")
	host.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.6, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.1, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(l.queue_free)


## Voxel debris burst + dust puff. Lives in the world, so it survives this node being freed.
func _poof(at: Vector3) -> void:
	var host := _fx_parent()
	if host == null:
		return
	var sc: float = _s["scale"]
	var shirt: Color = SHIRTS.get(type, SHIRTS["walker"])
	var palette := [SKIN, SKIN_DARK, shirt, PANTS, SKIN]
	var center := at
	center.y = global_position.y + 0.9 * sc
	var count := 10 + int(sc * 4.0)
	for i in count:
		var root := Node3D.new()
		host.add_child(root)
		root.global_position = center + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), randf_range(-0.2, 0.2)) * sc
		var size := randf_range(0.08, 0.16) * sc
		Player._box(root, Vector3.ONE * size, Vector3.ZERO, palette[i % palette.size()])
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.6, 1.4) * sc
		var peak := root.global_position + out * 0.5 + Vector3(0, randf_range(0.4, 0.9) * sc, 0)
		var land := root.global_position + out
		land.y = global_position.y + size * 0.5
		root.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		var tw := root.create_tween()
		tw.tween_property(root, "global_position", peak, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(root, "global_position", land, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_interval(randf_range(0.3, 0.6))
		tw.tween_property(root, "scale", Vector3.ZERO, 0.25)
		tw.tween_callback(root.queue_free)
	for i in 6:
		var puff := Node3D.new()
		host.add_child(puff)
		puff.global_position = center + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.2), randf_range(-0.3, 0.3)) * sc
		Player._box(puff, Vector3.ONE * 0.3 * sc, Vector3.ZERO, Color("c9cfc0"))
		puff.scale = Vector3.ONE * 0.4
		var tw := puff.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "scale", Vector3.ONE * 1.4, 0.35)
		tw.tween_property(puff, "global_position:y", puff.global_position.y + 0.5 * sc, 0.35)
		tw.chain().tween_property(puff, "scale", Vector3.ZERO, 0.15)
		tw.chain().tween_callback(puff.queue_free)
