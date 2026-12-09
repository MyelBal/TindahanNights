class_name Player
extends CharacterBody3D
## A player avatar. Node name = peer id. The owning peer moves it; NetFeed sends its position, aim and moving
## flag to the other peer in the network tick, which draws it through NetInterp (net_sample, _follow_net).
## Shots are requested from the host, which spawns bullets and applies damage.

const SPEED := 6.0
const SHOOT_COOLDOWN := 0.15
const GRAVITY := 20.0
const SNAP_DIST := 4.0
const MODEL_SCALE := 1.25

@export var net_pos := Vector3.ZERO
@export var aim_yaw := 0.0
## Up/down aim in radians (+ up), synced: the arms and head follow it on every peer.
@export var aim_pitch := 0.0
var auto_fire := false   # test: keep the trigger held (--hold-fire)
var _pat_holster := 0.0  # seconds the gun stays put away (petting in combat)
var ads := false         # first person: aiming down the sights (right mouse held)
var test_ads := false    # test: hold the sights (--ads)
var _ads_k := 0.0        # 0..1 into the sights (smoothed)
var _kick := Vector2.ZERO   # the view offset recoil adds (pitch, yaw), separate from where you aim
var _spray_rng := RandomNumberGenerator.new()


## Is this player's aim steadied right now (sights in first person, a Ctrl lock in third person)?
func is_aimed() -> bool:
	return (ads and fps and fps_combat) or (not fps and _lock_valid())


## The current spread cone in degrees for the equipped gun.
func spread_cone() -> float:
	return GunRules.cone(gun, int(_owned().get(gun, {"level": 1}).level), is_aimed(), moving)
@export var moving := false
@export var hp := 100
@export var downed := false
@export var gun := "pistol"
var ammo := -1
var reload_t := 0.0
var melee_cd := 0.0
var _whirl := 0.0   # Ipo-ipo (V): 1 -> 0 through the spin
var slippers := 3          # tsinelas left to throw (G)
var slipper_t := 0.0       # time to the next one coming back
var kidlat_cd := 0.0       # Kidlat lightning (L) cooldown
## Kidlat aim mode (L): a marker follows the middle of the screen and slides onto creatures; left click casts.
var kidlat_aiming := false
var kidlat_force := Vector3.INF   # tests: where the marker goes instead of the screen middle
var _kidlat_point := Vector3.ZERO
var _kidlat_snap := false
var _kidlat_mark: Node3D
var _mark_lv := 0
var _rmb_was := false
var _cast := 0.0           # the Kidlat cast, 1 -> 0: the left arm up to the sky, then thrown down
var _dash_speed := 22.0
var dash_cd := 0.0
var sprinting := false
var _last_carry := ""
var heal_cd := 0.0
var _dash_t := 0.0
# Netcode step 1 (docs/NETCODE.md): this tick's controls, sent to the host by a joined player.
var _in_move := Vector2.ZERO   # world-space move this tick (length <= 1)
var _in_jump := false
var _in_sprint := false        # sprint that counts this tick (not on a ride)
var _in_dash := false          # a dash tick
var _in_moved := false         # owner: the body stepped on this tick's input (not downed, not riding behind)
var _in_base := 0.0            # owner: the walking speed it stepped with
# Netcode steps 3-4, opt-in with --net-auth on both peers until a two-window test passes (docs/NETCODE.md):
# the host moves a joined player from its inputs and sends back where it ended up; the player predicts its
# own moves and corrects to the host's answer.
var _rec := NetReconcile.new() # owner: inputs moved on, not yet confirmed
var _host_state: Array = []    # owner: the newest host state, applied at the next physics tick
var _tp_seq := 0               # owner: the last input sent before a teleport (states up to it are stale)
var net_fixes := 0             # owner: corrections taken (for SNAPLOG lines)
var _in_queue: Array = []      # host: inputs taken, waiting to be run
var _in_done_seq := 0          # host: the newest input run
var _state_tick := 0
var _host_dash_t := 0.0        # host: its own dash timer and cooldown for this player (SkillRules "dash")
var _host_dash_cd := 0.0
var _interp := NetInterp.new()   # others: the partner's path from NetFeed, drawn a little behind
static var _auth_flag := -1


static func net_auth() -> bool:
	if _auth_flag < 0:
		_auth_flag = 1 if OS.get_cmdline_user_args().has("--net-auth") else 0
	return _auth_flag == 1
var _in_seq := 0               # owner: the last sequence number sent
var _in_recent: Array = []     # owner: the last PlayerInput.REDUNDANCY inputs, resent with each packet
var in_last_seq := 0           # host: the newest input taken from this player
var in_latest: Array = []      # host: that input
var in_taken := 0              # host: inputs taken (for NETIN lines)
var in_packets := 0            # host: packets received
## "him" or "her". Set by the owning peer from its menu choice; synced so both see the same look.
@export var look_id := "":
	set(v):
		if v == look_id:
			return
		look_id = v
		if is_inside_tree():
			_rebuild_model.call_deferred()

## The name this player typed (Host / Join screen); set by the owning peer, synced like look_id. Every peer
## cleans it (NameRules) before showing it, since it comes over the network.
@export var display_name := "":
	set(v):
		display_name = NameRules.clean(v)
		_show_tag()

## Set by the owning peer once its game is open (its loading screen done, its player placed). Until then the
## other peers keep this player hidden and out of the way: a partner still on the loading screen stood at the
## spawn point outside (user test 2026-11-27). Synced like display_name.
@export var arrived := false:
	set(v):
		var was := arrived
		arrived = v
		_show_arrival()
		if v and not was and is_node_ready() and not is_multiplayer_authority():
			arrived_now.emit()
signal arrived_now

## The tower this player is about to place at night (the build hologram) and where it floats; "" when not
## placing. Set by the owner, synced, so the partner sees it as a ghost in this player's color (World).
@export var ghost := ""
@export var ghost_at := Vector3.ZERO

const FPS_SPEED := 3.6
const EYE_HEIGHT := 1.62
const INTERACT_RANGE := 3.2
const LOOK_SENS := 0.0025
const INTERACT_LAYER := 256  # same as StoreInterior.INTERACT_LAYER

signal hovered_changed(kind: String, pid: String)
signal hurt(amount: int)

const HP_MAX := 100
var _angels_used := 0   # Guardian Angels spent tonight (BlessDirector clears it at each build phase)
const REVIVE_SEC := 1.5
const REVIVE_RANGE := 1.8
const SOLO_REVIVE_SEC := 6.0

var bot := false  # automated input for tests
## First-person (store) vs third-person (night). Set by the world on phase changes.
var fps := false
## First person in a fight (night, forest): look with the mouse, shoot where you look (key T).
var fps_combat := false
## True while a store panel (payment, summary) is open: no look/move.
var locked := false
## Night build mode: the mouse picks pads/towers instead of shooting.
var build_mode := false
var fps_cam: Camera3D
var fp_arms: FPArms
var hover_point := Vector3.INF
var _gun_shown := ""
var _muzzle: Node3D
## Lock-on (Ctrl): the creature the aim and camera follow.
var lock_target: Node3D
## The lock is on (Ctrl) and carries over: when the locked creature dies, it moves to the next (LockRules),
## until Ctrl again. Stays on with nothing to lock, and takes the next creature that comes into reach.
var lock_chain := false
var _lock_lost_t := 99.0   # seconds since the chained lock last had a live creature
var _rmb_lock_was := false # third person: the right button was held last tick
var _lock_retry := 0.0
var aiming := false
var _pat_target: StaticBody3D
var _react: Label3D
var _react_t := 0.0
## The reaction's motion this frame (ReactionRules.motion): the model plays it, and the patted player's own
## first-person view hops, tilts and turns with it.
var _react_motion := Vector4.ZERO


## While patted the player is held still (the partner's hand is on their head); the view still looks around.
func held() -> bool:
	return _react_t > 0.0
var _react_mood := ""
var _pats: Array[float] = []
var _still_t := 0.0
var hovered_kind := ""
var hovered_pid := ""
var _wiped := false   # downed: at some point nobody was left standing (DownRules.can_get_up_alone)
var revive_progress := 0.0  # 0..1 while holding F next to a downed partner
var _since_hurt := 99.0
var _down_t := 0.0
var _flash := 0.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _cooldown := 0.0
var _aim := Vector3(0, 0, 1)
var _model: Node3D
var _t := 0.0
var _phase := 0.0
var _walk := 0.0  # 0 idle .. 1 full walk, eased
var _recoil := 0.0
## The crosshair hit marker (HitMarker kinds): set when your own shot lands, drawn and faded by the HUD.
var marker_kind := ""
var marker_age := 99.0


## Your own bullet landed on a creature (called by Bullet on the shooter's peer).
func mark_hit(zone: String, killed: bool) -> void:
	var kind := HitMarker.kind_for(zone, killed)
	if marker_age < HitMarker.FADE and marker_kind == "kill" and kind != "kill":
		return   # a kill flash is not overwritten by a pellet from the same volley
	marker_kind = kind
	marker_age = 0.0


func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	net_pos = position
	collision_layer = 2
	collision_mask = 1 | 4 | 1024   # 1024: StoreRoof.RAIL_LAYER (a literal: this script loads in tests without the store's)
	if is_multiplayer_authority():
		look_id = get_tree().root.get_node("Game").my_look
		display_name = get_tree().root.get_node("Game").my_name
	if _model == null:
		_rebuild_model()
	fps_cam = Camera3D.new()
	fps_cam.name = "FPSCam"
	fps_cam.fov = 70.0
	fps_cam.near = 0.05
	fps_cam.position = Vector3(0, EYE_HEIGHT, 0)
	add_child(fps_cam)
	# Clickable head for your partner (pats). Not on layer 1, so it blocks nothing.
	_pat_target = StaticBody3D.new()
	_pat_target.collision_layer = INTERACT_LAYER
	_pat_target.collision_mask = 0
	_pat_target.set_meta("kind", "partner")
	_pat_target.set_meta("pid", name)
	var pcs := CollisionShape3D.new()
	var pbs := BoxShape3D.new()
	pbs.size = Vector3(0.7, 1.9, 0.7)
	pcs.shape = pbs
	pcs.position = Vector3(0, 0.95, 0)
	_pat_target.add_child(pcs)
	add_child(_pat_target)
	_react = Label3D.new()
	_react.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_react.font_size = 34
	_react.outline_size = 10
	_react.pixel_size = 0.0012
	_react.fixed_size = true
	_react.no_depth_test = true
	_react.modulate = Color("ff9ad5")
	_react.position = Vector3(0, 2.2, 0)
	_react.visible = false
	add_child(_react)
	if is_multiplayer_authority():
		var lk: Dictionary = CharacterBuilder.LOOKS.get(look_id if look_id != "" else "him", CharacterBuilder.LOOKS.him)
		fp_arms = FPArms.new()
		fp_arms.name = "Arms"
		fps_cam.add_child(fp_arms)
		fp_arms.setup(lk.skin, lk.shirt)
		fp_arms.visible = false
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = _tag_text()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.0011
	tag.fixed_size = true  # same size near or far (first person in the store)
	tag.position = Vector3(0, 2.75, 0)
	tag.modulate = Color("fff4d6")
	add_child(tag)
	_show_arrival()


## Someone else's player that has not arrived yet: not drawn, not solid, not pattable.
func _show_arrival() -> void:
	if not is_inside_tree():
		return
	var here := arrived or is_multiplayer_authority()
	visible = here
	collision_layer = 2 if here else 0
	if _pat_target:
		_pat_target.collision_layer = INTERACT_LAYER if here else 0


func _physics_process(delta: float) -> void:
	_t += delta
	_cast = move_toward(_cast, 0.0, delta / 0.6)   # here, not in _animate: shooting waits on it, model or not
	if is_multiplayer_authority():
		if not _host_state.is_empty():
			_take_host_state()
		if downed and safe_phase(str(_state().get("phase", ""))):
			restore("safe phase")   # a missed event never leaves anyone lying in the store or a memory
		_local_control(delta)
		net_pos = global_position
		if net_auth() and not multiplayer.is_server():
			_send_input()   # only --net-auth uses them: 60 packets a second the host would only count
	elif net_auth() and multiplayer.is_server():
		_host_sim(delta)
	else:
		_follow_net(delta)
	if not is_multiplayer_authority():
		_part_names(delta)
	_animate(delta)
	_animate_reaction(delta)
	if _flash > 0.0 or downed:
		_flash = maxf(0.0, _flash - delta)
		_set_flash(_flash / 0.15 * 0.8)


## Switch view mode. `face_yaw` = where to look when entering first person.
func set_fps(on: bool, face_yaw := PI, combat := false) -> void:
	fps = on
	fps_combat = on and combat
	if fp_arms and not on:
		fp_arms.visible = false
	if not on and (hovered_kind != "" or hovered_pid != ""):
		hovered_kind = ""
		hovered_pid = ""
		hovered_changed.emit("", "")
	if on:
		_look_yaw = face_yaw
		_look_pitch = -0.1
	if is_multiplayer_authority():
		_model.visible = not on
		get_node("Tag").visible = not on
		if on:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if locked else Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_locked(on: bool) -> void:
	locked = on
	if is_multiplayer_authority() and fps:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func teleport(pos: Vector3) -> void:
	global_position = pos
	net_pos = pos
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	if net_auth() and is_multiplayer_authority() and not multiplayer.is_server() and _net_connected():
		# The host must jump too, or its next answers would pull me back to where I was.
		_rec.clear()
		_host_state.clear()
		_tp_seq = _in_seq
		_net_teleport.rpc_id(1, pos, _in_seq)


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or not fps or locked:
		return
	var touch := _touch_mode()
	if _store_click() and _click_mode_input(event):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not touch:
		add_look(event.relative * float(get_tree().root.get_node("Game").mouse_sens))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Touch: a tap on the world is not a click on what the crosshair is on (the USE button is).
		if touch:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif not fps_combat:  # in a fight the left button shoots (the "shoot" action)
			_use()
	elif event.is_action_pressed("pet_carry") and not fps_combat:
		_pet_carry_key()
	elif event.is_action_pressed("aim") and not fps_combat and hovered_kind == "pet":
		get_tree().current_scene.store_interact("pet_wear", hovered_pid)
	elif event.is_action_pressed("interact"):
		if fps_combat:
			_combat_pat_try()
		else:
			_use()


## The store by point and click (PC setting, Game.store_click): the mouse stays free, the left button uses what
## is under it, the right button held turns the view (a right click on a pet, without turning, dresses it).
## True when the event was this mode's.
var _turn_drag := 0.0

func _click_mode_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_use()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_turn_drag = 0.0
		elif _turn_drag < 6.0 and hovered_kind == "pet":
			get_tree().current_scene.store_interact("pet_wear", hovered_pid)
		return true
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_turn_drag += event.relative.length()
		add_look(event.relative * float(get_tree().root.get_node("Game").mouse_sens))
		return true
	return false


## Point and click in the store: the PC setting is on, it is the store's first person (not a fight) and no
## finger plays (the phone taps instead: use_at).
func _store_click() -> bool:
	var g := get_node_or_null("/root/Game") if is_inside_tree() else null
	return g != null and bool(g.get("store_click")) and fps and not fps_combat and not _touch_mode()


## The phone: a tap on the store (TouchHud) uses what is under the finger, not what the centre faces.
## True when there was something there to use.
func use_at(screen: Vector2) -> bool:
	if not fps or fps_combat or fps_cam == null:
		return false
	_hover_from(screen)
	_use()
	return hovered_kind != ""


## Turn the first-person view by `rel` (mouse pixels times the sensitivity setting; the touch look pad sends
## its drag the same way).
func add_look(rel: Vector2) -> void:
	_look_yaw -= rel.x * LOOK_SENS
	_look_pitch = clampf(_look_pitch - rel.y * LOOK_SENS, -1.35, 1.35)


## The phone controls are on (Touch autoload; absent in tests that run the player alone).
func _touch_mode() -> bool:
	var t := get_node_or_null("/root/Touch") if is_inside_tree() else null
	return t != null and bool(t.active)


## P in the store: pick up the pet you are looking at, or put down the one you hold where you look
## (the floor, the counter, a shelf).
## The shared game state (looked up: this script also loads in tests without autoloads).
func _state() -> Dictionary:
	var gs := get_tree().root.get_node_or_null("GameState") if is_inside_tree() else null
	return gs.s if gs else {}


func _pet_carry_key() -> void:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null:
		return
	if PetRules.carrying(gs.s, name.to_int()) != "":
		var at := _pet_drop_spot()
		gs.request("pet_drop", [at.x, at.y, at.z])
	elif hovered_kind == "pet":
		gs.request("pet_pick", [hovered_pid])


## Where P puts the held pet down: the top of the shelf, counter or rack you look at (or the side of one, if
## its top is in reach), else the free floor where you look. The gold ring shows it before you press P (user:
## "i still cant find it easy to place them on over things").
func _pet_drop_spot() -> Vector3:
	var from := fps_cam.global_position
	var to := from - fps_cam.global_transform.basis.z * 3.5
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(q)
	var at: Vector3 = hit.position if not hit.is_empty() else Vector3(to.x, 0.0, to.z)
	if not hit.is_empty() and Vector3(hit.normal).y < 0.5:
		# The side of a shelf, counter or rack: put it on top of that solid if the top is within reach.
		var probe_x: Vector3 = Vector3(hit.position) - Vector3(hit.normal) * 0.18
		var down := PhysicsRayQueryParameters3D.create(Vector3(probe_x.x, 2.6, probe_x.z), Vector3(probe_x.x, -0.1, probe_x.z), 1)
		down.exclude = [get_rid()]
		var top := space.intersect_ray(down)
		if not top.is_empty() and Vector3(top.normal).y > 0.5 and float(top.position.y) <= 2.45:
			at = top.position
		else:   # a wall: on the floor in front instead
			at = global_position + (-fps_cam.global_transform.basis.z * Vector3(1, 0, 1)).normalized() * 0.8
			at.y = 0.0
	elif hit.is_empty():
		at.y = 0.0
	if at.y < 0.05:   # on the floor: where the whole pet fits, clear of shelves and the counter
		at = StoreNav.free_floor(at, StoreNav.PET_R, global_position)
	return at


var _drop_ring: MeshInstance3D
var _pet_was := ""   # the pet I held last frame
var _ring_t := 0.0


## The gold ring on the spot a held pet would go (INF hides it). Local player only.
func _show_drop_ring(at: Vector3) -> void:
	if at == Vector3.INF:
		if _drop_ring:
			_drop_ring.visible = false
		return
	if _drop_ring == null:
		_drop_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.23
		tm.rings = 24
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.82, 0.4, 0.85)
		tm.material = m
		_drop_ring.mesh = tm
		_drop_ring.scale = Vector3(1, 0.15, 1)
		_drop_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(_drop_ring)
	_drop_ring.visible = true
	_drop_ring.global_position = at + Vector3(0, 0.03, 0)
	var k := 1.0 + sin(_t * 6.0) * 0.08   # a gentle pulse so it reads as "here"
	_drop_ring.scale = Vector3(k, 0.15, k)


func _use() -> void:
	if hovered_kind != "":
		get_tree().current_scene.store_interact(hovered_kind, hovered_pid)


## Auto-jump check: something solid right ahead at shin height, nothing at head height (a step or curb).
## Equip an owned gun (hotbar click or 1-4).
func switch_gun(g: String) -> void:
	if _owned().has(g) and gun != g:
		gun = g
		ammo = int(_gun_stats().mag)
		reload_t = 0.0
		Snd.play(self, "click", null, -6.0)


func _step_ahead(dir: Vector3) -> bool:
	if dir.length() < 0.1:
		return false
	var space := get_world_3d().direct_space_state
	var base := global_position
	var low := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.2, 0), base + Vector3(0, 0.2, 0) + dir * 0.7, 1)
	low.exclude = [get_rid()]
	var high := PhysicsRayQueryParameters3D.create(base + Vector3(0, PlayerMotion.STEP_MAX + 0.15, 0),
		base + Vector3(0, PlayerMotion.STEP_MAX + 0.15, 0) + dir * 0.9, 1)
	high.exclude = [get_rid()]
	return PlayerMotion.should_auto_jump(true, true, not space.intersect_ray(low).is_empty(), space.intersect_ray(high).is_empty())


func _fps_control(delta: float) -> void:
	var input := Vector2.ZERO
	if not locked:
		if not held():
			input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var look := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		_look_yaw -= look.x * 2.6 * delta
		_look_pitch = clampf(_look_pitch - look.y * 2.0 * delta, -1.35, 1.35)
	# Hold Shift to sprint (not while aiming down the sights; C dashes in a fight), Space to jump, small
	# steps hopped automatically: the same moves as in third person.
	sprinting = not bot and not locked and not ads and Input.is_action_pressed("sprint") and input.length() > 0.1
	var w := input.rotated(-_look_yaw) * (0.55 if ads else 1.0)   # slower while aiming down the sights
	_in_move = w.limit_length(1.0)
	_in_sprint = sprinting
	_in_jump = not locked and not bot and not held() and Input.is_action_just_pressed("jump")
	_own_step(FPS_SPEED, delta)
	moving = input.length() > 0.1
	aim_yaw = _look_yaw + PI
	_kick = GunRules.recover(_kick, delta)
	# The kick moves the view only, so shots follow it from the next frame; a reaction nods, turns and tilts it.
	fps_cam.rotation = Vector3(_look_pitch + _kick.x - _react_motion.z * 0.6, _look_yaw + _kick.y + _react_motion.w * 0.6, -_react_motion.y * 0.5)
	if fp_arms:
		fp_arms.visible = true
		var gs := get_tree().root.get_node_or_null("GameState")
		var carry: String = gs.s.get("carrying", {}).get(name, "") if gs else ""
		fp_arms.set_carry(carry, carry == "" and _last_carry != "" and gs.s.get("last_stock", "") == _last_carry)
		_last_carry = carry
		var pet := PetRules.carrying(gs.s, name.to_int()) if gs else ""
		fp_arms.set_pet(pet != "")
		if pet != _pet_was:   # picked up or put down: the prompt changes even if what I look at did not
			_pet_was = pet
			hovered_changed.emit(hovered_kind, hovered_pid)
		_ring_t -= delta
		if pet == "" or _ring_t <= 0.0:   # the spot search is a few rays and a floor scan: 10 times a second is plenty
			_ring_t = 0.1
			_show_drop_ring(_pet_drop_spot() if pet != "" else Vector3.INF)
	fps_cam.position.y = EYE_HEIGHT + absf(sin(_t * 9.0)) * 0.025 * float(moving) + _react_motion.x
	_still_t = 0.0 if moving else _still_t + delta
	if not fps_combat:
		_update_hover()


func _update_hover() -> void:
	_hover_from(get_viewport().get_mouse_position() if _store_click() else Vector2.INF)


## What is in reach under screen point `at` (INF: the middle of the view): hovered_kind / pid, hover_point.
func _hover_from(at: Vector2) -> void:
	var from := fps_cam.global_position
	var dir := -fps_cam.global_transform.basis.z
	if at != Vector2.INF:
		from = fps_cam.project_ray_origin(at)
		dir = fps_cam.project_ray_normal(at)
	var to := from + dir * INTERACT_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, INTERACT_LAYER)
	if _pat_target:
		q.exclude = [_pat_target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	hover_point = hit.position if not hit.is_empty() else Vector3.INF
	var kind := ""
	var pid := ""
	if not hit.is_empty():
		kind = hit.collider.get_meta("kind", "")
		pid = hit.collider.get_meta("pid", "")
	if kind != hovered_kind or pid != hovered_pid:
		hovered_kind = kind
		hovered_pid = pid
		hovered_changed.emit(kind, pid)


## The name over the head: "You" on your own, the partner's name (or "Partner") on theirs.
func _tag_text() -> String:
	return "You" if is_multiplayer_authority() else NameRules.shown(display_name)


const NAME_LINE := 48.0   # a name's height in its label's pixels, with a little air


## How far to raise the partner's name (label pixels, down is negative) so it clears yours. `gap`: where theirs is from
## yours on the screen (y down), `reach`: half of both names' widths together.
static func name_lift(gap: Vector2, reach: float) -> float:
	if absf(gap.x) >= reach or absf(gap.y) >= NAME_LINE:
		return 0.0
	return NAME_LINE + gap.y if gap.y <= 8.0 else gap.y - NAME_LINE   # (8: level names pick up, and stay there)


## Both players on one spot (the door at nightfall): the partner's name moves a line away from yours.
func _part_names(delta: float) -> void:
	var tag := get_node_or_null("Tag") as Label3D
	var mine := get_parent().get_node_or_null("%d/Tag" % multiplayer.get_unique_id()) as Label3D
	var cam := get_viewport().get_camera_3d()
	if tag == null or mine == null or cam == null:
		return
	var want := 0.0
	if mine.is_visible_in_tree() and not cam.is_position_behind(mine.global_position) and not cam.is_position_behind(tag.global_position):
		# One label pixel on the screen (a fixed_size label is drawn as if 1 m away).
		var px := get_viewport().get_visible_rect().size.y * tag.pixel_size / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
		var gap := (cam.unproject_position(tag.global_position) - cam.unproject_position(mine.global_position)) / px
		var font := ThemeDB.fallback_font
		var wide := font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x \
			+ font.get_string_size(mine.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mine.font_size).x
		want = name_lift(gap, wide * 0.5 + 10.0)
	tag.offset.y = lerpf(tag.offset.y, want, 1.0 - exp(-10.0 * delta))


func _show_tag() -> void:
	var tag := get_node_or_null("Tag") as Label3D
	if tag:
		tag.text = _tag_text()


## Someone patted this player's head: every peer shows the reaction bubble and plays the reaction.
@rpc("any_peer", "call_local", "reliable")
func patted(mood: String, text: String) -> void:
	if OS.get_cmdline_user_args().has("--log"):
		print("PATTED %s mood=%s on peer %d" % [name, mood, multiplayer.get_unique_id()])
	_react_mood = mood
	_react_t = ReactionRules.REACT_SEC
	_react.text = text
	_react.modulate = {"worried": Color("ffd166"), "teary": Color("9fd8ff"), "resting": Color("c9bfff")}.get(mood, Color("ff9ad5"))
	_react.visible = true
	_react.scale = Vector3.ONE * 0.5
	_react.create_tween().tween_property(_react, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	if is_multiplayer_authority():
		var ui := get_tree().current_scene.get_node_or_null("StoreUI") if get_tree().current_scene else null
		if ui and ui.has_method("toast"):
			var by := get_parent().get_node_or_null(str(multiplayer.get_remote_sender_id())) if get_parent() else null
			var who := NameRules.shown(str(by.get("display_name")), "Your partner") if by and by != self else "Your partner"
			ui.toast("%s patted your head ♥" % who, Color("ff9ad5"))


## The reaction pose (every peer): excited hops, clingy/lovey lean in, worried looks around, teary sags.
func _animate_reaction(delta: float) -> void:
	if _react_t <= 0.0:
		return
	_react_t -= delta
	if _react_t <= 0.0:
		_react.visible = false
		_model.position.y = 0.0
		_model.rotation.x = 0.0
		_react_motion = Vector4.ZERO
		return
	var head := _model.get_node_or_null("Torso/Head") as Node3D
	var arm_l := _model.get_node_or_null("Torso/ArmL") as Node3D
	var arm_r := _model.get_node_or_null("Torso/ArmR") as Node3D
	var t := ReactionRules.REACT_SEC - _react_t
	_react_motion = ReactionRules.motion(_react_mood, t)
	_model.position.y = _react_motion.x
	if head:
		head.rotation.z = _react_motion.y
		head.rotation.x = _react_motion.z
		head.rotation.y = _react_motion.w
	match _react_mood:
		"excited":
			if arm_l: arm_l.rotation.x = -2.6
			if arm_r: arm_r.rotation.x = -2.6
		"lovey", "clingy":
			_model.rotation.x = 0.12
			if arm_l: arm_l.rotation.x = -0.9


var _pat_anim := 0.0     # every peer: seconds left of the reach-and-stroke arm (gun put away)
var _pat_who := ""
const REACH_SEC := 0.55
var _reach_t := 0.0      # every peer: seconds left of an interaction reach (the right arm out to _reach_to)
var _reach_to := Vector3.ZERO
var _crate_box: MeshInstance3D   # every peer: the box in this player's arms (third person)


## Every peer: this player reached out to something they used, so the partner sees the arm go out too (the one
## clicking sees their own first-person arms). User 2026-11-27: "i should be able to see her actions
## interactions like her arms extending when reaching out to pets counter customer order ref door".
@rpc("any_peer", "call_local", "unreliable")
func reach_anim(at: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return   # only the player themself moves their arm (fail closed)
	if not at.is_finite() or at.distance_to(global_position) > 6.0:
		at = global_position + Vector3(sin(aim_yaw), 1.0, cos(aim_yaw))   # nothing aimed at: straight ahead
	_reach_t = REACH_SEC
	_reach_to = at


## The box held in front of the chest (between the hands of the carry pose), shown on every peer.
func _show_crate(on: bool) -> void:
	if not on:
		if _crate_box:
			_crate_box.visible = false
		return
	if _crate_box == null or not is_instance_valid(_crate_box):
		var torso := _model.get_node_or_null("Torso") as Node3D if _model else null
		if torso == null:
			return
		_crate_box = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(9, 6, 7) * CharacterBuilder.V
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("c79a5a")
		bm.material = mat
		_crate_box.mesh = bm
		_crate_box.position = Vector3(0, 3.5, 6.5) * CharacterBuilder.V
		torso.add_child(_crate_box)
	_crate_box.visible = true


## In a fight (first or third person): pat your partner if they stand within reach (and, in first person,
## you are looking their way). The gun is put away first, then the hand reaches to their head.
func _combat_pat_try() -> void:
	for p in get_parent().get_children():
		if p == self or not (p is Player) or p.downed or not ReactionRules.in_reach(global_position, p.global_position):
			continue
		if fps:
			var f := -fps_cam.global_transform.basis.z
			var to: Vector3 = p.global_position - global_position
			if Vector2(f.x, f.z).normalized().dot(Vector2(to.x, to.z).normalized()) < 0.6:
				continue
		_pat_holster = 2.4
		pat_anim.rpc(str(p.name))
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if is_instance_valid(p):
				pat(p))
		return


## Every peer: play the pat on this player's body: face the partner, gun away, arm up to their head, stroke.
@rpc("any_peer", "call_local", "reliable")
func pat_anim(who: String) -> void:
	if OS.get_cmdline_user_args().has("--log"):
		print("PATANIM %s -> %s on peer %d" % [name, who, multiplayer.get_unique_id()])
	_pat_anim = 2.0
	_pat_who = who


## Local player: pat `other` (partner). Picks a mood from the moment and tells every peer.
func pat(other: Node3D) -> String:
	if not ReactionRules.in_reach(global_position, other.global_position):
		return "far"
	var now := Time.get_ticks_msec() / 1000.0
	_pats = _pats.filter(func(x: float) -> bool: return now - x < 20.0)
	_pats.append(now)
	var hpf := clampf(float(other.get("hp")) / 100.0, 0.0, 1.0)
	var roll := randf()
	var m := ReactionRules.mood(_pats.size(), hpf, float(other.get("_still_t")), roll)
	var look: String = other.get("look_id") if other.get("look_id") != "" else "her"
	other.patted.rpc(m, ReactionRules.line(look, m, randf()))
	if _pat_anim <= 0.0:   # (a fight's pat already started it, gun first): every peer sees the reach and stroke
		pat_anim.rpc(str(other.name))
	if fp_arms:
		fp_arms.stroke(other.global_position + Vector3(0, 1.75, 0))
	return m


## Host calls this (from creatures); the owning peer applies it.
func apply_damage(dmg: int) -> void:
	if multiplayer.is_server():
		_hurt.rpc_id(name.to_int(), dmg)


## Phases where nobody can be hurt (the store is open, the day is being counted, a memory plays). Decided by
## the phase, not the view: a partner left in the store's first-person view at night was immune (2026-11-27).
static func safe_phase(phase: String) -> bool:
	return phase in ["menu", "day", "summary", "memory"]


@rpc("any_peer", "call_local", "reliable")
func _hurt(dmg: int) -> void:
	var gs := get_tree().root.get_node_or_null("GameState")
	if not is_multiplayer_authority() or downed or BossEntranceCam.is_playing() or (gs != null and safe_phase(str(gs.s.get("phase", "")))):
		return
	if gs:
		dmg = GunRules.reduced(dmg, int(gs.s.get("armor", 0)))
		dmg = BlessRules.hurt(gs.s, name.to_int(), dmg)
	hp = maxi(0, hp - dmg)
	if hp == 0 and gs and _angels_used < BlessRules.stacks(gs.s, TowerRules.seat(name.to_int()), "angel"):
		_angels_used += 1   # Guardian Angel: up at half health instead of down
		hp = HP_MAX / 2
		Snd.play(self, "evolve")
	_since_hurt = 0.0
	Snd.play(self, "hurt", null, -4.0)
	var w := get_tree().current_scene
	if w and w.has_method("shake_at"):
		w.shake_at(global_position, 0.3)
	hurt.emit(dmg)
	var touch := get_node_or_null("/root/Touch")
	if touch:   # the phone: a hit taken is felt (a knock down longer)
		touch.buzz(120 if hp == 0 else 35, 0.8 if hp == 0 else 0.55)
	_show_hurt.rpc()
	if hp == 0:
		downed = true
		_down_t = 0.0
		_wiped = false
		if OS.get_cmdline_user_args().has("--log"):
			print("DOWN %s" % name)


## Host -> owner: heal (heal pulse).
@rpc("any_peer", "call_local", "reliable")
func heal_by(amount: int) -> void:
	if is_multiplayer_authority() and not downed:
		hp = mini(HP_MAX, hp + amount)


@rpc("any_peer", "call_local", "reliable")
func _revive() -> void:
	if is_multiplayer_authority() and downed:
		downed = false
		hp = HP_MAX / 2
		if OS.get_cmdline_user_args().has("--log"):
			print("UP %s revived" % name)


## The owner: up on your feet with full health (World calls it on DownRules.RESTORE_EVENTS). `downed` and `hp`
## are synced from here, so the partner's screen follows.
func restore(why: String) -> void:
	if not is_multiplayer_authority():
		return
	if downed and OS.get_cmdline_user_args().has("--log"):
		print("UP %s %s" % [name, why])
	downed = false
	hp = HP_MAX
	_down_t = 0.0
	_wiped = false
	revive_progress = 0.0


## Downed this tick: lie still, and get up on the timer when nobody standing can revive you (DownRules). Once
## the whole team was down the timer stands: the first one up must not leave the other waiting for a revive.
func _downed_tick(delta: float) -> void:
	velocity = Vector3.ZERO
	moving = false
	_down_t += delta
	_wiped = _wiped or _can_get_up_alone()
	if _down_t >= SOLO_REVIVE_SEC and _wiped:
		_wiped = false
		_revive()


func _can_get_up_alone() -> bool:
	var others := []
	for p in get_parent().get_children():
		if p != self and p is Player:
			others.append(p.downed)
	return DownRules.can_get_up_alone(others)


@rpc("any_peer", "call_local", "unreliable")
func _show_hurt() -> void:
	_flash = 0.15


## Seconds until a downed player gets up by themself (alone, or the whole team is down); -1 while a standing
## partner can revive you.
func solo_revive_in() -> float:
	return maxf(0.0, SOLO_REVIVE_SEC - _down_t) if (_wiped or _can_get_up_alone()) else -1.0


func _partner_downed_near() -> Player:
	for p in get_parent().get_children():
		if p != self and p is Player and p.downed and p.global_position.distance_to(global_position) < REVIVE_RANGE:
			return p
	return null


## Holding USE next to a downed partner gets them up (first person; third person does the same in _local_control).
func _revive_tick(delta: float) -> void:
	var partner := _partner_downed_near()
	if partner == null or locked or not Input.is_action_pressed("interact"):
		revive_progress = 0.0
		return
	revive_progress += delta / REVIVE_SEC
	if revive_progress >= 1.0:
		revive_progress = 0.0
		partner._revive.rpc_id(partner.name.to_int())


func _local_control(delta: float) -> void:
	_in_move = Vector2.ZERO
	_in_jump = false
	_in_sprint = false
	_in_dash = false
	_in_moved = false
	if _in_story():
		# User test 2026-11-27 round 6: the guest could shoot during the memory after the forest. A story scene
		# plays on its own stage; the hidden body stands still with no gun, ability or lock.
		velocity = Vector3.ZERO
		moving = false
		_unlock()
		return
	var drv := _driver_node()
	if drv:   # angkas: sitting behind the partner, carried along (seen from behind, not first person)
		if fps_combat and get_tree().current_scene.has_method("_set_fps_combat"):
			get_tree().current_scene._set_fps_combat(false)
		global_position = drv.global_position
		velocity = Vector3.ZERO
		moving = false
		return
	if fps and fps_combat:
		_since_hurt += delta
		if downed:
			_downed_tick(delta)
			return
		if _since_hurt > 5.0 and hp < HP_MAX:
			hp = mini(HP_MAX, hp + int(ceil(12.0 * delta)))
		_chain_tick(delta)   # first person too: the lock hops on to the next creature (it only did in third person)
		if _lock_valid():   # lock-on: the view swings to keep the locked creature in the crosshair
			var to := body_center(lock_target) - fps_cam.global_position
			if to.length() > 0.3:
				var d := to.normalized()
				var want_yaw := atan2(-d.x, -d.z)
				var want_pitch := asin(clampf(d.y, -1.0, 1.0))
				var k := 1.0 - exp(-14.0 * delta)
				_look_yaw = lerp_angle(_look_yaw, want_yaw, k)
				_look_pitch = clampf(lerpf(_look_pitch, want_pitch, k), -1.35, 1.35)
		_fps_control(delta)
		var fwd := -fps_cam.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01:
			_aim = fwd.normalized()
		aim_pitch = _look_pitch   # the body (seen by the partner) aims where you look
		ads = (Input.is_action_pressed("aim") or test_ads) and not build_mode and not locked and not downed
		_ads_k = move_toward(_ads_k, 1.0 if ads else 0.0, delta * 6.0)
		fps_cam.fov = lerpf(70.0, 40.0 if gun == "rifle" else (48.0 if gun == "autorifle" else 54.0), ease(_ads_k, 0.6))
		if fp_arms:
			var lk: Dictionary = CharacterBuilder.LOOKS.get(look_id if look_id != "" else "him", CharacterBuilder.LOOKS.him)
			fp_arms.set_combat(true, gun, lk)
			fp_arms.set_reload(1.0 - reload_t / maxf(0.01, float(_gun_stats().reload)) if reload_t > 0.0 else 0.0)
			fp_arms.holstered = _pat_holster > 0.0 or build_mode   # hands free while building
			fp_arms.ads = _ads_k
		_pat_holster = maxf(0.0, _pat_holster - delta)
		_revive_tick(delta)
		_weapons(delta)
		return
	if fps:
		ads = false
		_ads_k = 0.0
		fps_cam.fov = 70.0
		if fp_arms:
			fp_arms.set_combat(false, gun, {})
		_fps_control(delta)
		return
	_kick = Vector2.ZERO   # not in first person: no stale view offset (or bloomed crosshair) when you come back
	_since_hurt += delta
	if downed:
		_downed_tick(delta)
		return
	if _since_hurt > 5.0 and hp < HP_MAX:
		hp = mini(HP_MAX, hp + int(ceil(12.0 * delta)))
	if Input.is_action_just_pressed("interact") and _partner_downed_near() == null and not build_mode:
		_combat_pat_try()   # third person at night: F next to your partner pats their head
	var partner := _partner_downed_near()
	if partner and Input.is_action_pressed("interact"):
		revive_progress += delta / REVIVE_SEC
		if revive_progress >= 1.0:
			revive_progress = 0.0
			partner._revive.rpc_id(partner.name.to_int())
	else:
		revive_progress = 0.0
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down") if not held() else Vector2.ZERO
	if bot:
		input = Vector2(cos(_t * 0.8), sin(_t * 0.8)) * 0.7
	else:
		input = _rig().to_world(input)
	# Hold Shift to sprint (C dashes).
	sprinting = not bot and not locked and Input.is_action_pressed("sprint") and input.length() > 0.1
	var ride := _ride_id()
	_show_vehicle(ride)
	_rmb_lock(Input.is_action_pressed("aim") and not locked and not build_mode and not kidlat_aiming and not bot)
	_in_move = input.limit_length(1.0)
	_in_sprint = sprinting and ride == ""   # a ride goes at its own speed
	_in_jump = not locked and not bot and Input.is_action_just_pressed("jump")
	if _in_jump and ride != "" and _vehicle_node:   # Space on a ride: ring the bell or honk instead
		honk.rpc(str(_vehicle_node.get_meta("horn", "horn")))
		_in_jump = false
	_own_step(SPEED * VehicleRules.speed(ride), delta)
	moving = input.length() > 0.1
	_update_aim()
	aim_yaw = atan2(_aim.x, _aim.z)
	_weapons(delta)


## This tick's movement as an input (move, sprint, jump, dash, view): what the body steps on, here, on the
## host and in replays.
func _move_input() -> Array:
	var buttons := (PlayerInput.JUMP if _in_jump else 0) | (PlayerInput.SPRINT if _in_sprint else 0) \
		| (PlayerInput.DASH if _in_dash else 0) | (PlayerInput.FIRST_PERSON if fps else 0)
	return PlayerInput.pack(0, 0, _in_move, aim_yaw, 0.0, buttons)


## The owner moves on this tick's input (a dash under way rides along on it).
func _own_step(base_speed: float, delta: float) -> void:
	_in_dash = _dash_t > 0.0
	if _in_dash:
		_dash_t -= delta
	_in_base = base_speed
	_in_moved = true
	_apply_input(_move_input(), base_speed, delta)


## One physics step of the body from one input (netcode step 2): the single movement path, so the host
## simulating a player and the player predicting itself move the same way. `base_speed` is the walking
## speed of the view or ride; a small step ahead is hopped automatically.
func _apply_input(inp: Array, base_speed: float, delta: float) -> void:
	var move := PlayerInput.move_of(inp)
	var jump := (PlayerInput.buttons_of(inp) & PlayerInput.JUMP) != 0
	var hop := not jump and move.length() > 0.1 and is_on_floor() and _step_ahead(Vector3(move.x, 0, move.y).normalized())
	velocity = PlayerMotion.step(velocity, inp, base_speed, is_on_floor(), hop, GRAVITY, delta)
	move_and_slide()
	if (PlayerInput.buttons_of(inp) & PlayerInput.DASH) != 0:   # a dash: a second, fast step along the way it goes
		var yaw := float(inp[4])
		var dv := (Vector3(velocity.x, 0, velocity.z).normalized() if Vector2(velocity.x, velocity.z).length() > 0.1 \
			else Vector3(sin(yaw), 0, cos(yaw))) * _dash_speed
		velocity.x = dv.x
		velocity.z = dv.z
		move_and_slide()


## NetFeed: one network tick's state of this player, from its owner (`sent` on the owner's clock, `arrival` on
## mine, both seconds). `ghost_pos` is Vector3.INF while no tower ghost is held.
func net_sample(sent: float, arrival: float, pos: Vector3, yaw: float, pitch: float, is_moving: bool,
		ghost_pos: Vector3) -> void:
	net_pos = pos
	moving = is_moving
	if ghost_pos.is_finite():
		ghost_at = ghost_pos
	_interp.push(sent, arrival, pos, yaw, pitch)


## A partner on my screen (not simulated here): drawn along the states that arrived, a little behind
## (NetInterp), facing and aiming the way they did then.
func _follow_net(delta: float) -> void:
	var p := _interp.sample(Time.get_ticks_usec() / 1000000.0, delta)
	if not p.is_finite():
		return   # nothing from the owner yet: the spawn position stands
	var jumped := global_position.distance_to(p) > SNAP_DIST
	global_position = p
	if jumped:
		reset_physics_interpolation()
	aim_yaw = _interp.yaw
	aim_pitch = _interp.pitch


func _net_connected() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Host: move a joined player on its inputs (netcode step 3), one a tick with a small jitter buffer, and send
## the owner where it ended up 30 times a second.
func _host_sim(delta: float) -> void:
	_host_dash_cd -= delta
	var drv := _driver_node()
	if drv:   # riding behind the partner: carried, as on the owner's side
		global_position = drv.global_position
		velocity = Vector3.ZERO
		_in_queue.clear()
		return
	if global_position.distance_to(net_pos) >= NetReconcile.TELEPORT_DIST:   # a missed teleport: follow the owner
		global_position = net_pos
		velocity = Vector3.ZERO
		_in_queue.clear()
		reset_physics_interpolation()
	for i in NetReconcile.take_count(_in_queue.size()):
		var inp: Array = _in_queue.pop_front()
		_apply_input(_host_checked(inp), _host_base_speed(inp), delta)
		_in_done_seq = PlayerInput.seq_of(inp)
	_state_tick += 1
	if _state_tick % 2 == 0 and _in_done_seq > 0:
		_net_state.rpc_id(name.to_int(), _in_done_seq, global_position, velocity)


## Host: the walking speed for an input: first person, or third person at the ride's speed (the host's own
## view of the ride, not the player's word).
func _host_base_speed(inp: Array) -> float:
	if (PlayerInput.buttons_of(inp) & PlayerInput.FIRST_PERSON) != 0:
		return FPS_SPEED
	return SPEED * VehicleRules.speed(_ride_id())


## Host: a dash only on the host's own timer: it starts when the cooldown is over and lasts the skill's time;
## dash ticks past it are walked, not dashed.
func _host_checked(inp: Array) -> Array:
	if (PlayerInput.buttons_of(inp) & PlayerInput.DASH) == 0:
		return inp
	if _host_dash_t <= 0.0 and _host_dash_cd <= 0.0:
		var ds := SkillRules.stats(_state(), "dash")
		_host_dash_t = float(ds.time)
		_host_dash_cd = float(ds.cd)
		_dash_speed = float(ds.speed)
	if _host_dash_t > 0.0:
		_host_dash_t -= get_physics_process_delta_time()
		return inp
	var walked := inp.duplicate()
	walked[6] = int(walked[6]) & ~PlayerInput.DASH
	return walked


## Owner: the host's state for input `seq` (unreliable, so checked like any input).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _net_state(seq, pos, vel) -> void:
	if not net_auth() or not is_multiplayer_authority() or multiplayer.get_remote_sender_id() != 1:
		return
	if typeof(seq) != TYPE_INT or typeof(pos) != TYPE_VECTOR3 or typeof(vel) != TYPE_VECTOR3:
		return
	if int(seq) <= _tp_seq or not (pos as Vector3).is_finite() or not (vel as Vector3).is_finite():
		return
	_host_state = [seq, pos, vel]


## Owner: reconcile with the host (netcode step 4): if the host put me elsewhere after input `seq`, take its
## position and replay the inputs it has not run yet on top.
func _take_host_state() -> void:
	var seq: int = _host_state[0]
	var pos: Vector3 = _host_state[1]
	var vel: Vector3 = _host_state[2]
	_host_state = []
	if NetReconcile.verdict(_rec.ack(seq), pos) != "fix":
		return
	net_fixes += 1
	global_position = pos
	velocity = vel
	for e in _rec.pending:
		_apply_input(e[0], float(e[1]), get_physics_process_delta_time())
		e[2] = global_position


## Host: the owner teleported after input `seq`: jump there and drop the inputs from before it.
@rpc("any_peer", "call_remote", "reliable")
func _net_teleport(pos, seq) -> void:
	if not net_auth() or not multiplayer.is_server() or multiplayer.get_remote_sender_id() != name.to_int():
		return
	if typeof(pos) != TYPE_VECTOR3 or typeof(seq) != TYPE_INT or not (pos as Vector3).is_finite():
		return
	global_position = pos
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_in_queue = _in_queue.filter(func(a: Array) -> bool: return PlayerInput.seq_of(a) > int(seq))
	in_last_seq = maxi(in_last_seq, int(seq))
	_in_done_seq = maxi(_in_done_seq, int(seq))


## A joined player: this tick's controls to the host, with the inputs before it repeated (a lost packet costs
## nothing). Step 1 only sends and checks them; the host starts moving players from them in step 3.
func _send_input() -> void:
	var mp := multiplayer.multiplayer_peer
	if mp == null or mp.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var buttons := 0
	if _in_jump: buttons |= PlayerInput.JUMP
	if _in_sprint: buttons |= PlayerInput.SPRINT
	if _in_dash: buttons |= PlayerInput.DASH
	if fps: buttons |= PlayerInput.FIRST_PERSON
	if ads: buttons |= PlayerInput.ADS
	if not locked and Input.is_action_pressed("shoot"): buttons |= PlayerInput.FIRE
	if not locked and Input.is_action_pressed("interact"): buttons |= PlayerInput.INTERACT
	_in_seq += 1
	var inp := PlayerInput.pack(_in_seq, Engine.get_physics_frames(), _in_move, aim_yaw,
		clampf(aim_pitch, -PlayerInput.PITCH_MAX, PlayerInput.PITCH_MAX), buttons)
	_in_recent.append(inp)
	if _in_recent.size() > PlayerInput.REDUNDANCY:
		_in_recent.pop_front()
	if net_auth() and _in_moved:
		_rec.record(inp, _in_base, global_position)
	_net_input.rpc_id(1, _in_recent)


## Host: a player's input packet. Only the player's own peer may send it (authz), and PlayerInput checks
## every input at the boundary; anything else is dropped (fail closed). Untyped on purpose: a forged packet
## of the wrong type must reach the check, not an engine error.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _net_input(packet) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != name.to_int():
		return
	in_packets += 1
	for a in PlayerInput.accept(packet, in_last_seq):
		in_last_seq = PlayerInput.seq_of(a)
		in_latest = a
		in_taken += 1
		if net_auth():
			_in_queue.append(a)
	while _in_queue.size() > 30:   # half a second behind: drop the oldest rather than lag further
		_in_queue.pop_front()


## Guns, reload, melee, dash, heal and shooting along `_aim` (third person and combat first person).
func _weapons(delta: float) -> void:
	_cooldown -= delta
	var st := _gun_stats()
	if ammo < 0:
		ammo = int(st.mag)
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			ammo = int(st.mag)
	if Input.is_action_just_pressed("reload") and reload_t <= 0.0 and ammo < int(st.mag):
		reload_t = float(st.reload)
	for i in GunRules.ORDER.size():
		if not build_mode and not BlessRules.keys_busy and Input.is_action_pressed("slot_%d" % (i + 1)) and _owned().has(GunRules.ORDER[i]) and gun != GunRules.ORDER[i]:
			gun = GunRules.ORDER[i]
			ammo = int(_gun_stats().mag)
			reload_t = 0.0
	melee_cd -= delta
	kidlat_cd -= delta
	var ts := SkillRules.stats(_state(), "tsinelas")
	if slippers < int(ts.charges):
		slipper_t -= delta
		if slipper_t <= 0.0:
			slippers += 1
			slipper_t = float(ts.recharge) if slippers < int(ts.charges) else 0.0
	dash_cd -= delta
	heal_cd -= delta
	if not locked and not build_mode:
		if Input.is_action_just_pressed("melee") and melee_cd <= 0.0:
			melee_cd = float(GunRules.melee_stats(_state()).cd)
			_recoil = 1.0
			get_tree().current_scene.request_melee.rpc_id(1, global_position, _aim)
		if Input.is_action_just_pressed("throw") and slippers > 0 and GunRules.has_tsinelas(_state()):
			slippers -= 1
			if slipper_t <= 0.0:
				slipper_t = float(ts.recharge)
			_recoil = 0.6
			get_tree().current_scene.request_throw.rpc_id(1, global_position + Vector3(0, 1.1, 0), _aim)
			if fp_arms and fps_combat:
				fp_arms.toss()
		if Input.is_action_just_pressed("kidlat") and GunRules.has_kidlat(_state()):
			if kidlat_aiming:
				kidlat_stop()
			elif kidlat_cd <= 0.0:
				kidlat_aiming = true
		var rmb := Input.is_action_pressed("aim")
		if kidlat_aiming:
			kidlat_track()
			if Input.is_action_just_pressed("shoot"):
				kidlat_cast()
			elif rmb and not _rmb_was:   # right click: cancel
				kidlat_stop()
		_rmb_was = rmb
		if Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
			var ds := SkillRules.stats(_state(), "dash")
			dash_cd = float(ds.cd)
			_dash_t = float(ds.time)
			_dash_speed = float(ds.speed)
			_dash_fx(ds.color)
			Snd.play(self, "zap", null, -10.0)
		if Input.is_action_just_pressed("heal") and heal_cd <= 0.0:
			heal_cd = float(SkillRules.stats(_state(), "heal").cd)
			get_tree().current_scene.request_heal.rpc_id(1, global_position)
	elif kidlat_aiming:
		kidlat_stop()
	var wants_shoot := (Input.is_action_pressed("shoot") or bot or auto_fire) and not locked and not build_mode \
			and not kidlat_aiming and _cast <= 0.0
	if wants_shoot and _cooldown <= 0.0 and reload_t <= 0.0:
		if ammo <= 0:
			reload_t = float(st.reload)
			Snd.play(self, "click", null, -4.0)
		else:
			ammo -= 1
			_cooldown = 1.0 / float(st.rate)
			var origin := shot_origin()
			var world := get_tree().current_scene
			var lv := int(_owned().get(gun, {"level": 1}).level)
			var dir := GunRules.jitter(_shot_dir(origin), spread_cone(), _spray_rng)
			world.fire(origin, dir, gun)
			var kick := GunRules.recoil(gun, lv, is_aimed())
			if fp_arms and fps_combat:
				fp_arms.kick(clampf(kick.x / 0.020, 0.35, 1.0) * (0.6 if is_aimed() else 1.0))
				_kick = GunRules.add_kick(_kick, kick, _spray_rng.randf_range(-1.0, 1.0))   # a capped nudge of the view that settles back
			elif not fps:
				_rig().shake(kick.x * 0.5)


func _owned() -> Dictionary:
	var gs := get_tree().root.get_node_or_null("GameState")
	return gs.s.get("guns", {"pistol": {"level": 1}}) if gs else {"pistol": {"level": 1}}


func _gun_stats() -> Dictionary:
	var owned := _owned()
	if not owned.has(gun):
		gun = "pistol"
	return BlessRules.gun(_state(), name.to_int(), GunRules.stats(gun, int(owned.get(gun, {"level": 1}).level)))


func _rig() -> CameraRig:
	return get_tree().current_scene.rig()


# ------------------------------------------------------------------ Kidlat, aimed (user: "when i press it
# it should open that target function ... follow my center screen ... when i left click it will animate me
# first person and third person casting it")

## The point the middle of the screen looks at: the first thing the ray from the camera through the centre
## hits, else where it meets the ground the player stands on.
func screen_middle_hit(reach: float) -> Vector3:
	var cam := fps_cam if fps and fps_cam else get_viewport().get_camera_3d()
	if cam == null:
		return global_position + _aim * 8.0
	var mid := get_viewport().get_visible_rect().size * 0.5
	var o := cam.project_ray_origin(mid)
	var n := cam.project_ray_normal(mid)
	var q := PhysicsRayQueryParameters3D.create(o, o + n * reach)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit.position
	var ground: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(o, n)
	return ground if ground != null else o + n * reach


func kidlat_track() -> void:
	var st := SkillRules.stats(_state(), "kidlat")
	var hit := kidlat_force if kidlat_force != Vector3.INF else screen_middle_hit(float(st.range) + 40.0)
	var pos: Array = []
	var en := get_tree().current_scene.get_node_or_null("Enemies")
	if en:
		for e: Node3D in en.get_children():
			if e.visible and e.get("health") and not e.health.is_dead():
				pos.append(e.global_position)
	var aim := SkillRules.kidlat_aim(global_position, hit, pos, st)
	_kidlat_point = aim.point
	_kidlat_snap = int(aim.target) >= 0
	_show_kidlat_mark(st)
	if fp_arms:
		fp_arms.charge(st.color)


func kidlat_stop() -> void:
	kidlat_aiming = false
	if _kidlat_mark:
		_kidlat_mark.visible = false
	if fp_arms:
		fp_arms.charge(Color.TRANSPARENT)


## Left click in aim mode: the cooldown starts, the arm casts, and the host strikes the marked spot.
func kidlat_cast() -> void:
	kidlat_cd = float(SkillRules.stats(_state(), "kidlat").cd)
	kidlat_stop()
	cast_kidlat()
	get_tree().current_scene.request_kidlat.rpc_id(1, _kidlat_point)


## The cast on every peer: third person, the left arm goes up to the sky and is thrown down at the marker;
## first person, the left hand does the same in view.
func cast_kidlat() -> void:
	_cast = 1.0
	if fp_arms and fps_combat and is_multiplayer_authority():
		fp_arms.cast()


## The target marker: a ring as wide as the strike on the ground, a soft disc and a thin beam of the
## skill's colour; brighter and turning when it has slid onto a creature.
func _show_kidlat_mark(st: Dictionary) -> void:
	var lv := SkillRules.level(_state(), "kidlat")
	if _kidlat_mark == null or not is_instance_valid(_kidlat_mark) or _mark_lv != lv:
		if _kidlat_mark and is_instance_valid(_kidlat_mark):
			_kidlat_mark.queue_free()
		_mark_lv = lv
		_kidlat_mark = Node3D.new()
		_kidlat_mark.top_level = true
		get_tree().current_scene.add_child(_kidlat_mark)
		var c: Color = st.color
		var r := float(st.radius)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r - 0.12
		tm.outer_radius = r
		tm.rings = 48
		ring.mesh = tm
		ring.name = "Ring"
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		disc.mesh = cm
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.05
		bm.bottom_radius = 0.12
		bm.height = 9.0
		beam.mesh = bm
		beam.position.y = 4.5
		for k in [[ring, 0.95, 3.0], [disc, 0.16, 1.0], [beam, 0.35, 2.0]]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = k[0] == ring   # the ring shows through the creature it is on
			m.albedo_color = Color(c, float(k[1]))
			(k[0] as MeshInstance3D).material_override = m
			(k[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_kidlat_mark.add_child(k[0])
	_kidlat_mark.visible = true
	_kidlat_mark.global_position = _kidlat_point + Vector3(0, 0.06, 0)
	var pulse := 1.0 + sin(_t * 9.0) * (0.08 if _kidlat_snap else 0.03)
	_kidlat_mark.scale = Vector3(pulse, 1.0, pulse)
	var ring_n := _kidlat_mark.get_node("Ring") as Node3D
	ring_n.rotation.y += 0.05 if _kidlat_snap else 0.01


## The dash's streak: a stretched glow of the dash colour along where it goes, fading fast (local).
func _dash_fx(c: Color) -> void:
	var dir := Vector3(velocity.x, 0, velocity.z).normalized() if Vector2(velocity.x, velocity.z).length() > 0.1 else _aim
	for i in 3:
		var mi := FxKit.tracer(Color(c, 0.8), 0.3, 2.6)
		mi.top_level = true
		add_child(mi)
		mi.global_position = global_position + Vector3(0, 0.5 + i * 0.45, 0) - dir * 1.2
		if dir.length() > 0.01:
			mi.look_at(mi.global_position + dir, Vector3.UP)
		FxKit.play(mi, 0.35)


## The Ipo-ipo spin (V) on every peer: the body turns a full circle; in first person the arms sweep wide.
func whirl() -> void:
	_whirl = 1.0
	if fp_arms and fps_combat and is_multiplayer_authority():
		fp_arms.swipe()


## Called on every peer when a bullet from this player appears.
func recoil() -> void:
	_recoil = 1.0


func _rebuild_model() -> void:
	if _model:
		_model.queue_free()
	_model = CharacterBuilder.build(look_id if look_id != "" else "him")
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	_gun_shown = ""
	_refresh_gun()
	_model.visible = not (fps and is_multiplayer_authority())
	_model.rotation.y = aim_yaw


var _vehicle_node: Node3D
var _vehicle_shown := ""


## The vehicle this player is riding ("" for none): set by X, only outside the store.
func _ride_id() -> String:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null or fps or not bool(gs.s.get("riding", {}).get(name, false)):
		return ""
	return VehicleRules.best(gs.s)


## The partner whose ride this player sits on (angkas), or null.
func _driver_node() -> Node3D:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null:
		return null
	var d := VehicleRules.driver_of(gs.s, str(name))
	if d == "" or get_parent() == null:
		return null
	var n := get_parent().get_node_or_null(d) as Node3D
	return n if n and n.get("_vehicle_node") != null else null


## Space while riding: the bike bell (kring kring) or the horn, heard by both.
@rpc("any_peer", "call_local", "unreliable")
func honk(kind: String) -> void:
	Snd.play(self, kind, global_position, -2.0)


const HIP := 7.0 * CharacterBuilder.V
var _ride_yaw := 0.0
var _ride_lean := 0.0
var _ride_spd := 0.0
var _ride_last := Vector3.INF
var _ride_crank := 0.0
var _heart_t := 0.0


## Every peer, after the walk animation: sit the driver on the ride (pedalling, riding, tucked in, or
## sitting in the car), turn the ride along its travel, bank two-wheelers into turns, spin the wheels;
## or sit a passenger on the partner's ride (sidesaddle on the bike's rack, hugging on a motorbike,
## the passenger seat of the car), with little hearts now and then.
func _ride_pose(delta: float) -> void:
	_show_vehicle(_ride_id())
	var torso := _model.get_node("Torso") as Node3D
	var leg_l := _model.get_node("LegL") as Node3D
	var leg_r := _model.get_node("LegR") as Node3D
	var arm_l := torso.get_node("ArmL") as Node3D
	var arm_r := torso.get_node("ArmR") as Node3D
	var gun := _model.get_node_or_null("Torso/ArmR/Gun") as Node3D
	var drv := _driver_node()
	if drv:
		var rn: Node3D = drv.get("_vehicle_node")
		var yaw: float = drv.get("_ride_yaw")
		var back: Vector3 = rn.get_meta("back", Vector3(0, 0.6, -0.5))
		var pose := str(rn.get_meta("pose", "ride"))
		var side := pose == "pedal"   # sidesaddle on the bike's rack
		_model.position = Basis(Vector3.UP, yaw) * (back - Vector3(0, HIP, 0)) + Vector3(0, absf(sin(_t * 9.0)) * 0.015, 0)
		_model.rotation = Vector3(0, yaw + (PI * 0.5 if side else 0.0), float(drv.get("_ride_lean")) * (0.0 if side else 1.0))
		leg_l.rotation.x = -1.35 if not side else -1.45 + sin(_t * 2.0) * 0.12
		leg_r.rotation.x = -1.35 if not side else -1.45 - sin(_t * 2.0) * 0.12
		if pose in ["ride", "tuck"]:   # arms around the driver
			arm_l.rotation = Vector3(-1.35, 0, 0.55)
			arm_r.rotation = Vector3(-1.35, 0, -0.55)
			torso.rotation.x = 0.25
		elif pose == "sit":
			arm_l.rotation = Vector3(-0.2, 0, -0.1)
			arm_r.rotation = Vector3(-2.6 + sin(_t * 6.0) * 0.25, 0, -0.3)   # waving at the wind
			torso.rotation.x = -0.05
		else:
			arm_l.rotation = Vector3(-0.5, 0, 0.2)
			arm_r.rotation = Vector3(-0.5, 0, -0.2)
			torso.rotation.x = 0.05
		if gun:
			gun.visible = false
		_heart_t -= delta
		if _heart_t <= 0.0:
			_heart_t = randf_range(2.0, 3.5)
			_float_heart(global_position + Vector3(0, 1.9, 0))
		return
	if _vehicle_node == null:
		_ride_last = Vector3.INF
		return
	var rn2 := _vehicle_node
	var p := global_position
	if _ride_last == Vector3.INF:
		_ride_last = p
		_ride_yaw = _model.rotation.y
	var d := Vector2(p.x - _ride_last.x, p.z - _ride_last.z)
	_ride_last = p
	_ride_spd = lerpf(_ride_spd, d.length() / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	var turn := 0.0
	if d.length() > 0.004:
		var want := atan2(d.x, d.y)
		var ny := lerp_angle(_ride_yaw, want, 1.0 - exp(-7.0 * delta))
		turn = wrapf(ny - _ride_yaw, -PI, PI) / maxf(delta, 0.001)
		_ride_yaw = ny
	var leans := bool(rn2.get_meta("lean", true))
	_ride_lean = lerpf(_ride_lean, clampf(-turn * 0.09 * minf(1.0, _ride_spd / 3.0), -0.38, 0.38) if leans else 0.0, 1.0 - exp(-6.0 * delta))
	rn2.rotation = Vector3(0, _ride_yaw, _ride_lean)
	var wr := float(rn2.get_meta("wheel_r", 0.35))
	for w in VehicleModels.wheels(rn2):
		(w as Node3D).rotation.x += _ride_spd / wr * delta
	_ride_crank += _ride_spd * 2.2 * delta
	var crank := rn2.get_node_or_null("Crank") as Node3D
	if crank:
		crank.rotation.x = _ride_crank
	var seat := Vector3(float(rn2.get_meta("seat_x", 0.0)), float(rn2.get_meta("seat_y", 0.8)) - HIP, float(rn2.get_meta("seat_z", 0.0)))
	_model.position = Basis(Vector3.UP, _ride_yaw) * seat
	_model.rotation = Vector3(0, _ride_yaw, _ride_lean)
	var pose2 := str(rn2.get_meta("pose", "ride"))
	match pose2:
		"pedal":
			leg_l.rotation.x = -0.95 + sin(_ride_crank) * 0.45
			leg_r.rotation.x = -0.95 - sin(_ride_crank) * 0.45
			torso.rotation.x = 0.15
		"tuck":
			leg_l.rotation.x = -1.1
			leg_r.rotation.x = -1.1
			torso.rotation.x = 0.6
		"sit":
			leg_l.rotation.x = -1.5
			leg_r.rotation.x = -1.5
			torso.rotation.x = -0.05
		_:
			leg_l.rotation.x = -1.3
			leg_r.rotation.x = -1.3
			torso.rotation.x = 0.1
	arm_l.rotation = Vector3(-1.25 if pose2 != "tuck" else -1.0, 0, 0.12)
	arm_r.rotation = Vector3(-1.25 if pose2 != "tuck" else -1.0, 0, -0.12)
	arm_r.position.z = 0.0
	if gun:
		gun.visible = false


## A little heart rising and fading (angkas rides).
func _float_heart(at: Vector3) -> void:
	var l := Label3D.new()
	l.text = "♥"
	l.font_size = 64
	l.outline_size = 8
	l.modulate = Color("ff7aa8")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	get_parent().add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", at.y + 0.7, 1.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(l.queue_free)



func _show_vehicle(id: String) -> void:
	if id == _vehicle_shown:
		return
	_vehicle_shown = id
	if _vehicle_node:
		_vehicle_node.queue_free()
		_vehicle_node = null
	if id == "":
		return
	_vehicle_node = VehicleModels.build(id, look_id)
	add_child(_vehicle_node)


## Swap the gun mesh in the hand to the equipped gun (every peer: `gun` is synced).
func _refresh_gun() -> void:
	if _model == null or gun == _gun_shown:
		return
	var holder := _model.get_node_or_null("Torso/ArmR/Gun") as Node3D
	if holder == null:
		return
	_gun_shown = gun
	for c in holder.get_children():
		c.queue_free()
	var lk: Dictionary = CharacterBuilder.LOOKS.get(look_id if look_id != "" else "him", CharacterBuilder.LOOKS.him)
	var r := CharacterBuilder.gun_mesh(gun, lk)
	var gun_node := MeshInstance3D.new()   # one node for all chunks (one draw call per gun)
	var gm := r[0] as VoxelMesher
	gm.flashes = true   # flashes with the body (_set_flash)
	gun_node.mesh = gm.build_mesh(CharacterBuilder.V)
	holder.add_child(gun_node)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, float(r[1]) * CharacterBuilder.V, 0)
	holder.add_child(_muzzle)


## Where bullets leave: the gun's muzzle (falls back to chest height in front of the player).
## The muzzle of the gun in the third-person model (where other peers should see shots leave), or INF.
func model_muzzle() -> Vector3:
	if not is_instance_valid(_muzzle) or not _muzzle.is_inside_tree():
		return Vector3.INF
	var p := _muzzle.global_position
	if p.distance_to(global_position) < 2.5:
		return p
	return Vector3.INF


## Where a shot starts. First person: the eye, so the shot follows the crosshair exactly. It used to leave the
## viewmodel's muzzle, half a metre ahead and lower, aimed at the point under the crosshair: with a creature
## within ~1.5 m that point was level with or behind the muzzle, the line climbed steeply and the shot (starting
## inside the creature) went into the sky (user test 2026-11-27). The tracer is still drawn from the gun
## (Bullet._ready). Elsewhere: the gun's muzzle.
func shot_origin() -> Vector3:
	if fps and fps_combat:
		return fps_cam.global_position
	return muzzle_point()


## The direction of a first-person shot from the eye: the crosshair's (`fwd`), never tilted by a near point.
static func eye_dir(fwd: Vector3) -> Vector3:
	return fwd.normalized() if fwd.length() > 0.001 else Vector3.FORWARD


func muzzle_point() -> Vector3:
	if fps and fps_combat and fp_arms and fp_arms.muzzle_global() != Vector3.INF:
		return fp_arms.muzzle_global()   # the first-person viewmodel's muzzle
	if is_instance_valid(_muzzle) and _muzzle.is_inside_tree() and _model.visible:
		var p := _muzzle.global_position
		if p.distance_to(global_position) < 2.5:
			return p
	return global_position + Vector3(0, 1.0, 0) + _aim * 0.7


## Where a shot from `origin` (the muzzle) goes, in 3D: at the locked creature's body, at the crosshair's
## target in first person, at the creature under the mouse, else level along the aim. The bullet starts at
## the muzzle, so the line is from the muzzle (a line from the body would pass beside a thin creature).
func _shot_dir(origin: Vector3) -> Vector3:
	var target := Vector3.INF
	if _lock_valid():
		target = body_center(lock_target)
	elif bot:
		var enemies := get_tree().current_scene.get_node_or_null("Enemies")
		var bd := 1e9
		if enemies:
			for e: Node3D in enemies.get_children():
				var d := e.global_position.distance_to(global_position)
				if d < bd and e.visible:
					bd = d
					target = body_center(e)
	elif fps and fps_combat:
		# The shot leaves the eye (shot_origin), so it simply goes along the crosshair.
		target = origin + eye_dir(-fps_cam.global_transform.basis.z) * 80.0
	else:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var mp := get_viewport().get_mouse_position()
			var o := cam.project_ray_origin(mp)
			var q2 := PhysicsRayQueryParameters3D.create(o, o + cam.project_ray_normal(mp) * 120.0, Bullet.HIT_MASK)
			q2.exclude = [get_rid()]   # only what a bullet can hit: not the pad click boxes, house occluders or pat boxes
			var h2 := get_world_3d().direct_space_state.intersect_ray(q2)
			if not h2.is_empty() and h2.collider is Node and (h2.collider as Node).get_parent() and (h2.collider as Node).get_parent().name == "Enemies":
				target = body_center(h2.collider as Node3D)
	var d3: Vector3 = (target - origin) if target != Vector3.INF else Vector3(_aim.x, 0, _aim.z)
	if d3.length() < 0.05:
		d3 = _aim
	aim_pitch = asin(clampf(d3.normalized().y, -1.0, 1.0))
	return d3.normalized()


## The middle of a creature's body (its collision capsule), where shots should go.
static func body_center(e: Node3D) -> Vector3:
	var col := e.get_node_or_null("Collision") as Node3D
	return col.global_position if col else e.global_position + Vector3(0, 0.9, 0)


## While the chained lock looks for the next creature, the aim holds where the last one fell for this long
## (user: "on auto lock mode ... the angle changes"). Past it, with nothing in reach, the mouse aims again while
## the chain keeps waiting.
const LOCK_GRACE := 1.0
## No live creature anywhere for this long: the lock turns itself off (a wave's next creatures can be a moment
## from spawning).
const LOCK_CLEAR := 1.5
var _lock_none_t := 0.0
## The lock turned itself off: every creature is gone.
signal lock_cleared


## First person, Ctrl (user: "when click control once it will toggle that lock on ... click the control again it
## will not be the lock"): lock onto the creature nearest the way you look, ahead or beside (LockRules), or let
## go (the chain too). Nothing ahead yet but creatures about: the lock waits for the first to come into sight.
func toggle_lock() -> void:
	if is_instance_valid(lock_target) or lock_chain:
		_unlock()
		return
	var e := _pick_ahead(null)
	if e:
		_lock_on(e)
	elif _creatures_alive():
		lock_chain = true
		Snd.play(self, "click", null, -4.0)


## Third person, the right mouse button held (user: "right click should be THAT Lock on target aim not
## control"): pressed, it locks the creature nearest the cursor; while held the lock moves on to the next one
## when it dies; released, it lets go.
func _rmb_lock(held: bool) -> void:
	if held and not _rmb_lock_was:
		# Touch (the fire stick tapped, or the lock button): no cursor to pick by, so the nearest one in reach.
		var e := _nearest_creature(22.0) if _touch_mode() else _creature_near(get_viewport().get_mouse_position())
		if e:
			_lock_on(e)
		else:
			lock_chain = true   # nothing in reach yet: the first one to come in is locked
	elif not held and _rmb_lock_was:
		_unlock()
	_rmb_lock_was = held


## A memory chapter is playing (World._in_memory). False in tests that run the player without a World.
func _in_story() -> bool:
	var sc := get_tree().current_scene if is_inside_tree() else null
	return sc != null and sc.get("_in_memory") == true


func _unlock() -> void:
	lock_target = null
	lock_chain = false


## The live creature drawn nearest the screen point `at` (within 22 m and 260 px), or null.
func _creature_near(at: Vector2) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	var enemies := get_tree().current_scene.get_node_or_null("Enemies")
	if cam == null or enemies == null:
		return null
	var mp := at
	var best: Node3D = null
	var bd := 260.0
	for e: Node3D in enemies.get_children():
		if not e.visible or e.global_position.distance_to(global_position) > 22.0 or cam.is_position_behind(e.global_position):
			continue
		var d := cam.unproject_position(e.global_position + Vector3(0, 1.0, 0)).distance_to(mp)
		if d < bd:
			bd = d
			best = e
	return best


## Tab: the lock moves to the next creature (LockRules.pick_ahead, not the one locked now).
func lock_next() -> void:
	var picked := _pick_ahead(lock_target if is_instance_valid(lock_target) else null)   # it may have just died
	if picked:
		_lock_on(picked)


func _lock_on(e: Node3D) -> void:
	lock_target = e
	if e:
		lock_chain = true
		Snd.play(self, "click", null, -4.0)


## The creature the lock should go to (not `skip`): nearest the way the view looks, ahead or beside
## (LockRules.pick_ahead), or null.
func _pick_ahead(skip: Node3D) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	var enemies := get_tree().current_scene.get_node_or_null("Enemies")
	if cam == null or enemies == null:
		return null
	var f := -cam.global_transform.basis.z
	var nodes: Array[Node3D] = []
	var cands := []
	for e: Node3D in enemies.get_children():
		var d := e.global_position - global_position
		nodes.append(e)
		cands.append({"to": Vector2(d.x, d.z), "ok": e != skip and _alive(e)})
	var i := LockRules.pick_ahead(cands, Vector2(f.x, f.z))
	return nodes[i] if i >= 0 else null


static func _alive(e: Node3D) -> bool:
	var h = e.get("health")
	return e.visible and h != null and not h.is_dead()


## The live creature nearest this player within `reach` m, or null.
func _nearest_creature(reach: float) -> Node3D:
	var enemies := get_tree().current_scene.get_node_or_null("Enemies")
	if enemies == null:
		return null
	var best: Node3D = null
	var bd := reach
	for e: Node3D in enemies.get_children():
		var d := e.global_position.distance_to(global_position)
		if d < bd and _alive(e):
			bd = d
			best = e
	return best


## Any live creature anywhere (the lock turns itself off when none is left).
func _creatures_alive() -> bool:
	var enemies := get_tree().current_scene.get_node_or_null("Enemies")
	if enemies:
		for e: Node3D in enemies.get_children():
			if _alive(e):
				return true
	return false


## The lock looks after itself, in both views: on the locked creature's death it hops to the next one in sight
## (a few times a second until one is); with no live creature left for LOCK_CLEAR seconds it turns off, and
## at day. Returns true while the aim should hold where the last one fell (LOCK_GRACE).
func _chain_tick(delta: float) -> bool:
	if _lock_valid():
		_lock_lost_t = 0.0
		_lock_none_t = 0.0
		return false
	lock_target = null
	if not lock_chain:
		return false
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.s.phase in ["day", "summary"]:   # day came: the lock is over
		_unlock()
		return false
	_lock_lost_t += delta
	_lock_none_t = 0.0 if _creatures_alive() else _lock_none_t + delta
	if _lock_none_t >= LOCK_CLEAR:
		_unlock()
		lock_cleared.emit()
		return false
	_lock_retry -= delta
	if _lock_retry <= 0.0:
		_lock_retry = 0.15
		var nxt := _pick_ahead(null)
		if nxt:
			_lock_on(nxt)
			return false
	return _lock_lost_t < LOCK_GRACE


func _lock_valid() -> bool:
	return is_instance_valid(lock_target) and lock_target.visible and lock_target.get("health") != null \
		and not lock_target.health.is_dead() and lock_target.global_position.distance_to(global_position) < 32.0


func _set_flash(v: float) -> void:
	if _model == null:
		return
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_instance_shader_parameter("flash", v)


## Procedural animation: walk cycle, idle breathing, aiming arm with recoil.
func _animate(delta: float) -> void:
	if _model == null or not is_instance_valid(_model):
		return
	_walk = move_toward(_walk, 1.0 if moving else 0.0, delta * 6.0)
	_phase += delta * 11.0 * _walk
	_recoil = move_toward(_recoil, 0.0, delta * 9.0)
	var s := sin(_phase)
	var gs := get_tree().root.get_node_or_null("GameState")
	var store_hours: bool = gs != null and gs.s.phase in ["day", "summary"]
	var gun := _model.get_node_or_null("Torso/ArmR/Gun") as Node3D
	if gun:
		gun.visible = not store_hours
	_model.rotation.y = lerp_angle(_model.rotation.y, aim_yaw, 1.0 - exp(-20.0 * delta))
	if _whirl > 0.0:   # the Ipo-ipo: one full turn, fast out of the wind-up and easing at the end
		_whirl = move_toward(_whirl, 0.0, delta / GunRules.WHIRL_SEC)
		_model.rotation.y = aim_yaw + TAU * ease(1.0 - _whirl, 0.55)
	_model.rotation.x = lerpf(_model.rotation.x, -PI * 0.45 if downed else 0.0, 1.0 - exp(-8.0 * delta))
	_model.position.y = absf(s) * 0.06 * _walk
	var torso := _model.get_node("Torso") as Node3D
	torso.rotation.x = 0.1 * _walk - 0.06 * _recoil
	torso.rotation.z = s * 0.04 * _walk
	torso.scale.y = 1.0 + sin(_t * 2.2) * 0.015 * (1.0 - _walk)
	(_model.get_node("LegL") as Node3D).rotation.x = s * 0.65 * _walk
	(_model.get_node("LegR") as Node3D).rotation.x = -s * 0.65 * _walk
	# Every axis of both arms is set here each frame: a pose below (a pat, a pet held, a ride) turns them about z
	# too, and with only x reset the right arm stayed splayed out after a pat (user: "the right arm is not
	# aligned properly").
	var arm_l := torso.get_node("ArmL") as Node3D
	arm_l.rotation = Vector3(-s * 0.55 * _walk + sin(_t * 2.2) * 0.04, 0.0, -0.08)
	var arm_r := torso.get_node("ArmR") as Node3D
	arm_r.rotation = Vector3((-PI * 0.5 - aim_pitch - 0.35 * _recoil) if not store_hours else (s * 0.55 * _walk), 0.0, 0.08)
	_refresh_gun()
	aiming = is_instance_valid(lock_target)
	if aiming and not store_hours:
		# Two-handed aiming stance: left hand supports the gun, slight crouch.
		arm_l.rotation.x = -PI * 0.5 - 0.1
		arm_l.rotation.z = 0.45
		torso.rotation.x = 0.12 - 0.06 * _recoil
		_model.position.y = -0.04
	arm_r.position.z = -0.06 * _recoil
	if _cast > 0.0:   # Kidlat: the left arm straight up to the sky, then thrown down at the marker
		var ck := 1.0 - _cast
		arm_l.rotation.x = lerpf(-0.3, -3.0, ease(clampf(ck / 0.4, 0.0, 1.0), 0.5)) if ck < 0.45 \
				else lerpf(-3.0, -1.35, clampf((ck - 0.45) / 0.12, 0.0, 1.0))
		arm_l.rotation.z = 0.15
		torso.rotation.x += -0.12 if ck < 0.45 else 0.14
	elif kidlat_aiming:   # gathering it: the left hand raised, palm out
		arm_l.rotation.x = -2.0 + sin(_t * 14.0) * 0.05
		arm_l.rotation.z = 0.3
	if _pat_anim > 0.0:   # patting: turn to the partner, gun away, the right arm up to their head and stroking
		_pat_anim -= delta
		var other := get_parent().get_node_or_null(_pat_who) as Node3D
		if other:
			var to := other.global_position - global_position
			_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-12.0 * delta))
		if gun:
			gun.visible = false
		# Reaching out and up to the partner's head (not straight up), stroking side to side.
		var reach_in := clampf((2.0 - _pat_anim) / 0.25, 0.0, 1.0)
		arm_r.rotation.x = lerpf(-0.2, -2.05 + sin(_t * 10.0) * 0.14, reach_in)
		arm_r.rotation.z = lerpf(0.0, 0.3 + sin(_t * 10.0) * 0.18, reach_in)
		arm_r.position.z = 0.0
	if _reach_t > 0.0:   # used something (a shelf, a box, the counter, the fridge, a pet): the right arm out to it
		_reach_t -= delta
		var k := ReachPose.weight(REACH_SEC - _reach_t, REACH_SEC)
		var to := _reach_to - arm_r.global_position
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(to.x, to.z), k)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(ReachPose.arm_pitch(to), 0.0, 0.0), k)
		if gun:
			gun.visible = false
	var crate: String = str(gs.s.get("carrying", {}).get(name, "")) if gs else ""
	_show_crate(crate != "")
	if crate != "":   # a box from the bodega: both arms out under it
		arm_l.rotation = Vector3(-1.25, 0, 0.18)
		arm_r.rotation = Vector3(-1.25, 0, -0.18)
		if gun:
			gun.visible = false
	if gs and PetRules.carrying(gs.s, name.to_int()) != "":   # both arms out under the pet held in front
		arm_l.rotation = Vector3(-1.2, 0, 0.35)
		arm_r.rotation = Vector3(-1.2, 0, -0.35)
	var head := torso.get_node("Head") as Node3D
	head.rotation.z = -s * 0.05 * _walk
	head.rotation.x = -0.05 * _walk - (aim_pitch * 0.6 if not store_hours else 0.0)   # looks up and down with the aim
	torso.rotation.x -= aim_pitch * 0.12 if not store_hours else 0.0
	_ride_pose(delta)


func _update_aim() -> void:
	if bot:
		var target := get_tree().current_scene.get_node_or_null("Dummy") as Node3D
		var best := 1e9
		var enemies := get_tree().current_scene.get_node_or_null("Enemies")
		if enemies:
			for e: Node3D in enemies.get_children():
				var d := e.global_position.distance_to(global_position)
				if d < best and e.visible:
					best = d
					target = e
		if target:
			_aim = PlayerMotion.aim_direction(global_position, target.global_position, _aim)
		return
	var hold := _chain_tick(get_physics_process_delta_time())
	if _lock_valid():
		_aim = PlayerMotion.aim_direction(global_position, lock_target.global_position, _aim)
		var to := body_center(lock_target) - muzzle_point()
		aim_pitch = asin(clampf(to.normalized().y, -1.0, 1.0)) if to.length() > 0.1 else 0.0
		return
	if hold:
		return   # hold the aim (and its pitch) where the last one fell
	aim_pitch = 0.0
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.3:
		var w := _rig().to_world(stick)
		_aim = Vector3(w.x, 0, w.y).normalized()
		return
	if _touch_mode():
		# No cursor on a phone: with the aim stick let go, face the way you walk (twin-stick style).
		if _in_move.length() > 0.2:
			_aim = Vector3(_in_move.x, 0, _in_move.y).normalized()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mp := get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP, 1.0).intersects_ray(cam.project_ray_origin(mp), cam.project_ray_normal(mp))
	if hit != null:
		_aim = PlayerMotion.aim_direction(global_position, hit, _aim)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
