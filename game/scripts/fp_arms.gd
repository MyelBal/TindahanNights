class_name FPArms
extends Node3D
## First-person arms (child of the FPS camera, local player only). They rest below the view, reach toward
## whatever you click, lift and carry a product box at the bottom of the view, and push it into the shelf
## when you restock (the box shrinks away). Purely cosmetic.

const REST_L := Vector3(-0.26, -0.62, -0.42)
const REST_R := Vector3(0.26, -0.62, -0.42)
const CARRY_L := Vector3(-0.15, -0.37, -0.48)
const CARRY_R := Vector3(0.15, -0.37, -0.48)
const BOX_AT := Vector3(0, -0.36, -0.56)
## Holding a pet: both arms reach forward and turn in, the hands cupped under it (user: "when picking up pet
## there should be arms and hand extending and carrying them"). PetActor.HELD_AT puts the pet on them.
# High enough that the hands show: the bottom of the view is about 0.7 x the depth below its middle, so at
# y -0.55 the arms holding a pet were off screen.
const PET_L := Vector3(-0.17, -0.38, -0.4)
const PET_R := Vector3(0.17, -0.38, -0.4)
const PET_TURN := 0.5
var _pet := false

var _l: Node3D
var _r: Node3D
var _box: Node3D
var _carry := ""
var _busy := 0.0
## The right hand's reach or stroke. A new move (a lift above all) kills it: the click that picks a box up also
## plays reach(), whose last step used to land after the lift and leave the right hand at its rest x, off to
## the right of the box (user: "the right arm hand is offset more to right and looks awkward").
var _hand_tw: Tween
# Combat first person: the gun held at eye level (right hand on the grip, left hand under it), with a
# recoil kick, a reload dip and a holster slide (to the hip, out of view) for petting.
const GUN_AT := Vector3(0.17, -0.19, -0.52)
var _combat := false
var _gun: Node3D        # pivot: barrel along -Z
var _gun_id := ""
var _muzzle: Node3D
var _kick := 0.0
var _reload := 0.0      # 0..1 through a reload
var _holster := 0.0     # 0 = in hand, 1 = put away
var holstered := false  # the player wants it away (petting)
var ads := 0.0          # 0..1 aiming down the sights: the gun comes to the centre of the view
const ADS_AT := Vector3(0.05, -0.16, -0.44)   # low and a touch right: the view above the sights stays clear
## Where each hand holds each gun, in the gun mesh's voxels (barrel along -Y, grip toward +Z): [right hand on
## the grip, left hand: under the grip (pistol), on the magazine (SMG), on the pump (shotgun), under the
## barrel (rifle)].
const GRIPS := {
	"pistol": [Vector3(0, -0.5, 3.2), Vector3(-0.6, 0.2, 3.6)],
	"smg": [Vector3(0, 0.3, 3.0), Vector3(-0.4, -3.0, 5.0)],
	"shotgun": [Vector3(0, 1.0, 2.5), Vector3(0, -6.5, 1.8)],
	"rifle": [Vector3(0, -0.5, 2.5), Vector3(0, -8.0, 1.8)],
	"autorifle": [Vector3(0, 0.3, 2.6), Vector3(0, -11.5, 1.2)],
}
const ARM_LEN := 0.21   # an arm's hand sits this far ahead of its root (the elbow), at scale 1
var _body: Node3D       # the gun mesh inside _gun (rotated so the barrel points along -Z)
var _swipe := 0.0       # Ipo-ipo (V): the arms sweep the weapon wide across the whole view, 1 -> 0
var _toss := 0.0        # tsinelas (G): the left arm throws, 1 -> 0
var _cast := 0.0        # Kidlat (L): the left hand goes up to the sky, then throws the bolt down, 1 -> 0
var _charge := Color.TRANSPARENT   # Kidlat aim mode: the left hand raised with sparks of the skill's colour
var _spark: MeshInstance3D


func swipe() -> void:
	_swipe = 1.0


func toss() -> void:
	_toss = 1.0


func cast() -> void:
	_cast = 1.0


## Aim mode on (the skill's colour) or off (transparent): the left hand comes up crackling.
func charge(c: Color) -> void:
	_charge = c
	if c.a > 0.0 and _spark == null:
		_spark = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.012   # a spark on the palm: at 0.4 m from the eye anything bigger reads as a ball
		sm.height = 0.024
		_spark.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.render_priority = 10
		_spark.material_override = m
		_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_spark)
	if _spark:
		(_spark.material_override as StandardMaterial3D).albedo_color = c.lightened(0.2)


func setup(skin: Color, sleeve: Color) -> void:
	_l = _arm(skin, sleeve, -1.0)
	_r = _arm(skin, sleeve, 1.0)
	_l.position = REST_L
	_r.position = REST_R
	visible = true


## One arm: sleeve, forearm and a blocky hand, pointing forward (-Z), drawn on top of the store.
func _arm(skin: Color, sleeve: Color, side: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	for part in [[Vector3(0, 0, 0.12), Vector3(0.075, 0.075, 0.26), sleeve],
			[Vector3(0, 0, -0.08), Vector3(0.062, 0.062, 0.2), skin],
			[Vector3(-0.01 * side, 0.005, -0.21), Vector3(0.085, 0.045, 0.09), skin]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		mat.roughness = 0.85
		bm.material = mat
		mi.mesh = bm
		mi.position = part[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.rotation = Vector3(0.12, -0.18 * side, 0)
	return root


## Reach toward a world point (or straight ahead), then come back.
func reach(target := Vector3.INF) -> void:
	if _l == null or _carry != "":
		return
	var cam := get_parent() as Node3D
	var dir := Vector3(0, -0.15, -1).normalized()
	if target != Vector3.INF and cam:
		dir = (cam.global_transform.affine_inverse() * target).normalized()
	var to := dir * 0.55 + Vector3(0.08, -0.12, 0)
	_busy = 0.45
	var tw := _new_hand_tween()
	tw.tween_property(_r, "position", to, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_r, "position", REST_R, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Petting: the right hand reaches to the head and strokes it three times.
func stroke(target: Vector3) -> void:
	if _l == null or _carry != "":
		return
	_busy = 1.6   # the right hand is busy (combat: the gun is holstered meanwhile)
	var cam := get_parent() as Node3D
	var p := (cam.global_transform.affine_inverse() * target) if cam else Vector3(0, -0.1, -0.6)
	p = p.limit_length(0.7)
	var tw := _new_hand_tween()
	tw.tween_property(_r, "position", p + Vector3(0.05, 0.02, 0.1), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in 3:
		tw.tween_property(_r, "position", p + Vector3(-0.07, -0.01, 0.1), 0.17)
		tw.tween_property(_r, "position", p + Vector3(0.07, 0.01, 0.1), 0.17)
	tw.tween_property(_r, "position", REST_R, 0.25)


func _new_hand_tween() -> Tween:
	if _hand_tw and _hand_tw.is_valid():
		_hand_tw.kill()
	_hand_tw = create_tween()
	return _hand_tw


## Show (pid) or put away ("") the carried box. `into_shelf` plays the push-and-vanish restock move (also
## when the box goes back onto its bodega shelf).
func set_carry(pid: String, into_shelf := false) -> void:
	if _l == null or pid == _carry:
		return
	if _hand_tw and _hand_tw.is_valid():
		_hand_tw.kill()   # both hands belong to the box now
	var had := _carry
	_carry = pid
	if pid != "":
		if _box:
			_box.queue_free()
		_box = Catalog.box_model(pid)
		_box.scale = Vector3.ONE * 0.48
		_box.position = BOX_AT + Vector3(0, -0.45, 0.1)
		add_child(_box)
		for mi in _box.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Bend down, grab, lift into view.
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_l, "position", CARRY_L, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_r, "position", CARRY_R, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_box, "position", BOX_AT, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif had != "" and _box:
		var box := _box
		_box = null
		var tw := create_tween().set_parallel(true)
		if into_shelf:
			tw.tween_property(box, "position", BOX_AT + Vector3(0, 0.05, -0.45), 0.25)
			tw.tween_property(box, "scale", Vector3.ONE * 0.05, 0.3).set_delay(0.08)
			tw.tween_property(_l, "position", CARRY_L + Vector3(0, 0.05, -0.3), 0.22)
			tw.tween_property(_r, "position", CARRY_R + Vector3(0, 0.05, -0.3), 0.22)
		else:
			tw.tween_property(box, "position", BOX_AT + Vector3(0, -0.5, 0), 0.25)
		tw.chain().tween_callback(box.queue_free)
		tw.chain().set_parallel(true)
		tw.tween_property(_l, "position", REST_L, 0.25)
		tw.tween_property(_r, "position", REST_R, 0.25)


## Holding a pet (true) or not: the arms reach out and cradle it, or go back to rest.
func set_pet(on: bool) -> void:
	if _l == null or on == _pet or _carry != "":
		return
	_pet = on
	var tw := _new_hand_tween().set_parallel(true)
	for arm in [[_l, PET_L, REST_L, -1.0], [_r, PET_R, REST_R, 1.0]]:
		var a: Node3D = arm[0]
		var side: float = arm[3]
		tw.tween_property(a, "position", arm[1] if on else arm[2], 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(a, "rotation", Vector3(0.3, PET_TURN * side, 0.25 * side) if on else Vector3(0.12, -0.18 * side, 0), 0.3)


func holding_pet() -> bool:
	return _pet


## Combat first person on/off, with the equipped gun (rebuilt when it changes).
func set_combat(on: bool, gun_id: String, look: Dictionary) -> void:
	if on and gun_id != _gun_id:
		if _gun:
			_gun.queue_free()
		_gun_id = gun_id
		_gun = Node3D.new()
		add_child(_gun)
		var body := Node3D.new()
		body.rotation.x = PI * 0.5   # the voxel gun's barrel runs along -Y: point it along -Z
		body.scale = Vector3.ONE * 0.34
		_gun.add_child(body)
		_body = body
		var r := CharacterBuilder.gun_mesh(gun_id, look)
		var gmi := MeshInstance3D.new()   # one mesh for all chunks, like the third-person model
		gmi.mesh = CharacterBuilder.merge_chunks((r[0] as VoxelMesher).build_chunks(CharacterBuilder.V, 4096))
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(gmi)
		_muzzle = Node3D.new()
		_muzzle.position = Vector3(0, float(r[1]) * CharacterBuilder.V, 0)
		body.add_child(_muzzle)
	if on != _combat:
		_combat = on
		if not on and _l:
			_l.position = REST_L
			_r.position = REST_R
			_l.scale = Vector3.ONE
			_r.scale = Vector3.ONE
			_l.rotation = Vector3(0.12, 0.18, 0)
			_r.rotation = Vector3(0.12, -0.18, 0)
	if _gun:
		_gun.visible = on


## Where bullets leave in first person: the viewmodel's muzzle.
func muzzle_global() -> Vector3:
	return _muzzle.global_position if _combat and _muzzle and _holster < 0.5 else Vector3.INF


## A shot: the gun kicks back and up.
func kick(strength := 1.0) -> void:
	_kick = maxf(_kick, strength)


func set_reload(frac: float) -> void:
	_reload = clampf(frac, 0.0, 1.0)


func _combat_frame(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 7.0)
	_swipe = move_toward(_swipe, 0.0, delta / GunRules.WHIRL_SEC)
	_toss = move_toward(_toss, 0.0, delta / 0.4)
	_cast = move_toward(_cast, 0.0, delta / 0.55)
	_holster = move_toward(_holster, 1.0 if holstered else 0.0, delta * 4.0)
	var t := Time.get_ticks_msec() * 0.001
	var dip := sin(_reload * PI)   # down and back up through a reload
	var h := ease(_holster, 0.6)
	var hold := GUN_AT.lerp(ADS_AT, ease(ads, 0.6))
	var sw := sin((1.0 - _swipe) * PI) if _swipe > 0.0 else 0.0   # out and back
	# The sweep: wound back to the right, then flung right-to-left across the whole view and back to hold.
	var wk := 1.0 - _swipe if _swipe > 0.0 else 1.0
	var across := (lerpf(0.28, -0.62, ease(clampf(wk * 1.4, 0.0, 1.0), 0.5)) if wk < 0.72 else lerpf(-0.62, 0.0, (wk - 0.72) / 0.28)) * minf(1.0, sw * 3.0)
	var kick_k := 1.0 - 0.5 * ads   # half the gun kick in the sights, so they stay readable
	var at := hold + Vector3(0.12 * h + across, -0.08 * dip - 0.55 * h + 0.09 * sw, 0.07 * _kick * kick_k + 0.05 * h - 0.16 * sw)
	at.y += sin(t * 1.7) * 0.004 * (1.0 - 0.7 * ads)   # breathing (steadier in the sights)
	_gun.position = at
	_gun.rotation = Vector3(0.22 * _kick * kick_k + 0.35 * dip - 0.9 * h, 0.04 + 1.5 * sw - across * 0.8, -0.7 * dip + 0.5 * h - 0.9 * sw)
	# Each hand on its grip point of this gun; each forearm runs from an elbow below the view to its hand.
	var g: Array = GRIPS.get(_gun_id, GRIPS.pistol)
	var to_view := _gun.transform * _body.transform
	var hand_r: Vector3 = to_view * ((g[0] as Vector3) * CharacterBuilder.V)
	var hand_l: Vector3 = to_view * ((g[1] as Vector3) * CharacterBuilder.V)
	if _busy <= 0.0:   # (the right hand is free while it pets)
		_place_arm(_r, hand_r, hand_r + Vector3(0.1, -0.16, 0.2))
	var lit := _charge.a > 0.0 or _cast > 0.0
	if _spark:
		_spark.visible = lit
	if _cast > 0.0:   # up to the sky, then thrown down and forward at the marker
		var k := 1.0 - _cast
		var up := Vector3(-0.15, 0.08, -0.36)
		var down := Vector3(-0.07, -0.14, -0.58)
		var reach := Vector3(-0.2, -0.26, -0.3).lerp(up, ease(k / 0.4, 0.5)) if k < 0.4 else up.lerp(down, clampf((k - 0.4) / 0.15, 0.0, 1.0))
		_place_arm(_l, reach, reach + Vector3(-0.07, -0.15, 0.15))
		if _spark:
			_spark.position = reach + Vector3(0, 0.03, -0.03)
			_spark.scale = Vector3.ONE * (1.0 + 1.2 * clampf(1.0 - absf(k - 0.45) * 6.0, 0.0, 1.0))
	elif _charge.a > 0.0:   # aim mode: the hand held up and out, sparks crackling on the palm
		var reach := Vector3(-0.17, -0.07 + sin(t * 14.0) * 0.005, -0.44)
		_place_arm(_l, reach, reach + Vector3(-0.07, -0.15, 0.15))
		if _spark:
			_spark.position = reach + Vector3(0, 0.03, -0.03)
			_spark.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(t * 23.0)))
	elif _toss > 0.0:   # the left arm winds back, then flings forward and up
		var k := 1.0 - _toss
		var reach := Vector3(-0.2, -0.26, -0.3).lerp(Vector3(-0.1, -0.04, -0.5), clampf((k - 0.25) / 0.45, 0.0, 1.0))
		_place_arm(_l, reach, reach + Vector3(-0.07, -0.13, 0.17))   # a natural forearm length, not stretched
	elif h < 0.5:
		_place_arm(_l, hand_l, hand_l + Vector3(-0.16, -0.17, 0.17))
	else:   # the gun is away: the left arm rests
		_l.transform = Transform3D(Basis.from_euler(Vector3(0.12, 0.18, 0)), REST_L)


## Put an arm so its hand lands on `hand` with its elbow at `elbow` (both in view space), stretched along its
## length to fit, slim across.
func _place_arm(arm: Node3D, hand: Vector3, elbow: Vector3) -> void:
	var d := hand - elbow
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	arm.transform = Transform3D(b.scaled_local(Vector3(0.95, 0.95, d.length() / ARM_LEN)), elbow)


func _process(delta: float) -> void:
	if _l == null:
		return
	_busy -= delta
	if _combat and _gun:
		_combat_frame(delta)
		return
	if _carry != "" and _box:
		var bob := sin(Time.get_ticks_msec() * 0.008) * 0.006
		_box.position.y = BOX_AT.y + bob
		_l.position.y = CARRY_L.y + bob
		_r.position.y = CARRY_R.y + bob
	elif _pet and not (_hand_tw and _hand_tw.is_running()):
		var bob := sin(Time.get_ticks_msec() * 0.006) * 0.005
		_l.position.y = PET_L.y + bob
		_r.position.y = PET_R.y + bob


## The hands' resting x while a box is carried (tests: both hands hug the box, the same distance from its middle).
func hands_x() -> Vector2:
	return Vector2(_l.position.x, _r.position.x) if _l else Vector2.ZERO
