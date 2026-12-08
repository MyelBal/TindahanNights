class_name NunoBrain
extends CreatureBrain
## The Nuno sa Punso digs along its lane underground (untargetable), rises as a mound, and for 7 s heals
## the creatures around it and hurts players standing close. It has to die first, from a distance. On the
## store leg (its lane is walked) it stays risen and fights like a walker. It is targetable in every state
## but dig: an unkillable creature would hold the night open.

const MOUND_SEC := 7.0
const START_MOUND := 1.0   # it begins as a mound at its cave, then digs
const RISE_SEC := 0.8
const DIG_MIN_SEC := 2.5
const DIG_MIN_M := 11.0
const HEAL_EVERY := 2.0
const HEAL_R := 5.0
const HEAL_FRAC := 0.08
const HEAL_MAX := 40
const HURT_R := 3.2
const HURT_DPS := 6
const WARN_SEC := 1.0
const SUNK_MAX := 1.4

var _st := "mound"
var _t := MOUND_SEC - START_MOUND
var _dug_from := 0.0         # the creature's `progress` when the dig began
var _heal_t := 0.0
var _hurt_t := 0.0
var _look_dug := false       # every peer: drawn underground
var _mound: MeshInstance3D   # the earth that slides along above it while it digs


## The next state. `t`: seconds in `st`; `walked`: metres dug; `store_leg`: its lane is walked, it never digs.
static func next(st: String, t: float, walked: float, store_leg: bool) -> String:
	match st:
		"dig":   # on the store leg there is nothing left to dig along: it rises where it is
			return "rise" if store_leg or (t >= DIG_MIN_SEC and walked >= DIG_MIN_M) else "dig"
		"rise":
			return "mound" if t >= RISE_SEC else "rise"
		"mound":
			if t < MOUND_SEC:
				return "mound"
			return "walk" if store_leg else "dig"
		"walk":
			return "walk"   # the store leg: it stays risen
	return "walk"   # an unknown state fails closed: a plain walker


func host_step(delta: float) -> bool:
	_t += delta
	var store_leg := z.path.is_empty() or z._wp >= z.path.size()
	var to := next(_st, _t, z.progress - _dug_from, store_leg)
	if to != _st:
		_enter(to)
	if _st == "mound":
		_mound_tick(delta)
	return _st in ["mound", "rise"]


func _enter(to: String) -> void:
	_st = to
	_t = 0.0
	match to:
		"dig":
			_dug_from = z.progress
			z.untargetable = true
			z.brain_fx.rpc("dig", z.global_position)
		"rise", "walk":
			z.untargetable = false
			z.brain_fx.rpc("rise", z.global_position)
		"mound":
			_heal_t = HEAL_EVERY
			_hurt_t = WARN_SEC
			z.brain_fx.rpc("warn", z.global_position)


## Host, while risen: every 2 s heal the others near, and after the warning ring hurt players too close.
func _mound_tick(delta: float) -> void:
	_heal_t -= delta
	if _heal_t <= 0.0:
		_heal_t = HEAL_EVERY
		_heal_around()
	_hurt_t -= delta
	if _hurt_t <= 0.0:
		_hurt_t = 1.0   # 6 damage a second, after the first second's green ring
		for p in living_players():
			if Vector2(p.global_position.x - z.global_position.x, p.global_position.z - z.global_position.z).length() <= HURT_R:
				p.apply_damage(HURT_DPS)


func _heal_around() -> void:
	var enemies := z.get_parent()
	if enemies == null:
		return
	for e in enemies.get_children():
		if e == z or not e is Zombie or e.type.begins_with("boss") or e.type == "bakunawa" or e.health.is_dead():
			continue
		if Vector2(e.global_position.x - z.global_position.x, e.global_position.z - z.global_position.z).length() > HEAL_R:
			continue
		var amount := mini(HEAL_MAX, int(ceil(e.health.max_hp * HEAL_FRAC)))
		e.health.heal(amount)
		e.show_hit.rpc(e.health.hp, 0, e.global_position)   # amount 0 only refreshes the bar


# --- Every peer ---------------------------------------------------------------------

func fx(kind: String, at: Vector3) -> void:
	match kind:
		"dig":
			_look_dug = true
			_puff(at)
		"rise":
			_look_dug = false
			_puff(at)
			Snd.play(z, "thud", at, -6.0)
		"warn":   # the green ring where the mound will hurt
			var host := z.get_tree().current_scene if z.is_inside_tree() else null
			if host:
				var ring := FxKit.ground("blight", Color("7dff8a"), HURT_R)
				host.add_child(ring)
				ring.global_position = Vector3(at.x, 0.14, at.z)
				FxKit.play(ring, WARN_SEC)


func animate(delta: float) -> void:
	super.animate(delta)
	z.sunk = move_toward(z.sunk, SUNK_MAX if _look_dug else 0.0, delta * SUNK_MAX / 0.5)
	if _mound == null and z.is_inside_tree():
		_mound = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.5, 0.9)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("6b4a2f")
		bm.material = mat
		_mound.mesh = bm
		_mound.position = Vector3(0, 0.2, 0)
		z.add_child(_mound)
	if _mound:
		_mound.visible = _look_dug


func _puff(at: Vector3) -> void:
	var host := z.get_tree().current_scene if z.is_inside_tree() else null
	if host == null:
		return
	var bits := FxKit.bits(Color("7a5134"), 10)
	host.add_child(bits)
	bits.global_position = Vector3(at.x, 0.3, at.z)
	FxKit.play(bits, 0.5)
