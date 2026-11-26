class_name Cine
extends RefCounted
## Shared film craft for the memory chapters:
##  - faces: eyelids that blink and a mouth that moves while a line is spoken;
##  - conversation: the two turn their heads (the neck) to look at each other, the speaker nods and tilts,
##    the listener nods now and then;
##  - dialogue camera: over-the-shoulder and clean single shots on whoever speaks, kept on one side of
##    the pair (the 180-degree line), pushed sideways until the listener never blocks the speaker's face,
##    with a slow push-in through each line;
##  - sky: a gradient sky built from a set's background color, so no set floats in a flat void.

const CV := 0.0625   # CharacterBuilder voxel (face parts)
const HEAD_UP := 0.28   # from the head pivot to the eyes (meters, before puppet scale)


# ------------------------------------------------------------------ faces

## Eyelids (hidden until a blink) and a mouth (shown open while talking) on a puppet's head.
static func add_face(p: Node3D, skin: Color) -> void:
	if p.has_meta("cine_face"):
		return
	var head := p.get_node("Torso/Head") as Node3D
	var lids: Array = []
	for ex in [-4, 2]:
		var lid := _quad(head, Vector3((ex + 1) * CV, 4.5 * CV, 6 * CV + 0.003), Vector3(2 * CV + 0.004, 3 * CV + 0.004, 0.004), skin.darkened(0.08))
		lid.visible = false
		lids.append(lid)
	var mouth := _quad(head, Vector3(0, 1.5 * CV, 6 * CV + 0.003), Vector3(2 * CV, 1.6 * CV, 0.004), Color("5a1f22"))
	mouth.visible = false
	p.set_meta("cine_face", {"lids": lids, "mouth": mouth, "blink": randf_range(1.0, 3.0), "closed": 0.0})


static func _quad(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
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


## Voices: no recordings, a babble "voice" (the same synth as the customers, Sfx.babble) timed to each
## line, her higher and him lower, each with their own steady pitch. A mouth follows that babble's syllables.
const VOICES := {"her": ["f_young", 11], "him": ["m_young", 5]}
static var _plans := {}


## `who` ("her" / "him") says `text`: their babble plays once.
static func say(who: String, text: String) -> void:
	if not VOICES.has(who) or text.strip_edges() == "":
		return
	var tree := Engine.get_main_loop() as SceneTree
	var sfx := tree.root.get_node_or_null("Sfx") if tree else null
	if sfx:
		sfx.babble(text, int(VOICES[who][1]), false, null, str(VOICES[who][0]))


## Is the mouth open `t` seconds into `who` saying `text`? Open on each babble syllable, shut between.
static func mouth_open_for(who: String, text: String, t: float) -> bool:
	if not VOICES.has(who) or text == "":
		return mouth_open(t)
	var key := who + "|" + text
	if not _plans.has(key):
		if _plans.size() > 64:
			_plans.clear()
		_plans[key] = Babble.plan(text, int(VOICES[who][1]))
	for syl: Dictionary in _plans[key]:
		if t >= float(syl.t) and t < float(syl.t) + float(syl.len) * 0.8:
			return true
	return false


## Blink now and then; while `talking`, the mouth opens and closes with the syllables of the line
## (`line_t`: seconds into it), resting between phrases. With `text` and `who`, it follows their babble.
static func animate_face(p: Node3D, talking: bool, line_t: float, delta: float, text := "", who := "") -> void:
	if not p.has_meta("cine_face"):
		return
	var f: Dictionary = p.get_meta("cine_face")
	f.blink = float(f.blink) - delta
	if f.blink <= 0.0:
		f.closed = 0.13
		f.blink = randf_range(2.2, 4.8)
	f.closed = float(f.closed) - delta
	for lid: Node3D in f.lids:
		lid.visible = float(f.closed) > 0.0
	(f.mouth as Node3D).visible = talking and (mouth_open_for(who, text, line_t) if text != "" else mouth_open(line_t))


## Syllables: quick flaps for about the first 2.6 s of a line with a short pause mid-way.
static func mouth_open(line_t: float) -> bool:
	if line_t > 2.6 or (line_t > 1.2 and line_t < 1.45):
		return false
	return fmod(line_t, 0.24) < 0.12


# ------------------------------------------------------------------ conversation

static func head_point(p: Node3D) -> Vector3:
	var head := p.get_node("Torso/Head") as Node3D
	return head.global_position + Vector3(0, HEAD_UP * p.scale.y, 0)


## Turn `p`'s head (the neck) toward `target`, within what a neck can do; `w` 0..1 blends with the
## pose the set gave the head.
static func head_toward(p: Node3D, target: Vector3, w: float) -> void:
	var head := p.get_node("Torso/Head") as Node3D
	var torso := p.get_node("Torso") as Node3D
	var dir := torso.global_basis.orthonormalized().inverse() * (target - head_point(p))
	if dir.length() < 0.01:
		return
	var yaw := clampf(atan2(dir.x, dir.z), -1.15, 1.15)
	var pitch := clampf(atan2(dir.y, Vector2(dir.x, dir.z).length()), -0.45, 0.45)
	head.rotation.y = lerpf(head.rotation.y, yaw, w)
	head.rotation.x = lerpf(head.rotation.x, -pitch, w)


## Heads never pass through each other: a voxel head is about 0.5 m wide and the face sits about 0.38 m in
## front of the neck, so when the two stand closer than HEAD_GAP (head to head, across the ground) both are
## eased apart along the line between them: close enough to talk, never face-in-face.
const HEAD_GAP := 1.3   # head 0.75 m wide, 0.7 m deep with hair: about 0.5 m of air between faces


static func keep_apart(a: Node3D, b: Node3D) -> void:
	if not (a.visible and b.visible):
		return
	var push := apart(head_point(a), head_point(b), HEAD_GAP * maxf(a.scale.x, b.scale.x))
	a.global_position -= push
	b.global_position += push


## How far to move `b` (and `a` the opposite way) so heads at `ha` and `hb` end `gap` apart on the ground.
static func apart(ha: Vector3, hb: Vector3, gap: float) -> Vector3:
	var d := hb - ha
	d.y = 0.0
	if d.length() >= gap or d.length() < 0.001:
		return Vector3.ZERO
	return d.normalized() * (gap - d.length()) * 0.5


## The two of them in conversation: each looks at the other's face (head and neck), the speaker nods and
## tilts with the words, the listener nods now and then and tilts a little. Skipped when they are far
## apart (different rooms) or the listener stands with their back to the speaker.
static func converse(a: Node3D, b: Node3D, speaker: Node3D, t: float) -> void:
	if not (a.visible and b.visible) or head_point(a).distance_to(head_point(b)) > 4.5:
		return
	for p: Node3D in [a, b]:
		var other := b if p == a else a
		head_toward(p, head_point(other), 0.85)
		var head := p.get_node("Torso/Head") as Node3D
		var ph := 0.0 if p == a else 1.9
		if p == speaker:
			head.rotation.x += sin(t * 2.3 + ph) * 0.05
			head.rotation.z = sin(t * 1.1 + ph) * 0.06
		else:
			head.rotation.x += pow(maxf(0.0, sin(t * 0.9 + ph)), 10.0) * 0.18   # a nod
			head.rotation.z = 0.07 * sin(t * 0.35 + ph)


# ------------------------------------------------------------------ dialogue camera

## Where the camera goes for line `line` (with `lt` seconds into it) of a conversation between
## `speaker` and `listener`: [from, at]. `side_ref` is a point on the side of the pair the camera should
## stay on (the current camera, so cuts keep the 180-degree line). Even lines: over the listener's
## shoulder; odd lines: a clean single from the front three-quarter. The camera is pushed out sideways
## until the listener's head is clear of the line of sight to the speaker's face.
## `near_ref` (when finite): the camera stays within that many meters of `side_ref` (a set's planned shot,
## placed inside its room), so a shot never ends up behind a wall.
static func dialogue_shot(speaker: Node3D, listener: Node3D, line: int, lt: float, side_ref: Vector3, near_ref := INF) -> Array:
	var sh := head_point(speaker)
	var lh := head_point(listener)
	var axis := sh - lh
	axis.y = 0.0
	var d := maxf(axis.length(), 0.4)
	axis = axis / d
	var side := Vector3(-axis.z, 0, axis.x)
	var mid := (sh + lh) * 0.5
	# The camera goes on the side their faces point to (side by side, both facing the same way: in
	# front of them); when that is unclear (facing each other), it keeps the current camera's side.
	var to_ref := side_ref - mid
	to_ref.y = 0.0
	var facing := speaker.global_basis.z + listener.global_basis.z
	facing.y = 0.0
	if absf(to_ref.normalized().dot(side)) > 0.2:   # the set's planned shot knows the open side of the room
		if to_ref.dot(side) < 0.0:
			side = -side
	elif facing.dot(side) < 0.0:   # planned shot on their line: go where their faces point
		side = -side
	var push := 1.0 - 0.14 * minf(1.0, lt / 4.0)
	if d < 1.5:   # close together (a hug, an apology at the gate): no shoulder to look over. Try camera
		# spots on a circle around the speaker and keep the best: the speaker's face (neck turn included)
		# seen from the front, the listener not in the way, and on the side the set's camera already is
		# (`side_ref`: the open side, never through a wall behind them).
		var cs := close_shot(speaker, listener, side_ref, push)
		if near_ref < INF and (cs[0] as Vector3).distance_to(side_ref) > near_ref + 1.0:
			cs[0] = side_ref + ((cs[0] as Vector3) - side_ref).limit_length(near_ref + 1.0)
		return cs
	var from: Vector3
	if line % 2 == 0:   # over the listener's shoulder: their shoulder at the frame's edge, the speaker's face in it
		from = lh - axis * 1.9 * push + side * 1.05 + Vector3(0, 0.22, 0)
	else:   # a clean single from the front three-quarter
		from = sh - axis * (d + 0.6) * push + side * 1.5 + Vector3(0, 0.0, 0)
	var at := sh + Vector3(0, -0.06, 0) + side * 0.05
	# Never further from the pair than the set's own shot: beyond it there may be a wall.
	var lim := maxf(1.6, to_ref.length() + 0.3)
	var off := from - mid
	off.y = 0.0
	if off.length() > lim:
		from -= off - off.normalized() * lim
	if near_ref < INF and from.distance_to(side_ref) > near_ref:
		from = side_ref + (from - side_ref).limit_length(near_ref)
	for i in 12:   # clear the listener (and their hair) out of the way
		if _seg_dist(lh, from, at) > 0.75:
			break
		from += side * 0.18
	return [from, at]


static func close_shot(speaker: Node3D, listener: Node3D, side_ref: Vector3, push := 1.0) -> Array:
	var sh := head_point(speaker)
	var lh := head_point(listener)
	var f := (speaker.get_node("Torso/Head") as Node3D).global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	var open := side_ref - (sh + lh) * 0.5
	open.y = 0.0
	var reach := clampf(open.length() + 1.2, 2.4, 3.1) * push   # a two-shot needs room; not far past the set's shot
	open = open.normalized() if open.length() > 0.1 else f
	# Face to face, the speaker's front is the listener: the frame is a profile two-shot from the open side
	# of the pair, turned a little toward the speaker's face.
	var across := sh - lh
	across.y = 0.0
	var prof := Vector3(-across.z, 0, across.x).normalized() if across.length() > 0.05 else open
	if prof.dot(open) < 0.0:
		prof = -prof
	# Long hair (a `long_hair` meta on the puppet) hides the side of the face and takes room: a long-haired
	# speaker needs the camera turned further toward her face, a long-haired listener a wider berth.
	var turn := 1.0 if speaker.get_meta("long_hair", false) else 0.5
	var clear := 0.8 if listener.get_meta("long_hair", false) else 0.55
	var at := sh.lerp(lh, 0.3) + Vector3(0, -0.1, 0)
	var best := []
	var best_score := -INF
	for i in 16:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, float(i) * TAU / 16.0)
		var from := sh + dir * reach + Vector3(0, 0.12, 0)
		# About 40 degrees off the profile toward the speaker's face: a pure profile shows only the side
		# of the head (long hair hides her face there).
		var score := dir.dot(f) * turn + dir.dot(prof) * 1.2 + dir.dot(open) * 0.3
		if _seg_dist(lh, from, sh) < clear:
			score -= 3.0
		if dir.dot(open) < 0.15:   # never round to the far side (a wall, the gate)
			score -= 5.0
		if score > best_score:
			best_score = score
			best = [from, at]
	return best


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * k)


# ------------------------------------------------------------------ camera grammar

const EST_SEC := 4.0       # an establishing move when a new place appears
const PUSH_MAX := 0.7      # how far a narration push-in travels (m)

## The film grammar laid over a set's own shot `goal` (not on dialogue lines, which frame themselves):
##  - outdoors, a new place opens high and back and cranes down into the set's shot (`set_t` s in);
##  - narration and together beats push in slowly (`beat_t` s into the beat);
##  - the chapter's last beat cranes up and away to close, over `close_sec` (its length; 0 = not the last).
## The camera keeps looking at the point the set's shot looks at (`look_d` m ahead of it).
static func grammar(goal: Transform3D, set_t: float, beat_t: float, kind: String, outdoors: bool, close_sec: float, look_d := 4.0) -> Transform3D:
	if kind == "dialogue":
		return goal
	var fwd := -goal.basis.z.normalized()
	var target := goal.origin + fwd * look_d
	var flat := Vector3(fwd.x, 0, fwd.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
	var from := goal.origin + fwd * minf(PUSH_MAX, beat_t * 0.07)
	if outdoors and set_t < EST_SEC:
		var k := 1.0 - smoothstep(0.0, EST_SEC, set_t)
		from += (-flat * 4.5 + Vector3.UP * 3.2) * k
	if close_sec > 0.0:
		var c := smoothstep(0.0, close_sec, beat_t)
		from += (-flat * 3.0 + Vector3.UP * 2.8) * c
	if from.distance_to(target) < 0.3:
		return goal
	return Transform3D(Basis.looking_at(target - from, Vector3.UP), from)


## Indoors there is no room to crane: a new place opens a little wider and settles in (field of view).
static func establish_fov(base_fov: float, set_t: float) -> float:
	return lerpf(base_fov + 12.0, base_fov, smoothstep(0.0, EST_SEC, set_t))


# ------------------------------------------------------------------ sky

## Give `env` a gradient sky made from a set's background color (`bg`): deeper above, the set's color at
## the horizon, a darker ground below; fog blends into it. Call again to recolor.
static func sky(env: Environment, bg: Color) -> void:
	var mat: ProceduralSkyMaterial
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		mat = env.sky.sky_material
	else:
		mat = ProceduralSkyMaterial.new()
		var s := Sky.new()
		s.sky_material = mat
		env.sky = s
		env.background_mode = Environment.BG_SKY
	var night := bg.get_luminance() < 0.25
	mat.sky_top_color = bg.darkened(0.15).lerp(Color("3a6fd8") if not night else Color("0a0f2a"), 0.55)
	mat.sky_horizon_color = bg.lightened(0.08)
	mat.ground_horizon_color = bg.darkened(0.1)
	mat.ground_bottom_color = bg.darkened(0.55)
	mat.sky_curve = 0.12
	mat.sun_angle_max = 8.0 if not night else 0.0
	mat.sky_energy_multiplier = 1.0
	env.fog_sky_affect = 0.35


## Whether a body at `p` stands in the way of a shot from `from` to `to`: within `radius` of the line
## between them, and not at either end (the subject itself, or right behind the lens).
static func blocks(p: Vector3, from: Vector3, to: Vector3, radius := 0.5) -> bool:
	var d := to - from
	var len2 := d.length_squared()
	if len2 < 0.0001:
		return false
	var t := (p - from).dot(d) / len2
	if t <= 0.0 or t >= 0.92:
		return false
	return p.distance_to(from + d * t) < radius
