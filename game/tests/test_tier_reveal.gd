extends TestCase
## The store reveal: the real building comes back exactly as it was however the scene ends, the card's lines come
## from the game's own tables, and the first step inside is due once, inside the new store, in a calm moment.

const RECT := Rect2(-7.0, -15.5, 12.5, 11.0)


## A stand-in for the store's built building: walls batched as StoreInterior does, a sign, a fitting and the paving.
func _building() -> Array:
	var store := Node3D.new()
	var decor := Node3D.new()
	store.add_child(decor)
	var staff := Node3D.new()
	staff.position = Vector3(1, 0, -6)
	store.add_child(staff)
	var off := Node3D.new()
	off.visible = false
	store.add_child(off)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 2
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(12, 3.6, 0.2)), Vector3(-0.75, 1.8, -4.6)))
	mm.set_instance_transform(1, Transform3D(Basis.from_scale(Vector3(12, 0.2, 11)), Vector3(-0.75, 3.7, -10)))
	var walls := MultiMeshInstance3D.new()
	walls.multimesh = mm
	walls.material_override = StandardMaterial3D.new()
	decor.add_child(walls)
	var sign_l := Label3D.new()
	sign_l.text = "DALE"
	sign_l.position = Vector3(-0.75, 4.4, -4.36)
	decor.add_child(sign_l)
	var rod := MeshInstance3D.new()
	rod.mesh = BoxMesh.new()
	rod.position = Vector3(2.0, 3.0, -3.8)
	rod.rotation.x = 0.5
	decor.add_child(rod)
	var paving := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(10, 0.02, 4)
	paving.mesh = slab
	paving.position = Vector3(0, 0.02, -2)
	decor.add_child(paving)
	tree.root.add_child(store)
	return [store, decor, staff, off, paving, walls, sign_l, rod]


func _state(n: Node, out: Array) -> Array:
	if n is Node3D:
		out.append([n.get_instance_id(), (n as Node3D).transform, (n as Node3D).visible])
	for c in n.get_children():
		_state(c, out)
	return out


func _make(b: Array, tier := 2) -> TierMakeover:
	var make := TierMakeover.new()
	tree.root.add_child(make)
	make.capture(b[1], [b[2], b[3]], RECT, tier)
	return make


func test_the_real_building_is_hidden_then_given_back_exactly() -> void:
	var b := _building()
	var before := _state(b[0], [])
	var make := _make(b)
	assert_true(not (b[5] as Node3D).visible and not (b[6] as Node3D).visible and not (b[7] as Node3D).visible)
	assert_true(not (b[2] as Node3D).visible, "the staff do not float over the empty lot")
	assert_true((b[4] as Node3D).visible, "the paving stays")
	assert_true(not make.parts.is_empty())
	make.animate(0.7, 0.0)
	make.light_columns(3)
	make.restore()
	make.restore()
	assert_eq(_state(b[0], []), before)
	make.free()
	b[0].free()


func test_parts_overshoot_and_land_exactly() -> void:
	var b := _building()
	var make := _make(b)
	make.animate(0.0, 0.0)
	assert_true(not make.parts[0].visible, "an empty lot before the build")
	make.animate(TierMakeover.part_at(make.parts.size()) + 5.0, 1.0)
	for p in make.parts:
		assert_true(p.visible)
		assert_eq(p.position.y, 0.0)
	assert_true(TierMakeover.back_out(0.7) > 1.0, "overshoots")
	assert_eq(TierMakeover.back_out(1.0), 1.0)
	make.restore()
	make.free()
	b[0].free()


## The runner never starts the tree, so the two callbacks the engine would send are sent by hand.
func _stage(host: Node) -> TierStage:
	var stage := TierStage.new(2)
	host.add_child(stage)
	stage._ready()
	return stage


## Skip, abort and the world leaving all free the stage: leaving the tree must be enough.
func test_leaving_the_tree_gives_the_building_back() -> void:
	var b := _building()
	var before := _state(b[0], [])
	var host := TierHost.new()
	host._store = TierStore.new()
	host._store._decor = b[1]
	host.add_child(host._store)
	tree.root.add_child(host)
	for end_at in [0.0, 2.0, 8.9]:
		var stage := _stage(host)
		stage.scene_time(end_at, 0.1)
		assert_true(not (b[5] as Node3D).visible, "taken apart at %s" % end_at)
		stage._exit_tree()
		stage.free()
		assert_eq(_state(b[0], []), before, "given back when freed at %s" % end_at)
	var stage := _stage(host)
	stage.scene_time(TierStage.LENGTH, 0.1)
	assert_eq(_state(b[0], []), before, "given back at the end, before the stage is freed")
	stage.free()
	host.free()
	b[0].free()


func test_a_rebuild_under_the_scene_is_taken_apart_too() -> void:
	var old := _building()
	var fresh := _building()
	var before := _state(fresh[0], [])
	var host := TierHost.new()
	host._store = TierStore.new()
	host._store._decor = old[1]
	host.add_child(host._store)
	tree.root.add_child(host)
	var stage := _stage(host)
	host._store._decor = fresh[1]
	stage.scene_time(0.5, 0.1)
	assert_true((old[5] as Node3D).visible)
	assert_true(not (fresh[5] as Node3D).visible)
	stage._exit_tree()
	stage.free()
	assert_eq(_state(fresh[0], []), before)
	host.free()
	old[0].free()
	fresh[0].free()


func test_whats_new_comes_from_the_tables() -> void:
	for tier in range(2, 6):
		var lines := TierNews.lines(tier)
		assert_true(lines.size() >= 2 and lines.size() <= 3, "tier %d: %s" % [tier, str(lines)])
		assert_eq(lines[0], "%d serving windows, up from %d" % [StoreLayout.windows(tier), StoreLayout.windows(tier - 1)])
		assert_true(lines[1].begins_with("%d new goods: " % Catalog.new_at(tier).size()), lines[1])
	assert_true(TierNews.lines(1).is_empty() and TierNews.lines(9).is_empty())


func test_new_tags_cover_new_goods_and_windows() -> void:
	for tier in range(2, 6):
		var slots := StoreLayout.product_slots(StoreLayout.build(tier), {}, Catalog.for_tier(tier))
		var spots := TierInsideStage.tag_spots(tier, slots)
		var windows := StoreLayout.windows(tier) - StoreLayout.windows(tier - 1)
		assert_eq(spots.size(), mini(TierInsideStage.MAX_GOODS_TAGS, Catalog.new_at(tier).size()) + windows, "tier %d" % tier)
		for p in spots:
			assert_true(StoreLayout.footprint(tier).has_point(Vector2(p.x, p.z)), "tag inside the store %s" % p)


func test_first_step_inside_is_due_once_and_only_when_calm() -> void:
	var inside := Vector3(0, 0, -6)
	assert_true(TierInsideWatch.due(2, "day", inside, false))
	assert_true(TierInsideWatch.due(3, "summary", inside, false))
	assert_true(not TierInsideWatch.due(2, "day", inside, true), "once per device")
	assert_true(not TierInsideWatch.due(2, "night", inside, false), "never in a night fight")
	assert_true(not TierInsideWatch.due(2, "menu", inside, false))
	assert_true(not TierInsideWatch.due(1, "day", inside, false))
	assert_true(not TierInsideWatch.due(2, "day", Vector3(0, 0, 3), false), "out in the street")
	assert_true(not TierInsideWatch.due(2, "day", Vector3(0, 4.1, -6), false), "on the roof")
	assert_eq(TierInsideWatch.key(3), "tier_in_3")


class TierStore:
	extends Node3D
	var _decor: Node3D


class TierHost:
	extends Node3D
	var _store: TierStore
