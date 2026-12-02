class_name LanePaths
extends Node3D
## The creature paths' dirt and the places they come from, as LaneReveal says (user: "dont lay out all paths
## from the very beginning it should just appear in animated style ... so you know which paths will be risen
## then the cave and so on"). Every peer draws it from the state it sees.
##
## A path in the ground draws nothing. The next night's path is a ghost: warm light pulsing along it toward
## the store, and a column of red smoke where its creatures will come out. On the night it opens, its dirt rises
## out of the ground from the town to the hills (lane_rise.gdshader), then its cave, thicket or balete tree
## rises at the end of it (CaveMouth) with a rumble. A game loaded later shows what is open without the show.

const PATH_SEC := 2.6      # the dirt, from the town to the hills
const ORIGIN_SEC := 2.0    # then the cave, thicket or tree
const CELL := 0.25         # TownBuilder.S: the dirt is laid on the town's own grid
const TOP := 0.02          # the dirt's top, just over the ground
const SIDE := 0.1          # its sides: seen only while it rises
const BAND := 0.12         # how much of a path (0..1) is on its way up at once behind the front
const DIRT := [Color("8a6b4a"), Color("8a6b4a"), Color("7d5f40"), Color("8f7352"), Color("6e543a")]

const RISE_SHADER := preload("res://shaders/lane_rise.gdshader")
const GHOST_SHADER := preload("res://shaders/lane_ghost.gdshader")
const MIST_SHADER := preload("res://shaders/mist_bank.gdshader")
## The mist banks round each origin (FogRules): [offset in the origin's frame (+Z into the hill), size (w, h)].
## A few big soft cards over the mouth, its flanks and the trail in front of it.
const MIST_CARDS := [[Vector3(0, 3.2, 1.5), Vector2(14, 9)], [Vector3(-6, 2.6, -1), Vector2(11, 7)],
	[Vector3(6, 2.8, 0), Vector2(11, 7)], [Vector3(-1.5, 2.0, -5.5), Vector2(12, 6)], [Vector3(2, 5.0, 6), Vector2(16, 9)],
	[Vector3(2.5, 1.6, -3), Vector2(10, 5)], [Vector3(-3, 4.0, -1.5), Vector2(12, 8)]]

static var _cells := {}    # LaneReveal.cells(CELL), built once per run (it does not change)

var origins := {}          # lane -> CaveMouth root (World._caves: FinalScene breaks them)
var _path := {}            # lane -> MeshInstance3D
var _rise_mat := {}        # lane -> ShaderMaterial (its own `reveal`)
var _smoke := {}           # lane -> the ghost's smoke column
var _shown := {}           # lane -> "open" | "ghost" | "" as drawn
var _rise_t := {}          # lane -> seconds into its rise (only while rising)
var _samples := {}         # lane -> [[Vector2 point, along], ...] a coarse copy of its cells (front_passed)
var _last_phase := ""
var _mist: Array[Node3D] = []   # one bank per origin, shown or not as a whole
static var _mist_mat: ShaderMaterial
static var _mist_mesh: QuadMesh


func _ready() -> void:
	add_to_group(&"lane_paths")
	if _cells.is_empty():
		_cells = LaneReveal.cells(CELL)
	for lane in LaneMap.ORDER:
		var mi := MeshInstance3D.new()
		mi.name = "Path_" + lane
		mi.mesh = _path_mesh(_cells.get(lane, {}))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_path[lane] = mi
		var m := ShaderMaterial.new()
		m.shader = RISE_SHADER
		m.set_shader_parameter("band", BAND)
		_rise_mat[lane] = m
		var o := CaveMouth.build(lane)
		o.visible = false
		add_child(o)
		origins[lane] = o
		var smoke := FxKit.column(Color("ff5a2a"))
		smoke.position = o.position + Vector3(0, 6.0, 0)
		smoke.scale = Vector3(0.7, 1.0, 0.7)
		smoke.visible = false
		add_child(smoke)
		_smoke[lane] = smoke
		var tag := Label3D.new()   # says what the smoke means
		tag.text = "OPENS NEXT NIGHT"
		tag.font_size = 56
		tag.outline_size = 12
		tag.pixel_size = 0.012
		tag.modulate = Color("ff8a5a")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0, 1.0, 0)
		smoke.add_child(tag)
		var pts := []
		var k := 0
		for c in _cells.get(lane, {}):
			if k % 6 == 0:
				pts.append([Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL), float(_cells[lane][c])])
			k += 1
		_samples[lane] = pts
		_shown[lane] = "?"
		var bank := _mist_bank(o)
		add_child(bank)
		_mist.append(bank)
	set_fog(0.0, Color.WHITE)


func _process(delta: float) -> void:
	var s: Dictionary = GameState.s
	var phase := str(s.get("phase", ""))
	# A path rises only when a night begins in front of the players; anything else (a loaded game, the menu)
	# puts the town as it is.
	var show := phase == "night" and _last_phase != "" and _last_phase != "menu" and _last_phase != "night"
	var night_lanes: Array = s.get("night", {}).get("lanes", []) if phase == "night" else []
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004)
	for lane in LaneMap.ORDER:
		var want := LaneReveal.state(s, lane)
		if want != _shown[lane]:
			if want == "open" and show and _shown[lane] != "?":
				_rise_t[lane] = 0.0
			_set_state(lane, want)
		if _rise_t.has(lane):
			_rise_step(lane, delta)
		var glow := (origins[lane] as Node3D).get_node("Body/Glow") as OmniLight3D
		var goal := (3.0 * pulse) if night_lanes.has(lane) and not _rise_t.has(lane) else 0.0
		if goal > 0.0 or glow.light_energy > 0.001:
			glow.light_energy = lerpf(glow.light_energy, goal, 1.0 - exp(-3.0 * delta))
			if goal == 0.0 and glow.light_energy <= 0.001:
				glow.light_energy = 0.0
		if want == "ghost":
			FxKit.at(_smoke[lane], 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.0015 + hash(lane) % 7))
	_last_phase = phase


## The mist round every origin, open or not (FogRules level 0..1, its colour): World calls it every frame.
func set_fog(level: float, tint: Color) -> void:
	var on := level > 0.01
	for b in _mist:
		b.visible = on
	if on:
		_mist_mat.set_shader_parameter("amount", clampf(level, 0.0, 1.0))
		_mist_mat.set_shader_parameter("tint", tint)


## Dev (World --replay-at): tonight's new paths rise again, for a screenshot of the show.
func replay_rise() -> void:
	for lane in LaneFlow.new_lanes(int(GameState.s.get("day", 1))):
		if _shown.get(lane, "") == "open":
			_rise_t[lane] = 0.0


## Has the rising dirt of `lane` reached the stretch beside `p` yet? (A pad comes up with its path: TowerManager.)
func front_passed(lane: String, p: Vector3) -> bool:
	if not _rise_t.has(lane):
		return _shown.get(lane, "") == "open"
	var at := _along_near(lane, Vector2(p.x, p.z))
	return float((_rise_mat[lane] as ShaderMaterial).get_shader_parameter("reveal")) >= at + 0.05


func _set_state(lane: String, want: String) -> void:
	_shown[lane] = want
	var mi: MeshInstance3D = _path[lane]
	var o: Node3D = origins[lane]
	(_smoke[lane] as Node3D).visible = want == "ghost"
	match want:
		"open":
			mi.visible = true
			mi.material_override = _rise_mat[lane]
			o.visible = true
			if not _rise_t.has(lane):
				_reveal(lane, 2.0)
				(o.get_node("Body") as Node3D).position.y = 0.0
		"ghost":
			mi.visible = true
			mi.material_override = _ghost_mat()
			o.visible = false
		_:
			mi.visible = false
			o.visible = false
			_rise_t.erase(lane)


func _rise_step(lane: String, delta: float) -> void:
	var t := float(_rise_t[lane]) + delta
	_rise_t[lane] = t
	var o: Node3D = origins[lane]
	var body := o.get_node("Body") as Node3D
	var h := float(o.get_meta("height", 5.0)) + 0.5
	_reveal(lane, -BAND + (1.0 + BAND * 2.0) * clampf(t / PATH_SEC, 0.0, 1.0))
	var k := clampf((t - PATH_SEC) / ORIGIN_SEC, 0.0, 1.0)
	body.position = Vector3(sin(t * 47.0) * 0.06 * (1.0 - k) * float(k > 0.0), -h * (1.0 - _ease_out(k)), 0)
	if t - delta < PATH_SEC and t >= PATH_SEC:
		Snd.play(self, "thud", o.global_position, 4.0)   # the ground breaks open at the end of the path
	if k > 0.0 and k < 1.0 and int(t * 3.0) != int((t - delta) * 3.0):
		Snd.play(self, "thud", o.global_position, 1.0)   # and rumbles while it climbs out
	if k >= 1.0:
		body.position = Vector3.ZERO
		_rise_t.erase(lane)


func _reveal(lane: String, front: float) -> void:
	(_rise_mat[lane] as ShaderMaterial).set_shader_parameter("reveal", front)


static func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


func _along_near(lane: String, p: Vector2) -> float:
	var best := INF
	var at := 0.0
	for sm in _samples[lane]:
		var d := p.distance_squared_to(sm[0])
		if d < best:
			best = d
			at = float(sm[1])
	return at


## A bank of mist cards (mist_bank.gdshader) standing round origin `o`, in its frame.
static func _mist_bank(o: Node3D) -> Node3D:
	if _mist_mat == null:
		_mist_mat = ShaderMaterial.new()
		_mist_mat.shader = MIST_SHADER
		_mist_mesh = QuadMesh.new()
		_mist_mesh.size = Vector2.ONE
	var bank := Node3D.new()
	bank.name = "Mist_" + str(o.name)
	bank.transform = o.transform
	for i in MIST_CARDS.size():
		var card := MeshInstance3D.new()
		var size: Vector2 = MIST_CARDS[i][1]
		card.mesh = _mist_mesh
		card.material_override = _mist_mat
		card.position = MIST_CARDS[i][0]
		card.scale = Vector3(size.x, size.y, 1.0)
		card.extra_cull_margin = maxf(size.x, size.y)   # it turns to face the camera in the shader
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.set_instance_shader_parameter("seed", float(hash(str(o.name)) % 97) * 0.37 + i * 2.3)
		bank.add_child(card)
	return bank


static var _ghost: ShaderMaterial


static func _ghost_mat() -> ShaderMaterial:
	if _ghost == null:
		_ghost = ShaderMaterial.new()
		_ghost.shader = GHOST_SHADER
	return _ghost


## The dirt of one path: a slab per cell (its top and four sides), coloured like the town's dirt; UV.x is how
## far along the path's own stretch the cell is (the rise goes in that order), UV.y a per-cell random.
static func _path_mesh(cells: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if cells.is_empty():
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3.ZERO)
		return st.commit()
	for c in cells:
		var h := hash(c)
		var col: Color = DIRT[h % DIRT.size()]
		var uv := Vector2(float(cells[c]), float(h % 1000) / 1000.0)
		var x0: float = c.x * CELL
		var z0: float = c.y * CELL
		var x1 := x0 + CELL
		var z1 := z0 + CELL
		var b := TOP - SIDE
		_quad(st, Vector3.UP, [Vector3(x0, TOP, z0), Vector3(x1, TOP, z0), Vector3(x1, TOP, z1), Vector3(x0, TOP, z1)], col, uv)
		var sc := col.darkened(0.25)
		_quad(st, Vector3.FORWARD, [Vector3(x1, TOP, z0), Vector3(x0, TOP, z0), Vector3(x0, b, z0), Vector3(x1, b, z0)], sc, uv)
		_quad(st, Vector3.BACK, [Vector3(x0, TOP, z1), Vector3(x1, TOP, z1), Vector3(x1, b, z1), Vector3(x0, b, z1)], sc, uv)
		_quad(st, Vector3.LEFT, [Vector3(x0, TOP, z0), Vector3(x0, TOP, z1), Vector3(x0, b, z1), Vector3(x0, b, z0)], sc, uv)
		_quad(st, Vector3.RIGHT, [Vector3(x1, TOP, z1), Vector3(x1, TOP, z0), Vector3(x1, b, z0), Vector3(x1, b, z1)], sc, uv)
	return st.commit()


static func _quad(st: SurfaceTool, n: Vector3, q: Array, col: Color, uv: Vector2) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(uv)
		st.add_vertex(q[i])
