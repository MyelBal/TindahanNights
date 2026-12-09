class_name StoreInterior
extends Node3D
## Live inside of the sari-sari store: shelf slots that show real stock, the counter tray, the register,
## bodega crates, the warm bulb and the customer queue outside the window. Everything here is visual or an
## interaction target (collision layer INTERACT); the rules live in StoreRules via GameState.

const INTERACT_LAYER := 256
const SPAWNS := [Vector3(0.8, 0, -5.5), Vector3(2.0, 0, -5.5)]
const NIGHT_EXIT := Vector3(5.9, 0, -5.6)
## One spot per place in a line, up to StoreRules.QUEUE_HOLD (a shuttered window's line joins the next one).
const QUEUE_POS := [Vector3(0.0, 0, -3.35), Vector3(0.4, 0, -2.45), Vector3(-0.35, 0, -1.6),
	Vector3(0.35, 0, -0.75), Vector3(-0.3, 0, 0.1), Vector3(0.3, 0, 0.95)]
const ROAD_IN := Vector3(-12.0, 0, 3.0)


## Where player `idx` starts the day: behind their own window `k` in a grown store (WindowLines.player_window),
## else behind the main window.
static func spawn_at(idx: int, k := -1) -> Vector3:
	if StoreNav.active() and k >= 0 and StoreNav.layout.nodes.has("w%d" % k):
		return window_spot(k)
	if StoreNav.active():
		return (StoreNav.layout.nodes["w0"] as Vector3) + Vector3(-0.5 + idx * 1.1, 0, 0)
	return SPAWNS[mini(idx, SPAWNS.size() - 1)]


## Where players come out at night: by the side door.
static func night_exit() -> Vector3:
	if StoreNav.active():
		var r: Rect2 = StoreNav.layout.rect
		return Vector3(r.end.x + 1.0, 0, float(StoreNav.layout.counter_back) - StoreLayout.FRONT_AISLE * 0.5)
	return NIGHT_EXIT


## The serving window customers queue at (x).
static func window_x() -> float:
	return float(StoreNav.layout.windows[0]) if StoreNav.active() else 0.0


## Customer line spot `i` (0 = at the window) of window `k` (0 = the main one; WindowLines).
static func queue_at(i: int, k := 0) -> Vector3:
	var x := window_x()
	if k > 0 and StoreNav.active() and k < (StoreNav.layout.windows as Array).size():
		x = float(StoreNav.layout.windows[k])
	return QUEUE_POS[mini(i, QUEUE_POS.size() - 1)] + Vector3(x, 0, 0)


## Where window k's tindera stands to serve (behind it).
static func window_spot(k: int) -> Vector3:
	if StoreNav.active() and StoreNav.layout.nodes.has("w%d" % k):
		return StoreNav.layout.nodes["w%d" % k]
	return StoreNav.spot("window")


## Where a staff member waits when there is nothing to do.
static func staff_home(who: String) -> Vector3:
	match who:
		_ when WindowLines.CASHIERS.has(who):
			var k := WindowLines.window_of(GameState.s, who)
			if k > 0:
				return window_spot(k) + Vector3(0.7, 0, -0.3)
			if who == "tindera":
				return StoreNav.spot("counter")   # no window of her own: she helps at the main one
			return StoreNav.spot("manager") + Vector3(0.9 * (WindowLines.EXTRA.find(who) + 1), 0, -0.6)   # waiting for a window
		"restocker", "restocker2", "manager":
			return StoreNav.spot(who)
	return StoreNav.spot("manager")
const ROAD_OUT := Vector3(12.0, 0, 3.0)

## pid -> {pos: Vector3 (start of the row), dir: Vector3 (row direction), face: float (yaw)}.
## Matches TownBuilder._store: left wall shelf, back wall shelf, center gondola, refrigerator.
const SLOTS := {
	"sardinas": {"pos": Vector3(-4.38, 0.75, -10.6), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
	"canton": {"pos": Vector3(-4.38, 1.5, -10.6), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
	"pandesal": {"pos": Vector3(-4.0, 0.75, -11.38), "dir": Vector3(1, 0, 0), "face": 0.0},
	"kape": {"pos": Vector3(-4.0, 1.5, -11.38), "dir": Vector3(1, 0, 0), "face": 0.0},
	"bigas": {"pos": Vector3(-2.35, 0.75, -11.38), "dir": Vector3(1, 0, 0), "face": 0.0},
	"itlog": {"pos": Vector3(-0.13, 0.75, -9.6), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
	"sabon": {"pos": Vector3(-0.13, 1.5, -9.6), "dir": Vector3(0, 0, 1), "face": PI * 0.5},
	"softdrinks": {"pos": Vector3(0.3, 0.75, -11.35), "dir": Vector3(1, 0, 0), "face": 0.0},
}
const FRIDGE_HINGE := Vector3(0.27, 0.27, -10.72)
## Display-only goods so no board looks bare: [start, dir, face, count].
const DECOR := [
	[Vector3(-1.1, 0.75, -9.6), Vector3(0, 0, 1), -PI * 0.5, 8],
	[Vector3(-1.1, 1.5, -9.6), Vector3(0, 0, 1), -PI * 0.5, 8],
	[Vector3(-4.38, 2.25, -10.6), Vector3(0, 0, 1), PI * 0.5, 8],
	[Vector3(-4.38, 0.75, -8.3), Vector3(0, 0, 1), PI * 0.5, 6],
	[Vector3(-4.38, 1.5, -8.3), Vector3(0, 0, 1), PI * 0.5, 6],
	[Vector3(-4.0, 2.25, -11.38), Vector3(1, 0, 0), 0.0, 9],
	[Vector3(-2.35, 1.5, -11.38), Vector3(1, 0, 0), 0.0, 4],
	[Vector3(0.3, 1.5, -11.35), Vector3(1, 0, 0), 0.0, 4],
]

var _pets := {}          # pid -> PetActor
## The sari-sari store's own fittings (shelf slots, bodega rack, fridge, register, tray...). Freed once the
## store grows: a grown store (StoreLayout) builds its own into _decor. _cur is where fittings go.
var _t1: Node3D
var _cur: Node3D
var _slots := {}          # pid -> slot in use: SLOTS (sari-sari) or a grown store's (with "stand", "tag_pos"...)
var _box_nodes := {}      # pid -> bodega rack slot node
var _tag_nodes := {}      # pid -> shelf price tag
var _grown_bodies: Array[Node3D] = []
var _closed_nodes := {}   # extra window k -> its shutter and "closed" sign (hidden once its tindera works)   # a grown store's colliders (under the town's Blockers, for the navmesh)
var _shell: Node3D        # the town's voxel sari-sari building (hidden once the store grows)
var _shell_shapes: Array = []
var _lot_grass: Node3D
## The store's floor plan changed (it grew): the creatures' navmesh must be rebaked.
signal layout_changed
var _tier_shown := 0
var _town_shown := ""   # the town whose goods sit on the shelves (Catalog.town): a move redraws them
var _staff := {}         # who -> Node3D
var _win_trays := {}     # window k -> its tray node (grown stores)
var _staff_tier := -1    # the tier the staff were dressed for (a new tier: new uniforms)
var _win_w := StoreLayout.WINDOW_W   # this tier's window opening (narrower with many windows)
var _marks := {}          # pid -> the order marker over its shelf (from Osev up: WindowLines.wanted)
var _win_spots := {}      # window k -> where its window markers float (inside, over the opening)
var _win_marks := {}      # "guide" or "red<k>" -> its marker (see _update_win_marks)
## Window k's opening in the front wall: [x, z of the wall's middle, width, bottom y, top y] (grills go there).
var _win_open := {}
var _upg_sig := "~"      # the upgrade levels the props were built for
var _upg_node: Node3D
var _fan_head: Node3D
var _prop_mats := {}
var _red_mat: StandardMaterial3D
## The window I last handed an order over at: the gold "your window" diamond shows until it equals my window.
var _guided := -1
var _mark_mat: StandardMaterial3D
## The stem under each diamond: the same see-through look but fainter, so the gem stays the strong part.
var _stem_mat: StandardMaterial3D
var _decor: Node3D
## Boxes queued by _panel() until _flush_panels() batches them (see there), and the shared mesh and materials.
var _panel_batches: Array = []
## While true, _panel() boxes are small clutter (price strips, ceiling fixtures, AC units, number signs): they get
## their own batches so Smooth and Medium can drop their shadow pass (see _clutter_shadow).
var _clutter := false
var _panel_mesh: BoxMesh
var _panel_mat: StandardMaterial3D
var _panel_glow_mat: StandardMaterial3D
var _slot_nodes := {}    # pid -> Node3D holding product models
var _slot_counts := {}
var _crate_labels := {}
var _tray_node: Node3D
var _tray_sig := ""
var _customers := {}     # id -> Node3D
var _leaving: Array[Node3D] = []
var _bulb: OmniLight3D
## Optional lights built so far in this tier pass (the cooler glow, the wing lamp): graphics levels cap them.
var _extra_lights := 0
var _fridge_hinge: Node3D
var _fridge_target: StaticBody3D
var _fridge_open := false
var _fridge_close_t := 0.0
var _t := 0.0


func _ready() -> void:
	name = "StoreInterior"
	_t1 = Node3D.new()
	_t1.name = "SariSari"
	add_child(_t1)
	_cur = _t1
	_slots = SLOTS.duplicate(true)
	_build_light()
	for pid in Catalog.for_tier(1):
		_build_slot(pid)
	_build_crates()
	_build_decor()
	_tray_node = Node3D.new()
	_tray_node.position = Vector3(-0.35, 1.0, -4.5)
	_cur.add_child(_tray_node)
	_target(Vector3(-0.15, 1.05, -4.5), Vector3(1.6, 0.25, 0.45), "tray", "0")
	_target(Vector3(0.0, 1.6, -4.12), Vector3(2.8, 1.1, 0.25), "window", "0")
	_win_spots = {0: Vector3(0.0, 2.3, -4.45)}
	_win_open = {0: [0.0, -4.12, 2.6, 1.05, 2.15]}
	_build_fridge()
	_build_cabinet_glass()
	_build_register()
	GameState.changed.connect(_refresh)
	_refresh()


var _shutter: Node3D
var _shutter_down := false


## Steel roll-down shutter over the serving window (lowers when s.shutter is true).
func _build_shutter() -> void:
	_shutter = Node3D.new()
	_shutter.position = Vector3(0.0, 2.35, -3.86)
	add_child(_shutter)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8d949c")
	mat.metallic = 0.7
	mat.roughness = 0.35
	for i in 10:
		var slat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.3, 0.13, 0.05)
		bm.material = mat
		slat.mesh = bm
		slat.position = Vector3(0, -0.07 - i * 0.14, (i % 2) * 0.012)
		_shutter.add_child(slat)
	var box := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(3.45, 0.22, 0.22)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("5b6067")
	bb.material = bmat
	box.mesh = bb
	box.position = Vector3(0, 0.08, 0.04)
	_shutter.add_child(box)
	_shutter.scale.y = 0.02
	_place_shutter()


## Over the main window: the sari-sari store's, or a grown store's (narrower, in its front wall).
func _place_shutter() -> void:
	if _shutter == null:
		return
	if StoreNav.active():
		_shutter.position = Vector3(window_x(), 2.35, -4.42)
		_shutter.scale.x = (_win_w + 0.2) / 3.3
	else:
		_shutter.position = Vector3(0.0, 2.35, -3.86)
		_shutter.scale.x = 1.0


func _update_shutter() -> void:
	var down: bool = bool(GameState.s.get("shutter", false)) and GameState.s.get("phase", "") == "day"
	if down != _shutter_down:
		_shutter_down = down
		var tw := _shutter.create_tween()
		tw.tween_property(_shutter, "scale:y", 1.0 if down else 0.02, 0.45).set_trans(Tween.TRANS_BOUNCE if down else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


const SCARE := StoreRules.SCARE


## Left unattended, the aswang comes in: the lights cut out, it scrambles over the window sill, drops to
## the floor and lunges at your face with a shriek. Your eyes shut (EyeBlink); when they open the creature
## is gone and the store is a mess (fallen goods, claw marks) for the rest of the day.
func reveal_fx() -> void:
	# The disguised "customer" was walking away (the queue was cleared): it becomes the creature.
	var start := queue_at(0) + Vector3(0, 0, 0.55)
	var wx := window_x()
	var in_z := -5.7 if StoreNav.active() else -5.0   # past a grown store's deeper counter
	for n in _leaving.duplicate():
		if n.get_meta("disguised", false):
			start = n.position
			_leaving.erase(n)
			n.queue_free()
	var r := FolkloreModels.build("walker")
	var m: Node3D = r.model
	m.position = start
	m.rotation.y = PI
	add_child(m)
	# Lights cut out in stutters for the whole scare (the bulb, and the whole view).
	_flicker_t = 1.2
	get_tree().call_group("eye_blink", "flicker", 0.8)
	var tw := m.create_tween()
	# Scramble onto the sill: pitch forward into a crawl, arms already reaching.
	r.arm_l.rotation.x = -2.9
	r.arm_r.rotation.x = -2.4
	tw.tween_property(m, "position", Vector3(start.x, 1.0, -3.75), SCARE.climb).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "rotation:x", 1.15, SCARE.climb)
	tw.tween_property(m, "position", Vector3(lerpf(start.x, wx, 0.5), 1.05, -4.55 if not StoreNav.active() else -4.9), SCARE.cross)
	tw.parallel().tween_property(r.arm_l, "rotation:x", -1.6, SCARE.cross)
	tw.parallel().tween_property(r.arm_r, "rotation:x", -2.9, SCARE.cross)
	# Drop down inside, then lunge at the viewer: the shriek hits as it leaps, not after.
	tw.tween_property(m, "position", Vector3(lerpf(start.x, wx, 0.7), 0.0, in_z), SCARE.drop).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(m, "rotation:x", 0.25, SCARE.drop)
	tw.tween_callback(func() -> void:
		Snd.play(self, "stab", null, 6.0)
		Snd.play(self, "scream", null, 4.0)
		Snd.play(self, "thud", null, 0.0))
	var cam := get_viewport().get_camera_3d()
	if cam:
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var face := to_local(cam.global_position + fwd.normalized() * 0.75 - Vector3(0, 1.55, 0))  # its head at your eyes
		m.look_at(cam.global_position - Vector3(0, 1.4, 0), Vector3.UP, true)
		tw.tween_property(m, "position", face, SCARE.lunge).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(m, "scale", Vector3.ONE * 1.5, SCARE.lunge)
		tw.parallel().tween_property(r.arm_l, "rotation:x", -2.8, SCARE.lunge)
		tw.parallel().tween_property(r.arm_r, "rotation:x", -2.8, SCARE.lunge)
	# Its face fills the view for a beat; then eyes shut, and in the dark it leaves and the mess appears.
	tw.tween_interval(SCARE.hold)
	tw.tween_callback(func() -> void: get_tree().call_group("eye_blink", "blink", 0.08, 0.8, 0.6))
	tw.tween_interval(0.12)
	tw.tween_callback(func() -> void:
		m.queue_free()
		_spawn_mess())


var _flicker_t := 0.0
var _mess: Node3D
var _mess_day := -1


## The aftermath, kept until the next day: goods knocked onto the floor, claw marks on the counter.
func _spawn_mess() -> void:
	if _mess:
		_mess.queue_free()
	_mess = Node3D.new()
	add_child(_mess)
	_mess_day = int(GameState.s.get("day", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = _mess_day * 31 + 7
	var cols := [Color("c7362f"), Color("f29b20"), Color("6b3f22"), Color("2a1a14"), Color("d9a35b"), Color("3a7bd5")]
	for i in 16:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(0.1, 0.22), rng.randf_range(0.08, 0.2), rng.randf_range(0.08, 0.16))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cols[i % cols.size()]
		bm.material = mat
		b.mesh = bm
		b.position = Vector3(rng.randf_range(-3.5, 3.5), 0.06, rng.randf_range(-10.5, -5.2))
		if StoreNav.active():   # a grown store: knocked onto its aisles
			var spots := StoreNav.wander_spots(false)
			b.position = (spots[rng.randi() % spots.size()] as Vector3) + Vector3(rng.randf_range(-0.6, 0.6), 0.06, rng.randf_range(-0.6, 0.6))
		b.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-1.5, 1.5))
		_mess.add_child(b)
	for k in 3:  # claw marks on the counter top
		var cl := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.6, 0.012, 0.03)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color("5a1414")
		cm.material = cmat
		cl.mesh = cm
		cl.position = Vector3(-0.4 + k * 0.02, 1.012, -4.35 - k * 0.08)
		if StoreNav.active():
			cl.position = Vector3(window_x() - 0.4 + k * 0.02, 1.012, -4.85 - k * 0.08)
		cl.rotation.y = 0.35
		_mess.add_child(cl)


func _process(delta: float) -> void:
	_t += delta
	if _shutter == null:
		_build_shutter()
	_update_shutter()
	_update_doors(delta)
	_bulb.light_energy = 1.25 + sin(_t * 3.1) * 0.03
	if _flicker_t > 0.0:  # the aswang scare: the bulb stutters and dies
		_flicker_t -= delta
		_bulb.light_energy = 0.0 if randf() < 0.45 else randf_range(0.2, 1.8)
	if EventRules.now(GameState.s) == "brownout":
		_bulb.light_energy *= 1.0 + BrownoutLook.LAMP_BOOST
	if _mess and int(GameState.s.get("day", 0)) != _mess_day:  # cleaned up by the next morning
		_mess.queue_free()
		_mess = null
	if _fridge_open:
		_fridge_close_t -= delta
		if _fridge_close_t <= 0.0 and multiplayer.is_server():
			set_fridge.rpc(false)
	_update_customers(delta)
	_update_staff(delta)
	_update_marks()
	_update_win_marks()
	_update_upgrade_props(delta)


## Store upgrades you can see (StoreUpgrades): iron grills on every window, a stand fan behind the main window
## that turns its head, a tip jar on the counter, a lit OPEN sign over the main window outside. Rebuilt when a
## level changes or the store is rebuilt (a new tier); the fan's head sweeps every frame.
func _update_upgrade_props(delta: float) -> void:
	var gs: Dictionary = GameState.s
	var sig := "%s|%s|%d" % [str(gs.get("upgrades", {})), str(_win_open.get(0, [])), _win_open.size()]
	if sig != _upg_sig:
		_upg_sig = sig
		_build_upgrade_props(gs)
	if is_instance_valid(_fan_head):
		_fan_head.rotation.y = sin(_t * 0.6) * 0.7
		var blades := _fan_head.get_node_or_null("Blades") as Node3D
		if blades:
			blades.rotation.z += delta * 18.0


func _build_upgrade_props(gs: Dictionary) -> void:
	if is_instance_valid(_upg_node):
		_upg_node.queue_free()
	_fan_head = null
	_upg_node = Node3D.new()
	_upg_node.name = "UpgradeProps"
	add_child(_upg_node)
	if not _win_open.has(0) or not is_instance_valid(_tray_node):
		return
	var iron := Color("2b2d33")
	var grills := StoreUpgrades.level(gs, "grills")
	if grills > 0:
		# Vertical bars over each opening, closer together each level, with the serving gap at counter height
		# left open (like a real sari-sari store's grilles).
		var gap: float = [0.22, 0.17, 0.13][grills - 1]
		for k in _win_open:
			var o: Array = _win_open[k]
			var x0 := float(o[0]) - float(o[2]) * 0.5
			var n := int(float(o[2]) / gap)
			var y_low := float(o[3]) + 0.38
			for i in range(1, n):
				var bx := x0 + i * float(o[2]) / n
				_prop_box(Vector3(bx, (y_low + float(o[4])) * 0.5, float(o[1])), Vector3(0.025, float(o[4]) - y_low, 0.025), iron)
			_prop_box(Vector3(float(o[0]), y_low, float(o[1])), Vector3(float(o[2]), 0.04, 0.04), iron)
	var wire := StoreUpgrades.level(gs, "wire")
	if wire > 0:
		# Barbed wire strung low along the outside of each window, where creatures stand to hit the store:
		# one strand per level, with a barb every few centimetres.
		var steel := Color("8a8f96")
		for k in _win_open:
			var o: Array = _win_open[k]
			var z := float(o[1]) - 0.12   # just outside the wall face
			var span := float(o[2]) + 0.5
			for i in wire:
				var y := 0.22 + i * 0.24
				_prop_box(Vector3(float(o[0]), y, z), Vector3(span, 0.012, 0.012), steel)
				for b in int(span / 0.14):
					_prop_box(Vector3(float(o[0]) - span * 0.5 + (b + 0.5) * 0.14, y, z), Vector3(0.012, 0.06, 0.06), steel)
	var tray: Vector3 = _tray_node.global_position - global_position
	if StoreUpgrades.level(gs, "tipjar") > 0:
		var jar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 0.18
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.8, 0.95, 1.0, 0.35)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.material = glass
		jar.mesh = cm
		jar.position = tray + Vector3(-0.45, 0.1, 0.0)
		_upg_node.add_child(jar)
		for i in StoreUpgrades.level(gs, "tipjar") * 3:   # coins inside, more each level
			_prop_box(tray + Vector3(-0.45 + (i % 3 - 1) * 0.03, 0.03 + int(i / 3) * 0.025, (i % 2) * 0.02 - 0.01), Vector3(0.035, 0.012, 0.035), Color("e8b93a"))
		var tag := Label3D.new()
		tag.text = "TIPS"
		tag.font_size = 28
		tag.pixel_size = 0.0012
		tag.modulate = Color("2a1a14")
		tag.outline_size = 0
		tag.position = tray + Vector3(-0.45, 0.12, 0.072)
		_upg_node.add_child(tag)
	if StoreUpgrades.level(gs, "fan") > 0:
		var base := tray + Vector3(-1.35, -tray.y, -1.0)   # on the floor behind the counter, by the main window
		_prop_box(base + Vector3(0, 0.02, 0), Vector3(0.32, 0.04, 0.32), Color("e9e4da"))
		_prop_box(base + Vector3(0, 0.6, 0), Vector3(0.04, 1.15, 0.04), Color("e9e4da"))
		_fan_head = Node3D.new()
		_fan_head.position = base + Vector3(0, 1.22, 0)
		_upg_node.add_child(_fan_head)
		var cage := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.2
		cyl.bottom_radius = 0.2
		cyl.height = 0.12
		var blue := StandardMaterial3D.new()
		blue.albedo_color = Color(0.55, 0.78, 0.95, 0.45)
		blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cyl.material = blue
		cage.mesh = cyl
		cage.rotation.x = PI * 0.5
		_fan_head.add_child(cage)
		var blades := Node3D.new()
		blades.name = "Blades"
		_fan_head.add_child(blades)
		for i in 3:
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.06, 0.17, 0.01)
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color("3f8fd2")
			bm.material = bmat
			b.mesh = bm
			b.position = Vector3(0, 0.09, 0).rotated(Vector3.FORWARD, i * TAU / 3.0)
			b.rotation.z = -i * TAU / 3.0
			blades.add_child(b)
		_fan_head.rotation.y = 0.0
	if StoreUpgrades.level(gs, "signboard") > 0:
		var o0: Array = _win_open[0]
		var sign := Label3D.new()
		sign.text = ["OPEN", "OPEN  ·  WELCOME", "OPEN  ·  WELCOME  ·  SUKI"][StoreUpgrades.level(gs, "signboard") - 1]
		sign.font_size = 64
		sign.pixel_size = 0.003
		sign.modulate = Color(1.6, 0.35, 0.55)   # over 1: it glows with the bloom
		sign.outline_size = 14
		sign.outline_modulate = Color(0.25, 0.02, 0.1)
		sign.shaded = false
		sign.position = Vector3(float(o0[0]), float(o0[4]) + 0.22, float(o0[1]) + 0.2)
		if _win_open.size() > 1:   # a grown store (two windows or more): its canopy band covers the wall above, so the
			sign.position = Vector3(float(o0[0]), float(o0[4]) - 0.14, float(o0[1]) + 0.25)   # sign hangs in the opening's top
			sign.pixel_size = 0.0019
			sign.text = "OPEN"
		_upg_node.add_child(sign)


func _prop_box(pos: Vector3, size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	if not _prop_mats.has(c):   # one material per color: the grills alone are dozens of bars
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_prop_mats[c] = m
	bm.material = _prop_mats[c]
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upg_node.add_child(mi)


## I handed an order over at my window: the gold "your window" diamond has done its job.
func note_served() -> void:
	_guided = WindowLines.player_window(GameState.s, Net.my_id())


## Window markers, drawn through walls like the order markers. Gold: a spinning diamond over the window I serve
## (stores with two or more windows), until my first handover there; it comes back if I am given another window.
## Red: a pulsing diamond over every window whose customer is left waiting and losing patience
## (WindowLines.unattended), mine included, faster as their patience runs out.
func _update_win_marks() -> void:
	var gs: Dictionary = GameState.s
	var want := {}   # marker key -> window k
	var red := {}
	if gs.get("phase", "day") == "day":
		var mine := WindowLines.player_window(gs, Net.my_id())
		if _win_spots.size() >= 2 and _guided != mine and _win_spots.has(mine):
			want["guide"] = mine
		red = WindowLines.unattended(gs)
		for k in red:
			if _win_spots.has(k):
				want["red%d" % k] = k
	for key in _win_marks.keys():
		var m: Node3D = _win_marks[key]
		if not want.has(key) or int(m.get_meta("win")) != int(want[key]) or m.position != _win_spots.get(int(want[key])):
			m.queue_free()
			_win_marks.erase(key)
	if want.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	for key in want:
		var k := int(want[key])
		var guide: bool = key == "guide"
		if not _win_marks.has(key):
			_win_marks[key] = _make_win_mark(k, guide)
		var m: Node3D = _win_marks[key]
		var d := cam.global_position.distance_to(m.global_position) if cam else 4.0
		var gem := m.get_node("Gem") as Node3D
		var size := clampf(d * 0.15, 1.0, 4.0)
		var lift := 0.0
		if guide:
			gem.rotation.y = _t * 2.2
			gem.position.y = sin(_t * 3.0) * 0.05
		else:
			var share := float(red[k])
			gem.rotation.y = _t * 1.2
			size *= 1.0 + 0.18 * absf(sin(_t * (4.0 + 8.0 * (1.0 - share))))   # beats faster as patience runs out
			if want.has("guide") and int(want.guide) == k:
				lift = 0.5   # over the gold one at my own window
			gem.position.y = lift
		gem.scale = Vector3.ONE * size
		(m.get_node("Tag") as Label3D).position.y = lift + 0.2 + 0.11 * size


func _make_win_mark(k: int, guide: bool) -> Node3D:
	if _mark_mat == null:
		_make_mark_mats()
	if _red_mat == null:
		_red_mat = _mark_mat.duplicate()
		_red_mat.albedo_color = Color("ff4d4d")
	var m := Node3D.new()
	m.position = _win_spots[k]
	m.set_meta("win", k)
	m.add_child(_make_gem(_mark_mat if guide else _red_mat))
	var l := Label3D.new()
	l.name = "Tag"
	l.text = "YOUR WINDOW" if guide else "! Waiting"   # the window's number sign sits right under it
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 30
	l.outline_size = 10
	l.modulate = Color("ffd166") if guide else Color("ff6b6b")
	l.outline_modulate = Color("2a1a14")
	l.render_priority = 11
	l.outline_render_priority = 10
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	m.add_child(l)
	add_child(m)
	return m


## Order markers: a spinning gold diamond over the shelf spot of every product my customer still needs,
## with its name, how many and how far, drawn through walls and shelves (no depth test). The diamond
## grows with distance so it stays readable across the store; it goes once that item is on my tray.
func _update_marks() -> void:
	var want := {}
	var gs: Dictionary = GameState.s
	# Markers only exist from Osev up and in the day (WindowLines.wanted says the same): skip the work below
	# that. WindowLines.view() copies the whole state, so it runs once per frame here, and wanted() (which
	# builds its own view) only when a marker could really show.
	if int(gs.get("store_tier", 1)) >= 3 and gs.get("phase", "day") == "day":
		var front := StoreRules.front(WindowLines.view(gs, Net.my_id()))
		# Same gate as the HUD's order card: no markers while the customer is still walking up or greeting.
		if not front.is_empty() and str(front.get("state", "")) == "waiting" and front_ready(int(front.id)):
			want = WindowLines.wanted(gs, Net.my_id())
	for pid in _marks.keys():
		if not want.has(pid) or not _slots.has(pid):
			(_marks[pid] as Node3D).queue_free()
			_marks.erase(pid)
	var cam := get_viewport().get_camera_3d()
	for pid in want:
		var sl: Dictionary = _slots.get(pid, {})
		if not sl.has("tag_pos"):
			continue
		if not _marks.has(pid):
			_marks[pid] = _make_mark(sl)
		var m: Node3D = _marks[pid]
		var d := cam.global_position.distance_to(m.global_position) if cam else 4.0
		var gem := m.get_node("Gem") as Node3D
		gem.scale = Vector3.ONE * clampf(d * 0.2, 0.9, 5.0)
		gem.rotation.y = _t * 2.2
		gem.position.y = sin(_t * 3.0) * 0.05
		var l := m.get_node("Tag") as Label3D
		var mark_text: String = "%d× %s\n%.0f m" % [int(want[pid]), Catalog.info(pid).name, d] if d >= 1.5 else "%d× %s" % [int(want[pid]), Catalog.info(pid).name]
		if l.text != mark_text:   # a Label3D re-lays out its text on every assignment, even an equal one
			l.text = mark_text
		l.position.y = 0.2 + 0.11 * gem.scale.y
		# The stem runs from under the diamond down to the shelf spot; it is a child of the marker and not of
		# the gem, so it keeps its thin width however far the camera is.
		var stem := m.get_node("Stem") as MeshInstance3D
		var top := gem.position.y - 0.13 * gem.scale.y
		var bottom: float = (sl.tag_pos as Vector3).y - m.position.y
		var stem_len := maxf(top - bottom, 0.01)
		(stem.mesh as BoxMesh).size = Vector3(0.015, stem_len, 0.015)
		stem.position.y = bottom + stem_len * 0.5
		stem.visible = top > bottom


func _make_mark_mats() -> void:
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.no_depth_test = true
	_mark_mat.albedo_color = Color("ffd166")
	_mark_mat.render_priority = 10
	_stem_mat = StandardMaterial3D.new()
	_stem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stem_mat.no_depth_test = true
	_stem_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stem_mat.albedo_color = Color(1.0, 0.82, 0.4, 0.55)
	_stem_mat.render_priority = 10


## The marker's diamond: an octahedron (two four-sided cones base to base), unshaded, seen through walls.
func _make_gem(mat: Material) -> Node3D:
	var gem := Node3D.new()
	gem.name = "Gem"
	for up in [true, false]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.radial_segments = 4
		cm.rings = 1
		cm.height = 0.13
		cm.top_radius = 0.0 if up else 0.1
		cm.bottom_radius = 0.1 if up else 0.0
		cm.material = mat
		mi.mesh = cm
		mi.position.y = 0.065 if up else -0.065
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gem.add_child(mi)
	return gem


func _make_mark(sl: Dictionary) -> Node3D:
	if _mark_mat == null:
		_make_mark_mats()
	var tp: Vector3 = sl.tag_pos
	var m := Node3D.new()
	m.position = Vector3(tp.x, 2.0, tp.z)   # right over the price tag; the stem drops straight onto it (no depth test, so the shelf top cannot hide it)
	m.add_child(_make_gem(_mark_mat))
	var stem := MeshInstance3D.new()
	stem.name = "Stem"
	var sm := BoxMesh.new()
	sm.material = _stem_mat
	stem.mesh = sm
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(stem)
	var l := Label3D.new()
	l.name = "Tag"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 30
	l.outline_size = 10
	l.modulate = Color("ffd166")
	l.outline_modulate = Color("2a1a14")
	l.render_priority = 11
	l.outline_render_priority = 10
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	m.add_child(l)
	add_child(m)
	return m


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
	_cur.add_child(b)
	return b


## True when one more optional lamp fits the budget (three always burn: the two bulbs and the fridge).
func _spare_light() -> bool:
	if 3 + _extra_lights >= LightBudget.budget(GraphicsQuality.current()):
		return false
	_extra_lights += 1
	return true


## Lamp shadows only on High and Ultra (Smooth has no lamp shadow atlas, and Medium does not afford them).
func _lamp_shadows() -> bool:
	return GraphicsQuality.current() >= GraphicsQuality.HIGH


func _build_light() -> void:
	var bulb2 := OmniLight3D.new()
	bulb2.position = Vector3(-2.4, 3.0, -9.2)
	bulb2.light_color = Color("ffcf8a")
	bulb2.omni_range = 6.0
	bulb2.light_energy = 1.0
	bulb2.shadow_enabled = _lamp_shadows()
	_cur.add_child(bulb2)
	_bulb = OmniLight3D.new()
	_bulb.position = Vector3(1.4, 3.0, -6.4)
	_bulb.light_color = Color("ffcf8a")
	_bulb.omni_range = 7.0
	_bulb.light_energy = 1.25
	_bulb.shadow_enabled = _lamp_shadows()
	_cur.add_child(_bulb)
	var cord := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.02, 0.4, 0.02)
	cord.mesh = cm
	cord.position = _bulb.position + Vector3(0, 0.28, 0)
	_cur.add_child(cord)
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
	_cur.add_child(glass)


func _build_slot(pid: String) -> void:
	var slot: Dictionary = _slots[pid]
	var holder := Node3D.new()
	holder.name = "Slot_" + pid
	holder.position = slot.pos
	_cur.add_child(holder)
	_slot_nodes[pid] = holder
	_slot_counts[pid] = -1
	var center: Vector3 = slot.get("target_center", slot.pos + slot.dir * 0.65 + Vector3(0, 0.2, 0))
	var size: Vector3 = slot.get("target_size", Vector3(1.4, 0.45, 0.4) if slot.dir.x != 0.0 else Vector3(0.4, 0.45, 1.4))
	_target(center, size, "shelf", pid)
	var tag := Label3D.new()
	tag.name = "Tag_" + pid
	tag.text = "%s  ₱%d" % [Catalog.info(pid).name, Catalog.info(pid).price]
	tag.font_size = 22
	tag.outline_size = 6
	tag.pixel_size = 0.004
	tag.no_depth_test = true  # item names always readable, never hidden behind a shelf board
	tag.visibility_range_end = 7.0  # on top, but only up close (not through the roof from far away)
	tag.render_priority = 10
	tag.position = slot.get("tag_pos", slot.pos + slot.dir * 0.65 + Vector3(0, -0.06, 0.15 if slot.dir.x != 0.0 else 0.0) + (Vector3(0.15, 0, 0) if slot.dir.x == 0.0 else Vector3.ZERO))
	tag.rotation.y = slot.face
	tag.modulate = Color("fff4d6")
	if slot.has("stand"):
		# A grown store: tags turn to face you and stand out in the aisle (never behind their own board),
		# but the gondolas hide the next aisle's tags (no labels floating through shelves).
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = false
		tag.visibility_range_end = 6.5
	_cur.add_child(tag)
	_tag_nodes[pid] = tag


func _build_decor() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for d in DECOR:
		for i in int(d[3]):
			var pid: String = Catalog.ORDER[r.randi() % 8]   # the sari-sari store's own goods
			if d[0].z < -11.0 and d[0].x > 0.0:
				pid = "softdrinks"
			var m := Catalog.build_model(pid)
			m.position = d[0] + d[1] * (0.08 + i * 0.17) + Vector3(0, 0, 0)
			m.rotation.y = d[2]
			_cur.add_child(m)
			_clutter_model(m)


const RACK_X := [2.62, 3.15, 3.68, 4.21]
const RACK_Z := -11.36
const RACK_Y := [0.08, 0.7]


## Bodega: a wooden rack against the back wall, two shelves of four products. Each slot shows printed
## supplier boxes (up to two, front one with the label) and a count tag; click a box to carry one.
func _build_crates() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("8a5a32")
	wood.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("5e3a20")
	for y in [0.05, 0.67, 1.29]:
		_rack_part(Vector3(3.415, y, RACK_Z), Vector3(2.2, 0.05, 0.48), wood)
	for x in [2.33, 3.415, 4.5]:
		for z in [RACK_Z - 0.21, RACK_Z + 0.21]:
			_rack_part(Vector3(x, 0.8, z), Vector3(0.06, 1.6, 0.06), dark)
	var i := 0
	for pid in Catalog.for_tier(1):
		var pos := Vector3(RACK_X[i % 4], RACK_Y[i / 4], RACK_Z)
		var slot := Node3D.new()
		slot.name = "Boxes_" + pid
		slot.position = pos
		_cur.add_child(slot)
		_box_nodes[pid] = slot
		_target(pos + Vector3(0, 0.2, 0.05), Vector3(0.48, 0.42, 0.46), "crate", pid)
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 18
		l.outline_size = 6
		l.pixel_size = 0.0035
		l.no_depth_test = true  # bodega box names draw on top of the rack in front of them
		l.visibility_range_end = 7.0  # on top, but only up close (not through the roof from far away)
		l.render_priority = 10
		l.position = pos + Vector3(0, 0.5, 0.18)
		_cur.add_child(l)
		_crate_labels[pid] = l
		i += 1
	var sign := Label3D.new()
	sign.text = "BODEGA"
	sign.font_size = 40
	sign.outline_size = 8
	sign.pixel_size = 0.005
	sign.position = Vector3(3.5, 2.75, -9.15)
	sign.modulate = Color("ffd166")
	_cur.add_child(sign)


func _rack_part(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_cur.add_child(mi)


var _box_counts := {}


## Rebuild the boxes in one rack slot: 0, 1 or 2 boxes (front one shows the label).
func _fill_boxes(pid: String, boxes: int) -> void:
	var slot: Node3D = _box_nodes.get(pid)
	if slot == null or not is_instance_valid(slot):
		return
	for c in slot.get_children():
		c.queue_free()
	for k in mini(boxes, 2):
		var b := Catalog.box_model(pid)
		b.position = Vector3(0, 0, 0.03 - k * 0.12) + Vector3(0, 0, 0)
		if k == 1:
			b.position.y = 0.0
			b.position.x = 0.02
		slot.add_child(b)
		_clutter_model(b)


func _build_register() -> void:
	var reg := CharacterBuilder.register_model()
	reg.position = Vector3(1.45, 1.0, -4.5)
	reg.rotation.y = PI
	_cur.add_child(reg)
	_target(Vector3(1.45, 1.15, -4.5), Vector3(0.45, 0.35, 0.4), "register", "")


func _build_fridge() -> void:
	var cold := OmniLight3D.new()
	cold.position = Vector3(0.9, 1.9, -11.2)
	cold.light_color = Color("cfe8ff")
	cold.omni_range = 1.6
	cold.light_energy = 0.9
	_cur.add_child(cold)
	_fridge_hinge = Node3D.new()
	_fridge_hinge.position = FRIDGE_HINGE
	_cur.add_child(_fridge_hinge)
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.22, 1.96, 0.04)
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.75, 0.9, 1.0, 0.22)
	gmat.roughness = 0.05
	gm.material = gmat
	glass.mesh = gm
	glass.position = Vector3(0.61, 0.98, 0)
	_fridge_hinge.add_child(glass)
	for f in [[Vector3(0.61, 1.97, 0), Vector3(1.26, 0.06, 0.06)], [Vector3(0.61, -0.01, 0), Vector3(1.26, 0.06, 0.06)],
			[Vector3(0.0, 0.98, 0), Vector3(0.06, 2.0, 0.06)], [Vector3(1.22, 0.98, 0), Vector3(0.06, 2.0, 0.06)],
			[Vector3(1.1, 1.0, 0.06), Vector3(0.04, 0.5, 0.05)]]:
		var fr := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = f[1]
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color("e9ecef")
		fm.material = fmat
		fr.mesh = fm
		fr.position = f[0]
		_fridge_hinge.add_child(fr)
	_fridge_target = _target(FRIDGE_HINGE + Vector3(0.61, 0.98, 0.02), Vector3(1.25, 2.0, 0.1), "fridge", "")


func _build_cabinet_glass() -> void:
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 1.0, 2.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 0.92, 1.0, 0.18)
	mat.roughness = 0.05
	bm.material = mat
	g.mesh = bm
	g.position = Vector3(3.99, 0.75, -7.75)
	_cur.add_child(g)


## Fridge door swings open toward the room; the softdrinks shelf behind it becomes reachable.
@rpc("any_peer", "call_local", "reliable")
func set_fridge(open: bool) -> void:
	if _fridge_hinge == null or not is_instance_valid(_fridge_hinge):
		return   # a grown store keeps its drinks on open shelves
	_fridge_open = open
	Snd.play(self, "fridge", FRIDGE_HINGE, -4.0)
	_fridge_close_t = 8.0
	_fridge_target.get_child(0).disabled = open
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_fridge_hinge, "rotation:y", -1.9 if open else 0.0, 0.45)


## Storefront and interior touches per tier (sign board, color band, extras). Replaces the old ones.
func _build_tier_decor(t: int) -> void:
	_build_tier_parts(t)
	_flush_panels()   # every box of this pass becomes a few draw calls


func _build_tier_parts(t: int) -> void:
	_extra_lights = 0
	var celebrate := _tier_shown > 0 and t > _tier_shown
	_tier_shown = t
	if _decor:
		_decor.queue_free()
	_decor = Node3D.new()
	add_child(_decor)
	var info: Dictionary = StoreTiers.TIERS[t - 1]
	if t >= 2 and not StoreLayout.build(t).is_empty():
		_build_grown(t, info)
		if celebrate:
			Snd.play(self, "evolve", Vector3(0, 2, -4))
		return
	StoreNav.use_layout({})
	_apply_town_parts()
	var town_sign := get_parent().get_node_or_null("StoreSign") as Label3D
	if town_sign:
		town_sign.visible = t == 1
	if t > 1:
		_panel(Vector3(0, 2.88, -3.69), Vector3(9.4, 0.78, 0.06), info.board)
		_panel(Vector3(0, 2.45, -3.68), Vector3(9.4, 0.12, 0.07), info.band)
		var l := Label3D.new()
		l.text = info.sign
		l.font_size = 96
		l.outline_size = 14
		l.pixel_size = 0.0075
		l.modulate = info.text
		l.position = Vector3(0, 2.9, -3.64)
		_decor.add_child(l)
		# Fluorescent tubes inside.
		for x in [-2.5, 0.0, 2.5]:
			_panel(Vector3(x, 3.35, -8.0), Vector3(0.1, 0.06, 3.0), Color("f4fbff"), true)
	if t >= 3:
		_panel(Vector3(-5.07, 1.6, -6.0), Vector3(0.06, 0.5, 4.0), info.band)
		_panel(Vector3(5.07, 1.6, -9.0), Vector3(0.06, 0.5, 4.0), info.band)
	if t >= 4:
		_panel(Vector3(0, 2.32, -3.67), Vector3(9.4, 0.1, 0.07), Color("2fa84f"))
		_panel(Vector3(0, 2.2, -3.66), Vector3(9.4, 0.1, 0.07), Color("d8352f"))
		_panel(Vector3(-1.4, 1.15, -4.5), Vector3(0.35, 0.3, 0.3), Color("3a3f4b"))  # coffee machine
		_panel(Vector3(-1.4, 1.33, -4.38), Vector3(0.2, 0.06, 0.05), Color("7ee081"), true)
		for i in 4:
			_panel(Vector3(0.6 + i * 0.09, 1.05, -4.55), Vector3(0.06, 0.06, 0.32), Color("c8552f"))  # hotdog roller
	if t >= 2:
		_tier_interior(t, info)
	_tier_exterior(t, info)
	_build_wing(t >= 2, info)
	if celebrate:
		Snd.play(self, "evolve", Vector3(0, 2, -4))


## The inside of the store grows with the tier (decor only, away from shelves, counter and doors):
## Dale = discount warehouse (concrete floor, safety stripe, carton pallets, SULIT! banner);
## Osev = bright mini-mart (white tiles, POS terminal, aisle signs, basket stack);
## PureG = big grocer (tiles with a brand border, a wall of glowing glass-door coolers).
func _tier_interior(t: int, info: Dictionary) -> void:
	var floor_cols := [[Color("a39d92"), Color("978f84")], [Color("f2f2ee"), Color("dcdcd6")], [Color("f6f6f2"), Color("e2e2dc")],
		[Color("e8eef6"), Color("d4dce8")], [Color("e8eef6"), Color("d4dce8")]]
	var fc: Array = floor_cols[clampi(t - 2, 0, floor_cols.size() - 1)]
	_tiles(Vector3(-0.0, 0.012, -7.95), Vector2(9.5, 7.6), fc[0], fc[1], 0.5 if t == 2 else 0.4)
	# A brand stripe around the walls.
	_panel(Vector3(0, 2.45, -11.72), Vector3(9.5, 0.14, 0.03), info.band)
	_panel(Vector3(-4.72, 2.45, -7.9), Vector3(0.03, 0.14, 7.6), info.band)
	_panel(Vector3(4.72, 2.45, -7.9), Vector3(0.03, 0.14, 7.6), info.band)
	match t:
		2:
			_panel(Vector3(0, 0.02, -4.75), Vector3(9.4, 0.01, 0.12), Color("ffd23b"))  # safety stripe at the counter
			for z in [-6.2, -5.4]:  # carton pallets, front left
				_panel(Vector3(-3.9, 0.06, z), Vector3(0.9, 0.12, 0.7), Color("9a7a52"))
				for k in 3:
					_panel(Vector3(-3.9 + (k % 2) * 0.05, 0.32 + k * 0.4, z), Vector3(0.78, 0.38, 0.6), Color("b88a55").darkened(0.06 * k))
			_banner(Vector3(-2.2, 3.05, -8.0), "SULIT!  LOW PRICES", Color("ffffff"), Color("c81d7e"))
		3:
			_panel(Vector3(2.05, 1.05, -4.55), Vector3(0.34, 0.12, 0.26), Color("30343c"))  # POS terminal
			_panel(Vector3(2.05, 1.2, -4.62), Vector3(0.28, 0.18, 0.03), Color("7df9ff"), true)
			_banner(Vector3(-0.6, 3.0, -9.3), "AISLE 1  ·  Noodles & Canned", Color("f4f4f4"), Color("1f7a3a"))
			_banner(Vector3(-3.0, 3.0, -6.8), "AISLE 2  ·  Coffee & Bread", Color("f4f4f4"), Color("1f7a3a"))
			for k in 4:  # stack of red shopping baskets by the door
				_panel(Vector3(-3.9, 0.12 + k * 0.1, -5.2), Vector3(0.5, 0.09, 0.36), Color("d8352f").darkened(0.05 * k))
		4, 5, 6:
			_panel(Vector3(0, 0.02, -4.4), Vector3(9.4, 0.012, 0.1), Color("f07c2a"))
			_panel(Vector3(0, 0.02, -4.55), Vector3(9.4, 0.012, 0.1), Color("d8352f"))
			_coolers()


## A tiled floor (two colors, square tiles of `tile` meters, thin grout lines), as one textured slab.
## The texture has mipmaps and anisotropic filtering: a tiny nearest-filtered checker shimmers and seems to
## crawl as you walk (the "moving tiles").
func _tiles(center: Vector3, size: Vector2, a: Color, b: Color, tile: float) -> void:
	const PX := 32   # pixels per tile
	var img := Image.create(PX * 2, PX * 2, false, Image.FORMAT_RGB8)
	var grout := a.darkened(0.18).lerp(b.darkened(0.18), 0.5)
	for y in PX * 2:
		for x in PX * 2:
			var c := a if (x / PX + y / PX) % 2 == 0 else b
			if x % PX == 0 or y % PX == 0:
				c = grout
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(size.x / (tile * 2.0), size.y / (tile * 2.0), 1)
	mat.roughness = 0.35
	var pm := PlaneMesh.new()
	pm.size = size
	pm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = center
	_decor.add_child(mi)


## A hanging sign from the ceiling: a colored board with text on both faces.
func _banner(pos: Vector3, text: String, board: Color, ink: Color) -> void:
	var w := 0.2 + text.length() * 0.085
	_panel(pos, Vector3(w, 0.32, 0.04), board)
	_panel(pos + Vector3(-w * 0.4, 0.3, 0), Vector3(0.02, 0.3, 0.02), Color("5a5a5a"))
	_panel(pos + Vector3(w * 0.4, 0.3, 0), Vector3(0.02, 0.3, 0.02), Color("5a5a5a"))
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 48
		l.outline_size = 0
		l.pixel_size = 0.004
		l.modulate = ink
		l.position = pos + Vector3(0, 0, 0.025 * side)
		l.rotation.y = 0.0 if side > 0 else PI
		_decor.add_child(l)


## PureG: glass-door coolers in the west wing, against the old west wall (the right wall holds the bodega and the
## estante), lit from behind, full of bottles and cans you can see through the glass.
func _coolers() -> void:
	# In the west wing, against the old west wall (x -5), facing into the wing (back panel toward +x).
	var x := -5.6
	var sg := -1.0
	for i in 2:
		var z := -7.7 + i * 0.95
		var frame := Color("2c2f38")  # an open frame (back, top, bottom, sides) so the goods show
		_panel(Vector3(x - 0.29 * sg, 1.05, z), Vector3(0.04, 2.1, 0.9), frame)
		_panel(Vector3(x, 2.07, z), Vector3(0.62, 0.06, 0.9), frame)
		_panel(Vector3(x, 0.12, z), Vector3(0.62, 0.24, 0.9), frame)
		_panel(Vector3(x, 1.05, z - 0.43), Vector3(0.62, 2.1, 0.04), frame)
		_panel(Vector3(x, 1.05, z + 0.43), Vector3(0.62, 2.1, 0.04), frame)
		_panel(Vector3(x - 0.26 * sg, 1.1, z), Vector3(0.02, 1.8, 0.8), Color("bcdcff"), true)  # lit back panel
		for shelf in 4:
			var y := 0.45 + shelf * 0.42
			_panel(Vector3(x, y - 0.15, z), Vector3(0.5, 0.03, 0.8), Color("9aa3b5"))
			for k in 5:
				var c: Color = [Color("d8352f"), Color("2fa84f"), Color("f2c14e"), Color("3a7bd5"), Color("f07c2a")][(i + shelf + k) % 5]
				_panel(Vector3(x + 0.05 * sg, y, z - 0.3 + k * 0.15), Vector3(0.1, 0.26, 0.09), c)
		var g := MeshInstance3D.new()  # the glass door
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 1.8, 0.82)
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.85, 0.95, 1.0, 0.2)
		gm.roughness = 0.05
		bm.material = gm
		g.mesh = bm
		g.position = Vector3(x + 0.32 * sg, 1.1, z)
		_decor.add_child(g)
		_panel(Vector3(x + 0.34 * sg, 1.1, z + 0.36), Vector3(0.03, 0.5, 0.03), Color("9aa3b5"))  # handle
	if _spare_light():
		var cold := OmniLight3D.new()
		cold.position = Vector3(-6.2, 1.6, -7.2)
		cold.light_color = Color("cfe8ff")
		cold.omni_range = 2.2
		cold.light_energy = 0.7
		_decor.add_child(cold)
	var body := StaticBody3D.new()  # you cannot walk through the coolers
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.66, 2.1, 1.9)
	cs.shape = bs
	cs.position = Vector3(x, 1.05, -7.225)
	body.add_child(cs)
	_decor.add_child(body)


var _doors: Array[Node3D] = []
var _wing_racks := {}   # pid -> Node3D holder of the overflow units on the wing racks
var _wing_tags := {}    # pid -> its rack's name tag (renamed when the town's goods change)
var _wing_shown := {}


## The west wing (Dale and up): a doorway at the front-left of the west wall opens into a room 4.3 m wide
## (x -9.3..-5, z -12..-4.5) with long racks along its walls, where each product's extra stock sits (the
## shelf holds more at each tier: StoreTiers.shelf_max). Before Dale a plank panel closes the doorway.
func _build_wing(open: bool, info: Dictionary) -> void:
	_wing_racks.clear()
	_wing_shown.clear()
	if not open:
		_panel(Vector3(-5.0, 1.1, -5.375), Vector3(0.25, 2.25, 1.25), Color("6fb3a8"))
		_solid(Vector3(-5.0, 1.1, -5.375), Vector3(0.25, 2.25, 1.25))
		return
	var wall := Color("6fb3a8")
	# Floor: one tiled slab a little above the paving (a slab flush with the ground z-fights and flickers).
	_tiles(Vector3(-7.15, 0.012, -8.25), Vector2(4.3, 7.5), Color("e8eef6"), Color("d4dce8"), 0.5)
	_panel(Vector3(-9.3, 1.75, -8.25), Vector3(0.2, 3.5, 7.5), wall)                              # west wall
	_panel(Vector3(-7.15, 1.75, -12.0), Vector3(4.5, 3.5, 0.2), wall)                             # back wall
	_panel(Vector3(-7.15, 1.75, -4.5), Vector3(4.5, 3.5, 0.2), wall)                              # front wall
	_panel(Vector3(-7.15, 3.55, -8.25), Vector3(4.7, 0.15, 7.9), Color("b8562e"))                 # roof
	_panel(Vector3(-7.15, 3.25, -4.38), Vector3(3.6, 0.5, 0.05), info.board)
	var sign := Label3D.new()
	sign.text = "MORE AISLES"
	sign.font_size = 56
	sign.outline_size = 8
	sign.pixel_size = 0.006
	sign.modulate = info.text
	sign.position = Vector3(-7.15, 3.25, -4.34)
	_decor.add_child(sign)
	for p in [[Vector3(-9.3, 1.75, -8.25), Vector3(0.2, 3.5, 7.5)], [Vector3(-7.15, 1.75, -12.0), Vector3(4.5, 3.5, 0.2)],
			[Vector3(-7.15, 1.75, -4.5), Vector3(4.5, 3.5, 0.2)]]:
		_solid(p[0], p[1])
	if _spare_light():
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("fff4e0")
		lamp.light_energy = 1.3
		lamp.omni_range = 6.0
		lamp.position = Vector3(-7.15, 3.1, -8.25)
		_decor.add_child(lamp)
	_panel(Vector3(-7.15, 3.44, -8.25), Vector3(0.12, 0.06, 2.4), Color("f4fbff"), true)            # tube light
	# Long racks: one along the west wall, one down the middle; four product rows each.
	var wood := Color("9a6a43")
	for rack in [[Vector3(-8.85, 0, -8.6), true], [Vector3(-6.9, 0, -9.2), false]]:
		var base: Vector3 = rack[0]
		for y in [0.05, 0.7, 1.35]:
			_panel(base + Vector3(0, y, 0), Vector3(0.5, 0.05, 5.6) if rack[1] else Vector3(0.5, 0.05, 4.4), wood)
		_panel(base + Vector3(0, 0.8, 0), Vector3(0.06, 1.6, 5.6 if rack[1] else 4.4), wood.darkened(0.3))
		_solid(base + Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 5.6 if rack[1] else 4.4))
	var i := 0
	for pid in Catalog.for_tier(1):
		var holder := Node3D.new()
		var on_wall := i < 4
		var row_y := 0.12 if i % 2 == 0 else 0.77
		var along := -10.6 + (i / 2 % 2) * 2.6 if on_wall else -10.8 + (i / 2 % 2) * 2.2
		holder.position = Vector3(-8.85 if on_wall else -6.9, row_y, along)
		_decor.add_child(holder)
		_wing_racks[pid] = holder
		var tag := Label3D.new()
		tag.text = Catalog.info(pid).name
		tag.font_size = 18
		tag.outline_size = 5
		tag.pixel_size = 0.0035
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.visibility_range_end = 6.0
		tag.position = holder.position + Vector3(0, 0.45, 0)
		_decor.add_child(tag)
		_wing_tags[pid] = tag
		i += 1


## Extra stock (above what the main shelf shows) on the wing racks.
func _sync_wing(s: Dictionary) -> void:
	for pid in _wing_racks:
		var extra := maxi(0, int(s.shelf.get(pid, 0)) - Catalog.SHELF_MAX)
		if int(_wing_shown.get(pid, -1)) == extra:
			continue
		_wing_shown[pid] = extra
		var holder: Node3D = _wing_racks[pid]
		if not is_instance_valid(holder):
			continue
		for c in holder.get_children():
			c.queue_free()
		for k in extra:
			var m := Catalog.build_model(pid)
			m.position = Vector3(0, 0, (k % 6) * 0.3) + Vector3(0, 0, 0) + Vector3((k / 6) * 0.12 - 0.06, 0, 0)
			m.rotation.y = PI * 0.5
			holder.add_child(m)


## The store grows outside with each tier (the shop floor inside stays the one you know):
## Dale: automatic sliding glass doors; Osev: a light-box pole sign; PureG: a warehouse annex behind and a
## wide brand awning with carts; SN Save No: a tall facade with a big sign over everything.
## Clear of the lanes and build pads (annex x -4.8..4.8 behind the store; pole and carts beside the front).
func _tier_exterior(t: int, info: Dictionary) -> void:
	_doors.clear()
	if t >= 2:
		for side in [-1.0, 1.0]:
			var door := Node3D.new()
			door.position = Vector3(3.5 + side * 0.42, 0, -3.66)
			door.set_meta("home_x", door.position.x)
			door.set_meta("side", side)
			_decor.add_child(door)
			var glass := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.82, 2.1, 0.04)
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(0.75, 0.9, 1.0, 0.35)
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.metallic = 0.6
			gm.roughness = 0.05
			gb.material = gm
			glass.mesh = gb
			glass.position = Vector3(0, 1.05, 0)
			door.add_child(glass)
			_door_frame(door)
			_doors.append(door)
		_panel(Vector3(3.5, 2.18, -3.66), Vector3(1.9, 0.12, 0.1), Color("8a8f98"))
		_panel(Vector3(3.5, 2.3, -3.62), Vector3(0.9, 0.12, 0.02), Color("7ee081"), true)   # "OPEN" strip
	if t >= 3:
		_panel(Vector3(-5.6, 2.3, -2.9), Vector3(0.16, 4.6, 0.16), Color("8a8f98"))
		_panel(Vector3(-5.6, 4.7, -2.9), Vector3(1.5, 1.0, 0.36), Color("f4f8ff"), true)
		_panel(Vector3(-5.6, 4.3, -2.9), Vector3(1.52, 0.16, 0.38), info.band, true)
		for face in [-1.0, 1.0]:
			var pl := Label3D.new()
			pl.text = str(info.name).to_upper()
			pl.font_size = 72
			pl.outline_size = 8
			pl.pixel_size = 0.006
			pl.modulate = info.text
			pl.position = Vector3(-5.6, 4.85, -2.9 + face * 0.19)
			pl.rotation.y = 0.0 if face > 0 else PI
			_decor.add_child(pl)
	if t >= 4:
		var wall := Color("e9e4da")
		_panel(Vector3(0, 2.0, -15.1), Vector3(9.6, 4.0, 5.8), wall)
		_panel(Vector3(0, 4.1, -15.1), Vector3(9.9, 0.2, 6.1), Color("8a8f98"))
		_panel(Vector3(0, 3.4, -18.03), Vector3(9.6, 0.9, 0.06), info.board)
		_panel(Vector3(0, 1.1, -18.05), Vector3(3.0, 2.2, 0.06), Color("6b6f78"))          # loading door
		_panel(Vector3(0, 0.35, -18.6), Vector3(3.4, 0.7, 1.1), Color("8a8f98"))            # dock
		var bl := Label3D.new()
		bl.text = str(info.sign).to_upper()
		bl.font_size = 96
		bl.outline_size = 10
		bl.pixel_size = 0.008
		bl.modulate = info.text
		bl.position = Vector3(0, 3.4, -18.08)
		bl.rotation.y = PI
		_decor.add_child(bl)
		_solid(Vector3(0, 2.0, -15.1), Vector3(9.6, 4.0, 5.8))
		# A wide brand awning across the front, and a row of shopping carts by the door.
		_panel(Vector3(0, 2.62, -3.2), Vector3(10.2, 0.08, 1.1), info.band)
		_panel(Vector3(0, 2.55, -2.66), Vector3(10.2, 0.2, 0.06), info.board)
		for i in 3:
			_cart(Vector3(4.6, 0, -2.4 + i * 0.32))
	if t >= 5:
		_panel(Vector3(0, 4.2, -3.75), Vector3(10.4, 2.6, 0.2), info.board)
		_panel(Vector3(0, 3.0, -3.7), Vector3(10.4, 0.2, 0.24), info.band)
		_panel(Vector3(0, 5.55, -3.75), Vector3(10.6, 0.14, 0.26), info.band)
		var big := Label3D.new()
		big.text = "SN SAVE NO"
		big.font_size = 160
		big.outline_size = 14
		big.pixel_size = 0.009
		big.modulate = info.text
		big.position = Vector3(0, 4.3, -3.63)
		_decor.add_child(big)
		_panel(Vector3(0, 5.0, -15.1), Vector3(7.0, 2.0, 4.6), Color("d9e2ef"))          # second floor on the annex
		for wx in [-2.4, 0.0, 2.4]:
			_panel(Vector3(wx, 5.1, -12.78), Vector3(1.4, 0.9, 0.05), Color("bfe3f2"), true)


func _door_frame(door: Node3D) -> void:
	for x in [-0.42, 0.42]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 2.1, 0.06)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("8a8f98")
		bm.material = m
		mi.mesh = bm
		mi.position = Vector3(x, 1.05, 0)
		door.add_child(mi)


## A little shopping cart (basket on a frame with wheels).
func _cart(at: Vector3) -> void:
	_panel(at + Vector3(0, 0.62, 0), Vector3(0.36, 0.3, 0.52), Color("c0c6cf"))
	_panel(at + Vector3(0, 0.35, 0), Vector3(0.3, 0.04, 0.46), Color("8a8f98"))
	_panel(at + Vector3(0, 0.95, -0.3), Vector3(0.36, 0.05, 0.05), Color("d8352f"))
	for wx in [-0.13, 0.13]:
		for wz in [-0.2, 0.2]:
			_panel(at + Vector3(wx, 0.05, wz), Vector3(0.05, 0.1, 0.05), Color("2b2b30"))


# ------------------------------------------------------------------ a grown store (Dale and up)

const PRODUCT_CAT := StoreLayout.PRODUCT_CAT
const GROWN_H := 3.6   # wall height
const SEG := StoreLayout.SEG
## Colors of the display goods per category (packs and boxes on shelves no product uses yet).
const CAT_COLORS := {
	"Canned goods": [Color("c7362f"), Color("e9e2d0"), Color("d8a23a")],
	"Noodles": [Color("f29b20"), Color("e23b2a"), Color("f2d24b")],
	"Coffee and drinks": [Color("6b3f22"), Color("2a1a14"), Color("d8352f"), Color("3a7bd5")],
	"Bakery": [Color("d9a35b"), Color("f6efe2"), Color("b8763a")],
	"Eggs and dairy": [Color("f3e7d3"), Color("ffffff"), Color("6fb3e0")],
	"Household": [Color("3a7bd5"), Color("47a35a"), Color("f4f4f4"), Color("b03a8c")],
	"Rice and grains": [Color("efe6cf"), Color("3a8d4a"), Color("c9a77c")],
	"Snacks": [Color("f2c94c"), Color("e23b2a"), Color("2fa84f"), Color("7b3fbf")],
	"Personal care": [Color("8fd3ff"), Color("ff9cc2"), Color("ffffff")],
	"Condiments": [Color("5a2a16"), Color("d8352f"), Color("e8d27a")],
	"Frozen": [Color("bfe3f2"), Color("3a7bd5"), Color("ffffff")],
	"Sweets": [Color("ff7aa8"), Color("ffd166"), Color("7b3fbf")],
}


## The town's sari-sari building, its collision shapes and the grass on the lot the store grows into
## (TownBuilder). Hidden and switched off once a grown store stands.
func set_town_parts(shell: Node3D, shapes: Array, lot_grass: Node3D) -> void:
	_shell = shell
	_shell_shapes = shapes
	_lot_grass = lot_grass
	_apply_town_parts()


func _apply_town_parts() -> void:
	var grown := StoreNav.active()
	if _shell and is_instance_valid(_shell):
		_shell.visible = not grown
	for cs in _shell_shapes:
		if is_instance_valid(cs):
			(cs as CollisionShape3D).disabled = grown   # now, not deferred: the navmesh rebake parses this frame
	if _lot_grass and is_instance_valid(_lot_grass):
		_lot_grass.visible = not grown


## Dale and up: a new, bigger building from StoreLayout replaces the sari-sari store (whose voxel shell is
## hidden): paved lot, walls with serving windows and a side door, gondola aisles by category with signs,
## wall shelves, a long counter, a bodega behind a partition, lights. Rebuilt whenever the tier changes.
func _build_grown(t: int, info: Dictionary) -> void:
	var L := StoreLayout.build(t)
	StoreNav.use_layout(L)
	if _t1 and is_instance_valid(_t1):
		_t1.queue_free()
	_t1 = null
	_cur = _decor
	for b in _grown_bodies:
		if is_instance_valid(b):
			b.queue_free()
	_grown_bodies.clear()
	_closed_nodes.clear()
	_wing_racks.clear()
	_wing_shown.clear()
	_doors.clear()
	_slot_nodes.clear()
	_slot_counts.clear()
	_box_nodes.clear()
	_box_counts.clear()
	_crate_labels.clear()
	_tag_nodes.clear()
	_fridge_hinge = null
	_fridge_target = null
	_fridge_open = false
	_tray_sig = "~"
	_grown_ground(L, t)
	_grown_shell(L, info, t)
	_grown_counter(L)
	_slots = _grown_slots(L)
	for pid in _marks:   # the shelves moved: markers rebuild at the new spots
		(_marks[pid] as Node3D).queue_free()
	_marks.clear()
	_grown_shelves(L, info)
	for pid in Catalog.for_tier(t):
		_build_slot(pid)
	_grown_bodega(L)
	_grown_lights(L)
	_place_shutter()
	_apply_town_parts()
	layout_changed.emit()


## A grown store's collider. It goes under the town's Blockers so the creatures' navmesh sees it.
func _gsolid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "StoreGrown"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var host: Node = get_parent().get_node_or_null("Blockers") if get_parent() else null
	if host == null:
		host = _decor
	host.add_child(body)
	body.global_position = global_transform * pos
	_grown_bodies.append(body)


## A paved lot (the whole plot the store can grow into, plus a sidewalk in front) and the store's tiles.
func _grown_ground(L: Dictionary, t: int) -> void:
	var lot := StoreLayout.MAX_RECT
	var apron := Rect2(lot.position.x - 0.9, lot.position.y - 0.9, lot.size.x + 1.8, lot.size.y + 0.9 + 1.6)
	_tiles(Vector3(apron.get_center().x, 0.012, apron.get_center().y), apron.size, Color("bdb8ae"), Color("b3aea4"), 1.0)
	var r: Rect2 = L.rect
	var cols := [[Color("a39d92"), Color("978f84")], [Color("f2f2ee"), Color("dcdcd6")], [Color("f6f6f2"), Color("e2e2dc")],
		[Color("e8eef6"), Color("d4dce8")]]
	var fc: Array = cols[clampi(t - 2, 0, cols.size() - 1)]
	_tiles(Vector3(r.get_center().x, 0.03, r.get_center().y), r.size, fc[0], fc[1], 0.5 if t == 2 else 0.4)
	# The plaza: paving the store's width (plus a margin) from its front wall to the road, with a curb, so the
	# walk up to the windows and the lines in front of them sit on one clean surface whatever the tier.
	var pz := StoreLayout.PLAZA
	var px0 := maxf(pz.position.x, r.position.x - 1.2)
	var px1 := minf(pz.end.x, r.end.x + 1.2)
	var plaza := Rect2(px0, pz.position.y, px1 - px0, pz.size.y)
	_tiles(Vector3(plaza.get_center().x, 0.02, plaza.get_center().y), plaza.size, Color("cfcac0"), Color("c3beb3"), 0.8)
	_panel(Vector3(plaza.get_center().x, 0.06, plaza.end.y), Vector3(plaza.size.x, 0.12, 0.18), Color("9e998f"))   # curb
	for bx in [plaza.position.x + 0.3, plaza.end.x - 0.3]:   # bollards at the plaza's front corners
		_panel(Vector3(bx, 0.35, plaza.end.y - 0.3), Vector3(0.16, 0.7, 0.16), Color("f2c94c"))
	# The side walk: from the side door (right wall, front aisle) round to the plaza.
	var d1 := float(L.counter_back) - StoreLayout.FRONT_AISLE + 0.15
	_tiles(Vector3(r.end.x + 0.6, 0.025, (d1 + plaza.position.y) * 0.5), Vector2(1.2, plaza.position.y - d1), Color("cfcac0"), Color("c3beb3"), 0.6)


## Walls (serving windows in the front, a side door on the right), ceiling, roof, the brand sign.
func _grown_shell(L: Dictionary, info: Dictionary, t: int) -> void:
	var r: Rect2 = L.rect
	var xl := r.position.x
	var xr := r.end.x
	var back := r.position.y
	var fz := StoreLayout.FRONT_Z
	var h := GROWN_H
	var wt := StoreLayout.WALL
	var wall: Color = WALL_COLOR.get(t, Color("efe9dd"))
	var cx := r.get_center().x
	var cz := r.get_center().y
	_gwall(Vector3(cx, h * 0.5, back + wt * 0.5), Vector3(r.size.x, h, wt), wall)        # back
	_gwall(Vector3(xl + wt * 0.5, h * 0.5, cz), Vector3(wt, h, r.size.y), wall)          # left
	# Right wall, with the side door onto the front aisle (staff and players; night exit).
	var d0 := float(L.counter_back) - 0.15
	var d1 := float(L.counter_back) - StoreLayout.FRONT_AISLE + 0.15
	_gwall(Vector3(xr - wt * 0.5, h * 0.5, (fz + d0) * 0.5), Vector3(wt, h, fz - d0), wall)
	_gwall(Vector3(xr - wt * 0.5, h * 0.5, (d1 + back) * 0.5), Vector3(wt, h, d1 - back), wall)
	_panel(Vector3(xr - wt * 0.5, (2.4 + h) * 0.5, (d0 + d1) * 0.5), Vector3(wt, h - 2.4, d0 - d1), wall)
	for z in [d0, d1]:
		_panel(Vector3(xr + 0.02, 1.2, z), Vector3(0.08, 2.4, 0.1), Color("6b6f78"))
	# Front wall: a serving window per StoreLayout window (the main one serves; the rest are shuttered
	# until the store hires a tindera for each).
	var wins: Array = (L.windows as Array).duplicate()
	wins.sort()
	_win_w = StoreLayout.window_w(int(L.tier))
	var x := xl
	for wxv in wins:
		var wx := float(wxv)
		var a := wx - _win_w * 0.5
		var b := wx + _win_w * 0.5
		if a - x > 0.01:
			_panel(Vector3((x + a) * 0.5, h * 0.5, fz - wt * 0.5), Vector3(a - x, h, wt), wall)
		_panel(Vector3(wx, 0.525, fz - wt * 0.5), Vector3(b - a, 1.05, wt), wall)
		_panel(Vector3(wx, (2.3 + h) * 0.5, fz - wt * 0.5), Vector3(b - a, h - 2.3, wt), wall)
		_panel(Vector3(wx, 2.33, fz + 0.03), Vector3(b - a + 0.16, 0.08, 0.1), Color("6b6f78"))
		_panel(Vector3(wx, 1.03, fz + 0.08), Vector3(b - a + 0.16, 0.06, 0.24), Color("6b6f78"))   # sill
		var wk := (L.windows as Array).find(wxv)
		if wk > 0:
			_closed_nodes[wk] = _closed_window(wx, fz)
		_window_number(wx, fz, wk + 1, info, t)
		x = b
	if xr - x > 0.01:
		_panel(Vector3((x + xr) * 0.5, h * 0.5, fz - wt * 0.5), Vector3(xr - x, h, wt), wall)
	_gsolid(Vector3(cx, h * 0.5, fz - wt * 0.5), Vector3(r.size.x, h, wt))   # players stay in, customers out
	# A brand stripe inside, the ceiling, the roof.
	_panel(Vector3(xl + wt + 0.005, 2.5, cz), Vector3(0.01, 0.14, r.size.y - 0.4), info.band)
	_panel(Vector3(cx, 2.5, back + wt + 0.005), Vector3(r.size.x - 0.4, 0.14, 0.01), info.band)
	_panel(Vector3(cx, h - 0.03, cz), Vector3(r.size.x - 0.4, 0.04, r.size.y - 0.4), Color("f4f2ec"))
	_panel(Vector3(cx, h + 0.1, cz), Vector3(r.size.x + 0.5, 0.2, r.size.y + 0.5), (info.board as Color).darkened(0.25))   # roof in the brand color
	# The sign over the windows.
	_grown_facade(L, info, t, wall)
	if t >= 3:   # a light-box pole sign at the front-right corner
		var px := xr + 0.7
		var pz := fz + 1.0
		_panel(Vector3(px, 2.6, pz), Vector3(0.16, 5.2, 0.16), Color("8a8f98"))
		_panel(Vector3(px, 5.1, pz), Vector3(1.6, 1.0, 0.36), info.board, true)   # the light box in the brand color
		_panel(Vector3(px, 4.7, pz), Vector3(1.62, 0.16, 0.38), info.band, true)
		for face in [-1.0, 1.0]:
			var pl := Label3D.new()
			pl.text = str(info.name).to_upper()
			pl.font_size = 72
			pl.outline_size = 8
			pl.pixel_size = 0.006
			_fit_label(pl, 1.6)   # the light box is 1.6 m wide
			pl.modulate = info.text
			pl.position = Vector3(px, 5.25, pz + face * 0.19)
			pl.rotation.y = 0.0 if face > 0 else PI
			_decor.add_child(pl)
	if t >= 4:   # shopping carts by the front-right corner
		for i in 3:
			_cart(Vector3(xr - 0.45, 0, fz + 0.7 + i * 0.34))
	if t >= 5:   # a tall supermarket facade above the roof
		_panel(Vector3(cx, h + 1.15, fz + 0.12), Vector3(r.size.x, 2.1, 0.2), info.board)
		_panel(Vector3(cx, h + 2.25, fz + 0.12), Vector3(r.size.x + 0.2, 0.14, 0.26), info.band)
		var big := Label3D.new()
		big.text = "SN SAVE NO"
		big.font_size = 160
		big.outline_size = 14
		big.pixel_size = 0.009
		_fit_label(big, r.size.x)   # the tall facade is as wide as the store
		big.modulate = info.text
		big.position = Vector3(cx, h + 1.25, fz + 0.29)   # in front of the pilasters, or they cross the letters
		_decor.add_child(big)


## Shrinks a sign label until its text fits `max_w` meters (never grows it past the pixel_size it was given), so a
## long brand name cannot spill off its light box or board. Measures with the label's own font, else the project
## theme's default font (the game's Fredoka, set in project settings), else the engine fallback; the 0.86 margin
## also covers the outline.
func _fit_label(l: Label3D, max_w: float) -> void:
	var f: Font = l.font
	if f == null:
		var th := ThemeDB.get_project_theme()
		f = th.default_font if th != null and th.has_default_font() else ThemeDB.fallback_font
	var px := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	if px > 0.0:
		l.pixel_size = minf(l.pixel_size, max_w * 0.86 / px)


## The numbered sign of a checkout window, as in the real discount stores: a square in the brand's strong color
## with a big white number, on the wall just above the canopy over that window (it stays when the window is shut,
## so a closed window still has its number). A white border keeps it readable on a wall of the same color (PureG).
func _window_number(wx: float, fz: float, n: int, info: Dictionary, t: int) -> void:
	var brand: Color = info.board if t < 4 else info.band
	_clutter = true
	_panel(Vector3(wx, 3.12, fz + 0.045), Vector3(0.84, 0.84, 0.05), Color("ffffff"))
	_panel(Vector3(wx, 3.12, fz + 0.075), Vector3(0.72, 0.72, 0.03), brand)
	_clutter = false
	var l := Label3D.new()
	l.text = str(n)
	l.font_size = 160
	l.outline_size = 10
	l.pixel_size = 0.0045
	_fit_label(l, 0.5)
	l.modulate = Color("ffffff")
	l.position = Vector3(wx, 3.12, fz + 0.1)
	_decor.add_child(l)


## Each grown store's own wall color: Dale and Osev clean white (the brand on the fascia), PureG painted green,
## SN Save No white under its yellow facade.
const WALL_COLOR := {2: Color("f4f3f1"), 3: Color("f6f5f0"), 4: Color("4fb544"), 5: Color("f3f3ef")}
## The checkout counter's body per tier (a steel top on all): Dale pink, Osev white, PureG green, SN Save No navy.
const COUNTER_COLOR := {2: Color("d93a92"), 3: Color("ecebe8"), 4: Color("2f8f3a"), 5: Color("26348f")}


## The architecture around the box: a dark plinth, corner pilasters, a parapet hiding the flat roof (taller
## in front, carrying the sign), one canopy along the whole front with a fascia and downlights (it shades
## every window and the lines), a brand stripe round the sides and back, rooftop units, and each brand's own
## touch: Dale a ribbed parapet, Osev a striped fascia and a 24-hour sign, PureG a brick base and planters,
## SN Save No pilasters along its tall facade. Visual only (the walls' colliders are unchanged).
func _grown_facade(L: Dictionary, info: Dictionary, t: int, wall: Color) -> void:
	var r: Rect2 = L.rect
	var xl := r.position.x
	var xr := r.end.x
	var back := r.position.y
	var fz := StoreLayout.FRONT_Z
	var h := GROWN_H
	var cx := r.get_center().x
	var cz := r.get_center().y
	var w := r.size.x
	var d := r.size.y
	var brand: Color = info.board if t < 4 else info.band   # the brand's strong color (PureG green, SN navy)
	var dark := brand.darkened(0.35)
	var top := h + 0.2   # the roof's top
	# Plinth (a brick base for PureG, up to the window sills).
	var ph := 0.38
	var pc := Color("1d5e27") if t == 4 else Color("4a5262")
	_panel(Vector3(cx, ph * 0.5, fz + 0.04), Vector3(w + 0.1, ph, 0.1), pc)
	_panel(Vector3(cx, ph * 0.5, back - 0.04), Vector3(w + 0.1, ph, 0.1), pc)
	_panel(Vector3(xl - 0.04, ph * 0.5, cz), Vector3(0.1, ph, d + 0.1), pc)
	_panel(Vector3(xr + 0.04, ph * 0.5, cz), Vector3(0.1, ph, d + 0.1), pc)
	# Parapet: low on the sides and back, tall in front (the sign lives there).
	var pt := 0.16
	var side_h := 0.55
	var front_h := 1.35 if t < 5 else 0.55
	_panel(Vector3(cx, top + side_h * 0.5, back + pt * 0.5), Vector3(w, side_h, pt), wall)
	_panel(Vector3(xl + pt * 0.5, top + side_h * 0.5, cz), Vector3(pt, side_h, d), wall)
	_panel(Vector3(xr - pt * 0.5, top + side_h * 0.5, cz), Vector3(pt, side_h, d), wall)
	_panel(Vector3(cx, top + front_h * 0.5 - 0.2, fz - pt * 0.5), Vector3(w, front_h + 0.4, pt), wall)
	var cap := wall.lightened(0.4)   # coping along the top
	_panel(Vector3(cx, top + side_h + 0.03, back + pt * 0.5), Vector3(w + 0.08, 0.06, pt + 0.08), cap)
	_panel(Vector3(xl + pt * 0.5, top + side_h + 0.03, cz), Vector3(pt + 0.08, 0.06, d + 0.08), cap)
	_panel(Vector3(xr - pt * 0.5, top + side_h + 0.03, cz), Vector3(pt + 0.08, 0.06, d + 0.08), cap)
	_panel(Vector3(cx, top + front_h + 0.03, fz - pt * 0.5), Vector3(w + 0.08, 0.06, pt + 0.08), cap)
	if t == 2:   # Dale: a ribbed (corrugated) parapet front
		var n := int(w / 0.5)
		for i in n:
			_panel(Vector3(xl + 0.25 + i * 0.5, top + front_h * 0.5, fz + 0.03), Vector3(0.12, front_h - 0.1, 0.04), wall.darkened(0.08))
	# Corner pilasters, full height, in the brand's strong color.
	var ptop := top + front_h + 0.1
	for c in [Vector2(xl, fz), Vector2(xr, fz)]:
		_panel(Vector3(c.x, ptop * 0.5, c.y + 0.05), Vector3(0.42, ptop, 0.32), dark)
	for c in [Vector2(xl, back), Vector2(xr, back)]:
		_panel(Vector3(c.x, (top + side_h + 0.1) * 0.5, c.y), Vector3(0.38, top + side_h + 0.1, 0.38), dark)
	if t == 5:   # SN Save No: pilasters marching along the tall facade
		for i in range(1, 6):
			var px := xl + w * i / 6.0
			_panel(Vector3(px, h + 1.15, fz + 0.24), Vector3(0.22, 2.1, 0.06), info.band)
	# The sign board on the front parapet (SN Save No's is on its tall facade, its tagline on the fascia).
	if t < 5:
		var sw := minf(w * 0.78, 12.0)
		_panel(Vector3(cx, top + front_h * 0.5, fz + 0.08), Vector3(sw, front_h - 0.25, 0.08), info.board)
		_panel(Vector3(cx, top + 0.12, fz + 0.1), Vector3(sw, 0.1, 0.1), info.band)
		var l := Label3D.new()
		l.text = info.sign
		l.font_size = 96
		l.outline_size = 12
		l.pixel_size = 0.0085
		_fit_label(l, sw)
		l.modulate = info.text
		l.position = Vector3(cx, top + front_h * 0.5 + 0.02, fz + 0.14)
		_decor.add_child(l)
	# One canopy along the whole front: slab, fascia, downlights, tie rods to the wall.
	var cy := 2.62
	var cd := 1.5
	_panel(Vector3(cx, cy, fz + cd * 0.5), Vector3(w + 0.3, 0.1, cd), Color("e9e6df"))
	_panel(Vector3(cx, cy - 0.02, fz + cd), Vector3(w + 0.34, 0.34, 0.08), brand)
	if t == 3:   # Osev: white and yellow stripes on the red fascia
		var stripes := [Color("ffffff"), Color("ffd23b"), Color("ffffff")]
		for k in 3:
			_panel(Vector3(cx, cy - 0.12 + k * 0.1, fz + cd + 0.045), Vector3(w + 0.34, 0.05, 0.01), stripes[k])
	else:
		_panel(Vector3(cx, cy - 0.15, fz + cd + 0.045), Vector3(w + 0.34, 0.05, 0.01), info.band)
	if t == 5:
		var tag := Label3D.new()
		tag.text = "supermarket  ·  open daily"
		tag.font_size = 56
		tag.outline_size = 8
		tag.pixel_size = 0.0055
		tag.modulate = Color("f4f4f4")
		tag.position = Vector3(cx, cy - 0.02, fz + cd + 0.06)
		_decor.add_child(tag)
	var nl := maxi(2, int(w / 1.6))
	for i in nl:   # warm downlights under the canopy
		_panel(Vector3(xl + w * (i + 0.5) / nl, cy - 0.055, fz + cd * 0.55), Vector3(0.22, 0.02, 0.22), Color("fff1cf"), true)
	var nr := maxi(1, int(w / 3.2))
	for i in nr + 1:   # tie rods up to the parapet
		var tx := xl + 0.4 + (w - 0.8) * i / float(nr)
		var rod := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.04, 0.04, 1.75)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color("3a3f4b")
		rb.material = rm
		rod.mesh = rb
		rod.position = Vector3(tx, cy + 0.45, fz + cd * 0.5)
		rod.rotation.x = atan2(0.9, cd)
		_decor.add_child(rod)
	if t == 3:   # Osev: a lit 24-hour sign under the canopy's right end
		var o := Label3D.new()
		o.text = "OPEN 24 HRS"
		o.font_size = 54
		o.outline_size = 8
		o.pixel_size = 0.006
		o.modulate = Color("ffd23b")
		o.position = Vector3(xr - 0.9, cy - 0.42, fz + cd + 0.02)
		_decor.add_child(o)
	if t == 3:   # Osev: red and white bunting strung over the canopy
		var nf := int(w / 0.3)
		_panel(Vector3(cx, cy + 0.45, fz + cd - 0.12), Vector3(w + 0.2, 0.015, 0.015), Color("e8e8e8"))
		for i in nf:
			_panel(Vector3(xl + 0.15 + i * 0.3, cy + 0.36, fz + cd - 0.12), Vector3(0.16, 0.17, 0.01),
				Color("d8231f") if i % 2 == 0 else Color("ffffff"))
	if t == 4:   # PureG: a red welcome banner on the fascia
		_panel(Vector3(cx, cy - 0.02, fz + cd + 0.06), Vector3(3.4, 0.3, 0.02), Color("d8231f"))
		var wb := Label3D.new()
		wb.text = "TULOY PO KAYO!"
		wb.font_size = 56
		wb.outline_size = 8
		wb.pixel_size = 0.0055
		wb.modulate = Color("ffe34d")
		wb.position = Vector3(cx, cy - 0.02, fz + cd + 0.08)
		_decor.add_child(wb)
	if t == 4:   # PureG: planters at the front corners
		for px in [xl + 0.42, xr - 0.42]:
			_panel(Vector3(px, 0.3, fz + 0.55), Vector3(0.5, 0.6, 0.5), Color("8a4a32"))
			_panel(Vector3(px, 0.72, fz + 0.55), Vector3(0.56, 0.34, 0.56), Color("4f9a43"))
	# A brand stripe round the sides and the back.
	_panel(Vector3(xl - 0.02, 2.95, cz), Vector3(0.04, 0.2, d - 0.4), info.band)
	_panel(Vector3(xr + 0.02, 2.95, cz), Vector3(0.04, 0.2, d - 0.4), info.band)
	_panel(Vector3(cx, 2.95, back - 0.02), Vector3(w - 0.4, 0.2, 0.04), info.band)
	# Rooftop: AC units with fans and a vent, clear of the tower pads.
	for k in 2:
		var ax := cx + (k - 0.5) * 2.4
		var az := cz - 0.6 * k
		_panel(Vector3(ax, top + 0.35, az), Vector3(1.1, 0.7, 0.8), Color("c9ccd2"))
		_panel(Vector3(ax, top + 0.71, az), Vector3(0.6, 0.02, 0.6), Color("3a3f4b"))
	_panel(Vector3(cx + 1.0, top + 0.5, cz + 1.6), Vector3(0.3, 1.0, 0.3), Color("8d949c"))
	# Downspouts at the back corners.
	for px in [xl + 0.3, xr - 0.3]:
		_panel(Vector3(px, top * 0.5, back - 0.08), Vector3(0.12, top, 0.12), Color("8d949c"))


func _gwall(pos: Vector3, size: Vector3, c: Color) -> void:
	_panel(pos, size, c)
	_gsolid(pos, size)


## A serving window not open yet: shuttered, with a "closed" sign both ways.
func _closed_window(wx: float, fz: float) -> Node3D:
	var box := Node3D.new()
	_decor.add_child(box)
	var keep := _decor
	_decor = box   # _panel builds into _decor
	_panel(Vector3(wx, 1.68, fz + 0.06), Vector3(_win_w + 0.1, 1.3, 0.05), Color("8d949c"))
	for k in 5:
		_panel(Vector3(wx, 1.15 + k * 0.26, fz + 0.09), Vector3(_win_w + 0.1, 0.03, 0.02), Color("6b7178"))
	_decor = keep   # (the shutter's boxes batch on `box`, which toggles as one node)
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "SARADO\nclosed"
		l.font_size = 40
		l.outline_size = 8
		l.pixel_size = 0.005
		l.modulate = Color("ff8a7a")
		l.position = Vector3(wx, 1.7, fz + (0.13 if side > 0 else -0.25))
		l.rotation.y = 0.0 if side > 0 else PI
		box.add_child(l)
	return box


## The long counter behind the front wall, with the tray, the window and the register at the main window.
func _grown_counter(L: Dictionary) -> void:
	var r: Rect2 = L.rect
	var x0 := r.position.x + StoreLayout.WALL
	var x1 := r.end.x - StoreLayout.WALL
	var cb := float(L.counter_back)
	var fz := StoreLayout.FRONT_Z
	var depth := fz - StoreLayout.WALL - cb
	var cz := cb + depth * 0.5
	_panel(Vector3((x0 + x1) * 0.5, 0.48, cz), Vector3(x1 - x0, 0.96, depth), COUNTER_COLOR.get(int(L.tier), Color("8a5a32")))
	_panel(Vector3((x0 + x1) * 0.5, 0.99, cz), Vector3(x1 - x0, 0.06, depth + 0.06), Color("c9ccd2"))
	_gsolid(Vector3((x0 + x1) * 0.5, 0.5, cz), Vector3(x1 - x0, 1.0, depth))
	var wx := float(L.windows[0])
	_win_trays.clear()
	_win_spots.clear()
	_win_open.clear()
	for k in (L.windows as Array).size():   # a tray and a window to click at every window (each player has one)
		var kx := float(L.windows[k])
		var tn := Node3D.new()
		tn.position = Vector3(kx - 0.35, 1.02, cz)
		_cur.add_child(tn)
		_win_trays[k] = tn
		# pid = the window number: a click on someone else's window is refused (WindowLines.owns).
		_target(Vector3(kx - 0.15, 1.08, cz), Vector3(minf(1.4, _win_w), 0.25, 0.5), "tray", str(k))
		_target(Vector3(kx, 1.65, fz - 0.1), Vector3(_win_w, 1.2, 0.3), "window", str(k))
		_win_spots[k] = Vector3(kx, 2.55, fz - 0.35)
		_win_open[k] = [kx, fz - StoreLayout.WALL * 0.5, _win_w, 1.05, 2.3]
	_tray_node = _win_trays[0]
	var reg := CharacterBuilder.register_model()
	reg.position = Vector3(wx + 1.15, 1.02, cz)
	reg.rotation.y = PI
	_cur.add_child(reg)
	_target(Vector3(wx + 1.15, 1.17, cz), Vector3(0.45, 0.35, 0.4), "register", "")


## Where each product sits: on the shelf face of its category (StoreLayout.product_slots).
func _grown_slots(L: Dictionary) -> Dictionary:
	return StoreLayout.product_slots(L, PRODUCT_CAT, Catalog.for_tier(int(L.tier)))

## The price strip along every shelf edge: the discount stores' yellow tags (Dale, Osev, PureG), and navy for
## SN Save No, whose shelves are near white so yellow would wash out.
const PRICE_STRIP := {2: Color("ffd23b"), 3: Color("ffd23b"), 4: Color("ffd23b"), 5: Color("26348f")}


## Gondolas and wall shelves (boards at 0.75, 1.5 and 2.23 m, a price strip per tier), display
## goods, and a sign over every aisle naming the categories on each side.
func _grown_shelves(L: Dictionary, info: Dictionary) -> void:
	var faces: Array = L.faces
	var last := faces.size() - 1
	var col: Color = {2: Color("8d939c"), 3: Color("e2e2e2"), 4: Color("cfd4dc"), 5: Color("f2f4f7")}.get(int(L.tier), Color("cfd4dc"))
	for i in faces.size():
		var f: Dictionary = faces[i]
		var two := i != 0 and i != last
		if two and (f.normal as Vector3).x > 0.0:
			continue   # each gondola once (its -x face comes first)
		_shelf_block(f.rect, two, f.normal, col, PRICE_STRIP.get(int(L.tier), Color("ffd23b")))
	_shelf_goods(L)
	var cats := StoreLayout.CATEGORIES.size()
	var g_front := float(L.counter_back) - StoreLayout.FRONT_AISLE
	for k in (L.aisles_x as Array).size():
		var ax := float(L.aisles_x[k])
		var left: String = StoreLayout.CATEGORIES[(2 * k) % cats]
		var right: String = StoreLayout.CATEGORIES[(2 * k + 1) % cats]
		var bw := minf(float(L.aisle) - 0.2, 1.9)
		var sp := Vector3(ax, 2.85, g_front - 0.4)
		_panel(sp, Vector3(bw, 0.78, 0.05), info.board)
		for dx in [-bw * 0.4, bw * 0.4]:
			_panel(Vector3(ax + dx, (3.24 + GROWN_H) * 0.5, sp.z), Vector3(0.03, GROWN_H - 3.24, 0.03), Color("8a8f98"))
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = "AISLE %d\n< %s\n%s >" % [k + 1, left, right] if side > 0 else "AISLE %d\n< %s\n%s >" % [k + 1, right, left]
			l.font_size = 30
			l.outline_size = 6
			l.pixel_size = 0.0035
			l.modulate = info.text
			l.position = sp + Vector3(0, 0, 0.035 * side)
			l.rotation.y = 0.0 if side > 0 else PI
			_decor.add_child(l)


func _shelf_block(rr: Rect2, two_sided: bool, normal: Vector3, col: Color, edge: Color) -> void:
	var c := Vector3(rr.get_center().x, 0, rr.get_center().y)
	var w := rr.size.x
	var ln := rr.size.y
	_panel(c + Vector3(0, 0.07, 0), Vector3(w, 0.14, ln), col.darkened(0.35))
	if two_sided:
		_panel(c + Vector3(0, 1.16, 0), Vector3(0.06, 2.32, ln), col.darkened(0.15))
	else:
		_panel(Vector3(c.x - normal.x * (w * 0.5 - 0.03), 1.16, c.z), Vector3(0.06, 2.32, ln), col.darkened(0.15))
	for y in [0.725, 1.475, 2.205]:
		_panel(c + Vector3(0, y, 0), Vector3(w, 0.05, ln), col)
		for sgn in ([-1.0, 1.0] if two_sided else [normal.x]):
			_clutter = true   # the price strip
			_panel(Vector3(c.x + float(sgn) * (w * 0.5 + 0.006), y - 0.03, c.z), Vector3(0.012, 0.07, ln), edge)
			_clutter = false
	for zz in [rr.position.y + 0.025, rr.end.y - 0.025]:
		_panel(Vector3(c.x, 1.16, zz), Vector3(w, 2.32, 0.05), col.darkened(0.25))
	_gsolid(c + Vector3(0, 1.16, 0), Vector3(w, 2.32, ln))


## Display-only goods (one multimesh, one draw call): the top board everywhere, and every board of the
## stretches no product uses yet, in the colors of the shelf's category.
func _shelf_goods(L: Dictionary) -> void:
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + int(L.tier)
	var used := {}
	for pid in _slots:
		var sl: Dictionary = _slots[pid]
		if sl.has("face_i"):
			used["%d:%d" % [int(sl.face_i), int(sl.seg)]] = true
	var faces: Array = L.faces
	for fi in faces.size():
		var f: Dictionary = faces[fi]
		var rr: Rect2 = f.rect
		var nrm: Vector3 = f.normal
		var face_x := rr.position.x + (rr.size.x if nrm.x > 0.0 else 0.0)
		var pal: Array = CAT_COLORS.get(StoreLayout.CATEGORIES[fi % StoreLayout.CATEGORIES.size()], [Color("d8432f")])
		for sg in int(floor((rr.size.y - 0.3) / SEG)):
			var z0 := rr.end.y - 0.2 - sg * SEG
			var boards := [2.23] if used.has("%d:%d" % [fi, sg]) else [0.75, 1.5, 2.23]
			for by in boards:
				if int(L.tier) <= 3 and float(by) > 2.0:   # Dale and Osev (hard discount): the stock in its own cartons
					for i in 2:
						var cs := Vector3(0.3, rng.randf_range(0.24, 0.3), 0.3)
						xf.append(Transform3D(Basis.from_scale(cs), Vector3(face_x - nrm.x * 0.18, float(by) + cs.y * 0.5, z0 - 0.25 - i * 0.62)))
						cols.append(Color("b9894e").darkened(rng.randf_range(0.0, 0.12)))
					continue
				for i in 4:
					var sz := Vector3(rng.randf_range(0.1, 0.16), rng.randf_range(0.14, 0.3), rng.randf_range(0.14, 0.22))
					var p := Vector3(face_x - nrm.x * 0.17, float(by) + sz.y * 0.5, z0 - 0.17 - i * 0.34)
					xf.append(Transform3D(Basis.from_scale(sz), p))
					var c: Color = pal[rng.randi() % pal.size()]
					cols.append(c.darkened(rng.randf_range(0.0, 0.15)))
	_boxes_mm(xf, cols)


func _boxes_mm(xf: Array[Transform3D], cols: Array[Color]) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.75
	bm.material = mat
	mm.mesh = bm
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = _clutter_shadow()
	_decor.add_child(mi)


## The bodega: a partition with doors, a long rack on the back wall with each product's supplier boxes
## (click a box to carry one), spare cartons on the upper boards.
func _grown_bodega(L: Dictionary) -> void:
	var rack: Rect2 = L.rack
	var rz := rack.get_center().y
	var rx := rack.get_center().x
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("8a5a32")
	wood.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("5e3a20")
	for y in [0.05, 0.67, 1.29]:
		_rack_part(Vector3(rx, y, rz), Vector3(rack.size.x, 0.05, 0.48), wood)
	var px := rack.position.x + 0.03
	while px < rack.end.x:
		for dz in [-0.21, 0.21]:
			_rack_part(Vector3(px, 0.8, rz + dz), Vector3(0.06, 1.6, 0.06), dark)
		px += 1.2
	_gsolid(Vector3(rx, 0.8, rz), Vector3(rack.size.x, 1.6, rack.size.y))
	var goods := Catalog.for_tier(int(L.tier))
	var n := goods.size()
	var i := 0
	for pid in goods:
		var pos := Vector3(rx + (i - (n - 1) * 0.5) * 0.62, RACK_Y[0], rz)
		var slot := Node3D.new()
		slot.name = "Boxes_" + pid
		slot.position = pos
		_cur.add_child(slot)
		_box_nodes[pid] = slot
		_target(pos + Vector3(0, 0.2, 0.05), Vector3(0.48, 0.42, 0.46), "crate", pid)
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 18
		l.outline_size = 6
		l.pixel_size = 0.0035
		l.no_depth_test = true
		l.visibility_range_end = 7.0
		l.render_priority = 10
		l.position = pos + Vector3(0, 0.5, 0.18)
		_cur.add_child(l)
		_crate_labels[pid] = l
		i += 1
	# Spare cartons on the upper boards (one multimesh).
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var cx := rack.position.x + 0.3
	while cx < rack.end.x - 0.3:
		for by in [0.69, 1.31]:
			if rng.randf() < 0.8:
				var sz := Vector3(rng.randf_range(0.34, 0.46), rng.randf_range(0.22, 0.34), rng.randf_range(0.3, 0.4))
				xf.append(Transform3D(Basis.from_scale(sz), Vector3(cx, by + sz.y * 0.5, rz)))
				cols.append(Color("b88a55").darkened(rng.randf_range(0.0, 0.2)))
		cx += 0.5
	_boxes_mm(xf, cols)
	# Partition (with a door at every other aisle) and its signs.
	var part_z := float(L.partition_z)
	var wall := Color("e2dccf")
	for sr: Rect2 in L.solids:
		if absf(sr.size.y - StoreLayout.PARTITION) < 0.01 and absf(sr.position.y - (part_z - StoreLayout.PARTITION)) < 0.01:
			var c := Vector3(sr.get_center().x, 1.35, sr.get_center().y)
			_panel(c, Vector3(sr.size.x, 2.7, sr.size.y), wall)
			_gsolid(c, Vector3(sr.size.x, 2.7, sr.size.y))
	for dxv in L.doors:
		var dx := float(dxv)
		_panel(Vector3(dx, 2.5, part_z - 0.1), Vector3(StoreLayout.DOOR, 0.4, 0.2), wall)
		var sign := Label3D.new()
		sign.text = "BODEGA"
		sign.font_size = 30
		sign.outline_size = 6
		sign.pixel_size = 0.005
		sign.modulate = Color("ffd166")
		sign.position = Vector3(dx, 2.5, part_z + 0.02)
		_decor.add_child(sign)


## Light: three ceiling lights down the middle (no shadows: cheap) and a glowing tube over every aisle.
func _grown_lights(L: Dictionary) -> void:
	var r: Rect2 = L.rect
	var cx := r.get_center().x
	var fz_aisle := float(L.counter_back) - StoreLayout.FRONT_AISLE * 0.5
	var mid := float(L.counter_back) - StoreLayout.FRONT_AISLE - float(L.gondola_len) * 0.5
	var first := true
	var spots := [Vector3(cx, 3.2, fz_aisle), Vector3(cx, 3.2, mid), Vector3(cx, 3.0, float(L.partition_z) - 1.3)]
	# On Smooth and Medium only the budget's share of the lamps is built, spread over the floor, and each
	# kept lamp reaches a little further and shines a little brighter to cover for the missing ones.
	var keep := LightBudget.pick_spread(spots.size(), LightBudget.budget(GraphicsQuality.current()))
	var boost := float(spots.size()) / maxf(float(keep.size()), 1.0)
	for k in keep:
		var p: Vector3 = spots[k]
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color("fff1dc")
		l.omni_range = maxf(r.size.x, 8.0) * 0.75 * (1.0 + (boost - 1.0) * 0.3)
		l.light_energy = 1.25 * (1.0 + (boost - 1.0) * 0.4)
		_decor.add_child(l)
		if first:
			_bulb = l
			first = false
	# Flush fluorescent fixtures in rows over every aisle: a pale frame with two glowing tubes, one every 2 m.
	_clutter = true
	var gl := float(L.gondola_len)
	var rows := maxi(int(floor(gl / 2.0)), 1)
	for ax in L.aisles_x:
		var fw := minf(float(L.aisle) - 0.5, 0.7)
		for i in rows:
			var fzz := mid - gl * 0.5 + (i + 0.5) * gl / rows
			_panel(Vector3(float(ax), GROWN_H - 0.05, fzz), Vector3(fw, 0.03, 1.1), Color("dfe3e8"))
			for dx in [-fw * 0.22, fw * 0.22]:
				_panel(Vector3(float(ax) + dx, GROWN_H - 0.075, fzz), Vector3(0.09, 0.025, 1.0), Color("f4fbff"), true)
	_panel(Vector3(cx, GROWN_H - 0.08, fz_aisle), Vector3(r.size.x - 1.0, 0.05, 0.12), Color("f4fbff"), true)
	# Wall-mounted split air conditioners high on the left wall: a white case, a dark vent slit, a small lamp.
	var cz := r.get_center().y
	var acx := r.position.x + StoreLayout.WALL + 0.12
	for acz in ([cz] if int(L.tier) <= 2 else [cz - r.size.y * 0.22, cz + r.size.y * 0.22]):
		_panel(Vector3(acx, 3.05, acz), Vector3(0.24, 0.34, 1.0), Color("f5f6f7"))
		_panel(Vector3(acx + 0.121, 2.96, acz), Vector3(0.01, 0.05, 0.8), Color("30343a"))
		_panel(Vector3(acx + 0.121, 3.14, acz + 0.38), Vector3(0.01, 0.03, 0.03), Color("5bd36b"), true)
	_clutter = false


## A collider so players cannot walk through the annex.
func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	_decor.add_child(body)


## Dale and up: the sliding doors open when someone (the camera's player) comes close.
func _update_doors(delta: float) -> void:
	if _doors.is_empty():
		return
	var near := false
	var cam := get_viewport().get_camera_3d()
	if cam:
		var me := cam.global_position
		var world_parent := get_parent()
		var mp = world_parent.get("_me") if world_parent else null
		if mp is Node3D and is_instance_valid(mp):
			me = (mp as Node3D).global_position
		near = Vector2(me.x - 3.5, me.z + 3.4).length() < 2.6
	for d in _doors:
		var goal: float = float(d.get_meta("home_x")) + (float(d.get_meta("side")) * 0.8 if near else 0.0)
		d.position.x = lerpf(d.position.x, goal, 1.0 - exp(-8.0 * delta))


## Adds a colored box to the current parent (_decor, or a closed window's own node). It is not a node of its own:
## a grown store has hundreds of these, and as separate meshes with their own materials they cost hundreds of draw
## calls and material switches, which integrated graphics cannot take. The box is queued in a batch keyed by its
## parent and by glow, and _flush_panels() turns each batch into ONE MultiMeshInstance3D (one draw call, one
## shared material, the color per instance). Nothing looks the panels up by node, so none of them is needed alone;
## use _panel_node() for one that must move or toggle by itself.
func _panel(pos: Vector3, size: Vector3, c: Color, glow := false) -> void:
	var found := false
	for b in _panel_batches:
		if b.parent == _decor and b.glow == glow and b.clutter == _clutter:
			b.xf.append(Transform3D(Basis.from_scale(size), pos))
			b.cols.append(c)
			found = true
			break
	if not found:
		_panel_batches.append({"parent": _decor, "clutter": _clutter, "glow": glow, "xf": [Transform3D(Basis.from_scale(size), pos)], "cols": [c]})


## The shadow setting for small clutter inside the store (goods, cartons, price strips, ceiling fixtures, AC units,
## number signs): on Smooth and Medium they cast none (a shadow pass per small object is what integrated graphics
## cannot afford, and nothing so small shows its shadow); High and Ultra keep every shadow as before. Read once per
## build, since a quality change rebuilds the store with the next tier build.
func _clutter_shadow() -> GeometryInstance3D.ShadowCastingSetting:
	if GraphicsQuality.current() <= GraphicsQuality.MEDIUM:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Turns the shadow off (on Smooth and Medium) for a model's meshes: the goods on shelves, boxes and trays.
func _clutter_model(n: Node) -> void:
	if GraphicsQuality.current() > GraphicsQuality.MEDIUM:
		return
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One box that stays its own node (to move, toggle or free alone), built like the old _panel.
func _panel_node(pos: Vector3, size: Vector3, c: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	if glow:
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 2.5
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_decor.add_child(mi)
	return mi


## Turns every queued _panel() box into one MultiMeshInstance3D per (parent, glow). The batch is a child of the
## same parent, so freeing the parent on a rebuild frees it too. Glow batches multiply their emission by the
## instance color (white emission times the vertex color), so each tube glows in its own color like before.
func _flush_panels() -> void:
	if _panel_mesh == null:
		_panel_mesh = BoxMesh.new()   # a unit box: each instance scales it to its size
		_panel_mat = StandardMaterial3D.new()
		_panel_mat.vertex_color_use_as_albedo = true
		_panel_mat.vertex_color_is_srgb = true
		_panel_glow_mat = _panel_mat.duplicate() as StandardMaterial3D
		_panel_glow_mat.emission_enabled = true
		_panel_glow_mat.emission = Color.WHITE
		_panel_glow_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_panel_glow_mat.emission_energy_multiplier = 2.5
	for b in _panel_batches:
		var parent: Node = b.parent
		if not is_instance_valid(parent):
			continue
		var xf: Array = b.xf
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _panel_mesh
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, b.cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _panel_glow_mat if b.glow else _panel_mat
		if b.clutter:
			mmi.cast_shadow = _clutter_shadow()
		parent.add_child(mmi)
	_panel_batches.clear()


## A staff member's body in this tier's uniform: a copy of one template per role and tier (a person is 15-25 ms
## to build on a PC; a store upgrade re-dresses everyone at once).
static func _staff_body(who: String, tier: int) -> Node3D:
	return CharacterBuilder.build_kept(_staff_key(who, tier), StaffRules.look(who, tier))


static func _staff_key(who: String, tier: int) -> String:
	return "staff:%s:%d" % [who, clampi(tier, 1, 5)]   # StaffRules.uniform: tiers past 5 dress as 5


## Lines up `who`'s body in `tier` for the background worker.
static func _prebuild_staff(who: String, tier: int) -> void:
	CharacterBuilder.prebuild(_staff_key(who, tier), StaffRules.look(who, tier))


## Where the manager stands: by the shelves, watching the floor.
const MANAGER_SPOT := Vector3(-1.9, 0, -6.4)


func _make_staff(who: String) -> Node3D:
	var root := Node3D.new()
	var m := _staff_body(who, int(GameState.s.get("store_tier", 1)))
	m.scale = Vector3.ONE * 1.2
	root.add_child(m)
	var tag := Label3D.new()
	tag.text = StaffRules.position(who)   # the store calls them by their job
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 22
	tag.outline_size = 6
	tag.pixel_size = 0.005
	tag.position = Vector3(0, 2.5, 0)
	tag.modulate = Color("ffd166")
	root.add_child(tag)
	# Click target: the tindera switches who serves; the others say what they do.
	var target := StaticBody3D.new()
	target.collision_layer = INTERACT_LAYER
	target.collision_mask = 0
	target.set_meta("kind", "staff")
	target.set_meta("pid", who)
	var tcs := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(0.6, 1.9, 0.5)
	tcs.shape = tbs
	tcs.position = Vector3(0, 0.95, 0)
	target.add_child(tcs)
	root.add_child(target)
	root.position = staff_home(who)
	root.rotation.y = 0.0 if who != "restocker" else PI * 0.5
	if who == "manager":
		# A clipboard in her hands: she keeps the list of what to order.
		var board := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.26, 0.34, 0.03)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color("c49a62")
		cb.material = cm
		board.mesh = cb
		board.position = Vector3(0.0, 1.05, 0.32)
		board.rotation.x = -0.6
		root.add_child(board)
	if who.begins_with("tindera"):
		# A woven basket held in front, filled with what she picks, and her checklist above her head.
		var basket := Node3D.new()
		basket.name = "Basket"
		basket.position = Vector3(0.0, 0.85, 0.32)
		var bm := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.3, 0.12, 0.2)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("b0824a")
		bb.material = bmat
		bm.mesh = bb
		basket.add_child(bm)
		var items := Node3D.new()
		items.name = "Items"
		basket.add_child(items)
		basket.visible = false
		root.add_child(basket)
		var list := Label3D.new()
		list.name = "Checklist"
		list.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		list.font_size = 22
		list.outline_size = 6
		list.pixel_size = 0.0045
		list.modulate = Color("fff4d6")
		list.position = Vector3(0, 2.85, 0)
		list.no_depth_test = true
		list.visibility_range_end = 9.0
		list.visible = false
		root.add_child(list)
	else:
		# A cardboard box he carries in both arms from the bodega to the shelf.
		var box := MeshInstance3D.new()
		box.name = "Box"
		var cb := BoxMesh.new()
		cb.size = Vector3(0.34, 0.24, 0.26)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color("c49a62")
		cb.material = cm
		box.mesh = cb
		box.position = Vector3(0, 0.86, 0.42)  # held in both hands at chest height
		box.visible = false
		root.add_child(box)
	add_child(root)
	return root


const TINDERA_HOME := Vector3(1.9, 0, -5.4)
const TINDERA_WINDOW := Vector3(0.35, 0, -5.25)


## Where staff stand to reach a product's shelf in the store that stands now.
func _stand(pid: String) -> Vector3:
	var slot: Dictionary = _slots.get(pid, {})
	if slot.has("stand"):
		return slot.stand
	return shelf_stand(pid)


## Where the tindera stands to reach a product's shelf (a step out from the shelf face).
static func shelf_stand(pid: String) -> Vector3:
	var slot: Dictionary = SLOTS.get(pid, {})
	if slot.is_empty():
		return TINDERA_HOME
	var p: Vector3 = slot.pos + slot.dir * 0.6
	p.y = 0.0
	var face: float = slot.face
	return p + Vector3(sin(face), 0, cos(face)) * 0.75


## Staff walk the store's walkways (StoreNav), never through shelves. The tindera walks shelf by shelf with
## a basket and a floating checklist of the order (ticks as she picks), then to the window. The restocker
## walks to the bodega, comes back carrying a box to the low shelf, then returns to his spot.
func _update_staff(delta: float) -> void:
	var s: Dictionary = GameState.s
	var day: bool = s.get("phase", "") == "day"
	var t: Node3D = _staff.get("tindera")
	if t and WindowLines.window_of(s, "tindera") <= 0:   # helping at the main window
		_tindera_frame(t, StaffRules.tindera_goal(s) if day else "", s.get("tindera_job", {}), StoreRules.front(s),
			staff_home("tindera"), StoreNav.spot("window"), delta)
	for who in WindowLines.CASHIERS:
		var tk: Node3D = _staff.get(who)
		var k := WindowLines.window_of(s, who)
		if tk == null or (who == "tindera" and k <= 0):
			continue
		if k <= 0:   # no window free for her: she waits by the shelves
			_tindera_frame(tk, "", {}, {}, staff_home(who), staff_home(who), delta)
			continue
		var ln: Array = s.get("lines", {}).get(str(k), [])
		var fc: Dictionary = ln[0] if not ln.is_empty() else {}
		_tindera_frame(tk, WindowLines.goal(s, k) if day else "", fc.get("job", {}), fc, staff_home(who), window_spot(k), delta)
	for who in ["restocker", "restocker2"]:
		var rn: Node3D = _staff.get(who)
		if rn:
			_restocker_frame(rn, StaffRules.restocker_goal(s, "restock_job" if who == "restocker" else "restock_job2") if day \
				else {"goal": "", "carry": false}, staff_home(who), delta)
	var mg: Node3D = _staff.get("manager")
	if mg:
		_manager_walk(mg, day, delta)


## A tindera: to each shelf of her order (reaching up for every item), then to her window; home otherwise.
func _tindera_frame(t: Node3D, goal_id: String, job: Dictionary, c: Dictionary, home: Vector3, win: Vector3, delta: float) -> void:
	var goal := home
	if goal_id == "window":
		goal = win
	elif goal_id != "":
		goal = _stand(goal_id)
	var face := PI
	if goal_id != "" and goal_id != "window" and _slots.has(goal_id):
		face = float(_slots[goal_id].face) + PI
	_staff_walk(t, goal, face, delta, 2.2)
	_tindera_props(t, job, c)
	# Arms: one holds the basket; at a shelf she reaches up for the item.
	var at_shelf: bool = goal_id != "" and goal_id != "window" and t.position.distance_to(goal) < 0.1
	var reach := 0.0
	if at_shelf:
		reach = clampf(float(job.get("t", 0.0)) / StaffRules.PICK_SEC, 0.0, 1.0)
	_staff_arms(t, -1.65 * sin(reach * PI) - 0.25 if at_shelf else 0.0, -0.75 if not job.is_empty() else 0.0, delta)


## A restocker: to the bodega, back with a box in both hands to the shelf; home otherwise.
func _restocker_frame(r: Node3D, rg: Dictionary, home: Vector3, delta: float) -> void:
	var goal2: Vector3 = home
	var face2 := PI * 0.5
	if rg.goal == "bodega":
		goal2 = StoreNav.spot("bodega")
		face2 = PI
	elif rg.goal != "":
		goal2 = _stand(str(rg.goal))
		face2 = float(_slots[str(rg.goal)].face) + PI if _slots.has(str(rg.goal)) else PI
	_staff_walk(r, goal2, face2, delta, 2.0)
	var box := r.get_node_or_null("Box") as Node3D
	if box:
		box.visible = bool(rg.carry)
	# Both arms out under the box while he carries it; lifted to the shelf when he is there.
	var lift := -1.25 if bool(rg.carry) else 0.0
	if bool(rg.carry) and rg.goal != "bodega" and r.position.distance_to(goal2) < 0.1:
		lift = -1.25 - 0.35 * absf(sin(_t * 3.0))
		if box:
			box.position.y = 0.86 + 0.18 * absf(sin(_t * 3.0))
	elif box:
		box.position.y = 0.86
	_staff_arms(r, lift, lift, delta)


## The manager walks the floor: from spot to spot (the wing too, once it is open), stopping a few seconds at
## each with her clipboard up, checking the shelves.
const MANAGER_ROUND := ["front_mid", "left_mid", "gondola_front", "back_mid", "right_mid", "fridge_front"]


func _manager_walk(mg: Node3D, day: bool, delta: float) -> void:
	var wait: float = float(mg.get_meta("wait", 0.0)) - delta
	var goal: Vector3 = mg.get_meta("goal", StoreNav.spot("manager"))
	if not day:
		goal = StoreNav.spot("manager")
	elif mg.position.distance_to(goal) < 0.1:
		if wait <= 0.0:
			var spots: Array = StoreNav.wander_spots(StoreTiers.has_wing(GameState.s) and not StoreNav.active())
			goal = (spots[randi() % spots.size()] as Vector3) + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
			mg.set_meta("goal", goal)
			wait = randf_range(3.0, 6.0)
	mg.set_meta("wait", wait)
	_staff_walk(mg, goal, mg.rotation.y, delta, 1.4)
	if OS.get_cmdline_user_args().has("--log") and Engine.get_process_frames() % 180 == 0:
		print("MGR at %s goal %s" % [mg.position.snapped(Vector3.ONE * 0.1), goal.snapped(Vector3.ONE * 0.1)])
	var still := mg.position.distance_to(goal) < 0.1
	_staff_arms(mg, -0.9 if still else -0.5, -0.9 if still else -0.5, delta)   # clipboard up to read while she stands


## Arm poses (radians on the shoulder's x axis; negative = forward). Eased so they never snap.
func _staff_arms(n: Node3D, right: float, left: float, delta: float) -> void:
	if not n.has_meta("arms"):   # looked up once per person, not every frame
		var m0 := n.get_child(0) as Node3D
		n.set_meta("arms", [m0.get_node_or_null("Torso/ArmR"), m0.get_node_or_null("Torso/ArmL")])
	var arms: Array = n.get_meta("arms")
	var ar := arms[0] as Node3D
	var al := arms[1] as Node3D
	var k := 1.0 - exp(-10.0 * delta)
	if ar:
		ar.rotation.x = lerpf(ar.rotation.x, right, k)
	if al:
		al.rotation.x = lerpf(al.rotation.x, left, k)


## Walk `n` toward `goal` along the walkways; faces `face` once there.
func _staff_walk(n: Node3D, goal: Vector3, face: float, delta: float, speed: float) -> void:
	var model := n.get_child(0) as Node3D
	if not n.has_meta("legs"):   # the legs, looked up once per person
		n.set_meta("legs", [model.get_node("LegL"), model.get_node("LegR")])
	var legs: Array = n.get_meta("legs")
	if not n.has_meta("route_goal") or (n.get_meta("route_goal") as Vector3).distance_to(goal) > 0.05:
		n.set_meta("route_goal", goal)
		n.set_meta("route", StoreNav.path(n.position, goal))
		n.set_meta("route_i", 0)
	var route: PackedVector3Array = n.get_meta("route")
	var i: int = n.get_meta("route_i")
	# Skip the first walkway point when we are already past it toward the next.
	while i < route.size() - 1 and Vector2(route[i].x - n.position.x, route[i].z - n.position.z).length() < 0.12:
		i += 1
	n.set_meta("route_i", i)
	var to := route[mini(i, route.size() - 1)] - n.position
	to.y = 0.0
	if to.length() > 0.06:
		n.position += to.normalized() * minf(to.length(), speed * delta)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
		model.position.y = absf(sin(_t * 11.0)) * 0.05
		var ph := _t * 10.0
		(legs[0] as Node3D).rotation.x = sin(ph) * 0.55
		(legs[1] as Node3D).rotation.x = -sin(ph) * 0.55
	else:
		n.rotation.y = lerp_angle(n.rotation.y, face, 1.0 - exp(-8.0 * delta))
		model.position.y = lerp(model.position.y, 0.0, 0.2)
		(legs[0] as Node3D).rotation.x = 0.0
		(legs[1] as Node3D).rotation.x = 0.0


## The tindera's basket (items she has picked) and her checklist of the order.
func _tindera_props(t: Node3D, job: Dictionary, c: Dictionary) -> void:
	var s: Dictionary = GameState.s
	if not t.has_meta("props"):   # the basket and checklist, looked up once per tindera
		t.set_meta("props", [t.get_node_or_null("Basket"), t.get_node_or_null("Checklist")])
	var basket := (t.get_meta("props") as Array)[0] as Node3D
	var list := (t.get_meta("props") as Array)[1] as Label3D
	if basket == null or list == null:
		return
	var busy: bool = not job.is_empty() and s.get("phase", "") == "day"
	basket.visible = busy
	list.visible = busy
	if not busy:
		return
	var got: Dictionary = job.get("got", {})
	var n := 0
	for pid in got:
		n += int(got[pid])
	var items := basket.get_node("Items") as Node3D
	if items.get_child_count() != n:
		for old in items.get_children():
			old.queue_free()
		var k := 0
		for pid in got:
			for u in int(got[pid]):
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.07, 0.06, 0.07)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Catalog.info(pid).colors[0]
				bm.material = mat
				mi.mesh = bm
				mi.position = Vector3(-0.08 + (k % 3) * 0.08, 0.06 + (k / 3) * 0.06, 0)
				items.add_child(mi)
				k += 1
	var lines := ["ORDER"]
	if not c.is_empty():
		for pid in c.order:
			var want := int(c.order[pid])
			var have := int(got.get(pid, 0))
			lines.append(("✓ %d× %s" if have >= want else "· %d× %s  (%d/%d)") % ([want, Catalog.info(pid).name] if have >= want else [want, Catalog.info(pid).name, have, want]))
	var list_text := "\n".join(lines)
	if list.text != list_text:   # only on a real change (a Label3D re-lays out on every assignment)
		list.text = list_text


## Day: pets wander the store. Night/dawn/expedition: they follow the given player outside.
## Day: pets live in the store. Outside (night, forest): each pet stays with one of `owners` (PetLife).
func set_pet_mode(owners: Array) -> void:
	for p: PetActor in _pets.values():
		if p.mode == "posed":
			continue
		if not owners.is_empty():
			p.mode = "follow"
			p.follow_target = owners[PetLife.owner_index(p.pid, owners.size())]
		elif p.mode != "store" and p.mode != "posed":
			p.mode = "store"
			p.follow_target = null
			var spots := StoreNav.wander_spots(false)
			p.position = spots[randi() % spots.size()]


## Returns false when the pet is grumpy (too many pats too fast).
func pet_love(pid: String) -> bool:
	if _pets.has(pid):
		return (_pets[pid] as PetActor).love()
	return true


## Z outside: a ball flies from `from` in an arc and bounces at `to`; every pet outside that wants to
## runs after it (PetActor.fetch). Each peer runs this for its own pets (cosmetic). `thrower` gets it back.
var _ball: Node3D
signal pet_fetched(pid: String, thrower: Node3D)


func throw_ball(from: Vector3, to: Vector3, thrower: Node3D) -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12   # bigger than a real tennis ball, so it reads from the night camera
	sm.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d9ec4a")
	mat.emission_enabled = true
	mat.emission = Color("d9ec4a")
	mat.emission_energy_multiplier = 0.25
	sm.material = mat
	b.mesh = sm
	b.set_meta("held_by", "")
	get_tree().current_scene.add_child(b)
	b.global_position = from
	_ball = b
	var mid := (from + to) * 0.5 + Vector3(0, 1.6 + from.distance_to(to) * 0.12, 0)
	var rest := to + Vector3(0, 0.12, 0)   # resting on the ground (radius up)
	var tw := b.create_tween()
	tw.tween_method(func(t: float) -> void:
		if str(b.get_meta("held_by", "")) == "":
			b.global_position = from.lerp(mid, t).lerp(mid.lerp(rest, t), t), 0.0, 1.0, 0.8)
	tw.tween_method(func(t: float) -> void:
		if str(b.get_meta("held_by", "")) == "":
			b.global_position = to + Vector3(0, 0.12 + sin(t * PI) * 0.35, 0), 0.0, 1.0, 0.35)
	get_tree().create_timer(40.0).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.queue_free())
	for p: PetActor in _pets.values():
		if p.mode == "follow":
			p.fetch(b, to, thrower)


## The call key: every pet outside runs to `to`.
func call_pets(to: Vector3) -> int:
	var n := 0
	for p: PetActor in _pets.values():
		if p.mode == "follow":
			p.come(to)
			n += 1
	return n


## A trick asked for in the pet panel: the store's pet performs it.
func pet_trick(pid: String, t: String) -> void:
	if _pets.has(pid):
		(_pets[pid] as PetActor).do_trick(t)


func pets() -> Array:
	return _pets.values()


func toggle_fridge() -> void:
	set_fridge.rpc(not _fridge_open)


# ------------------------------------------------------------------ syncing visuals

func _refresh() -> void:
	var s := GameState.s
	if int(s.get("store_tier", 1)) != _tier_shown:
		_build_tier_decor(int(s.get("store_tier", 1)))
	if Catalog.town != _town_shown:
		_town_shown = Catalog.town
		for pid in _slot_counts:
			_slot_counts[pid] = -1
		_box_counts.clear()
		_wing_shown.clear()
		for pid in _wing_tags:
			if is_instance_valid(_wing_tags[pid]):
				(_wing_tags[pid] as Label3D).text = Catalog.info(pid).name
	var open := WindowLines.open(s)
	for k in _closed_nodes:
		if is_instance_valid(_closed_nodes[k]):
			(_closed_nodes[k] as Node3D).visible = not open.has(k) or WindowLines.is_shut(s, k)
	for pid in _slots:
		if not _slot_counts.has(pid):
			continue   # no slot built for it in this store
		var n := int(s.shelf.get(pid, 0))
		if n != _slot_counts[pid]:
			_fill_slot(pid, n)
		var unlocked: bool = Catalog.info(pid).unlock_day <= int(s.day) and Catalog.tier_of(pid) <= int(s.get("store_tier", 1))
		var boxes := int(ceil(float(int(s.bodega.get(pid, 0))) / Catalog.CRATE_UNITS))
		var shown := boxes if unlocked else 0
		if _box_counts.get(pid, -1) != shown:
			_box_counts[pid] = shown
			_fill_boxes(pid, shown)
		var crate_text: String = ("%s\n%d %s" % [Catalog.info(pid).name, boxes, "box" if boxes == 1 else "boxes"]) if unlocked else Catalog.info(pid).name
		if _crate_labels[pid].text != crate_text:
			_crate_labels[pid].text = crate_text
		_crate_labels[pid].modulate = Color("fff4d6") if unlocked else Color(1, 1, 1, 0.35)
		var tag := _tag_nodes.get(pid) as Label3D
		if tag and is_instance_valid(tag):
			var tag_text: String = ("%s  ₱%d" % [Catalog.info(pid).name, Catalog.info(pid).price]) if unlocked else ("%s — unlocks Day %d" % [Catalog.info(pid).name, Catalog.info(pid).unlock_day])
			if tag.text != tag_text:
				tag.text = tag_text
			tag.modulate = Color("fff4d6") if unlocked else Color("ffd166", 0.7)
	_sync_wing(s)
	var sig := str(s.tray) + str(s.get("trays", {}))
	if sig != _tray_sig:
		_tray_sig = sig
		var trays := {0: s.tray}
		for key in s.get("trays", {}):
			trays[int(key)] = s.trays[key]
		for w in trays:
			var node: Node3D = _tray_node if int(w) == 0 else _win_trays.get(int(w))
			if node == null or not is_instance_valid(node):
				continue
			for c in node.get_children():
				c.queue_free()
			var k := 0
			for pid in trays[w]:
				for u in int(trays[w][pid]):
					var m := Catalog.build_model(pid)
					m.position = Vector3((k % 6) * 0.13, 0, (k / 6) * 0.13)
					node.add_child(m)
					_clutter_model(m)
					k += 1
	_sync_customers(s)
	if int(s.get("store_tier", 1)) != _staff_tier:   # a new tier: everyone comes back in its uniform
		_staff_tier = int(s.get("store_tier", 1))
		for who in _staff:
			_staff[who].queue_free()
		_staff.clear()
		for who in StaffRules.ORDER:   # a hire in this tier is a copy, never a build
			_prebuild_staff(who, _staff_tier)
	for who in s.get("staff", {}):
		var on: bool = StaffRules.working(s, who)   # not on a day off, and the store has room for them
		if on and not _staff.has(who):
			_staff[who] = _make_staff(who)
			_prebuild_staff(who, _staff_tier + 1)   # the store's upgrade re-dresses everyone in one frame
		elif not on and _staff.has(who):
			_staff[who].queue_free()
			_staff.erase(who)
	for pid in s.get("pets", {}):
		if not _pets.has(pid):
			var p := PetActor.new()
			p.setup(pid)
			add_child(p)
			_pets[pid] = p
			p.fetched.connect(func(id: String, who: Node3D) -> void: pet_fetched.emit(id, who))
			if OS.get_cmdline_user_args().has("--pets-pose"):  # test flag: park the dogs in front of the camera
				var spot := {"queenchie": Vector3(0.2, 1.02, -4.3), "dog": Vector3(1.05, 1.02, -4.3)}  # on the counter, face-level
				if spot.has(pid):
					p.position = spot[pid]
					p.rotation.y = PI + (0.35 if pid == "queenchie" else -0.35)  # facing the camera inside
					p.set_physics_process(false)
					p.mode = "posed"


func _fill_slot(pid: String, n: int) -> void:
	var holder: Node3D = _slot_nodes[pid]
	var old: int = _slot_counts[pid]
	_slot_counts[pid] = n
	for c in holder.get_children():
		c.queue_free()
	var slot: Dictionary = _slots[pid]
	var rows: Array = slot.get("rows", [])
	var show := mini(n, rows.size() * 4) if not rows.is_empty() else mini(n, Catalog.SHELF_MAX)   # sari-sari: the rest sits on the wing racks
	for i in show:
		var m := Catalog.build_model(pid)
		if not rows.is_empty():
			m.position = slot.dir * (0.1 + (i % 4) * 0.34) + (rows[i / 4] as Vector3)
		else:
			m.position = slot.dir * (0.1 + (i % 4) * 0.34) + Vector3(0, 0, 0) + (Vector3(0, 0, 0.1) if slot.dir.x != 0.0 else Vector3(0.1, 0, 0)) * (i / 4) * -1.0
		m.rotation.y = slot.face
		holder.add_child(m)
		_clutter_model(m)
		if old >= 0 and i >= old:
			m.scale = Vector3.ONE * 0.2
			m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ customers

func _sync_customers(s: Dictionary) -> void:
	var alive := {}
	var entries: Array = []   # [customer, window, place in its line]
	for i in s.queue.size():
		entries.append([s.queue[i], 0, i])
	for key in s.get("lines", {}):
		var ln: Array = s.lines[key]
		for i in ln.size():
			entries.append([ln[i], int(key), i])
	var talking := WindowLines.talk_window(s, Net.my_id())
	for e in entries:
		var c: Dictionary = e[0]
		var win: int = e[1]
		var i: int = e[2]
		alive[c.id] = true
		var node: Node3D = _customers.get(c.id)
		if node == null:
			node = _make_customer(c)
			_customers[c.id] = node
		var goal: Vector3 = queue_at(i, win)
		node.set_meta("win", win)
		if c.get("disguised", false):
			goal += Vector3(0, 0, 0.55)  # stands back: never pushes its face through the window or shutter
		node.set_meta("goal", goal)
		node.set_meta("front", i == 0)   # at every window: front_ready() also opens a partner's order card
		_mark_lucky(node, EventRules.is_lucky(s, c))
		var bubble := node.get_node("Bubble") as Label3D
		var mood := float(c.patience) / float(c.max_patience)
		var suki: bool = c.get("suki", false)
		if bubble.text != "":
			bubble.text = ""  # speech shows as a subtitle with a babble voice (Subtitles, Sfx.babble)
		if i == 0 and win == talking:
			var aswang: bool = c.get("disguised", false)
			var line := CustomerTalk.line("order", int(c.seed), suki, Catalog.town) if c.state == "waiting" else CustomerTalk.line(str(c.pay), int(c.seed), suki, Catalog.town)
			if aswang:
				line = CustomerTalk.line("aswang", int(c.seed) + int(_t / 6.0))
			# Only once they stand at the window (not while walking up).
			if front_ready(int(c.id)):
				_speak(node, str(c.name), line, int(c.seed), aswang, "")
		var bar := node.get_node("Patience") as Label3D
		var filled := clampi(int(round(mood * 6.0)), 0, 6)
		var bar_text := "■".repeat(filled) + "□".repeat(6 - filled)
		if bar.text != bar_text:
			bar.text = bar_text
		bar.modulate = Color("7ee081").lerp(Color("ff5a5a"), 1.0 - mood)
	for id in _customers.keys():
		if not alive.has(id):
			var node: Node3D = _customers[id]
			_customers.erase(id)
			node.set_meta("goal", ROAD_OUT if node.global_position.x >= 0.0 else ROAD_IN)
			node.set_meta("front", false)
			_mark_lucky(node, false)
			var happy = s.get("gone", {}).get(int(id), null)
			var b := node.get_node("Bubble") as Label3D
			b.text = ""
			if happy != null:
				var kind := "thanks" if happy else "angry"
				var last_sorry := str(s.get("last_sorry", ""))
				if last_sorry != "" and int(s.get("last_sorry_id", -1)) == int(id):
					kind = last_sorry
				var bye := CustomerTalk.line(kind, int(node.get_meta("seed", 0)), node.get_meta("suki", false) and kind == "thanks", Catalog.town)
				if int(node.get_meta("win", 0)) == talking:
					_speak(node, str(node.get_meta("cname", "")), bye, int(node.get_meta("seed", 0)), false, "" if happy else "angry")
			(node.get_node("Patience") as Label3D).text = ""
			_leaving.append(node)


## A gold star bobbing by the lucky customer's head, so the player finds them without reading the lines. Beside it, not
## above: at the window the top of their head is already under the screen's top bar.
func _mark_lucky(node: Node3D, on: bool) -> void:
	var star := node.get_node_or_null("Lucky")
	if on == (star != null):
		return
	if not on:
		star.name = "LuckyGone"   # the freed node lingers a frame: its name must not read as a live marker
		star.queue_free()
		return
	var l := Label3D.new()
	l.name = "Lucky"
	l.text = "★"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 84
	l.outline_size = 18
	l.pixel_size = 0.0009
	l.fixed_size = true
	l.no_depth_test = true   # never hidden by the awning or the shutter
	l.modulate = Color("ffd166")
	l.outline_modulate = Color("7a4a00")
	l.position = Vector3(0.6, 1.75, 0)
	node.add_child(l)
	var bob := l.create_tween().set_loops()
	bob.tween_property(l, "offset:y", 14.0, 0.45).set_trans(Tween.TRANS_SINE)
	bob.tween_property(l, "offset:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


## A customer says `line` (once per new line): a subtitle plus their babble voice from where they stand.
func _speak(node: Node3D, who: String, line: String, seed_value: int, aswang: bool, mood: String) -> void:
	if line == "" or node.get_meta("said", "") == line:
		return
	node.set_meta("said", line)
	get_tree().call_group("subtitles", "say", who, line, aswang, mood)
	var voice: String = node.get_meta("voice", "")
	var sfx := get_tree().root.get_node_or_null("Sfx")
	if sfx and node.is_inside_tree():
		sfx.babble(line, seed_value, aswang, node.global_position + Vector3(0, 1.6, 0), voice)
	node.set_meta("talk_start", _t)
	node.set_meta("talk_plan", Babble.plan(line, seed_value, aswang))


## The mouth opens on each babble syllable while a customer talks.
func _animate_mouth(n: Node3D) -> void:
	if not n.has_meta("talk_plan"):
		return
	var mouth := n.get_node_or_null("Model/Torso/Head/Mouth") as Node3D
	if mouth == null:
		return
	var tt := _t - float(n.get_meta("talk_start", -99.0))
	var open := 0.0
	for syl in n.get_meta("talk_plan"):
		var a := tt - float(syl.t)
		if a >= 0.0 and a <= float(syl.len):
			open = sin(a / float(syl.len) * PI)
			break
	mouth.visible = open > 0.05
	mouth.scale.y = 0.3 + open * 1.2


func _make_customer(c: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = ROAD_IN if int(c.seed) % 2 == 0 else ROAD_OUT
	var look := CharacterBuilder.random_look(int(c.seed))
	# The person behind the name: sex and age decide hair, clothes, size and gait.
	var who := CustomerTalk.person(str(c.name), int(c.seed))
	var r := RandomNumberGenerator.new()
	r.seed = int(c.seed) + 7
	if who[0] == "m":
		look.long_hair = false
		look.skirt = false
	else:
		look.long_hair = r.randf() < 0.8
		look.skirt = r.randf() < 0.5
	if who[1] == "elder":
		look.hair = [Color("c9c6c0"), Color("e4e1dc"), Color("9a9893")][r.randi() % 3]
	var disguised: bool = c.get("disguised", false)
	if disguised:
		# Looks like a normal neighbor at first glance, but something is off: a little too pale (still a human
		# tone, never green), dark-red eyes with a faint glint, bruised shadows under the eyes, dusty dark
		# clothes. It twitches, tilts its head and stands too still (see the customer animation).
		look.skin = Color(look.skin).lerp(Color("efe3da"), 0.45)
		look.eyes = Color("9e1b1b")
		look.blush = Color("7a5566")
		look.shirt = look.shirt.darkened(0.35).lerp(Color("3a3340"), 0.3)
	look.no_gun = true
	# The body is meshed on ModelTemplates' worker (11-14 ms on a PC and several times that on a phone: a
	# stutter at every arrival). The customer waits unseen at the road's end until _dress() puts it on, a few
	# frames later; one who leaves before that just goes, unseen.
	var body := "customer:%d" % int(c.id)
	root.set_meta("body", body)
	root.set_meta("age", who[1])
	root.visible = false
	ModelTemplates.order(body, CharacterBuilder.build_look.bind(look))
	root.tree_exiting.connect(func() -> void:
		if root.has_meta("body"):
			ModelTemplates.forget(body))
	root.set_meta("speed", {"kid": 2.6, "elder": 1.5}.get(who[1], 2.2))
	root.set_meta("voice", CustomerTalk.voice_of(str(c.name), int(c.seed)))
	root.set_meta("disguised", disguised)
	if disguised:
		var glow := OmniLight3D.new()
		glow.light_color = Color("ff2a2a")
		glow.light_energy = 0.25  # a glint in the eyes, not a lamp
		glow.omni_range = 0.6
		glow.position = Vector3(0, 1.95, 0.35)
		root.add_child(glow)
	var bubble := Label3D.new()
	bubble.name = "Bubble"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 36
	bubble.outline_size = 10
	bubble.pixel_size = 0.0011
	bubble.fixed_size = true  # same on-screen size near the window or far away
	bubble.position = Vector3(0, 2.35, 0)
	bubble.modulate = Color("fff4d6")
	root.add_child(bubble)
	var bar := Label3D.new()
	bar.name = "Patience"
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.font_size = 26
	bar.outline_size = 6
	bar.pixel_size = 0.0009
	bar.fixed_size = true
	bar.position = Vector3(0, 2.15, 0)
	root.add_child(bar)
	root.set_meta("seed", int(c.seed))
	root.set_meta("cname", str(c.name))
	root.set_meta("suki", c.get("suki", false))
	var name_tag := Label3D.new()
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.text = ("♥ Suki  " + c.name) if c.get("suki", false) else c.name
	name_tag.font_size = 30
	name_tag.outline_size = 6
	name_tag.pixel_size = 0.0009
	name_tag.fixed_size = true
	name_tag.position = Vector3(0, 2.55, 0)
	name_tag.modulate = Color("ffd166")
	root.add_child(name_tag)
	add_child(root)
	return root


func _update_customers(delta: float) -> void:
	for id in _customers:
		var node: Node3D = _customers[id]
		if not _dress(node):
			continue   # still at the road's end, unseen, until the worker has built the body
		var there := _walk(node, delta)
		if there and node.get_meta("front", false) and not node.has_meta("arrived"):
			node.set_meta("arrived", _t)
		_animate_mouth(node)
	for i in range(_leaving.size() - 1, -1, -1):
		var n := _leaving[i]
		if not _dress(n) or _walk(n, delta):   # (gone before the body was ready: nobody saw them)
			_leaving.remove_at(i)
			n.queue_free()
			continue
		_animate_mouth(n)


## Puts a customer's body on once ModelTemplates' worker has built it (see _make_customer). False while not.
func _dress(root: Node3D) -> bool:
	if not root.has_meta("body"):
		return true
	var model := ModelTemplates.take(str(root.get_meta("body"))) as Node3D
	if model == null:
		return false
	root.remove_meta("body")
	var age := str(root.get_meta("age"))
	model.name = "Model"
	model.scale = Vector3.ONE * {"kid": 0.78, "young": 1.1, "adult": 1.15, "elder": 1.07}.get(age, 1.15)
	root.add_child(model)
	if age == "elder":
		(model.get_node("Torso") as Node3D).rotation.x = 0.16  # a gentle stoop
	# A mouth that opens while they talk (hidden when closed: the drawn smile shows).
	var mouth := MeshInstance3D.new()
	mouth.name = "Mouth"
	var mb := BoxMesh.new()
	mb.size = Vector3(0.16, 0.07, 0.02)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("4a1f22")
	mb.material = mm
	mouth.mesh = mb
	mouth.position = Vector3(-0.03, 0.1, 0.38)
	mouth.visible = false
	(model.get_node("Torso/Head") as Node3D).add_child(mouth)
	root.visible = true
	return true


## Seconds to say hello before the order shows (the order card appears after this).
const GREET_SEC := 1.6


## True once the customer `id` stands at the window and has finished their greeting line.
func front_ready(id: int) -> bool:
	var node: Node3D = _customers.get(id)
	return node != null and node.has_meta("arrived") and _t - float(node.get_meta("arrived")) >= GREET_SEC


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
	var parts := _walk_parts(n)
	var model: Node3D = parts[0]
	var dist := to.length()
	var moving := dist > 0.05
	if moving:
		n.position += to.normalized() * minf(dist, float(n.get_meta("speed", 2.2)) * delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * delta))
	else:
		model.rotation.y = lerp_angle(model.rotation.y, PI, 1.0 - exp(-6.0 * delta))
	var ph := _t * 10.0 + float(n.get_instance_id() % 7)
	var w := 1.0 if moving else 0.0
	(parts[1] as Node3D).rotation.x = sin(ph) * 0.6 * w
	(parts[2] as Node3D).rotation.x = -sin(ph) * 0.6 * w
	(parts[3] as Node3D).rotation.x = -sin(ph) * 0.5 * w
	(parts[4] as Node3D).rotation.x = sin(ph) * 0.5 * w
	model.position.y = absf(sin(ph)) * 0.04 * w
	if n.get_meta("disguised", false):
		var head := parts[5] as Node3D
		var jerk := 1.0 if fmod(_t * 1.7 + float(n.get_instance_id() % 5), 2.3) < 0.12 else 0.0
		head.rotation.z = 0.35 + jerk * 0.5
		head.rotation.x = 0.15
		(parts[6] as Node3D).rotation.x = 0.22
	return n.position.distance_to(goal) < 0.08


## The joints _walk drives every frame, found once per person and kept in a meta: [Model, LegL, LegR, ArmL,
## ArmR, Head, Torso] (a path lookup per joint per frame, for every customer, added up).
func _walk_parts(n: Node3D) -> Array:
	if n.has_meta("walk_parts"):
		return n.get_meta("walk_parts")
	var model := n.get_node("Model") as Node3D
	var parts := [model, model.get_node("LegL"), model.get_node("LegR"), model.get_node("Torso/ArmL"),
		model.get_node("Torso/ArmR"), model.get_node("Torso/Head"), model.get_node("Torso")]
	n.set_meta("walk_parts", parts)
	return parts
