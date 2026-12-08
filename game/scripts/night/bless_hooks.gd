class_name BlessHooks
extends RefCounted
## The charms that act on the host: a bullet's hit (crit, burn, slow, lightning), a tower's damage, a kill (heal,
## repair, explosion). Called from single lines in bullet.gd and zombie.gd. Every hook leaves the game alone unless a
## night is on and this night has charms; nodes reach the state by path because tests load those scripts without autoloads.

const THUNDER_DMG := 40
const THUNDER_REACH := 5.0
const HEARTS_REACH := 8.0
const MAX_BLAST_DEPTH := 2
const BLAST_FX_WINDOW_MSEC := 250
const BLAST_FX_MAX := 6

static var _depth := 0              # an explosion's kill may start another: no more than MAX_BLAST_DEPTH deep
static var _thunder_hits := {}      # shooter peer: bullet hits since the last lightning
static var _blast_stamps: Array[int] = []


## The night's state when a charm may act (a night, a bless section, a real player); {} otherwise.
static func _live(n: Node, shooter: int) -> Dictionary:
	if n == null or not n.is_inside_tree():
		return {}
	var gs := n.get_tree().root.get_node_or_null("GameState")
	if gs == null or str(gs.s.get("phase", "")) != "night" or not (gs.s.get("bless", null) is Dictionary):
		return {}
	return gs.s if shooter > 0 else {}


## Called before a bullet's damage lands; returns the damage to deal.
static func bullet_hit(target: Node, dmg: int, shooter: int) -> int:
	var s := _live(target, shooter)
	if s.is_empty():
		return dmg
	var gs := target.get_tree().root.get_node("GameState")
	dmg = int(round(float(dmg) * BlessRules.hearts_mult(s, _hearts_mode(target, s))))
	if randf() < BlessRules.crit_chance(s, shooter):   # Eagle Eye: self-contained, asks nothing of any other crit
		dmg = int(round(float(dmg) * 2.5))
		if BlessRules.jackpot_open(s):
			s.money = int(s.money) + 1
			s.bless["jack"] = int(s.bless.get("jack", 0)) + 1
			gs.touch(true)
	if target.has_method("apply_status"):
		var burn := BlessRules.burn_dps(s, shooter)
		if burn > 0.0:
			target.apply_status("burn", burn, 3.0, shooter)
		var slow := BlessRules.slow_amount(s, shooter)
		if slow > 0.0:
			target.apply_status("slow", slow, 1.5)
	var seat := TowerRules.seat(shooter)
	var th := BlessRules.stacks(s, seat, "thunder")
	if th > 0:
		var n := int(_thunder_hits.get(shooter, 0)) + 1
		if n >= BlessRules.thunder_every(th):
			n = 0
			_lightning(target, s, shooter)
		_thunder_hits[shooter] = n
	return dmg


## A tower's damage (shooter <= -1000) with Parol Light on; anything else unchanged.
static func scale(target: Node, amount: int, shooter: int) -> int:
	if shooter > -1000 or target == null or not target.is_inside_tree():
		return amount
	var gs := target.get_tree().root.get_node_or_null("GameState")
	if gs == null or str(gs.s.get("phase", "")) != "night":
		return amount
	return int(round(float(amount) * BlessRules.tower_mult(gs.s)))


## A creature just died to `shooter`: Warm Lugaw, Helping Hands, Firecracker Heart.
static func killed(target: Node, shooter: int) -> void:
	var s := _live(target, shooter)   # also {} once the kill ended the night: nothing to do then
	if s.is_empty():
		return
	var seat := TowerRules.seat(shooter)
	var world := target.get_tree().current_scene
	var lugaw := BlessRules.stacks(s, seat, "lugaw")
	if lugaw > 0 and world:
		var players := world.get_node_or_null("Players")
		if players:
			for p in players.get_children():
				var id := str(p.name).to_int()
				if id == shooter or BlessRules.synergy(s, "homecook"):   # Home Cooking: the partner too, anywhere
					p.heal_by.rpc_id(id, 4 * lugaw)
	var hands := BlessRules.stacks(s, seat, "hands")
	if hands > 0 and int(s.get("store_hp", 0)) > 0:
		s.store_hp = mini(StoreRules.store_hp_max(s), int(s.store_hp) + hands)
		target.get_tree().root.get_node("GameState").touch(true)
	var max_hp := int(target.health.max_hp) if target.get("health") != null else 10
	var blast := BlessRules.blast(s, seat, max_hp)
	if int(blast.dmg) > 0 and _depth < MAX_BLAST_DEPTH:
		_explode(target, shooter, blast)


static func _explode(target: Node3D, shooter: int, blast: Dictionary) -> void:
	_depth += 1
	var at := target.global_position
	var enemies := target.get_parent()
	for e in enemies.get_children():
		if e == target or not e.has_method("apply_hit") or e.health.is_dead():
			continue
		if e.global_position.distance_to(at) <= float(blast.radius):
			e.apply_hit(int(blast.dmg), shooter, e.global_position + Vector3(0, 0.6, 0))   # zone "": never re-enters bullet_hit
			if bool(blast.burn) and is_instance_valid(e) and e.has_method("apply_status"):
				e.apply_status("burn", 8.0, 3.0, shooter)
	_depth -= 1
	_blast_fx(target, at, float(blast.radius))


## Draw the explosion on every screen, at most BLAST_FX_MAX in BLAST_FX_WINDOW_MSEC (a crowd's chain stays cheap).
static func _blast_fx(from: Node, at: Vector3, r: float) -> void:
	var now := Time.get_ticks_msec()
	while not _blast_stamps.is_empty() and now - _blast_stamps[0] > BLAST_FX_WINDOW_MSEC:
		_blast_stamps.pop_front()
	if _blast_stamps.size() >= BLAST_FX_MAX:
		return
	_blast_stamps.append(now)
	var d := from.get_tree().current_scene.get_node_or_null("BlessDirector")
	if d:
		d._blast_fx.rpc(at, r)


## Thunder Charm: 40 damage to the target and its nearest three (five with Halo-halo Storm, which also freezes them).
static func _lightning(target: Node3D, s: Dictionary, shooter: int) -> void:
	var halo := BlessRules.synergy(s, "halohalo")
	var near: Array = []
	for e in target.get_parent().get_children():
		if e != target and e.has_method("apply_hit") and not e.health.is_dead() \
				and e.global_position.distance_to(target.global_position) <= THUNDER_REACH:
			near.append(e)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(target.global_position) < b.global_position.distance_to(target.global_position))
	var struck: Array = [target] + near.slice(0, 5 if halo else 3)
	var points := PackedVector3Array()
	for e in struck:
		points.append(e.global_position + Vector3(0, 0.8, 0))
	var scene := target.get_tree().current_scene
	scene._kidlat_fx.rpc(target.global_position, points, 1, 0)
	for e in struck:
		if is_instance_valid(e) and not e.health.is_dead():
			if halo and e.has_method("apply_status"):
				e.apply_status("freeze", 0.0, 1.0)
			e.apply_hit(THUNDER_DMG, shooter, e.global_position + Vector3(0, 0.6, 0))


## Two Hearts' state: "alone" on a one-player night, "near" when the two stand within 8 m, else "far".
static func _hearts_mode(target: Node, s: Dictionary) -> String:
	if BlessRules.team(s, "hearts") <= 0:
		return "far"
	if BlessRules.seats(s).size() < 2:
		return "alone"
	var players := target.get_tree().current_scene.get_node_or_null("Players")
	if players == null or players.get_child_count() < 2:
		return "far"
	var a := players.get_child(0) as Node3D
	var b := players.get_child(1) as Node3D
	return "near" if a and b and a.global_position.distance_to(b.global_position) <= HEARTS_REACH else "far"
