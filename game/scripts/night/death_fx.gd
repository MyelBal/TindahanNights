class_name DeathFx
extends RefCounted
## A creature's death, the same everywhere (the night's Zombie, the armory's DemoCreature): its body bursts
## into voxel bits in its own colors, a flash pops, and its spirit leaves as a pale wisp floating up. Everything
## lives under `host`, so it outlasts the creature. Four nodes a death: a phone takes a whole wave dying at once.

const BITS := 12
const BOSS_BITS := 28
## Each creature's main colors (from its builder in FolkloreModels), main one first.
const PALETTES := {
	"walker": [Color("8592a0"), Color("3b2f3a"), Color("121014"), Color("d9d4c6"), Color("ff3b3b")],
	"runner": [Color("d9c3aa"), Color("efe8dc"), Color("3b2a20"), Color("3a0d12"), Color("ff2d2d")],
	"brute": [Color("4a3326"), Color("3d2a1d"), Color("4f8c3a"), Color("e9dcc0"), Color("ff7a1a")],
	"boss": [Color("5a3a22"), Color("16110d"), Color("221a14"), Color("ffd166"), Color("ff1f1f")],
	"boss_aswang": [Color("8592a0"), Color("3b2f3a"), Color("ff3b6b"), Color("121014"), Color("d9d4c6")],
	"boss_kapre": [Color("4a3326"), Color("4f8c3a"), Color("ffd166"), Color("3d2a1d"), Color("ff7a1a")],
	"flyer": [Color("5a1f2a"), Color("b7a596"), Color("3a2430"), Color("0f0c10"), Color("b3122c")],
	"duwende": [Color("5d6b2f"), Color("c0392b"), Color("a9805a"), Color("eeeae0"), Color("ffd23b")],
	"santelmo": [Color("ffb347"), Color("fff3c2"), Color("ff9a3c"), Color("ff6a2a"), Color("2a0c06")],
	"sigbin": [Color("5d5a62"), Color("8c8794"), Color("2a0c10"), Color("f2efe6"), Color("ff6a2a")],
	"pontianak": [Color("e9e4da"), Color("0d0b0e"), Color("d8d2c8"), Color("7a1a22"), Color("ff3b3b")],
	"toyol": [Color("7f9a7a"), Color("4a2f24"), Color("2a0c10"), Color("f2efe6"), Color("ff2d2d")],
	"jiangshi": [Color("1f3b4d"), Color("8fa08a"), Color("c9a24a"), Color("a3322b"), Color("f2d25a")],
	"penanggalan": [Color("8c1f2e"), Color("c9b29c"), Color("0f0c10"), Color("b3122c"), Color("ff3b3b")],
	"krasue": [Color("9dff6b"), Color("e0cdb8"), Color("161216"), Color("5fe08a"), Color("7a1a22")],
	"boss_jiangshi": [Color("1f3b4d"), Color("ffd166"), Color("8fa08a"), Color("c9a24a"), Color("a3322b")],
	"boss_penanggalan": [Color("8c1f2e"), Color("ffd166"), Color("c9b29c"), Color("0f0c10"), Color("b3122c")],
	"boss_pontianak": [Color("e9e4da"), Color("ff3b6b"), Color("0d0b0e"), Color("d8d2c8"), Color("7a1a22")],
	"boss_sitan": [Color("17121c"), Color("2a2230"), Color("d8cfc0"), Color("ff3b1f"), Color("7a2cff")],
	"bungisngis": [Color("b5754f"), Color("8f5a3c"), Color("4f7a3a"), Color("f2efe6"), Color("ffd166")],
	"nuno": [Color("7a5134"), Color("5c3c26"), Color("a9805a"), Color("eeeae0"), Color("e6c66e")],
	"batibat": [Color("6b4a34"), Color("3f6b2f"), Color("b98a62"), Color("e8dcc0"), Color("ffb23c")],
	"balbal": [Color("a8b49a"), Color("8a6a3c"), Color("d8455f"), Color("e8e4d4"), Color("c6ff4a")],
	"bakunawa": [Color("1f5f7a"), Color("2f86a8"), Color("7df9ff"), Color("ffd166"), Color("15384a")],
}

static var _wisp_mesh: BoxMesh


## `type`'s five colors; an unknown one bursts like a walker.
static func palette(type: String) -> Array:
	return PALETTES.get(type, PALETTES["walker"])


## The burst, flash and wisp at `at` (x, z), from a body standing on `ground_y` at scale `sc`. `colors`: the
## body's colors for the bits. A boss's wisp and flash are gold, and it lights the ground for a moment.
static func poof(host: Node, at: Vector3, ground_y: float, sc: float, colors: Array, boss := false) -> void:
	var center := at
	center.y = ground_y + 0.9 * sc
	var glow := Color("ffd166") if boss else Color("9fffe0")
	var second: Color = colors[randi_range(mini(1, colors.size() - 1), colors.size() - 1)]
	for c: Color in [colors[0], second]:
		var bits := FxKit.bits(c, BOSS_BITS if boss else BITS)
		host.add_child(bits)
		bits.global_position = center
		bits.rotation.y = randf() * TAU
		bits.scale = Vector3.ONE * sc
		FxKit.play(bits, 0.6)
	var flash := FxKit.orb("flash", glow, 0.9 * sc)
	host.add_child(flash)
	flash.global_position = center
	FxKit.play(flash, 0.22)
	_wisp(host, center, sc, glow)
	if boss:
		var lt := OmniLight3D.new()
		lt.light_color = glow
		lt.light_energy = 6.0
		lt.omni_range = 4.0 * sc
		host.add_child(lt)
		lt.global_position = center
		var ltw := lt.create_tween()
		ltw.tween_property(lt, "light_energy", 0.0, 0.4)
		ltw.tween_callback(lt.queue_free)


## Its spirit leaves: a pale glowing wisp floats up and fades.
static func _wisp(host: Node, center: Vector3, sc: float, glow: Color) -> void:
	if _wisp_mesh == null:
		_wisp_mesh = BoxMesh.new()
		_wisp_mesh.size = Vector3(0.35, 0.55, 0.35)
	var wisp := MeshInstance3D.new()
	wisp.mesh = _wisp_mesh
	var mat := StandardMaterial3D.new()   # its own: the alpha fades
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 1.0, 0.95, 0.55)
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = 3.0
	wisp.material_override = mat
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(wisp)
	wisp.global_position = center
	wisp.scale = Vector3.ONE * sc
	var tw := wisp.create_tween().set_parallel(true)
	tw.tween_property(wisp, "global_position:y", center.y + 2.2 * sc, 1.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(wisp, "rotation:y", TAU, 1.1)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.1)
	tw.tween_property(wisp, "scale", Vector3(0.4, 1.6, 0.4) * sc, 1.1)
	tw.chain().tween_callback(wisp.queue_free)


## The bounty: coins fly from the body to the money pill (ActionFeel). Only in the game's own world: the
## armory's demo creatures have no purse to fly to.
static func coin_pop(host: Node, at: Vector3, ground_y: float, boss := false) -> void:
	if host.is_inside_tree() and host == host.get_tree().current_scene:
		host.get_tree().call_group("action_feel", "coins_from", Vector3(at.x, ground_y + 1.0, at.z), boss)
