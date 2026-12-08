class_name TierStage
extends Node3D
## The makeover reveal (9 s, in the live world): a light in the brand's colour sweeps the empty lot, the new store
## builds itself left to right, its signs flicker on, the tier's own signature plays, the camera pulls back through
## brand confetti and a stamp card says what is new. Only copies and effects: TierMakeover gives the real building
## back at the end, on skip, on abort and when the stage leaves the tree.
##
## Everything runs off the scene's clock (scene_time), so a skip can leave nothing half-animated behind.

const LENGTH := 9.0
const BUILD_AT := 1.0
const SIGN_AT := 3.6          # the signs flicker twice, then light column by column
const SIGNATURE_AT := 4.35
const PULL_AT := 5.2
const BURSTS := [5.35, 5.85, 6.4]
const CARD_AT := 7.0

var cam: Camera3D
var _tier := 2
var _store: Node
var _make: TierMakeover
var _decor: Node
var _card: TierCard
var _rect := Rect2()
var _sweep: OmniLight3D
var _line: Node3D                 # the sweep: a bright line on the ground with a curtain of brand light over it
var _spot: OmniLight3D            # the signature's own flash
var _puffs := {}                  # part index -> CPUParticles3D
var _bursts: Array[CPUParticles3D] = []
var _fired := {}
var _done := false


func _init(tier := 2) -> void:
	_tier = clampi(tier, 2, 5)


func _ready() -> void:
	_rect = StoreLayout.footprint(_tier)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 300.0
	add_child(cam)
	_store = get_parent().get("_store") if get_parent() != null else null
	_take_apart()
	var info: Dictionary = StoreTiers.TIERS[_tier - 1]
	_card = TierCard.new(info, TierNews.lines(_tier))
	add_child(_card)
	_build_fx(info)
	scene_time(0.0, 0.0)


func scene_time(t: float, _delta: float) -> void:
	if cam == null:
		return
	_frame(t)
	# A joined player's store can rebuild a moment after the scene starts (its snapshot came late): take the new one.
	if not _done and is_instance_valid(_store) and _store.get("_decor") != _decor and t < SIGN_AT:
		_take_apart()
	if t >= LENGTH:
		_give_back()
	if _make != null and not _done:
		_make.keep_hidden(_loose_nodes())
		_make.animate(t - BUILD_AT, clampf((t - SIGNATURE_AT) / 0.6, 0.0, 1.0))
		_make.light_columns(_columns_lit(t))
		if _tier == 3:
			_make.light_signature(t >= SIGNATURE_AT + 0.15 and not (t > SIGNATURE_AT + 0.25 and t < SIGNATURE_AT + 0.35))
	if is_inside_tree():   # particles and the card need a screen
		_run_fx(t)
		_place_card(t)


func _place_card(t: float) -> void:
	var vp := get_viewport().get_visible_rect()
	var safe := vp
	var touch := get_tree().root.get_node_or_null("Touch")
	if touch != null and touch.has_method("safe_rect"):
		safe = touch.safe_rect()
	var bar := vp.size.y * Cutscene.BAR_SHARE
	_card.show_time(t - CARD_AT, safe.intersection(Rect2(0, bar + 6.0, vp.size.x, vp.size.y - bar * 2.0 - 12.0)))


func _exit_tree() -> void:
	_give_back()


## How many columns of lamps and signs are on: dark, two flickers, then on from left to right.
func _columns_lit(t: float) -> int:
	var k := t - SIGN_AT
	if k < 0.0:
		return 0
	if k < 0.36:
		return TierMakeover.COLUMNS if fmod(k, 0.18) < 0.08 else 0
	return int((k - 0.36) / 0.09) + 1


func _take_apart() -> void:
	if _make != null:
		_make.restore()
		_make.queue_free()
		_make = null
	if not is_instance_valid(_store):
		return
	var decor := _store.get("_decor") as Node3D
	if decor == null:
		return
	_decor = decor
	_make = TierMakeover.new()
	add_child(_make)
	_make.capture(decor, _loose_nodes(), _rect, _tier)


## What would stand in mid-air over an empty lot: staff, pets, customers, markers, the roof's ladder and tower pads.
func _loose_nodes() -> Array:
	if not is_instance_valid(_store):
		return []
	var others: Array = []
	for c in _store.get_children():
		if c != _decor:
			others.append(c)
	var roof = get_parent().get("_roof")
	if roof is Node3D:
		others.append(roof)
	var towers = get_parent().get("_towers")
	if towers is Node:
		for c in (towers as Node).get_children():
			if c is Node3D and (c as Node3D).position.y > 3.0:   # the roof's tower pads and towers
				others.append(c)
	return others


func _give_back() -> void:
	_done = true
	if _make != null:
		_make.restore()


## The camera. `fit` is the distance at which the whole front fills the screen's width (a phone is wider than a PC).
func _frame(t: float) -> void:
	var cx := _rect.get_center().x
	var fz := _rect.end.y
	var xl := _rect.position.x
	var xr := _rect.end.x
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var tan_v := tan(deg_to_rad(cam.fov * 0.5))
	var fit := maxf((_rect.size.x * 0.5 + 1.4) / (tan_v * size.x / maxf(1.0, size.y)), 4.2 / tan_v) + 1.4
	var sign_y := 5.0 if _tier == 5 else 4.4
	var low := [Vector3(xl - 1.0, 0.7, fz + 6.5), Vector3(xl + 3.5, 0.5, fz)]
	var circle_a := [_orbit(-38.0, fit, 1.3), Vector3(cx, 2.0, fz)]
	var circle_b := [_orbit(0.0, fit, 3.0), Vector3(cx, 2.6, fz)]
	var close := [Vector3(cx - 1.4, 2.8, fz + fit * 0.88), Vector3(cx, sign_y - 1.1, fz)]
	var closer := [Vector3(cx + 1.0, 3.2, fz + fit * 0.8), Vector3(cx, sign_y - 0.9, fz)]
	if _tier == 3:   # round to the light-box pole by the front-right corner
		closer = [Vector3(xr - 2.6, 3.0, fz + 9.0), Vector3(xr - 0.6, 3.9, fz + 0.6)]
	elif _tier == 4:   # down to the welcome banner
		closer = [Vector3(cx + 0.9, 2.6, fz + 7.6), Vector3(cx, 3.0, fz + 1.5)]
	var whole := [Vector3(cx + _rect.size.x * 0.16, 4.8, fz + fit + 1.6), Vector3(cx, 2.4, fz)]
	# for the card: the building sits high in the frame, the card under it
	var card := [Vector3(cx + _rect.size.x * 0.05, 4.4, fz + fit + 6.0), Vector3(cx, -0.1, fz)]
	var a := low
	var b := [low[0] + Vector3(0.8, 0.1, -0.4), low[1] + Vector3(1.0, 0.0, 0.0)]
	var k := smoothstep(0.0, BUILD_AT, t)
	if t >= SIGN_AT + 3.3:
		a = whole
		b = card
		k = smoothstep(SIGN_AT + 3.3, CARD_AT + 0.4, t)
	elif t >= PULL_AT:
		a = closer
		b = whole
		k = smoothstep(PULL_AT, PULL_AT + 1.3, t)
	elif t >= SIGNATURE_AT - 0.15:
		a = close
		b = closer
		k = smoothstep(SIGNATURE_AT - 0.15, PULL_AT - 0.2, t)
	elif t >= SIGN_AT - 0.3:
		a = circle_b
		b = close
		k = smoothstep(SIGN_AT - 0.3, SIGNATURE_AT - 0.15, t)
	elif t >= BUILD_AT:
		var yaw := lerpf(-38.0, 0.0, smoothstep(BUILD_AT, SIGN_AT - 0.3, t))
		var swing := [_orbit(yaw, fit, lerpf(1.3, 3.0, smoothstep(BUILD_AT, SIGN_AT - 0.3, t))), circle_a[1].lerp(circle_b[1], smoothstep(BUILD_AT, SIGN_AT - 0.3, t))]
		a = b
		b = swing
		k = smoothstep(BUILD_AT, BUILD_AT + 0.8, t)
	var from: Vector3 = (a[0] as Vector3).lerp(b[0], k)
	var look: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	if t > CARD_AT + 0.4:
		from.x -= 0.7 * (t - CARD_AT - 0.4) / (LENGTH - CARD_AT - 0.4)
	cam.transform = Transform3D(Basis.looking_at(look - from, Vector3.UP), from)


func _orbit(yaw_deg: float, radius: float, height: float) -> Vector3:
	var yaw := deg_to_rad(yaw_deg)
	return Vector3(_rect.get_center().x + sin(yaw) * radius, height, _rect.end.y + cos(yaw) * radius)


func _build_fx(info: Dictionary) -> void:
	var board: Color = info.board
	var fz := _rect.end.y
	var lights := GraphicsQuality.current() > GraphicsQuality.SMOOTH
	_line = Node3D.new()
	add_child(_line)
	_slab(Vector3(0.14, 0.06, 2.4), Vector3(0, 0, 0), Color(board.lightened(0.5), 1.0))
	for i in 3:   # a blade of light: three soft layers read as a glow without any post effect
		var h := 2.4 - 0.7 * i
		_slab(Vector3(0.05 + 0.17 * i, h, 0.08 + 0.1 * i), Vector3(0, h * 0.5, 0), Color(board.lightened(0.25), 0.55 - 0.17 * i))
	if lights:
		_sweep = _omni(board.lightened(0.2), 7.0)
		_spot = _omni(Color("fff1cf") if _tier != 3 else board.lightened(0.4), 6.0)
		_spot.position = Vector3(_rect.end.x + 0.7, 4.6, fz + 2.2) if _tier == 3 else Vector3(_rect.get_center().x, 4.0, fz + 2.8)
	if _make != null:
		for i in _make.parts.size():
			var puff := _dust()
			var col := float(i / 2) + 0.5
			puff.position = Vector3(_rect.position.x + _rect.size.x * col / float(TierMakeover.COLUMNS),
				0.15 if i % 2 == 0 else 3.6, fz + 0.5)
			add_child(puff)
			_puffs[i] = puff
	var uniform := StaffRules.uniform(_tier)
	var colors := PackedColorArray([board, uniform[0], uniform[1], Color.WHITE, info.band])
	var spots := [Vector3(_rect.position.x + 0.5, 0.8, fz + 2.2), Vector3(_rect.end.x - 0.5, 0.8, fz + 2.2),
		Vector3(_rect.get_center().x, 4.6, fz + 1.8)]
	for p in spots:
		var c := _confetti(colors)
		c.position = p
		add_child(c)
		_bursts.append(c)


func _slab(size: Vector3, at: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = m
	mi.mesh = box
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.add_child(mi)


func _run_fx(t: float) -> void:
	var fz := _rect.end.y
	var k := clampf((t - 0.15) / 0.95, 0.0, 1.0)
	var x := lerpf(_rect.position.x - 0.5, _rect.end.x + 0.5, smoothstep(0.0, 1.0, k))
	_line.visible = k > 0.0 and k < 1.0
	_line.position = Vector3(x, 0.07, fz + 0.2)
	if _sweep != null:
		_sweep.position = Vector3(x, 1.2, fz + 1.4)
		_sweep.light_energy = 3.5 * sin(PI * k) + 0.9 * clampf((t - SIGN_AT) / 0.6, 0.0, 1.0)
		if t >= SIGN_AT:   # afterwards a soft brand glow over the front
			_sweep.position = Vector3(_rect.get_center().x, 3.2, fz + 3.5)
	if _spot != null:
		var s := t - SIGNATURE_AT - 0.15
		_spot.light_energy = (1.2 + 3.0 * maxf(0.0, 1.0 - s / 0.5)) if s >= 0.0 else 0.0
	for i in _puffs:
		if t >= BUILD_AT + TierMakeover.part_at(i) + 0.2:
			_once(_puffs[i])
	for i in _bursts.size():
		if t >= float(BURSTS[i]):
			_once(_bursts[i])


func _once(p: CPUParticles3D) -> void:
	if _fired.has(p):
		return
	_fired[p] = true
	p.restart()
	p.emitting = true


func _omni(color: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = 0.0
	l.shadow_enabled = false
	add_child(l)
	return l


func _confetti(colors: PackedColorArray) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = 55
	c.lifetime = 2.6
	c.direction = Vector3(0, 1, 0)
	c.spread = 55.0
	c.initial_velocity_min = 3.5
	c.initial_velocity_max = 8.0
	c.gravity = Vector3(0, -5.0, 0)
	c.damping_min = 0.5
	c.damping_max = 1.5
	c.angle_max = 360.0
	c.angular_velocity_min = -360.0
	c.angular_velocity_max = 360.0
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.17)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	c.mesh = q
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size()))
	g.offsets = offsets
	g.colors = colors
	c.color_initial_ramp = g
	return c


func _dust() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.9
	c.amount = 14
	c.lifetime = 1.1
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(_rect.size.x / float(TierMakeover.COLUMNS) * 0.5, 0.1, 0.7)
	c.direction = Vector3(0, 0.4, 1)
	c.spread = 80.0
	c.initial_velocity_min = 0.4
	c.initial_velocity_max = 1.4
	c.gravity = Vector3(0, -0.3, 0)
	c.damping_min = 0.8
	c.damping_max = 1.6
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.86, 0.76, 0.6, 0.55)
	m.albedo_texture = _soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	q.material = m
	c.mesh = q
	return c


func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex
