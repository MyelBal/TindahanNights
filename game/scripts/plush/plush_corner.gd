class_name PlushCorner
extends Node3D
## The Sungkit Machine, its shelf of won friends and Flan's plate, in a corner of the store (3D side of the plush
## feature; the claw game itself is PlushPanel). The host owns the truth in GameState.s.plush: this node only
## draws it and turns clicks into requests.

var world: Node   # set before add_child

var _last_use := -1.0


## The machine's place: origin on the floor, +Z is its front. `active`: a grown store stands (`layout` is StoreLayout.build).
static func spot(layout: Dictionary, active: bool) -> Transform3D:
	if not active:
		return Transform3D(Basis(Vector3.UP, PI), Vector3(-4.1, 0.0, -4.75))
	var r: Rect2 = layout.rect
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(r.position.x + StoreLayout.WALL + 0.42, 0.0, float(layout.counter_back) - 1.55))


func _ready() -> void:
	name = "PlushCorner"
	_test_flags()


## The local player clicked a "plush" thing.
func use(pid: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_use < 0.25:
		return
	_last_use = now
	var ui := world.get_node_or_null("StoreUI") if world else null
	if pid == "machine":
		if ui and ui.has_method("open_plush"):
			ui.open_plush("machine")
	elif pid == "plate":
		GameState.request("plush_plate", [PlushRules.plate_step(GameState.s)])
	elif PlushRules.FRIENDS.has(pid):
		GameState.request("plush_boop", [pid])


# ------------------------------------------------------------------ test flags (never in a real game)

func _test_flags() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("plush-all") or args.has("plush-some"):
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if not GameState.is_host():
				return
			var own := {"keso": 1, "ubi": 2, "halo": 1}
			if args.has("plush-all"):
				own = {}
				for id: String in PlushRules.ORDER:
					own[id] = 1
			GameState.s["plush"] = {"own": own, "fav": {"host": "flan" if own.has("flan") else ""}}
			GameState.touch())
	if args.has("plush-look"):
		get_tree().create_timer(3.0).timeout.connect(_look_at_machine)
	if args.has("plush-open"):
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			var ui := world.get_node_or_null("StoreUI") if world else null
			if ui and ui.has_method("open_plush"):
				ui.open_plush(str(args["plush-open"])))
	if args.has("plush-gallery"):
		get_tree().create_timer(2.0).timeout.connect(_gallery.bind(str(args["plush-gallery"])))


## Stand 1.7 m in front of the machine, looking at it.
func _look_at_machine() -> void:
	var me: Node = world.get("_me") if world else null
	if not is_instance_valid(me):
		return
	var t := spot(StoreNav.layout, StoreNav.active())
	var front := t.basis * Vector3(0, 0, 1)
	var at := t.origin + front * 1.7
	me.teleport(Vector3(at.x, 0.2, at.z))
	var d := -front
	me.set("_look_yaw", atan2(-d.x, -d.z))
	me.set("_look_pitch", 0.05)
	me.set("bot", false)


## `what`: "" all ten in two rows; a friend id (optionally "id:yaw_degrees") alone and close.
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
	stage.add_child(cam)
	var parts := what.split(":")
	if PlushRules.FRIENDS.has(parts[0]):
		var toy := PlushToy.make(parts[0], 1.0)
		toy.rotation.y = deg_to_rad(float(parts[1])) if parts.size() > 1 else 0.0
		stage.add_child(toy)
		cam.position = Vector3(0, 0.62, 2.0)
		cam.look_at(stage.global_position + Vector3(0, 0.5, 0))
	else:
		for i in PlushRules.ORDER.size():
			var toy := PlushToy.make(str(PlushRules.ORDER[i]), 1.0)
			toy.position = Vector3((i % 5 - 2) * 1.25, 0, 0.0 if i < 5 else 1.5)
			stage.add_child(toy)
		cam.position = Vector3(0, 1.9, 5.2)
		cam.look_at(stage.global_position + Vector3(0, 0.45, 0.6))
	cam.make_current()
	for c in world.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
