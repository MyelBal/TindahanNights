class_name MemoryStage
extends Node3D
## The sets and puppets for memory chapter 1, far outside the town: a Philippine classroom and the
## meetup plaza with a bike. Every peer builds it and poses it from GameState.s.memory each frame.

const ROOM := Vector3(300, 0, 0)
const PLAZA := Vector3(300, 0, 40)
## Seats face the chalkboard (-Z). Columns (x) and rows (z) in room meters; row 0 is the front.
const COLS := [-6.5, -3.9, -1.3, 1.3, 3.9, 6.5]
const ROWS := [-2.5, -0.2, 2.1, 4.4]
const KID_SCALE := 0.85
const HER_SEAT := Vector2i(5, 1)    # by the window
const HIM_SEAT := Vector2i(3, 3)    # back row, two columns from her
const SIDE_SEAT := Vector2i(4, 1)   # the empty seat beside her, where he sits to talk
const SIT_Y := 0.06
const HER_DESK := Vector3(306.5, 0, -0.2)
const HIM_DESK := Vector3(301.3, 0, 4.4)
const V := 0.25
## He walks down the aisle between the chair columns (never through a chair) to stand beside her desk.
const AISLE_X := 302.6
## A spare chair pulled up beside her desk: where he sits to talk.
const TALK_SPOT := Vector3(305.3, 0, -0.2)
const CV := 0.0625  # character voxel size (face parts)

var cam: Camera3D
var her: Node3D
var him: Node3D
var _pen: Node3D
var _bike: Node3D
var _hearts: Array[Sprite3D] = []
var _t := 0.0
var _cam_goal := Transform3D()


func _ready() -> void:
	name = "MemoryStage"
	visible = false
	# Posed every rendered frame (not in physics), so no physics interpolation here.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


var _built := false


## The sets (classroom, street, puppets, camera) are built the first time a memory starts, not at game
## start: they took 0.75 s of every launch.
func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_classroom()
	_build_plaza()
	her = _puppet("her")
	him = _puppet("him")
	_pen = Node3D.new()
	var pm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.028, 0.028, 0.26)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("2a5bd5")
	bm.material = mat
	pm.mesh = bm
	_pen.add_child(pm)
	var cap := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.034, 0.034, 0.06)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("f4f4f4")
	cb.material = cmat
	cap.mesh = cb
	cap.position = Vector3(0, 0, 0.11)
	_pen.add_child(cap)
	add_child(_pen)
	_face(her, "her")
	_face(him, "him")
	_bike = _bike_model()
	add_child(_bike)
	var heart_tex := _heart_texture()
	for i in 8:
		var h := Sprite3D.new()
		h.texture = heart_tex
		h.pixel_size = 0.006
		h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		h.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		h.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		h.shaded = false
		h.visible = false
		add_child(h)
		_hearts.append(h)
	cam = Camera3D.new()
	cam.name = "MemoryCam"   # (VIEW log lines name the camera)
	cam.fov = 45.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 9.0
	attrs.dof_blur_far_transition = 8.0
	attrs.dof_blur_amount = 0.08
	cam.attributes = attrs
	cam.environment = _memory_env()
	add_child(cam)
	_golden = DirectionalLight3D.new()
	_golden.light_color = Color("ffb56b")
	_golden.light_energy = 1.6
	_golden.shadow_enabled = true
	_golden.rotation_degrees = Vector3(-14, 72, 0)  # low sun through the window wall (+X)
	_golden.visible = false
	add_child(_golden)
	_build_classmates()


var _golden: DirectionalLight3D


## Golden-hour memory grade: warm haze, soft bloom, slightly faded colors.
func _memory_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("f2c38f")
	Cine.sky(e, Color("f6d2a2"))   # a warm afternoon sky over the school, the street, the town
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ffd9b0")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.92
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_bloom = 0.15
	e.glow_hdr_threshold = 1.0
	e.fog_enabled = true
	e.fog_light_color = Color("ffcf9e")
	e.fog_density = 0.006
	e.fog_sky_affect = 0.0
	e.ssao_enabled = true
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.04
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 0.82
	GraphicsQuality.apply_env(e, GraphicsQuality.current(), true)
	return e


func activate(on: bool) -> void:
	if on:
		_ensure_built()
	elif not _built:
		return
	visible = on
	_golden.visible = on   # (World._sync_camera puts the view on `cam`)


# ------------------------------------------------------------------ posing (every frame, every peer)

func pose(m: Dictionary, delta: float) -> void:
	_ensure_built()
	_t += delta
	var step: String = m.get("step", "title")
	var classroom := step in ["title", "classroom", "pen", "gaze", "approach", "talk"]
	for c in _classmates:
		(c.node as Node3D).visible = classroom
	if classroom:
		_animate_classmates(delta)
	else:
		_stand(her)
		_stand(him)
		her.rotation.y = 0.0
	_bike.visible = not classroom
	_pen.visible = classroom
	# Pen spins faster as she lands more beats.
	_pen_angle += delta * (6.0 + float(m.get("pen", 0)) * 4.0)
	_walk(her, 0.0)
	_walk(him, 0.0)
	var speaker := _speaker(m) if step == "talk" else ""
	for h in _hearts:
		h.visible = false
	match step:
		"title":
			_seat(her, HER_SEAT)
			_seat(him, HIM_SEAT)
			var t0 := float(m.get("t", 0.0))
			_focus(0.0)
			_hallway_shot(t0)
		"classroom", "pen":
			_seat(her, HER_SEAT)
			_seat(him, HIM_SEAT)
			var t := float(m.get("t", 0.0))
			if step == "classroom" and t < 4.0:   # the first line: the glide reaches the door and looks in
				_focus(0.0)
				_hallway_shot(4.0 + t)
				_animate_people(step, speaker, delta)
				cam.global_transform = cam.global_transform.interpolate_with(_cam_goal, 1.0 - exp(-3.0 * delta))
				return
			# Close on her hands and the pen, her face looking down at it.
			# From the window side in front of her (no classmate in between), drifting slowly closer.
			var drift := minf(1.0, t / 12.0)
			var from := HER_DESK + Vector3(1.0 - drift * 0.15, 1.28, -1.3 + drift * 0.2)
			var look := HER_DESK + Vector3(0.0, 0.9, -0.38)
			_focus(from.distance_to(look))
			_shot(from, look)
		"gaze":
			_seat(her, HER_SEAT)
			_seat(him, HIM_SEAT)
			var g := float(m.get("t", 0.0))
			# His eyes from the back row, slowly finding her through the gaps between classmates.
			var eye := HIM_DESK + Vector3(0.6 + sin(g * 0.35) * 0.08, 1.45, -0.15)
			var her_head := HER_DESK + Vector3(0, 1.02, 0)
			_focus(eye.distance_to(her_head))
			_shot(eye, eye.lerp(her_head, minf(1.0, 0.75 + g * 0.06)) + Vector3(0, -0.05, 0))
			_show_hearts(HER_DESK + Vector3(0, 1.9, 0), float(m.get("gaze", 0.0)))
		"approach":
			_seat(her, HER_SEAT)
			_stand(him)
			_focus(0.0)
			var a := float(m.get("approach", 0.0))
			var path := [HIM_DESK, Vector3(AISLE_X, 0, HIM_DESK.z), Vector3(AISLE_X, 0, TALK_SPOT.z), TALK_SPOT]
			var p := _along(path, a)
			var ahead := _along(path, minf(1.0, a + 0.05))
			him.position = p
			if ahead.distance_to(p) > 0.001:
				him.rotation.y = lerp_angle(him.rotation.y, atan2(ahead.x - p.x, ahead.z - p.z), 1.0 - exp(-10.0 * delta))
			_walk(him, 1.0 if a < 1.0 and a > 0.0 else 0.0)
			_shot(him.position + Vector3(-2.4, 2.3, 2.4), him.position.lerp(HER_DESK, 0.5) + Vector3(0, 1.1, 0))
		"talk":
			# Cut: sitting side by side, turned toward each other.
			_seat(her, HER_SEAT)
			_seat(him, SIDE_SEAT)
			him.position = TALK_SPOT + Vector3(0, SIT_Y, 0)
			her.rotation.y = lerp_angle(her.rotation.y, -PI * 0.5, 1.0 - exp(-4.0 * delta))
			him.rotation.y = lerp_angle(him.rotation.y, PI * 0.5, 1.0 - exp(-4.0 * delta))
			# Over the shoulder and clean singles on whoever talks, kept on the chalkboard side.
			var talker := him if speaker == "him" else her
			var other := her if talker == him else him
			if speaker != _last_speaker:
				_last_speaker = speaker
				_cut = true
			var sh: Array = Cine.dialogue_shot(talker, other, int(m.get("line", 0)), float(m.get("t", 0.0)), ROOM + Vector3(4.5, 1.2, -6.0))
			_focus((sh[0] as Vector3).distance_to(sh[1]))
			_shot(sh[0], sh[1])
		"montage":
			var t := float(m.get("t", 0.0))
			her.position = PLAZA + Vector3(2.5, 0, 6)
			him.position = PLAZA + Vector3(3.3, 0, 6.4)
			_shot(PLAZA + Vector3(-1.2 + minf(t, 16.0) * 0.05, 2.3, -0.5 + minf(t, 16.0) * 0.12), PLAZA + Vector3(2.8, 1.0, 7))
		"bike_intro":
			# Front three-quarter shot: the two of them turned toward each other, the bike broadside between.
			_bike.position = PLAZA + Vector3(0.05, 0, 0.45)
			_bike.rotation = Vector3(0, PI * 0.5, 0)
			her.position = PLAZA + Vector3(-0.85, 0, 0)
			him.position = PLAZA + Vector3(0.95, 0, 0.05)
			her.rotation.y = 0.75
			him.rotation.y = -0.75
			_shot(PLAZA + Vector3(0.6, 1.75, 5.2), PLAZA + Vector3(0.05, 0.9, 0.1))
		"bike":
			var z := float(m.get("bike", 0.0))
			var wob := float(m.get("wobble", 0.0))
			_bike.position = PLAZA + Vector3(0, 0, z)
			_bike.rotation = Vector3(0, 0, -wob * 0.45)
			her.position = _bike.position + Vector3(0, 0.35, -0.05)
			her.rotation.z = -wob * 0.45
			him.position = _bike.position + Vector3(0.8 if m.get("steady", false) else 1.6, 0, -0.3)
			_walk(him, 1.0)
			_pedal(her, z)
			_shot(_bike.position + Vector3(-1.8, 2.2, -3.6), _bike.position + Vector3(0.2, 1.0, 1.5))
		"ending", "done":
			var t := float(m.get("t", 0.0))
			_bike.position = PLAZA + Vector3(1.6, 0, 22.5)
			_bike.rotation = Vector3.ZERO
			her.position = PLAZA + Vector3(-0.35, 0, 22)
			him.position = PLAZA + Vector3(0.35, 0, 22)
			her.rotation.y = PI * 0.85
			him.rotation.y = -PI * 0.85
			her.rotation.z = 0.0
			_shot(PLAZA + Vector3(0, 1.5 + t * 0.35, 25.5 + t * 0.25), PLAZA + Vector3(0, 1.3, 22))
			_show_hearts(PLAZA + Vector3(0, 1.75, 22.3), minf(1.0, t / 3.0))
	if _cut:
		_cut = false
		cam.global_transform = _cam_goal
	else:
		cam.global_transform = cam.global_transform.interpolate_with(_cam_goal, 1.0 - exp(-3.0 * delta))
	if classroom:
		_clear_view()
	_animate_people(step, speaker, delta)
	if step in ["talk", "bike_intro", "ending", "done"]:
		Cine.converse(her, him, (him if speaker == "him" else her) if speaker != "" else null, _t)
	# Their voices in the talk: a babble per line (once), the speaker's mouth on its syllables.
	var text := _line_text(m) if speaker != "" else ""
	var key := "%d:%s" % [int(m.get("line", 0)), speaker]
	if speaker != "" and key != _said:
		_said = key
		Cine.say(speaker, text)
	for p: Node3D in [her, him]:
		Cine.animate_face(p, speaker != "" and p == (him if speaker == "him" else her), float(m.get("t", 0.0)), delta, text, speaker)


## The opening: from the far end of the school corridor, gliding past the windows (the class inside,
## her by the far window), slowing at the window across from her and looking in at her. `t` 0..8 s.
func _hallway_shot(t: float) -> void:
	var k := smoothstep(0.0, 8.0, t)
	var from := ROOM + Vector3(lerpf(-6.0, 4.2, k), 1.62 - k * 0.04, lerpf(10.3, 9.3, k))
	var at := ROOM + Vector3(lerpf(-2.0, 6.3, k), 1.0, lerpf(2.0, -0.1, k))
	_shot(from, at)


var _pen_angle := 0.0
var _last_speaker := ""
var _cut := false
var _faces := {}   # puppet -> {lids: Array[Node3D], mouth: Node3D, blink: float}


## Who says the current dialogue line ("him" / "her").
var _said := ""


func _line_text(m: Dictionary) -> String:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null:
		return ""
	var talk: Array = gs.mem_data.get("talk", [])
	var i := int(m.get("line", 0))
	return str(talk[i].get("text", "")) if i >= 0 and i < talk.size() else ""


func _speaker(m: Dictionary) -> String:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null:
		return ""
	var talk: Array = gs.mem_data.get("talk", [])
	var i := int(m.get("line", 0))
	return str(talk[i].get("speaker", "")) if i >= 0 and i < talk.size() else ""


## Point along a polyline for a 0..1 amount.
static func _along(pts: Array, amount: float) -> Vector3:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector3).distance_to(pts[i - 1])
	var d := clampf(amount, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var seg := (pts[i] as Vector3).distance_to(pts[i - 1])
		if d <= seg or i == pts.size() - 1:
			return (pts[i - 1] as Vector3).lerp(pts[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
		d -= seg
	return pts[pts.size() - 1]


func _face_each_other(delta: float) -> void:
	var k := 1.0 - exp(-6.0 * delta)
	her.rotation.y = lerp_angle(her.rotation.y, atan2(him.position.x - her.position.x, him.position.z - her.position.z), k)
	him.rotation.y = lerp_angle(him.rotation.y, atan2(her.position.x - him.position.x, her.position.z - him.position.z), k)


## Eyelids (for blinking) and an open mouth (for talking) on a puppet's head.
func _face(p: Node3D, look: String) -> void:
	var head := p.get_node("Torso/Head") as Node3D
	var skin: Color = CharacterBuilder.LOOKS[look].skin
	var lids: Array[Node3D] = []
	for ex in [-4, 2]:
		var lid := _quad(head, Vector3((ex + 1) * CV, 4.5 * CV, 6 * CV + 0.003), Vector3(2 * CV + 0.004, 3 * CV + 0.004, 0.004), skin.darkened(0.08))
		lid.visible = false
		lids.append(lid)
	var mouth := _quad(head, Vector3(0, 1.5 * CV, 6 * CV + 0.003), Vector3(2 * CV, 1.6 * CV, 0.004), Color("5a1f22"))
	mouth.visible = false
	_faces[p] = {"lids": lids, "mouth": mouth, "blink": randf_range(1.0, 3.0), "closed": 0.0}


func _quad(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


## Breathing, blinking, talking mouths, hand gestures on spoken lines, and the pen in her fingers.
func _animate_people(step: String, speaker: String, delta: float) -> void:
	for p: Node3D in [her, him]:
		var f: Dictionary = _faces.get(p, {})
		if f.is_empty():
			continue
		var torso := p.get_node("Torso") as Node3D
		torso.scale.y = 1.0 + sin(_t * 1.9 + (0.0 if p == her else 1.3)) * 0.012
		f.blink = float(f.blink) - delta
		if f.blink <= 0.0:
			f.closed = 0.13
			f.blink = randf_range(2.2, 4.5)
		f.closed = float(f.closed) - delta
		for lid: Node3D in f.lids:
			lid.visible = float(f.closed) > 0.0
		var talking := (speaker == "him" and p == him) or (speaker == "her" and p == her)
		(f.mouth as Node3D).visible = talking and _lip_open()
		var head := p.get_node("Torso/Head") as Node3D
		if talking:
			head.rotation.x = sin(_t * 2.2) * 0.035
			var arm := p.get_node("Torso/ArmL") as Node3D
			arm.rotation.x = lerpf(arm.rotation.x, -1.0 + sin(_t * 1.4) * 0.12, 0.1)
		elif step == "talk":
			head.rotation.x = lerpf(head.rotation.x, -0.05, 0.1)
			head.rotation.z = sin(_t * 0.9 + 0.5) * 0.06
			(p.get_node("Torso/ArmL") as Node3D).rotation.x = lerpf((p.get_node("Torso/ArmL") as Node3D).rotation.x, 0.0, 0.1)
	# Pen: her forearms rest on the desk, the pen spins on a tilted axis at her right fingertips, and
	# (until he talks to her) she watches it.
	_pen.visible = step in ["title", "classroom", "pen", "gaze", "approach"]
	if _pen.visible:
		var arm_r := her.get_node("Torso/ArmR") as Node3D
		var arm_l := her.get_node("Torso/ArmL") as Node3D
		arm_r.rotation = Vector3(-1.45, 0, 0.12)
		arm_l.rotation = Vector3(-1.5, 0, -0.1)
		(her.get_node("Torso/Head") as Node3D).rotation.x = 0.32 + sin(_t * 0.7) * 0.03
		var hand := arm_r.global_transform * Vector3(0, -8 * CV, 0.02)
		var axis := Vector3(0.25, 1.0, 0.15).normalized()
		_pen.global_position = hand + Vector3(0, 0.05, 0)
		_pen.global_basis = Basis(axis, _pen_angle) * Basis(Vector3.RIGHT, 0.1)


## Lip flaps: a few quick ones at the start of each spoken line, then still (no overacting).
func _lip_open() -> bool:
	var gs := get_tree().root.get_node_or_null("GameState")
	var t := float(gs.s.get("memory", {}).get("t", 0.0)) if gs else 0.0
	return t < 1.3 and fmod(t, 0.26) < 0.12


func _seat_pos(seat: Vector2i) -> Vector3:
	return ROOM + Vector3(COLS[seat.x], SIT_Y, ROWS[seat.y] + 0.03)


## Sit a puppet on a seat facing the chalkboard: legs forward, hips on the chair.
func _seat(p: Node3D, seat: Vector2i) -> void:
	p.position = _seat_pos(seat)
	if p.get_meta("seated", false) == false:
		p.rotation.y = PI
	p.set_meta("seated", true)
	(p.get_node("LegL") as Node3D).rotation.x = -1.45
	(p.get_node("LegR") as Node3D).rotation.x = -1.45


func _stand(p: Node3D) -> void:
	if p.get_meta("seated", false):
		p.set_meta("seated", false)
		p.position.y = 0.0
		(p.get_node("LegL") as Node3D).rotation.x = 0.0
		(p.get_node("LegR") as Node3D).rotation.x = 0.0


## Depth of field: focus at `dist` meters (near and far blur), or 0 for the usual soft far blur.
func _focus(dist: float) -> void:
	var at := cam.attributes as CameraAttributesPractical
	if dist <= 0.0:
		at.dof_blur_near_enabled = false
		at.dof_blur_far_distance = 9.0
		at.dof_blur_far_transition = 8.0
		at.dof_blur_amount = 0.08
	else:
		at.dof_blur_near_enabled = true
		at.dof_blur_near_distance = maxf(0.2, dist - 0.9)
		at.dof_blur_near_transition = 0.8
		at.dof_blur_far_distance = dist + 0.6
		at.dof_blur_far_transition = 1.5
		at.dof_blur_amount = 0.16


# ------------------------------------------------------------------ classmates

## A classmate between the lens and either of them steps out of the shot (hidden while in the way), so the
## camera never sits behind someone's head (user: "the camera is being blocked by classmates ... on their
## front multiple times before zooming through").
func _clear_view() -> void:
	var from := cam.global_position
	var heads := [her.global_position + Vector3(0, 0.95, 0), him.global_position + Vector3(0, 0.95, 0)]
	for c in _classmates:
		var n := c.node as Node3D
		var in_way := false
		for y in [0.55, 1.0]:   # body and head of a seated kid
			var p := n.global_position + Vector3(0, y, 0)
			if p.distance_to(from) < 0.7:
				in_way = true
			for h in heads:
				if Cine.blocks(p, from, h, 0.45):
					in_way = true
		n.visible = not in_way

var _classmates: Array = []   # {node, kind: "write" | "chat" | "eat" | "sit", phase}


## Classmates fill most seats (a few left empty so he can see her through the gaps); a few stand
## and chat, one eats merienda, the rest write or look around.
func _build_classmates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20140601
	var empty := [HER_SEAT, HIM_SEAT, SIDE_SEAT, Vector2i(4, 2), Vector2i(3, 1), Vector2i(1, 3)]
	for c in COLS.size():
		for r in ROWS.size():
			if Vector2i(c, r) in empty:
				continue
			var p := _classmate(rng)
			_seat(p, Vector2i(c, r))
			_classmates.append({"node": p, "kind": "write" if rng.randf() < 0.55 else "sit", "phase": rng.randf() * TAU})
	# Two friends chatting in the front aisle, one eating by the board, one at the chalkboard.
	var stand := [[Vector3(-5.4, 0, 1.0), 0.9, "chat"], [Vector3(-4.7, 0, 0.75), -2.2, "chat"],
		[Vector3(-2.6, 0, -4.3), 0.3, "eat"], [Vector3(2.5, 0, -5.35), PI, "write"]]
	for st in stand:
		var p := _classmate(rng)
		p.position = ROOM + st[0]
		p.rotation.y = st[1]
		_classmates.append({"node": p, "kind": st[2], "phase": rng.randf() * TAU})
		if st[2] == "eat":
			var bread := Catalog.build_model("pandesal")
			bread.scale = Vector3.ONE * 0.8
			(p.get_node("Torso/ArmR") as Node3D).add_child(bread)
			bread.position = Vector3(0, -0.5, 0.06)


func _classmate(rng: RandomNumberGenerator) -> Node3D:
	var look := CharacterBuilder.random_look(rng.randi())
	look.no_gun = true
	var p := CharacterBuilder.build_look(look)
	p.scale = Vector3.ONE * KID_SCALE * rng.randf_range(0.92, 1.02)
	add_child(p)
	return p


func _animate_classmates(delta: float) -> void:
	for c in _classmates:
		var p: Node3D = c.node
		var ph: float = c.phase + _t
		var head := p.get_node("Torso/Head") as Node3D
		var arm_r := p.get_node("Torso/ArmR") as Node3D
		var arm_l := p.get_node("Torso/ArmL") as Node3D
		match c.kind:
			"write":
				arm_r.rotation.x = -1.35 + sin(ph * 6.0) * 0.05
				arm_r.rotation.z = sin(ph * 3.0) * 0.06
				arm_l.rotation.x = -1.45
				head.rotation.x = 0.28
			"sit":
				head.rotation.y = sin(ph * 0.4) * 0.5
				arm_r.rotation.x = -1.4
				arm_l.rotation.x = -1.4
			"chat":
				head.rotation.x = sin(ph * 2.0) * 0.05
				arm_l.rotation.x = -0.5 + sin(ph * 1.6) * 0.35
				arm_r.rotation.x = -0.2 + sin(ph * 1.1) * 0.15
			"eat":
				var bite := maxf(0.0, sin(ph * 0.9))
				arm_r.rotation.x = -0.4 - bite * 1.9
				head.rotation.x = -bite * 0.1


## A soft pink heart drawn into a small texture (the game font has no heart glyph).
static func _heart_texture() -> ImageTexture:
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for x in n:
		for y in n:
			var u := (float(x) + 0.5) / n * 2.6 - 1.3
			var v := 1.2 - (float(y) + 0.5) / n * 2.6
			var f := pow(u * u + v * v - 1.0, 3.0) - u * u * v * v * v
			var c := Color("ff5c93").lerp(Color("ffd1e0"), clampf(v * 0.5, 0.0, 0.45))
			# Outside the heart: the same pink at zero alpha (not black), so filtering and the depth-of-field
			# blur never pull a dark fringe into the edge (it showed as a dark blob).
			img.set_pixel(x, y, c if f <= 0.0 else Color(c, 0.0))
	return ImageTexture.create_from_image(img)


func _shot(from: Vector3, at: Vector3) -> void:
	_cam_goal = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)


func _show_hearts(at: Vector3, amount: float) -> void:
	var n := int(round(amount * _hearts.size()))
	for i in n:
		var h := _hearts[i]
		h.visible = true
		var ph := _t * 0.8 + i * 0.7
		h.global_position = at + Vector3(sin(ph * 2.0 + i) * 0.55, fmod(ph, 1.6) * 0.6, cos(ph + i) * 0.3)
		h.modulate.a = 1.0 - fmod(ph, 1.6) / 1.6


func _walk(p: Node3D, amt: float) -> void:
	var s := sin(_t * 9.0) * 0.6 * amt
	(p.get_node("LegL") as Node3D).rotation.x = s
	(p.get_node("LegR") as Node3D).rotation.x = -s
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -s * 0.8
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = s * 0.8 if p != her or not _pen.visible else -0.9


func _pedal(p: Node3D, z: float) -> void:
	(p.get_node("LegL") as Node3D).rotation.x = -1.2 + sin(z * 3.0) * 0.5
	(p.get_node("LegR") as Node3D).rotation.x = -1.2 - sin(z * 3.0) * 0.5
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -1.2
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = -1.2


# ------------------------------------------------------------------ building

func _puppet(look: String) -> Node3D:
	var m := CharacterBuilder.build_look(CharacterBuilder.her_memory_look()) if look == "her" else CharacterBuilder.build(look)
	m.scale = Vector3.ONE * KID_SCALE  # younger selves: a bit smaller than in the store
	var gun := m.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	add_child(m)
	Cine.add_face(m, CharacterBuilder.LOOKS[look].skin)   # blinking eyes, a mouth that moves with the words
	if look == "her":
		m.set_meta("long_hair", true)
	return m


func _vox(m: VoxelMesher, origin: Vector3) -> void:
	for mesh in m.build_chunks(V, 64):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = origin
		add_child(mi)


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), c)


func _build_classroom() -> void:
	var m := VoxelMesher.new()
	var wall := Color("d9e7c8")       # pale green classroom wall
	var trim := Color("b9c9a6")
	# A big, airy room: floor x -40..36, z -24..32 voxels (about 19 x 14 m), walls 4 m high.
	for x in range(-40, 37):
		for z in range(-24, 33):
			m.add(Vector3i(x, -1, z), Color("cfc8b8") if posmod(x / 2 + z / 2, 2) == 0 else Color("e6e0d2"))
	for y in range(0, 16):
		var c := trim if y < 4 else wall
		for x in range(-40, 37):
			m.add(Vector3i(x, y, -24), c)
			var door := x >= -36 and x <= -31 and y < 10
			# Hallway windows: open, with jalousie slats, so the corridor sees into the room.
			var hall_win := x > -28 and y >= 5 and y <= 11 and posmod(x, 10) >= 2 and posmod(x, 10) <= 8
			if hall_win and y == 8:   # one rail across the open window
				m.add(Vector3i(x, y, 32), Color("e9f0f5"))
			elif not door and not hall_win:
				m.add(Vector3i(x, y, 32), c)
		for z in range(-24, 33):
			m.add(Vector3i(-40, y, z), c)
			# Window wall (+x): tall openings with jalousie slats
			var opening := y >= 4 and y <= 12 and posmod(z, 9) >= 2 and posmod(z, 9) <= 7
			if not opening:
				m.add(Vector3i(36, y, z), c)
			elif posmod(y, 2) == 0:
				m.add(Vector3i(36, y, z), Color("e9f0f5"))
	# chalkboard on the front wall, teacher's table before it
	_fill(m, Vector3i(-18, 4, -23), Vector3i(14, 11, -23), Color("2f5d43"))
	_fill(m, Vector3i(-19, 3, -23), Vector3i(15, 3, -22), Color("8a5a3a"))
	_fill(m, Vector3i(-6, 0, -19), Vector3i(4, 3, -17), Color("7a5134"))
	# wall fans
	_fill(m, Vector3i(-39, 11, 0), Vector3i(-39, 13, 2), Color("f4f4f4"))
	_fill(m, Vector3i(-39, 11, 18), Vector3i(-39, 13, 20), Color("f4f4f4"))
	_vox(m, ROOM)
	# Classic Philippine classroom armchairs: varnished orange-brown wood, writing tablet on the right arm,
	# metal legs. One per seat, plus the spare chair pulled up beside her.
	var chairs := VoxelMesher.new()
	for c in COLS.size():
		for r in ROWS.size():
			_armchair(chairs, _seat_pos(Vector2i(c, r)) - ROOM)
	_armchair(chairs, TALK_SPOT - ROOM)
	for mesh in chairs.build_chunks(CV, 4096):
		var cmi := MeshInstance3D.new()
		cmi.mesh = mesh
		cmi.position = ROOM
		add_child(cmi)
	_build_hallway()
	# Outside: the school yard under the windows, the street beyond with cars and jeepneys, trees,
	# houses and buildings to the horizon, clouds drifting over (the plaza street is kept clear).
	add_child(CineScenery.make(ROOM, {"ground": Color("86b25e"), "road": {"axis": "z", "at": 21.0, "len": 220.0},
		"cars": 9, "trees": 34, "blocks": 18, "clouds": 10, "radius": 60.0, "seed": 1107,
		"clear": [Rect2(-11.0, -7.0, 22.0, 19.5), Rect2(-13.0, 34.0, 26.0, 36.0)]}))
	var yard := VoxelMesher.new()   # a flagpole and a low fence along the yard
	_fill(yard, Vector3i(60, 0, 0), Vector3i(60, 36, 0), Color("dcdcdc"))
	_fill(yard, Vector3i(61, 30, 0), Vector3i(68, 35, 0), Color("3a5fc8"))
	_fill(yard, Vector3i(61, 30, 0), Vector3i(68, 32, 0), Color("d23a3a"))
	for z in range(-40, 60, 2):
		_fill(yard, Vector3i(68, 0, z), Vector3i(68, 4, z), Color("2f5d43"))
	_fill(yard, Vector3i(68, 4, -40), Vector3i(68, 4, 59), Color("2f5d43"))
	_vox(yard, ROOM)
	var sun := OmniLight3D.new()
	sun.position = ROOM + Vector3(6.0, 3.0, 1.0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 2.2
	sun.omni_range = 16.0
	sun.shadow_enabled = true
	add_child(sun)
	var board := Label3D.new()
	board.text = "Group Project:\nSong Cover Video"
	board.font_size = 48
	board.modulate = Color("f4f4f4")
	board.position = ROOM + Vector3(-1.0, 2.0, -5.7)
	add_child(board)


## The open-air school corridor outside the door wall (+Z): tiled floor, a waist-high balustrade with
## posts open to the yard, a roof overhang, a bulletin board and a water fountain. The opening shot
## glides along it and looks in through the windows.
func _build_hallway() -> void:
	var m := VoxelMesher.new()
	for x in range(-48, 45):
		for z in range(33, 46):
			m.add(Vector3i(x, -1, z), Color("c9b48f") if posmod(x + z, 2) == 0 else Color("d8c6a2"))
	for x in range(-48, 45):
		_fill(m, Vector3i(x, 0, 45), Vector3i(x, 3, 45), Color("e8e2d2"))      # balustrade
		m.add(Vector3i(x, 4, 45), Color("b9a98a"))
		_fill(m, Vector3i(x, 16, 32), Vector3i(x, 16, 47), Color("cfc6b4"))    # roof overhang
	for x in range(-48, 45, 12):
		_fill(m, Vector3i(x, 0, 45), Vector3i(x + 1, 15, 46), Color("e0d8c6"))  # posts
	_fill(m, Vector3i(-22, 5, 33), Vector3i(-29, 10, 33), Color("b5793e"))     # bulletin board
	_fill(m, Vector3i(-21, 6, 34), Vector3i(-26, 9, 34), Color("f4efe2"))
	_fill(m, Vector3i(-27, 8, 34), Vector3i(-28, 9, 34), Color("f2b8c8"))
	_fill(m, Vector3i(30, 0, 33), Vector3i(32, 4, 34), Color("9aa7b4"))        # water fountain
	_vox(m, ROOM)


## One armchair centered at `at` (room meters, floor level), facing the chalkboard (-Z); the sitter's
## right is +X. Built in 1/16 m voxels.
func _armchair(m: VoxelMesher, at: Vector3) -> void:
	var o := Vector3i(int(round(at.x / CV)), 0, int(round(at.z / CV)))
	var wood := Color("c8743a")
	var wood_dark := Color("a85c2c")
	var metal := Color("3a3f4b")
	# Legs (metal), seat at about 0.44 m.
	for lx in [-3, 3]:
		for lz in [-3, 3]:
			_fill(m, o + Vector3i(lx, 0, lz), o + Vector3i(lx, 6, lz), metal)
	_fill(m, o + Vector3i(-3, 2, -3), o + Vector3i(3, 2, -3), metal)    # foot bar
	_fill(m, o + Vector3i(-4, 7, -4), o + Vector3i(3, 7, 4), wood)        # seat
	# Backrest: two slats between posts.
	_fill(m, o + Vector3i(-4, 8, 4), o + Vector3i(-4, 14, 4), wood_dark)
	_fill(m, o + Vector3i(3, 8, 4), o + Vector3i(3, 14, 4), wood_dark)
	_fill(m, o + Vector3i(-4, 10, 4), o + Vector3i(3, 11, 4), wood)
	_fill(m, o + Vector3i(-4, 13, 4), o + Vector3i(3, 14, 4), wood)
	# Writing tablet on the right arm: post at the back, wide board reaching forward at about 0.7 m.
	_fill(m, o + Vector3i(4, 7, 2), o + Vector3i(4, 10, 2), metal)
	_fill(m, o + Vector3i(4, 7, -3), o + Vector3i(4, 10, -3), metal)
	_fill(m, o + Vector3i(1, 11, -8), o + Vector3i(6, 11, 3), wood)
	_fill(m, o + Vector3i(1, 11, -8), o + Vector3i(6, 11, -8), wood_dark)


func _build_plaza() -> void:
	# A Filipino neighborhood street (where he taught her to ride): asphalt road with a dashed line,
	# curbs and sidewalks, rows of painted concrete houses with iron gates and tin roofs, electric posts
	# with sagging wires, potted plants and a few parked things.
	var m := VoxelMesher.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20151107
	for x in range(-44, 45):
		for z in range(-16, 112):
			var ax := absi(x)
			var c: Color
			if ax <= 10:
				c = Color("4a4d55") if (x + z) % 7 != 0 else Color("50535b")       # asphalt
				if x == 0 and posmod(z, 8) < 4:
					c = Color("e9e2c8")                                                 # dashed line
			elif ax <= 11:
				c = Color("d9d4c6")                                                     # curb
			elif ax <= 15:
				c = Color("bdb6a6") if posmod(x + z, 2) == 0 else Color("c6bfae")      # sidewalk
			else:
				c = Color("a99f8c")                                                     # yard concrete
			m.add(Vector3i(x, -1, z), c)
	for side in [-1, 1]:
		_fill(m, Vector3i(11 * side, 0, -16), Vector3i(11 * side, 0, 111), Color("e6e1d2"))  # curb lip
	var walls := [Color("f1d7a8"), Color("cfe3d6"), Color("f3c7c0"), Color("d8e2ef"), Color("f4e9c9"), Color("e2d0ee")]
	var roofs := [Color("b5452f"), Color("2f6f8f"), Color("4f7f45"), Color("8a5a3a")]
	for side in [-1, 1]:
		var z := -12
		while z < 104:
			var w := rng.randi_range(18, 26)
			var d := rng.randi_range(18, 24)
			var h := rng.randi_range(12, 18)
			var x0 := 17 if side > 0 else -17 - d
			var x1 := x0 + d
			var wall: Color = walls[rng.randi() % walls.size()]
			var roof: Color = roofs[rng.randi() % roofs.size()]
			_fill(m, Vector3i(x0, 0, z), Vector3i(x1, h, z + w), wall)
			_fill(m, Vector3i(x0, 0, z), Vector3i(x1, 1, z + w), wall.darkened(0.18))       # base trim
			# Sloped tin roof (ridge along z), slightly overhanging, with ribs.
			for i in range(0, d / 2 + 2):
				var y := h + 1 + i / 2
				var c2: Color = roof if i % 3 else roof.darkened(0.15)
				_fill(m, Vector3i(x0 - 1 + i, y, z - 1), Vector3i(x0 - 1 + i, y, z + w + 1), c2)
				_fill(m, Vector3i(x1 + 1 - i, y, z - 1), Vector3i(x1 + 1 - i, y, z + w + 1), c2)
			# Street-facing wall: door and windows with grilles.
			var face := x0 if side > 0 else x1
			var out := -1 if side > 0 else 1
			var dz := z + 4
			_fill(m, Vector3i(face + out, 0, dz), Vector3i(face + out, 8, dz + 4), Color("7a5134"))  # door
			for wz in [z + 11, z + w - 6]:
				if wz + 4 < z + w:
					_fill(m, Vector3i(face + out, 4, wz), Vector3i(face + out, 9, wz + 4), Color("2b3a55"))   # window
					for gz in range(wz, wz + 5, 2):
						_fill(m, Vector3i(face + out * 2, 4, gz), Vector3i(face + out * 2, 9, gz), Color("2a2a2e"))  # grille
			# Low fence with an iron gate on the sidewalk side.
			var fx := 16 if side > 0 else -16
			for fz in range(z, z + w + 1):
				var gate := fz >= dz - 1 and fz <= dz + 5
				if gate:
					if posmod(fz, 2) == 0:
						_fill(m, Vector3i(fx, 0, fz), Vector3i(fx, 5, fz), Color("2a2a2e"))
				else:
					_fill(m, Vector3i(fx, 0, fz), Vector3i(fx, 3, fz), wall.darkened(0.1))
			# Potted plants by the fence.
			if rng.randf() < 0.7:
				var pz := z + w - 3
				_fill(m, Vector3i(fx + out * -1, 0, pz), Vector3i(fx + out * -1, 1, pz + 1), Color("b5562f"))
				_fill(m, Vector3i(fx + out * -1, 2, pz), Vector3i(fx + out * -1, 3, pz + 1), Color("4f8c3a"))
			z += w + rng.randi_range(3, 6)
	# Electric posts with wires sagging across the street.
	for z in range(4, 104, 24):
		for side in [-1, 1]:
			_fill(m, Vector3i(13 * side, 0, z), Vector3i(13 * side, 26, z), Color("9a958c"))
			_fill(m, Vector3i(13 * side - 1, 24, z), Vector3i(13 * side + 1, 24, z), Color("5a564f"))
		for x in range(-13, 14):
			var sag := int(round(2.0 * (1.0 - pow(x / 13.0, 2.0))))
			m.add(Vector3i(x, 23 - sag, z), Color("1d1c20"))
	# A parked tricycle-ish cart and a basketball ring on one side.
	_fill(m, Vector3i(-14, 0, 58), Vector3i(-13, 12, 58), Color("6a6a70"))
	_fill(m, Vector3i(-13, 12, 57), Vector3i(-10, 15, 57), Color("f4f4f4"))
	_fill(m, Vector3i(-10, 12, 56), Vector3i(-9, 12, 58), Color("d8352f"))
	_vox(m, PLAZA)
	var sign := Label3D.new()
	sign.text = "Purok 4"
	sign.font_size = 56
	sign.modulate = Color("ffd166")
	sign.outline_size = 10
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = PLAZA + Vector3(-3.4, 2.4, 7)
	add_child(sign)


func _bike_model() -> Node3D:
	# A small red bike in 6.25 cm voxels: wheels along z (rubber tires, grey rims, hubs and spokes), a
	# diamond frame, fork, saddle, handlebar with grips, a chainring and pedals.
	var root := Node3D.new()
	var m := VoxelMesher.new()
	# Grey (user 2026-11-27: "the bike in the memory chapter scene is grey then in game bikes is different": the
	# memory's bike grey; the bikes in the game are hers pink and his blue, VehicleModels). The frame two voxels
	# thick so it still reads against the rims.
	var red := Color("6b7079")
	var tire := Color("1f1f24")
	var rim := Color("d9dde4")
	var r := 6
	for wz in [-9, 9]:
		for a in 64:
			var ang := TAU * a / 64.0
			for rr in [float(r), r - 0.7]:
				var y := int(round(r + sin(ang) * rr))
				var z := int(round(wz + cos(ang) * rr))
				m.add(Vector3i(0, y, z), tire)
				m.add(Vector3i(1, y, z), tire)
			m.add(Vector3i(0, int(round(r + sin(ang) * (r - 1.6))), int(round(wz + cos(ang) * (r - 1.6)))), rim)
		for k in 6:  # spokes
			var ang2 := TAU * k / 6.0
			for t in range(1, r - 1):
				m.add(Vector3i(0, int(round(r + sin(ang2) * t)), int(round(wz + cos(ang2) * t))), rim.darkened(0.15))
		m.add(Vector3i(0, r, wz), Color("5a5f6b"))
		m.add(Vector3i(1, r, wz), Color("5a5f6b"))
	for x in [0, 1]:
		_line(m, Vector3i(x, r, -9), Vector3i(x, r + 1, 0), red)         # chain stay
		_line(m, Vector3i(x, r + 1, 0), Vector3i(x, 14, -3), red)        # seat tube
		_line(m, Vector3i(x, 14, -3), Vector3i(x, 15, 6), red)           # top tube
		_line(m, Vector3i(x, 15, -3), Vector3i(x, 16, 6), red)           # (thick)
		_line(m, Vector3i(x, r + 1, 0), Vector3i(x, 14, 6), red)         # down tube
		_line(m, Vector3i(x, r, -9), Vector3i(x, 14, -3), red)           # seat stay
		_line(m, Vector3i(x, r, 9), Vector3i(x, 17, 6), red)             # fork and stem
	for wz in [-9, 9]:   # red fenders over the top of each wheel
		for a in range(4, 13):
			var ang := PI * a / 16.0
			m.add(Vector3i(0, int(round(r + sin(ang) * (r + 1))), int(round(wz + cos(ang) * (r + 1)))), red)
			m.add(Vector3i(1, int(round(r + sin(ang) * (r + 1))), int(round(wz + cos(ang) * (r + 1)))), red)
	_fill(m, Vector3i(2, r, -4), Vector3i(2, r + 2, 2), red)   # chain guard
	_fill(m, Vector3i(-1, 16, -5), Vector3i(1, 16, -2), Color("2b2b30"))  # saddle
	_fill(m, Vector3i(0, 15, -4), Vector3i(0, 15, -3), Color("2b2b30"))
	_fill(m, Vector3i(-4, 18, 6), Vector3i(4, 18, 6), Color("3a3f4b"))    # handlebar
	_fill(m, Vector3i(-5, 18, 6), Vector3i(-4, 18, 6), Color("e9e2c8"))   # grips
	_fill(m, Vector3i(4, 18, 6), Vector3i(5, 18, 6), Color("e9e2c8"))
	for a in 16:  # chainring
		var ang3 := TAU * a / 16.0
		m.add(Vector3i(1, int(round(r + 1 + sin(ang3) * 2)), int(round(cos(ang3) * 2))), Color("6b707b"))
	_fill(m, Vector3i(-2, r + 1, 0), Vector3i(2, r + 1, 0), Color("6b707b"))  # crank
	_fill(m, Vector3i(-3, r + 1, -1), Vector3i(-2, r + 1, 1), Color("2b2b30"))  # pedals
	_fill(m, Vector3i(2, r + 1, -1), Vector3i(3, r + 1, 1), Color("2b2b30"))
	for mesh in m.build_chunks(0.0625, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root


## A straight 1-voxel line between two voxel points.
static func _line(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	var n := maxi(maxi(absi(b.x - a.x), absi(b.y - a.y)), absi(b.z - a.z))
	for i in n + 1:
		var t := float(i) / maxf(1.0, float(n))
		m.add(Vector3i(int(round(lerpf(a.x, b.x, t))), int(round(lerpf(a.y, b.y, t))), int(round(lerpf(a.z, b.z, t)))), c)
