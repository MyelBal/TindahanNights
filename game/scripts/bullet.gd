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


static func create(origin: Vector3, direction: Vector3, shooter_id: int, dmg := DAMAGE, pierce_count := 0) -> Bullet:
	var b := Bullet.new()
	b.damage = dmg
	b.pierce = pierce_count
	b.position = origin
	b.dir = direction.normalized()
	b.shooter = shooter_id
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffd27a")
	mat.emission_enabled = true
	mat.emission = Color("ffb347")
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = mat
	mi.mesh = bm
	b.add_child(mi)
	b.basis = Basis.looking_at(b.dir, Vector3.UP)
	return b


func _ready() -> void:
	reset_physics_interpolation()
	Snd.play(self, "shoot", global_position, -9.0)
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
			if c.has_method("apply_hit"):
				c.apply_hit(damage, shooter, hit.position)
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
	global_position += step
