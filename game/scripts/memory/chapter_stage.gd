class_name ChapterStage
extends Node3D
## The places of memory chapters 2 and up, and the puppets acting in them. ChapterRules runs the beats
## (s.memory); every peer calls pose() each frame and this stage shows the beat's set, places the two of
## them, animates them and moves the camera. Built from chunky boxes the first time a chapter starts.
##
## Chapter 2 sets: online_class (two bedrooms side by side, laptops), classroom (first face-to-face
## class), school_gate (Electrum College gate under a footbridge, Ate's blue scooter), sidewalk_sunset
## (the walk home past an acacia and street stalls), alley_gate (the shortcut into the village at dusk).

const BASE := Vector3(600, 0, 0)
## Sets under a roof: no establishing crane there (it would go through the ceiling).
const INDOORS := ["online_class", "classroom", "classroom_rain", "her_home", "her_home_movie", "her_home_evening", "cinema", "mall"]
## Places that are built (each gets its own spot far from the town).
const PLACES := ["online_class", "classroom", "school_gate", "sidewalk_sunset", "alley_gate", "film_court", "house_gate",
	"her_home", "cinema", "mall", "food_court", "capsule_garden", "noche_buena"]
## Every set name a chapter script may use; some reuse a place in another mood (GEOM).
const SETS := ["online_class", "classroom", "school_gate", "sidewalk_sunset", "alley_gate",
	"classroom_rain", "school_gate_rain", "film_court", "house_gate",
	"her_home", "her_home_movie", "her_home_evening", "cinema", "mall", "food_court", "capsule_garden", "noche_buena",
	"simbang_gabi"]
const GEOM := {"simbang_gabi": "noche_buena", "classroom_rain": "classroom", "school_gate_rain": "school_gate", "her_home_movie": "her_home",
	"her_home_evening": "her_home"}
## Sets that reuse a place but have their own light (the rest light like their place).
const OWN_LIGHT := ["her_home_movie", "her_home_evening", "simbang_gabi"]
const NARRATE_SEC := 4.0
const AGE_SCALE := 0.95
const WALK_FROM := -12.0
const WALK_TO := 16.0

var cam: Camera3D
var her: Node3D
var him: Node3D
var _ate: Node3D
var _friends: Array[Node3D] = []
var _scooter: Node3D
var _sets := {}           # name -> Node3D
var _windows: Array[StandardMaterial3D] = []
var _fireflies: Array[Node3D] = []
var _env: Environment
var _sun: DirectionalLight3D
var _built := false
var _t := 0.0
var _set := ""
var _set_t := 0.0
var _set_beat := 0        # the first beat played in the current set
var _walked := 0.0        # how far along the sidewalk they are (0..1), kept after the walk beat
var _sky := 0.0           # online class window: 0 morning .. 1 night
var _cam_goal := Transform3D()
var _cut := true
var _mats := {}
var _crew: Array[Node3D] = []   # cameraman, two actors (chapter 3); diners (chapter 4)
var _dogs: Array[Node3D] = []   # Queenchie, Queenie (chapter 4)
var _phone2: MeshInstance3D
var _home_lamp: OmniLight3D
var _screen_light: OmniLight3D
var _cat: Node3D
var _chick: Node3D
var _polaroids: Array[Node3D] = []
var _umbrella: Node3D
var _phone: MeshInstance3D
var _rain: GPUParticles3D
var _walk_off := 0.0
var _grey := 0.0
var _base := {"bg": Color.WHITE, "amb": Color.WHITE, "sun": Color.WHITE, "energy": 1.0, "amb_e": 0.5}


func _ready() -> void:
	name = "ChapterStage"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func activate(on: bool) -> void:
	if on:
		_ensure_built()
	elif not _built:
		return
	visible = on
	_sun.visible = on
	if on:
		_cut = true
		_set = ""
		_walked = 0.0
		_sky = 0.0   # (World._sync_camera puts the view on `cam`)


static func origin(set_name: String) -> Vector3:
	return BASE + Vector3(PLACES.find(GEOM.get(set_name, set_name)) * 90.0, 0, 0)


# ------------------------------------------------------------------ posing

func pose(m: Dictionary, data: Dictionary, delta: float) -> void:
	_ensure_built()
	_t += delta
	var b := ChapterRules.beat(data, m)
	if b.is_empty():
		return
	var set_name: String = b.get("set", "online_class")
	if set_name != _set:
		_set = set_name
		_set_t = 0.0
		_set_beat = int(m.get("beat", 0))
		_cut = true
		cam.fov = 45.0
		for k in _sets:
			(_sets[k] as Node3D).visible = k == GEOM.get(set_name, set_name)
		_light_for(set_name)
		_walk_off = 0.0
	_set_t += delta
	var kind: String = b.get("kind", "narrate")
	var cur := ChapterRules.current_line(data, m)
	var speaker: String = cur.get("speaker", "")
	_line_text = str(cur.get("text", ""))
	for p: Node3D in [her, him, _ate]:
		_reset_limbs(p)
	_ate.visible = false
	for f in _friends:
		f.visible = false
	_scooter.visible = false
	for ff in _fireflies:
		ff.visible = false
	for c in _crew:
		_reset_limbs(c)
		c.visible = false
	for d in _dogs:
		d.visible = false
	_cat.visible = false
	_chick.visible = false
	_phone2.visible = false
	_umbrella.visible = false
	_phone.visible = false
	for hat in _hats:
		hat.visible = false
	_apply_weather(str(b.get("weather", "clear")), m, b, delta)
	var o := origin(set_name)
	match set_name:
		"online_class":
			_pose_online(o, kind, m, speaker)
		"classroom":
			_pose_classroom(o, kind, m)
		"school_gate":
			_pose_gate(o, kind, m, b)
		"sidewalk_sunset":
			_pose_sidewalk(o, kind, m, speaker)
		"alley_gate":
			_pose_alley(o, kind, m, speaker)
		"classroom_rain":
			_pose_classroom_rain(o, kind, m)
		"school_gate_rain":
			_pose_gate_rain(o)
		"film_court":
			_pose_court(o, kind, m, b, delta)
		"house_gate":
			_pose_house(o, kind, m, speaker)
		"her_home", "her_home_movie", "her_home_evening":
			_pose_home(o, set_name, kind, m, speaker)
		"cinema":
			_pose_cinema(o, kind, m)
		"mall":
			_pose_mall(o, kind, m, speaker)
		"food_court":
			_pose_food(o, kind, m, speaker)
		"capsule_garden":
			_pose_garden(o, kind, m, speaker)
		"noche_buena", "simbang_gabi":
			_pose_noche(o, b, m, delta)
	_pose_prop(o, str(b.get("prop", "")), m)
	Cine.keep_apart(her, him)
	_converse(m, b, kind, speaker, delta)
	if GEOM.get(set_name, set_name) == "noche_buena" and kind != "dialogue":
		_face_the_camera(str(b.get("shot", "")))
	# Film grammar over the set's shot: establishing crane outdoors (a wider lens indoors), slow push-ins
	# through narration, and a closing crane on the chapter's last beat.
	var outdoors: bool = not (GEOM.get(set_name, set_name) in INDOORS)
	var close_sec := 0.0
	# The closing crane spans the last beat, except Noche Buena's: it tilts up to the fireworks by itself.
	if int(m.get("beat", 0)) >= (data.get("beats", []) as Array).size() - 1 and str(b.get("shot", "")) != "promise":
		close_sec = float(b.get("sec", NARRATE_SEC)) * maxf(1.0, (b.get("lines", []) as Array).size())
	_cam_goal = Cine.grammar(_cam_goal, _set_t, float(m.get("t", 0.0)), kind, outdoors, close_sec)
	if not outdoors and kind != "dialogue" and _set_t < Cine.EST_SEC:
		cam.fov = Cine.establish_fov(45.0, _set_t)
	if _cut:
		_cut = false
		cam.global_transform = _cam_goal
	else:
		cam.global_transform = cam.global_transform.interpolate_with(_cam_goal, 1.0 - exp(-2.5 * delta))


var _last_speaker := ""
var _said := ""          # the last line given a voice (beat:line:speaker)
var _line_text := ""     # the line on screen now


## The two of them talking: heads (necks) turn to each other, faces blink and mouths move with the words;
## on dialogue lines the camera takes over-the-shoulder and clean single shots on the speaker, never
## through the listener's head (Cine). Online class: they are in different rooms, so the set's shot stays.
func _converse(m: Dictionary, b: Dictionary, kind: String, speaker: String, delta: float) -> void:
	var spk: Node3D = null
	if speaker in ["her", "him"]:
		spk = her if speaker == "her" else him
	var line_t := float(m.get("t", 0.0)) if kind == "dialogue" else fmod(float(m.get("t", 0.0)), float(b.get("sec", NARRATE_SEC)))
	if GEOM.get(_set, _set) != "online_class":
		Cine.converse(her, him, spk, _t)
	# Their voices: a babble per spoken line (once), the speaker's mouth on its syllables.
	var text := str(_line_text) if spk else ""
	var key := "%d:%d:%s" % [int(m.get("beat", 0)), int(m.get("line", 0)), speaker]
	if spk and kind == "dialogue" and key != _said:
		_said = key
		Cine.say(speaker, text)
	for p: Node3D in [her, him]:
		Cine.animate_face(p, p == spk, line_t, delta, text if kind == "dialogue" else "", speaker)
	if spk == null or kind != "dialogue" or not (her.visible and him.visible) or GEOM.get(_set, _set) == "online_class":
		_last_speaker = ""
		return
	var other := him if spk == her else her
	if Cine.head_point(spk).distance_to(Cine.head_point(other)) > 3.5:
		return
	if speaker != _last_speaker:
		_last_speaker = speaker
		_cut = true
	# The set's own planned shot for this beat (set just before) marks the open side: the camera stays there.
	var sh: Array = Cine.dialogue_shot(spk, other, int(m.get("line", 0)), line_t, _cam_goal.origin, 2.2)
	cam.fov = lerpf(cam.fov, 40.0, 0.2)
	_shot(sh[0], sh[1])


func _pose_online(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	# He sits in the blue room (left), she in the pink one (right), each behind a laptop, typing.
	_sit(him, o + Vector3(-3.0, 0, -1.35), 0.0)
	_sit(her, o + Vector3(3.0, 0, -1.35), 0.0)
	for p: Node3D in [him, her]:
		var talking := speaker != "" and p == (her if speaker == "her" else him)
		var tap := sin(_t * (14.0 if not talking else 4.0) + (0.0 if p == him else 1.7)) * 0.08
		(p.get_node("Torso/ArmL") as Node3D).rotation.x = -1.25 + tap
		(p.get_node("Torso/ArmR") as Node3D).rotation.x = -1.25 - tap
		(p.get_node("Torso/Head") as Node3D).rotation.x = 0.18
	# Morning turns into night while they keep chatting (the hold beat), and stays night after.
	if kind == "hold":
		_sky = maxf(_sky, float(m.get("meter", 0.0)))
	elif int(m.get("beat", 0)) > 2:
		_sky = 1.0
	var day := Color("9fd0f0")
	var dusk := Color("f29a6b")
	var night := Color("1c2550")
	var c := day.lerp(dusk, _sky * 2.0) if _sky < 0.5 else dusk.lerp(night, (_sky - 0.5) * 2.0)
	for w in _windows:
		w.albedo_color = c
		w.emission = c
	var push := minf(1.0, _set_t / 14.0)
	_shot(o + Vector3(0, 2.7 - push * 0.4, 7.8 - push * 1.6), o + Vector3(0, 0.9, -1.2))


func _pose_classroom(o: Vector3, kind: String, m: Dictionary) -> void:
	# She laughs with two friends by the window; he sits two rows back, turned to watch her.
	_stand_at(her, o + Vector3(-3.4, 0, 0.4), PI * 0.35)
	var laugh := absf(sin(_t * 5.0)) * 0.05
	her.position.y = laugh
	(her.get_node("Torso/Head") as Node3D).rotation.x = -0.15 - laugh * 2.0
	var spots := [Vector3(-2.6, 0, 1.2), Vector3(-2.5, 0, -0.3)]
	for i in _friends.size():
		var f := _friends[i]
		f.visible = true
		_stand_at(f, o + spots[i], -PI * 0.6 + i * 0.9)
		f.position.y = absf(sin(_t * 5.0 + 1.0 + i)) * 0.04
		(f.get_node("Torso/ArmR") as Node3D).rotation.x = -0.6 + sin(_t * 3.0 + i) * 0.2
	_sit(him, o + Vector3(2.0, 0, 1.6), PI)
	(him.get_node("Torso/Head") as Node3D).rotation.y = -0.9
	(him.get_node("Torso/ArmR") as Node3D).rotation.x = -1.3
	var zoom := float(m.get("meter", 0.0)) if kind == "hold" else 0.0
	if kind == "hold":
		cam.fov = lerpf(cam.fov, 45.0 - zoom * 18.0, 0.1)
		_shot(o + Vector3(3.0, 1.55, 3.4), o + Vector3(-3.3, 1.05, 0.5))
	else:
		cam.fov = lerpf(cam.fov, 45.0, 0.1)
		_shot(o + Vector3(1.0 + _set_t * 0.05, 3.4, 6.8), o + Vector3(-0.6, 0.8, 0.0))


func _pose_gate(o: Vector3, kind: String, m: Dictionary, b: Dictionary) -> void:
	# Ate waits on her blue scooter by the gate; on the timed beat they ride off and he waves.
	_scooter.visible = true
	_ate.visible = true
	var leave := 0.0
	if kind == "timed_press":
		leave = maxf(0.0, float(m.get("t", 0.0)) - (float(b.get("at", 2.5)) - 1.0))
	var sx := 1.0 - leave * leave * 1.4
	_scooter.position = o + Vector3(sx, 0, 5.0)
	_scooter.rotation.y = -PI * 0.5
	_sit(_ate, _scooter.position + Vector3(0.1, 0.12, 0), -PI * 0.5)
	(_ate.get_node("Torso/ArmL") as Node3D).rotation.x = -1.3
	(_ate.get_node("Torso/ArmR") as Node3D).rotation.x = -1.3
	if kind == "timed_press":
		_sit(her, _scooter.position + Vector3(0.55, 0.16, 0), -PI * 0.5)
		(her.get_node("Torso/Head") as Node3D).rotation.y = -1.0
		var wave_arm := her.get_node("Torso/ArmL") as Node3D
		wave_arm.rotation = Vector3(0, 0, -2.6 + sin(_t * 8.0) * 0.3)
	else:
		_stand_at(her, o + Vector3(1.6, 0, 3.9), PI * 0.9)
	_stand_at(him, o + Vector3(3.2, 0, 2.7), PI * 0.15)
	if kind == "timed_press":
		var arm := him.get_node("Torso/ArmR") as Node3D
		arm.rotation = Vector3(0, 0, 2.6 + sin(_t * 9.0) * 0.35)
		_shot(o + Vector3(6.2, 1.7, 7.0), o + Vector3(0.5, 1.2, 4.0))
	else:
		_shot(o + Vector3(-5.5 + _set_t * 0.08, 2.6, 11.0), o + Vector3(2.4, 2.0, 2.5))


func _pose_sidewalk(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	if kind == "walk_together":
		_walked = maxf(_walked, float(m.get("meter", 0.0)))
	var moving := kind == "walk_together" and float(m.get("meter", 0.0)) < 0.999
	var x := lerpf(WALK_FROM, WALK_TO, _walked)
	var hp := o + Vector3(x, 0, 2.35)
	var sp := o + Vector3(x + 0.05, 0, 1.6)
	if kind == "choice":
		# They slow down under the last light and talk, half turned to each other.
		_stand_at(him, hp, PI * 0.5 - 0.5)
		_stand_at(her, sp, PI * 0.5 + 0.5)
		_shot(o + Vector3(x + 3.6, 1.45, 2.0), o + Vector3(x, 1.0, 2.0))
		return
	_stand_at(him, hp, PI * 0.5)
	_stand_at(her, sp, PI * 0.5)
	if moving:
		_walk_cycle(him, 1.0, 0.0)
		_walk_cycle(her, 1.0, 0.4)
	if speaker != "":
		var talker := her if speaker == "her" else him
		(talker.get_node("Torso/Head") as Node3D).rotation.y = 0.5 if talker == him else -0.5
	if kind == "walk_together":
		_shot(o + Vector3(x - 1.6, 1.5, 6.4), o + Vector3(x + 1.2, 1.05, 1.9))
	else:
		_shot(o + Vector3(x - 7.0 + _set_t * 0.15, 2.0, 7.5), o + Vector3(x + 2.0, 1.4, 1.0))


func _pose_alley(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	# They walk in during the set's first beat, then stop under the lamp by the gate.
	var z := -minf(10.5, _set_t * 1.35) if int(m.get("beat", 0)) == _set_beat else -10.5
	var moving := z > -10.49
	_stand_at(him, o + Vector3(-0.35, 0, z), PI)
	_stand_at(her, o + Vector3(0.35, 0, z), PI)
	if moving:
		_walk_cycle(him, 1.0, 0.0)
		_walk_cycle(her, 1.0, 0.4)
	var hug := 0.0
	if kind == "hold":
		hug = float(m.get("meter", 0.0))
	elif kind == "dialogue" or (kind == "narrate" and not moving):
		hug = 1.0
	if hug > 0.0:
		# Akbay: his arm on her side (ArmL) goes over her shoulders; she leans away laughing, then back in.
		var arm := him.get_node("Torso/ArmL") as Node3D
		arm.rotation = Vector3(0.15 * hug, 0, -1.75 * hug)
		him.position.x += 0.16 * hug
		her.rotation.z = -sin(_t * 6.0) * 0.06 * hug if kind == "hold" else 0.0
		(her.get_node("Torso/Head") as Node3D).rotation.y = -0.6 * hug
	for i in _fireflies.size():
		var ff := _fireflies[i]
		ff.visible = true
		var ph := _t * 0.6 + i * 1.3
		ff.position = o + Vector3(sin(ph * 1.3) * 1.2, 1.4 + sin(ph * 2.1) * 0.5, -10.0 + cos(ph) * 1.6)
	if kind == "narrate" and moving:
		_shot(o + Vector3(0.2, 1.9, z + 4.6), o + Vector3(0, 1.2, z - 2.5))
	elif kind == "narrate":
		var up := minf(1.0, float(m.get("t", 0.0)) / 5.0)
		_shot(o + Vector3(0.6, 1.5 + up * 2.2, -13.2 - up * 1.2), o + Vector3(0, 1.1, -10.5))
	else:
		_shot(o + Vector3(1.0, 1.5, -14.0) + Vector3(0, 0, 0.3 if speaker == "her" else 0.0), o + Vector3(0, 1.1, -10.5))


# ---- chapter 4: The Sanctuary

## Queenchie and Queenie bounce around a spot (hop, wag, turn), or lie still (asleep).
func _dog_play(d: Node3D, center: Vector3, i: int, radius := 0.8) -> void:
	d.visible = true
	d.scale = Vector3.ONE
	var a := _t * (0.9 + i * 0.25) + i * 2.4
	d.position = center + Vector3(cos(a) * radius, absf(sin(_t * 7.0 + i)) * 0.14, sin(a) * radius * 0.6)
	d.rotation = Vector3(0, a + PI * (0.5 if i == 0 else -0.5) + (PI if i == 1 else 0.0), 0)
	var tail := d.get_meta("tail") as Node3D
	if tail:
		tail.rotation.z = sin(_t * 12.0 + i) * 0.5


func _dog_sleep(d: Node3D, on: Node3D) -> void:
	# On the lap of a puppet sitting on the floor: a little in front of the hips, curled (no wag).
	d.visible = true
	d.global_position = on.global_transform * Vector3(0, 0.3, 0.48)
	d.scale = Vector3.ONE * 0.8
	d.rotation = Vector3(0, on.rotation.y + PI * 0.5, 0)
	d.position.y += sin(_t * 1.6) * 0.004
	var tail := d.get_meta("tail") as Node3D
	if tail:
		tail.rotation.z = 0.0


## Sit on the floor, legs forward.
func _sit_floor(p: Node3D, at: Vector3, yaw: float) -> void:
	p.position = at + Vector3(0, -0.36, 0)
	p.rotation.y = yaw
	(p.get_node("LegL") as Node3D).rotation.x = -1.5
	(p.get_node("LegR") as Node3D).rotation.x = -1.5


func _hold_phone(p: Node3D, ph: MeshInstance3D) -> void:
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -1.2
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = -1.2
	(p.get_node("Torso/Head") as Node3D).rotation.x = 0.35
	ph.visible = true
	ph.global_transform = Transform3D(p.global_basis * Basis(Vector3.RIGHT, -0.9), p.global_transform * Vector3(0, 0.78, 0.36))


func _pose_home(o: Vector3, set_name: String, kind: String, m: Dictionary, speaker: String) -> void:
	var idx := int(m.get("beat", 0)) - _set_beat
	_home_lamp.light_energy = 0.15 if set_name == "her_home_movie" else 0.9
	if set_name == "her_home_movie":
		# Movie night on the mat: the laptop glows, the dogs sleep on their laps, they lean together.
		var lean := float(m.get("meter", 0.0)) if kind == "together" else 0.0
		_sit_floor(her, o + Vector3(-0.42 + lean * 0.1, 0, 0.55), 0.0)
		_sit_floor(him, o + Vector3(0.42 - lean * 0.1, 0, 0.55), 0.0)
		(her.get_node("Torso/Head") as Node3D).rotation.z = -0.35 * lean
		(him.get_node("Torso/Head") as Node3D).rotation.z = 0.15 * lean
		_dog_sleep(_dogs[0], her)
		_dog_sleep(_dogs[1], him)
		if kind == "together":
			# Her Ate walks past behind them, eyes front, pretending not to see.
			_ate.visible = true
			var ax := -3.0 + float(m.get("t", 0.0)) * 1.4
			_stand_at(_ate, o + Vector3(ax, 0, -1.0), PI * 0.5)
			_walk_cycle(_ate, 0.7, 0.0)
		_shot(o + Vector3(1.1, 1.65, 3.3), o + Vector3(0, 0.45, 0.2))
		return
	if set_name == "her_home_evening" or idx <= 1:
		# He arrives at the door; the dogs jump around him.
		_stand_at(him, o + Vector3(2.4, 0, 0.9), -PI * 0.5)
		_stand_at(her, o + Vector3(0.6, 0, 0.7), PI * 0.5)
		if speaker == "him" or set_name == "her_home_evening":
			(him.get_node("Torso/ArmR") as Node3D).rotation.x = -0.9 + sin(_t * 6.0) * 0.2
		_dog_play(_dogs[0], o + Vector3(1.7, 0, 1.0), 0, 0.55)
		_dog_play(_dogs[1], o + Vector3(1.5, 0, 0.8), 1, 0.75)
		if set_name == "her_home_evening" and idx > 0:
			var back := minf(1.0, float(m.get("t", 0.0)) / 5.0)
			_shot(o + Vector3(1.0, 1.4 + back * 0.6, 4.2 + back * 1.5), o + Vector3(1.4, 0.7, 0.8))
		else:
			_shot(o + Vector3(1.2, 1.5, 4.4), o + Vector3(1.4, 0.7, 0.6))
		return
	# Mobile Brawlers on the floor mat, side by side; the dogs keep running around them.
	_sit_floor(her, o + Vector3(-0.42, 0, 0.55), 0.0)
	_sit_floor(him, o + Vector3(0.42, 0, 0.55), 0.0)
	_hold_phone(her, _phone2)
	_hold_phone(him, _phone)
	if kind == "tap":
		var shake := sin(_t * 30.0) * 0.06
		(her.get_node("Torso/ArmR") as Node3D).rotation.x += shake
		(him.get_node("Torso/ArmL") as Node3D).rotation.x -= shake
	_dog_play(_dogs[0], o + Vector3(-1.7, 0, 0.6), 0, 0.5)
	_dog_play(_dogs[1], o + Vector3(1.7, 0, 0.5), 1, 0.5)
	var push := float(m.get("meter", 0.0)) if kind == "tap" else 0.0
	_shot(o + Vector3(0.3, 1.6 - push * 0.2, 4.4 - push * 0.7), o + Vector3(0, 0.4, 0.5))


func _pose_cinema(o: Vector3, kind: String, m: Dictionary) -> void:
	# Row two of a dark cinema, lit by the screen; one big popcorn between them.
	_sit(her, o + Vector3(-0.35, 0.3, 1.0), PI)
	_sit(him, o + Vector3(0.35, 0.3, 1.0), PI)
	var flick := 0.5 + 0.5 * sin(_t * 3.1) * sin(_t * 1.7)
	_screen_light.light_energy = 1.2 + flick * 1.4
	_screen_light.light_color = Color("7fb0ff").lerp(Color("ff6a6a"), flick * 0.6)
	(him.get_node("Torso/Head") as Node3D).rotation.y = 0.7   # he watches her, not the movie
	(her.get_node("Torso/ArmL") as Node3D).rotation.x = -0.9  # a hand in the popcorn
	if kind == "look":
		var look := float(m.get("meter", 0.0))
		(her.get_node("Torso/Head") as Node3D).rotation.y = -0.85 * look
		_shot(o + Vector3(0.2, 1.75, -2.4), o + Vector3(0, 1.0, 1.0))
	else:
		_shot(o + Vector3(1.6 - _set_t * 0.05, 1.8, -2.6), o + Vector3(0, 1.0, 1.0))


func _pose_mall(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	if kind == "walk_together":
		_walked = maxf(_walked, float(m.get("meter", 0.0)))
	var moving := kind == "walk_together" and float(m.get("meter", 0.0)) < 0.999
	var x := lerpf(-10.0, 12.0, _walked)
	_stand_at(her, o + Vector3(x, 0, -0.3), PI * 0.5)
	_stand_at(him, o + Vector3(x, 0, 0.35), PI * 0.5)
	if moving:
		_walk_cycle(her, 1.0, 0.0)
		_walk_cycle(him, 1.0, 0.4)
	# holding hands
	(her.get_node("Torso/ArmR") as Node3D).rotation.z = 0.35
	(him.get_node("Torso/ArmL") as Node3D).rotation.z = -0.35
	if speaker != "":
		(her if speaker == "her" else him).get_node("Torso/Head").rotation.y = -0.5 if speaker == "her" else 0.5
	_shot(o + Vector3(x + 3.6, 1.6, 3.4), o + Vector3(x, 1.0, 0.0))


func _pose_food(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	# Dinner at a food court table; other diners around.
	_sit(her, o + Vector3(0, 0, -0.6), 0.0)
	_sit(him, o + Vector3(0, 0, 0.6), PI)
	for p: Node3D in [her, him]:
		(p.get_node("Torso/ArmL") as Node3D).rotation.x = -1.2
		(p.get_node("Torso/ArmR") as Node3D).rotation.x = -1.0 + (sin(_t * 2.5) * 0.15 if p == her else 0.0)
	for i in 3:
		var c: Node3D = _crew[i]
		c.visible = true
		_reset_limbs(c)
		_sit(c, o + Vector3(-3.2 + i * 1.1, 0, -2.6 + (i % 2) * 1.2), PI * (0.5 if i % 2 == 0 else -0.5))
	if kind == "dialogue" and speaker != "":
		var who := her if speaker == "her" else him
		var from := Vector3(1.3, 1.55, 2.6) if speaker == "her" else Vector3(-1.3, 1.55, -2.6)
		_shot(o + from, who.position + Vector3(0, 0.95, 0))
	else:
		_shot(o + Vector3(3.3, 2.0, 1.6), o + Vector3(0, 0.8, 0))


# ---- chapter 6: Noche Buena (user: "change the christmas eve scene make it different from the monthsary
# show me what you got just go all in"): a barangay street under giant parols, the church lit for the mass,
# a bibingka and puto bumbong stall steaming, a belen. It plays twice: a Simbang Gabi dawn, where they
# make a parol of their own, then midnight with the table, the tree, carolers and the pets in Santa hats;
# they light the big parol together and the sky answers with fireworks.

const POINTS := 5
const MAX_SPARKS := 56          # per burst (phones)
const STALL := Vector3(-7.0, 0, -3.6)
const TABLE := Vector3(0, 0, 2.2)
const CRAFT := Vector3(0, 0, 0.9)

var _parols: Array[Dictionary] = []     # {node, mats: [StandardMaterial3D], base: Color, ph}
var _big_parol: Dictionary = {}         # the one over the table they light together
var _carolers: Array[Node3D] = []
var _steam: CPUParticles3D
var _fw_t := 0.0                        # seconds to the next firework
var _fw_rng := RandomNumberGenerator.new()
var _fw_light: OmniLight3D              # one flash at a time
var _face_fill: OmniLight3D             # from the camera's side, so their faces read at dawn and at night
var _giants: Array[Dictionary] = []     # the five over the street (also in _parols)
var _midnight: Node3D                   # table, tree, chairs, moon and stars: not there at dawn
var _big_node: Node3D
var _craft: Node3D                      # the little table where they make their parol
var _sticks: Array[Node3D] = []         # one pair of bamboo sticks per star point
var _papers: Array[StandardMaterial3D] = []
var _craft_light: OmniLight3D
var _gifts: Array[Node3D] = []          # in the order of the gift choice's options
var _hats: Array[Node3D] = []


## A star lantern: five glowing points round a bright heart, a ring, two paper tails. Its own materials, so
## it can blink and change colour like the Pampanga lanterns.
func _parol(parent: Node3D, pos: Vector3, size: float, base: Color) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var mats: Array = []
	for k in 5:
		var arm := Node3D.new()
		arm.rotation.z = TAU * k / 5.0
		root.add_child(arm)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(size * 0.22, size * 0.62, size * 0.08)
		mi.mesh = bm
		mi.position = Vector3(0, size * 0.34, 0)
		var mat := _own_glow(base, 2.4)
		mi.material_override = mat
		mats.append(mat)
		arm.add_child(mi)
	var heart := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(size * 0.36, size * 0.36, size * 0.1)
	heart.mesh = hm
	heart.rotation.z = PI * 0.25
	var hmat := _own_glow(Color("fff1c0"), 3.5)
	heart.material_override = hmat
	mats.append(hmat)
	root.add_child(heart)
	for a in 20:   # the ring
		var ang := TAU * a / 20.0
		_box(root, Vector3(cos(ang), sin(ang), 0) * size * 0.72, Vector3(size * 0.06, size * 0.06, size * 0.05), Color("f4e2b0"), 1.2)
	for side in [-1.0, 1.0]:   # the tails
		_box(root, Vector3(side * size * 0.12, -size * 1.05, 0), Vector3(size * 0.07, size * 0.7, size * 0.02), base.lightened(0.3), 1.0)
	var l := OmniLight3D.new()
	l.light_color = base
	l.light_energy = 1.4 * size
	l.omni_range = 3.5 + size * 2.0
	root.add_child(l)
	root.set_meta("size", size)
	return {"node": root, "mats": mats, "base": base, "ph": _fw_rng.randf() * TAU, "light": l}


func _own_glow(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = glow
	return m


func _build_noche(n: Node3D, o: Vector3) -> void:
	_fw_rng.seed = 1224
	_midnight = Node3D.new()
	n.add_child(_midnight)
	# The street, sidewalks and the plaza in front of the church.
	_span(n, o + Vector3(-14, -0.1, -12), o + Vector3(14, 0, 8), Color("2c2d36"))
	for side in [-1, 1]:
		_span(n, o + Vector3(-14, 0, 4.5 * side - 0.9), o + Vector3(14, 0.12, 4.5 * side + 0.9), Color("8a857c"))
	_span(n, o + Vector3(-6, 0, -12), o + Vector3(6, 0.08, -6.5), Color("9a948a"))
	# The church: a white facade with a bell tower, the door open and warm, a rose window, outline lights.
	var wall := Color("ece4d2")
	_span(n, o + Vector3(-5, 0, -12), o + Vector3(5, 7.5, -11.2), wall)
	_span(n, o + Vector3(-1.6, 7.5, -12), o + Vector3(1.6, 12.5, -11.3), wall)   # bell tower
	_span(n, o + Vector3(-0.7, 10.0, -11.29), o + Vector3(0.7, 11.6, -11.25), Color("2a1e14"))   # the bell's arch
	_box(n, o + Vector3(0, 10.5, -11.2), Vector3(0.6, 0.6, 0.2), Color("c9a24a"), 0.8)   # the bell
	_span(n, o + Vector3(-1.2, 0, -11.19), o + Vector3(1.2, 3.4, -11.12), Color("ffcf7a"), 1.4)   # the open door, lit
	_lamp(n, o + Vector3(0, 2.0, -10.4), Color("ffc070"), 2.2, 9.0)
	for i in 12:   # the rose window
		var ang := TAU * i / 12.0
		_box(n, o + Vector3(cos(ang) * 0.75, 5.4 + sin(ang) * 0.75, -11.12), Vector3(0.36, 0.36, 0.05),
			[Color("ff5a5a"), Color("5fb0ff"), Color("ffd166"), Color("7ee081")][i % 4], 2.2)
	_box(n, o + Vector3(0, 5.4, -11.11), Vector3(0.5, 0.5, 0.05), Color("fff1c0"), 3.0)
	for i in 34:   # bulbs along the roofline
		var u := float(i) / 33.0
		_box(n, o + Vector3(lerpf(-5.0, 5.0, u), 7.55, -11.15), Vector3(0.1, 0.1, 0.1), [Color("fff0c0"), Color("ff6b6b"), Color("7ee081")][i % 3], 4.0)
	_parol(n, o + Vector3(0, 13.6, -11.2), 1.4, Color("ffd166"))   # the star over the tower
	for wx in [-3.4, 3.4]:   # tall arched windows, warm from the mass inside
		_span(n, o + Vector3(wx - 0.55, 1.2, -11.19), o + Vector3(wx + 0.55, 3.6, -11.14), Color("ffc66a"), 0.9)
		_span(n, o + Vector3(wx - 0.35, 3.6, -11.19), o + Vector3(wx + 0.35, 4.0, -11.14), Color("ffc66a"), 0.9)
		_span(n, o + Vector3(wx - 0.04, 1.2, -11.13), o + Vector3(wx + 0.04, 4.0, -11.11), wall)
		_span(n, o + Vector3(wx - 0.55, 2.4, -11.13), o + Vector3(wx + 0.55, 2.48, -11.11), wall)
	# Houses down both sides, capiz windows glowing, a parol in each.
	for i in 6:
		var x := -12.0 + i * 4.8
		for side in [-1.0, 1.0]:
			if absf(x) < 4.0 and side < 0:
				continue   # the church plaza stays open
			var z: float = 7.6 * side
			var h := 3.6 + float((i * 3 + int(side + 1)) % 3) * 0.6
			_span(n, o + Vector3(x - 2.0, 0, z - 1.2), o + Vector3(x + 2.0, h, z + 1.2), [Color("d8c7a6"), Color("c9d6c2"), Color("e4c2a8")][i % 3])
			_span(n, o + Vector3(x - 2.2, h, z - 1.4), o + Vector3(x + 2.2, h + 0.25, z + 1.4), Color("7a3a2a"))
			for wx in [-1.0, 1.0]:
				_box(n, o + Vector3(x + wx, 1.9, z - 1.22 * side), Vector3(0.9, 0.9, 0.05), Color("ffe2a0"), 1.6)
			_parols.append(_parol(n, o + Vector3(x, 2.9, z - 1.4 * side), 0.45,
				[Color("ff5a7a"), Color("5fb0ff"), Color("ffd166"), Color("7ee081"), Color("c37bff")][(i + int(side + 1)) % 5]))
	# Giant parols on wires across the street, and zigzag string lights.
	for i in 5:
		var x := -8.0 + i * 4.0
		_span(n, o + Vector3(x - 0.02, 4.9, -7.0), o + Vector3(x + 0.02, 4.92, 7.0), Color("1a1a1a"))
		var giant := _parol(n, o + Vector3(x, 4.2, -0.5 + (i % 2) * 1.2), 0.9,
			[Color("ff4d5e"), Color("ffd166"), Color("5fb0ff"), Color("7ee081"), Color("ff9ad5")][i])
		_parols.append(giant)
		_giants.append(giant)
	for row in 3:
		var z0 := -5.0 + row * 4.5
		for i in 40:
			var u := float(i) / 39.0
			var y := 5.2 - sin(u * PI * 3.0) * 0.35
			_box(n, o + Vector3(lerpf(-13.0, 13.0, u), y, z0), Vector3(0.08, 0.08, 0.08), [Color("fff0c0"), Color("ff6b8a"), Color("8fd0ff"), Color("ffd166")][(i + row) % 4], 4.0)
	# The bibingka and puto bumbong stall: a counter, clay ovens glowing with coals, steam, a sign, a vendor.
	var st := o + STALL
	var vendor_look := CharacterBuilder.random_look(1216)
	var vendor := CharacterBuilder.build_look(vendor_look)
	vendor.position = st + Vector3(0.5, 0, -0.75)
	var vendor_gun := vendor.get_node_or_null("Torso/ArmR/Gun")
	if vendor_gun:
		vendor_gun.visible = false
	n.add_child(vendor)
	Cine.add_face(vendor, vendor_look.skin)
	_span(n, st + Vector3(-1.6, 0, -0.5), st + Vector3(1.6, 0.9, 0.5), Color("8a5a3a"))
	_span(n, st + Vector3(-1.8, 2.2, -0.9), st + Vector3(1.8, 2.3, 0.9), Color("d8352f"))
	for px in [-1.6, 1.6]:
		_span(n, st + Vector3(px - 0.05, 0, -0.85), st + Vector3(px + 0.05, 2.2, -0.75), Color("5a3b26"))
	for ox in [-0.8, 0.0, 0.8]:
		_box(n, st + Vector3(ox, 1.05, 0.1), Vector3(0.5, 0.3, 0.5), Color("a0522d"))
		_box(n, st + Vector3(ox, 1.22, 0.1), Vector3(0.42, 0.05, 0.42), Color("ff6a1a"), 3.0)   # coals
		_box(n, st + Vector3(ox, 1.28, 0.1), Vector3(0.36, 0.04, 0.36), Color("3f7a32"))       # banana leaf
	_lamp(n, st + Vector3(0, 1.6, 0.6), Color("ff9a4a"), 1.6, 4.5)
	_sign(n, st + Vector3(0, 2.07, 0.93), "BIBINGKA  •  PUTO BUMBONG", 22, Color("ffd166"))
	_steam = CPUParticles3D.new()
	_steam.amount = 40
	_steam.lifetime = 2.6
	_steam.direction = Vector3.UP
	_steam.spread = 18.0
	_steam.initial_velocity_min = 0.3
	_steam.initial_velocity_max = 0.7
	_steam.gravity = Vector3(0.05, 0.12, 0)
	_steam.scale_amount_min = 0.12
	_steam.scale_amount_max = 0.34
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_steam.emission_box_extents = Vector3(0.9, 0.05, 0.25)
	var q := QuadMesh.new()
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(1, 1, 1, 0.12)
	q.material = sm
	_steam.mesh = q
	_steam.position = st + Vector3(0, 1.35, 0.1)
	n.add_child(_steam)
	# The belen: a little stable with the family round a glowing manger, the star over it.
	var bl := o + Vector3(7.2, 0, -3.8)
	_span(n, bl + Vector3(-1.4, 0, -0.9), bl + Vector3(1.4, 0.15, 0.9), Color("b89a6a"))
	for px in [-1.3, 1.3]:
		_span(n, bl + Vector3(px - 0.07, 0, -0.8), bl + Vector3(px + 0.07, 1.9, -0.66), Color("6b4a2a"))
	var roof := _span(n, bl + Vector3(-1.6, 1.9, -1.0), bl + Vector3(1.6, 2.0, 0.6), Color("c9a86a"))
	roof.rotation.x = 0.25
	_box(n, bl + Vector3(0, 0.35, 0), Vector3(0.6, 0.3, 0.35), Color("8a5a3a"))
	_box(n, bl + Vector3(0, 0.52, 0), Vector3(0.4, 0.06, 0.2), Color("fff1c0"), 3.0)   # the child's light
	_lamp(n, bl + Vector3(0, 0.9, 0.4), Color("fff0c0"), 1.0, 3.0)
	for fig in [[Vector3(-0.75, 0, 0.1), Color("3f5fa8")], [Vector3(0.75, 0, 0.1), Color("7a5a3a")]]:
		_box(n, bl + fig[0] + Vector3(0, 0.45, 0), Vector3(0.36, 0.9, 0.3), fig[1])
		_box(n, bl + fig[0] + Vector3(0, 1.02, 0), Vector3(0.26, 0.26, 0.26), Color("d49d74"))
	for ax in [-1.9, 1.9]:
		_box(n, bl + Vector3(ax, 0.3, 0.6), Vector3(0.6, 0.45, 0.3), Color("e9e2d6"))   # sheep
	_parol(n, bl + Vector3(0, 3.0, -0.2), 0.6, Color("fff1a0"))
	# The Noche Buena table: white cloth, a red runner, hamon, queso de bola, spaghetti, fruit salad, bibingka,
	# leche flan, candles; two chairs; the tree beside it with its star.
	var tb := o + TABLE
	_span(_midnight, tb + Vector3(-1.5, 0.74, -0.55), tb + Vector3(1.5, 0.8, 0.55), Color("f8f4ea"))
	_span(_midnight, tb + Vector3(-1.5, 0.8, -0.14), tb + Vector3(1.5, 0.81, 0.14), Color("c42a2a"))
	for lx in [-1.4, 1.4]:
		for lz in [-0.45, 0.45]:
			_span(_midnight, tb + Vector3(lx - 0.04, 0, lz - 0.04), tb + Vector3(lx + 0.04, 0.74, lz + 0.04), Color("6b4a2a"))
	_box(_midnight, tb + Vector3(-0.9, 0.92, 0), Vector3(0.42, 0.22, 0.3), Color("d98a6a"))              # hamon
	_box(_midnight, tb + Vector3(-0.9, 1.04, 0), Vector3(0.3, 0.03, 0.2), Color("b5452f"))              # its glaze
	var queso := _box(_midnight, tb + Vector3(-0.3, 0.95, 0.12), Vector3(0.26, 0.26, 0.26), Color("e02a2a"))   # queso de bola
	queso.rotation = Vector3(0.4, 0.6, 0.2)
	_box(_midnight, tb + Vector3(0.25, 0.85, -0.12), Vector3(0.36, 0.06, 0.36), Color("f4f1ea"))         # spaghetti plate
	_box(_midnight, tb + Vector3(0.25, 0.9, -0.12), Vector3(0.28, 0.06, 0.28), Color("e8572a"))
	_box(_midnight, tb + Vector3(0.8, 0.9, 0.12), Vector3(0.3, 0.14, 0.3), Color("f4e8c0"))             # fruit salad
	_box(_midnight, tb + Vector3(0.8, 0.98, 0.12), Vector3(0.24, 0.03, 0.24), Color("ffd166"))
	_box(_midnight, tb + Vector3(1.25, 0.86, -0.1), Vector3(0.26, 0.06, 0.26), Color("e8b04a"))         # leche flan
	_box(_midnight, tb + Vector3(-1.3, 0.86, 0.2), Vector3(0.24, 0.05, 0.24), Color("c98a3a"))          # bibingka
	for cx in [-0.55, 0.55]:
		_box(_midnight, tb + Vector3(cx, 0.95, 0.32), Vector3(0.04, 0.22, 0.04), Color("fff4d6"))
		_box(_midnight, tb + Vector3(cx, 1.09, 0.32), Vector3(0.03, 0.05, 0.03), Color("ffcf6a"), 5.0)
	_lamp(_midnight, tb + Vector3(0, 1.5, 1.0), Color("ffcf8a"), 1.4, 3.5)
	for cx in [-0.7, 0.7]:   # two chairs side by side, facing the street
		_span(_midnight, tb + Vector3(cx - 0.25, 0.42, -1.12), tb + Vector3(cx + 0.25, 0.47, -0.68), Color("8a5a3a"))
		_span(_midnight, tb + Vector3(cx - 0.25, 0.47, -1.18), tb + Vector3(cx + 0.25, 1.05, -1.12), Color("7a4a2e"))
	var tr := o + Vector3(2.8, 0, 2.6)
	for k in 5:   # the tree in tiers, ornaments, the star
		var w := 1.5 - k * 0.27
		_box(_midnight, tr + Vector3(0, 0.45 + k * 0.42, 0), Vector3(w, 0.45, w), Color("2f6b3a").darkened(0.05 * k))
		for a in 4:
			var ang := TAU * a / 4.0 + k * 0.7
			_box(_midnight, tr + Vector3(cos(ang) * w * 0.52, 0.4 + k * 0.42, sin(ang) * w * 0.52), Vector3(0.1, 0.1, 0.1),
				[Color("ff4d5e"), Color("ffd166"), Color("5fb0ff")][(a + k) % 3], 2.5)
	_box(_midnight, tr + Vector3(0, 0.12, 0), Vector3(0.25, 0.25, 0.25), Color("6b4a2a"))
	_box(_midnight, tr + Vector3(0.5, 0.15, 0.4), Vector3(0.3, 0.3, 0.3), Color("c42a2a"))   # gifts
	_box(_midnight, tr + Vector3(-0.45, 0.12, 0.45), Vector3(0.25, 0.25, 0.25), Color("2a7ac4"))
	_parol(_midnight, tr + Vector3(0, 2.75, 0), 0.32, Color("ffe27a"))
	# The big parol over the spot in front of the table where they stand: dark until they light it together
	# (high enough that its tails stay above their heads).
	_big_parol = _parol(_midnight, o + Vector3(0, 3.35, 0.4), 1.0, Color("ff4d5e"))
	_big_node = _big_parol.node
	# Carolers: three kids with tansan tambourines and a drum.
	for i in 3:
		var kid_look := CharacterBuilder.random_look(1225 + i * 13)
		var kid := CharacterBuilder.build_look(kid_look)
		kid.scale = Vector3.ONE * 0.72
		kid.position = o + Vector3(-3.6 + i * 0.7, 0, 3.4 + (i % 2) * 0.3)
		kid.rotation.y = PI * 0.9
		_box(kid.get_node("Torso/ArmR"), Vector3(0, -0.5, 0.1), Vector3(0.22, 0.22, 0.05), Color("b9bec8"), 0.3)   # tambourine
		n.add_child(kid)
		Cine.add_face(kid, kid_look.skin)
		_carolers.append(kid)
	# The night sky: stars, and a moon over the church.
	_box(_midnight, o + Vector3(-16, 22, -50), Vector3(4, 4, 0.4), Color("fff4d6"), 2.2)
	for i in 70:
		_box(_midnight, o + Vector3(_fw_rng.randf_range(-70, 70), _fw_rng.randf_range(14, 42), -55), Vector3(0.16, 0.16, 0.1), Color("fffaf0"), 3.0)
	_face_fill = OmniLight3D.new()
	_face_fill.light_color = Color("ffe0c4")
	_face_fill.light_energy = 0.9
	_face_fill.omni_range = 3.2
	n.add_child(_face_fill)
	_build_craft(n, o + CRAFT)
	_build_gifts(o + TABLE)


## The parol they make: five points of bamboo on a little table, each with its own sheet of papel de hapon
## that turns from clear to glowing as they wrap it.
func _build_craft(n: Node3D, at: Vector3) -> void:
	_craft = Node3D.new()
	_craft.position = at
	n.add_child(_craft)
	_span(_craft, Vector3(-0.8, 0.72, -0.35), Vector3(0.8, 0.8, 0.35), Color("8a5a3a"))
	for lx in [-0.72, 0.72]:
		for lz in [-0.28, 0.28]:
			_span(_craft, Vector3(lx - 0.04, 0, lz - 0.04), Vector3(lx + 0.04, 0.72, lz + 0.04), Color("5a3b26"))
	_span(_craft, Vector3(0.45, 0.8, 0.05), Vector3(0.7, 0.84, 0.25), Color("ff9ad5"))     # spare paper
	_span(_craft, Vector3(0.48, 0.84, 0.08), Vector3(0.68, 0.87, 0.22), Color("ffd166"))
	_span(_craft, Vector3(-0.7, 0.8, 0.1), Vector3(-0.35, 0.83, 0.14), Color("d9b86a"))    # spare sticks
	_span(_craft, Vector3(-0.68, 0.8, 0.2), Vector3(-0.38, 0.83, 0.24), Color("d9b86a"))
	_span(_craft, Vector3(-0.03, 0.8, -0.04), Vector3(0.03, 0.9, 0.04), Color("d9b86a"))   # the stand
	var heart := Vector3(0, 1.38, 0)
	var colors := [Color("ff4d5e"), Color("ffd166"), Color("ff9ad5"), Color("7ee081"), Color("5fb0ff")]
	for k in POINTS:
		var a := PI * 0.5 - TAU * k / POINTS   # point one at the top, then clockwise
		var tip := heart + Vector3(cos(a), sin(a), 0) * 0.52
		var left := heart + Vector3(cos(a + PI / POINTS), sin(a + PI / POINTS), 0) * 0.22
		var right := heart + Vector3(cos(a - PI / POINTS), sin(a - PI / POINTS), 0) * 0.22
		var point := Node3D.new()
		_craft.add_child(point)
		for from: Vector3 in [left, right]:
			var stick := _box(point, (from + tip) * 0.5, Vector3(from.distance_to(tip) + 0.04, 0.055, 0.045), Color("e0a845"), 0.45)
			stick.rotation.z = atan2(tip.y - from.y, tip.x - from.x)
		_sticks.append(point)
		var paper := _own_glow(colors[k], 0.0)
		paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paper.cull_mode = BaseMaterial3D.CULL_DISABLED
		var verts := PackedVector3Array([heart, left, tip, heart, tip, right])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		var normals := PackedVector3Array()
		normals.resize(verts.size())
		normals.fill(Vector3.BACK)
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var sheet := MeshInstance3D.new()
		sheet.mesh = mesh
		sheet.material_override = paper
		sheet.position.z = -0.01
		_craft.add_child(sheet)
		_papers.append(paper)
	_craft_light = OmniLight3D.new()
	_craft_light.light_color = Color("ffc880")
	_craft_light.omni_range = 3.0
	_craft_light.position = heart + Vector3(0, 0, 0.35)
	_craft.add_child(_craft_light)


## What the gift choice puts on the table: a sealed letter, a tiny Flan, a ribbon tied for a promise.
func _build_gifts(tb: Vector3) -> void:
	for i in 3:
		var g := Node3D.new()
		g.position = tb + Vector3(-0.45, 0.82, 0.42)
		g.visible = false
		_midnight.add_child(g)
		_gifts.append(g)
	_box(_gifts[0], Vector3(0, 0.01, 0), Vector3(0.3, 0.02, 0.2), Color("fff1d6"), 0.4)
	_box(_gifts[0], Vector3(0, 0.03, 0), Vector3(0.07, 0.02, 0.07), Color("d8352f"), 0.5)
	_box(_gifts[1], Vector3(0, 0.08, 0), Vector3(0.18, 0.15, 0.16), Color("ffd45a"), 0.35)   # custard
	_box(_gifts[1], Vector3(0, 0.165, 0), Vector3(0.19, 0.04, 0.17), Color("a8581c"), 0.2)   # caramel
	for side in [-1.0, 1.0]:
		_box(_gifts[1], Vector3(side * 0.11, 0.1, 0), Vector3(0.05, 0.11, 0.08), Color("a8581c"))   # ears
		_box(_gifts[1], Vector3(side * 0.045, 0.1, 0.082), Vector3(0.025, 0.03, 0.01), Color("2a1d17"))
	_box(_gifts[1], Vector3(0, 0.065, 0.082), Vector3(0.03, 0.02, 0.012), Color("2a1d17"))
	_box(_gifts[2], Vector3(0, 0.05, 0), Vector3(0.16, 0.1, 0.16), Color("c42a2a"), 0.4)
	_box(_gifts[2], Vector3(0, 0.1, 0), Vector3(0.17, 0.02, 0.04), Color("ffd166"), 0.8)
	_box(_gifts[2], Vector3(0, 0.13, 0), Vector3(0.08, 0.04, 0.03), Color("ffd166"), 0.8)


## A tiny Santa hat (trim, cap, pompom) on `pet` at the crown of its head.
func _santa_hat(pet: Node3D, crown: Vector3, w: float) -> void:
	var hat := Node3D.new()
	hat.position = crown
	hat.rotation.z = 0.18
	hat.visible = false
	pet.add_child(hat)
	_box(hat, Vector3(0, w * 0.12, 0), Vector3(w, w * 0.24, w), Color("fbf7ef"), 0.25)
	_box(hat, Vector3(0, w * 0.52, 0), Vector3(w * 0.7, w * 0.56, w * 0.7), Color("d8252f"), 0.3)
	_box(hat, Vector3(w * 0.22, w * 0.9, 0), Vector3(w * 0.34, w * 0.34, w * 0.34), Color("fbf7ef"), 0.35)
	_hats.append(hat)


## A firework: a burst of sparks in one colour (or two) high over the street, a flash of its light.
func _firework(at: Vector3) -> void:
	var c: Color = [Color("ff4d5e"), Color("ffd166"), Color("5fb0ff"), Color("7ee081"), Color("ff9ad5"), Color("c37bff")][_fw_rng.randi() % 6]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = MAX_SPARKS
	p.lifetime = 1.8
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -3.0, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.7
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)   # a spark; the material keeps the particle scale (billboards drop it otherwise)
	q.material = _own_glow(c, 6.0)
	(q.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	(q.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	(q.material as StandardMaterial3D).billboard_keep_scale = true
	p.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.position = at
	add_child(p)
	p.emitting = true
	if not is_instance_valid(_fw_light):
		_fw_light = OmniLight3D.new()
		_fw_light.omni_range = 30.0
		add_child(_fw_light)
		_fw_light.light_color = c
		_fw_light.light_energy = 6.0
		_fw_light.position = at
		var tw := create_tween()
		tw.tween_property(_fw_light, "light_energy", 0.0, 0.9)
		tw.tween_callback(_fw_light.queue_free)
	get_tree().create_timer(2.4).timeout.connect(p.queue_free)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.play("firework", null, -12.0, 0.25)


func _pose_noche(o: Vector3, b: Dictionary, m: Dictionary, delta: float) -> void:
	var shot := str(b.get("shot", "table"))
	var t := float(m.get("t", 0.0))
	var meter := float(m.get("meter", 0.0))
	var midnight := str(b.get("set", "")) == "noche_buena"
	_midnight.visible = midnight
	_craft.visible = shot in ["craft", "wrap", "look"]
	# These shots are framed by hand between the houses: the outdoor establishing crane would start inside one.
	_set_t = maxf(_set_t, Cine.EST_SEC)
	# The parols blink and turn colour, each in its own time.
	for p in _parols:
		var k := 0.5 + 0.5 * sin(_t * 2.2 + float(p.ph))
		_light_parol(p, 1.0, 1.6 + 1.6 * k, (p.base as Color).lerp(Color("fff1c0"), 0.25 * k))
	# The giants over the street wait dark while they make theirs, then come on one by one as they look.
	if shot in ["craft", "wrap", "look"]:
		for i in _giants.size():
			var on := clampf(meter * (_giants.size() + 0.5) - i, 0.0, 1.0) if shot == "look" else 0.0
			var g: Dictionary = _giants[i]
			_light_parol(g, on, 0.08 + on * 3.0, g.base)
	_pose_craft(shot, b, meter)
	for i in _gifts.size():
		_gifts[i].visible = shot == "gift" and i == int(m.get("picked", -1))
	for kid in _carolers:
		kid.visible = midnight
	if midnight:
		_pose_midnight(o, shot, meter, delta)
	match shot:
		"arrive":   # in the middle of the street, parols running off toward the pink end of the sky
			_stand_at(her, o + Vector3(-4.2, 0, 1.55), -PI * 0.5 + 0.25)
			_stand_at(him, o + Vector3(-4.2, 0, 0.25), -PI * 0.5 - 0.25)
			var settle := smoothstep(0.0, 5.0, t)
			_shot(o + Vector3(lerpf(-9.8, -8.4, settle), lerpf(2.4, 1.7, settle), 0.9), o + Vector3(0, 1.55, 0.9))
		"church":   # up the plaza to the open doors
			var z := lerpf(-1.0, -8.0, meter)
			_stand_at(her, o + Vector3(-0.66, 0, z), PI)
			_stand_at(him, o + Vector3(0.66, 0, z), PI)
			var both_hold := meter > 0.0 and meter < 1.0
			if both_hold:
				_walk_cycle(her, 1.0, 0.0)
				_walk_cycle(him, 1.0, PI)
			_shot(o + Vector3(1.7, 2.1, z + 5.0), o + Vector3(0, 1.55, z - 3.0))
		"stall":
			var st := o + STALL
			_stand_at(her, st + Vector3(-0.68, 0, 1.4), 0.55)
			_stand_at(him, st + Vector3(0.68, 0, 1.4), -0.55)
			_shot(st + Vector3(0, 1.75, 5.2), st + Vector3(0, 1.0, 0))
		"craft", "wrap":
			_stand_by_the_craft(o)
			var reach := -0.9 - (0.35 * meter if shot == "wrap" else 0.2 * maxf(0.0, sin(_t * 5.0)))
			(her.get_node("Torso/ArmL") as Node3D).rotation.x = reach
			(him.get_node("Torso/ArmR") as Node3D).rotation.x = reach
			_shot(o + CRAFT + Vector3(0, 1.8, 3.3), o + CRAFT + Vector3(0, 1.18, 0))
		"look":   # their parol in front, the street lighting up behind them
			_stand_by_the_craft(o)
			var turn := lerpf(-1.4, 1.4, meter)
			cam.fov = 55.0
			_shot(o + CRAFT + Vector3(turn, 1.6, 4.8), o + CRAFT + Vector3(turn * 0.2, 2.5, 0))
		"table", "gift":
			_seat_them(o)
			_shot(o + TABLE + Vector3(0, 2.2, 4.1), o + TABLE + Vector3(0, 0.72, -0.2))
		"light", "merry":   # in front of the table (nothing between them and the close-ups), the big parol above
			_stand_at(her, o + Vector3(-0.66, 0, 3.25), 0.4)
			_stand_at(him, o + Vector3(0.66, 0, 3.25), -0.4)
			if shot == "light":
				(her.get_node("Torso/ArmL") as Node3D).rotation = Vector3(-1.2 - meter * 1.4, 0, -0.2)
				(him.get_node("Torso/ArmR") as Node3D).rotation = Vector3(-1.2 - meter * 1.4, 0, 0.2)
			cam.fov = 66.0
			_shot(o + Vector3(0, 1.9, 6.6), o + Vector3(0, 2.2, 0.4))   # wider and tilted up: the whole big parol (over y 3.35, 1 m) and both of them, short of the walls behind the lens
		_:   # the promise: from the two of them at the table up to the whole sky
			_seat_them(o)
			cam.fov = 52.0
			var up := smoothstep(1.5, float(b.get("sec", NARRATE_SEC)), t)
			_shot(o + TABLE + Vector3(0, 2.2 + up * 3.4, 4.1), o + Vector3(0, 0.72 + up * 10.3, 2.0 - up * 14.0))
	var between := her.position.lerp(him.position, 0.5) + Vector3(0, 1.6, 0)
	_face_fill.position = between + (_cam_goal.origin - between).limit_length(1.5)


func _light_parol(p: Dictionary, on: float, glow: float, c: Color) -> void:
	for mat in p.mats:
		(mat as StandardMaterial3D).emission_energy_multiplier = glow
		(mat as StandardMaterial3D).emission = c
	(p.light as OmniLight3D).light_energy = on * 1.4 * (p.node as Node3D).get_meta("size", 0.9)


func _pose_craft(shot: String, b: Dictionary, meter: float) -> void:
	if not _craft.visible:
		return
	var folded := int(b.get("point", 0)) if shot == "craft" else POINTS
	var wrapped := meter if shot == "wrap" else (1.0 if shot == "look" else 0.0)
	for k in POINTS:
		_sticks[k].visible = k < folded
		var paper := _papers[k]
		var on := clampf(wrapped * POINTS - k, 0.0, 1.0)
		paper.albedo_color.a = on * 0.85
		paper.emission_energy_multiplier = on * (0.15 + wrapped * wrapped * 0.55)
	_craft_light.light_energy = wrapped * 1.2


## Midnight's moving parts: carolers behind the table, the four pets, the big parol and the fireworks.
func _pose_midnight(o: Vector3, shot: String, meter: float, delta: float) -> void:
	var lit := 1.0 if shot in ["merry", "promise"] else (meter if shot == "light" else 0.0)
	var mats: Array = _big_parol.mats
	for i in mats.size():
		var on := clampf(lit * float(mats.size()) - float(i), 0.0, 1.0)   # point by point, the heart last
		var hue := fposmod(_t * 0.05 + i * 0.13, 1.0)
		var c := Color.from_hsv(hue, 0.65, 1.0) if lit >= 1.0 else Color("ff4d5e")
		(mats[i] as StandardMaterial3D).emission_energy_multiplier = 0.05 + on * 2.6
		(mats[i] as StandardMaterial3D).emission = c
	(_big_parol.light as OmniLight3D).light_energy = lit * 2.2
	_big_node.rotation.z = sin(_t * 0.6) * 0.06
	for i in _carolers.size():
		var kid := _carolers[i]
		var bob := sin(_t * 7.0 + i * 1.3)
		(kid.get_node("Torso/ArmR") as Node3D).rotation.x = -1.4 + bob * 0.35
		(kid.get_node("Torso/Head") as Node3D).rotation.z = bob * 0.08
		kid.position = o + Vector3(-3.6 + i * 0.75, absf(bob) * 0.04, -0.6 + (i % 2) * 0.3)
		kid.rotation.y = 0.45
	# The pets sit where the camera can see their hats: the dogs and the cat in front, the chick at the end of the cloth
	# (never between the two of them: it fills the close-ups).
	var seats := [[_dogs[0], Vector3(-1.4, 0, 0.8), 0.25], [_dogs[1], Vector3(1.35, 0, 0.8), -0.25],
		[_cat, Vector3(-2.1, 0, 0.1), 0.5], [_chick, Vector3(1.2, 0.81, 0.38), -0.35]]
	for i in seats.size():
		var pet: Node3D = seats[i][0]
		pet.visible = true
		pet.scale = Vector3.ONE
		pet.position = o + TABLE + (seats[i][1] as Vector3) + Vector3(0, absf(sin(_t * 3.0 + i * 1.7)) * 0.025, 0)
		pet.rotation = Vector3(0, float(seats[i][2]), 0)
		var tail: Node3D = pet.get_meta("tail") if pet.has_meta("tail") else null   # the chick has none
		if tail:
			tail.rotation.z = sin(_t * 9.0 + i) * 0.4
	for hat in _hats:
		hat.visible = true
	if lit >= 1.0:
		_fw_t -= delta
		if _fw_t <= 0.0:
			_fw_t = _fw_rng.randf_range(0.35, 0.9)
			_firework(o + Vector3(_fw_rng.randf_range(-11, 11), _fw_rng.randf_range(9, 17), _fw_rng.randf_range(-24, -13)))


func _stand_by_the_craft(o: Vector3) -> void:
	_stand_at(her, o + CRAFT + Vector3(-1.1, 0, -0.55), 0.45)
	_stand_at(him, o + CRAFT + Vector3(1.1, 0, -0.55), -0.45)


func _seat_them(o: Vector3) -> void:
	_sit(her, o + TABLE + Vector3(-0.7, 0, -0.9), 0.2)
	_sit(him, o + TABLE + Vector3(0.7, 0, -0.9), -0.2)


## Talking, they look at each other; in the quiet beats their faces open toward us (three-quarter).
func _face_the_camera(shot: String) -> void:
	if shot == "church":
		return
	for p: Node3D in [her, him]:
		var head := Cine.head_point(p)
		var other := Cine.head_point(him if p == her else her)
		Cine.head_toward(p, head.lerp(other, 0.3).lerp(Vector3(head.x, head.y, _cam_goal.origin.z), 0.5), 0.8)


# ---- chapter 5: Happy Monthsary

var _lantern: Node3D


## Props a beat can ask for ("prop" in the chapter script): "lantern", a paper sky lantern held between
## them that rises as they hold F (the meter); "lantern_sky", the same lantern drifting up among the stars.
func _pose_prop(o: Vector3, prop: String, m: Dictionary) -> void:
	if _lantern == null:
		_lantern = Node3D.new()
		add_child(_lantern)
		_box(_lantern, Vector3(0, 0.25, 0), Vector3(0.34, 0.46, 0.34), Color("ffb066"), 2.2)   # glowing paper
		_box(_lantern, Vector3(0, 0.49, 0), Vector3(0.36, 0.03, 0.36), Color("e8563a"), 0.6)   # red rim
		_box(_lantern, Vector3(0, 0.03, 0), Vector3(0.1, 0.06, 0.1), Color("fff1a8"), 4.0)     # the flame
		var l := OmniLight3D.new()
		l.light_color = Color("ffb870")
		l.light_energy = 1.6
		l.omni_range = 3.5
		l.position = Vector3(0, 0.2, 0)
		_lantern.add_child(l)
	_lantern.visible = prop.begins_with("lantern")
	if not _lantern.visible:
		return
	var t := float(m.get("t", 0.0))
	if prop == "lantern":
		var rise := float(m.get("meter", 0.0))
		_lantern.position = o + Vector3(0, 0.62 + rise * 1.1, 0.5)   # at their chests (not over their faces), up as they lift it
		_lantern.rotation.y = sin(_t * 0.8) * 0.2
	else:
		_lantern.position = o + Vector3(0.6 + sin(_t * 0.3) * 0.4, 3.0 + t * 0.35, -2.5 - t * 0.6)
		_lantern.rotation.y = _t * 0.3


func _pose_garden(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	# A rooftop garden at night: they sit on the bench under fairy lights and their photos; all the pets play.
	var close := float(m.get("meter", 0.0)) if kind == "together" else (1.0 if int(m.get("beat", 0)) - _set_beat >= 3 else 0.0)
	_sit(her, o + Vector3(-0.38 + close * 0.08, 0, 0.0), 0.0)
	_sit(him, o + Vector3(0.38 - close * 0.08, 0, 0.0), 0.0)
	(her.get_node("Torso/ArmR") as Node3D).rotation = Vector3(-0.3 * close, 0, 0.35 * close)
	(him.get_node("Torso/ArmL") as Node3D).rotation = Vector3(-0.3 * close, 0, -0.35 * close)
	(her.get_node("Torso/Head") as Node3D).rotation.z = -0.3 * close
	var beat_i := int(m.get("beat", 0)) - _set_beat
	if beat_i == 1 and speaker == "him":
		(him.get_node("Torso/Head") as Node3D).rotation.y = 0.6
	if beat_i == 1 and speaker == "her":
		(her.get_node("Torso/ArmL") as Node3D).rotation.x = -2.2   # hands over her eyes
		(her.get_node("Torso/ArmR") as Node3D).rotation.x = -2.2
	_dog_play(_dogs[0], o + Vector3(-1.6, 0, 1.4), 0, 0.9)
	_dog_play(_dogs[1], o + Vector3(1.5, 0, 1.3), 1, 0.8)
	_cat.visible = true
	_cat.position = o + Vector3(2.6, 0.92, -1.25)
	_cat.rotation.y = -0.4 + sin(_t * 0.5) * 0.3
	var ct := _cat.get_meta("tail") as Node3D
	if ct:
		ct.rotation.z = sin(_t * 2.5) * 0.4
	_chick.visible = true
	var ca := _t * 0.7
	_chick.position = o + Vector3(cos(ca) * 0.7 - 0.2, absf(sin(_t * 9.0)) * 0.08, 1.9 + sin(ca) * 0.35)
	_chick.rotation.y = ca + PI * 0.5
	for i in _polaroids.size():
		var p := _polaroids[i]
		p.rotation.z = sin(_t * 0.9 + i * 0.8) * 0.06
	match kind:
		"narrate":
			if beat_i == 0:
				var a := minf(1.0, float(m.get("t", 0.0)) / 8.0)
				_shot(o + Vector3(-4.5 + a * 2.0, 3.6 - a * 1.2, 7.5 - a * 1.5), o + Vector3(0, 1.2, -0.5))
			else:
				var up := minf(1.0, float(m.get("t", 0.0)) / 9.0)
				_shot(o + Vector3(0.4, 1.4 + up * 4.0, 4.0 + up * 3.0), o + Vector3(0, 1.0 + up * 3.0, -2.0))
		"capsule":
			_shot(o + Vector3(sin(_t * 0.1) * 3.0, 2.2, 5.0), o + Vector3(0, 1.4, -1.0))
		_:
			_shot(o + Vector3(0.6, 1.3, 3.2 - close * 0.4), o + Vector3(0, 0.85, 0))


func _build_garden(n: Node3D, o: Vector3) -> void:
	# Wooden deck, a low parapet with potted plants, a bench, two strings of fairy lights with their photos
	# clipped on them, lanterns, the moon and city lights far away.
	_span(n, o + Vector3(-6, -0.1, -3.5), o + Vector3(6, 0, 4.5), Color("8a5a3a"))
	for x in range(-6, 6):
		_span(n, o + Vector3(x - 0.01, 0, -3.5), o + Vector3(x + 0.01, 0.005, 4.5), Color("6f4630"))
	_span(n, o + Vector3(-6, 0, -3.7), o + Vector3(6, 0.9, -3.5), Color("cfc3ae"))
	for side in [-1, 1]:
		_span(n, o + Vector3(6.0 * side - 0.1, 0, -3.7), o + Vector3(6.0 * side + 0.1, 0.9, 4.5), Color("cfc3ae"))
	_span(n, o + Vector3(1.8, 0.9, -1.6), o + Vector3(3.4, 0.92, -0.9), Color("cfc3ae"))   # the cat's ledge
	_span(n, o + Vector3(1.8, 0, -1.6), o + Vector3(3.4, 0.9, -0.9), Color("b8ab96"))
	# bench
	_span(n, o + Vector3(-1.1, 0.4, -0.25), o + Vector3(1.1, 0.46, 0.25), Color("a06a3a"))
	_span(n, o + Vector3(-1.1, 0.46, -0.32), o + Vector3(1.1, 0.95, -0.26), Color("a06a3a"))
	for lx in [-1.0, 1.0]:
		_span(n, o + Vector3(lx - 0.05, 0, -0.25), o + Vector3(lx + 0.05, 0.4, 0.25), Color("3a3f4b"))
	# plants and lanterns
	for pp in [Vector3(-5.2, 0, -3.0), Vector3(-3.8, 0, -3.1), Vector3(4.8, 0, -3.0), Vector3(-5.3, 0, 2.5)]:
		_box(n, o + pp + Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5), Color("b06a3a"))
		_box(n, o + pp + Vector3(0, 0.75, 0), Vector3(0.8, 0.7, 0.8), Color("3f7a3a"))
	for lp in [Vector3(-2.2, 0, 0.6), Vector3(2.0, 0, 0.8)]:
		_box(n, o + lp + Vector3(0, 0.18, 0), Vector3(0.28, 0.36, 0.28), Color("ffcf7a"), 2.0)
		_lamp(n, o + lp + Vector3(0, 0.4, 0), Color("ffc070"), 0.9, 3.5)
	# fairy light strings (sagging) with bulbs, and the photos clipped on them
	var photos: Array = CapsuleRules.load_data().get("photos", [])
	var k := 0
	for row in 2:
		var y0 := 2.6 + row * 0.5
		var z0 := -2.4 + row * 0.5
		for i in 25:
			var u := float(i) / 24.0
			var x := lerpf(-4.8, 4.8, u)
			var y := y0 - sin(u * PI) * 0.6
			_box(n, o + Vector3(x, y, z0), Vector3(0.06, 0.06, 0.06), [Color("fff0c0"), Color("ffb6c8"), Color("bfe3ff")][i % 3], 4.0)
			if i % 6 == 3:
				var pol := Node3D.new()
				pol.position = o + Vector3(x, y - 0.05, z0 + 0.02)
				_box(pol, Vector3(0, -0.32, 0), Vector3(0.5, 0.6, 0.02), Color("fffdf6"))
				var face := Sprite3D.new()
				face.pixel_size = 0.42 / 80.0
				face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				face.position = Vector3(0, -0.28, 0.015)
				face.shaded = false
				if k < photos.size():
					var img := Image.load_from_file(ProjectSettings.globalize_path(CapsuleRules.dir + "/" + str(photos[k])))
					if img:
						face.texture = ImageTexture.create_from_image(_square(img, 80))
				if face.texture == null:
					var ph := Image.create(80, 80, false, Image.FORMAT_RGBA8)
					ph.fill([Color("ffb6c8"), Color("bfe3ff"), Color("f8e3a0"), Color("b8e6d0")][k % 4])
					face.texture = ImageTexture.create_from_image(ph)
				pol.add_child(face)
				n.add_child(pol)
				_polaroids.append(pol)
				k += 1
	for side in [-1, 1]:
		_span(n, o + Vector3(4.85 * side - 0.05, 0, -2.5), o + Vector3(4.85 * side + 0.05, 3.2, -2.3), Color("3a3f4b"))
	_lamp(n, o + Vector3(0, 2.6, -2.0), Color("ffd59a"), 1.2, 7.0)
	# the moon and the city far away
	_box(n, o + Vector3(14, 16, -40), Vector3(5, 5, 0.5), Color("fff4d6"), 2.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1209
	for i in 40:
		var bx := rng.randf_range(-60, 60)
		var bh := rng.randf_range(4, 18)
		_box(n, o + Vector3(bx, bh * 0.5 - 6.0, rng.randf_range(-70, -45)), Vector3(rng.randf_range(3, 7), bh, 3), Color("1a1d33"))
		for w in 3:
			_box(n, o + Vector3(bx + rng.randf_range(-1.2, 1.2), rng.randf_range(-5, bh - 6.5), -43.0), Vector3(0.4, 0.3, 0.1), Color("ffd27a"), 0.7)
	for i in 60:
		_box(n, o + Vector3(rng.randf_range(-70, 70), rng.randf_range(12, 40), -60), Vector3(0.18, 0.18, 0.1), Color("fffaf0"), 3.0)


## A photo cut to a centered square and shrunk to `n` pixels (chunky, like the polaroids in the capsule).
static func _square(img: Image, n: int) -> Image:
	var side := mini(img.get_width(), img.get_height())
	var out := img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
	out.resize(n, n, Image.INTERPOLATE_BILINEAR)
	return out


# ---- chapter 3: The Storm

func _pose_classroom_rain(o: Vector3, kind: String, m: Dictionary) -> void:
	# Same room, grey light. She sits by the window, head low; he is two seats away, smiling at his phone.
	_sit(her, o + Vector3(-1.0, 0, 1.6), PI)
	_sit(him, o + Vector3(2.0, 0, 1.6), PI)
	(her.get_node("Torso/Head") as Node3D).rotation.x = 0.35
	(her.get_node("Torso/ArmL") as Node3D).rotation.x = -1.35
	(her.get_node("Torso/ArmR") as Node3D).rotation.x = -1.35
	var arm := him.get_node("Torso/ArmR") as Node3D
	arm.rotation.x = -1.75
	(him.get_node("Torso/Head") as Node3D).rotation.x = 0.4
	_phone.visible = true
	_phone.global_transform = Transform3D(him.global_basis, him.global_transform * Vector3(0.12, 0.98, 0.3))
	if kind == "look":
		var look := float(m.get("meter", 0.0))
		var head := her.get_node("Torso/Head") as Node3D
		head.rotation = Vector3(0.12, -1.15 * look, 0)
		cam.fov = lerpf(cam.fov, 38.0, 0.05)
		_shot(o + Vector3(-1.7, 1.35, 2.7), o + Vector3(2.0, 0.95, 1.4))
	else:
		_shot(o + Vector3(0.6 + _set_t * 0.04, 3.2, 6.6), o + Vector3(0.4, 0.8, 1.2))


func _pose_gate_rain(o: Vector3) -> void:
	# She walks out of the gate with her friend under one umbrella, head down; his place by the gate is empty.
	him.visible = false
	var f := _friends[0]
	f.visible = true
	var x := 0.5 - _set_t * 0.55
	_stand_at(her, o + Vector3(x, 0.12, 2.6), -PI * 0.5)
	_stand_at(f, o + Vector3(x, 0.12, 2.0), -PI * 0.5)
	_walk_cycle(her, 0.6, 0.0)
	_walk_cycle(f, 0.6, 0.5)
	(her.get_node("Torso/Head") as Node3D).rotation.x = 0.4
	(her.get_node("Torso/ArmL") as Node3D).rotation.x = -1.9  # a hand over her eyes
	(f.get_node("Torso/ArmL") as Node3D).rotation = Vector3(-0.3, 0, -1.3)  # arm around her
	(f.get_node("Torso/ArmR") as Node3D).rotation.x = -2.6     # holding the umbrella up
	_umbrella.visible = true
	_umbrella.position = o + Vector3(x, 1.0, 2.3)
	_shot(o + Vector3(x - 3.5, 1.6, 8.5), o + Vector3(x - 0.8, 1.1, 2.4))


func _pose_court(o: Vector3, kind: String, m: Dictionary, b: Dictionary, delta: float) -> void:
	# Under the covered court: he directs, the cameraman films two actors. Out in the rain past the court's
	# edge, she walks away with her friend under the umbrella.
	_stand_at(him, o + Vector3(0.2, 0, 3.2), PI)
	(him.get_node("Torso/ArmL") as Node3D).rotation.x = -1.1   # the script in his hand
	var cm: Node3D = _crew[0]
	cm.visible = true
	_stand_at(cm, o + Vector3(-1.3, 0, 2.2), PI)
	(cm.get_node("Torso/ArmR") as Node3D).rotation.x = -2.6
	(cm.get_node("Torso/ArmL") as Node3D).rotation.x = -1.4
	for i in 2:
		var a: Node3D = _crew[i + 1]
		a.visible = true
		_stand_at(a, o + Vector3(-0.7 + i * 1.4, 0, -1.4), PI * 0.5 if i == 0 else -PI * 0.5)
		(a.get_node("Torso/ArmR") as Node3D).rotation.x = -0.5 + sin(_t * 2.0 + i) * 0.25
	var f := _friends[0]
	var leaving := kind in ["look", "freeze"]
	f.visible = leaving
	her.visible = leaving
	if leaving:
		_walk_off += delta
		var p := o + Vector3(13.5 + _walk_off * 0.15, 0, 1.0 + _walk_off * 0.55)
		_stand_at(her, p, 0.3)
		_stand_at(f, p + Vector3(0.6, 0, 0), 0.3)
		_walk_cycle(her, 0.6, 0.0)
		_walk_cycle(f, 0.6, 0.5)
		(her.get_node("Torso/Head") as Node3D).rotation.x = 0.4
		_umbrella.visible = true
		_umbrella.position = p + Vector3(0.3, 1.0, 0)
	var actors := o + Vector3(0, 1.0, -1.4)
	match kind:
		"look":
			var look := float(m.get("meter", 0.0))
			(him.get_node("Torso/Head") as Node3D).rotation.y = -1.2 * look
			var target := actors.lerp(her.position + Vector3(0, 1.0, 0), look)
			_shot(o + Vector3(-0.6, 1.6, 6.2), target)
		"freeze":
			var t := float(m.get("t", 0.0))
			(him.get_node("Torso/Head") as Node3D).rotation.y = -1.2
			if t < float(b.get("sec", 6.0)) * 0.5:
				_shot(o + Vector3(1.15, 1.2, 2.1), o + Vector3(0.2, 1.1, 3.2))   # his face, still
			else:
				_shot(o + Vector3(0.6, 1.5, 3.9), her.position + Vector3(0, 0.8, 0)) # what he sees
		_:
			_shot(o + Vector3(7.5 - _set_t * 0.1, 3.6, 11.0), o + Vector3(0, 1.0, 0.5))


func _pose_house(o: Vector3, kind: String, m: Dictionary, speaker: String) -> void:
	# In front of a house's gate on the next shooting day. They talk face to face, then hold each other.
	var close := 0.0
	var idx := int(m.get("beat", 0)) - _set_beat
	if kind == "together":
		close = float(m.get("meter", 0.0))
	elif idx >= 3:
		close = 1.0
	var gap := lerpf(0.95, 0.5, close)
	_stand_at(him, o + Vector3(-gap * 0.5, 0, 1.2), PI * 0.5)
	_stand_at(her, o + Vector3(gap * 0.5, 0, 1.2), -PI * 0.5)
	if close > 0.0:
		for p: Node3D in [him, her]:
			(p.get_node("Torso/ArmL") as Node3D).rotation = Vector3(-1.0 * close, 0, -0.25 * close)
			(p.get_node("Torso/ArmR") as Node3D).rotation = Vector3(-1.0 * close, 0, 0.25 * close)
			(p.get_node("Torso/Head") as Node3D).rotation = Vector3(0.2 * close, 0, (0.25 if p == him else -0.25) * close)
		her.position.y = sin(_t * 3.0) * 0.008 * close   # sobbing a little
	else:
		(her.get_node("Torso/Head") as Node3D).rotation.x = 0.25
	# the crew rests down the street
	for i in 3:
		var c: Node3D = _crew[i]
		c.visible = true
		_stand_at(c, o + Vector3(7.0 + i * 0.8, 0, 2.6 - i * 0.3), -PI * 0.6)
	var last := kind == "narrate" and idx > 0
	if last:
		var up := minf(1.0, float(m.get("t", 0.0)) / 8.0)
		_shot(o + Vector3(0.2, 1.4 + up * 3.0, 4.6 + up * 2.0), o + Vector3(0, 1.0 + up * 0.8, 1.0))
	elif kind == "dialogue" and speaker != "" and close < 0.5:
		var from := Vector3(1.5, 1.4, 2.2) if speaker == "him" else Vector3(-1.5, 1.4, 2.2)
		_shot(o + from, o + Vector3(-0.3 if speaker == "him" else 0.3, 1.05, 1.2))
	else:
		_shot(o + Vector3(0.6, 1.5, 4.6 - close * 0.6), o + Vector3(0, 0.95, 1.2))


# ------------------------------------------------------------------ weather

## Weather per beat ("clear", "overcast", "rain", "clearing"): greys the set's light and lets it rain.
func _apply_weather(w: String, m: Dictionary, b: Dictionary, delta: float) -> void:
	var grey := 0.0
	match w:
		"rain":
			grey = 1.0
		"overcast":
			grey = 0.8
		"clearing":
			var total := float(b.get("sec", NARRATE_SEC)) * maxi(1, (b.get("lines", []) as Array).size())
			grey = clampf(1.0 - float(m.get("t", 0.0)) / (total * 0.6), 0.0, 1.0) * 0.8
	_grey = grey if _cut else lerpf(_grey, grey, 1.0 - exp(-3.0 * delta))
	var g := _grey
	_env.background_color = (_base.bg as Color).lerp(Color("5f6977"), g)
	_env.fog_light_color = _env.background_color
	Cine.sky(_env, _env.background_color)
	_env.ambient_light_color = (_base.amb as Color).lerp(Color("a2acba"), g)
	_sun.light_color = (_base.sun as Color).lerp(Color("b8c2cf"), g)
	_sun.light_energy = lerpf(float(_base.energy), 0.12, g)
	_sun.shadow_enabled = g < 0.45   # an overcast sky casts no hard shadows
	_env.ambient_light_energy = lerpf(float(_base.amb_e), 0.75, g)
	_env.adjustment_saturation = lerpf(0.88, 0.55, g)
	_rain.emitting = w == "rain" or (w == "clearing" and g > 0.55)
	# Rain falls outdoors only: beside the classroom's windows, past the covered court's roof.
	match GEOM.get(_set, _set):
		"classroom":
			_rain.global_position = origin(_set) + Vector3(-17.5, 6, 0)
		"film_court":
			_rain.global_position = origin(_set) + Vector3(23.0, 6, 2)
		_:
			_rain.global_position = cam.global_position + (-cam.global_basis.z) * 5.0 + Vector3(0, 6, 0)


# ------------------------------------------------------------------ puppet helpers

func _reset_limbs(p: Node3D) -> void:
	p.visible = true
	p.rotation = Vector3.ZERO
	for n in ["LegL", "LegR", "Torso/ArmL", "Torso/ArmR", "Torso/Head"]:
		(p.get_node(n) as Node3D).rotation = Vector3.ZERO


func _stand_at(p: Node3D, at: Vector3, yaw: float) -> void:
	p.position = at
	p.rotation.y = yaw


## Sit: hips on a seat about 0.45 m high, legs forward. `yaw` 0 faces +Z.
func _sit(p: Node3D, at: Vector3, yaw: float) -> void:
	p.position = at + Vector3(0, 0.05, 0)
	p.rotation.y = yaw
	(p.get_node("LegL") as Node3D).rotation.x = -1.45
	(p.get_node("LegR") as Node3D).rotation.x = -1.45


func _walk_cycle(p: Node3D, amt: float, phase: float) -> void:
	var s := sin(_t * 8.0 + phase) * 0.55 * amt
	(p.get_node("LegL") as Node3D).rotation.x = s
	(p.get_node("LegR") as Node3D).rotation.x = -s
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -s * 0.7
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = s * 0.7
	p.position.y += absf(sin(_t * 8.0 + phase)) * 0.03


func _shot(from: Vector3, at: Vector3) -> void:
	_cam_goal = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)


func _puppet(look: Dictionary) -> Node3D:
	var p := CharacterBuilder.build_look(look)
	p.scale = Vector3.ONE * AGE_SCALE
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	add_child(p)
	return p


# ------------------------------------------------------------------ light and air per set

func _light_for(set_name: String) -> void:
	var bg := Color("f2c38f")
	var amb := Color("ffd9b0")
	var sun := Color("ffe2b8")
	var energy := 1.2
	var rot := Vector3(-40, 30, 0)
	var fog := 0.006
	var amb_e := 0.5
	match set_name if set_name in OWN_LIGHT else GEOM.get(set_name, set_name):
		"her_home":
			bg = Color("f4e6d4")
			amb = Color("fff0dc")
			sun = Color("fff0d0")
			energy = 1.0
			rot = Vector3(-40, 20, 0)
		"her_home_movie":
			bg = Color("141a2e")
			amb = Color("4a5a90")
			sun = Color("8090c0")
			energy = 0.05
			amb_e = 0.25
		"her_home_evening":
			bg = Color("f0a070")
			amb = Color("ffc49a")
			sun = Color("ffb070")
			energy = 1.2
			rot = Vector3(-12, -60, 0)
		"noche_buena":
			bg = Color("0b0f2a")
			amb = Color("6a5aa8")
			sun = Color("b8c4ff")
			energy = 0.28
			amb_e = 0.32
			rot = Vector3(-40, 160, 0)
			fog = 0.005
		"simbang_gabi":   # half past four: deep blue overhead, pink along the roofs, mist in the street
			bg = Color("8d6f9e")
			amb = Color("a99ad6")
			sun = Color("ffc0c8")
			energy = 0.45
			amb_e = 0.45
			rot = Vector3(-18, -70, 0)
			fog = 0.011
		"capsule_garden":
			bg = Color("161a3a")
			amb = Color("5a64a8")
			sun = Color("aab8ff")
			energy = 0.35
			amb_e = 0.35
			rot = Vector3(-35, 150, 0)
			fog = 0.004
		"cinema":
			bg = Color("0b0b12")
			amb = Color("3a3f60")
			energy = 0.0
			amb_e = 0.2
		"mall", "food_court":
			bg = Color("e9e2d6")
			amb = Color("fff2e0")
			sun = Color("fff6e8")
			energy = 0.7
			amb_e = 0.45
			rot = Vector3(-70, 10, 0)
		"online_class":
			bg = Color("20243a")
			amb = Color("c9b7ff")
			sun = Color("ffd59a")
			energy = 0.7
			rot = Vector3(-55, 20, 0)
		"classroom":
			bg = Color("dfeee8")
			amb = Color("fff2dc")
			sun = Color("fff0d0")
			energy = 1.3
			rot = Vector3(-35, -60, 0)
		"school_gate":
			bg = Color("f5cf98")
			amb = Color("ffe0b8")
			sun = Color("ffcf8a")
			energy = 1.4
			rot = Vector3(-28, -110, 0)
		"sidewalk_sunset":
			bg = Color("f59a6b")
			amb = Color("ffb08a")
			sun = Color("ff9a52")
			energy = 1.8
			rot = Vector3(-8, -90, 0)  # low sun at the end of the road (+X)
			fog = 0.018
		"house_gate":
			bg = Color("f2a77a")   # the evening after the rain
			amb = Color("ffc49a")
			sun = Color("ffb070")
			energy = 1.5
			rot = Vector3(-10, -70, 0)
			fog = 0.012
		"film_court":
			bg = Color("dfe6ee")
			amb = Color("eef2f6")
			energy = 1.0
			rot = Vector3(-50, -30, 0)
		"alley_gate":
			bg = Color("2e3463")
			amb = Color("6f78c0")
			sun = Color("8c96e0")
			energy = 0.3
			rot = Vector3(-50, 40, 0)
			fog = 0.02
			amb_e = 0.28
	_base = {"bg": bg, "amb": amb, "sun": sun, "energy": energy, "amb_e": amb_e}
	_env.background_color = bg
	Cine.sky(_env, bg)
	_env.ambient_light_color = amb
	_env.ambient_light_energy = amb_e
	_env.fog_light_color = bg
	_env.fog_density = fog
	_sun.light_color = sun
	_sun.light_energy = energy
	_sun.rotation_degrees = rot
	if set_name == "simbang_gabi":
		_dawn_sky()


func _dawn_sky() -> void:
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color("1f3274")
	sky.sky_horizon_color = Color("ff9fae")
	sky.sky_curve = 0.3
	_env.fog_sky_affect = 0.1


# ------------------------------------------------------------------ building

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	her = _puppet(CharacterBuilder.her_memory_look())
	him = _puppet(CharacterBuilder.LOOKS["him"])
	Cine.add_face(her, CharacterBuilder.LOOKS["her"].skin)
	her.set_meta("long_hair", true)
	Cine.add_face(him, CharacterBuilder.LOOKS["him"].skin)
	var ate_look := CharacterBuilder.random_look(7311)
	ate_look.long_hair = true
	ate_look.shirt = Color("f4f1ea")
	ate_look.trim = Color("6c8fd6")
	_ate = _puppet(ate_look)
	for sd in [5150, 9021]:
		var fl := CharacterBuilder.random_look(sd)
		fl.long_hair = true
		fl.hair = Color("1d1712")
		_friends.append(_puppet(fl))
	_scooter = _scooter_model()
	add_child(_scooter)
	for sd in [6021, 3307, 8814]:
		var cl := CharacterBuilder.random_look(sd)
		cl.hair = Color("1d1712")
		_crew.append(_puppet(cl))
	# the cameraman's camera, on his raised right arm
	var cam_box := _box(_crew[0].get_node("Torso/ArmR"), Vector3(0, -0.55, 0.05), Vector3(0.18, 0.22, 0.36), Color("2b2b30"))
	cam_box.rotation.x = PI * 0.5
	_box(cam_box, Vector3(0, -0.2, 0), Vector3(0.1, 0.1, 0.1), Color("6b6f78"))
	_umbrella = Node3D.new()
	_box(_umbrella, Vector3(0, 0.45, 0), Vector3(0.03, 0.9, 0.03), Color("3a3f4b"))
	_box(_umbrella, Vector3(0, 0.95, 0), Vector3(1.5, 0.08, 1.5), Color("4f7fd0"))
	_box(_umbrella, Vector3(0, 1.0, 0), Vector3(1.0, 0.08, 1.0), Color("4f7fd0").lightened(0.1))
	add_child(_umbrella)
	_phone = _box(self, Vector3.ZERO, Vector3(0.08, 0.14, 0.015), Color("cfe6ff"), 1.5)
	_rain = GPUParticles3D.new()
	_rain.amount = 700 if GraphicsQuality.current() == GraphicsQuality.SMOOTH else 1400   # half the drops on the lowest setting
	_rain.lifetime = 0.9
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-14, -12, -14), Vector3(28, 16, 28))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11, 0.5, 11)
	pm.direction = Vector3(0.08, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.42, 0.012)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.85, 0.9, 1.0, 0.35)
	drop.material = dm
	_rain.draw_pass_1 = drop
	_rain.emitting = false
	add_child(_rain)
	for set_name in PLACES:
		var n := Node3D.new()
		n.name = "Set_" + set_name
		n.visible = false
		add_child(n)
		_sets[set_name] = n
	_build_online(_sets.online_class, origin("online_class"))
	_build_classroom(_sets.classroom, origin("classroom"))
	_build_gate(_sets.school_gate, origin("school_gate"))
	_build_sidewalk(_sets.sidewalk_sunset, origin("sidewalk_sunset"))
	_build_alley(_sets.alley_gate, origin("alley_gate"))
	_build_court(_sets.film_court, origin("film_court"))
	_build_house_gate(_sets.house_gate, origin("house_gate"))
	_build_her_home(_sets.her_home, origin("her_home"))
	_build_cinema(_sets.cinema, origin("cinema"))
	_build_mall(_sets.mall, origin("mall"))
	_build_food_court(_sets.food_court, origin("food_court"))
	_build_garden(_sets.capsule_garden, origin("capsule_garden"))
	_build_noche(_sets.noche_buena, origin("noche_buena"))
	for i in PLACES.size():
		var place: String = PLACES[i]
		var night := place in ["alley_gate", "capsule_garden", "noche_buena"]
		(_sets[place] as Node3D).add_child(CineScenery.make(origin(place), {
			"ground": Color("7fa85a") if not night else Color("3a4a3a"),
			"road": {"axis": "x", "at": -27.0, "len": 120.0}, "cars": 7, "night": night,
			"trees": 26, "blocks": 14, "clouds": 8, "radius": 44.0, "seed": 300 + i * 17,
			"clear": [Rect2(-20.0, -20.0, 40.0, 40.0)]}))
	for kind in ["cat", "chick"]:
		# Loaded by path: a typed PetActor reference would pull GameState into the headless tests.
		var parts: Array = load("res://scripts/store/pet_actor.gd")._build(kind)
		var pet: Node3D = parts[0]
		pet.set_meta("tail", parts[1])
		pet.visible = false
		add_child(pet)
		if kind == "cat":
			_cat = pet
		else:
			_chick = pet
	for which in ["queenchie", "queenie"]:
		var parts := ShihTzuModel.build(which)
		var dog: Node3D = parts[0]
		dog.set_meta("tail", parts[1])
		dog.visible = false
		add_child(dog)
		_dogs.append(dog)
	for dog in _dogs:
		_santa_hat(dog, Vector3(0, 24.0, 6.5) * ShihTzuModel.VS, 0.24)
	_santa_hat(_cat, Vector3(0, 11.0, 5.0) * 0.0625, 0.22)   # PetActor voxels (by path, see above)
	_santa_hat(_chick, Vector3(-0.5, 7.6, 0.4) * 0.0625, 0.14)
	_phone2 = _box(self, Vector3.ZERO, Vector3(0.14, 0.08, 0.015), Color("ffd6e6"), 1.5)
	for i in 7:
		var ff := _box(self, Vector3.ZERO, Vector3(0.05, 0.05, 0.05), Color("fff3a0"), 4.0)
		ff.visible = false
		_fireflies.append(ff)
	cam = Camera3D.new()
	cam.name = "ChapterCam"   # (VIEW log lines name the camera)
	cam.fov = 45.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 12.0
	attrs.dof_blur_far_transition = 10.0
	attrs.dof_blur_amount = 0.06
	cam.attributes = attrs
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.5
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.95
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.12
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	_env.ssao_enabled = true
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.88
	_env.adjustment_contrast = 1.05
	GraphicsQuality.apply_env(_env, GraphicsQuality.current(), true)
	cam.environment = _env
	add_child(cam)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 40.0
	_sun.visible = false
	add_child(_sun)


func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s_%.1f" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


## A box with its center at `pos` (relative to `parent`).
func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi


## A box from corner `a` to corner `b`.
func _span(parent: Node3D, a: Vector3, b: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	return _box(parent, (a + b) * 0.5, (b - a).abs(), c, glow)


func _sign(parent: Node3D, pos: Vector3, text: String, size: int, c: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = c
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	parent.add_child(l)
	return l


func _lamp(parent: Node3D, pos: Vector3, c: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	parent.add_child(l)


## One bedroom of the online-class set: floor, walls, a window, a bed, a desk with a laptop, a chair.
func _bedroom(n: Node3D, o: Vector3, cx: float, wall: Color, floor_c: Color, bed: Color, sticker: Color) -> void:
	_span(n, o + Vector3(cx - 2.9, -0.1, -3.0), o + Vector3(cx + 2.9, 0, 2.6), floor_c)
	_span(n, o + Vector3(cx - 2.9, 0, -3.2), o + Vector3(cx + 2.9, 3.0, -3.0), wall)
	var win := _span(n, o + Vector3(cx - 0.8, 1.3, -2.99), o + Vector3(cx + 0.8, 2.4, -2.95), Color("9fd0f0"), 0.6)
	var wm := (win.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	win.material_override = wm
	_windows.append(wm)
	_span(n, o + Vector3(cx - 0.85, 1.85, -2.94), o + Vector3(cx + 0.85, 1.9, -2.92), Color("f4f1ea"))
	_span(n, o + Vector3(cx - 0.03, 1.3, -2.94), o + Vector3(cx + 0.03, 2.4, -2.92), Color("f4f1ea"))
	# bed in the back corner
	var bx := cx - 1.9 if cx < 0 else cx + 1.9
	_span(n, o + Vector3(bx - 0.8, 0, -3.0), o + Vector3(bx + 0.8, 0.45, -0.9), Color("8a5a3a"))
	_span(n, o + Vector3(bx - 0.75, 0.45, -2.95), o + Vector3(bx + 0.75, 0.6, -0.95), bed)
	_span(n, o + Vector3(bx - 0.55, 0.6, -2.9), o + Vector3(bx + 0.55, 0.75, -2.5), Color("f4f4f4"))
	# desk, laptop (the lid faces the camera, with a sticker), chair
	_span(n, o + Vector3(cx - 0.8, 0.72, -0.95), o + Vector3(cx + 0.8, 0.78, -0.25), Color("c49a62"))
	for lx in [-0.72, 0.72]:
		_span(n, o + Vector3(cx + lx - 0.04, 0, -0.9), o + Vector3(cx + lx + 0.04, 0.72, -0.3), Color("9a7448"))
	_span(n, o + Vector3(cx - 0.22, 0.78, -0.85), o + Vector3(cx + 0.22, 0.8, -0.55), Color("3a3f4b"))
	_span(n, o + Vector3(cx - 0.22, 0.8, -0.52), o + Vector3(cx + 0.22, 1.08, -0.5), Color("3a3f4b"))
	_span(n, o + Vector3(cx - 0.21, 0.81, -0.535), o + Vector3(cx + 0.21, 1.07, -0.525), Color("cfe6ff"), 1.5)
	_box(n, o + Vector3(cx + 0.06, 0.96, -0.495), Vector3(0.08, 0.08, 0.01), sticker)
	_lamp(n, o + Vector3(cx, 1.2, -0.9), Color("cfe6ff"), 0.6, 2.0)
	_span(n, o + Vector3(cx - 0.25, 0.4, -1.55), o + Vector3(cx + 0.25, 0.45, -1.1), Color("2b2b30"))
	_span(n, o + Vector3(cx - 0.25, 0.45, -1.62), o + Vector3(cx + 0.25, 1.05, -1.55), Color("2b2b30"))
	_span(n, o + Vector3(cx - 0.03, 0, -1.36), o + Vector3(cx + 0.03, 0.4, -1.3), Color("6b6f78"))
	_lamp(n, o + Vector3(cx, 2.7, 0.0), Color("ffd59a"), 1.2, 6.0)


func _build_online(n: Node3D, o: Vector3) -> void:
	_bedroom(n, o, -3.0, Color("6f8fb0"), Color("a07a55"), Color("3f6fb0"), Color("59c3ff"))
	_bedroom(n, o, 3.0, Color("f2c6d0"), Color("e8d9c4"), Color("f29ab6"), Color("ff5c93"))
	_span(n, o + Vector3(-0.15, 0, -3.2), o + Vector3(0.15, 3.0, 2.6), Color("eae4d8"))     # the wall between
	_span(n, o + Vector3(-6.1, 0, -3.2), o + Vector3(-5.9, 3.0, 2.6), Color("5d7a98"))
	_span(n, o + Vector3(5.9, 0, -3.2), o + Vector3(6.1, 3.0, 2.6), Color("e4b3bf"))
	_sign(n, o + Vector3(-3.0, 2.75, -2.95), "Room 1", 26, Color("dfe8ff"))
	_sign(n, o + Vector3(3.0, 2.75, -2.95), "Room 2", 26, Color("fff0f4"))


## A classic classroom armchair (seat, backrest, writing tablet on the right arm, metal legs).
func _armchair(n: Node3D, at: Vector3, yaw_back: float) -> void:
	var wood := Color("b36a35")
	var bz := 0.25 * yaw_back
	_span(n, at + Vector3(-0.23, 0.4, -0.22), at + Vector3(0.23, 0.45, 0.22), wood)
	_span(n, at + Vector3(-0.23, 0.45, bz - 0.03), at + Vector3(0.23, 0.95, bz + 0.03), wood)
	_span(n, at + Vector3(0.18, 0.66, -0.3 * yaw_back - 0.2), at + Vector3(0.42, 0.7, -0.3 * yaw_back + 0.2), wood)
	for lx in [-0.2, 0.2]:
		for lz in [-0.18, 0.18]:
			_span(n, at + Vector3(lx - 0.02, 0, lz - 0.02), at + Vector3(lx + 0.02, 0.4, lz + 0.02), Color("5b6068"))


func _build_classroom(n: Node3D, o: Vector3) -> void:
	_span(n, o + Vector3(-5.5, -0.1, -4.2), o + Vector3(5.5, 0, 4.2), Color("d8d0bf"))
	for i in range(-5, 6):
		_span(n, o + Vector3(i - 0.01, 0, -4.2), o + Vector3(i + 0.01, 0.005, 4.2), Color("c8bfac"))
	_span(n, o + Vector3(-5.5, 0, -4.4), o + Vector3(5.5, 3.4, -4.2), Color("d9e7c8"))
	_span(n, o + Vector3(-5.5, 0, -4.19), o + Vector3(5.5, 0.9, -4.17), Color("b9c9a6"))
	_span(n, o + Vector3(5.5, 0, -4.4), o + Vector3(5.7, 3.4, 4.2), Color("d9e7c8"))
	# window wall (-X): open jalousie windows with the day outside
	_span(n, o + Vector3(-5.7, 0, -4.4), o + Vector3(-5.5, 1.0, 4.2), Color("b9c9a6"))
	_span(n, o + Vector3(-5.7, 2.6, -4.4), o + Vector3(-5.5, 3.4, 4.2), Color("d9e7c8"))
	for z in range(-4, 5, 2):
		_span(n, o + Vector3(-5.7, 1.0, z - 0.1), o + Vector3(-5.5, 2.6, z + 0.1), Color("d9e7c8"))
	_span(n, o + Vector3(-6.4, 0.8, -4.4), o + Vector3(-6.3, 2.8, 4.2), Color("bfe3f2"), 0.5)
	for y in [1.2, 1.5, 1.8, 2.1, 2.4]:
		_span(n, o + Vector3(-5.62, y, -4.0), o + Vector3(-5.58, y + 0.05, 4.0), Color("e9f0f5"))
	_span(n, o + Vector3(-3.2, 1.0, -4.18), o + Vector3(3.2, 2.5, -4.15), Color("2f5d43"))
	_span(n, o + Vector3(-3.3, 0.95, -4.18), o + Vector3(3.3, 1.0, -4.05), Color("8a5a3a"))
	_sign(n, o + Vector3(0, 2.05, -4.12), "Face-to-face classes: Day 1", 40, Color("f2f2e8"))
	_sign(n, o + Vector3(0, 1.55, -4.12), "Welcome back, Grade 11!", 30, Color("ffe9a0"))
	_span(n, o + Vector3(-0.8, 0, -3.6), o + Vector3(0.8, 0.8, -3.0), Color("7a5134"))
	for cx in [-1.0, 0.5, 2.0, 3.5]:
		for cz in [-1.6, 0.0, 1.6, 3.0]:
			if Vector2(cx, cz).distance_to(Vector2(2.0, 1.6)) < 0.1:
				_armchair(n, o + Vector3(cx, 0, cz), 1.0)  # his chair
			elif cx > -0.5 or cz > 1.0:
				_armchair(n, o + Vector3(cx, 0, cz), 1.0)
	_span(n, o + Vector3(-5.45, 2.6, 0.5), o + Vector3(-5.35, 2.9, 1.0), Color("f4f4f4"))  # wall fan


func _build_gate(n: Node3D, o: Vector3) -> void:
	# road along X, sidewalks both sides
	_span(n, o + Vector3(-30, -0.1, 3.8), o + Vector3(30, 0, 10.2), Color("4a4d55"))
	for x in range(-30, 30, 3):
		_span(n, o + Vector3(x, 0, 6.95), o + Vector3(x + 1.5, 0.01, 7.05), Color("e9e2c8"))
	_span(n, o + Vector3(-30, -0.1, 1.0), o + Vector3(30, 0.12, 3.8), Color("bdb6a6"))
	_span(n, o + Vector3(-30, -0.1, 10.2), o + Vector3(30, 0.12, 13.0), Color("bdb6a6"))
	_span(n, o + Vector3(-30, -0.1, -12), o + Vector3(30, 0, 1.0), Color("9fb07a"))
	# school wall with the gate, the school's name on the arch
	for side in [-1, 1]:
		var x0: float = 2.0 * side
		_span(n, o + Vector3(minf(x0, 30.0 * side), 0, 0.6), o + Vector3(maxf(x0, 30.0 * side), 2.2, 1.0), Color("f1e4c4"))
		_span(n, o + Vector3(minf(x0, 30.0 * side), 2.2, 0.55), o + Vector3(maxf(x0, 30.0 * side), 2.35, 1.05), Color("2f7d4f"))
		_span(n, o + Vector3(x0 - 0.3, 0, 0.5), o + Vector3(x0 + 0.3, 3.6, 1.1), Color("e9dcbc"))
	_span(n, o + Vector3(-2.3, 3.2, 0.55), o + Vector3(2.3, 3.9, 1.05), Color("2f7d4f"))
	_sign(n, o + Vector3(0, 3.55, 1.08), "ELECTRUM COLLEGE", 46, Color("ffe9a0"))
	for gx in [-1.6, -1.2, -0.8, 0.8, 1.2, 1.6]:
		_span(n, o + Vector3(gx - 0.03, 0, 0.75), o + Vector3(gx + 0.03, 2.0, 0.85), Color("3a3f4b"))
	# the school building behind
	_span(n, o + Vector3(-14, 0, -10), o + Vector3(14, 7.5, -4), Color("efe2c2"))
	_span(n, o + Vector3(-14.2, 7.5, -10.2), o + Vector3(14.2, 7.8, -3.8), Color("2f7d4f"))
	for floor_y in [1.2, 3.8]:
		for wx in range(-12, 13, 3):
			_span(n, o + Vector3(wx - 0.8, floor_y, -3.99), o + Vector3(wx + 0.8, floor_y + 1.6, -3.95), Color("9fc3d8"), 0.15)
	# the footbridge over the road, right beside the gate (he waits under it)
	var steel := Color("2f7d6d")
	var fx := 3.6
	_span(n, o + Vector3(fx - 0.8, 5.0, 1.4), o + Vector3(fx + 0.8, 5.2, 12.4), steel)
	for side in [-1, 1]:
		_span(n, o + Vector3(fx + 0.75 * side - 0.04, 5.2, 1.4), o + Vector3(fx + 0.75 * side + 0.04, 6.2, 12.4), steel.lightened(0.2))
	_span(n, o + Vector3(fx - 0.8, 5.25, 1.45), o + Vector3(fx + 0.8, 6.1, 1.5), steel.lightened(0.2))
	for pz in [1.8, 12.0]:
		for px in [-0.6, 0.6]:
			_span(n, o + Vector3(fx + px - 0.15, 0, pz - 0.15), o + Vector3(fx + px + 0.15, 5.0, pz + 0.15), steel.darkened(0.2))
	# stairs going down toward +X on both sides
	for st in 14:
		var sx := fx + 0.8 + st * 0.3
		var sy := 5.0 - st * 0.36
		for sz in [1.6, 12.2]:
			_span(n, o + Vector3(sx, sy - 0.08, sz - 0.6), o + Vector3(sx + 0.3, sy, sz + 0.6), steel)
	_span(n, o + Vector3(fx - 0.82, 5.3, 6.0), o + Vector3(fx - 0.8, 6.0, 9.0), Color("f4f1ea"))
	_sign(n, o + Vector3(fx - 0.85, 5.65, 7.5), "SAFETY FIRST: USE THE FOOTBRIDGE", 22, Color("2f5d43"), -PI * 0.5)
	# shops across the road
	var shop_cols := [Color("f3c7c0"), Color("cfe3d6"), Color("f4e9c9"), Color("d8e2ef")]
	for i in 6:
		var sx2 := -14.0 + i * 5.0
		_span(n, o + Vector3(sx2, 0, 13.0), o + Vector3(sx2 + 4.6, 3.2 + (i % 2) * 0.8, 17.0), shop_cols[i % 4])
		_span(n, o + Vector3(sx2 - 0.1, 2.6, 12.4), o + Vector3(sx2 + 4.7, 2.7, 13.1), Color("b5452f"))
	for x in [-10.0, 0.0 - 6.0, 12.0]:
		_span(n, o + Vector3(x - 0.1, 0, 3.5), o + Vector3(x + 0.1, 6.5, 3.7), Color("8c8c8c"))


func _acacia(n: Node3D, at: Vector3) -> void:
	var bark := Color("5a4430")
	_span(n, at + Vector3(-0.35, 0, -0.35), at + Vector3(0.35, 3.0, 0.35), bark)
	_span(n, at + Vector3(-1.6, 2.8, -0.25), at + Vector3(0.2, 3.3, 0.25), bark)
	_span(n, at + Vector3(-0.2, 2.9, -0.25), at + Vector3(1.8, 3.4, 0.25), bark)
	_span(n, at + Vector3(-0.25, 3.0, -1.5), at + Vector3(0.25, 3.5, 0.2), bark)
	var greens := [Color("3f6b34"), Color("4a7a3a"), Color("365e2d")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 4.6)
		var c := Vector3(cos(a) * r, 3.9 + rng.randf_range(-0.3, 0.5), sin(a) * r * 0.75)
		var w := rng.randf_range(2.4, 3.6)
		_box(n, at + c, Vector3(w, rng.randf_range(0.6, 1.0), w * 0.8), greens[i % 3])


func _stall(n: Node3D, at: Vector3, name_text: String, top: Color) -> void:
	_span(n, at + Vector3(-0.8, 0, -0.45), at + Vector3(0.8, 0.95, 0.45), Color("c49a62"))
	_span(n, at + Vector3(-0.85, 0.95, -0.5), at + Vector3(0.85, 1.0, 0.5), Color("e6e1d2"))
	_box(n, at + Vector3(-0.3, 1.08, 0), Vector3(0.5, 0.15, 0.35), Color("8a8f98"))
	_box(n, at + Vector3(0.35, 1.1, 0), Vector3(0.3, 0.2, 0.3), Color("f29b5b"))
	_span(n, at + Vector3(-0.03, 1.0, -0.03), at + Vector3(0.03, 2.3, 0.03), Color("6b6f78"))
	_box(n, at + Vector3(0, 2.35, 0), Vector3(2.2, 0.12, 2.0), top)
	_box(n, at + Vector3(0, 2.36, 0), Vector3(0.75, 0.13, 2.02), Color("f4f1ea"))
	_sign(n, at + Vector3(0, 1.4, 0.48), name_text, 26, Color("fff4d6"))
	_lamp(n, at + Vector3(0, 2.0, 0.3), Color("ffcf7a"), 0.8, 3.5)


func _build_sidewalk(n: Node3D, o: Vector3) -> void:
	_span(n, o + Vector3(-40, -0.1, 3.0), o + Vector3(60, 0, 9.0), Color("4a4d55"))
	for x in range(-40, 60, 3):
		_span(n, o + Vector3(x, 0, 5.95), o + Vector3(x + 1.5, 0.01, 6.05), Color("e9e2c8"))
	_span(n, o + Vector3(-40, -0.1, 0.6), o + Vector3(60, 0.12, 3.0), Color("bdb6a6"))
	_span(n, o + Vector3(-40, -0.1, 2.85), o + Vector3(60, 0.16, 3.0), Color("e6e1d2"))
	_span(n, o + Vector3(-40, -0.1, -10), o + Vector3(60, 0, 0.6), Color("8f9a6a"))
	_span(n, o + Vector3(-40, -0.1, 9.0), o + Vector3(60, 0.12, 11.0), Color("bdb6a6"))
	# a low painted fence and houses behind, posts with wires along the road
	var walls := [Color("f1d7a8"), Color("cfe3d6"), Color("f3c7c0"), Color("d8e2ef"), Color("f4e9c9")]
	for i in 12:
		var hx := -36.0 + i * 8.0
		_span(n, o + Vector3(hx, 0, -8.0), o + Vector3(hx + 6.5, 3.0 + (i % 3) * 0.7, -2.5), walls[i % walls.size()])
		_span(n, o + Vector3(hx - 0.2, 3.0 + (i % 3) * 0.7, -8.2), o + Vector3(hx + 6.7, 3.3 + (i % 3) * 0.7, -2.3), Color("b5452f") if i % 2 == 0 else Color("2f6f8f"))
	_span(n, o + Vector3(-40, 0, 0.4), o + Vector3(60, 0.9, 0.55), Color("e9dcbc"))
	for i in 12:
		var px := -36.0 + i * 8.5
		_span(n, o + Vector3(px - 0.1, 0, 2.7), o + Vector3(px + 0.1, 6.0, 2.9), Color("8c8c8c"))
		_span(n, o + Vector3(px - 0.5, 5.6, 2.75), o + Vector3(px + 0.5, 5.7, 2.85), Color("6b6f78"))
	for wy in [5.75, 5.45]:
		_span(n, o + Vector3(-40, wy, 2.79), o + Vector3(60, wy + 0.02, 2.81), Color("2b2b30"))
	_acacia(n, o + Vector3(4.0, 0, -0.6))
	_stall(n, o + Vector3(-5.0, 0, 1.0), "FISHBALL", Color("d8352f"))
	_stall(n, o + Vector3(11.0, 0, 1.0), "KWEK-KWEK", Color("2f9a52"))
	_stall(n, o + Vector3(21.0, 0, 1.0), "PALAMIG", Color("4f7fd0"))
	# the sun going down at the end of the road
	_box(n, o + Vector3(85, 7, 4), Vector3(9, 9, 1), Color("ffd27a"), 3.0).rotation.y = PI * 0.5


func _build_alley(n: Node3D, o: Vector3) -> void:
	_span(n, o + Vector3(-1.7, -0.1, -22), o + Vector3(1.7, 0, 6), Color("8f8a80"))
	var cols := [Color("c9b9a0"), Color("b8c4b0"), Color("c7a99a"), Color("a9b4c4")]
	for i in 7:
		var z0 := 6.0 - i * 3.6
		_span(n, o + Vector3(-2.0, 0, z0 - 3.6), o + Vector3(-1.7, 2.6 + (i % 2) * 0.5, z0), cols[i % 4])
		_span(n, o + Vector3(1.7, 0, z0 - 3.6), o + Vector3(2.0, 2.4 + ((i + 1) % 2) * 0.6, z0), cols[(i + 2) % 4])
	# plants along the walls, wires overhead, two wall lamps
	for z in [-2.0, -6.5, -8.5, -12.0]:
		_box(n, o + Vector3(-1.45, 0.2, z), Vector3(0.4, 0.4, 0.4), Color("b06a3a"))
		_box(n, o + Vector3(-1.45, 0.6, z), Vector3(0.6, 0.5, 0.6), Color("3f7a3a"))
	for z in [-1.0, -7.0, -13.0]:
		_span(n, o + Vector3(-2, 3.2, z - 0.01), o + Vector3(2, 3.22, z + 0.01), Color("2b2b30"))
	for z in [-4.0, -10.0]:
		_box(n, o + Vector3(1.6, 2.3, z), Vector3(0.2, 0.15, 0.2), Color("fff0c0"), 3.0)
		_lamp(n, o + Vector3(1.2, 2.2, z), Color("ffc070"), 1.6, 6.0)
	# the village gate at the end of the shortcut
	for gx in [-1.9, 1.9]:
		_span(n, o + Vector3(gx - 0.3, 0, -14.3), o + Vector3(gx + 0.3, 3.8, -13.7), Color("e9dcbc"))
	_span(n, o + Vector3(-2.3, 3.4, -14.25), o + Vector3(2.3, 4.1, -13.75), Color("7a2f3f"))
	_sign(n, o + Vector3(0, 3.75, -13.72), "SAMPAGUITA VILLAGE", 34, Color("ffe9a0"))
	_lamp(n, o + Vector3(0, 3.2, -13.2), Color("ffd59a"), 1.2, 5.0)
	var hc := [Color("f1d7a8"), Color("cfe3d6"), Color("f3c7c0")]
	for i in 3:
		var hx := -7.0 + i * 5.0
		_span(n, o + Vector3(hx, 0, -24), o + Vector3(hx + 4.0, 3.2, -17), hc[i])
		_span(n, o + Vector3(hx + 1.0, 1.0, -16.99), o + Vector3(hx + 2.0, 2.0, -16.95), Color("ffd27a"), 1.2)


func _build_court(n: Node3D, o: Vector3) -> void:
	# A school covered court: painted concrete floor, a high tin roof on steel posts, hoops at both ends,
	# bleacher steps along one side, wet ground and the school building beyond.
	_span(n, o + Vector3(-40, -0.1, -30), o + Vector3(40, 0, 30), Color("6f7768"))
	_span(n, o + Vector3(-11, -0.05, -7), o + Vector3(11, 0.02, 7), Color("b8a58a"))
	_span(n, o + Vector3(-9, 0.02, -5.5), o + Vector3(9, 0.03, 5.5), Color("c78a5a"))
	for z in [-5.5, 5.5]:
		_span(n, o + Vector3(-9, 0.03, z - 0.04), o + Vector3(9, 0.04, z + 0.04), Color("f4f1ea"))
	for x in [-9.0, 9.0, 0.0]:
		_span(n, o + Vector3(x - 0.04, 0.03, -5.5), o + Vector3(x + 0.04, 0.04, 5.5), Color("f4f1ea"))
	for x in [-10.5, -3.5, 3.5, 10.5]:
		for z in [-6.8, 6.8]:
			_span(n, o + Vector3(x - 0.15, 0, z - 0.15), o + Vector3(x + 0.15, 6.5, z + 0.15), Color("2f6f8f"))
	_span(n, o + Vector3(-11.5, 6.5, -7.5), o + Vector3(11.5, 6.7, 7.5), Color("9aa3ad"))
	_span(n, o + Vector3(-11.5, 6.7, -0.3), o + Vector3(11.5, 7.3, 0.3), Color("8a939d"))
	for side in [-1, 1]:
		var hx: float = 8.6 * side
		_span(n, o + Vector3(hx - 0.1, 0, -0.1), o + Vector3(hx + 0.1, 3.0, 0.1), Color("3a3f4b"))
		_box(n, o + Vector3(hx - 0.1 * side, 3.35, 0), Vector3(0.06, 0.9, 1.2), Color("f4f4f4"))
		_box(n, o + Vector3(hx - 0.4 * side, 3.05, 0), Vector3(0.45, 0.04, 0.45), Color("e85d2a"))
	for st in 4:
		_span(n, o + Vector3(-9, 0, -8.0 - st * 0.6), o + Vector3(9, 0.4 + st * 0.4, -7.4 - st * 0.6), Color("c9c2b2"))
	_span(n, o + Vector3(-16, 0, -22), o + Vector3(16, 8, -13), Color("efe2c2"))
	for wx in range(-14, 15, 3):
		_span(n, o + Vector3(wx - 0.8, 2.0, -12.99), o + Vector3(wx + 0.8, 3.6, -12.95), Color("9fc3d8"), 0.15)
	_sign(n, o + Vector3(0, 6.2, 7.45), "ELECTRUM COLLEGE COVERED COURT", 34, Color("f4f1ea"))
	# film gear: a light on a stand and the director's folding chair
	_span(n, o + Vector3(-1.9, 0, 2.6), o + Vector3(-1.85, 1.7, 2.65), Color("3a3f4b"))
	_box(n, o + Vector3(-1.87, 1.8, 2.6), Vector3(0.4, 0.3, 0.1), Color("fff4d6"), 1.2)
	_span(n, o + Vector3(1.6, 0.42, 3.4), o + Vector3(2.0, 0.46, 3.8), Color("2b2b30"))
	_span(n, o + Vector3(1.6, 0.46, 3.78), o + Vector3(2.0, 0.9, 3.82), Color("2b2b30"))
	_sign(n, o + Vector3(1.8, 0.75, 3.85), "DIRECTOR", 18, Color("f4f1ea"))


func _build_house_gate(n: Node3D, o: Vector3) -> void:
	# A village street after the rain: wet asphalt with puddles, a pebble-stone wall with a tall painted
	# iron gate, a mango tree leaning over, a streetlight coming on, wires overhead.
	_span(n, o + Vector3(-30, -0.1, 2.0), o + Vector3(30, 0, 8.0), Color("3f4249"))
	_span(n, o + Vector3(-30, -0.1, -0.4), o + Vector3(30, 0.08, 2.0), Color("a9a395"))
	for pz in [Vector2(-3.0, 3.2), Vector2(2.5, 5.1), Vector2(6.0, 2.7), Vector2(-6.5, 6.2)]:
		_box(n, o + Vector3(pz.x, 0.005, pz.y), Vector3(1.6, 0.01, 0.9), Color("8fa0b8"), 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3103
	for side in [-1, 1]:
		var x0: float = 1.4 * side
		var x1: float = 14.0 * side
		_span(n, o + Vector3(minf(x0, x1), 0, -0.6), o + Vector3(maxf(x0, x1), 2.3, -0.3), Color("b8ab96"))
		for i in 70:
			var px := rng.randf_range(minf(x0, x1), maxf(x0, x1))
			var c := Color("a08f78") if i % 2 == 0 else Color("cfc3ae")
			_box(n, o + Vector3(px, rng.randf_range(0.2, 2.1), -0.28), Vector3(0.18, 0.13, 0.04), c)
		_span(n, o + Vector3(x0 - 0.25, 0, -0.7), o + Vector3(x0 + 0.25, 2.8, -0.2), Color("e9dcbc"))
	# the gate: dark green iron bars with two cross bands
	for gx in range(-12, 13):
		_span(n, o + Vector3(gx * 0.1 - 0.015, 0, -0.48), o + Vector3(gx * 0.1 + 0.015, 2.4, -0.44), Color("2f4f3a"))
	_span(n, o + Vector3(-1.2, 1.9, -0.5), o + Vector3(1.2, 2.0, -0.42), Color("2f4f3a"))
	_span(n, o + Vector3(-1.2, 0.9, -0.5), o + Vector3(1.2, 0.98, -0.42), Color("2f4f3a"))
	# the house behind the wall
	_span(n, o + Vector3(-5, 0, -8), o + Vector3(5, 4.6, -1.5), Color("f3c7c0"))
	_span(n, o + Vector3(-5.3, 4.6, -8.3), o + Vector3(5.3, 4.9, -1.2), Color("8a5a3a"))
	for wx in [-3.0, 3.0]:
		_span(n, o + Vector3(wx - 0.6, 1.4, -1.49), o + Vector3(wx + 0.6, 2.4, -1.45), Color("ffd27a"), 0.8)
	# mango tree leaning over the wall
	_span(n, o + Vector3(-4.0, 0, -1.6), o + Vector3(-3.6, 3.2, -1.2), Color("5a4430"))
	for leaf in [Vector3(-3.8, 3.8, -1.2), Vector3(-2.6, 3.5, -0.6), Vector3(-4.8, 3.4, -0.8), Vector3(-3.4, 4.4, -1.6)]:
		_box(n, o + leaf, Vector3(2.0, 1.2, 1.8), Color("355e2d"))
	# streetlight and wires
	_span(n, o + Vector3(3.6, 0, 1.6), o + Vector3(3.8, 5.0, 1.8), Color("8c8c8c"))
	_span(n, o + Vector3(3.0, 4.9, 1.65), o + Vector3(3.8, 5.0, 1.75), Color("8c8c8c"))
	_box(n, o + Vector3(3.05, 4.82, 1.7), Vector3(0.3, 0.1, 0.18), Color("fff0c0"), 3.0)
	_lamp(n, o + Vector3(3.05, 4.4, 1.7), Color("ffd59a"), 1.4, 8.0)
	for wy in [5.6, 5.9]:
		_span(n, o + Vector3(-30, wy, 1.69), o + Vector3(30, wy + 0.02, 1.71), Color("2b2b30"))


func _build_her_home(n: Node3D, o: Vector3) -> void:
	# Her home's corner: tiled floor, mint walls, the pastel polka-dot plastic drawers, clothes on a rod, a
	# white plastic chair, a woven mat on the floor, a low table with the laptop, a stand fan, her bed.
	for x in range(-7, 7):
		for z in range(-6, 6):
			_span(n, o + Vector3(x * 0.5, -0.1, z * 0.5), o + Vector3(x * 0.5 + 0.5, 0, z * 0.5 + 0.5),
				Color("e9dcc6") if (x + z) % 2 == 0 else Color("f3e9d8"))
	_span(n, o + Vector3(-3.5, 0, -3.2), o + Vector3(3.5, 2.8, -3.0), Color("cfe8d8"))
	_span(n, o + Vector3(-3.7, 0, -3.2), o + Vector3(-3.5, 2.8, 3.0), Color("c2dfcd"))
	_span(n, o + Vector3(3.5, 0, -3.2), o + Vector3(3.7, 2.8, 0.2), Color("c2dfcd"))
	_span(n, o + Vector3(3.5, 2.1, 0.2), o + Vector3(3.7, 2.8, 1.8), Color("c2dfcd"))
	_span(n, o + Vector3(3.5, 0, 1.8), o + Vector3(3.7, 2.8, 3.0), Color("c2dfcd"))
	_span(n, o + Vector3(-3.49, 1.1, -1.2), o + Vector3(-3.45, 2.1, 0.2), Color("bfe3f2"), 0.5)   # window
	# the polka-dot drawers (two stacks of four)
	var drawer_cols := [Color("f6b8c8"), Color("b8e6d0"), Color("d6c4f0"), Color("f8e3a0")]
	for k in 2:
		var cx := -3.05 + k * 0.56
		for d in 4:
			var y0 := 0.05 + d * 0.3
			var col: Color = drawer_cols[(d + k) % 4]
			_span(n, o + Vector3(cx - 0.26, y0, -3.0), o + Vector3(cx + 0.26, y0 + 0.28, -2.55), col)
			for dot in [Vector2(-0.14, 0.08), Vector2(0.02, 0.18), Vector2(0.15, 0.07), Vector2(-0.05, 0.05)]:
				_box(n, o + Vector3(cx + dot.x, y0 + dot.y, -2.545), Vector3(0.04, 0.04, 0.01), Color("fffaf6"))
			_box(n, o + Vector3(cx, y0 + 0.14, -2.53), Vector3(0.1, 0.03, 0.03), col.darkened(0.2))
	# clothes hanging on a rod
	_span(n, o + Vector3(-1.9, 1.95, -2.9), o + Vector3(0.4, 1.98, -2.86), Color("8c8c8c"))
	var shirt_cols := [Color("e85d75"), Color("4a90d9"), Color("f5d76e"), Color("f4f1ea"), Color("9b7fd4")]
	for i in 5:
		_box(n, o + Vector3(-1.7 + i * 0.45, 1.65, -2.86), Vector3(0.36, 0.55, 0.05), shirt_cols[i])
	# white plastic chair
	var white := Color("f2f2ee")
	_span(n, o + Vector3(2.1, 0.42, -2.5), o + Vector3(2.6, 0.46, -2.0), white)
	_span(n, o + Vector3(2.1, 0.46, -2.55), o + Vector3(2.6, 0.95, -2.5), white)
	for lx in [2.12, 2.54]:
		for lz in [-2.48, -2.06]:
			_span(n, o + Vector3(lx, 0, lz), o + Vector3(lx + 0.04, 0.42, lz + 0.04), white)
	# her bed against the back wall (right)
	_span(n, o + Vector3(0.9, 0, -3.0), o + Vector3(3.4, 0.4, -1.5), Color("8a5a3a"))
	_span(n, o + Vector3(0.95, 0.4, -2.95), o + Vector3(3.35, 0.55, -1.55), Color("f6b8c8"))
	_span(n, o + Vector3(1.0, 0.55, -2.9), o + Vector3(1.6, 0.68, -2.0), Color("fffaf6"))
	# woven mat, low table with the laptop facing the mat
	for i in 8:
		_span(n, o + Vector3(-1.2, 0.0, -0.1 + i * 0.18), o + Vector3(1.2, 0.015, 0.08 + i * 0.18),
			Color("d9b77a") if i % 2 == 0 else Color("c79a5a"))
	_span(n, o + Vector3(-0.5, 0, 1.45), o + Vector3(0.5, 0.32, 1.85), Color("a06a3a"))
	_span(n, o + Vector3(-0.22, 0.32, 1.5), o + Vector3(0.22, 0.34, 1.78), Color("3a3f4b"))
	_span(n, o + Vector3(-0.22, 0.34, 1.76), o + Vector3(0.22, 0.62, 1.78), Color("3a3f4b"))
	_span(n, o + Vector3(-0.21, 0.35, 1.755), o + Vector3(0.21, 0.61, 1.758), Color("cfe6ff"), 1.6)
	_lamp(n, o + Vector3(0, 0.6, 1.5), Color("9fc3ff"), 0.9, 3.0)
	# stand fan
	_span(n, o + Vector3(-2.85, 0, 0.75), o + Vector3(-2.8, 1.2, 0.8), Color("f2f2ee"))
	_box(n, o + Vector3(-2.82, 1.3, 0.8), Vector3(0.45, 0.45, 0.12), Color("bfe3f2"))
	_home_lamp = OmniLight3D.new()
	_home_lamp.light_color = Color("ffd59a")
	_home_lamp.omni_range = 7.0
	_home_lamp.position = o + Vector3(0, 2.5, 0)
	n.add_child(_home_lamp)


func _build_cinema(n: Node3D, o: Vector3) -> void:
	# Stepped rows of red seats facing a big screen; dark red curtains; the movie on screen.
	_span(n, o + Vector3(-7, -0.1, -10), o + Vector3(7, 0, 6), Color("1a1418"))
	for r in 5:
		var z := r * 1.0
		var y := r * 0.3
		_span(n, o + Vector3(-6, 0, z - 0.5), o + Vector3(6, y, z + 0.5), Color("2a2026"))
		var sx := -4.55
		while sx < 4.6:
			_span(n, o + Vector3(sx - 0.25, y + 0.38, z - 0.22), o + Vector3(sx + 0.25, y + 0.46, z + 0.22), Color("8c1f2a"))
			_span(n, o + Vector3(sx - 0.25, y + 0.46, z + 0.2), o + Vector3(sx + 0.25, y + 1.05, z + 0.28), Color("8c1f2a"))
			_span(n, o + Vector3(sx - 0.25, y, z - 0.1), o + Vector3(sx + 0.25, y + 0.38, z + 0.1), Color("3a2a30"))
			sx += 0.7
	for side in [-1, 1]:
		_span(n, o + Vector3(6.0 * side - 0.2, 0, -10), o + Vector3(6.0 * side + 0.2, 6, 6), Color("4a1018"))
	_span(n, o + Vector3(-5.5, 1.0, -9.2), o + Vector3(5.5, 5.4, -9.0), Color("dfe8ff"), 1.4)
	# the movie: a night city, and the masked hero swinging on a web line
	for i in 9:
		var bx := -5.0 + i * 1.2
		_span(n, o + Vector3(bx, 1.0, -8.98), o + Vector3(bx + 0.9, 1.6 + (i * 37 % 5) * 0.4, -8.97), Color("2a3560"), 0.8)
	_span(n, o + Vector3(1.0, 3.2, -8.96), o + Vector3(1.03, 5.4, -8.95), Color("f4f4f4"), 1.0)
	_box(n, o + Vector3(1.0, 3.0, -8.95), Vector3(0.35, 0.5, 0.01), Color("d8352f"), 1.2)
	_box(n, o + Vector3(1.0, 3.0, -8.94), Vector3(0.2, 0.25, 0.01), Color("2f5fd0"), 1.2)
	_sign(n, o + Vector3(-2.2, 4.7, -8.9), "THE AMAZING WEB KID", 56, Color("ffe9a0"))
	# popcorn between the two seats of row two
	var pc := o + Vector3(0, 0.3 + 0.62, 0.85)
	_box(n, pc, Vector3(0.2, 0.26, 0.2), Color("f4f1ea"))
	for i in 3:
		_box(n, pc + Vector3(-0.07 + i * 0.07, 0, 0.101), Vector3(0.03, 0.26, 0.005), Color("d8352f"))
	_box(n, pc + Vector3(0, 0.16, 0), Vector3(0.22, 0.08, 0.22), Color("ffe08a"))
	_screen_light = OmniLight3D.new()
	_screen_light.omni_range = 14.0
	_screen_light.position = o + Vector3(0, 3.0, -6.5)
	n.add_child(_screen_light)


func _build_mall(n: Node3D, o: Vector3) -> void:
	# A bright mall walkway: glossy floor, shop fronts with parody signs, rails over the atrium, ceiling lights.
	_span(n, o + Vector3(-22, -0.1, -5.5), o + Vector3(26, 0, 3.4), Color("ece6dc"))
	for x in range(-22, 26, 2):
		_span(n, o + Vector3(x, 0, -5.5), o + Vector3(x + 0.02, 0.005, 3.4), Color("d9d2c6"))
	var shops := [["SPUD CORNER", Color("f2b32a")], ["BUBUYOG CHICKEN", Color("d8352f")], ["K-CHICK", Color("2f2f36")],
		["MOBILE BRAWLERS ARENA", Color("4a3a9a")], ["WEB KID: NOW SHOWING", Color("2f5fd0")], ["BOOKS & BEANS", Color("2f7d4f")],
		["SARI STYLE", Color("e85d75")]]
	for i in shops.size():
		var sx := -18.0 + i * 6.0
		_span(n, o + Vector3(sx, 0, -6.0), o + Vector3(sx + 5.6, 4.0, -5.5), Color("f6f2ea"))
		_span(n, o + Vector3(sx + 0.3, 0.1, -5.52), o + Vector3(sx + 5.3, 2.8, -5.48), Color("cfe6f2"), 0.2)
		_span(n, o + Vector3(sx + 0.2, 3.0, -5.5), o + Vector3(sx + 5.4, 3.7, -5.3), shops[i][1])
		_sign(n, o + Vector3(sx + 2.8, 3.35, -5.28), shops[i][0], 34, Color("fff8ee"))
	_span(n, o + Vector3(-22, 4.5, -6), o + Vector3(26, 4.6, 3.4), Color("f6f2ea"))
	for x in range(-20, 25, 4):
		_box(n, o + Vector3(x, 4.48, -1.0), Vector3(1.2, 0.04, 0.4), Color("fff8ee"), 2.0)
	# atrium rail
	_span(n, o + Vector3(-22, 1.0, 3.2), o + Vector3(26, 1.06, 3.3), Color("b8c2cf"))
	_span(n, o + Vector3(-22, 0, 3.24), o + Vector3(26, 1.0, 3.26), Color("cfe6f2"), 0.1)
	for x in [-14.0, -4.0, 6.0, 16.0]:
		_box(n, o + Vector3(x, 0.3, -4.6), Vector3(0.6, 0.6, 0.6), Color("b06a3a"))
		_box(n, o + Vector3(x, 0.9, -4.6), Vector3(0.9, 0.8, 0.9), Color("3f7a3a"))


func _build_food_court(n: Node3D, o: Vector3) -> void:
	# A food court: tables and stools, a tray with fries, chicken and drinks, stall counters with menus.
	_span(n, o + Vector3(-10, -0.1, -8), o + Vector3(10, 0, 6), Color("e6ddd0"))
	for t in [Vector3(0, 0, 0), Vector3(-3.2, 0, -2.6), Vector3(-1.0, 0, -1.4), Vector3(3.0, 0, -2.2), Vector3(3.2, 0, 1.8)]:
		_box(n, o + t + Vector3(0, 0.74, 0), Vector3(1.0, 0.05, 0.8), Color("f4f1ea"))
		_box(n, o + t + Vector3(0, 0.37, 0), Vector3(0.08, 0.74, 0.08), Color("6b6f78"))
		for zz in [-0.6, 0.6]:
			_box(n, o + t + Vector3(0, 0.22, zz), Vector3(0.38, 0.44, 0.38), Color("e85d2a"))
	# the tray on their table
	_box(n, o + Vector3(0, 0.78, 0), Vector3(0.55, 0.02, 0.38), Color("b5452f"))
	_box(n, o + Vector3(-0.15, 0.85, 0.05), Vector3(0.1, 0.12, 0.08), Color("d8352f"))
	for i in 5:
		_box(n, o + Vector3(-0.19 + i * 0.02, 0.95, 0.05), Vector3(0.012, 0.1, 0.012), Color("f2c94c"))
	for c in [Vector3(0.08, 0.83, -0.05), Vector3(0.15, 0.83, 0.06), Vector3(0.05, 0.86, 0.08)]:
		_box(n, o + c, Vector3(0.09, 0.07, 0.07), Color("a9652a"))
	for d in [Vector3(0.36, 0.86, -0.15), Vector3(-0.36, 0.86, 0.15)]:
		_box(n, o + d, Vector3(0.07, 0.14, 0.07), Color("f4f1ea"))
	# stall counters with lit menus
	var stalls := [["SPUD CORNER", Color("f2b32a")], ["BUBUYOG CHICKEN", Color("d8352f")], ["K-CHICK", Color("2f2f36")],
		["LOLO'S GRILL", Color("2f7d4f")]]
	for i in stalls.size():
		var sx := -7.5 + i * 4.0
		_span(n, o + Vector3(sx, 0, -7.5), o + Vector3(sx + 3.6, 1.1, -6.8), Color("f6f2ea"))
		_span(n, o + Vector3(sx, 2.3, -7.6), o + Vector3(sx + 3.6, 3.0, -7.4), stalls[i][1])
		_sign(n, o + Vector3(sx + 1.8, 2.65, -7.38), stalls[i][0], 30, Color("fff8ee"))
		_span(n, o + Vector3(sx + 0.3, 1.4, -7.6), o + Vector3(sx + 3.3, 2.2, -7.55), Color("fff0c0"), 0.9)
	_span(n, o + Vector3(-10, 0, -8.2), o + Vector3(10, 4.0, -7.6), Color("f6f2ea"))
	for x in range(-8, 9, 4):
		_box(n, o + Vector3(x, 3.6, -2.0), Vector3(1.2, 0.04, 0.4), Color("fff8ee"), 2.0)


## Ate's blue scooter: body, seat, front shield and handlebar, two small wheels. Faces +Z.
func _scooter_model() -> Node3D:
	var s := Node3D.new()
	s.name = "Scooter"
	var blue := Color("2f6fd8")
	_box(s, Vector3(0, 0.35, -0.1), Vector3(0.36, 0.25, 1.0), blue)
	_box(s, Vector3(0, 0.55, -0.3), Vector3(0.34, 0.1, 0.62), Color("2b2b30"))
	_box(s, Vector3(0, 0.6, 0.45), Vector3(0.36, 0.7, 0.12), blue)
	_box(s, Vector3(0, 1.0, 0.45), Vector3(0.6, 0.05, 0.05), Color("3a3f4b"))
	_box(s, Vector3(0, 0.85, 0.52), Vector3(0.14, 0.1, 0.04), Color("fff4d6"), 2.0)
	for wz in [-0.55, 0.5]:
		var w := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.17
		cy.bottom_radius = 0.17
		cy.height = 0.1
		w.mesh = cy
		w.material_override = _mat(Color("1d1d22"))
		w.rotation.z = PI * 0.5
		w.position = Vector3(0, 0.17, wz)
		s.add_child(w)
	s.visible = false
	return s
