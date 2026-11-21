class_name StoreInterior
extends Node3D
## Live inside of the sari-sari store: shelf slots that show real stock, the counter tray, the register,
## bodega crates, the warm bulb and the customer queue outside the window. Everything here is visual or an
## interaction target (collision layer INTERACT); the rules live in StoreRules via GameState.

const INTERACT_LAYER := 256
const SPAWNS := [Vector3(-0.8, 0, -7.3), Vector3(0.8, 0, -7.3)]
const NIGHT_EXIT := Vector3(3.7, 0, -8.1)
const QUEUE_POS := [Vector3(0.0, 0, -4.35), Vector3(0.35, 0, -3.35), Vector3(-0.3, 0, -2.45)]
const ROAD_IN := Vector3(-12.0, 0, 3.0)
const ROAD_OUT := Vector3(12.0, 0, 3.0)

## pid -> {pos: Vector3 (left end of the row), dir: Vector3 (row direction), face: float (yaw)}
const SLOTS := {
	"sardinas": {"pos": Vector3(-2.15, 0.75, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"canton": {"pos": Vector3(-0.4, 0.75, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"kape": {"pos": Vector3(-2.15, 1.5, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"softdrinks": {"pos": Vector3(-0.4, 1.5, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"pandesal": {"pos": Vector3(-2.15, 2.25, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"itlog": {"pos": Vector3(-0.4, 2.25, -9.37), "dir": Vector3(1, 0, 0), "face": 0.0},
	"sabon": {"pos": Vector3(-2.38, 1.5, -8.15), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
	"bigas": {"pos": Vector3(-2.38, 0.75, -8.15), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
}

var _slot_nodes := {}    # pid -> Node3D holding product models
var _slot_counts := {}
var _crate_labels := {}
var _tray_node: Node3D
var _tray_sig := ""
var _customers := {}     # id -> Node3D
var _leaving: Array[Node3D] = []
var _bulb: OmniLight3D
var _t := 0.0


func _ready() -> void:
	name = "StoreInterior"
	_build_light()
	for pid in Catalog.ORDER:
		_build_slot(pid)
	_build_crates()
	_tray_node = Node3D.new()
	_tray_node.position = Vector3(-0.35, 1.0, -5.5)
	add_child(_tray_node)
	_target(Vector3(-0.15, 1.05, -5.5), Vector3(1.6, 0.25, 0.45), "tray", "")
	_target(Vector3(0.0, 1.5, -5.05), Vector3(1.3, 1.0, 0.3), "window", "")
	_build_register()
	GameState.changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	_bulb.light_energy = 1.25 + sin(_t * 3.1) * 0.03
	_update_customers(delta)


# ------------------------------------------------------------------ building

func _target(pos: Vector3, size: Vector3, kind: String, pid: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = INTERACT_LAYER
	b.collision_mask = 0
	b.position = pos
	b.set_meta("kind", kind)
	b.set_meta("pid", pid)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	return b


func _build_light() -> void:
	_bulb = OmniLight3D.new()
	_bulb.position = Vector3(-0.2, 2.55, -7.4)
	_bulb.light_color = Color("ffcf8a")
	_bulb.omni_range = 7.0
	_bulb.light_energy = 1.25
	_bulb.shadow_enabled = true
	add_child(_bulb)
	var cord := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.02, 0.4, 0.02)
	cord.mesh = cm
	cord.position = _bulb.position + Vector3(0, 0.28, 0)
	add_child(cord)
	var glass := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = Color("ffd59a")
	mat.emission_energy_multiplier = 6.0
	sm.material = mat
	glass.mesh = sm
	glass.position = _bulb.position
	add_child(glass)


func _build_slot(pid: String) -> void:
	var slot: Dictionary = SLOTS[pid]
	var holder := Node3D.new()
	holder.name = "Slot_" + pid
	holder.position = slot.pos
	add_child(holder)
	_slot_nodes[pid] = holder
	_slot_counts[pid] = -1
	var center: Vector3 = slot.pos + slot.dir * 0.65 + Vector3(0, 0.2, 0)
	var size := Vector3(1.4, 0.45, 0.4) if slot.dir.x != 0.0 else Vector3(0.4, 0.45, 1.4)
	_target(center, size, "shelf", pid)
	var tag := Label3D.new()
	tag.text = "%s  ₱%d" % [Catalog.info(pid).name, Catalog.info(pid).price]
	tag.font_size = 22
	tag.outline_size = 6
	tag.pixel_size = 0.004
	tag.position = slot.pos + slot.dir * 0.65 + Vector3(0, -0.06, 0.15 if slot.dir.x != 0.0 else 0.0) + (Vector3(0.15, 0, 0) if slot.dir.x == 0.0 else Vector3.ZERO)
	tag.rotation.y = slot.face
	tag.modulate = Color("fff4d6")
	add_child(tag)


func _build_crates() -> void:
	var i := 0
	for pid in Catalog.ORDER:
		var pos := Vector3(1.5 + (i % 3) * 0.5, 0.25, -9.45 + (i / 3) * 0.58)
		var crate := CharacterBuilder.crate_model(Catalog.info(pid).colors[0])
		crate.position = pos
		add_child(crate)
		_target(pos + Vector3(0, 0.2, 0), Vector3(0.46, 0.4, 0.46), "crate", pid)
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 20
		l.outline_size = 6
		l.pixel_size = 0.004
		l.position = pos + Vector3(0, 0.55, 0)
		add_child(l)
		_crate_labels[pid] = l
		i += 1
	var sign := Label3D.new()
	sign.text = "BODEGA"
	sign.font_size = 40
	sign.outline_size = 8
	sign.pixel_size = 0.005
	sign.position = Vector3(2.0, 2.1, -9.7)
	sign.modulate = Color("ffd166")
	add_child(sign)


func _build_register() -> void:
	var reg := CharacterBuilder.register_model()
	reg.position = Vector3(1.45, 1.0, -5.5)
	reg.rotation.y = PI
	add_child(reg)
	_target(Vector3(1.45, 1.15, -5.5), Vector3(0.45, 0.35, 0.4), "register", "")


# ------------------------------------------------------------------ syncing visuals

func _refresh() -> void:
	var s := GameState.s
	for pid in Catalog.ORDER:
		var n := int(s.shelf.get(pid, 0))
		if n != _slot_counts[pid]:
			_fill_slot(pid, n)
		var unlocked: bool = Catalog.info(pid).unlock_day <= int(s.day)
		_crate_labels[pid].text = ("%s\n%d" % [Catalog.info(pid).name, int(s.bodega.get(pid, 0)) / Catalog.CRATE_UNITS]) + (" kahon" if unlocked else "")
		_crate_labels[pid].modulate = Color("fff4d6") if unlocked else Color(1, 1, 1, 0.35)
	var sig := str(s.tray)
	if sig != _tray_sig:
		_tray_sig = sig
		for c in _tray_node.get_children():
			c.queue_free()
		var k := 0
		for pid in s.tray:
			for u in int(s.tray[pid]):
				var m := Catalog.build_model(pid)
				m.position = Vector3((k % 6) * 0.13, 0, (k / 6) * 0.13)
				_tray_node.add_child(m)
				k += 1
	_sync_customers(s)


func _fill_slot(pid: String, n: int) -> void:
	var holder: Node3D = _slot_nodes[pid]
	var old: int = _slot_counts[pid]
	_slot_counts[pid] = n
	for c in holder.get_children():
		c.queue_free()
	var slot: Dictionary = SLOTS[pid]
	for i in n:
		var m := Catalog.build_model(pid)
		m.position = slot.dir * (0.1 + (i % 4) * 0.34) + Vector3(0, 0, 0) + (Vector3(0, 0, 0.1) if slot.dir.x != 0.0 else Vector3(0.1, 0, 0)) * (i / 4) * -1.0
		m.rotation.y = slot.face
		holder.add_child(m)
		if old >= 0 and i >= old:
			m.scale = Vector3.ONE * 0.2
			m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ customers

func _sync_customers(s: Dictionary) -> void:
	var alive := {}
	for i in s.queue.size():
		var c: Dictionary = s.queue[i]
		alive[c.id] = true
		var node: Node3D = _customers.get(c.id)
		if node == null:
			node = _make_customer(c)
			_customers[c.id] = node
		node.set_meta("goal", QUEUE_POS[mini(i, QUEUE_POS.size() - 1)])
		node.set_meta("front", i == 0)
		var bubble := node.get_node("Bubble") as Label3D
		var mood := float(c.patience) / float(c.max_patience)
		if i == 0:
			bubble.text = "Pabili po!" if c.state == "waiting" else ("Bayad po" if c.pay != "utang" else "Palista muna po...")
		else:
			bubble.text = ""
		var bar := node.get_node("Patience") as Label3D
		var filled := int(round(mood * 6.0))
		bar.text = "■".repeat(filled) + "□".repeat(6 - filled)
		bar.modulate = Color("7ee081").lerp(Color("ff5a5a"), 1.0 - mood)
	for id in _customers.keys():
		if not alive.has(id):
			var node: Node3D = _customers[id]
			_customers.erase(id)
			node.set_meta("goal", ROAD_OUT if node.global_position.x >= 0.0 else ROAD_IN)
			node.set_meta("front", false)
			(node.get_node("Bubble") as Label3D).text = ""
			(node.get_node("Patience") as Label3D).text = ""
			_leaving.append(node)


func _make_customer(c: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = ROAD_IN if int(c.seed) % 2 == 0 else ROAD_OUT
	var model := CharacterBuilder.build_look(CharacterBuilder.random_look(int(c.seed)))
	model.name = "Model"
	model.scale = Vector3.ONE * 1.15
	root.add_child(model)
	var bubble := Label3D.new()
	bubble.name = "Bubble"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 30
	bubble.outline_size = 10
	bubble.pixel_size = 0.005
	bubble.position = Vector3(0, 2.35, 0)
	bubble.modulate = Color("fff4d6")
	root.add_child(bubble)
	var bar := Label3D.new()
	bar.name = "Patience"
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.font_size = 20
	bar.outline_size = 6
	bar.pixel_size = 0.004
	bar.position = Vector3(0, 2.15, 0)
	root.add_child(bar)
	var name_tag := Label3D.new()
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.text = c.name
	name_tag.font_size = 18
	name_tag.outline_size = 6
	name_tag.pixel_size = 0.004
	name_tag.position = Vector3(0, 2.55, 0)
	name_tag.modulate = Color("ffd166")
	root.add_child(name_tag)
	add_child(root)
	return root


func _update_customers(delta: float) -> void:
	for node: Node3D in _customers.values():
		_walk(node, delta)
	for i in range(_leaving.size() - 1, -1, -1):
		var n := _leaving[i]
		if _walk(n, delta):
			_leaving.remove_at(i)
			n.queue_free()


## Walks along the road then up to the window; returns true on arrival.
func _walk(n: Node3D, delta: float) -> bool:
	var goal: Vector3 = n.get_meta("goal", n.position)
	var to := goal - n.position
	# Walk along the road (z = 3) first, then turn toward the store.
	var waypoint := goal
	if absf(n.position.x - goal.x) > 0.6 and n.position.z < 2.0 and goal.z > 2.0:
		waypoint = Vector3(n.position.x, 0, 3.0)
	elif absf(n.position.x - goal.x) > 0.6 and goal.z < 2.0 and n.position.z > 2.0:
		waypoint = Vector3(goal.x, 0, 3.0)
	elif absf(n.position.x - goal.x) > 0.6 and n.position.z < 2.0:
		waypoint = Vector3(n.position.x, 0, 3.0)
	to = waypoint - n.position
	var model := n.get_node("Model") as Node3D
	var dist := to.length()
	var moving := dist > 0.05
	if moving:
		n.position += to.normalized() * minf(dist, 2.2 * delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
	else:
		model.rotation.y = lerp_angle(model.rotation.y, PI, 1.0 - exp(-6.0 * delta))
	var ph := _t * 10.0 + float(n.get_instance_id() % 7)
	var w := 1.0 if moving else 0.0
	(model.get_node("LegL") as Node3D).rotation.x = sin(ph) * 0.6 * w
	(model.get_node("LegR") as Node3D).rotation.x = -sin(ph) * 0.6 * w
	(model.get_node("Torso/ArmL") as Node3D).rotation.x = -sin(ph) * 0.5 * w
	(model.get_node("Torso/ArmR") as Node3D).rotation.x = sin(ph) * 0.5 * w
	model.position.y = absf(sin(ph)) * 0.04 * w
	return n.position.distance_to(goal) < 0.08
