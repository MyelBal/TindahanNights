class_name MonthsaryTitle
extends RefCounted
## The title on the ninth: paper hearts rising and star lanterns (parol) hung over the store, a gold line and
## "Happy monthsary" under the logo, and the rose button that plays the scene at once. On other days it does
## nothing, except that a device which has seen the scene keeps a quiet "The ninth night" button for a replay.

const ROSE := Color("ff7aa8")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const PAROL_COLORS := [Color("ff6f9c"), Color("ffd166"), Color("fff0c8"), Color("ff9ad5"), Color("7ee0ff")]
const HEARTS := 10
const AUTOPLAY_SEC := 1.5


## Called by the HUD while it builds the title menu. `col` is the button column.
static func dress(hud: Node, backdrop: TitleBackdrop, col: VBoxContainer) -> void:
	var ninth := MonthsaryRules.is_ninth(MonthsaryRules.today())
	if not ninth and not MonthsaryRules.seen_here():
		return
	var btn := UiKit.button("To the hill ♥" if ninth else "The ninth night ♥", ROSE, "lg")
	btn.custom_minimum_size = Vector2(0, 64)
	btn.pressed.connect(func() -> void: _play(hud, btn))
	col.add_child(btn)
	if not ninth:
		return
	if backdrop != null and backdrop.scene != null:
		backdrop.scene.add_child(Dress.new())
	_logo_line(hud)
	if MonthsaryRules.autoplay_flag():
		hud.get_tree().create_timer(AUTOPLAY_SEC).timeout.connect(func() -> void: _play(hud, btn))


static func _play(hud: Node, btn: Button) -> void:
	if btn.disabled or Cutscene.is_playing() or not hud.is_inside_tree():
		return
	var cs := Cutscene.play(hud.get_tree().current_scene, MonthsaryScene.spec())
	if cs == null:
		return
	MonthsaryRules.mark_seen_here()
	btn.disabled = true   # until it ends: a second press cannot stack a second scene
	cs.finished.connect(func(_id: String, _skipped: bool) -> void:
		if is_instance_valid(btn):
			btn.disabled = false)


## A gold line and "Happy monthsary" under the logo.
static func _logo_line(hud: Node) -> void:
	var logo: Control = hud.get("_logo")
	if logo == null:
		return
	var line := ColorRect.new()
	line.color = GOLD
	line.position = Vector2(572, 152)
	line.size = Vector2(270, 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_child(line)
	var words := UiKit.label("Happy monthsary ♥", 30, ROSE)
	words.position = Vector2(572, 108)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_child(words)


## A star lantern (parol): a five-pointed star prism, built once.
static func _star_mesh(outer: float, inner: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector2] = []
	for k in 10:
		var a := PI * 0.5 + TAU * float(k) / 10.0
		ring.append(Vector2(cos(a), sin(a)) * (outer if k % 2 == 0 else inner))
	var h := thick * 0.5
	for k in 10:
		var a := ring[k]
		var b := ring[(k + 1) % 10]
		# the two faces
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3(0, 0, h))
		st.add_vertex(Vector3(a.x, a.y, h))
		st.add_vertex(Vector3(b.x, b.y, h))
		st.set_normal(Vector3(0, 0, -1))
		st.add_vertex(Vector3(0, 0, -h))
		st.add_vertex(Vector3(b.x, b.y, -h))
		st.add_vertex(Vector3(a.x, a.y, -h))
		# the rim
		var n := Vector3((a + b).x, (a + b).y, 0.0).normalized()
		st.set_normal(n)
		for v in [Vector3(a.x, a.y, h), Vector3(a.x, a.y, -h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(b.x, b.y, h)]:
			st.add_vertex(v)
	return st.commit()


class Dress:
	extends Node3D
	## Rising paper hearts and five swaying parols, in the title diorama. Moves itself.

	var _hearts: Array[Dictionary] = []
	var _parols: Array[Node3D] = []
	var _t := 0.0

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var heart := MonthsaryStage.heart_mesh(0.14)
		for i in HEARTS:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.emission_enabled = true
			mat.emission = [ROSE, Color("ffb3c9"), Color("ffd9a8")][i % 3]
			mat.emission_energy_multiplier = 2.2
			var mi := MeshInstance3D.new()
			mi.mesh = heart
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_hearts.append({"node": mi, "x": rng.randf_range(-0.5, 5.0), "z": rng.randf_range(-1.0, 3.6), "y0": rng.randf() * 7.5,
				"speed": rng.randf_range(0.28, 0.5), "ph": rng.randf() * TAU, "spin": rng.randf_range(0.4, 0.9)})
		var star := MonthsaryTitle._star_mesh(0.34, 0.15, 0.12)
		for i in PAROL_COLORS.size():
			var c: Color = PAROL_COLORS[i]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = c
			mat.emission_enabled = true
			mat.emission = c
			mat.emission_energy_multiplier = 1.8
			var pivot := Node3D.new()   # swings from where its string is tied
			pivot.position = Vector3(-2.0 + float(i), 4.2 - 0.12 * absf(float(i) - 2.0), 2.35)
			var cord := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.02, 0.5, 0.02)
			cord.mesh = cm
			cord.position = Vector3(0, -0.25, 0)
			cord.material_override = _plain(Color("3a2a20"))
			pivot.add_child(cord)
			var body := MeshInstance3D.new()
			body.mesh = star
			body.material_override = mat
			body.position = Vector3(0, -0.85, 0)
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(body)
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.05, 0.3, 0.02)
			tail.mesh = tm
			tail.position = Vector3(0, -1.32, 0)
			tail.material_override = mat
			pivot.add_child(tail)
			add_child(pivot)
			_parols.append(pivot)

	func _plain(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		return m

	func _process(delta: float) -> void:
		_t += delta
		for h in _hearts:
			var n: Node3D = h.node
			var rise := fmod(float(h.y0) + _t * float(h.speed), 7.5)
			n.position = Vector3(float(h.x) + sin(_t * 0.7 + float(h.ph)) * 0.35, 0.3 + rise, float(h.z))
			n.rotation.y = sin(_t * float(h.spin) + float(h.ph)) * 0.5
			var edge := minf(rise / 0.8, (7.5 - rise) / 1.2)   # grows in at the bottom, shrinks away at the top
			n.scale = Vector3.ONE * clampf(edge, 0.0, 1.0)
		for i in _parols.size():
			_parols[i].rotation.z = sin(_t * 1.15 + float(i) * 1.3) * 0.1
