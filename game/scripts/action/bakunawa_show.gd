class_name BakunawaShow
extends Node3D
## What the Bakunawa night looks like, on every peer. It follows `BakunawaRules.stage(GameState.s)` every frame, so a
## partner who joins late sees the right thing; the events only add the one-offs (banners, dive rings, pot jumps).
## The serpent's head is a Zombie (BakunawaEvent); this draws its body behind it, a shadow under it, the two pots,
## the dimmed violet light, the moon picture (MoonHud) and the hint by a pot.

const SEGMENTS := 14
const SEG_GAP := 0.8           # m between segments, along the head's own path
const TRAIL_N := 64
const TRAIL_STEP := 0.06        # s between remembered head positions
const SUN_E := 0.5             # the eclipse light: dimmer than a night, never black (a phone outdoors)
const AMBIENT_E := 0.4
const SUN_COLOR := Color("8a7bd8")
const LIGHT_IN_SEC := 3.0
const LIGHT_OUT_SEC := 1.5
const WIN_OUT_SEC := 1.0
const POT_JUMP := 0.1
const FLASH_SEC := 0.6
const PHONE_TOP := 138.0         # under the phone's speed / skip-wave buttons, which sit below the top bar

var _feel: Node
var _world: Node
var _moon: MoonHud
var _body: MultiMeshInstance3D
var _tail: MeshInstance3D
var _shadow: MeshInstance3D
var _pots: Array[Node3D] = []
var _jump: Array[float] = [0.0, 0.0]
var _ring_mat: StandardMaterial3D
var _pulse_t := 0.0
var _hint: Label3D
var _head: Node3D
var _find_t := 0.0
var _trail := PackedVector3Array()
var _trail_head := 0
var _trail_t := 0.0
var _stage := ""
var _stage_t := 0.0
var _blend := 0.0                # 0 = the normal night, 1 = the eclipse
var _base := {}                  # the world's light before it dimmed: {e, c, a}


func _ready() -> void:
	_feel = get_parent()
	_world = _feel.get_parent()
	_trail.resize(TRAIL_N)
	_build_body()
	_build_pots()
	_hint = Label3D.new()
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.no_depth_test = true
	_hint.fixed_size = true
	_hint.pixel_size = 0.00014
	_hint.font_size = 48
	_hint.outline_size = 14
	_hint.modulate = Color("ffd166")
	_hint.visible = false
	add_child(_hint)
	var hud: Control = _feel.get("hud")
	if hud:
		_moon = MoonHud.new()
		hud.get_parent().add_child(_moon)
	GameState.event.connect(_on_event)
	set_process(true)


func _build_body() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # readable under the eclipse light
	mat.albedo_color = Color(0.85, 0.85, 0.85)                # unshaded would glow beside the lit head
	var segment := NewCreatureModels.bakunawa_segment()
	segment.surface_set_material(0, mat)
	mm.mesh = segment
	mm.instance_count = SEGMENTS
	for k in SEGMENTS:
		mm.set_instance_color(k, Color.WHITE.lerp(Color(0.7, 0.72, 0.95), float(k) / (SEGMENTS - 1)))
	_body = MultiMeshInstance3D.new()
	_body.multimesh = mm
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 12, 80))
	_body.visible = false
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it is posed every frame, not in physics
	add_child(_body)
	var fluke := NewCreatureModels.bakunawa_tail()
	fluke.surface_set_material(0, mat)
	_tail = MeshInstance3D.new()
	_tail.mesh = fluke
	_tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tail.visible = false
	add_child(_tail)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.3
	disc.bottom_radius = 1.3
	disc.height = 0.02
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0, 0, 0, 0.4)
	disc.material = dm
	_shadow = MeshInstance3D.new()
	_shadow.mesh = disc
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	add_child(_shadow)


## Two kaldero on stumps at BakunawaRules.POTS, shared meshes, each with a gold ring on the ground that shows it can
## be banged.
func _build_pots() -> void:
	var mesh := NewCreatureModels.bakunawa_pot()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.66
	torus.outer_radius = 0.8
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color("ffd166")
	torus.material = glow
	_ring_mat = glow
	for p: Vector3 in BakunawaRules.POTS:
		var pot := Node3D.new()
		pot.position = p
		for m: Mesh in [mesh, torus]:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pot.add_child(mi)
		(pot.get_child(1) as Node3D).position.y = 0.08
		(pot.get_child(1) as Node3D).scale.y = 0.25
		pot.visible = false
		add_child(pot)
		_pots.append(pot)


func _process(delta: float) -> void:
	var s: Dictionary = GameState.s
	var st := BakunawaRules.stage(s)
	var live := BakunawaRules.live(s)
	if st != _stage:
		_stage = st
		_stage_t = 0.0
	_stage_t += delta
	_find_head(delta)
	_trail_tick(delta, live)
	_show_world(live, delta)
	_show_hud(s, live, delta)
	_show_light(st, delta)
	_pots_tick(s, live, delta)


# --- the head, its body and its shadow ----------------------------------------------------

func _find_head(delta: float) -> void:
	_find_t -= delta
	if is_instance_valid(_head) or _find_t > 0.0:
		return
	_find_t = 0.25
	_head = null
	var enemies := _world.get_node_or_null("Enemies")
	if enemies == null:
		return
	for e in enemies.get_children():
		if str(e.get("type")) == "bakunawa":
			_head = e
			_prefill()
			return


## A new head: the trail starts as the circle it has just been flying, so the body is whole from its first frame.
func _prefill() -> void:
	for k in TRAIL_N:
		_trail[k] = BakunawaRules.circle(-float(k) * TRAIL_STEP)
	_trail_head = 0


func _trail_tick(delta: float, live: bool) -> void:
	if not live or not is_instance_valid(_head):
		return
	_trail_t += delta
	if _trail_t < TRAIL_STEP:
		return
	_trail_t = 0.0
	_trail_head = (_trail_head + TRAIL_N - 1) % TRAIL_N   # the oldest slot becomes the newest
	_trail[_trail_head] = _head.global_position


func _show_world(live: bool, _delta: float) -> void:
	var on := live and is_instance_valid(_head)
	_body.visible = on
	_tail.visible = on
	_shadow.visible = on
	if not on:
		return
	var head := _head.global_position
	_shadow.global_position = Vector3(head.x, 0.07, head.z)
	var mm := _body.multimesh
	var back := head
	var toward := Vector3.BACK
	var k := 0
	var walked := 0.0
	var want := SEG_GAP
	var i := 0
	var at := head
	var size := 1.0
	while k < SEGMENTS and i < TRAIL_N:
		var p := _trail[(_trail_head + i) % TRAIL_N]
		var d := back.distance_to(p)
		if d > 0.001:
			toward = (back - p) / d
		while k < SEGMENTS and walked + d >= want:
			at = back.lerp(p, (want - walked) / maxf(d, 0.0001))
			size = _seg_size(k)
			mm.set_instance_transform(k, Transform3D(_facing(toward).scaled_local(Vector3.ONE * size), at))
			k += 1
			want += SEG_GAP
		walked += d
		back = p
		i += 1
	while k < SEGMENTS:   # a trail too short (never in practice): the rest stays on the last point
		at = back
		size = _seg_size(k)
		mm.set_instance_transform(k, Transform3D(_facing(toward).scaled_local(Vector3.ONE * size), at))
		k += 1
	_tail.global_transform = Transform3D(_facing(toward).scaled_local(Vector3.ONE * size), at - toward * size * 0.55)


## Thick behind the head, tapering to the tail; still wide enough at the end to read from the night camera.
static func _seg_size(k: int) -> float:
	return lerpf(1.5, 0.7, float(k) / (SEGMENTS - 1))


## +Z along `dir`. A dive can point straight down, where "up" cannot be UP.
static func _facing(dir: Vector3) -> Basis:
	return Basis.looking_at(dir, Vector3.FORWARD if absf(dir.y) > 0.98 else Vector3.UP, true)


# --- the HUD picture --------------------------------------------------------------------------

func _show_hud(s: Dictionary, live: bool, delta: float) -> void:
	if _moon == null:
		return
	var b: Dictionary = s.get("night", {}).get("bakunawa", {})
	_moon.shown = live or (_stage == "won" and _stage_t < 1.2)
	_moon.stage = _stage
	_moon.rise_t = _stage_t if _stage == "rise" else BakunawaRules.RISE_SEC
	_moon.left = int(b.get("left", 0))
	_moon.noise = int(b.get("noise", 0))
	if is_instance_valid(_head) and _head.get("health"):
		_moon.hp_frac = float(_head.health.hp) / maxf(1.0, float(_head.health.max_hp))
	_moon.flash = maxf(0.0, _moon.flash - delta)
	# The banner sits under the picture while it shows, and under the badge after.
	var touch := get_tree().root.get_node_or_null("Touch")
	_moon.top = PHONE_TOP if touch and bool(touch.get("active")) else MoonHud.TOP
	var hud: Control = _feel.get("hud")
	if hud:
		var base := maxf(hud.size.y * 0.24, 180.0)   # where FeelHud puts its banner's baseline
		var pic := _moon.shown and _moon.rise_t < BakunawaRules.RISE_SEC
		var below := MoonHud.PIC.y if pic else MoonHud.BADGE.y
		hud.top_inset = maxf(0.0, _moon.top + below + 62.0 - base) if _moon.shown else 0.0


# --- the light ------------------------------------------------------------------------------------

func _show_light(st: String, delta: float) -> void:
	var goal := 1.0 if st in BakunawaRules.LIVE else 0.0
	if goal == 0.0 and _blend == 0.0:
		return
	var s: Dictionary = GameState.s
	var sun := _world.get_node_or_null("Sun") as DirectionalLight3D
	var env := _world.get("_env") as Environment
	var nightmare: Dictionary = _world.get("_nm_base") if _world.get("_nm_base") != null else {}
	if sun == null or env == null or not nightmare.is_empty():   # the final boss's own look: leave it alone
		_blend = 0.0
		_base.clear()
		return
	if str(s.get("phase", "")) != "night":   # dawn sets its own light: drop ours without putting anything back
		_blend = 0.0
		_base.clear()
		return
	if _base.is_empty():
		_base = {"e": sun.light_energy, "c": sun.light_color, "a": env.ambient_light_energy}
	var dur := LIGHT_IN_SEC if goal > 0.0 else (WIN_OUT_SEC if st == "won" else LIGHT_OUT_SEC)
	_blend = move_toward(_blend, goal, delta / dur)
	var k := smoothstep(0.0, 1.0, _blend)
	sun.light_energy = lerpf(_base.e, minf(_base.e, SUN_E), k)
	sun.light_color = (_base.c as Color).lerp(SUN_COLOR, k)
	env.ambient_light_energy = lerpf(_base.a, minf(_base.a, AMBIENT_E), k)
	if _blend == 0.0:
		_base.clear()


# --- pots and the hint --------------------------------------------------------------------------------

func _pots_tick(s: Dictionary, live: bool, delta: float) -> void:
	var ready := live and BakunawaRules.stage(s) != "stun"   # as BakunawaRules.pot_near: no banging a crashed serpent
	_pulse_t += delta
	var beat := 0.5 + 0.5 * sin(_pulse_t * 4.0)
	_ring_mat.albedo_color.a = 0.35 + 0.5 * beat
	for i in _pots.size():
		_pots[i].visible = live
		_jump[i] = maxf(0.0, _jump[i] - delta)
		_pots[i].position.y = sin(_jump[i] / 0.18 * PI) * POT_JUMP if _jump[i] > 0.0 else 0.0
		(_pots[i].get_child(0) as Node3D).scale = Vector3.ONE * (1.0 + 0.07 * beat if ready else 1.0)
		(_pots[i].get_child(1) as Node3D).visible = ready
	var me := _world.get("_me") as Node3D
	var near := -1
	if live and is_instance_valid(me) and BakunawaRules.pot_near(s, me.global_position):
		var best := INF
		for i in _pots.size():
			var d := Vector2(me.global_position.x - _pots[i].position.x, me.global_position.z - _pots[i].position.z).length()
			if d < best:
				best = d
				near = i
	_hint.visible = near >= 0
	if near >= 0:
		var touch := get_tree().root.get_node_or_null("Touch")
		_hint.text = "Tap Bang!" if touch and bool(touch.get("active")) else "[F] Bang the pot!"
		_hint.global_position = _pots[near].global_position + Vector3(0, 1.7, 0)


# --- events ---------------------------------------------------------------------------------------------

func _on_event(name: String, data: Dictionary) -> void:
	match name:
		"bakunawa_start":
			_announce("THE BAKUNAWA IS EATING THE MOON!", "", Color("b48bff"), 3.0)
			Snd.play(self, "bakunawa_rise", null, -2.0)
			get_tree().create_timer(BakunawaRules.RISE_SEC).timeout.connect(
					_announce.bind("BANG THE POTS!", "Shoot it, or bang the pots by the store!", Color("ffd166"), 3.5))
		"bakunawa_dive":
			_dive(Vector3(float(data.get("x", 0.0)), 0.0, float(data.get("z", 0.0))))
		"bakunawa_bang":
			_bang(data)
		"bakunawa_stun":
			Snd.play(self, "bakunawa_roar", null, -4.0)
			_announce("IT CRASHED!", "Hit it now: double damage!", Color("ff9a3c"), 2.0)
		"bakunawa_end":
			if bool(data.get("won", false)):
				_announce("THE MOON IS FREE!", "+₱%d  and a Moonstone" % int(data.get("coins", 0)), Color("7df9ff"), 4.0)
				Snd.play(self, "bakunawa_down", null, -2.0)
				if _moon:
					_moon.flash = FLASH_SEC
			else:
				_announce("It got away...", "this time.", Color("fff4d6"), 3.0)
		"day_start", "memory_start":
			if _moon:
				_moon.shown = false


func _announce(title: String, sub: String, color: Color, sec: float) -> void:
	get_tree().call_group("action_feel", "announce", title, sub, color, sec)


## A violet ring marks where it will land; on landing the ground shakes and it bites.
func _dive(at: Vector3) -> void:
	var ring := FxKit.ground("gaze", Color("b48bff"), BakunawaRules.DIVE_R)
	_world.add_child(ring)
	ring.global_position = at + Vector3(0, 0.14, 0)
	FxKit.play(ring, BakunawaRules.DIVE_WARN)
	get_tree().create_timer(BakunawaRules.DIVE_WARN).timeout.connect(func() -> void:
		Snd.play(self, "bakunawa_bite", at, 0.0)
		if _world.has_method("shake_at"):
			_world.shake_at(at, 0.7, 40.0))


func _bang(data: Dictionary) -> void:
	var at := Vector3(float(data.get("x", 0.0)), 0.0, float(data.get("z", 0.0)))
	var best := 0
	for i in _pots.size():
		if _pots[i].position.distance_to(at) < _pots[best].position.distance_to(at):
			best = i
	_jump[best] = 0.18
	Snd.play(self, "pot", _pots[best].global_position, -2.0 if not bool(data.get("together", false)) else 1.0)
	var ring := FxKit.ground("shock", Color("ffd166"), 1.3)
	_world.add_child(ring)
	ring.global_position = _pots[best].global_position + Vector3(0, 0.14, 0)
	FxKit.play(ring, 0.4)
