class_name PlushCorner
extends Node3D
## The Sungkit Machine, its shelf of won friends and Flan's plate, in a corner of the store (the 3D side of the plush
## feature; the claw game itself is PlushPanel). The host owns the truth in GameState.s.plush: this node only draws
## it and turns clicks into requests.

## The player's ray layer for click targets (the same number as StoreInterior.INTERACT_LAYER, whose script names autoloads).
const INTERACT_LAYER := 256
const VS := 0.05                 # the machine's voxel size
const SHELF_Y := [1.95, 2.4]
const SHELF_SPOTS := [5, 4]
## Where the boards hang along the wall: the sari-sari store has a poster on the machine's left and a wall shelf on its
## right; a grown store's wall shelf is on the other side.
const SHELF_X := 0.22
const SHELF_X_GROWN := -0.3
const PLATE_AT := Vector3(-0.85, 0.0, 0.05)
const PLATE_TOP := 0.6
const HINTS := ["Someone might like a dessert on this plate.", "It smells of caramel... and eggs?", "What is leche flan made of again?"]

var world: Node   # set before add_child

var _last_use := -1.0
var _seen_key := ""
var _built_once := false
var _spot_at := Vector3.INF
var _dyn: Node3D                  # everything that depends on the saved state: rebuilt as a whole
var _boards: Node3D               # the two boards and the toys on them
var _shelf := {}                  # id -> PlushToy on the shelf
var _flan: PlushToy
var _buddy: FlanBuddy             # Flan walking with her, once Flan has moved in
var _egg: MeshInstance3D
var _hint := 0


## The machine's place: origin on the floor, +Z is its front. `active`: a grown store stands (`layout` is StoreLayout.build).
static func spot(layout: Dictionary, active: bool) -> Transform3D:
	if not active:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(-4.1, 0.0, -4.75))
	var r: Rect2 = layout.rect
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(r.position.x + StoreLayout.WALL + 0.42, 0.0, float(layout.counter_back) - 1.55))


## The autoloads, by path: this script is also loaded by headless tests (for `spot`), where they do not exist.
func _gs() -> Node:
	return get_node("/root/GameState")


func _net() -> Node:
	return get_node("/root/Net")


func _ready() -> void:
	name = "PlushCorner"
	_build_fixed()
	_place()
	_rebuild()
	_buddy = FlanBuddy.new()
	_buddy.world = world
	add_child(_buddy)
	var tick := Timer.new()   # the store may grow; a friend may be picked as the favourite: both are cheap to re-read
	tick.wait_time = 0.5
	tick.autostart = true
	tick.timeout.connect(_tick)
	add_child(tick)
	_gs().changed.connect(_on_changed)
	_gs().event.connect(_on_event)
	var sfx := get_tree().root.get_node_or_null("Sfx")
	if sfx:   # the long ones are only made when asked for: ask before the first win
		sfx.warm(["plush_win", "plush_win_rare", "claw_hum"])
	_test_flags()


## The local player clicked a "plush" thing.
func use(pid: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_use < 0.25:
		return
	_last_use = now
	if pid == "machine":
		var ui := world.get_node_or_null("StoreUI") if world else null
		if ui and ui.has_method("open_plush"):
			ui.open_plush("machine")
	elif pid == "plate":
		_gs().request("plush_plate", [PlushRules.plate_step(_gs().s)])
	elif pid == "buddy":
		_buddy.poke()
	elif PlushRules.FRIENDS.has(pid):
		_gs().request("plush_boop", [pid])


# ------------------------------------------------------------------ what never changes: cabinet, stool, boards

func _build_fixed() -> void:
	var cab := Node3D.new()
	cab.name = "Machine"
	add_child(cab)
	var mi := MeshInstance3D.new()
	mi.mesh = _machine_mesh()
	mi.position = Vector3(-0.45, 0, -0.4)
	cab.add_child(mi)
	var glass := MeshInstance3D.new()   # see-through, so the toys inside read as behind glass
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.55, 0.01)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1, 1, 1, 0.12)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.material = gm
	glass.mesh = bm
	glass.position = Vector3(0, 1.175, 0.37)
	cab.add_child(glass)
	var label := Label3D.new()
	label.text = "SUNGKIT"
	label.font_size = 40
	label.pixel_size = 0.004
	label.modulate = Color("ffd166")
	label.outline_size = 10
	label.outline_modulate = Color("5a2d5a")
	label.position = Vector3(0, 0.45, 0.405)
	cab.add_child(label)
	var wall := StaticBody3D.new()   # keeps people out of the cabinet
	wall.collision_layer = 1
	wall.collision_mask = 0
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(0.9, 1.7, 0.8)
	ws.shape = wb
	ws.position = Vector3(0, 0.85, 0)
	wall.add_child(ws)
	cab.add_child(wall)
	_target(cab, "machine", Vector3(0, 0.75, 0.0), Vector3(0.95, 1.5, 0.85))
	_boards = Node3D.new()
	_boards.name = "Boards"
	add_child(_boards)
	for k in SHELF_Y.size():   # two boards on the wall behind
		var board := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.2, 0.03, 0.22)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("c99a63")
		b.material = bmat
		board.mesh = b
		board.position = Vector3(0, float(SHELF_Y[k]) - 0.015, -0.3)
		_boards.add_child(board)
	var stool := MeshInstance3D.new()
	stool.mesh = _stool_mesh()
	stool.position = PLATE_AT + Vector3(-0.15, 0, -0.15)
	add_child(stool)
	_target(self, "plate", PLATE_AT + Vector3(0, 0.75, 0), Vector3(0.45, 0.45, 0.45))
	_dyn = Node3D.new()
	_dyn.name = "Friends"
	add_child(_dyn)


## One draw call: a rose cabinet, a plum ledge with a gold button and a red stick, an open pit with cream posts,
## and a red and cream awning. 18 x 34 x 16 voxels = 0.9 x 1.7 x 0.8 m.
func _machine_mesh() -> ArrayMesh:
	var m := VoxelMesher.new()
	var rose := Color("ff9cc2")
	var cream := Color("fff4d6")
	var plum := Color("5a2d5a")
	var gold := Color("ffd166")
	var red := Color("e0334c")
	_box(m, Vector3i(0, 0, 0), Vector3i(17, 16, 15), rose)
	_box(m, Vector3i(0, 0, 0), Vector3i(17, 1, 15), plum)                          # a dark foot
	_box(m, Vector3i(0, 17, 0), Vector3i(17, 17, 15), plum)                        # the ledge
	_box(m, Vector3i(0, 12, 15), Vector3i(17, 12, 15), cream)                      # a cream trim under the ledge
	_box(m, Vector3i(8, 18, 12), Vector3i(10, 18, 14), gold)                       # the gold button
	_box(m, Vector3i(9, 19, 13), Vector3i(9, 19, 13), gold.lightened(0.25))
	_box(m, Vector3i(3, 18, 12), Vector3i(4, 21, 13), plum.lightened(0.2))         # a joystick with a red ball
	_box(m, Vector3i(3, 22, 12), Vector3i(4, 23, 13), red)
	_box(m, Vector3i(0, 18, 0), Vector3i(17, 28, 1), rose.lightened(0.1))           # the pit: back and sides
	_box(m, Vector3i(0, 18, 0), Vector3i(1, 28, 15), rose.lightened(0.1))
	_box(m, Vector3i(16, 18, 0), Vector3i(17, 28, 15), rose.lightened(0.1))
	_box(m, Vector3i(0, 18, 14), Vector3i(1, 30, 15), cream)                       # cream posts at the front
	_box(m, Vector3i(16, 18, 14), Vector3i(17, 30, 15), cream)
	_box(m, Vector3i(0, 29, 0), Vector3i(17, 30, 15), rose)                         # the roof of the pit
	for x in 18:                                                                    # the awning, with a scalloped lip
		var stripe := red if (x / 2) % 2 == 0 else cream
		_box(m, Vector3i(x, 31, 0), Vector3i(x, 33, 15), stripe)
		_box(m, Vector3i(x, 31, 15), Vector3i(x, 31 if x % 2 == 0 else 32, 16), stripe)
	return m.build_chunks(VS, VoxelMesher.ONE_MESH)[0]


func _stool_mesh() -> ArrayMesh:
	var m := VoxelMesher.new()
	var wood := Color("d9a86c")
	for x in [0, 5]:
		for z in [0, 5]:
			_box(m, Vector3i(x, 0, z), Vector3i(x, 8, z), wood.darkened(0.1))
	_box(m, Vector3i(0, 9, 0), Vector3i(5, 10, 5), wood)
	for x in 6:
		for z in 6:
			if pow(float(x) - 2.5, 2.0) + pow(float(z) - 2.5, 2.0) <= 7.8:
				m.add(Vector3i(x, 11, z), Color("c9ced6"))
	return m.build_chunks(VS, VoxelMesher.ONE_MESH)[0]


static func _box(m: VoxelMesher, a: Vector3i, b: Vector3i, col: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), col)


## A click target the player's ray can hit: kind "plush" and the thing's pid.
func _target(parent: Node3D, pid: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = INTERACT_LAYER
	b.collision_mask = 0
	b.set_meta("kind", "plush")
	b.set_meta("pid", pid)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	b.add_child(cs)
	parent.add_child(b)
	return b


# ------------------------------------------------------------------ what follows the saved state

func _place() -> void:
	var t := spot(StoreNav.layout, StoreNav.active())
	if t.origin.is_equal_approx(_spot_at):
		return
	_spot_at = t.origin
	transform = t
	_boards.position.x = SHELF_X_GROWN if StoreNav.active() else SHELF_X


func _tick() -> void:
	_place()
	_sync_favourites()


func _on_changed() -> void:
	if _key() != _seen_key:
		_rebuild()


## What the toys here depend on: the friends, and whether today is a ninth (Flan turns golden).
func _key() -> String:
	return var_to_str([_gs().s.get("plush", {}), PlushRules.golden_now(_gs().s, "flan")])


## The toys: the five in this seat's machine, the friends on the shelf, the egg and Flan on the plate.
func _rebuild() -> void:
	var s: Dictionary = _gs().s
	_seen_key = _key()
	var had := _shelf.keys()
	var had_flan := _flan != null
	for c in _dyn.get_children():
		c.queue_free()
	for c in _boards.get_children():
		if c is PlushToy:
			c.queue_free()
	_shelf.clear()
	_flan = null
	_egg = null
	var ids := PlushRules.line(s, str(_gs().my_seat()))
	for i in ids.size():
		var toy := PlushToy.make(str(ids[i]), 0.2)
		toy.position = Vector3(float(PlushRules.SLOTS[i]) * 0.4, 0.9, 0.0)
		_dyn.add_child(toy)
	var placed := [0, 0]
	for id: String in PlushRules.POOL:
		if not PlushRules.owns(s, id):
			continue
		var row := 0 if int(placed[0]) < int(SHELF_SPOTS[0]) else 1
		var n: int = placed[row]
		placed[row] = n + 1
		var toy := PlushToy.make(id, 0.19, false, PlushRules.golden_now(s, id))
		var half := float(int(SHELF_SPOTS[row]) - 1) * 0.5
		toy.position = Vector3((float(n) - half) * 0.23, float(SHELF_Y[row]), -0.3)
		_boards.add_child(toy)
		_target(toy, id, Vector3(0, 0.1, 0), Vector3(0.22, 0.22, 0.22))
		_shelf[id] = toy
		if _built_once and not had.has(id):
			toy.cheer()
	var step := PlushRules.plate_step(s)
	if step >= PlushRules.HOME:
		_flan = PlushToy.make("flan", 0.34, false, PlushRules.golden_now(s, "flan"))
		_flan.position = PLATE_AT + Vector3(0, PLATE_TOP, 0)
		_dyn.add_child(_flan)
		if _built_once and not had_flan:
			_rise_flan(_flan)
	elif step >= 1:
		_egg = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.13
		var em := StandardMaterial3D.new()
		em.albedo_color = Color("fff4d6")
		sm.material = em
		_egg.mesh = sm
		_egg.position = PLATE_AT + Vector3(0, PLATE_TOP + 0.065, 0)
		_dyn.add_child(_egg)
	_built_once = true


## Flan pops up through the plate.
func _rise_flan(toy: PlushToy) -> void:
	var top := toy.position.y
	toy.position.y = top - 0.34
	var tw := toy.create_tween()
	tw.tween_property(toy, "position:y", top, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(toy.cheer)


func _on_event(event: String, data: Dictionary) -> void:
	if event != "result" or str(data.get("result", "")) == "refused":
		return
	var res := str(data.get("result", ""))
	var mine := int(data.get("peer", -1)) == int(_net().my_id())
	var plate_pos := to_global(PLATE_AT + Vector3(0, PLATE_TOP + 0.3, 0))
	match str(data.get("action", "")):
		"plush_give":
			if res == "ok":
				_gift(str(data.get("id", "")), int(data.get("peer", -1)), mine)
		"plush_fav":   # the friend squeaks as it lands on a head ("" is putting it down)
			var worn := str(data.get("id", ""))
			var who := world.get_node_or_null("Players/%d" % int(data.get("peer", -1))) as Node3D if world else null
			if res == "ok" and worn != "" and who:
				_sound("squeak_" + worn, "chirp", who.global_position + Vector3(0, 1.6, 0), -6.0)
		"plush_boop":
			if res != "ok":
				return
			var id := str(data.get("id", ""))
			var toy: PlushToy = _shelf.get(id, _flan if id == "flan" else null)
			if toy and is_instance_valid(toy):
				toy.boop()
				_sound("squeak_" + id, "chirp", toy.global_position, -6.0)
				_heart(toy.global_position + Vector3(0, 0.35, 0))
		"plush_plate":
			match res:
				"empty":
					if mine and world:
						_toast(HINTS[_hint % HINTS.size()], Color("fff4d6"))
						_hint += 1
				"egg":
					_sound("thud", "thud", plate_pos, 0.0)
					_toast("Something sniffs the air...", Color("fff4d6"))
				"pat":
					_sound("heart_pop", "chime", plate_pos, 0.0)
					_heart(plate_pos)
				"boop":
					if _flan:
						_flan.boop()
					_sound("bark", "bark", plate_pos, -8.0)
					_heart(plate_pos)
				"flan":
					_sound("plush_win_rare", "evolve", plate_pos, 0.0)
					_sound("bark", "bark", plate_pos, -4.0)
					_toast("Flan moved in! One more free play every day. ♥", Color("ffd166"))
					for k in 12:
						get_tree().create_timer(0.125 * float(k)).timeout.connect(func() -> void:
							_heart(plate_pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.3), randf_range(-0.2, 0.2))))


## Both screens: hearts on the one who got the friend, and a line for each side.
func _gift(id: String, giver: int, mine: bool) -> void:
	if not PlushRules.FRIENDS.has(id):
		return
	_sync_favourites()
	var friend := str(PlushRules.FRIENDS[id].name)
	_toast(("You gave %s ♥" if mine else "%s is yours now ♥") % friend, Color("ffb3d9"))
	var ui := world.get_node_or_null("StoreUI") if world else null
	if ui:   # over the book or the closing screen, where the 3D hearts cannot be seen
		CuteFx.burst(ui, get_viewport().get_visible_rect().size * Vector2(0.5, 0.35))
	_sound("heart_pop", "chime", to_global(PLATE_AT), 0.0)
	CuteFx.sound(self, "squeak_" + id, "chirp", -6.0)
	var players := world.get_node_or_null("Players") if world else null
	if players == null:
		return
	for p in players.get_children():
		if TowerRules.seat(str(p.name).to_int()) == TowerRules.seat(giver):
			continue
		for k in 8:
			get_tree().create_timer(0.1 * float(k)).timeout.connect(func() -> void:
				if is_instance_valid(p):
					_heart((p as Node3D).global_position + Vector3(randf_range(-0.35, 0.35), randf_range(1.3, 1.8), randf_range(-0.35, 0.35))))


func _toast(text: String, color: Color) -> void:
	var ui := world.get_node_or_null("StoreUI") if world else null
	if ui:
		ui.toast(text, color)


## Play `wanted` when the sound lab has made it, else `fallback`, which always exists.
func _sound(wanted: String, fallback: String, at: Vector3, volume_db: float) -> void:
	var sfx := get_tree().root.get_node_or_null("Sfx")
	var has_it: bool = sfx != null and sfx.get("_streams") is Dictionary and (sfx.get("_streams") as Dictionary).has(wanted)
	Snd.play(self, wanted if has_it else fallback, at, volume_db)


## A heart that rises and fades (the idea of Player._float_heart).
func _heart(at: Vector3) -> void:
	var l := Label3D.new()
	l.text = "♥"
	l.font_size = 64
	l.outline_size = 8
	l.modulate = Color("ff7aa8")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", at.y + 0.7, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(l.queue_free)


## Every player carries their favourite friend on their head; the partner sees it too.
func _sync_favourites() -> void:
	var players := world.get_node_or_null("Players") if world else null
	if players == null:
		return
	for p in players.get_children():
		var want := PlushRules.fav(_gs().s, TowerRules.seat(str(p.name).to_int()))
		var model: Node = p.get("_model")
		var head: Node = model.get_node_or_null("Torso/Head") if model else null
		if head == null:
			continue
		var cur := head.get_node_or_null("PlushFav") as PlushToy
		var shiny := want != "" and PlushRules.golden_now(_gs().s, want)
		if cur != null and cur.id == want and cur.golden == shiny:
			continue
		if cur != null:
			head.remove_child(cur)
			cur.queue_free()
		if want != "":
			var toy := PlushToy.make(want, 0.42, false, shiny)
			toy.name = "PlushFav"
			toy.position = Vector3(0, 11.0 * CharacterBuilder.V, 0)
			head.add_child(toy)


# ------------------------------------------------------------------ test flags (never in a real game)

func _test_flags() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("plush-all") or args.has("plush-some"):
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if not _gs().is_host():
				return
			var own := {"keso": 1, "ubi": 2, "halo": 1}
			if args.has("plush-all"):
				own = {}
				for id: String in PlushRules.ORDER:
					own[id] = 1
			_gs().s["plush"] = {"own": own, "fav": {"host": "flan" if own.has("flan") else ""}}
			_gs().touch())
	if args.has("plush-duo"):   # spares, a golden one and both favourites (with --test-peers=2: the Give button)
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if _gs().is_host():
				_gs().s["plush"] = {"own": {"keso": 3, "ubi": 2, "halo": 1, "flan": 1}, "fav": {"host": "keso", "guest": "ubi"}}
				_gs().touch())
	if args.has("plush-give"):   # --plush-give=ID: sent twice, as a double tap would (one gift must come of it)
		get_tree().create_timer(8.0).timeout.connect(func() -> void:
			for tap in 2:
				_gs().request("plush_give", [0, str(args["plush-give"])]))
	if args.has("buddy"):   # Flan found 2 s in, so the pet walks out
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if _gs().is_host():
				_gs().s["plush"] = {"own": {"flan": 1}, "fav": {}}
				_gs().touch())
	if args.has("buddy-walk"):   # she paces the shop's front walkway, so the pet has someone to follow
		var t := [0.0]
		var pace := Timer.new()
		pace.wait_time = 0.03
		pace.autostart = true
		pace.timeout.connect(func() -> void:
			var me: Node = world.get("_me") if world else null
			if not is_instance_valid(me) or _gs().s.get("plush", {}).get("own", {}).is_empty():
				return
			t[0] += 0.03
			me.teleport(Vector3(-1.65 + 1.65 * sin(float(t[0]) * 1.5), 0.2, -5.6))
			me.set("bot", false))
		add_child(pace)
	if args.has("buddy-poke"):
		get_tree().create_timer(float(args["buddy-poke"])).timeout.connect(func() -> void: _buddy.poke())
	if args.has("buddy-cam"):   # a camera that keeps the pet in frame: --buddy-cam=ANGLE_DEG[:DIST_M], the angle round it in the world
		get_tree().create_timer(3.0).timeout.connect(_buddy_cam.bind(str(args["buddy-cam"])))
	if args.has("plush-look"):
		get_tree().create_timer(3.0).timeout.connect(_look_at_machine.bind(float(args["plush-look"]) if str(args["plush-look"]) != "" else 1.7))
	if args.has("plush-open"):
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			var ui := world.get_node_or_null("StoreUI") if world else null
			if ui and ui.has_method("open_plush"):
				ui.open_plush(str(args["plush-open"])))
	if args.has("plush-gallery"):
		get_tree().create_timer(2.0).timeout.connect(_gallery.bind(str(args["plush-gallery"])))


func _buddy_cam(what: String) -> void:
	var parts := what.split(":")
	var ang := deg_to_rad(float(parts[0]) if parts[0] != "" else 30.0)
	var dist := float(parts[1]) if parts.size() > 1 else 1.0
	for c in world.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 40
	cam.top_level = true
	_buddy.add_child(cam)
	cam.make_current()
	var follow := Timer.new()
	follow.wait_time = 0.02
	follow.autostart = true
	follow.timeout.connect(func() -> void:
		var at := _buddy.global_position + Vector3(0, 0.24, 0)
		cam.global_position = at + Vector3(sin(ang) * dist, 0.25 * dist, cos(ang) * dist)
		cam.look_at(at))
	_buddy.add_child(follow)


## Stand `dist` m (1.7 by default) in front of the machine, looking at it.
func _look_at_machine(dist: float) -> void:
	var me: Node = world.get("_me") if world else null
	if not is_instance_valid(me):
		return
	var t := spot(StoreNav.layout, StoreNav.active())
	var front := t.basis * Vector3(0, 0, 1)
	var at := t.origin + front * dist
	me.teleport(Vector3(at.x, 0.2, at.z))
	var d := -front
	me.set("_look_yaw", atan2(-d.x, -d.z))
	me.set("_look_pitch", 0.05 if dist < 2.0 else 0.12)
	me.set("bot", false)


## `what`: "" a tour of the ten (two rows of five, front then back, one view every 2 s); a friend id, optionally
## "id:yaw_degrees", alone and close.
func _gallery(what: String) -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.global_position = Vector3(0, 120, 0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("f6e7d4")
	pm.material = gm
	pm.size = Vector2(60, 30)
	ground.mesh = pm
	stage.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 40
	var warm := Environment.new()   # the pictures judge the colours, so light them like the book and the reveal do
	warm.background_mode = Environment.BG_COLOR
	warm.background_color = Color("4a3350")
	warm.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	warm.ambient_light_color = Color("fff1e0")
	warm.ambient_light_energy = 0.8
	cam.environment = warm
	stage.add_child(cam)
	cam.make_current()
	for c in world.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var ids := what.split(",")
	if PlushRules.FRIENDS.has(ids[0].split(":")[0]):   # "keso,panpan:180": each close up, one every 2 s
		for k in ids.size():
			var parts := ids[k].split(":")
			var toy := PlushToy.make(parts[0], 1.0)
			toy.rotation.y = deg_to_rad(float(parts[1])) if parts.size() > 1 else 0.0
			toy.visible = k == 0
			stage.add_child(toy)
			get_tree().create_timer(2.0 * k).timeout.connect(func() -> void:
				for o in stage.get_children():
					if o is PlushToy:
						(o as PlushToy).visible = o == toy
				cam.position = Vector3(0, 0.6, 2.7)
				cam.look_at(stage.global_position + Vector3(0, 0.5, 0)))
		return
	var rows: Array[Array] = [[], []]
	for i in PlushRules.ORDER.size():
		var toy := PlushToy.make(str(PlushRules.ORDER[i]), 1.0)
		toy.position = Vector3((i % 5 - 2) * 1.75, 0, 0)
		stage.add_child(toy)
		toy.visible = false
		rows[i / 5].append(toy)
	var views := [[0, 0.0], [1, 0.0], [0, PI], [1, PI]]
	for k in views.size():
		get_tree().create_timer(2.0 * k).timeout.connect(func() -> void:
			for r in rows.size():
				for toy: PlushToy in rows[r]:
					toy.visible = r == int(views[k][0])
					toy.rotation.y = float(views[k][1])
			cam.position = Vector3(0, 1.0, 5.4)
			cam.look_at(stage.global_position + Vector3(0, 0.46, 0)))
