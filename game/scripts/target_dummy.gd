class_name TargetDummy
extends StaticBody3D
## Practice target. The host applies damage and broadcasts hp; it respawns 3 s after breaking.

const MAX_HP := 200
const RESPAWN_SEC := 3.0

var health: Health
var _model: Node3D
var _hp_label: Label3D
var _flash := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	health = Health.new()
	health.max_hp = MAX_HP
	add_child(health)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 2.0, 0.6)
	cs.shape = bs
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)
	_model = Node3D.new()
	_model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_model)
	Player._box(_model, Vector3(0.16, 1.2, 0.16), Vector3(0, 0.6, 0), Color("7a5134"))
	Player._box(_model, Vector3(0.8, 0.8, 0.4), Vector3(0, 1.2, 0), Color("d9b45a"))
	Player._box(_model, Vector3(0.5, 0.5, 0.42), Vector3(0, 1.85, 0), Color("e6c66e"))
	Player._box(_model, Vector3(0.42, 0.42, 0.04), Vector3(0, 1.2, 0.21), Color("f4efe4"))
	Player._box(_model, Vector3(0.24, 0.24, 0.05), Vector3(0, 1.2, 0.22), Color("d43f3f"))
	Player._box(_model, Vector3(1.6, 0.14, 0.14), Vector3(0, 1.4, 0), Color("7a5134"))
	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font_size = 36
	_hp_label.outline_size = 10
	_hp_label.pixel_size = 0.01
	_hp_label.position = Vector3(0, 2.6, 0)
	add_child(_hp_label)
	_refresh()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		_model.scale = Vector3.ONE * (1.0 + _flash * 0.6)
	else:
		_model.scale = Vector3.ONE


## Host only (called by Bullet on the host).
func apply_hit(amount: int, _shooter: int, at: Vector3) -> void:
	if not multiplayer.is_server() or health.is_dead():
		return
	var killed := health.take_damage(amount)
	show_hit.rpc(health.hp, amount, at)
	if killed:
		get_tree().create_timer(RESPAWN_SEC).timeout.connect(_respawn)


func _respawn() -> void:
	health.reset()
	show_hit.rpc(health.hp, 0, global_position)


## Host sends the current state to a partner who just joined.
func send_state_to(peer_id: int) -> void:
	show_hit.rpc_id(peer_id, health.hp, 0, global_position)


@rpc("authority", "call_local", "reliable")
func show_hit(hp: int, amount: int, at: Vector3) -> void:
	health.hp = hp
	visible = hp > 0
	_refresh()
	if amount > 0:
		_flash = 0.12
		_popup(str(amount), at)


func _refresh() -> void:
	_hp_label.text = "%d / %d" % [health.hp, MAX_HP]
	_hp_label.modulate = Color("fff4d6").lerp(Color("ff5a5a"), 1.0 - float(health.hp) / MAX_HP)


func _popup(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = Color("ffd166")
	get_parent().add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.6, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.2, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)
