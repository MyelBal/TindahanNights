class_name GunRange
extends Node3D
## The armory's test range (user: "preview how each gun shoots their real effects as if in night and can
## select to preview the effects ... see what changed what increases their stats ... per selected level").
## A straw dummy at night that the previewed gun fires at, in its real rhythm: rounds at the gun's rate until
## the magazine is empty, then a pause as long as its reload. Each round has the look of that gun at that
## level (GunRules.look: colour, tracer length, size, the max-level special form), with the muzzle flash,
## pellet spread, pierce (the round flies on through the dummy) and the damage of each hit floating up.
## Purely visual: nothing here touches the game state or the network.

const SPEED := 40.0              # same as Bullet.SPEED, so the tracers fly like the real ones
const DUMMY_HALF_W := 0.32       # the straw body's half width (m)
const DUMMY_TOP := 1.75
const DUMMY_BOTTOM := 0.35
const FLY_PAST := 6.0            # how far a round goes on after missing or piercing

var gun := "pistol"
var level := 1
var first_person := false
var muzzle: Callable             # -> Vector3: where rounds leave (the hands' or the model's muzzle)
var on_shot: Callable            # () -> void: the gun's kick
var dummy_at := Vector3(3.2, 0, 0)
var active := true               # the page holding the range is on screen (a SubViewport's 3D nodes cannot tell)

var _rng := RandomNumberGenerator.new()
var _wait := 0.6                 # until the next shot
var _left := 0                   # rounds left in the magazine
var _dummy: Node3D
var _rounds: Array = []          # {node, dir, flown, stop, hit_at}
var _shake := 0.0


func _ready() -> void:
	_rng.seed = 7
	_build_dummy()
	reload_now()


## Start a fresh magazine (a new gun or level picked): the first shot comes quickly.
func reload_now() -> void:
	_left = int(GunRules.stats(gun, level).mag)
	_wait = 0.35
	for r in _rounds:
		(r.node as Node).queue_free()
	_rounds.clear()


## One trigger pull's timing: {gap: seconds between shots, mag, reload: seconds}.
static func cycle(g: String, lv: int) -> Dictionary:
	var st := GunRules.stats(g, lv)
	return {"gap": 1.0 / maxf(0.1, float(st.rate)), "mag": int(st.mag), "reload": float(st.reload)}


## Where a round from `origin` along `dir` meets the dummy standing at `foot` (its body a box DUMMY_HALF_W
## wide, from DUMMY_BOTTOM to DUMMY_TOP): the distance flown, or -1 when it misses.
static func dummy_hit(origin: Vector3, dir: Vector3, foot: Vector3) -> float:
	var to := foot - origin
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.001:
		return -1.0
	var along := Vector3(to.x, 0, to.z).dot(flat.normalized()) / flat.length()
	if along <= 0.0:
		return -1.0
	var p := origin + dir * along
	var side := Vector3(p.x - foot.x, 0, p.z - foot.z).length()
	if side > DUMMY_HALF_W or p.y < foot.y + DUMMY_BOTTOM or p.y > foot.y + DUMMY_TOP:
		return -1.0
	return (dir * along).length()


## What the picked level brings, one line per stat, each with its change from the level owned (`owned`, 0
## when the gun is not owned yet: then it compares with level 1).
static func stat_lines(g: String, lv: int, owned: int) -> Array[String]:
	var base := maxi(1, owned)
	var a := GunRules.stats(g, base)
	var b := GunRules.stats(g, lv)
	var out: Array[String] = []
	out.append("DPS %d%s" % [int(GunRules.dps(g, lv)), _delta(GunRules.dps(g, lv) - GunRules.dps(g, base), "%d")])
	var dmg := "%d" % int(b.dmg) + ((" x%d pellets" % int(b.pellets)) if int(b.pellets) > 1 else "")
	out.append("Damage %s%s" % [dmg, _delta(float(b.dmg) - float(a.dmg), "%d")])
	out.append("Magazine %d%s" % [int(b.mag), _delta(float(b.mag) - float(a.mag), "%d")])
	out.append("Reload %.2f s%s" % [float(b.reload), _delta(float(b.reload) - float(a.reload), "%.2f s")])
	out.append("Fire rate %.1f a second" % float(b.rate))
	if int(b.pierce) > 0:
		out.append("Pierces %d creatures" % int(b.pierce))
	var lk := GunRules.look(g, lv)
	if lk.has("name"):
		out.append("%s rounds (max level)" % str(lk.name))
	return out


static func _delta(d: float, fmt: String) -> String:
	if absf(d) < 0.005:
		return ""
	return "  (%s%s)" % ["+" if d > 0 else "-", fmt % absf(d)]


func _process(delta: float) -> void:
	_fly(delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 5.0)
		_dummy.rotation.z = sin(_shake * 30.0) * _shake * 0.12
	if not active or not is_visible_in_tree() or not muzzle.is_valid():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var c := cycle(gun, level)
	if _left <= 0:
		_left = int(c.mag)
	_fire()
	_left -= 1
	_wait = float(c.reload) if _left <= 0 else float(c.gap)


func _fire() -> void:
	var from: Vector3 = muzzle.call()
	if from == Vector3.INF:
		return
	var st := GunRules.stats(gun, level)
	var aim := (dummy_at + Vector3(0, 1.1, 0) - from).normalized()
	var lk := GunRules.look(gun, level)
	var dirs := GunRules.spread_dirs(GunRules.jitter(aim, float(st.spread) * 0.5, _rng) if int(st.pellets) <= 1 else aim,
		int(st.pellets), float(st.spread), _rng)
	var hits := 0
	for d in dirs:
		if dummy_hit(from, d, dummy_at) > 0.0:
			hits += 1
	var shown := false   # one number per trigger pull: a shotgun's pellets add up instead of stacking 7 labels
	for d in dirs:
		var hit := dummy_hit(from, d, dummy_at)
		var node := _round(lk)
		add_child(node)
		node.global_position = from
		node.basis = Basis.looking_at(d, Vector3.UP)
		var stop := FLY_PAST + (hit if hit > 0.0 else 4.0)
		if hit > 0.0 and int(st.pierce) <= 0:
			stop = hit
		var num := 0
		if hit > 0.0 and not shown:
			shown = true
			num = int(st.dmg) * hits
		_rounds.append({"node": node, "dir": d, "flown": 0.0, "stop": stop, "hit_at": hit, "dmg": num})
	_flash(from, lk.core, level >= GunRules.MAX_LEVEL)
	Snd.play(self, "shoot", null, -16.0)
	if on_shot.is_valid():
		on_shot.call()


func _fly(delta: float) -> void:
	for i in range(_rounds.size() - 1, -1, -1):
		var r: Dictionary = _rounds[i]
		var node: Node3D = r.node
		var before: float = r.flown
		r.flown = before + SPEED * delta
		var hit: float = r.hit_at
		if hit > 0.0 and before < hit and float(r.flown) >= hit:
			var at: Vector3 = node.global_position + (r.dir as Vector3) * (hit - before)
			_impact(at, (r.node as Node3D).get_meta("tint"), int(r.dmg))
		if float(r.flown) >= float(r.stop):
			node.queue_free()
			_rounds.remove_at(i)
			continue
		node.global_position += (r.dir as Vector3) * SPEED * delta
		var tail := node.get_node("Tail") as Node3D   # grows out of the muzzle, like Bullet's tracer
		tail.scale.z = clampf(float(r.flown) / float(node.get_meta("tail")), 0.02, 1.0)
		tail.position.z = float(node.get_meta("tail")) * tail.scale.z * 0.5


## A round: the same glowing box and tracer tail Bullet.create() builds for this gun and level.
func _round(lk: Dictionary) -> Node3D:
	var n := Node3D.new()
	var tint: Color = lk.core
	n.set_meta("tint", tint)
	n.set_meta("tail", float(lk.tail))
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(float(lk.size), float(lk.size), 0.55)
	bm.material = _glow(tint.lightened(0.5), tint, 4.0, 1.0)
	core.mesh = bm
	core.position.z = -0.275
	n.add_child(core)
	var tail := MeshInstance3D.new()
	tail.name = "Tail"
	var tm := BoxMesh.new()
	tm.size = Vector3(float(lk.size) * 0.6, float(lk.size) * 0.6, float(lk.tail))
	tm.material = _glow(tint, tint, 2.0, 0.45)
	tail.mesh = tm
	tail.scale.z = 0.02
	n.add_child(tail)
	for c in n.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _glow(albedo: Color, emit: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(albedo, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = energy
	return m


## The muzzle flash, sized like Bullet's: small in first person (it is right under the eyes), bigger at max level.
func _flash(at: Vector3, tint: Color, big: bool) -> void:
	var r := (0.05 if not big else 0.08) if first_person else (0.16 if not big else 0.26)
	_pop(at, r, tint, 0.08)
	var l := OmniLight3D.new()   # the flash lights the night around the shooter for a moment
	l.light_color = tint
	l.light_energy = 2.5
	l.omni_range = 3.0
	add_child(l)
	l.global_position = at
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.07)
	t.tween_callback(l.queue_free)


func _impact(at: Vector3, tint: Color, dmg: int) -> void:
	_pop(at, 0.14, Color("ffd27a"), 0.1)
	_shake = 1.0
	for i in 4:   # straw bits
		var bit := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * _rng.randf_range(0.03, 0.06)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("d9b46a") if i % 2 == 0 else Color("a8823f")
		bm.material = m
		bit.mesh = bm
		add_child(bit)
		bit.global_position = at
		var to := at + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.5, 0.2), _rng.randf_range(-0.4, 0.4))
		var t := bit.create_tween()
		t.tween_property(bit, "global_position", to, 0.35)
		t.tween_callback(bit.queue_free)
	if dmg > 0:
		_number(at, tint, dmg)


## The damage of a trigger pull floats up from the dummy in the round's colour.
func _number(at: Vector3, tint: Color, dmg: int) -> void:
	var num := Label3D.new()
	num.text = str(dmg)
	num.font_size = 44
	num.outline_size = 10
	num.modulate = tint.lightened(0.35)
	num.outline_modulate = Color("2b1d2e")
	num.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	num.no_depth_test = true
	num.pixel_size = 0.004
	add_child(num)
	num.global_position = at + Vector3(_rng.randf_range(-0.2, 0.2), 0.2, 0)
	var nt := num.create_tween()
	nt.set_parallel(true)
	nt.tween_property(num, "global_position", num.global_position + Vector3(0, 0.6, 0), 0.7)
	nt.tween_property(num, "modulate:a", 0.0, 0.7).set_delay(0.25)
	nt.chain().tween_callback(num.queue_free)


func _pop(at: Vector3, radius: float, tint: Color, sec: float) -> void:
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.material = _glow(tint.lightened(0.5), tint, 5.0, 1.0)
	fl.mesh = sm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	fl.global_position = at
	var t := fl.create_tween()
	t.tween_property(fl, "scale", Vector3.ONE * 0.1, sec)
	t.tween_callback(fl.queue_free)


## A straw practice dummy on a post, with a lantern beside it so it reads at night.
func _build_dummy() -> void:
	_dummy = Node3D.new()
	add_child(_dummy)
	_dummy.position = dummy_at
	StaffDemo._box(_dummy, Vector3(0, 0.45, 0), Vector3(0.08, 0.9, 0.08), Color("6b4a2b"))
	StaffDemo._box(_dummy, Vector3(0, 1.05, 0), Vector3(DUMMY_HALF_W * 2.0, 0.9, 0.36), Color("c99a4e"))
	StaffDemo._box(_dummy, Vector3(0, 1.05, 0), Vector3(DUMMY_HALF_W * 2.0 + 0.02, 0.08, 0.38), Color("7a5530"))
	StaffDemo._box(_dummy, Vector3(0, 1.66, 0), Vector3(0.34, 0.32, 0.32), Color("d9b46a"))
	StaffDemo._box(_dummy, Vector3(0, 1.2, 0), Vector3(1.0, 0.08, 0.08), Color("6b4a2b"))
	StaffDemo._box(_dummy, Vector3(-0.19, 1.15, 0), Vector3(0.02, 0.26, 0.26), Color("e0523a"))   # the target mark, facing the shooter
	var post := StaffDemo._box(self, dummy_at + Vector3(0.2, 0.9, -0.9), Vector3(0.07, 1.8, 0.07), Color("4a3520"))
	var lamp := StaffDemo._box(post, Vector3(0, 0.95, 0), Vector3(0.18, 0.2, 0.18), Color("ffcf7a"))
	lamp.material_override = _glow(Color("ffe2a0"), Color("ffb347"), 3.0, 1.0)
	var light := OmniLight3D.new()
	light.light_color = Color("ffc070")
	light.light_energy = 1.6
	light.omni_range = 4.5
	lamp.add_child(light)
