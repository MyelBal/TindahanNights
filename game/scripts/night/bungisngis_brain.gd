class_name BungisngisBrain
extends CreatureBrain
## The one-eyed laughing giant: walks, then every few seconds picks a tower (else a player) 4 to 14 m away,
## laughs with a rock over its head, and throws it. A HEAD hit during the laugh (guns only: towers name no
## zone) hits the eye: it is dazed, drops the rock on itself and takes more damage.

const EVERY := 7.0        # s between throws (walking time)
const FIRST := 5.0        # s from spawn to the first
const RETRY := 1.0        # s before it looks again when nothing is in range
const LAUGH_SEC := 1.4
const THROW_SEC := 0.7
const DAZE_SEC := 3.0
const NEAR := 4.0
const FAR := 14.0
const SPLASH_R := 2.0
const PLAYER_DMG := 14
const SELF_DMG := 40
const DAZE_MULT := 1.5

var _st := "walk"
var _t := EVERY - FIRST      # walking: seconds since the last throw; else seconds in the state
var _target := Vector3.ZERO
var _eye := false            # the eye was hit this laugh
var _self_hit := false       # the rock's own damage must not be multiplied
# Looks, every peer (set by fx):
var _pose := ""
var _pose_t := 0.0
var _rock: MeshInstance3D


## The next state. `t`: walking = seconds since the last throw, else seconds in `st`.
static func next(st: String, t: float, has_target: bool, eye_hit: bool) -> String:
	match st:
		"walk":
			return "laugh" if t >= EVERY and has_target else "walk"
		"laugh":
			if eye_hit:
				return "dazed"
			return "throw" if t >= LAUGH_SEC else "laugh"
		"throw":
			return "walk" if t >= THROW_SEC else "throw"
		"dazed":
			return "walk" if t >= DAZE_SEC else "dazed"
	return "walk"   # an unknown state fails closed: back to walking


func host_step(delta: float) -> bool:
	_t += delta
	var want := _pick() if _st == "walk" and _t >= EVERY else Vector3.INF
	var to := next(_st, _t, want != Vector3.INF, _eye)
	if _st == "walk" and _t >= EVERY and to == "walk":
		_t = EVERY - RETRY   # nothing in range: look again in a second
	if to != _st:
		_enter(to, want)
	return _st != "walk"


func on_hit(amount: int, zone: String) -> int:
	if _self_hit:
		return amount
	if _st == "laugh" and zone == "head":
		_eye = true
	return int(round(amount * DAZE_MULT)) if _st == "dazed" else amount


func _enter(to: String, want: Vector3) -> void:
	var from := _st
	_st = to
	_t = 0.0
	match to:
		"laugh":
			_target = want
			_eye = false
			z.brain_fx.rpc("laugh", _target)
		"throw":
			z.brain_fx.rpc("throw", _target)
		"dazed":
			z.brain_fx.rpc("dazed", z.aim_point())
			_self_hit = true   # the rock falls on its own head
			z.apply_hit(SELF_DMG, 0, z.global_position, false, "")
			_self_hit = false
		"walk":
			if from == "throw":
				_land()


## The nearest tower that is not stunned, else the nearest living player, 4 to 14 m off. INF = none.
func _pick() -> Vector3:
	for tw in towers_within(z.global_position, NEAR, FAR):
		if float(tw.status.get("stun", 0.0)) <= 0.0:
			return tw.global_position
	var best := Vector3.INF
	var best_d := INF
	for p in living_players():
		var d := Vector2(p.global_position.x - z.global_position.x, p.global_position.z - z.global_position.z).length()
		if d >= NEAR and d <= FAR and d < best_d:
			best = p.global_position
			best_d = d
	return best


## The rock lands (host): towers within the splash are stunned (a Kampana or Parol cleanses it), players hurt.
func _land() -> void:
	for tw in towers_within(_target, 0.0, SPLASH_R):
		tw.rpc(&"afflict", "rock")
	for p in living_players():
		if Vector2(p.global_position.x - _target.x, p.global_position.z - _target.z).length() <= SPLASH_R:
			p.apply_damage(PLAYER_DMG)


# --- Every peer ---------------------------------------------------------------------

func fx(kind: String, at: Vector3) -> void:
	var host := z.get_tree().current_scene if z.is_inside_tree() else null
	match kind:
		"laugh":
			_pose = "laugh"
			_pose_t = LAUGH_SEC
			Snd.play(z, "laugh", z.global_position, -2.0)
			if host:
				var ring := FxKit.ground("gaze", Color("ff9a3c"), SPLASH_R)
				host.add_child(ring)
				ring.global_position = Vector3(at.x, 0.14, at.z)
				FxKit.play(ring, LAUGH_SEC + THROW_SEC)
		"throw":
			_pose = ""
			if host:
				_fly_rock(host, at)
		"dazed":
			_pose = "dazed"
			_pose_t = DAZE_SEC
			Snd.play(z, "thud", z.global_position, 0.0)
			if host:
				HitPopup.show(host, "EYE!", at)


func animate(delta: float) -> void:
	super.animate(delta)
	if _rock == null and z._head:
		_rock = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("8a8680")
		bm.material = mat
		_rock.mesh = bm
		_rock.position = Vector3(0, 1.15, 0)
		_rock.visible = false
		z._head.add_child(_rock)
	_pose_t -= delta
	if _pose_t <= 0.0:
		_pose = ""
	var k := clampf(delta * 10.0, 0.0, 1.0)
	if _rock:
		_rock.visible = _pose == "laugh"
	match _pose:
		"laugh":   # both arms overhead on the rock, head thrown back, shaking
			z._arm_l.rotation.x = lerpf(z._arm_l.rotation.x, -3.0, k)
			z._arm_r.rotation.x = lerpf(z._arm_r.rotation.x, -3.0, k)
			z._body.rotation.x = lerpf(z._body.rotation.x, -0.2, k)
			z._head.rotation.x = -0.3 + sin(z._t * 30.0) * 0.08
		"dazed":   # slumped, head hanging, arms down
			z._arm_l.rotation.x = lerpf(z._arm_l.rotation.x, 0.2, k)
			z._arm_r.rotation.x = lerpf(z._arm_r.rotation.x, 0.2, k)
			z._body.rotation.x = lerpf(z._body.rotation.x, 0.35, k)
			z._head.rotation.x = 0.7
			z._head.rotation.z = sin(z._t * 5.0) * 0.25


## The thrown rock: a box that flies from over its head to the target in THROW_SEC and is gone.
func _fly_rock(host: Node, at: Vector3) -> void:
	var rock := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8a8680")
	bm.material = mat
	rock.mesh = bm
	host.add_child(rock)
	var from := z.global_position + Vector3(0, 3.6, 0)
	rock.global_position = from
	var tw := rock.create_tween()
	tw.tween_method(func(f: float) -> void:
		rock.global_position = from.lerp(Vector3(at.x, 0.4, at.z), f) + Vector3(0, sin(f * PI) * 2.5, 0)
		rock.rotation.x = f * 9.0, 0.0, 1.0, THROW_SEC)
	tw.tween_callback(func() -> void:
		Snd.play(rock, "thud", rock.global_position, 0.0)
		rock.queue_free())
