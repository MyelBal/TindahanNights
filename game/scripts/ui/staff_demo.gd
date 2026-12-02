class_name StaffDemo
extends Node3D
## The staff screen's profile stage (its own world in a SubViewport): one worker, full body, on a little
## round of store floor in front of a wall in the brand's color, slowly turning, doing their job in a loop:
## a cashier holds her basket, a restocker lifts a box over his head and lowers it, the manager checks her
## clipboard. Their position floats over their head. On a day off they wear their own clothes.

var who := "tindera"
var tier := 1
var off := false
var dim := false   # not hired yet / the store is too small: shown a little faded

var _turn: Node3D
var _model: Node3D
var _prop: Node3D
var _tag: Label3D
var _t := 0.0
var _wall_mat := StandardMaterial3D.new()
var _band_mat := StandardMaterial3D.new()


## Sets up a preview SubViewport (staff, tower and pet screens) for the player's graphics level. It renders only
## while its container is visible (a closed panel is freed, a hidden one stops drawing); the level's lamp
## shadows and mesh detail apply to it, but it always draws at full resolution with the MSAA the screen asked
## for: Smooth's 0.67 render scale plus a half-size container drew it at a third of the window's resolution,
## a blur next to the crisp UI (user: "why the preview towers is so blurry not as in game HD"). It is a small
## picture, so full resolution costs little; Smooth and Medium have no SSAO in a preview (apply_env), so MSAA
## does not streak there.
static func tune_preview(svc: SubViewportContainer, vp: SubViewport) -> void:
	var msaa := vp.msaa_3d
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	GraphicsQuality.apply_viewport(vp, GraphicsQuality.current())
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 1.0
	vp.msaa_3d = msaa
	if svc != null:
		svc.stretch_shrink = 1


## The graphics level's say on a preview's environment (glow stays: it is half of the look) and its lamp.
static func tune_light(e: Environment, light: Light3D) -> void:
	var q := GraphicsQuality.current()
	GraphicsQuality.apply_env(e, q, true)
	if q == GraphicsQuality.SMOOTH and light != null:
		light.shadow_enabled = false


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1d1630")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a49cc8")
	e.ambient_light_energy = 0.75
	e.glow_enabled = true
	e.glow_intensity = 0.4
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_energy = 1.15
	key.light_color = Color("ffe8cc")
	key.shadow_enabled = true
	add_child(key)
	tune_light(e, key)
	var rim := OmniLight3D.new()   # a warm rim from behind, so the silhouette reads
	rim.position = Vector3(-1.2, 2.2, -1.4)
	rim.light_color = Color("ffb36b")
	rim.light_energy = 2.0
	rim.omni_range = 4.0
	add_child(rim)
	# The wall behind: brand color with the store's band, and a shelf edge.
	var wall := _box(self, Vector3(0, 1.6, -1.5), Vector3(6, 3.2, 0.1), Color.WHITE)
	wall.material_override = _wall_mat
	var band := _box(self, Vector3(0, 2.35, -1.43), Vector3(6, 0.16, 0.04), Color.WHITE)
	band.material_override = _band_mat
	for y in [0.55, 1.15]:
		_box(self, Vector3(-1.9, y, -1.2), Vector3(1.6, 0.05, 0.5), Color("c9b48f"))
		_box(self, Vector3(1.9, y, -1.2), Vector3(1.6, 0.05, 0.5), Color("c9b48f"))
	_box(self, Vector3(0, -0.06, 0), Vector3(6, 0.1, 4), Color("b7aa98"))   # floor
	var disc := MeshInstance3D.new()   # the round they stand on
	var cy := CylinderMesh.new()
	cy.top_radius = 0.75
	cy.bottom_radius = 0.8
	cy.height = 0.08
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("efe6d2")
	cy.material = dm
	disc.mesh = cy
	disc.position = Vector3(0, 0.02, 0)
	add_child(disc)
	var cam := Camera3D.new()
	cam.fov = 34.0   # chibi: the head alone is 0.75 m; frame 3.2 m so the tag over it shows too
	cam.position = Vector3(0.0, 1.55, 5.4)
	add_child(cam)
	cam.look_at(Vector3(0, 1.3, 0))
	_turn = Node3D.new()
	_turn.position = Vector3(0, 0.06, 0)
	add_child(_turn)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 40
	_tag.outline_size = 10
	_tag.pixel_size = 0.004
	_tag.position = Vector3(0, 2.75, 0)
	_tag.modulate = Color("ffd166")
	add_child(_tag)
	show_worker(who, tier, off, dim)


## Show `w` dressed for `t` (own clothes on a day off).
func show_worker(w: String, t: int, is_off := false, faded := false) -> void:
	if _model and w == who and t == tier and is_off == off and faded == dim:
		return   # the staff panel refreshes on every state change (customers): keep the animation running
	who = w
	tier = t
	off = is_off
	dim = faded
	if not is_inside_tree():
		return
	if _model:
		_model.queue_free()
	var look := StaffRules.look(who, 1 if off else tier)
	_model = CharacterBuilder.build_look(look)
	_model.scale = Vector3.ONE * 1.2
	_turn.add_child(_model)
	_prop = _make_prop()
	var u := StaffRules.uniform(tier)
	var brand: Color = u[0] if not u.is_empty() else Color("c98e66")
	_wall_mat.albedo_color = brand.darkened(0.45).lerp(Color("2b1d2e"), 0.35)
	_band_mat.albedo_color = (u[1] if not u.is_empty() else Color("ffd166"))
	_band_mat.emission_enabled = true
	_band_mat.emission = _band_mat.albedo_color
	_band_mat.emission_energy_multiplier = 0.6
	_tag.text = StaffRules.position(who) + ("\nday off" if off else "")
	_tag.modulate = Color("ffd166") if not off else Color("c9bfa8")
	_model.set_meta("faded", faded)
	if faded:
		_fade(_model)
	_t = 0.0


## The thing in their hands, parented to the right forearm pivot (or the torso for the box).
func _make_prop() -> Node3D:
	var torso := _model.get_node("Torso") as Node3D
	var p := Node3D.new()
	torso.add_child(p)
	if who.begins_with("restocker"):
		_box(p, Vector3.ZERO, Vector3(0.46, 0.3, 0.34), Color("b9894e"))      # a carton
		_box(p, Vector3(0, 0.151, 0), Vector3(0.47, 0.01, 0.08), Color("e2cf9c"))   # tape
		p.position = Vector3(0, 0.25, 0.32)
	elif who == "manager":
		_box(p, Vector3.ZERO, Vector3(0.22, 0.3, 0.02), Color("c49a62"))
		_box(p, Vector3(0, 0.0, 0.012), Vector3(0.18, 0.24, 0.005), Color("f4f2ec"))
		_box(p, Vector3(0, 0.15, 0.015), Vector3(0.08, 0.04, 0.02), Color("8d949c"))
		p.position = Vector3(0.05, 0.3, 0.3)
		p.rotation.x = -0.7
	else:
		_box(p, Vector3.ZERO, Vector3(0.32, 0.13, 0.22), Color("b0824a"))      # the woven basket
		_box(p, Vector3(-0.06, 0.09, 0), Vector3(0.09, 0.09, 0.09), Color("f29b5b"))
		_box(p, Vector3(0.07, 0.1, 0.02), Vector3(0.07, 0.12, 0.07), Color("c7362f"))
		p.position = Vector3(0, 0.12, 0.32)
	return p


func _process(delta: float) -> void:
	if not _model:
		return
	_t += delta
	_turn.rotation.y = sin(_t * 0.45) * 0.75   # a slow sway, mostly facing you
	var torso := _model.get_node("Torso") as Node3D
	var al := torso.get_node("ArmL") as Node3D
	var ar := torso.get_node("ArmR") as Node3D
	var head := torso.get_node("Head") as Node3D
	if who.begins_with("restocker") and not off:
		# Lift: arms go from carrying (forward) to over the head and back, knees dip a little.
		var k := (1.0 - cos(_t * 1.6)) * 0.5
		k = smoothstep(0.15, 0.85, k)
		al.rotation.x = lerpf(-1.25, -2.9, k)
		ar.rotation.x = al.rotation.x
		_prop.position = Vector3(0, lerpf(0.25, 1.02, k), lerpf(0.36, 0.06, k))
		_model.position.y = -0.03 * sin(_t * 3.2) * (1.0 - k)
		head.rotation.x = lerpf(0.0, -0.25, k)
	elif who == "manager" and not off:
		al.rotation.x = -1.0
		ar.rotation.x = -1.15 + sin(_t * 2.2) * 0.08   # ticking the list
		head.rotation.x = 0.22 + sin(_t * 0.7) * 0.05
		_prop.visible = true
	elif not off:
		al.rotation.x = -1.0
		ar.rotation.x = -1.0
		head.rotation.y = sin(_t * 0.9) * 0.25   # looking along the line
		_model.position.y = 0.015 * sin(_t * 2.0)
	else:
		_prop.visible = false   # a day off: hands free, a little wave
		ar.rotation.z = -2.4 + sin(_t * 5.0) * 0.3
		al.rotation.x = 0.0


func _fade(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.55, 0.5, 0.6)
			(c as MeshInstance3D).material_override = m
		_fade(c)


static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
