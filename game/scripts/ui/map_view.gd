class_name MapView
extends Control
## Map drawn from live game data. "mini": circular, centered on you, bottom-right corner; north-up, or
## (Settings: "Minimap turns with you") rotated so the way you are looking is always up.
## "full": the whole barangay with a legend. Click the minimap to open the full map.
## Marks: store (gold), lanes (brown), tower pads (grey) and towers (by type), enemies (red),
## players (arrows: you = cream, partner = pink).

signal clicked

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const ROSE := Color("ff7aa8")
const SHOP := Color("ffd166")   # a walk-in shop's name on its house (ShopRules) while it is open
const ENEMY := Color("ff4d4d")
const LANE := Color("9c7a4e")
const GHOST := Color("ff8a5a")   # a path that opens next night (LaneReveal.coming)
const GRASS := Color("5f9a3e")
## Darker and lighter grass patches and trees at fixed world spots (so they scroll with the map).
const PATCHES := [[-12, -18, 4.0, 0], [8, -20, 5.0, 1], [-18, 2, 6.0, 0], [16, 4, 5.0, 1], [-6, 14, 5.5, 1],
	[12, 16, 4.5, 0], [-20, -10, 3.5, 1], [20, -12, 4.0, 0], [0, 20, 4.0, 0], [-14, 18, 3.0, 1]]
const LANE_MINI := Color("9c7a4e")
const TOWER_COLORS := {"turret": Color("ffd27a"), "wizard": Color("c58bff"), "cannon": Color("f29b5b"), "salt": Color("bff4ff"), "bomb": Color("ff5a3a"), "railgun": Color("ffb02e"), "garage": Color("ffb347"), "airfield": Color("8fd3ff"), "barracks": Color("7ee081"), "parol": Color("ff4f6d"), "kampana": Color("d9a441"), "lechon": Color("ff7a1a"), "bakod": Color("c9b26a"), "paputok": Color("ff3b2e")}
## Light paving of the store's front plaza (shown from tier 2).
const PAVING := Color("cfc8b8")
const WORLD_HALF := 26.0
## The full map shows this many meters from the town center (town plus the nearby biomes).
const FULL_HALF := 70.0
## Map colors of the mainland biomes (TerrainRules.biome).
const BIOME_COLORS := {"town": Color("5f9a3e"), "hills": Color("5a8f3b"), "lake": Color("4f8fc0"),
	"river": Color("4f8fc0"), "bank": Color("d8c38f"), "rice": Color("9cc25a"), "bamboo": Color("3f7a2c"),
	"palms": Color("7fb352")}
const BIOME_PX := 2.0  # meters per texel
## The forest map: ground nobody has walked near yet, and the seen ground by forest biome (ExpeditionRules.biome).
const FOG_DARK := Color("15121a")
const FOREST_COLORS := {"meadow": Color("5b8a3a"), "bamboo": Color("648f40"), "deep": Color("2f5a26"),
	"paddy": Color("6a9a74"), "kogon": Color("9aa854")}

static var _biome_tex: ImageTexture


## The store's footprint on the map at `tier` (meters, XZ): the same rect the 3D building stands on.
static func store_rect(tier: int) -> Rect2:
	return StoreLayout.footprint(tier)


## The paved plaza in front of the store at `tier`: none for the sari-sari store, StoreLayout.PLAZA after.
static func plaza_rect(tier: int) -> Rect2:
	return StoreLayout.PLAZA if tier >= 2 else Rect2()


## The store's brand color at `tier`: its sign board, or its band when the board is too pale to read on grass.
static func store_color(tier: int) -> Color:
	var t: Dictionary = StoreTiers.tier({"store_tier": tier})
	var c: Color = t.board
	return t.band if c.get_luminance() > 0.9 else c


## The mainland biome picture, built once (1 texel = BIOME_PX meters, covering +-OUTER).
static func biome_texture() -> ImageTexture:
	if _biome_tex == null:
		var o := TerrainRules.OUTER
		var n := int(o * 2.0 / BIOME_PX)
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for ix in n:
			for iz in n:
				var x := -o + (ix + 0.5) * BIOME_PX
				var z := -o + (iz + 0.5) * BIOME_PX
				var c: Color = BIOME_COLORS.get(TerrainRules.biome(x, z), GRASS)
				if TerrainRules.biome(x, z) == "hills":
					c = c.lightened(clampf(TerrainRules.height(x, z) / TerrainRules.MAX_HILL, 0.0, 1.0) * 0.18)
				img.set_pixel(ix, iz, c)
		_biome_tex = ImageTexture.create_from_image(img)
	return _biome_tex


## Paint the biome picture under `pts` (screen points), mapping each back to the world.
func _biome_underlay(pts: PackedVector2Array, origin: Vector3, scale: float) -> void:
	var o := TerrainRules.OUTER
	var uvs := PackedVector2Array()
	for p in pts:
		var w := (p - _center()).rotated(-_turn) / scale + Vector2(origin.x, origin.z)
		uvs.append((w + Vector2(o, o)) / (o * 2.0))
	draw_colored_polygon(pts, Color.WHITE, uvs, biome_texture())

var mode := "mini"
var world: Node
var radius_px := 104.0
var meters := 15.0  # minimap shows this many meters from center to edge
var _turn := 0.0    # screen rotation applied to world offsets (0 = north up)
## The forest's fog of war (World owns it; both maps share it). null: the whole forest shows.
var fog: FogMap


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


## The minimap redraws this often (it is small and a creature moves a few pixels a second); the full map redraws
## every frame while open. A redraw rebuilds every lane, tree and creature, so 15 Hz saves most of it.
const MINI_REDRAW_SEC := 1.0 / 15.0
var _since_draw := 0.0
var _drawn_origin := Vector3.ZERO   # where the minimap was last drawn around, and its rotation then
var _drawn_turn := 0.0


func _process(d: float) -> void:
	if not visible:
		return
	_since_draw += d
	if mode != "mini" or _since_draw >= MINI_REDRAW_SEC or _view_moved():
		_since_draw = 0.0
		queue_redraw()


## The view (your dot and the rotation) changed since the last draw: redraw at once so they never trail the camera.
func _view_moved() -> bool:
	if world == null:
		return false
	var me := _me()
	if me and me.global_position.distance_squared_to(_drawn_origin) > 0.05 * 0.05:
		return true
	return _rotating() and absf(angle_difference(_heading_turn(), _drawn_turn)) > 0.01


func _rotating() -> bool:
	return bool(get_tree().root.get_node("Game").get("minimap_rotate")) or world.get_meta("map_rotate", false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		accept_event()


func _center() -> Vector2:
	return size * 0.5


func _me() -> Node3D:
	if world == null:
		return null
	var players := world.get_node_or_null("Players")
	return players.get_node_or_null(str(multiplayer.get_unique_id())) if players else null


## World XZ -> screen point.
func _to_px(p: Vector3, origin: Vector3, scale: float) -> Vector2:
	return _center() + (Vector2(p.x - origin.x, p.z - origin.z) * scale).rotated(_turn)


## Rotation that puts the camera's forward direction at the top of the minimap.
func _heading_turn() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var f := -cam.global_transform.basis.z
	var fwd := Vector2(f.x, f.z)
	if fwd.length() < 0.01:
		return 0.0
	return Vector2(0, -1).angle() - fwd.angle()


func _draw() -> void:
	if world == null:
		return
	var mini := mode == "mini"
	var forest: bool = GameState.s.get("phase", "") == "expedition"
	var origin := Vector3.ZERO
	var scale := 0.0
	_turn = 0.0
	if forest and not mini and _me():
		origin = _me().global_position   # the forest is far from the town center the full map shows otherwise
	if mini:
		var me := _me()
		if me:
			origin = me.global_position
		if _rotating():
			_turn = _heading_turn()
		_drawn_origin = origin
		_drawn_turn = _turn
		scale = radius_px / meters
		# Grass map in a thin double ring: green ground with mottled patches, like the town from above.
		draw_circle(_center(), radius_px + 7.0, Color(Ornate.INK, 0.9))
		draw_circle(_center(), radius_px, FOG_DARK if forest else GRASS)
		if forest:
			_forest_ground(origin, scale, meters)
		else:
			var ring := PackedVector2Array()
			for i in 48:
				ring.append(_center() + Vector2.from_angle(TAU * i / 48.0) * radius_px)
			_biome_underlay(ring, origin, scale)
			_grass_patches(origin, scale, radius_px - 2.0)
	else:
		scale = minf(size.x, size.y) * 0.46 / FULL_HALF
		draw_rect(Rect2(Vector2.ZERO, size), Color(PLUM, 0.95))
		var side := FULL_HALF * 2.0 * scale
		var r := Rect2(_center() - Vector2(side, side) * 0.5, Vector2(side, side))
		draw_rect(r, FOG_DARK if forest else GRASS)
		if forest:
			_forest_ground(origin, scale, -1.0)
		else:
			_biome_underlay(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
				Vector2(r.position.x, r.end.y)]), origin, scale)
			_grass_patches(origin, scale, -1.0)
	var lim := radius_px - 4.0
	var inside := func(pt: Vector2) -> bool:
		return not mini or pt.distance_to(_center()) <= lim
	if GameState.s.get("phase", "") == "expedition":
		_expedition_pins(origin, scale, lim, mini)
		_players(origin, scale, inside)
		_frame(mini)
		return
	# Lanes: the ones in the ground, and the next night's as a dashed ghost (LaneReveal). The ghosts go first,
	# so a stretch they share with an open path is drawn solid.
	var shown := LaneReveal.revealed(GameState.s)
	var ghosts := LaneReveal.coming(GameState.s)
	for lane in ghosts + shown:
		var ghost: bool = not shown.has(lane)
		var pts := PackedVector2Array()
		for p in LaneMap.LANES[lane]:
			pts.append(_to_px(p, origin, scale))
		for i in range(1, pts.size()):
			if inside.call(pts[i - 1]) or inside.call(pts[i]):
				var a := pts[i - 1]
				var b := pts[i]
				if mini:
					a = _clip(a, lim)
					b = _clip(b, lim)
				var w := maxf(2.0, LaneMap.WIDTH * scale * 0.8)
				if ghost:
					draw_dashed_line(a, b, Color(GHOST, 0.75), maxf(1.5, w * 0.5), maxf(4.0, w * 1.2))
				else:
					draw_line(a, b, LANE, w)
	# Houses and the store
	var tier := int(GameState.s.get("store_tier", 1))
	var plaza := plaza_rect(tier)
	if plaza.has_area():
		_rect(plaza, origin, scale, PAVING, mini, lim)
	for h in HouseRules.HOUSES:
		_rect(h.rect, origin, scale, Color("6b6f78"), mini, lim)
	# The walk-in shops' names on their houses (ShopRules), gold while they are open.
	var shop_c := SHOP if ShopRules.is_open(str(GameState.s.get("phase", ""))) else Color(CREAM, 0.55)
	for i in ShopRules.SHOPS.size():
		var hc := HouseRules.center(int(ShopRules.SHOPS[i].house))
		var lp := _to_px(hc, origin, scale)
		if mini and lp.distance_to(_center()) > lim - 12.0:
			continue
		var label: String = ShopRules.MAP_LABEL[ShopRules.SHOPS[i].id]
		var px := 11 if mini else 15
		var w := get_theme_default_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(get_theme_default_font(), lp + Vector2(-w * 0.5, px * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shop_c)
	var foot := store_rect(tier)
	_rect(foot, origin, scale, store_color(tier), mini, lim)   # grows with the tier, in its brand color
	var sc := _to_px(Vector3(foot.get_center().x, 0, foot.get_center().y), origin, scale)
	if mini:
		# Badge, clamped to the rim when the store is off the minimap.
		var bp := _clip(sc, lim - 10.0)
		draw_circle(bp, 10.0, GOLD)
		draw_string(get_theme_default_font(), bp + Vector2(-5, 5), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PLUM)
	else:
		draw_string(get_theme_default_font(), sc + Vector2(-5, 5), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PLUM)
	# Pads and towers
	var towers: Dictionary = GameState.s.get("towers", {})
	var tm := world.get_node_or_null("Towers")
	if tm:
		var pads: PackedVector3Array = tm.pads
		for i in pads.size():
			var pt := _to_px(pads[i], origin, scale)
			if not inside.call(pt) or not TowerRules.pad_usable(GameState.s, i) or not LaneReveal.pad_open(GameState.s, i):
				continue
			if towers.has(str(i)):
				var t: Dictionary = towers[str(i)]
				draw_circle(pt, 5.0 if int(t.level) < 3 else 7.0, TOWER_COLORS.get(t.type, CREAM))
			else:
				draw_arc(pt, 3.5, 0, TAU, 12, Color(CREAM, 0.35), 1.5)
	# Enemies
	var enemies := world.get_node_or_null("Enemies")
	var rim_center := _center()
	if enemies:
		for e: Node3D in enemies.get_children():
			if not e.visible:
				continue
			var pt := _to_px(e.global_position, origin, scale)
			if not mini or pt.distance_squared_to(rim_center) <= lim * lim:   # inline: no Callable per creature
				var boss: bool = e.get("type") == "boss"
				draw_circle(pt, 6.5 if boss else 3.2, ENEMY)
				if boss:
					draw_arc(pt, 9.0, 0, TAU, 16, ENEMY, 2.0)
	_players(origin, scale, inside)
	_frame(mini)


## Forest pins: the HOME portal and every branch as rim-clamped badges, unopened chests and lots for
## sale in nearby chunks as small marks.
func _expedition_pins(origin: Vector3, scale: float, lim: float, mini: bool) -> void:
	var o := ExpeditionRules.ORIGIN
	var f := get_theme_default_font()
	var e: Dictionary = GameState.s.get("expedition", {})
	var me := origin - o
	var cx := floori(me.x / ExpeditionRules.CHUNK)
	var cz := floori(me.z / ExpeditionRules.CHUNK)
	var reach := 3 if mini else 6
	if not e.is_empty():
		for dx in range(-reach, reach + 1):
			for dz in range(-reach, reach + 1):
				var ft := ExpeditionRules.feature(int(e.seed), cx + dx, cz + dz)
				var pt := _to_px(o + ft.pos, origin, scale)
				if mini and pt.distance_to(_center()) > lim:
					continue
				if fog and not fog.is_seen(o + ft.pos):
					continue   # still in the dark: found by walking there
				if ft.kind == "chest" and not e.opened.has(ft.id):
					draw_rect(Rect2(pt - Vector2(3.5, 3), Vector2(7, 6)), GOLD)
				elif ft.kind == "lot" and BranchRules.find(GameState.s, ft.id).is_empty():
					draw_arc(pt, 4.5, 0, TAU, 12, Color("7ee081"), 2.0)
	for b in BranchRules.list(GameState.s):
		var bp := _to_px(o + Vector3(float(b.x), 0, float(b.z)), origin, scale)
		if mini:
			bp = _clip(bp, lim - 10.0)
		draw_circle(bp, 10.0, Color("7ee081"))
		draw_string(f, bp + Vector2(-5, 5), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PLUM)
	for pid in PetRules.lost(GameState.s):   # lost pets: a pink heart badge (always shown, clamped to the rim)
		var sp := _to_px(o + ExpeditionRules.stray_pos(pid), origin, scale)
		if mini:
			sp = _clip(sp, lim - 10.0)
		draw_circle(sp, 10.0, Color("ff7aa8"))
		draw_string(f, sp + Vector2(-5, 5), "♥", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)
	var hp := _to_px(o + Vector3(0, 0, 4), origin, scale)
	if mini:
		hp = _clip(hp, lim - 10.0)
	draw_circle(hp, 10.0, Color("c37bff"))
	draw_string(f, hp + Vector2(-5, 5), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)


## The forest floor the two of you have seen, square by square in its biome color, around `origin`; the rest
## stays FOG_DARK. `clip`: the minimap's radius in meters (a square is drawn only when it fits inside), or < 0.
func _forest_ground(origin: Vector3, scale: float, clip: float) -> void:
	var e: Dictionary = GameState.s.get("expedition", {})
	var o := ExpeditionRules.ORIGIN
	var here := Vector2(origin.x - o.x, origin.z - o.z)
	var span := clip if clip > 0.0 else FULL_HALF
	var lo := FogMap.cell_of(here - Vector2(span, span))
	var hi := FogMap.cell_of(here + Vector2(span, span))
	var fit := clip - FogMap.CELL * 0.71   # a square's center this close keeps all of it inside the circle
	var colors := {}   # chunk -> color, for this draw
	for kx in range(lo.x, hi.x + 1):
		for kz in range(lo.y, hi.y + 1):
			var k := Vector2i(kx, kz)
			if fog and not fog.has_cell(k):
				continue
			var mid := FogMap.center(k)
			if clip > 0.0 and mid.distance_squared_to(here) > fit * fit:
				continue
			var chunk := Vector2i(floori(mid.x / ExpeditionRules.CHUNK), floori(mid.y / ExpeditionRules.CHUNK))
			if not colors.has(chunk):
				colors[chunk] = FOREST_COLORS.get(ExpeditionRules.biome(int(e.get("seed", 0)), chunk.x, chunk.y), GRASS)
			var a := Vector3(o.x + kx * FogMap.CELL, 0, o.z + kz * FogMap.CELL)
			var c := FogMap.CELL
			draw_colored_polygon(PackedVector2Array([_to_px(a, origin, scale), _to_px(a + Vector3(c, 0, 0), origin, scale),
				_to_px(a + Vector3(c, 0, c), origin, scale), _to_px(a + Vector3(0, 0, c), origin, scale)]), colors[chunk])


func _players(origin: Vector3, scale: float, inside: Callable) -> void:
	# Pets outside the store: little colored paws (Queenchie gold, Queenie black, Muning orange, Sisiw yellow).
	var store = world.get("_store")
	if store and GameState.s.get("phase", "") != "day":
		for pet in store.pets():
			if pet.mode != "follow":
				continue
			var pp := _to_px(pet.global_position, origin, scale)
			if inside.call(pp):
				var pc: Color = {"queenchie": Color("e7b877"), "dog": Color("2e2729"), "cat": Color("e8954a"), "chick": Color("f5d76e")}.get(pet.pid, CREAM)
				draw_circle(pp, 3.6, Color(0, 0, 0, 0.5))
				draw_circle(pp, 2.8, pc)
	var players := world.get_node_or_null("Players")
	if players:
		for p: Node3D in players.get_children():
			var pt := _to_px(p.global_position, origin, scale)
			if not inside.call(pt):
				continue
			var yaw: float = p.get("aim_yaw") if p.get("aim_yaw") != null else 0.0
			var dir := Vector2(sin(yaw), cos(yaw)).rotated(_turn)
			var c := CREAM if p.name == str(multiplayer.get_unique_id()) else ROSE
			var tip := pt + dir * 9.0
			var left := pt + dir.rotated(2.5) * 6.0
			var right := pt + dir.rotated(-2.5) * 6.0
			draw_colored_polygon(PackedVector2Array([tip, left, pt - dir * 2.0, right]), c)


func _frame(mini: bool) -> void:
	if mini:
		draw_arc(_center(), radius_px + 1.0, 0, TAU, 72, Ornate.LINE, 2.0, true)
		draw_arc(_center(), radius_px + 5.0, 0, TAU, 72, Color(Ornate.LINE, 0.45), 1.0, true)
		var npos := _center() + Vector2(0, -1).rotated(_turn) * (radius_px + 3.0)
		Ornate.star(self, npos, 12.0, Ornate.LINE)
		draw_string(get_theme_default_font(), npos + Vector2(-5, -12), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ornate.LINE)
		var place := "FOREST" if GameState.s.get("phase", "") == "expedition" else str(TownRules.info(GameState.s).name).to_upper()
		Ornate.plaque(self, _center() + Vector2(0, radius_px + 8.0), place, 12)
	else:
		_legend()


func _clip(p: Vector2, lim: float) -> Vector2:
	var d := p - _center()
	return _center() + d.limit_length(lim)


func _rect(r: Rect2, origin: Vector3, scale: float, c: Color, mini: bool, lim: float) -> void:
	var pts := PackedVector2Array([
		_to_px(Vector3(r.position.x, 0, r.position.y), origin, scale),
		_to_px(Vector3(r.end.x, 0, r.position.y), origin, scale),
		_to_px(Vector3(r.end.x, 0, r.end.y), origin, scale),
		_to_px(Vector3(r.position.x, 0, r.end.y), origin, scale),
	])
	if not mini:
		draw_colored_polygon(pts, c)
		return
	# On the round minimap only the part inside the circle is drawn (a big store used to spill past the rim
	# over the town's name plaque).
	for part in Ornate.clip_to_circle(pts, _center(), lim):
		draw_colored_polygon(part, c)


func _legend() -> void:
	var f := get_theme_default_font()
	var y := 40.0
	draw_string(f, Vector2(24, y), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GOLD)
	var rows := [["Your store", store_color(int(GameState.s.get("store_tier", 1))), "rect"], ["Enemy path", LANE, "line"], ["Creature", ENEMY, "dot"],
		["Tower", TOWER_COLORS.turret, "dot"], ["Empty pad", Color(CREAM, 0.5), "ring"], ["You", CREAM, "dot"], ["Partner", ROSE, "dot"]]
	if GameState.s.get("phase", "") != "expedition":
		rows += [["Shop name (gold: open now)", SHOP, "rect"]]
		rows += [["River and lake", BIOME_COLORS.river, "rect"], ["Rice paddies", BIOME_COLORS.rice, "rect"],
			["Bamboo grove", BIOME_COLORS.bamboo, "rect"], ["Coconut palms", BIOME_COLORS.palms, "rect"]]
	if GameState.s.get("phase", "") == "expedition":
		rows = [["HOME portal", Color("c37bff"), "dot"], ["Your branch", Color("7ee081"), "dot"], ["Chest", GOLD, "rect"],
			["Lot for sale", Color("7ee081"), "ring"], ["You", CREAM, "dot"], ["Partner", ROSE, "dot"]]
	for row in rows:
		y += 30.0
		match row[2]:
			"rect": draw_rect(Rect2(28, y - 12, 14, 12), row[1])
			"line": draw_line(Vector2(26, y - 6), Vector2(44, y - 6), row[1], 4.0)
			"ring": draw_arc(Vector2(35, y - 6), 5, 0, TAU, 12, row[1], 1.5)
			_: draw_circle(Vector2(35, y - 6), 5, row[1])
		draw_string(f, Vector2(56, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CREAM)
	var touch := get_node_or_null("/root/Touch")
	var close := "Tap the map or Back to close" if touch != null and touch.active else "[M] or click to close"
	draw_string(f, Vector2(24, size.y - 24), close, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(CREAM, 0.6))


func _grass_patches(origin: Vector3, scale: float, clip: float) -> void:
	for pt in PATCHES:
		var c := _to_px(Vector3(pt[0], 0, pt[1]), origin, scale)
		if clip > 0.0 and c.distance_to(_center()) > clip - float(pt[2]) * scale * 0.5:
			continue
		if clip < 0.0 and not _in_square(c, float(pt[2]) * scale):
			continue
		draw_circle(c, float(pt[2]) * scale, Color("4e8a33") if int(pt[3]) == 0 else Color("74ad4a"))
	for t in TownBuilder.TREES:   # the real tree spots (voxels), so the map matches the town
		var c2 := _to_px(Vector3(t.x, 0, t.y) * TownBuilder.S, origin, scale)
		if clip > 0.0 and c2.distance_to(_center()) > clip - 6.0:
			continue
		if clip < 0.0 and not _in_square(c2, 1.5 * scale):
			continue
		draw_circle(c2 + Vector2(1.5, 1.5), 1.6 * scale, Color(0, 0, 0, 0.18))
		draw_circle(c2, 1.5 * scale, Color("2f6b2a"))
		draw_circle(c2 + Vector2(-0.4, -0.4) * scale, 0.7 * scale, Color("4f8f3a"))


func _in_square(p: Vector2, r: float) -> bool:
	var half := WORLD_HALF * minf(size.x, size.y) * 0.46 / WORLD_HALF
	var d := (p - _center()).abs()
	return d.x + r <= half and d.y + r <= half
