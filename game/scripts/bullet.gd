class_name Bullet
extends Node3D
## Spawned by the host through a MultiplayerSpawner. Both peers move it the same way;
## only the host checks hits and frees it (the free is replicated as a despawn).

const SPEED := 40.0
const LIFETIME := 1.5
const DAMAGE := 10
const HIT_MASK := 1 | 4

var dir := Vector3.FORWARD
var shooter := 1
var damage := DAMAGE
var pierce := 0
var _exclude: Array[RID] = []
var _age := 0.0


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
	b.add_child(mi)
	# A glowing tracer tail behind the round.
	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(float(lk.size) * 0.6, float(lk.size) * 0.6, float(lk.tail))
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.albedo_color = Color(tint, 0.45)
	tmat.emission_enabled = true
	tmat.emission = tint
	tmat.emission_energy_multiplier = 2.0
	tm.material = tmat
	tail.mesh = tm
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.position = Vector3(0, 0, tm.size.z * 0.5 + 0.2)   # behind (the round looks down -Z)
	b.add_child(tail)
	b.basis = Basis.looking_at(b.dir, Vector3.UP)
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
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16 if tag == "creature" else 0.1
	sm.height = sm.radius * 2.0
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color("fff4d6")
	fm.emission_enabled = true
	fm.emission = Color("ffd27a")
	fm.emission_energy_multiplier = 6.0
	sm.material = fm
	fl.mesh = sm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)
	fl.global_position = at
	var ft := fl.create_tween()
	ft.tween_property(fl, "scale", Vector3.ONE * 0.1, 0.1)
	ft.tween_callback(fl.queue_free)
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
	Snd.play(self, "shoot", global_position, -9.0)
	# Muzzle flash in the round's color (bigger for max-level guns).
	var tint: Color = get_meta("tint", Color("ffb347"))
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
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
	fl.global_position = global_position
	var ft := fl.create_tween()
	ft.tween_property(fl, "scale", Vector3.ONE * 0.1, 0.08)
	ft.tween_callback(fl.queue_free)
	var shooter_node := get_tree().current_scene.get_node_or_null("Players/%d" % shooter)
	if shooter_node and shooter_node.has_method("recoil"):
		shooter_node.recoil()


func _physics_process(delta: float) -> void:
	_age += delta
	var step := dir * SPEED * delta
	if multiplayer.is_server():
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step, HIT_MASK)
		q.exclude = _exclude
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var c: Object = hit.collider
			impact(self, hit)
			if c.has_method("apply_hit"):
				# Where it landed: head x2, body x1, legs and feet x0.65 (from the creature's capsule).
				var z := ""
				var col := (c as Node).get_node_or_null("Collision") as CollisionShape3D
				if col and col.shape is CapsuleShape3D:
					var hgt: float = (col.shape as CapsuleShape3D).height
					z = GunRules.zone(float(hit.position.y), col.global_position.y - hgt * 0.5, hgt)
				var dmg := int(round(damage * float(GunRules.ZONES.get(z, 1.0))))
				c.apply_hit(dmg, shooter, hit.position, false, z)
				if pierce > 0:
					pierce -= 1
					_exclude.append(hit.rid)
					global_position += step
					return
			queue_free()
			return
		if _age >= LIFETIME:
			queue_free()
			return
	elif _age >= LIFETIME:
		visible = false
	if visible and not multiplayer.is_server():
		var q2 := PhysicsRayQueryParameters3D.create(global_position, global_position + step, HIT_MASK)
		var h2 := get_world_3d().direct_space_state.intersect_ray(q2)
		if not h2.is_empty():
			visible = false
			impact(self, h2)
	global_position += step
