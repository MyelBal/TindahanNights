class_name Bullet
extends Node3D
## A round in flight, local to each screen (docs/NETCODE.md "Shots"). The host's rounds deal the damage; every
## other round is `fx`: drawn at once by the shooter, or from the host's compact shot message (ShotCodec) on
## the other screens. It stops where it lands and deals nothing. Nothing about a round is replicated.

const SPEED := 40.0
const LIFETIME := 1.5
const DAMAGE := 10
const HIT_MASK := 1 | 4
## Gap (m) between the round's back face and the start of its tracer tail.
const BACK_GAP := 0.05
## The furthest a round flies: where its visuals join the true path when it hits nothing.
const REACH := SPEED * LIFETIME
## Your own first-person round's body shows only from this far out: closer, half a metre from the camera, it
## filled the view as a big pale block (its thin tracer still shows it leaving the gun).
const OWN_FP_HIDE := 1.5

var dir := Vector3.FORWARD
var shooter := 1
var damage := DAMAGE
var pierce := 0
var fx := false   # cosmetic only (not the host's damaging round)
var seed := 0     # the shot's pellet seed: hit confirmations name it (ShotCodec)
var _exclude: Array[RID] = []
var _age := 0.0
var _tail: MeshInstance3D
var _round: MeshInstance3D
var _vis_off := Vector3.ZERO   # local-space shift of the visuals, from the shooter's eye-height origin to the gun in their model
var _own_fp := false           # my own round in first person (OWN_FP_HIDE)
var _converge := REACH         # metres along the true path where the shifted visuals join it (where it will land)
var _tail_full := 1.0


static func create(origin: Vector3, direction: Vector3, shooter_id: int, dmg := DAMAGE, pierce_count := 0, gun := "pistol", level := 1) -> Bullet:
	var b := Bullet.new()
	b.damage = dmg
	b.pierce = pierce_count
	b.position = origin
	b.dir = direction.normalized()
	b.shooter = shooter_id
	# Each gun has its own round (GunRules.LOOKS); at max level a special form (golden, plasma, dragon's
	# breath, lightning).
	var lk := GunRules.look(gun, level)
	var tint: Color = lk.core
	b.set_meta("tint", tint)
	b.set_meta("max", level >= GunRules.MAX_LEVEL)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(float(lk.size), float(lk.size), 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint.lightened(0.5)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	mi.mesh = bm
	mi.position.z = -0.275   # the round's back face starts at the muzzle, not inside the gun
	b._round = mi
	b.add_child(mi)
	# A glowing tracer tail behind the round.
	var tail := FxKit.tracer(Color(tint, 0.9), float(lk.size) * 1.8, float(lk.tail))
	tail.position = Vector3(0, 0, BACK_GAP)   # behind the round (it looks down -Z); _grow_tail() lengthens it out of the muzzle
	tail.scale.z = 0.01
	b._tail = tail
	b._tail_full = float(lk.tail)
	b.add_child(tail)
	b.basis = Basis.looking_at(b.dir, Vector3.UP)
	FxShadows.trim(b)   # Smooth graphics: the round and its tail cast no shadow
	return b


const DEBRIS := {
	"tree": [Color("4f8c3a"), Color("3c7a33"), Color("7a5134")],
	"rock": [Color("8d8a83"), Color("6f6a62"), Color("a8a39a")],
	"store": [Color("6fb3a8"), Color("9a6a43"), Color("b8562e")],
	"plaster": [Color("e8dcc0"), Color("cfc4b0"), Color("b5452f")],
	"wood": [Color("9a6a43"), Color("7a5134"), Color("b07a46")],
	"cloth": [Color("d8c59a"), Color("e85d75"), Color("4a90d9")],
	"clay": [Color("b5562f"), Color("8c3b2a")],
	"plants": [Color("4f8c3a"), Color("ff7aa8"), Color("ffd166")],
	"ground": [Color("8a6b4a"), Color("5b8a3a")],
	"creature": [Color("5a1d2b"), Color("8a2a3a"), Color("3d6b2a")],
	"straw": [Color("e6c66e"), Color("c9a24a")],
}


## Little cubes flying off whatever was hit, colored by its material.
static func impact(from: Node, hit: Dictionary) -> void:
	var c: Object = hit.collider
	var tag := "ground"
	if c is StaticBody3D and c.name == "Blockers":
		var idx: int = hit.get("shape", 0)
		tag = TownBuilder.shape_tags[idx] if idx < TownBuilder.shape_tags.size() else "ground"
	elif c is CharacterBody3D:
		tag = "creature"
	elif c is StaticBody3D and c.has_method("apply_hit"):
		tag = "straw"
	if tag == "edge":
		return
	var cols: Array = DEBRIS.get(tag, DEBRIS["ground"])
	var at: Vector3 = hit.position
	var n: Vector3 = hit.get("normal", Vector3.UP)
	var root := from.get_tree().current_scene
	# A quick white-hot flash where the round lands.
	var fl := FxKit.orb("flash", Color("ffd27a"), 0.42 if tag == "creature" else 0.28)
	root.add_child(fl)
	fl.global_position = at
	FxKit.play(fl, 0.1)
	for i in 5:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * randf_range(0.04, 0.09)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cols[i % cols.size()]
		bm.material = mat
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = at
		var dir := (n + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 1.0), randf_range(-0.8, 0.8))).normalized()
		var end := at + dir * randf_range(0.3, 0.7)
		var tw := mi.create_tween()
		tw.tween_property(mi, "global_position", end, 0.18).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "global_position", Vector3(end.x, maxf(0.02, at.y - 0.5), end.z), 0.3).set_ease(Tween.EASE_IN)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.2)
		tw.tween_callback(mi.queue_free)


func _ready() -> void:
	reset_physics_interpolation()
	var flash_at := global_position
	var owner_node := get_tree().current_scene.get_node_or_null("Players/%d" % shooter)
	var mm := Vector3.INF
	if shooter != multiplayer.get_unique_id() and owner_node and owner_node.has_method("model_muzzle"):
		# Other peers see the shot leave the shooter's model gun, not their first-person eye.
		mm = owner_node.model_muzzle()
	elif owner_node and bool(owner_node.get("fps")) and bool(owner_node.get("fps_combat")) and owner_node.get("fp_arms"):
		# My own first-person shot starts at my eye (Player.shot_origin): draw it from the gun in my hands.
		mm = owner_node.fp_arms.muzzle_global()
	if mm != Vector3.INF and mm.distance_to(global_position) <= 2.5:
		_vis_off = global_transform.basis.inverse() * (mm - global_position)
		flash_at = mm
		# The tracer runs straight from the gun to where the round will land and joins the true path only
		# there. It used to slide onto the true path within 0.12 s, and a first-person round's true path is
		# the line of sight: the round and its tail sat over the crosshair and hid the target (user: "the
		# bullets oftenly blocks the view of the player as if its coming through the eyes").
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + dir * REACH, HIT_MASK)
		var ex: Array[RID] = _exclude.duplicate()
		if owner_node is CollisionObject3D:
			ex.append((owner_node as CollisionObject3D).get_rid())   # not the shooter's own body
		q.exclude = ex
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			_converge = global_position.distance_to(hit.position)
	Snd.play(self, "shoot", global_position, -9.0)
	# Muzzle flash in the round's color (bigger for max-level guns).
	var tint: Color = get_meta("tint", Color("ffb347"))
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	# Your own first-person view: the flash sits half a meter from the camera, so keep it small and ease it in.
	var own_fp: bool = owner_node != null and shooter == multiplayer.get_unique_id() and bool(owner_node.get("fps")) and bool(owner_node.get("fps_combat"))
	_own_fp = own_fp
	if own_fp:
		sm.radius = 0.05 if not get_meta("max", false) else 0.08
	else:
		sm.radius = 0.16 if not get_meta("max", false) else 0.26
	sm.height = sm.radius * 2.0
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = tint.lightened(0.5)
	fm.emission_enabled = true
	fm.emission = tint
	fm.emission_energy_multiplier = 5.0
	sm.material = fm
	fl.mesh = sm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(fl)
	fl.global_position = flash_at
	var ft := fl.create_tween()
	if own_fp:
		fl.scale = Vector3.ONE * 0.1
		ft.tween_property(fl, "scale", Vector3.ONE, 0.05)
	ft.tween_property(fl, "scale", Vector3.ONE * 0.1, 0.08)
	ft.tween_callback(fl.queue_free)
	var shooter_node := get_tree().current_scene.get_node_or_null("Players/%d" % shooter)
	if shooter_node and shooter_node.has_method("recoil"):
		shooter_node.recoil()
	_grow_tail()   # place the round and tail (and any shift to the model gun) before the first frame


## The host's round landed: the hit marker on the host's own screen, or a confirmation to the guest who fired
## it (World.confirm_hit batches them). Her own round on her screen is `fx` and marks nothing by itself: the
## marker and the number come only from a real hit.
func _confirm(at: Vector3, dmg: int, zone: String, killed: bool) -> void:
	var w := get_tree().current_scene
	if shooter == multiplayer.get_unique_id():
		var me := w.get_node_or_null("Players/%d" % shooter)
		if me and me.has_method("mark_hit"):
			me.mark_hit(zone, killed)
	elif w and w.has_method("confirm_hit"):
		w.confirm_hit(shooter, seed, at, dmg, zone, killed)


func _physics_process(delta: float) -> void:
	_age += delta
	_grow_tail()
	var step := dir * SPEED * delta
	if _age >= LIFETIME:
		queue_free()
		return
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step, HIT_MASK)
	q.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var c: Object = hit.collider
		impact(self, hit)
		if c.has_method("apply_hit"):
			if not fx:
				# Where it landed: head x2, body x1, legs and feet x0.65 (from the creature's capsule).
				var z := "body"   # (always a zone: it tells a gun hit from a whirl or a slipper in Zombie.show_hit)
				var col := (c as Node).get_node_or_null("Collision") as CollisionShape3D
				if col and col.shape is CapsuleShape3D:
					var hgt: float = (col.shape as CapsuleShape3D).height
					z = GunRules.zone(float(hit.position.y), col.global_position.y - hgt * 0.5, hgt)
				var dmg := int(round(damage * float(GunRules.ZONES.get(z, 1.0))))
				dmg = BlessHooks.bullet_hit(c as Node, dmg, shooter)   # this night's charms
				var was_dead: bool = c.get("health") != null and c.health.is_dead()
				c.apply_hit(dmg, shooter, hit.position, false, z)
				if not was_dead:
					_confirm(hit.position, dmg, z, c.get("health") != null and c.health.is_dead())
			if pierce > 0:   # a piercing round flies on through the creature (drawn the same on every screen)
				pierce -= 1
				_exclude.append(hit.rid)
				global_position += step
				return
		queue_free()
		return
	global_position += step


## Visible length of the tracer tail `age` seconds after the shot: it grows out of the muzzle as the round
## flies, so it never reaches back through the gun and the shooter (at most `full`, and never longer than the
## distance flown minus the gap).
static func tail_len(age: float, full: float) -> float:
	return clampf(age * SPEED - BACK_GAP, 0.0, full)


func _grow_tail() -> void:
	if _tail == null:
		return
	var tail_n := tail_len(_age, _tail_full)
	_tail.visible = tail_n > 0.0   # nothing to show until the round has flown past the gap
	_tail.scale.z = maxf(tail_n / _tail_full, 0.01)
	var k := vis_blend(_age * SPEED, _converge)
	_tail.position = Vector3(0, 0, BACK_GAP + tail_n * 0.5) + _vis_off * k
	if _round:
		_round.position = Vector3(0, 0, -0.275) + _vis_off * k
		_round.visible = not _own_fp or _age * SPEED >= OWN_FP_HIDE


## How much of the visual shift toward the gun is left once the round has flown `travelled` m of a path whose
## visuals join it `converge` m out: 1 at the muzzle, 0 at the landing point, falling evenly in between, so the
## drawn round moves along the straight line from the gun to where it lands.
static func vis_blend(travelled: float, converge: float) -> float:
	return clampf(1.0 - travelled / maxf(converge, 0.01), 0.0, 1.0)
