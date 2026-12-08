class_name FlanBuddy
extends Node3D
## Flan as a pet: a smooth, glossy, chibi leche flan puppy about 0.45 m tall that trots after HER once Flan has moved
## in. Everything here is local and cosmetic: every peer works it out from the synced player positions and the shared
## state, nothing is sent and nothing is saved. It is built from a few primitive meshes (not voxels), so it reads as a
## collectible figure walking around the store.
##
## Our own character: short round cream ears with a caramel inner ear, caramel glaze with uneven drips, a heart nose, a red
## collar. No hat, no beret, no floppy ears.

const INTERACT_LAYER := 256         # the player's ray layer (the same number as StoreInterior.INTERACT_LAYER)
const FOLLOW := 1.2                 # m behind her
const SIDE := 0.45                  # m to her right, so it is not in the middle of her trail
const NAP_AFTER := 12.0             # s of her standing still before it curls up
const TELEPORT_GAP := 8.0           # m behind: it pops to her instead of running
const BODY_R := 0.2                 # its half-width on the floor, for the walls
const SHOWN := ["day", "dawn", "summary", "night"]   # no pet in a memory chapter or on an expedition

const HEAD_AT := Vector3(0, 0.285, 0)
const HEAD_R := Vector3(0.179, 0.152, 0.16)
const FACE_ARC := Vector2(0.85, 0.45)   # azimuth and elevation (rad) the face patch covers, either side of the front

var world: Node   # set before add_child

var _her: Node3D
var _rig: Node3D                  # everything that squashes, hops and rolls
var _head: Node3D
var _body: MeshInstance3D
var _ears: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _paws: Array[Node3D] = []
var _tail: Node3D
var _hit: StaticBody3D

var _target := Vector3.ZERO
var _heading := Vector2(0, 1)     # which way she walks (unit, x/z): "behind her" is the other way
var _her_prev := Vector3.INF
var _her_speed := 0.0
var _her_idle := 0.0
var _ground_y := 0.0
var _moving := false
var _night := false
var _snapping := false
var _refresh_in := 0.0
var _retarget_in := 0.0
var _blink_in := 3.0
var _twitch_in := 5.0
var _z_in := 0.0
var _clock := 0.0
var _step := 0.0
var _sit := 0.0                   # 0 standing .. 1 sitting
var _nap := 0.0                   # 0 awake .. 1 curled up
var _lid := 1.0                   # how open the eyes are: a blink tweens it, sleep closes it
var _squish := Vector3.ONE        # tweened by a poke or a pop
var _hop_y := 0.0
var _hop_spin := 0.0
var _fx: Tween
var _gold := false                # golden, as the Flan on the plate is (PlushRules.golden)

static var _mats := {}
static var _face_tex: ImageTexture


# ------------------------------------------------------------------ the rules (pure, tested)

## Which of the players is HER: the one with her look (the lowest name, so every peer picks the same); with no such look
## the host's player ("1"), else the first. `looks`: node name -> look id. "" when there is nobody.
static func pick_her(looks: Dictionary) -> String:
	var names: Array = looks.keys()
	names.sort()
	for n: String in names:
		if str(looks[n]) == "her":
			return n
	if looks.has("1"):
		return "1"
	return str(names[0]) if not names.is_empty() else ""


## Where it stands: `dist` m behind her walking direction and `side` m to her right (y = hers).
static func anchor(her: Vector3, heading: Vector2, dist := FOLLOW, side := SIDE) -> Vector3:
	var h := heading.normalized() if heading.length() > 0.01 else Vector2(0, 1)
	var right := Vector2(-h.y, h.x)
	var p := Vector2(her.x, her.z) - h * dist + right * side
	return Vector3(p.x, her.y, p.y)


## Is `spot` in front of her, close enough to be in her way? `look` is the unit direction she looks along.
static func blocks_view(her: Vector3, look: Vector2, spot: Vector3) -> bool:
	if look.length() < 0.01:
		return false
	var d := Vector2(spot.x - her.x, spot.z - her.z)
	var len := d.length()
	return len > 0.05 and len < 3.0 and look.normalized().dot(d / len) > 0.5


## `spot`, unless it is in her view: then beside her and a little behind, out of the way of the counter or whatever she looks at.
static func view_safe(her: Vector3, look: Vector2, spot: Vector3) -> Vector3:
	if not blocks_view(her, look, spot):
		return spot
	var l := look.normalized()
	var p := Vector2(her.x, her.z) + Vector2(-l.y, l.x) * 1.0 - l * 0.6
	return Vector3(p.x, her.y, p.y)


## Has she stood still long enough for it to curl up?
static func should_nap(her_idle_sec: float) -> bool:
	return her_idle_sec >= NAP_AFTER


## Too far behind to run: it pops next to her.
static func should_teleport(gap: float) -> bool:
	return gap > TELEPORT_GAP


## At night it waits, sitting, inside the store at its window (the grown store's first window, else the old one's).
static func night_spot(layout: Dictionary, grown: bool) -> Vector3:
	if grown:
		var nodes: Dictionary = layout.get("nodes", {})
		if nodes.has("w0"):
			return nodes["w0"]
	return StoreNav.NODES["window"]


## How fast it runs to catch up: her pace plus a pull that grows with the gap, never faster than 8 m/s, still when it is there.
static func run_speed(her_speed: float, to_target: float) -> float:
	if to_target < 0.08:
		return 0.0
	return minf(8.0, her_speed + 4.0 * to_target)


# ------------------------------------------------------------------ the look

func _init() -> void:
	top_level = true   # the corner it lives under is turned and moved: this is in world space


func _ready() -> void:
	name = "FlanBuddy"
	_build()
	visible = false


static func _mat(key: String, color: Color, rough := 0.35, rim := 0.35) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.5
		_mats[key] = m
	return _mats[key]


func _custard() -> StandardMaterial3D:
	return _mat("custard", Color("ffd98a"))


func _caramel() -> StandardMaterial3D:
	return _mat("caramel", Color("6e3f1f"), 0.2, 0.3)   # deep flan caramel: brown, not orange (orange + pointy ears read as a cat)


func _sphere(parent: Node3D, r: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 20
	sm.rings = 10
	mi.mesh = sm
	mi.scale = r
	mi.position = at
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A point on the head's skin: `az` round from the front, `el` up from the middle, pushed `out` times further.
static func head_point(az: float, el: float, out := 1.0) -> Vector3:
	return HEAD_AT + Vector3(HEAD_R.x * cos(el) * sin(az), HEAD_R.y * sin(el), HEAD_R.z * cos(el) * cos(az)) * out


func _build() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_body = _sphere(_rig, Vector3(0.125, 0.112, 0.12), Vector3(0, 0.1, 0), _custard())
	_head = Node3D.new()
	_head.name = "Head"
	_rig.add_child(_head)
	_sphere(_head, HEAD_R, HEAD_AT, _custard())
	_head.add_child(_glaze())
	_head.add_child(_face_patch())
	for side: float in [-1.0, 1.0]:
		_eyes.append(_eye(side))
		_ears.append(_ear(side))
	var collar := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.094
	tm.outer_radius = 0.124
	tm.rings = 24
	tm.ring_segments = 8
	collar.mesh = tm
	collar.position = Vector3(0, 0.152, 0.004)
	collar.material_override = _mat("collar", Color("e0334c"), 0.4, 0.3)
	_rig.add_child(collar)
	_sphere(_rig, Vector3(0.017, 0.017, 0.007), Vector3(0, 0.133, 0.118), _mat("gold", Color("ffd166"), 0.3, 0.2))   # the tag
	for spot: Vector3 in [Vector3(-0.065, 0.03, 0.085), Vector3(0.065, 0.03, 0.085), Vector3(-0.07, 0.03, -0.05), Vector3(0.07, 0.03, -0.05)]:
		_paws.append(_sphere(_rig, Vector3(0.038, 0.03, 0.05), spot, _mat("paw", Color("ffe7a8"))))
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.1, -0.115)
	_rig.add_child(_tail)
	_sphere(_tail, Vector3(0.034, 0.034, 0.034), Vector3(0, 0.02, -0.02), _custard())
	_sphere(_tail, Vector3(0.016, 0.016, 0.016), Vector3(0, 0.048, -0.034), _caramel())
	_hit = StaticBody3D.new()   # the click target, like the toys on the shelf
	_hit.collision_layer = INTERACT_LAYER
	_hit.collision_mask = 0
	_hit.set_meta("kind", "plush")
	_hit.set_meta("pid", "buddy")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 0.5, 0.4)
	cs.shape = bs
	cs.position = Vector3(0, 0.25, 0)
	_hit.add_child(cs)
	add_child(_hit)


## The caramel glaze: a cap over the top of the head whose edge runs down in a few uneven drips, so it looks poured on.
func _glaze() -> Node3D:
	var root := Node3D.new()
	root.name = "Glaze"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 96
	var rings := 8
	for j in segs:
		for i in rings:
			for k: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
				var phi := TAU * float(k.y) / float(segs)
				var theta := rim_theta(phi) * float(k.x) / float(rings)
				var p := _skin(theta, phi, 1.012)
				st.set_normal(((p - HEAD_AT) / (HEAD_R * HEAD_R)).normalized())
				st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var gm := _caramel().duplicate() as StandardMaterial3D
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = gm
	root.add_child(mi)
	return root


## The glaze's drips: azimuth round the head (0 = the face) and how far each runs below the edge (rad). Uneven on purpose.
const DRIPS := [Vector2(0.62, 0.42), Vector2(2.0, 0.24), Vector2(3.4, 0.5), Vector2(4.5, 0.18), Vector2(5.7, 0.34)]


## How far down the head (rad from the top) the glaze reaches at azimuth `phi`: a wobbly edge with a drip here and there.
static func rim_theta(phi: float) -> float:
	var t := 0.82 + 0.05 * sin(3.0 * phi + 0.7)
	for d: Vector2 in DRIPS:
		var off := wrapf(phi - d.x + PI, 0.0, TAU) - PI
		t += d.y * exp(-pow(off / 0.17, 2.0))
	return t


## A point of the head's skin by angle from the top (`theta`) and round (`phi`, 0 = the front), `out` times further.
static func _skin(theta: float, phi: float, out: float) -> Vector3:
	var local := Vector3(HEAD_R.x * sin(theta) * sin(phi), HEAD_R.y * cos(theta), HEAD_R.z * sin(theta) * cos(phi))
	return HEAD_AT + local * out


func _eye(side: float) -> Node3D:
	var at := head_point(0.5 * side, -0.1)
	var n := ((at - HEAD_AT) / (HEAD_R * HEAD_R)).normalized()
	var holder := Node3D.new()   # scaled in y to blink
	holder.position = at
	holder.basis = Basis.looking_at(-n, Vector3.UP)
	var eye := _sphere(holder, Vector3(0.021, 0.026, 0.012), Vector3.ZERO, _mat("eye", Color("2b1d2e"), 0.12, 0.1))
	eye.name = "Eye"
	var shine := _sphere(holder, Vector3(0.0075, 0.0075, 0.004), Vector3(-0.007 * side, 0.01, 0.01), _mat("shine", Color(1, 1, 1), 1.0, 0.0))
	shine.name = "Shine"
	_head.add_child(holder)
	return holder


## A short, round puppy ear, cream all over with a caramel inner ear on the front. Never floppy, and never long ears with
## dark tips on a yellow body (that reads as another company's famous character).
func _ear(side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = _skin(0.78, side * PI * 0.5, 0.98)
	pivot.rotation.z = -side * 0.42
	pivot.set_meta("rest", pivot.rotation.z)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.054
	cone.height = 0.06
	cone.radial_segments = 14
	var body := MeshInstance3D.new()
	body.mesh = cone
	body.position.y = 0.045
	body.scale = Vector3(1.0, 1.0, 0.55)
	body.material_override = _custard()
	pivot.add_child(body)
	var tip := _sphere(pivot, Vector3(0.031, 0.031, 0.031 * 0.55), Vector3(0, 0.045 + 0.03, 0), _custard())   # the round top
	tip.name = "Tip"
	var inner := _sphere(pivot, Vector3(0.02, 0.03, 0.006), Vector3(0, 0.06, 0.017), _caramel())   # the inner ear, facing front
	inner.name = "Inner"
	_head.add_child(pivot)
	return pivot


## The nose, mouth and cheeks as a texture on a patch that follows the head's curve (a flat sticker would float at its edges).
func _face_patch() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 14
	var ny := 8
	for i in nx:
		for j in ny:
			for k: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
				var u := float(k.x) / float(nx)
				var v := float(k.y) / float(ny)
				var az := lerpf(-FACE_ARC.x, FACE_ARC.x, u)
				var el := lerpf(FACE_ARC.y, -FACE_ARC.y, v)
				var p := head_point(az, el, 1.004)
				st.set_uv(Vector2(u, v))
				st.set_normal(((p - HEAD_AT) / (HEAD_R * HEAD_R)).normalized())
				st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = face_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.35
	mi.material_override = m
	mi.name = "Face"
	return mi


## The face, drawn once for all of them: cheeks, a heart nose and an "w" mouth, in head angles (az, el), 4 samples a pixel.
static func face_texture() -> ImageTexture:
	if _face_tex != null:
		return _face_tex
	var w := 256
	var h := 120
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in h:
		for px in w:
			var acc := Color(0, 0, 0, 0)
			for sub in 4:
				var u := (float(px) + 0.25 + 0.5 * float(sub % 2)) / float(w)
				var v := (float(py) + 0.25 + 0.5 * float(sub >> 1)) / float(h)
				var c := _face_sample(lerpf(-FACE_ARC.x, FACE_ARC.x, u), lerpf(FACE_ARC.y, -FACE_ARC.y, v))
				acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a) * 0.25
			if acc.a > 0.0:
				acc = Color(acc.r / acc.a, acc.g / acc.a, acc.b / acc.a, acc.a)
			img.set_pixel(px, py, acc)
	_face_tex = ImageTexture.create_from_image(img)
	return _face_tex


static func _face_sample(az: float, el: float) -> Color:
	var out := Color(0, 0, 0, 0)
	var snout := exp(-(pow(az / 0.2, 4.0) + pow((el + 0.23) / 0.15, 4.0)) * 1.2)   # a paler muzzle round the nose, so it reads as a puppy
	out = _over(out, Color("fff2cf", 0.85 * snout))
	for side: float in [-1.0, 1.0]:   # soft pink cheeks
		var dx := (az - 0.66 * side) / 0.14
		var dy := (el + 0.2) / 0.085
		var a := 0.55 * exp(-(dx * dx + dy * dy) * 2.0)
		out = _over(out, Color("ff8fb1", a))
	var s := 0.08   # the nose: an upright heart
	var x := az / s
	var y := (el + 0.17) / s + 0.12
	var f := pow(x * x + y * y - 1.0, 3.0) - x * x * pow(y, 3.0)
	if f <= 0.0:
		out = _over(out, Color("e0334c"))
		if Vector2((az + 0.02) / 0.016, (el + 0.115) / 0.011).length() < 1.0:   # a shine
			out = _over(out, Color(1, 1, 1, 0.85))
	var m := Vector2(az / 0.05, (el + 0.285) / 0.05)   # a happy open mouth with a little tongue
	if m.length() < 1.0 and el < -0.285:
		out = _over(out, Color("5a2d3a"))
		if Vector2(az / 0.026, (el + 0.328) / 0.022).length() < 1.0:
			out = _over(out, Color("ff8fa8"))
	if absf(az) < 0.006 and el < -0.255 and el > -0.285:
		out = _over(out, Color("5a2d3a"))
	return out


static func _over(under: Color, over: Color) -> Color:
	var a := over.a + under.a * (1.0 - over.a)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	var c := (Vector3(over.r, over.g, over.b) * over.a + Vector3(under.r, under.g, under.b) * under.a * (1.0 - over.a)) / a
	return Color(c.x, c.y, c.z, a)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	_clock += delta
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = 0.4
		_refresh()
	if not visible or _her == null:
		return
	var her := _her.global_position
	_watch_her(her, delta)
	_retarget_in -= delta
	if _retarget_in <= 0.0:
		_retarget_in = 0.2
		_target = _pick_target(her)
	var here := global_position
	var gap := Vector2(her.x - here.x, her.z - here.z).length()
	if not _snapping and not _night and should_teleport(gap):
		_pop_to(_target)
	if not _snapping:
		_walk(delta, her)
	_pose(delta)
	_idle_life(delta)


## Every 0.4 s: is Flan found, is it a phase with a pet, who is she. Cheap and tolerant of anything missing.
func _refresh() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or world == null:
		visible = false
		return
	var s: Dictionary = gs.s
	var phase := str(s.get("phase", ""))
	var was_night := _night
	_night = phase == "night"
	_her = _find_her()
	var show := PlushRules.owns(s, "flan") and SHOWN.has(phase) and _her != null
	if show and not visible:
		global_position = _pick_target(_her.global_position)
		_ground_y = global_position.y
		_her_prev = Vector3.INF
	visible = show
	var gold := PlushRules.golden_now(s, "flan")
	if gold != _gold:
		_gold = gold
		PlushToy.gild(_rig, gold)
	_hit.collision_layer = 0 if _night else INTERACT_LAYER   # nothing to click in a fight
	if _night != was_night:   # a soft self-glow at night, so it still reads in a dark store window
		var c := _custard()
		c.emission_enabled = _night
		c.emission = Color("ffd98a")
		c.emission_energy_multiplier = 0.35
	if show and _night != was_night:
		_retarget_in = 0.0
		var spot := night_spot(StoreNav.layout, StoreNav.active()) if _night else _pick_target(_her.global_position)
		if Vector2(global_position.x - spot.x, global_position.z - spot.z).length() > 2.5:
			_pop_to(spot)   # a pet will not run through the shop's walls to reach its window


func _find_her() -> Node3D:
	var players := world.get_node_or_null("Players")
	if players == null:
		return null
	var looks := {}
	for p in players.get_children():
		if p is Node3D:
			looks[str(p.name)] = str(p.get("look_id"))
	return players.get_node_or_null(pick_her(looks)) as Node3D


## Her speed from where she is now and a moment ago (the same on every peer), and which way she walks.
func _watch_her(her: Vector3, delta: float) -> void:
	if _her_prev != Vector3.INF and delta > 0.0:
		var d := Vector2(her.x - _her_prev.x, her.z - _her_prev.z)
		var sp := d.length() / delta
		if sp < 30.0:   # a teleport is not a run
			_her_speed = lerpf(_her_speed, sp, 1.0 - exp(-10.0 * delta))
			if sp > 0.5:
				_heading = _heading.lerp(d.normalized(), 1.0 - exp(-6.0 * delta)).normalized()
	_her_prev = her
	var grounded := true   # a jump must not lift the pet with her
	if _her is CharacterBody3D:
		grounded = (_her as CharacterBody3D).is_on_floor()
	if grounded:
		_ground_y = her.y
	_her_idle = 0.0 if _her_speed > 0.3 else _her_idle + delta


func _look_dir() -> Vector2:
	var yaw: Variant = _her.get("_look_yaw")   # only the local player has one: the others look where they walk
	if yaw is float:
		return Vector2(-sin(yaw), -cos(yaw))
	return Vector2.ZERO


func _pick_target(her: Vector3) -> Vector3:
	if _night:
		return night_spot(StoreNav.layout, StoreNav.active())
	var t := view_safe(her, _look_dir(), anchor(her, _heading))
	return StoreNav.free_floor(t, BODY_R, her)   # inside the shop it stays on the walkway, outside it is the same point


func _walk(delta: float, her: Vector3) -> void:
	var here := global_position
	var to := Vector2(_target.x - here.x, _target.z - here.z)
	var dist := to.length()
	if _moving and dist < 0.08:
		_moving = false
	elif not _moving and dist > 0.25:
		_moving = true
	var want_yaw := rotation.y
	if _moving:
		var speed := run_speed(_her_speed, dist)
		var dir := to / dist
		var step := dir * minf(speed * delta, dist)
		var next := here + Vector3(step.x, 0, step.y)
		if not StoreNav.clear_at(next, BODY_R):   # slide along a shelf rather than walk into it
			next = here + Vector3(step.x, 0, 0)
			if not StoreNav.clear_at(next, BODY_R):
				next = here + Vector3(0, 0, step.y)
				if not StoreNav.clear_at(next, BODY_R):
					next = here
		global_position = Vector3(next.x, here.y, next.z)
		_step += speed * 3.2 * delta
		want_yaw = atan2(dir.x, dir.y)
	else:
		var look := Vector2(her.x - here.x, her.z - here.z) if not _night else Vector2(0, 1)   # at rest it watches her
		if look.length() > 0.2:
			want_yaw = atan2(look.x, look.y)
	rotation.y = lerp_angle(rotation.y, want_yaw, 1.0 - exp(-9.0 * delta))
	global_position.y = move_toward(global_position.y, _ground_y, 4.0 * delta)


## Shrink, move, grow back with a hop: used when it is too far behind and when night calls it to its window.
func _pop_to(spot: Vector3) -> void:
	_snapping = true
	var tw := create_tween()
	tw.tween_property(self, "_squish", Vector3(0.05, 0.05, 0.05), 0.12)
	tw.tween_callback(func() -> void: global_position = spot)
	tw.tween_property(self, "_squish", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _snapping = false)


## The poses, eased: standing or running, sitting, or curled up asleep.
func _pose(delta: float) -> void:
	var k := 1.0 - exp(-8.0 * delta)
	var napping := not _moving and not _night and should_nap(_her_idle)
	_sit = lerpf(_sit, 0.0 if _moving else 1.0, k)
	_nap = lerpf(_nap, 1.0 if napping else 0.0, k * 0.6)
	var roll := 0.0
	var bob := 0.0
	if _moving:
		roll = sin(_step) * 0.12
		bob = absf(sin(_step)) * 0.024
	var breathe := 1.0 + 0.03 * sin(_clock * 1.7) * _nap
	_rig.position = Vector3(0, bob + _hop_y - 0.03 * _sit - 0.035 * _nap, 0)
	_rig.rotation = Vector3(0, _hop_spin, roll)
	_rig.scale = _squish * Vector3(1.0 + 0.03 * _nap, (1.0 - 0.06 * _sit) * breathe, 1.0 + 0.03 * _nap)
	_head.position.y = -0.02 * _sit - 0.035 * _nap
	_head.rotation = Vector3(0.12 * _nap, 0.0, 0.38 * _nap + sin(_step) * 0.05)   # a sleepy tilt, cheek on its paws
	_tail.rotation = Vector3(0.0, sin(_clock * (14.0 if _moving else 5.0)) * (0.5 if _moving else 0.25) * (1.0 - _nap), 0.0)
	for i in _paws.size():
		var phase := _step + (0.0 if i == 0 or i == 3 else PI)
		var swing := sin(phase) * 0.035 if _moving else 0.0
		var lift := maxf(0.0, cos(phase)) * 0.025 if _moving else 0.0
		var base := Vector3(-0.065 if i % 2 == 0 else 0.065, 0.03, 0.085 if i < 2 else -0.05)
		var sat := Vector3(0.0, -0.005, 0.02 if i < 2 else 0.035)   # sitting: paws forward
		_paws[i].position = base + Vector3(0, lift, swing) + sat * _sit * (1.0 - _nap) + Vector3(0, 0.0, 0.03) * _nap
	for e: Node3D in _eyes:
		e.scale.y = minf(_lid, 1.0 - 0.9 * _nap)


## Blinks every 3-5 s, an ear twitch now and then, and the little "z" of a nap.
func _idle_life(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = randf_range(3.0, 5.0)
		var tw := create_tween()
		tw.tween_property(self, "_lid", 0.1, 0.06)
		tw.tween_property(self, "_lid", 1.0, 0.09)
	_twitch_in -= delta
	if _twitch_in <= 0.0:
		_twitch_in = randf_range(4.0, 8.0)
		var ear := _ears[randi() % 2]
		var rest: float = ear.get_meta("rest")
		var tw := create_tween()
		tw.tween_property(ear, "rotation:z", rest + 0.35, 0.07)
		tw.tween_property(ear, "rotation:z", rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _nap > 0.8:
		_z_in -= delta
		if _z_in <= 0.0:
			_z_in = 1.5
			_float_text("z", global_position + Vector3(0.12, 0.42, 0.05), Color("cfe3ff"), 40, 0.45)


# ------------------------------------------------------------------ a click

## A squish, a hop with a spin, five hearts and a chime.
func poke() -> void:
	if not visible:
		return
	if _fx:
		_fx.kill()
	_hop_y = 0.0
	_hop_spin = 0.0
	_her_idle = 0.0   # petting wakes it
	_fx = create_tween().set_parallel(true)
	_fx.tween_property(self, "_squish", Vector3(1.2, 0.8, 1.2), 0.1)
	_fx.tween_property(self, "_squish", Vector3.ONE, 0.55).set_delay(0.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_fx.tween_property(self, "_hop_y", 0.16, 0.2).set_delay(0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx.tween_property(self, "_hop_y", 0.0, 0.2).set_delay(0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fx.tween_property(self, "_hop_spin", TAU, 0.4).set_delay(0.1)
	_fx.chain().tween_callback(func() -> void: _hop_spin = 0.0)
	Snd.play(self, "chime", global_position, -4.0)
	Snd.play(self, "bark", global_position, -14.0)
	for i in 5:
		get_tree().create_timer(0.08 * float(i)).timeout.connect(func() -> void:
			_float_text("♥", global_position + Vector3(randf_range(-0.15, 0.15), 0.4 + randf_range(0.0, 0.1), randf_range(-0.1, 0.1)), Color("ff7aa8"), 64, 0.7))


## A label that rises and fades in the world (like Player._float_heart).
func _float_text(text: String, at: Vector3, color: Color, font_size: int, rise: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.outline_size = 8
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.0028
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", at.y + rise, 1.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4)
	tw.tween_callback(l.queue_free)
