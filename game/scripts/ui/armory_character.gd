class_name ArmoryCharacter
extends HBoxContainer
## The armory's Character page (user: "In armory theres also a tab for the character in use ... retire this
## guns and gear"). Left: everything the character carries, as pictures: guns (their real models, at the level
## owned), armor, and gear and skills (bolo, tsinelas, Kidlat). Right: the character in a little stage holding
## the picked gun (Third person, turning slowly) or seen from the eyes (First person), what the pick does, and
## the one button that buys or upgrades it. Every purchase goes through GameState with what the buyer saw
## (the level, the tier), so a double click buys once.

const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const GREEN := Color("7ee081")
const GEAR := ["bolo"]

var _pick := "pistol"         # a gun id, "armor", or a GEAR id
var _first_person := false
var _pending := false         # a purchase sent and not answered yet: its button stays dead
var _list: VBoxContainer
var _title: Label
var _info: Label
var _action: HBoxContainer
var _view_btns: Array[Button] = []
var _stage: Node3D            # the preview world's root
var _cam: Camera3D
var _turn: Node3D             # the character, turning slowly
var _fp_cam: Camera3D
var _fp: FPArms
var _fp_ready := false
var _shown := ""              # "gun:look" in the hands right now
var _t := 0.0
var _range: GunRange          # the night test range the picked gun fires at
var _preview_lv := 1          # the gun level being previewed (the chips under the stage)
var _lv_row: HBoxContainer
var _arm: Node3D              # the third-person right arm, for the shot's kick
var _arm_kick := 0.0
var _tp_muzzle: Node3D


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UiKit.panel(GOLD, Color(PLUM, 0.96), 14)
	left.custom_minimum_size.x = 470
	add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(UiKit.label("Gear", 20, CREAM))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var right := UiKit.panel(ROSE, Color(PLUM, 0.96), 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	var top := HBoxContainer.new()
	_title = UiKit.label("", 26, GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	for i in 2:
		var b := UiKit.button("Third person" if i == 0 else "First person", CREAM, "sm")
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			_first_person = i == 1
			_refresh())
		_view_btns.append(b)
		top.add_child(b)
	rv.add_child(top)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	# A low minimum, it expands anyway: at 300 the panel needed more than a phone's height and was drawn
	# smaller, buttons and all.
	svc.custom_minimum_size = Vector2(380, 200)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_2X)
	svc.add_child(vp)
	StaffDemo.tune_preview(svc, vp)
	_build_stage(vp)
	_lv_row = HBoxContainer.new()
	_lv_row.add_theme_constant_override("separation", 8)
	rv.add_child(_lv_row)
	_info = UiKit.label("", 16, DIM, false, true)
	rv.add_child(_info)
	_action = HBoxContainer.new()
	_action.add_theme_constant_override("separation", 10)
	rv.add_child(_action)
	GameState.event.connect(_on_event)


## The host answered my purchase: the buttons work again.
func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or int(data.get("peer", 0)) != Net.my_id() \
			or not str(data.get("action", "")) in ["gun_buy", "gun_up", "armor_up", "melee_buy", "skill_up"]:
		return
	_pending = false
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if _range:
		_range.active = is_visible_in_tree()   # no shots (and no shot sounds) behind another tab or a closed armory
	if _turn and not GunRules.GUNS.has(_pick):
		_turn.rotation.y = sin(_t * 0.5) * 0.9
	if is_instance_valid(_arm):
		_arm_kick = maxf(0.0, _arm_kick - delta * 8.0)
		_arm.rotation.x = -PI * 0.5 - _arm_kick * 0.18


# ------------------------------------------------------------------ the list

## Rebuild the page from the state (the armory calls this when the state changes and when it is shown).
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	if _list == null:
		return
	var s: Dictionary = GameState.s
	for c in _list.get_children():
		c.queue_free()
	_list.add_child(UiKit.label("Guns", 15, DIM, false))
	for g in GunRules.ORDER:
		var owned: bool = s.guns.has(g)
		var lv: int = int(s.guns[g].level) if owned else 1
		var sub := ("Level %d  ·  DPS %d" % [lv, int(GunRules.dps(g, lv))]) if owned else GunRules.lock_tag(s, g)
		_list.add_child(_tile(g, str(GunRules.GUNS[g].name), sub, owned, _gun_thumb(g)))
	_list.add_child(UiKit.label("Armor", 15, DIM, false))
	var at := int(s.get("armor", 0))
	_list.add_child(_tile("armor", str(GunRules.ARMOR[at].name), "-%d%% damage taken" % int(float(GunRules.ARMOR[at].reduce) * 100),
		at > 0, _icon("heal")))
	_list.add_child(UiKit.label("Gear", 15, DIM, false))
	var mo: Array = s.get("melee_owned", [])
	for id in GEAR:
		var info := _gear(id)
		_list.add_child(_tile(id, str(info.name), "Owned" if mo.has(id) else "₱%d" % int(info.cost), mo.has(id), _icon(id)))
	_list.add_child(UiKit.label("Skills (levels 1-3: wider, longer, more, a new colour)", 15, DIM, false))
	for id in SkillRules.ORDER:
		var owned := SkillRules.owns(s, id)
		var lv := SkillRules.level(s, id)
		var sub := ("Level %d  ·  %s" % [lv, SkillRules.stats_at(id, lv).look]) if owned else "₱%d" % int(_gear(id).cost)
		var ic := _icon(GunRules.melee(s) if id == "whirl" else id)
		if owned:
			(ic as UiKit.IconRect).color = SkillRules.stats_at(id, lv).color
		_list.add_child(_tile("skill:" + id, "%s  [%s]" % [SkillRules.SKILLS[id].name, SkillRules.SKILLS[id].key], sub, owned, ic))
	for i in _view_btns.size():
		UiKit.paint(_view_btns[i], GOLD if (i == 1) == _first_person else Color("5a4a5f"), 12)
		_view_btns[i].visible = GunRules.GUNS.has(_pick)
	_level_chips(s)
	_details(s)
	_dress()


## The level chips under the stage: pick one and the range fires that level's rounds and the stats show it.
func _level_chips(s: Dictionary) -> void:
	for c in _lv_row.get_children():
		c.queue_free()
	_lv_row.visible = GunRules.GUNS.has(_pick)
	if not _lv_row.visible:
		return
	_lv_row.add_child(UiKit.label("Preview level", 15, DIM, false))
	var owned_lv: int = int(s.guns[_pick].level) if s.guns.has(_pick) else 0
	for lv in range(1, GunRules.MAX_LEVEL + 1):
		var lk := GunRules.look(_pick, lv)
		var text := "Lv%d" % lv + ((" " + str(lk.name)) if lk.has("name") else "") + ("  (yours)" if lv == owned_lv else "")
		var b := UiKit.button(text, CREAM, "sm")
		b.focus_mode = Control.FOCUS_NONE
		UiKit.paint(b, GOLD if lv == _preview_lv else Color("5a4a5f"), 12)
		b.pressed.connect(func() -> void:
			_preview_lv = lv
			_refresh())
		_lv_row.add_child(b)


func _tile(id: String, title: String, sub: String, owned: bool, pic: Control) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	var on := id == _pick
	UiKit.paint(b, ROSE if on else (CARD if owned else Color("2a2230")), 8)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	pic.custom_minimum_size = Vector2(72, 52)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	for line in [[title, 17, PLUM if on else (CREAM if owned else DIM)], [sub, 13, PLUM.lightened(0.15) if on else (GOLD if owned else DIM)]]:
		var l := UiKit.label(str(line[0]), int(line[1]), line[2], false)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.pressed.connect(func() -> void:
		_pick = id
		if GunRules.GUNS.has(id):   # preview the level owned first; the chips show the others
			var gs: Dictionary = GameState.s.guns
			_preview_lv = int(gs[id].level) if gs.has(id) else 1
		_refresh())
	return b


## A gun's picture: its real voxel model, lying on its side.
func _gun_thumb(g: String) -> Control:
	return ModelThumb.new().setup("gun:" + g, func() -> Node3D:
		var n := Node3D.new()
		var m := _gun_mesh(g)
		m.rotation.z = -PI * 0.5   # barrel along -Y: lay it down, pointing left
		n.add_child(m)
		return n)


func _icon(kind: String) -> Control:
	var ic := UiKit.IconRect.new()
	ic.kind = kind
	ic.color = GOLD
	return ic


static func _gear(id: String) -> Dictionary:
	return GunRules.MELEES.get(id, GunRules.KIDLAT if id == "kidlat" else GunRules.TSINELAS)


## A skill picked: its level now, what the next one brings, and the button that buys it or levels it up.
func _skill_details(s: Dictionary, id: String, money: int) -> void:
	var lv := SkillRules.level(s, id)
	var owned := SkillRules.owns(s, id)
	_title.text = str(SkillRules.SKILLS[id].name) + (("  Lv%d" % lv) if owned else "")
	var text := SkillRules.describe(id, lv)
	if owned and lv < SkillRules.MAX_LEVEL:
		text += "\n\nLevel %d: %s" % [lv + 1, SkillRules.describe(id, lv + 1)]
	_info.text = text
	if not owned:
		var cost := int(_gear(id).cost)
		_buy("Buy  ₱%d" % cost, cost, money, "melee_buy", [id])
	elif lv < SkillRules.MAX_LEVEL:
		var up := SkillRules.up_cost(id, lv)
		_buy("Level %d: %s  ₱%d" % [lv + 1, SkillRules.stats_at(id, lv + 1).look, up], up, money, "skill_up", [id, lv])
	else:
		_action.add_child(UiKit.label("Max level", 16, GREEN, false))


# ------------------------------------------------------------------ details and the buy button

func _details(s: Dictionary) -> void:
	for c in _action.get_children():
		c.queue_free()
	var money := int(s.money)
	if GunRules.GUNS.has(_pick):
		var g := _pick
		var owned: bool = s.guns.has(g)
		var lv: int = int(s.guns[g].level) if owned else 1
		_title.text = str(GunRules.GUNS[g].name) + (("  Lv%d" % lv) if owned else "")
		var head := "Level %d preview" % _preview_lv
		if not owned:
			head += "  (not owned yet)"
		elif _preview_lv != lv:
			head += "  (yours is level %d: the changes are in brackets)" % lv
		else:
			head += "  (your level)"
		_info.text = head + "\n" + "  ·  ".join(GunRange.stat_lines(g, _preview_lv, lv if owned else 0))
		if not owned:
			var tag := GunRules.lock_tag(s, g)
			if tag.begins_with("₱"):
				_buy("Buy  ₱%d" % int(GunRules.GUNS[g].cost), int(GunRules.GUNS[g].cost), money, "gun_buy", [g])
			else:
				_action.add_child(UiKit.label("Needs its blueprint (expedition chests)" if tag == "Blueprint" else tag, 16, ROSE, false))
		elif GunRules.upgrade_cost(g, lv) > 0:
			_buy("Upgrade to Lv%d  ₱%d" % [lv + 1, GunRules.upgrade_cost(g, lv)], GunRules.upgrade_cost(g, lv), money, "gun_up", [g, lv])
		else:
			_action.add_child(UiKit.label("Max level", 16, GREEN, false))
	elif _pick == "armor":
		var at := int(s.get("armor", 0))
		_title.text = "Armor: " + str(GunRules.ARMOR[at].name)
		_info.text = "Takes %d%% less damage from creatures. Shared by the couple." % int(float(GunRules.ARMOR[at].reduce) * 100)
		if at < GunRules.ARMOR.size() - 1:
			var nx: Dictionary = GunRules.ARMOR[at + 1]
			_buy("%s (-%d%%)  ₱%d" % [nx.name, int(float(nx.reduce) * 100), int(nx.cost)], int(nx.cost), money, "armor_up", [at])
		else:
			_action.add_child(UiKit.label("Best armor", 16, GREEN, false))
	elif _pick.begins_with("skill:") and SkillRules.SKILLS.has(_pick.substr(6)):
		_skill_details(s, _pick.substr(6), money)
	else:
		var info := _gear(_pick)
		_title.text = str(info.name)
		_info.text = "Ipo-ipo (V): %d damage to everything within %.1f m, knocks back." % [int(info.get("dmg", 0)), float(info.get("range", 0.0))]
		if (s.get("melee_owned", []) as Array).has(_pick):
			_action.add_child(UiKit.label("Owned", 16, GREEN, false))
		else:
			_buy("Buy  ₱%d" % int(info.cost), int(info.cost), money, "melee_buy", [_pick])


## The one purchase button: dead while a purchase is in flight or money is short.
func _buy(text: String, price: int, money: int, action: String, args: Array) -> void:
	var b := UiKit.button(text, GOLD if money >= price else Color("5a4a5f"), "md")
	b.disabled = money < price or _pending
	if money < price:
		b.tooltip_text = "Need ₱%d more" % (price - money)
	b.pressed.connect(func() -> void:
		if _pending:
			return
		_pending = true
		b.disabled = true
		GameState.request(action, args))
	_action.add_child(b)


# ------------------------------------------------------------------ the preview stage

func _build_stage(vp: SubViewport) -> void:
	_stage = Node3D.new()
	vp.add_child(_stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("120e22")   # night: the rounds, flashes and the lantern carry the light
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("7a78b0")
	e.ambient_light_energy = 0.6
	e.glow_enabled = true
	env.environment = e
	_stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 30, 0)
	key.light_color = Color("c8d2ff")   # moonlight
	key.light_energy = 0.75
	key.shadow_enabled = true
	_stage.add_child(key)
	StaffDemo.tune_light(e, key)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.1
	cm.bottom_radius = 1.15
	cm.height = 0.1
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("3a2a3f")
	cm.material = dm
	disc.mesh = cm
	disc.position.y = -0.05
	_stage.add_child(disc)
	var ground := StaffDemo._box(_stage, Vector3(2.0, -0.12, 0), Vector3(14, 0.1, 8), Color("24301f"))   # night grass
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_range = GunRange.new()
	_stage.add_child(_range)
	_turn = Node3D.new()
	_stage.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_stage.add_child(_cam)
	_fp_cam = Camera3D.new()   # first person: the character's eyes, looking down the range at the dummy
	_fp_cam.fov = 70.0
	_stage.add_child(_fp_cam)
	# A step down the range from the third-person spot: at fov 70 the dummy reads at a gun's fighting distance.
	_fp_cam.look_at_from_position(Vector3(1.0, 1.5, 0), _range.dummy_at + Vector3(0, 1.15, 0))
	_fp = FPArms.new()
	_fp_cam.add_child(_fp)


## Dress the character for the pick: its look, the picked gun (or the best one owned) in hand, raised.
func _dress() -> void:
	var s: Dictionary = GameState.s
	var on_range := GunRules.GUNS.has(_pick)
	var g := _pick if on_range else _best_gun(s)
	var fp := _first_person and on_range
	# Third person on the range: side on, the shooter left and the dummy right; else close on the character.
	if on_range:
		_cam.fov = 40.0
		_cam.look_at_from_position(Vector3(1.7, 1.55, 4.9), Vector3(1.6, 0.95, 0))
		_turn.rotation.y = PI * 0.5   # the model faces +Z: turn it to the dummy at +X
	else:
		_cam.fov = 32.0
		_cam.look_at_from_position(Vector3(0.9, 1.35, 3.4), Vector3(0, 0.85, 0))
	_cam.current = not fp
	_fp_cam.current = fp
	_fp.visible = fp     # the hands belong to the eyes' view only; seen from outside they hung behind the character
	_turn.visible = not fp
	_range.visible = on_range
	_range.first_person = fp
	_range.muzzle = _fp.muzzle_global if fp else _model_muzzle
	_range.on_shot = _fp.kick if fp else _kick_arm
	if _range.gun != g or _range.level != _preview_lv:
		_range.gun = g
		_range.level = _preview_lv
		_range.reload_now()
	var key := "%s:%s" % [g, Game.my_look]
	if key == _shown:
		return
	_shown = key
	for c in _turn.get_children():
		c.queue_free()
	var look: Dictionary = CharacterBuilder.LOOKS.get(Game.my_look, CharacterBuilder.LOOKS.him)
	var body := CharacterBuilder.build_look(look)
	_turn.add_child(body)
	var holder := body.get_node_or_null("Torso/ArmR/Gun") as Node3D
	if holder:
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(_gun_mesh(g))
		_tp_muzzle = Node3D.new()
		_tp_muzzle.position = Vector3(0, float(CharacterBuilder.gun_mesh(g, CharacterBuilder.LOOKS.him)[1]) * CharacterBuilder.V, 0)
		holder.add_child(_tp_muzzle)
	_arm = body.get_node_or_null("Torso/ArmR") as Node3D
	if _arm:
		_arm.rotation.x = -PI * 0.5   # aiming forward
	if not _fp_ready:
		_fp_ready = true
		_fp.setup(look.skin, look.shirt)
	_fp.set_combat(true, g, look)


func _model_muzzle() -> Vector3:
	return _tp_muzzle.global_position if is_instance_valid(_tp_muzzle) and _tp_muzzle.is_inside_tree() else Vector3.INF


func _kick_arm() -> void:
	_arm_kick = 1.0


static func _best_gun(s: Dictionary) -> String:
	var best := "pistol"
	for g in GunRules.ORDER:
		if s.guns.has(g):
			best = g
	return best


## The gun's voxel model as the hands hold it (barrel along -Y).
static func _gun_mesh(g: String) -> MeshInstance3D:
	var look: Dictionary = CharacterBuilder.LOOKS.him
	var r := CharacterBuilder.gun_mesh(g, look)
	var mi := MeshInstance3D.new()
	mi.mesh = CharacterBuilder.merge_chunks((r[0] as VoxelMesher).build_chunks(CharacterBuilder.V, 4096))
	return mi
