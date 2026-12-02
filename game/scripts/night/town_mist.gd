class_name TownMist
extends Node3D
## The mist banks (mist_bank.gdshader) round the store land (user: "the fogs on the caves should connect and
## engulf around the map terrain or the range of the store land"): a ring of soft cloud along the land's edge,
## where the town's ground gives way to the fields and hills (it also hides that seam: "not look like instant
## cut off ... not limited to straight line"), and thicker banks round every cave, thicket and balete tree, open
## or not. One shared material: World sets its strength from FogRules every frame (set_fog). Every peer draws it.

const SHADER := preload("res://shaders/mist_bank.gdshader")
## The ring: a rounded square RING_HALF m out from the store (TerrainRules.TOWN_HALF + BLEND is where the town's
## ground ends; the rice fields start at 34 m), its corners RING_CORNER m round, a card every RING_STEP m.
const RING_HALF := 35.0
const RING_CORNER := 12.0
const RING_STEP := 6.0
## Round each origin: [offset in its frame (+Z into the hill), size (w, h)]: over the mouth, its flanks and the
## trail in front of it.
const ORIGIN_CARDS := [[Vector3(0, 3.2, 1.5), Vector2(14, 9)], [Vector3(-6, 2.6, -1), Vector2(11, 7)],
	[Vector3(6, 2.8, 0), Vector2(11, 7)], [Vector3(-1.5, 2.0, -5.5), Vector2(12, 6)], [Vector3(2, 5.0, 6), Vector2(16, 9)],
	[Vector3(2.5, 1.6, -3), Vector2(10, 5)], [Vector3(-3, 4.0, -1.5), Vector2(12, 8)]]

var _mat: ShaderMaterial
var _mesh: QuadMesh


## `origins`: lane -> the origin's root (LanePaths.origins), for the banks round them.
func setup(origins: Dictionary) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mesh = QuadMesh.new()
	_mesh.size = Vector2.ONE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	for p in ring_points():
		var size := Vector2(rng.randf_range(11.0, 15.0), rng.randf_range(5.0, 7.5))
		var at := Vector3(p.x + rng.randf_range(-1.5, 1.5), 0.0, p.y + rng.randf_range(-1.5, 1.5))
		at.y = TerrainRules.height(at.x, at.z) + size.y * 0.32
		_card(self, at, size, rng.randf() * 40.0)
	for lane in origins:
		var o: Node3D = origins[lane]
		var bank := Node3D.new()
		bank.name = "Mist_" + str(lane)
		bank.transform = o.transform
		add_child(bank)
		for i in ORIGIN_CARDS.size():
			_card(bank, ORIGIN_CARDS[i][0], ORIGIN_CARDS[i][1], float(hash(lane) % 97) * 0.37 + i * 2.3)
	set_fog(0.0, Color.WHITE)


## The mist's strength (FogRules look "mist", 0..1) and colour.
func set_fog(amount: float, tint: Color) -> void:
	visible = amount > 0.01
	if visible:
		_mat.set_shader_parameter("amount", clampf(amount, 0.0, 1.0))
		_mat.set_shader_parameter("tint", tint)


## Points (x, z) every RING_STEP m along the rounded square round the store.
static func ring_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var straight := RING_HALF - RING_CORNER
	var side := straight * 2.0
	var arc := PI * 0.5 * RING_CORNER
	var total := (side + arc) * 4.0
	var n := int(round(total / RING_STEP))
	for i in n:
		var d := fmod(total * i / n, side + arc)
		var q := int(total * i / n / (side + arc))   # which quarter: 0 = +x side, then round counter-clockwise
		var local: Vector2
		if d < side:
			local = Vector2(RING_HALF, -straight + d)
		else:
			var a := (d - side) / RING_CORNER
			local = Vector2(straight, straight) + Vector2(cos(a), sin(a)) * RING_CORNER
		out.append(local.rotated(PI * 0.5 * q))
	return out


func _card(parent: Node3D, at: Vector3, size: Vector2, drift: float) -> void:
	var card := MeshInstance3D.new()
	card.mesh = _mesh
	card.material_override = _mat
	card.position = at
	card.scale = Vector3(size.x, size.y, 1.0)
	card.extra_cull_margin = maxf(size.x, size.y)   # it turns to face the camera in the shader
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.set_instance_shader_parameter("seed", drift)
	parent.add_child(card)
