class_name DemoCreature
extends Node3D
## A creature in the armory's diorama (TowerDemo): walks the stage's lane toward the store end, takes the
## real tower's hits, statuses and throws (the same calls Tower makes on a night Zombie), stops to beat on
## tanods and fences in its way, and walks in again after it falls or reaches the end. Nothing here touches
## the game's state or the network.

## The night creature's script: its STATS and movement constants (zombie.gd has no class name).
const Z := preload("res://scripts/zombie.gd")

var type := "walker"
var flyer := false
var progress := 0.0      # meters along the lane (the "first" target is the one furthest along)
var health: Health
var _s: Dictionary       # Z.STATS for its kind (hp, speed, dmg, scale, knock)
var _burn_t := 0.0       # read by the Lechon Pit's spread
var _burn_dps := 0.0
var _burn_acc := 0.0
var _burn_shown := 0     # burn damage not yet popped up: shown as one number every BURN_POP s, not every tick
var _burn_pop := 0.0
const BURN_POP := 0.5
const RESPAWN_SEC := 1.2   # after it falls it walks in again from the cave
var _respawn_t := 0.0
var _slow := 0.0
var _slow_t := 0.0
var _frozen_t := 0.0
var _knock := 0.0        # m/s back down the lane, decaying (Kampanaryo throws, knockback hits)
var _hit_t := 0.0
var _attack_cd := 0.0
var _t := 0.0
var _legs: Array = []
var _model: Node3D
var _flames: Array[MeshInstance3D] = []
var _lane_z := 0.0
var _start_x := 0.0
var _end_x := 0.0


## `lane_z`: where the lane runs (along x); the creature walks from `start_x` to `end_x`.
func setup(kind: String, lane_z: float, start_x: float, end_x: float) -> void:
	type = kind
	flyer = kind in FolkloreModels.FLYING
	_s = Z.STATS.get(kind, Z.STATS.walker)
	_lane_z = lane_z
	_start_x = start_x
	_end_x = end_x
	health = Health.new()
	health.max_hp = int(_s.hp)
	add_child(health)
	var r: Dictionary = FolkloreModels.build(kind)
	_model = r.model
	_model.scale = Vector3.ONE * float(_s.scale)
	add_child(_model)
	_legs = [r.get("leg_l"), r.get("leg_r")]
	rotation.y = PI * 0.5   # faces +x, down the lane


func place(x: float) -> void:
	health.reset()
	_burn_t = 0.0
	_slow_t = 0.0
	_frozen_t = 0.0
	_knock = 0.0
	visible = true
	position = Vector3(x, Z.HOVER if flyer else 0.0, _lane_z)
	# A teleport: with physics interpolation on (project.godot) the renderer would draw it sliding from where it
	# fell for a tick, so the dead creature flashed back up after its death burst (user: "after the killing
	# effect the creature model comes up breifly then dissapear").
	reset_physics_interpolation()
	progress = x - _start_x


func _process(delta: float) -> void:
	_t += delta
	if health.is_dead():
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			place(_start_x - randf() * 2.0)
		return
	_tick_status(delta)
	if health.is_dead():
		return
	var x := position.x
	var block := _blocker(x)
	var walk := float(_s.speed) * (1.0 - _slow) * (0.0 if _frozen_t > 0.0 else 1.0)
	if block:
		walk = 0.0
		_attack_cd -= delta
		if _attack_cd <= 0.0:   # beats on the tanod or fence in its way, like a night creature
			_attack_cd = Z.ATTACK_COOLDOWN
			block.set_meta("hp", int(block.get_meta("hp", 0)) - int(_s.dmg))
	x += (walk - _knock) * delta
	_knock = move_toward(_knock, 0.0, Z.KNOCK_DECAY * delta)
	var wrapped := x > _end_x
	if wrapped:   # reached the store end: walks in again from the start
		x = _start_x - randf() * 2.0
	position.x = maxf(x, _start_x - 6.0)
	if wrapped:
		reset_physics_interpolation()   # a teleport, not a slide back down the lane (see place)
	progress = position.x - _start_x
	position.y = (Z.HOVER + sin(_t * 2.0) * 0.15) if flyer else absf(sin(_t * 7.0)) * 0.05
	var sw := sin(_t * 8.0 * float(_s.speed) * 0.4) * (0.0 if walk <= 0.0 else 0.6)
	for k in _legs.size():
		if _legs[k] is Node3D:
			(_legs[k] as Node3D).rotation.x = sw * (1.0 if k == 0 else -1.0)
	_hit_t = maxf(0.0, _hit_t - delta)
	_model.scale = Vector3.ONE * float(_s.scale) * (1.0 + 0.25 * _hit_t)
	if _burn_t > 0.0 or not _flames.is_empty():
		if _flames.is_empty():
			_flames = BurnFlames.build(self)
		BurnFlames.pose(_flames, _t, float(_s.scale), _burn_t > 0.0)


## The tanod or fence (with health left) standing just ahead on the lane, if any. Flyers pass over them.
func _blocker(x: float) -> Node3D:
	if flyer:
		return null
	for b in get_tree().get_nodes_in_group("stage_troops"):
		var n := b as Node3D
		if n == null or not n.visible or int(n.get_meta("hp", 0)) <= 0 or not get_parent().is_ancestor_of(n):
			continue
		var dx := n.global_position.x - x
		if dx > 0.0 and dx < 1.0 and absf(n.global_position.z - _lane_z) < 1.6:
			return n
	return null


func _tick_status(delta: float) -> void:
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
			_burn_shown += d
			_burn(d)
	_burn_pop -= delta
	if _burn_shown > 0 and _burn_pop <= 0.0:
		_burn_pop = BURN_POP
		_popup(str(_burn_shown), aim_point() + Vector3(0, 0.3, 0), Color("ffa24a"))
		_burn_shown = 0


func _burn(d: int) -> void:
	if not health.is_dead() and health.take_damage(d):
		_fall()


# --- What Tower calls on a creature (the same names and arguments as Zombie) ---------------------------

func apply_hit(amount: int, _shooter: int, at: Vector3, knock := false, _zone := "") -> void:
	if health.is_dead() or amount <= 0:
		return
	_hit_t = 1.0
	if knock:
		_knock = maxf(_knock, sqrt(2.0 * Z.KNOCK_DECAY * 0.6 * float(_s.knock)))
	_popup(str(amount), at if at.distance_to(aim_point()) < 1.6 else aim_point())   # on the body, never the tower
	if health.take_damage(amount):
		_fall()


func apply_status(kind: String, amount: float, dur: float, _by := -2) -> void:
	if health.is_dead():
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


## Thrown back `meters` down the lane (the Kampanaryo), decaying to a stop like a night creature.
func aim_point() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


func knock_back(meters: float, _from: Vector3) -> void:
	if health.is_dead() or meters <= 0.0:
		return
	_knock = sqrt(2.0 * Z.KNOCK_DECAY * meters)


## Dies like a night creature: the burst of bits, the spirit wisp and the coins (DeathFx), and the kill sound.
func _fall() -> void:
	visible = false
	_respawn_t = RESPAWN_SEC
	for f in _flames:
		f.visible = false
	var host := get_parent()
	var boss := type.begins_with("boss")
	var shirt: Color = Z.SHIRTS.get(type, Z.SHIRTS["walker"])
	DeathFx.poof(host, global_position, global_position.y, float(_s.scale), [Z.SKIN, Z.SKIN_DARK, shirt, Z.PANTS, Z.SKIN], boss)
	DeathFx.coin_pop(host, global_position, global_position.y, boss)
	Snd.play(self, "kill", null, -11.0)


func _popup(text: String, at: Vector3, c := Color("fff4d6")) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 12
	l.pixel_size = 0.006
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	get_parent().add_child(l)
	l.global_position = at + Vector3(randf_range(-0.2, 0.2), 0.4, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.6, 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)
