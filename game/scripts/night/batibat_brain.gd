class_name BatibatBrain
extends CreatureBrain
## The Batibat, a tree spirit who sits on sleepers: beside a working tower she sits down and the tower sleeps
## (no shots) until she gets up or dies. Sitting still she takes more damage, so that is the moment to shoot.
## A tower's sleep is only ever "asleep for HOLD more seconds", refreshed while she sits: if she vanishes any
## way at all (dawn, a despawn, a lost packet), it wakes by itself.

const REACH := 3.5       # m: a tower this close can be sat by
const SIT_SEC := 4.0
const EVERY := 18.0      # s between two sits, counted from when one starts
const HOLD := 0.8        # s of sleep one refresh gives
const REFRESH := 0.25
const SIT_MULT := 1.5

var _sitting := false
var _t := 0.0            # seconds in the sit
var _rest := 0.0         # seconds until she may sit again
var _refresh_t := 0.0
var _tower: Node         # host: the tower she sits by
var _pose := 0.0         # every peer: seconds of the sitting pose left


## A tower's status (in place): asleep for `sec` more seconds, or awake (0 or less). Tower.doze, tick_status.
static func set_sleep(status: Dictionary, sec: float) -> void:
	if sec > 0.0:
		status["sleep"] = sec
	else:
		status.erase("sleep")


## Whether she is still sitting `t` seconds after she sat down. A tower that is gone ends it.
static func keeps_sitting(t: float, tower_there: bool) -> bool:
	return tower_there and t < SIT_SEC


func host_step(delta: float) -> bool:
	_rest = maxf(0.0, _rest - delta)
	if not _sitting:
		if _rest > 0.0:
			return false
		_tower = _pick()
		if _tower == null:
			return false
		_sitting = true
		_t = 0.0
		_refresh_t = 0.0
		_rest = EVERY
		z.brain_fx.rpc("sit", _tower.global_position)
	_t += delta
	if not keeps_sitting(_t, is_instance_valid(_tower)):
		_sitting = false
		_wake()
		z.brain_fx.rpc("up", z.global_position)
		return false
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = REFRESH
		_tower.rpc(&"doze", HOLD)
	return true


func on_hit(amount: int, _zone: String) -> int:
	return int(round(amount * SIT_MULT)) if _sitting else amount


func died() -> void:
	_wake()


## Host only (a guest never has a _tower): her tower is up again at once.
func _wake() -> void:
	if is_instance_valid(_tower):
		_tower.rpc(&"doze", 0.0)
	_tower = null


## The nearest tower in reach that is working: up its shaft, not stunned, not already sat on.
func _pick() -> Node:
	for tw in towers_within(z.global_position, 0.0, REACH):
		if tw.lift >= 0.98 and float(tw.status.get("stun", 0.0)) <= 0.0 and float(tw.status.get("sleep", 0.0)) <= 0.0:
			return tw
	return null


# --- Every peer ---------------------------------------------------------------------

func fx(kind: String, _at: Vector3) -> void:
	match kind:
		"sit":
			_pose = SIT_SEC
			Snd.play(z, "snore", z.global_position, -2.0)
		"up":
			_pose = 0.0


func animate(delta: float) -> void:
	super.animate(delta)
	_pose = maxf(0.0, _pose - delta)
	z.sunk = move_toward(z.sunk, 0.55 if _pose > 0.0 else 0.0, delta * 2.0)
	if _pose <= 0.0:
		return
	var k := clampf(delta * 10.0, 0.0, 1.0)
	z._leg_l.rotation.x = lerpf(z._leg_l.rotation.x, -1.5, k)
	z._leg_r.rotation.x = lerpf(z._leg_r.rotation.x, -1.5, k)
	z._arm_l.rotation.x = lerpf(z._arm_l.rotation.x, -0.5, k)
	z._arm_r.rotation.x = lerpf(z._arm_r.rotation.x, -0.5, k)
	z._body.rotation.x = lerpf(z._body.rotation.x, 0.15, k)
	z._head.rotation.x = 0.35 + sin(z._t * 2.0) * 0.08   # nodding off with it
