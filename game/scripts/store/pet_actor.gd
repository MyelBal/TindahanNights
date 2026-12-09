class_name PetActor
extends Node3D
## A store pet (cat, dog or chick): voxel model, wanders the store floor, clickable to pet (hearts).
## The host runs every pet's life; a guest's pets are puppets that draw the host's state (PetCodec, World
## sends it), so both screens show the same pet in the same spot looking the same way (user test 2026-11-27
## round 6). Bond and perks live in GameState.s.pets; being carried follows GameState.s.pet_carry everywhere.

const V := 0.0625
## Walkable store floor (meters): behind the counter area and the aisle.
const AREA := Rect2(-3.8, -10.2, 7.4, 4.9)
## The west wing (Dale and up): see PetLife.WING_SPOTS / DOOR_IN / DOOR_OUT / WING_HUB.
const WING_SPOTS := PetLife.WING_SPOTS
const DOOR_IN := PetLife.DOOR_IN
const DOOR_OUT := PetLife.DOOR_OUT
const WING_HUB := PetLife.WING_HUB

var pid := "cat"
## "store" = wander inside; "follow" = trail `follow_target` outside at night.
var mode := "store"
## A copy in the pet panel's showroom: shows accessories, grooming, pose and tricks; never walks.
var showroom := false
var _groom_shown := ""
var _coat_shown := ""   # the coat color the shih tzu's model was built with ("" = the first build)
var _trick_t := 0.0
var follow_target: Node3D
var _bark_cd := 3.0
var _goal := Vector3.ZERO
var _wait := 0.0
var _t := 0.0
var _body: Node3D
var _tail: Node3D
var _hearts := 0.0
var _dash_t := 0.0          # night move: running at a creature (distract, pounce); also "come here"
var _roam_goal := Vector3.ZERO
var _roam_kind := "walk"
var _roam_wait := 0.0
var _owner_last := Vector3.ZERO
var _owner_still := 0.0
var _pats: Array = []
var _angry_t := 0.0
var _rng := RandomNumberGenerator.new()
var _acc_shown := "-"
var _route: Array = []
var _stuck := 0.0   # s a walk has been blocked (StoreNav.step_ok)
var _placed_n := 0              # last pet_place count shown (a new one teleports the pet there)
var _perched := 0.0             # seconds left sitting where a player put it        # waypoints on the way to _goal (doorway, wing hub)
var _lids: Array = []   # eyelid nodes (shown to blink or sleep)
var _blink_cd := 2.0
var _blink_t := 0.0
var _shut_test := -1
var _store_act := "wander"    # in the store: wander, nap, beg (paws up at a player), scratch (cat)
var _zzz: Label3D
var _dash_to := Vector3.ZERO
var _heart: Label3D
var _head: Node3D   # turns to look at the nearest player (or the treat), up to HEAD_YAW / HEAD_PITCH
const HEAD_YAW := 1.0
const HEAD_PITCH := 0.55
const LOOK_RANGE := 6.5
signal fetched(pid: String, thrower: Node3D)
var _hobby_len := 0.0
var _fetch_state := ""          # "", "chase" (running to the ball), "bring" (carrying it back)
var _fetch_ball: Node3D
var _fetch_back: Node3D         # the player who threw it
var _fetch_at := Vector3.ZERO
var _fetch_t := 0.0
var _hobby_t := 0.0
var _dirt_cd := 0.0
# Puppet (a guest's copy): the host's last states and how the pet holds itself (PetCodec).
var _net := NetInterp.new()
var _net_head := Vector2.ZERO
var _net_tilt := Vector2.ZERO
var _net_lift := 0.0
var _net_height := 1.0
var _net_flags := 0


func setup(kind: String) -> void:
	pid = kind
	_rng.randomize()
	name = "Pet_" + kind
	var r := _build(kind)
	_body = r[0]
	_tail = r[1]
	_head = r[2] if r.size() > 2 else null
	_lids = r[3] if r.size() > 3 else []
	add_child(_body)
	var target := StaticBody3D.new()
	target.collision_layer = StoreInterior.INTERACT_LAYER
	target.collision_mask = 0
	target.set_meta("kind", "pet")
	target.set_meta("pid", kind)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.7, 0.6, 0.8)
	cs.shape = bs
	cs.position = Vector3(0, 0.3, 0)
	target.add_child(cs)
	add_child(target)
	_heart = Label3D.new()
	_heart.text = "♥"
	_heart.font_size = 72
	_heart.modulate = Color("ff7aa8")
	_heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_heart.no_depth_test = true
	_heart.visible = false
	add_child(_heart)
	var start_spots := StoreNav.wander_spots(false)
	position = start_spots[randi() % start_spots.size()]
	_goal = position


## Rebuild the shih tzu's model in a new coat color (accessories are put back on next frame).
func _recoat(coat: String) -> void:
	_coat_shown = coat
	var r := ShihTzuModel.build("queenchie" if pid == "queenchie" else "queenie", coat)
	var tr := _body.transform
	_body.free()
	_body = r[0]
	_tail = r[1]
	_head = r[2] if r.size() > 2 else null
	_lids = r[3] if r.size() > 3 else []
	_body.transform = tr
	add_child(_body)
	_acc_shown = "\u0001"   # forces the accessory back onto the new head


## A pat. Returns false (and growls) when the pet is grumpy from too many pats in a row.
func love() -> bool:
	if is_puppet():   # the host counts the pats (World forwards them); here only the hearts or the growl
		if _net_flags & PetCodec.GRUMPY != 0:
			_growl()
			return false
		_hearts = 1.2
		return true
	if _angry_t > 0.0:
		_growl()
		return false
	if PetLife.pat(_pats, Time.get_ticks_msec() / 1000.0):
		_angry_t = PetLife.RAGE_SEC
		_growl()
		return false
	_hearts = 1.2
	_wait = 2.0
	_body.scale = Vector3(1.15, 0.85, 1.15)
	create_tween().tween_property(_body, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	return true


func _growl() -> void:
	_heart.text = "!"
	_heart.modulate = Color("ff5a4a")
	_hearts = 1.0
	Snd.play(self, "bark" if pid in ["dog", "queenchie"] else ("meow" if pid == "cat" else "chirp"), global_position, -6.0)


func is_grumpy() -> bool:
	return _angry_t > 0.0


## "Come here!" (the call key): run to `to` and stay a moment.
func come(to: Vector3) -> void:
	_dash_to = to
	_dash_t = 2.5
	_roam_wait = 3.0
	_roam_goal = to


## Asleep (napping in the store, or posed lying asleep in the showroom): eyes shut, the head still.
func is_sleeping() -> bool:
	if is_puppet():
		return _net_flags & PetCodec.ZZZ != 0
	return _store_act == "nap" and _zzz != null and _zzz.visible


## A guest's store pet: the host runs it. Showroom and posed copies are local to a screen.
func is_puppet() -> bool:
	return not showroom and mode != "posed" and is_inside_tree() and multiplayer.has_multiplayer_peer() 		and not multiplayer.is_server()


## Host: this pet's state for PetCodec.
func net_snapshot() -> Dictionary:
	var flags := 0
	if _heart.visible and _heart.text == "♥":
		flags |= PetCodec.HEARTS
	if _zzz != null and _zzz.visible:
		flags |= PetCodec.ZZZ
	if _angry_t > 0.0:
		flags |= PetCodec.GRUMPY
	return {"pid": pid, "pos": global_position, "yaw": global_rotation.y,
		"head": Vector2(_head.rotation.y, _head.rotation.x) if _head else Vector2.ZERO,
		"tilt": Vector2(_body.rotation.x, _body.rotation.z), "lift": _body.position.y, "height": _body.scale.y, "flags": flags}


## Guest: one state from the host (`sent`: host seconds, `arrival`: local seconds).
func net_state(sent: float, arrival: float, st: Dictionary) -> void:
	_net.push(sent, arrival, st.pos, float(st.yaw), 0.0)
	_net_head = st.head
	_net_tilt = st.tilt
	_net_lift = float(st.lift)
	_net_height = float(st.height)
	_net_flags = int(st.flags)


## Guest: draw the host's pet a little in the past (NetInterp), holding itself as it does there.
func _puppet_frame(delta: float) -> void:
	if _net.size() == 0:
		return
	global_position = _net.sample(Time.get_ticks_msec() / 1000.0, delta)
	global_rotation.y = _net.yaw
	var k := 1.0 - exp(-14.0 * delta)
	_body.rotation.x = lerp_angle(_body.rotation.x, _net_tilt.x, k)
	_body.rotation.z = lerp_angle(_body.rotation.z, _net_tilt.y, k)
	_body.position.y = lerpf(_body.position.y, _net_lift, k)
	var squash := 1.0 + maxf(0.0, 1.0 - _net_height) * 0.3   # lying down spreads out as it flattens
	_body.scale = _body.scale.lerp(Vector3(squash, _net_height, squash), k)
	var asleep := _net_flags & PetCodec.ZZZ != 0
	if asleep and _zzz == null:
		_zzz = Label3D.new()
		_zzz.text = "z z Z"
		_zzz.font_size = 40
		_zzz.outline_size = 6
		_zzz.modulate = Color("cfe6ff")
		_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(_zzz)
	if _zzz:
		_zzz.visible = asleep
		_zzz.position = Vector3(0.2, 0.75 + fmod(_t * 0.3, 0.3), 0)
	if _net_flags & PetCodec.HEARTS != 0 and _hearts <= 0.0:
		_hearts = 0.9
	if _hearts > 0.0:
		_hearts -= delta
		_heart.visible = true
		_heart.position = Vector3(0, 0.8 + (1.2 - _hearts) * 0.6, 0)
		_heart.modulate.a = clampf(_hearts, 0.0, 1.0)
	else:
		_heart.visible = false


## Blinks every few seconds (now and then a double blink); eyes stay shut while asleep.
func _blink(delta: float) -> void:
	_blink_cd -= delta
	_blink_t -= delta
	if _blink_cd <= 0.0:
		_blink_t = 0.12
		_blink_cd = _rng.randf_range(2.0, 5.5) if _rng.randf() > 0.2 else 0.25
	var shut := is_sleeping() or _blink_t > 0.0
	if _shut_test < 0:   # test flag --pets-blink: eyes shut every other second (a burst catches both)
		_shut_test = 1 if OS.get_cmdline_user_args().has("--pets-blink") else 0
	if _shut_test == 1:
		shut = fmod(_t, 2.0) > 1.0
	for l in _lids:
		if is_instance_valid(l):
			(l as Node3D).visible = shut


func _process(delta: float) -> void:
	_t += delta
	_blink(delta)
	_look(delta)
	if _tail:
		_tail.rotation.z = sin(_t * (9.0 if pid in ["dog", "queenchie"] else 3.0)) * 0.5
	var acc := PetRules.wearing(GameState.s, pid)
	if acc != _acc_shown:
		_show_acc(acc)
	var coat := PetRules.coat(GameState.s, pid)
	if coat != _coat_shown and PetRules.COAT_PETS.has(pid):
		_recoat(coat)
	var g := PetRules.groom(GameState.s, pid)
	if g != _groom_shown:   # the grooming cut: the whole pet a little slimmer, rounder or fluffier
		_groom_shown = g
		scale = PetRules.GROOM[g].scale
	if _trick_t > 0.0:
		_trick_t -= delta
		return
	if showroom:
		return
	if is_puppet():
		# In someone's arms it is drawn on the holder's arms from the shared state on every screen; otherwise the
		# host's pet as it arrives.
		if GameState.s.get("pet_carry", {}).get(pid, null) != null:
			_carried_frame(delta)
		else:
			_puppet_frame(delta)
		return
	if _carried_frame(delta):
		return
	if _treat_frame(delta):
		return
	if mode == "posed":  # test pose (--pets-pose): stays put, still shows accessories
		return
	if _angry_t > 0.0:
		_angry_t -= delta
		_body.rotation.z = sin(_t * 40.0) * 0.05   # a grumpy shake
		if _angry_t <= 0.0:
			_body.rotation.z = 0.0
	if _hearts > 0.0:
		_hearts -= delta
		_heart.visible = true
		_heart.position = Vector3(0, 0.8 + (1.2 - _hearts) * 0.6, 0)
		_heart.modulate.a = clampf(_hearts, 0.0, 1.0)
	else:
		_heart.visible = false
		_heart.text = "♥"
		_heart.modulate = Color("ff7aa8")
	if mode == "store" and OS.get_cmdline_user_args().has("--log") and fmod(_t, 1.0) < delta and StoreNav.inside_solid(position):
		print("PETCLIP %s at %s doing %s" % [pid, position, _store_act])
	if mode == "follow" and is_instance_valid(follow_target):
		if _store_act != "wander":   # left the store mid-nap or mid-beg: drop that pose (and its z z Z)
			_end_store_pose()
			_store_act = "wander"
		_follow_life(delta)
		_night_ability(delta)
		return
	_wait -= delta
	var to := _goal - position
	if _wait > 0.0 or (to.length() < 0.1 and _store_act != "wander"):
		_store_pose(delta, to.length() < 0.1)
		if _wait > 0.0:
			return
	if to.length() < 0.1:
		_end_store_pose()
		var act := PetLife.store_activity(pid, _rng)
		_store_act = act.kind
		_wait = float(act.sec)
		if OS.get_cmdline_user_args().has("--log"):
			print("PETDO %s %s at %s t=%.1f" % [pid, _store_act, position, Time.get_ticks_msec() / 1000.0])
		match _store_act:
			"beg":
				var p := _nearest_player()
				_goal = Vector3(p.x, 0, p.z) + Vector3(_rng.randf_range(-0.4, 0.4), 0, 0.55) if p != Vector3.INF else position
				_wait = 0.0   # walk there first; the pose time starts on arrival
				set_meta("pose_t", float(act.sec))
			"scratch":
				_goal = StoreNav.spot("scratch") + Vector3(0, 0, randf_range(-0.6, 0.6))   # at the left wall's shelf
				_wait = 0.0
				set_meta("pose_t", float(act.sec))
			"nap":
				_goal = position
			_:
				# Only walkway spots: never inside a shelf.
				var spots: Array = StoreNav.wander_spots(false)
				if not StoreNav.active() and StoreTiers.has_wing(GameState.s) and _rng.randf() < 0.3:
					spots = []
					for k in StoreNav.WING_PET_SPOTS:
						spots.append(StoreNav.NODES[k])
				_goal = (spots[_rng.randi() % spots.size()] as Vector3) + Vector3(_rng.randf_range(-0.15, 0.15), 0, _rng.randf_range(-0.15, 0.15))
		_plan_route()
		return
	var speed := 0.9 if pid in ["dog", "queenchie"] else (0.6 if pid == "cat" else 0.45)
	var tgt: Vector3 = _goal if _route.is_empty() else _route[0]
	var mv := tgt - position
	mv.y = 0.0
	if not _route.is_empty() and mv.length() < 0.12:
		_route.pop_front()
		return
	_stride(mv, speed, delta)
	rotation.y = lerp_angle(rotation.y, atan2(mv.x, mv.z), 1.0 - exp(-8.0 * delta))
	_body.position.y = absf(sin(_t * (14.0 if pid == "chick" else 10.0))) * 0.04


## Held in a player's arms (follows them, in front at chest height), or just put down somewhere (sits there a
## while, then hops down to the floor and carries on). True while that takes over this frame.
const PERCH_HIGH := 40.0    # s a pet stays where it was put up high (shelf, counter, box)
const HELD_AT := Vector3(0, -0.5, -0.85)   # in first person: where a held pet sits, from the camera (on the hands)
const PERCH_FLOOR := 8.0    # s it sits where it was put on the floor
func _carried_frame(delta: float) -> bool:
	var s: Dictionary = GameState.s
	var holder = s.get("pet_carry", {}).get(pid, null)
	if holder != null:
		var players := get_tree().current_scene.get_node_or_null("Players")
		var p := players.get_node_or_null(str(holder)) as Node3D if players else null
		if p:
			var yaw: float = p.get("aim_yaw") if p.get("aim_yaw") != null else 0.0
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var cam = p.get("fps_cam")
			if bool(p.get("fps")) and p.is_multiplayer_authority() and cam is Camera3D:
				# My own pet, in first person: on my hands, in view, facing me (FPArms.PET_L / PET_R).
				var ct := (cam as Camera3D).global_transform
				global_position = ct * HELD_AT
				var back := ct.basis.z
				rotation = Vector3(0, atan2(back.x, back.z), 0)
				_body.position.y = sin(_t * 3.0) * 0.01
				if _tail:
					_tail.rotation.z = sin(_t * 14.0) * 0.6
				_route.clear()
				return true
			var reach := 0.6
			if is_inside_tree():   # held closer when a shelf or wall is right ahead, never inside it
				var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.62, 0), p.global_position + Vector3(0, 0.62, 0) + fwd * 1.4, 1)
				if p is CollisionObject3D:
					q.exclude = [(p as CollisionObject3D).get_rid()]
				var hit := get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					reach = clampf(p.global_position.distance_to(Vector3(hit.position.x, p.global_position.y, hit.position.z)) - 0.42, 0.35, 0.6)
			global_position = p.global_position + fwd * reach + Vector3(0, 0.72, 0)   # on the holder's outstretched arms
			rotation.y = yaw + PI   # looking up at whoever holds them
			_body.position.y = sin(_t * 3.0) * 0.01
			if _tail:
				_tail.rotation.z = sin(_t * 14.0) * 0.6   # happy wag in your arms
			_route.clear()
		return true
	var place: Dictionary = s.get("pet_place", {}).get(pid, {})
	if not place.is_empty() and int(place.n) != _placed_n:
		_placed_n = int(place.n)
		var pp: Array = place.pos
		global_position = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
		_perched = PERCH_HIGH if global_position.y > 0.05 else PERCH_FLOOR
		_goal = position
		_route.clear()
		var near := _nearest_player()
		if near != Vector3.INF:
			rotation.y = atan2(near.x - global_position.x, near.z - global_position.z)
		love()
	if _perched > 0.0:
		_perched -= delta
		# Up on a shelf or the counter it settles in and lies down after a few seconds (user: "put down the pets
		# on anywhere like shelves, counter"); on the floor it only sits a moment.
		var settled := position.y > 0.05 and _perched < PERCH_HIGH - 5.0
		_body.scale = Vector3(1.05, 0.72, 1.08) if settled else Vector3(1.0, 0.92, 1.0)
		if _perched <= 0.0:
			_body.scale = Vector3.ONE
			if position.y > 0.05:   # hop down off the counter or shelf
				# Down beside the shelf or counter (the free floor nearest it, toward whoever is near), never into it.
				var land := StoreNav.free_floor(Vector3(position.x, 0, position.z), StoreNav.PET_R + 0.05, _nearest_player())
				if not StoreNav.active():
					land.x = clampf(land.x, AREA.position.x, AREA.end.x)
					land.z = clampf(land.z, AREA.position.y, AREA.end.y)
				if OS.get_cmdline_user_args().has("--log"):
					print("PETHOP %s from %s to %s clear=%s" % [pid, position, land, StoreNav.clear_at(land, StoreNav.PET_R)])
				var tw := create_tween()
				tw.tween_property(self, "position", (position + land) * 0.5 + Vector3(0, 0.4, 0), 0.2)
				tw.tween_property(self, "position", land, 0.2)
				_goal = land
		return true
	return false


## True when nothing solid (layer 1: buildings, towers, trees, walls) stands between two ground points.
const STUCK_BLINK := 1.2   # s walled off from where it is going before a following pet pops there


## One step of a straight walk along `d` (y ignored) at `speed`: never into a shelf or the counter, nor through
## the store's walls (StoreNav.step_ok). Blocked, it slides along whatever is in the way, else waits.
func _stride(d: Vector3, speed: float, delta: float) -> void:
	d.y = 0.0
	if d.length() < 0.0001:
		return
	var step := d.normalized() * minf(d.length(), speed * delta)
	for s: Vector3 in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		if s.length() > 0.0001 and StoreNav.step_ok(global_position, global_position + s):
			global_position += s
			_stuck = 0.0
			return
	_stuck += delta


func _clear_line(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.3, 0), b + Vector3(0, 0.3, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Waypoints between the shop floor and the west wing (its doorway, then the front of its aisle).
## Along the store's walkways (StoreNav, the same graph the staff use): onto the nearest walkway, along it,
## then to the spot. Never through a shelf or a wall.
func _plan_route() -> void:
	_route.clear()
	if position.distance_to(_goal) < 0.05:
		return
	var p := StoreNav.path(position, _goal)
	for i in p.size() - 1:   # the last point is the goal itself
		_route.append(p[i])


## The head turns toward the nearest player within LOOK_RANGE (up at their face when close), smoothly,
## while the body does whatever it does; otherwise it looks about a little on its own.
func _look(delta: float) -> void:
	if _head == null:
		return
	if is_puppet():   # where the host's pet looks (Queenie by the door, looking at her)
		var kp := 1.0 - exp(-10.0 * delta)
		_head.rotation.y = lerp_angle(_head.rotation.y, _net_head.x, kp)
		_head.rotation.x = lerp_angle(_head.rotation.x, _net_head.y, kp)
		return
	if is_sleeping():   # asleep: head settles down, follows no one
		var ks := 1.0 - exp(-3.0 * delta)
		_head.rotation.y = lerp_angle(_head.rotation.y, 0.0, ks)
		_head.rotation.x = lerpf(_head.rotation.x, 0.18, ks)
		return
	var yaw := sin(_t * 0.7 + float(pid.hash() % 7)) * 0.35   # idle: glancing around
	var pitch := 0.0
	var target := Vector3.INF
	if showroom:
		var cam := get_viewport().get_camera_3d() if get_viewport() else null
		if cam:
			target = cam.global_position
	elif get_tree() and get_tree().current_scene:
		var players := get_tree().current_scene.get_node_or_null("Players")
		if players:
			var bd := LOOK_RANGE
			for p in players.get_children():
				var q: Vector3 = (p as Node3D).global_position + Vector3(0, 1.4, 0)   # their face
				var dd := q.distance_to(global_position)
				if dd < bd:
					bd = dd
					target = q
	if target != Vector3.INF:
		var local := global_transform.affine_inverse() * target
		var flat := Vector2(local.x, local.z)
		var full := atan2(local.x, local.z)
		yaw = clampf(full, -HEAD_YAW, HEAD_YAW)
		# Standing still and you are off to the side or behind: the whole pet turns to face you.
		if not showroom and _wait > 0.0 and _store_act in ["wander", "nap"] and absf(full) > HEAD_YAW * 0.7 				and _trick_t <= 0.0 and get_parent() and not get_parent() is Player:
			rotation.y += clampf(full - yaw * 0.5, -1.0, 1.0) * (1.0 - exp(-2.5 * delta))
		pitch = clampf(atan2(local.y - 0.45, maxf(0.2, flat.length())), -0.2, HEAD_PITCH)
	var k := 1.0 - exp(-6.0 * delta)
	_head.rotation.y = lerp_angle(_head.rotation.y, yaw, k)
	_head.rotation.x = lerpf(_head.rotation.x, -pitch, k)


## Strike a resting pose (the pet panel's Pose tab; the showroom shows it).
func strike_pose(p: String) -> void:
	if _body == null or _trick_t > 0.0:
		return
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_body.scale = Vector3.ONE
	match p:
		"sit":
			_body.rotation.x = -0.28
			_body.position.y = -0.02
		"lie":
			_body.scale = Vector3(1.05, 0.72, 1.08)
			_body.position.y = -0.04
		"beg":
			_body.rotation.x = -0.75
			_body.position.y = 0.04


## A trick (PetRules.TRICKS): spin, sit pretty, roll over, high five, play dead.
func do_trick(t: String) -> void:
	if _body == null:
		return
	var tw := create_tween()
	_trick_t = 2.2
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	match t:
		"spin":
			tw.tween_property(self, "rotation:y", rotation.y + TAU, 0.9).set_trans(Tween.TRANS_SINE)
		"sit_pretty":
			tw.tween_property(_body, "rotation:x", -0.85, 0.3)
			tw.tween_interval(1.4)
			tw.tween_property(_body, "rotation:x", 0.0, 0.3)
		"roll":
			tw.tween_property(_body, "rotation:z", TAU, 1.0).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void: _body.rotation.z = 0.0)
		"high_five":
			tw.tween_property(_body, "rotation:x", -0.6, 0.25)
			tw.tween_property(_body, "position:y", 0.12, 0.15)
			tw.tween_property(_body, "position:y", 0.0, 0.15)
			tw.tween_interval(0.6)
			tw.tween_property(_body, "rotation:x", 0.0, 0.25)
		"play_dead":
			tw.tween_property(_body, "rotation:z", PI * 0.5, 0.35).set_trans(Tween.TRANS_BOUNCE)
			tw.tween_interval(1.3)
			tw.tween_property(_body, "rotation:z", 0.0, 0.4)
	tw.tween_callback(love)


## A player holds up this pet's treat (PetRules.treat_holder): come over, sit at their feet, look up and wait.
func _treat_frame(delta: float) -> bool:
	var holder := PetRules.treat_holder(GameState.s, pid)
	if holder == 0 or not get_tree().current_scene:
		return false
	var players := get_tree().current_scene.get_node_or_null("Players")
	var p := players.get_node_or_null(str(holder)) as Node3D if players else null
	if p == null or p.global_position.distance_to(global_position) > 14.0:
		return false
	var to_pet := global_position - p.global_position
	to_pet.y = 0.0
	var spot := p.global_position + (to_pet.normalized() if to_pet.length() > 0.01 else Vector3(0, 0, 1)) * 0.7
	spot.y = global_position.y
	var d := spot - global_position
	d.y = 0.0
	if d.length() > 0.12:
		_stride(d, 3.0, delta)
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-10.0 * delta))
		_body.position.y = absf(sin(_t * 13.0)) * 0.04
		_body.rotation.x = 0.0
	else:   # waiting, paws up, eyes on the treat
		var look := p.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), 1.0 - exp(-8.0 * delta))
		_body.rotation.x = lerpf(_body.rotation.x, -0.55, 0.2)
		_body.position.y = 0.02 + absf(sin(_t * 6.0)) * 0.02
	_route.clear()
	_goal = position
	return true


## Posing at an activity spot: curled up asleep with Zz's, paws up begging (hearts), or scratching the wall.
func _store_pose(delta: float, arrived: bool) -> void:
	if not arrived:
		return
	if has_meta("pose_t"):
		_wait = float(get_meta("pose_t"))
		remove_meta("pose_t")
	match _store_act:
		"nap":
			_body.scale = _body.scale.lerp(Vector3(1.08, 0.72, 1.08), 1.0 - exp(-4.0 * delta))
			_body.position.y = 0.0
			if _zzz == null:
				_zzz = Label3D.new()
				_zzz.text = "z z Z"
				_zzz.font_size = 40
				_zzz.outline_size = 6
				_zzz.modulate = Color("cfe6ff")
				_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				add_child(_zzz)
			_zzz.visible = true
			_zzz.position = Vector3(0.2, 0.75 + fmod(_t * 0.3, 0.3), 0)
			_zzz.modulate.a = 0.6 + 0.4 * sin(_t * 2.0)
		"beg":
			var p := _nearest_player()
			if p != Vector3.INF:
				var d := p - global_position
				rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-8.0 * delta))
			_body.rotation.x = lerpf(_body.rotation.x, -0.55, 1.0 - exp(-8.0 * delta))   # paws up
			_body.position.y = 0.06 + absf(sin(_t * 6.0)) * 0.05
			if fmod(_t, 1.2) < delta:
				_hearts = 0.9
		"scratch":
			rotation.y = lerp_angle(rotation.y, -PI * 0.5, 1.0 - exp(-8.0 * delta))
			_body.rotation.x = -0.6
			_body.position.y = 0.08 + sin(_t * 22.0) * 0.02
			if fmod(_t, 0.6) < delta:
				Snd.play(self, "take", global_position, -22.0)


func _end_store_pose() -> void:
	_body.scale = Vector3.ONE
	_body.rotation.x = 0.0
	_body.position.y = 0.0
	if _zzz:
		_zzz.visible = false


func _nearest_player() -> Vector3:
	var players := get_tree().current_scene.get_node_or_null("Players") if get_tree().current_scene else null
	var best := Vector3.INF
	var bd := INF
	if players:
		for p in players.get_children():
			var q: Vector3 = (p as Node3D).global_position
			var d := q.distance_to(global_position)
			var area: Rect2 = StoreNav.layout.rect if StoreNav.active() else AREA.grow(0.6)
			if d < bd and area.has_point(Vector2(q.x, q.z)):
				bd = d
				best = q
	return best


## The accessory on the pet's head (or neck), rebuilt when it changes; on the head node, so it turns with it.
func _show_acc(acc: String) -> void:
	_acc_shown = acc
	var old := find_child("Acc", true, false)
	if old:
		old.free()
	if acc == "":
		return
	var spot := PetAccModels.spot(pid, acc)
	var n := PetAccModels.build(acc)
	n.name = "Acc"
	n.scale.x = float(spot.eyes_w)
	n.position = spot.at
	if _head:   # the head pivots at the neck: its children are placed relative to that pivot
		n.position -= _head.position
		_head.add_child(n)
	else:
		_body.add_child(n)


## Outside the store: keep up while the owner moves; when the owner stands still, wander nearby on its own
## (walk, run, sniff, sit); blink back when too far (PetLife).
func _follow_life(delta: float) -> void:
	if _fetch_frame(delta):
		return
	var owner_pos := follow_target.global_position
	if owner_pos.distance_to(_owner_last) > 0.04:
		_owner_still = 0.0
	else:
		_owner_still += delta
	_owner_last = owner_pos
	if _owner_still == 0.0 and _hobby_t > 0.0:
		_end_hobby()   # the owner moves on: drop the hobby and keep up
	if PetLife.must_blink(global_position, owner_pos):
		global_position = owner_pos + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
		_body.scale = Vector3(0.2, 1.6, 0.2)
		create_tween().tween_property(_body, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
		_roam_goal = global_position
		return
	var side: Vector3 = {"cat": Vector3(-0.9, 0, -0.6), "dog": Vector3(0.9, 0, -0.6), "queenchie": Vector3(1.4, 0, 0.2), "chick": Vector3(0, 0, -1.2)}.get(pid, Vector3.ZERO)
	var goal: Vector3 = owner_pos + side
	var speed := 5.5
	var sitting := false
	if _dash_t > 0.0:
		_dash_t -= delta
		goal = _dash_to
		speed = 9.0
	elif _owner_still > 1.5:
		# Free time: roam around the owner.
		var to_goal := _roam_goal - global_position
		to_goal.y = 0
		if (to_goal.length() < 0.25 or _roam_goal.distance_to(owner_pos) > PetLife.ROAM + 1.0) and _hobby_t <= 0.0:
			_roam_wait -= delta
			sitting = _roam_kind in ["sit", "sniff"]
			if _roam_wait <= 0.0:
				var act := PetLife.next_activity(_rng, pid)
				_roam_kind = act.kind
				_roam_wait = float(act.sec)
				_hobby_t = 0.0
				_hobby_len = _roam_wait
				if _roam_kind in PetLife.HOBBY.values() and OS.get_cmdline_user_args().has("--log"):
					print("PETHOBBY %s %s %.1fs" % [pid, _roam_kind, _roam_wait])
				_body.scale = Vector3.ONE
				# A spot with a clear line from here (no house, tower or tree in the way); else stay put.
				for tries in 6:
					var g := PetLife.roam_goal(owner_pos, _rng)
					if _clear_line(global_position, g):
						_roam_goal = g
						break
		goal = _roam_goal
		speed = PetLife.move_speed(_roam_kind)
		if _roam_kind in PetLife.HOBBY.values() and to_goal.length() < 0.25 or _hobby_t > 0.0 and _roam_kind in PetLife.HOBBY.values():
			_hobby(delta)
			return
	var d: Vector3 = goal - global_position
	d.y = 0
	if d.length() > 0.3 and not sitting and _stuck > STUCK_BLINK:
		_stuck = 0.0
		global_position = StoreNav.free_floor(owner_pos + side, StoreNav.PET_R, owner_pos)   # walled off: it pops to the owner
		_body.scale = Vector3(0.2, 1.6, 0.2)
		create_tween().tween_property(_body, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	elif d.length() > 0.3 and not sitting:
		_stride(d, speed, delta)
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-8.0 * delta))
		_body.position.y = absf(sin(_t * (14.0 if speed > 2.0 else 9.0))) * (0.05 if speed > 2.0 else 0.03)
		_body.rotation.x = 0.0
	else:
		_body.position.y = lerpf(_body.position.y, -0.03 if _roam_kind == "sit" else 0.0, 0.2)
		_body.rotation.x = lerpf(_body.rotation.x, 0.28 if _roam_kind == "sniff" else (-0.15 if _roam_kind == "sit" else 0.0), 0.15)


## Run after a thrown ball (StoreInterior.throw_ball), unless grumpy or not in the mood (PetLife.wants_fetch).
func fetch(ball: Node3D, at: Vector3, thrower: Node3D) -> void:
	if is_grumpy() or not PetLife.wants_fetch(pid, _rng):
		return
	_fetch_ball = ball
	_fetch_back = thrower
	_fetch_at = at
	_fetch_state = "chase"
	_fetch_t = 0.0
	_end_hobby()


## The fetch game, while it runs (true = it moved the pet this frame). The first pet to reach the ball takes
## it in its mouth and brings it back to the thrower's feet; the others give up and sit.
func _fetch_frame(delta: float) -> bool:
	if _fetch_state == "":
		return false
	_fetch_t += delta
	if not is_instance_valid(_fetch_ball) or not is_instance_valid(_fetch_back) or _fetch_t > 20.0:
		_fetch_state = ""
		return false
	var goal := _fetch_at
	if _fetch_state == "chase":
		var held := str(_fetch_ball.get_meta("held_by", ""))
		if held != "" and held != pid:
			_fetch_state = ""          # someone else got it: sit and watch
			_roam_kind = "sit"
			_roam_wait = 1.5
			_roam_goal = global_position
			return false
		var fd := Vector2(global_position.x - _fetch_at.x, global_position.z - _fetch_at.z).length()
		if _fetch_t > 0.85 and fd < 0.4:
			_fetch_ball.set_meta("held_by", pid)
			_fetch_state = "bring"
			Snd.play(self, "bark" if pid in ["dog", "queenchie"] else "meow", global_position, -8.0)
			if OS.get_cmdline_user_args().has("--log"):
				print("PETFETCH %s got the ball t=%.1f" % [pid, _fetch_t])
	else:
		var back := _fetch_back.global_position
		goal = back
		_fetch_ball.global_position = to_global(_mouth())
		var bd := Vector2(global_position.x - back.x, global_position.z - back.z).length()
		if bd < 0.9:
			_fetch_ball.global_position = Vector3(global_position.x, back.y + 0.12, global_position.z) + (back - global_position) * Vector3(1, 0, 1) * 0.4
			_fetch_ball.set_meta("held_by", "done")
			_fetch_state = ""
			_roam_kind = "sit"
			_roam_wait = 2.0
			_roam_goal = global_position
			love()
			fetched.emit(pid, _fetch_back)
			if OS.get_cmdline_user_args().has("--log"):
				print("PETFETCH %s brought it back t=%.1f" % [pid, _fetch_t])
			return true
	var d: Vector3 = goal - global_position
	d.y = 0
	if d.length() > 0.05:
		_stride(d, float(PetLife.FETCH_SPEED.get(pid, 6.0)), delta)
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-10.0 * delta))
		_body.position.y = absf(sin(_t * 15.0)) * 0.06
		_body.rotation.x = 0.0
	return true


## Where the ball sits in the pet's mouth (pet space).
func _mouth() -> Vector3:
	return {"dog": Vector3(0, 0.42, 0.62), "queenchie": Vector3(0, 0.42, 0.62), "cat": Vector3(0, 0.26, 0.4)}.get(pid, Vector3(0, 0.2, 0.3))


## The pet's hobby at its spot (PetLife.HOBBY): zoomies, digging, a pounce or pecking.
func _hobby(delta: float) -> void:
	_hobby_t += delta
	match _roam_kind:
		"zoomies":   # fast little circles around the spot
			var a := _hobby_t * 4.5
			var pt := _roam_goal + Vector3(cos(a), 0, sin(a)) * 0.9
			var d := pt - global_position
			d.y = 0
			_stride(d, 5.5, delta)
			if d.length() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-12.0 * delta))
			_body.position.y = absf(sin(_t * 16.0)) * 0.07
		"dig":       # nose down, paws going, dirt flying back
			_body.rotation.x = 0.4
			_body.position.y = absf(sin(_t * 28.0)) * 0.02
			_dirt_cd -= delta
			if _dirt_cd <= 0.0:
				_dirt_cd = 0.12
				_dirt()
		"pounce":    # crouch, wiggle, leap forward
			if _hobby_t < 0.7:
				_body.scale = Vector3(1.05, 0.8, 1.05)
				_body.rotation.y = sin(_t * 30.0) * 0.08
			elif not has_meta("pounced"):
				set_meta("pounced", true)
				_body.scale = Vector3.ONE
				_body.rotation.y = 0.0
				var fwd := global_transform.basis.z * Vector3(1, 0, 1)
				var land := global_position + fwd.normalized() * 0.9
				if _clear_line(global_position, land):
					var tw := create_tween()
					tw.tween_property(self, "global_position", (global_position + land) * 0.5 + Vector3(0, 0.45, 0), 0.18)
					tw.tween_property(self, "global_position", land, 0.18)
					_roam_goal = land
		"peck":      # quick pecks at the ground
			_body.rotation.x = 0.5 if sin(_t * 14.0) > 0.3 else 0.05
	if _hobby_t >= _hobby_len:
		_end_hobby()


func _end_hobby() -> void:
	_hobby_t = 0.0
	if has_meta("pounced"):
		remove_meta("pounced")
	_body.scale = Vector3.ONE
	_body.rotation = Vector3.ZERO
	if _roam_kind in PetLife.HOBBY.values():
		_roam_kind = "walk"
		_roam_wait = 0.0


## A clump of dirt kicked up behind a digging dog.
func _dirt() -> void:
	var bit := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6b4a2b")
	bm.material = mat
	bit.mesh = bm
	get_tree().current_scene.add_child(bit)
	var back := -global_transform.basis.z * Vector3(1, 0, 1)
	var start := global_position + Vector3(0, 0.08, 0) + global_transform.basis.z * 0.25
	bit.global_position = start
	var end := start + back.normalized() * _rng.randf_range(0.4, 0.8) + Vector3(_rng.randf_range(-0.2, 0.2), -0.08, _rng.randf_range(-0.2, 0.2))
	var tw := bit.create_tween()
	tw.tween_property(bit, "global_position", (start + end) * 0.5 + Vector3(0, 0.3, 0), 0.15)
	tw.tween_property(bit, "global_position", end, 0.15)
	tw.tween_property(bit, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(bit.queue_free)


## Host only: the pet's night move (PetRules.FIGHT) when a creature is in reach and its cooldown is over.
func _night_ability(delta: float) -> void:
	if not multiplayer.is_server() or not PetRules.FIGHT.has(pid):
		return
	_bark_cd -= delta
	if _bark_cd > 0.0:
		return
	var f: Dictionary = PetRules.FIGHT[pid]
	var power := PetRules.fight_power(GameState.s, pid)
	var reach := float(f.range)
	if f.role == "cheer":
		# Heal the players close by (only when someone is hurt).
		var healed := false
		var players := get_tree().current_scene.get_node_or_null("Players")
		for p in (players.get_children() if players else []):
			if p.global_position.distance_to(global_position) < reach and int(p.get("hp")) < 100 and not bool(p.get("downed")):
				p.heal_by.rpc(int(power))
				healed = true
		if healed:
			_bark_cd = float(f.cooldown)
			act.rpc("cheer", global_position)
		return
	var enemies := get_tree().current_scene.get_node_or_null("Enemies")
	if enemies == null:
		return
	var list: Array = []
	var pts: Array = []
	for e in enemies.get_children():
		if e.visible and not e.health.is_dead():
			list.append(e)
			pts.append(e.global_position)
	var i := PetRules.nearest_within(global_position, pts, reach)
	if i < 0:
		return
	var target: Node3D = list[i]
	_bark_cd = float(f.cooldown)
	match str(f.role):
		"bark":
			for e in list:
				if e.global_position.distance_to(global_position) < reach:
					e.apply_status("freeze", 0.0, power)
		"distract":
			_dash_to = target.global_position
			_dash_t = 1.2
			for e in list:
				if e.global_position.distance_to(target.global_position) < 2.5:
					e.apply_status("slow", power, 2.5)
		"pounce":
			_dash_to = target.global_position
			_dash_t = 0.6
			var owner_id := int(str(follow_target.name)) if is_instance_valid(follow_target) and str(follow_target.name).is_valid_int() else 1
			target.apply_hit(int(power), owner_id, target.global_position + Vector3(0, 1, 0))
	act.rpc(str(f.role), target.global_position)


## Everyone: the pet's night move as seen and heard (sound, a hop, a little label over the creature).
@rpc("authority", "call_local", "unreliable")
func act(role: String, at: Vector3) -> void:
	if OS.get_cmdline_user_args().has("--log"):
		print("PETACT ", pid, " ", role, " t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	var sound: String = {"bark": "bark", "distract": "bark", "pounce": "meow", "cheer": "chirp"}.get(role, "bark")
	Snd.play(self, sound, global_position, 0.0)
	love()
	var word: String = {"bark": "WOOF!", "distract": "Over here!", "pounce": "Pounce!", "cheer": "+HP"}.get(role, "")
	var l := Label3D.new()
	l.text = word
	l.font_size = 40
	l.outline_size = 8
	l.modulate = Color("ffd166") if role != "cheer" else Color("7ee081")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	get_tree().current_scene.add_child(l)
	l.global_position = (at if role != "cheer" else global_position) + Vector3(0, 1.6, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y + 0.8, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9)
	tw.tween_callback(l.queue_free)


## Old name kept for the dog (other scripts may still call it).
@rpc("authority", "call_local", "unreliable")
func bark() -> void:
	Snd.play(self, "bark", global_position, 0.0)
	love()


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), c)


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)


## [body Node3D, tail Node3D]. Faces +Z.
## A round voxel blob: every voxel whose centre lies inside the ellipsoid (`r` radii), in two colors
## mixed in a fixed pattern so it reads fluffy.
static func _ball(m: VoxelMesher, center: Vector3, r: Vector3, c: Color, c2: Color) -> void:
	for x in range(floori(center.x - r.x), ceili(center.x + r.x)):
		for y in range(floori(center.y - r.y), ceili(center.y + r.y)):
			for z in range(floori(center.z - r.z), ceili(center.z + r.z)):
				var d := (Vector3(x, y, z) + Vector3.ONE * 0.5 - center) / r
				if d.length_squared() <= 1.0:
					m.add(Vector3i(x, y, z), c2 if (x + 2 * y + 3 * z) % 5 == 0 else c)


## [body, tail (null for the chick), head, lids] of `kind`: a copy of one template kept for the session. The
## shih tzu model takes ~50 ms to build on a PC; built fresh it stalled the loading screen (Queenchie on the
## cliff) and every pet walking into the store.
static func _build(kind: String) -> Array:
	var r := ModelTemplates.copy_of("pet:" + kind, _template.bind(kind), "body")
	return [r.body, r.tail, r.head, r.lids]


## Lines `kind`'s template up for the background worker (ShaderWarmup, at boot).
static func prebuild(kind: String) -> void:
	ModelTemplates.queue("pet:" + kind, _template.bind(kind))


static func _template(kind: String) -> Dictionary:
	var r := _make(kind)
	return {"body": r[0], "tail": r[1], "head": r[2], "lids": r[3]}


static func _make(kind: String) -> Array:
	# Queenchie and Queenie (the couple's real shih tzus) use the detailed fine-voxel model.
	if kind == "queenchie" or kind == "dog":
		return ShihTzuModel.build("queenchie" if kind == "queenchie" else "queenie")
	var body := Node3D.new()
	var tail := Node3D.new()
	var m := VoxelMesher.new()
	var t := VoxelMesher.new()
	var h := VoxelMesher.new()   # the head (its own node: it turns to look at you)
	var neck := Vector3.ZERO
	match kind:
		"cat":
			# Muning, chibi: a big round head on a small body, big shiny eyes, blush, a white muzzle and socks,
			# pink inner ears, a tabby tail with a curled tip (user: "polish the other pets make them cuter").
			var fur := Color("e8954a")
			var stripe := Color("c46f2a")
			var cream := Color("fbf1e0")
			var pink := Color("ff9fb0")
			_fill(m, Vector3i(-2, 2, -3), Vector3i(1, 5, 2), fur)                 # body
			_fill(m, Vector3i(-1, 2, 2), Vector3i(0, 4, 2), cream)                # chest
			for z in [-2, 0]:
				_fill(m, Vector3i(-2, 5, z), Vector3i(1, 5, z), stripe)
			for p in [Vector3i(-2, 0, -3), Vector3i(1, 0, -3), Vector3i(-2, 0, 1), Vector3i(1, 0, 1)]:
				m.add(p, cream)                                                    # white socks
				m.add(p + Vector3i(0, 1, 0), fur)
			_fill(h, Vector3i(-4, 4, 2), Vector3i(3, 10, 8), fur)                 # big round head
			for c in [Vector3i(-4, 4, 2), Vector3i(3, 4, 2), Vector3i(-4, 10, 2), Vector3i(3, 10, 2),
					Vector3i(-4, 4, 8), Vector3i(3, 4, 8), Vector3i(-4, 10, 8), Vector3i(3, 10, 8)]:
				h.add(c, stripe.lerp(fur, 0.5))                                    # softened corners
			for x in [-1, 0]:
				_fill(h, Vector3i(x, 10, 3), Vector3i(x, 10, 6), stripe)          # tabby marks on top
			for side in [-1, 1]:
				var x0 := -4 if side < 0 else 1                                    # ears: 3 wide, then 2, then 1
				_fill(h, Vector3i(x0, 11, 4), Vector3i(x0 + 2, 11, 5), fur)
				_fill(h, Vector3i(x0 + (0 if side < 0 else 1), 12, 4), Vector3i(x0 + (1 if side < 0 else 2), 12, 5), fur)
				h.add(Vector3i(x0 if side < 0 else x0 + 2, 13, 4), fur)
				h.add(Vector3i(x0 + 1, 11, 5), pink)                               # inner ear
			for ex in [-3, 1]:                                                     # 2x2 eyes with a glint
				_fill(h, Vector3i(ex, 6, 8), Vector3i(ex + 1, 7, 8), Color("2a1d17"))
				h.add(Vector3i(ex, 7, 8), Color.WHITE)
			_fill(h, Vector3i(-1, 4, 8), Vector3i(0, 5, 9), cream)                # muzzle
			_fill(h, Vector3i(-1, 5, 9), Vector3i(0, 5, 9), pink)                 # nose
			h.add(Vector3i(-4, 5, 8), pink)                                        # blush
			h.add(Vector3i(3, 5, 8), pink)
			neck = Vector3(0, 5, 2)
			for k in 6:
				t.add(Vector3i(0, k, 0), stripe if k % 2 == 0 else fur)
			t.add(Vector3i(0, 6, 1), stripe)                                       # curled tip
			t.add(Vector3i(0, 6, 2), cream)
			tail.position = Vector3(0, 5, -3) * V
		"dog", "queenchie":
			# Shih tzu: long fluffy coat, round flat face, big dark eyes, little tongue,
			# harness (Queenchie: light golden with a red harness; Queenie: dark charcoal with a lime one).
			var light := kind == "queenchie"
			var fur := Color("c9995c") if light else Color("3a332e")
			var fur2 := Color("e3c08a") if light else Color("5a4e45")
			var tips := Color("b3834a") if light else Color("2a2522")
			var harness := Color("d8352f") if light else Color("c8e04a")
			_fill(m, Vector3i(-3, 2, -4), Vector3i(2, 6, 3), fur)                 # body
			for x in [-4, 3]:
				_fill(m, Vector3i(x, 0, -4), Vector3i(x, 5, 3), tips)             # long coat drapes
			for p in [Vector3i(-3, 0, -4), Vector3i(2, 0, -4), Vector3i(-3, 0, 2), Vector3i(2, 0, 2)]:
				_fill(m, p, p + Vector3i(0, 1, 0), fur2)                          # paws peeking out
			_fill(m, Vector3i(-3, 4, -1), Vector3i(2, 6, 1), harness)             # harness band
			m.add(Vector3i(-1, 6, 3), harness)
			_fill(m, Vector3i(-4, 5, 3), Vector3i(3, 11, 7), fur)                 # big fluffy head
			_fill(m, Vector3i(-3, 6, 8), Vector3i(2, 9, 8), fur2)                 # flat face
			for x in [-5, 4]:
				_fill(m, Vector3i(x, 4, 4), Vector3i(x, 10, 6), tips)             # ears hanging long
			m.add(Vector3i(-2, 9, 9), Color("120d0c"))                             # eyes
			m.add(Vector3i(1, 9, 9), Color("120d0c"))
			m.add(Vector3i(-2, 10, 9), Color("ffffff"))
			_fill(m, Vector3i(-1, 7, 9), Vector3i(0, 8, 9), Color("120d0c"))      # nose
			m.add(Vector3i(0, 6, 9), Color("ff7a8a"))                              # tongue
			_fill(t, Vector3i(0, 0, 0), Vector3i(0, 3, 0), fur2)                  # plume tail
			_fill(t, Vector3i(-1, 3, 0), Vector3i(1, 4, 1), fur2)
			tail.position = Vector3(0, 6, -4) * V
		_:
			# Sisiw: tiny and plain on purpose (user: "make the chick cute less details the cuter the tinier"):
			# one soft yellow, a round head on a round body, bead eyes, a beak, blush and two feet. No wings,
			# no speckle. About 9 voxels tall (it was 12). Eyes and beak sit on the x = -0.5 middle line.
			var y := Color("ffd94f")
			_ball(m, Vector3(-0.5, 2.4, -0.2), Vector3(2.6, 2.3, 2.3), y, y)     # body
			_ball(h, Vector3(-0.5, 5.5, 0.5), Vector3(2.2, 2.0, 2.0), y, y)      # head
			h.add(Vector3i(-1, 8, 0), Color("ffe680"))                          # one tuft feather
			h.add(Vector3i(-1, 5, 3), Color("f29b20"))                          # beak
			h.add(Vector3i(-3, 5, 1), Color("ffa0a8"))                          # blush
			h.add(Vector3i(1, 5, 1), Color("ffa0a8"))
			neck = Vector3(-0.5, 4.5, 0.3)
			m.add(Vector3i(-2, 0, 1), Color("f29b20"))                          # feet
			m.add(Vector3i(0, 0, 1), Color("f29b20"))
			tail = null
	_mesh(body, m)
	if tail:
		_mesh(tail, t)
		body.add_child(tail)
	var head := Node3D.new()
	head.name = "Head"
	head.position = neck * V
	var hm := Node3D.new()
	hm.position = -neck * V
	_mesh(hm, h)
	head.add_child(hm)
	body.add_child(head)
	if kind == "chick":   # bead eyes smaller than a voxel, each with a glint: whole black voxels read as sunglasses
		for ex in [-1.5, 0.5]:
			for part in [[Vector3(ex, 6.5, 3.05), Vector3(0.75, 0.9, 0.12), Color("2a1d17")], [Vector3(ex + 0.18, 6.75, 3.12), Vector3(0.28, 0.28, 0.06), Color("ffffff")]]:
				var eye := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = (part[1] as Vector3) * V
				var em := StandardMaterial3D.new()
				em.albedo_color = part[2]
				bm.material = em
				eye.mesh = bm
				eye.position = (part[0] as Vector3) * V
				hm.add_child(eye)
	# Eyelids over each eye (hidden until a blink or sleep): [voxel center of the eye's front, lid color].
	var lids: Array = []
	# [left eye front centre, right, lid color, lid size]: the cat's eyes are 2x2, the chick's are single beads.
	var eyes: Array = [[Vector3(-2.0, 7.0, 9.0), Vector3(2.0, 7.0, 9.0), Color("e8954a"), Vector3(2.2, 2.2, 0.4)]] if kind == "cat" \
		else [[Vector3(-1.5, 6.5, 3.0), Vector3(0.5, 6.5, 3.0), Color("ffd94f"), Vector3(1.2, 1.2, 0.4)]]
	for e in eyes:
		for k in 2:
			lids.append(PetEyes.lid(hm, e[k], e[3], V, e[2]))
	return [body, tail, head, lids]
