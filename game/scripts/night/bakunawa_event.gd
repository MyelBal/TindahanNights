class_name BakunawaEvent
extends Node
## The Bakunawa night, host side. Early in a lucky night (BakunawaRules.wave) the serpent that eats the moon circles low over the
## town: shoot it, or bang the pots by the store until the noise drives it down (stunned, it takes double
## damage). 48 seconds, then it gets away; killed, it pays well. Every peer runs this node: the host decides,
## every peer sends its own pot bangs. What it looks like is BakunawaShow (it follows `s.night.bakunawa`).
## Test flags: --bakunawa=S starts it S s after the first wave, whatever `due` says; --bakunawa-test=noise fills
## the noise bar by itself (it stuns), =win kills it 10 s in; --lineup=a,b,c stands those creatures in a row in
## front of the store, held, for a look.

const ZOMBIE_SCENE := preload("res://scenes/zombie.tscn")
const STUN_AT := Vector3(0.4, 0.8, 6.5)   # where it crashes (the crossroads)
const WRITE_EVERY := 0.25                  # the snapshot state is written at most 4 times a second
const FREEZE_SEC := 4.0
const WIN_HEAL := 100
const WIN_STORE_HP := 60
const LEAVE_SEC := 1.5

var night: NightDirector

var _z: Zombie
var _t := 0.0                # seconds since it came
var _noise := 0.0
var _stun_left := 0.0
var _dive_n := 0
var _dive_at := BakunawaRules.DIVE_FIRST   # seconds (_t) of the next dive
var _dive_t := -1.0          # seconds into the dive under way, -1 = none
var _dive_to := Vector3.ZERO
var _dive_from := Vector3.ZERO
var _leave_t := -1.0         # seconds into swimming away (gone), -1 = not leaving
var _bang_ms := {}           # peer -> msec of its last bang (the duplicate guard)
var _my_bang_ms := 0         # this machine's own last request
var _write_t := 0.0
var _written := ""
var _started := false
var _test := ""              # --bakunawa-test=noise|win
var _flag_left := -1.0       # --bakunawa=S: seconds until the forced start (-1 = no flag)
var _flag_armed := false
var _lineup_kinds := PackedStringArray()
var _lineup: Array[Zombie] = []
var _lineup_t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bakunawa="):
			_flag_left = float(a.get_slice("=", 1))
		elif a.begins_with("--bakunawa-test="):
			_test = a.get_slice("=", 1)
		elif a.begins_with("--lineup="):
			_lineup_kinds = a.get_slice("=", 1).split(",")
	GameState.event.connect(_on_event)


# --- Host: starting it ---------------------------------------------------------------

## Called when wave `w` starts.
func on_wave(w: int) -> void:
	if not multiplayer.is_server():
		return
	var s: Dictionary = GameState.s
	if _flag_left >= 0.0 and w == 1:
		_flag_armed = true
	if w != BakunawaRules.wave(int(s.night.get("waves", 10))) or BakunawaRules.stage(s) != "" or FinalBossRules.stage(s) != "":
		return
	if BakunawaRules.due(s, CampaignRules.night_kind(s), TownRules.night(s), Time.get_date_string_from_system()):
		_start()


func _start() -> void:
	if _started or night == null or night.enemies == null:
		return
	_started = true
	var s: Dictionary = GameState.s
	var world := get_parent()
	var players := world.get_node("Players").get_child_count() if world and world.get_node_or_null("Players") else 1
	_z = ZOMBIE_SCENE.instantiate()
	_z.type = "bakunawa"
	_z.hold = true
	_z.untargetable = true
	_z.hp_mult = BakunawaRules.hp_mult(night.hp_mult(), players)
	_z.position = BakunawaRules.circle(0.0)
	_z.killed.connect(_on_won)
	night.enemies.add_child(_z, true)
	s["bakunawa_seen"] = int(s.get("bakunawa_seen", 0)) + 1
	s["bakunawa_date"] = Time.get_date_string_from_system()
	_t = 0.0
	_noise = 0.0
	_write("rise", true)
	GameState.host_event("bakunawa_start", {})


# --- Host: the fight -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if _flag_armed and not _started:
		_flag_left -= delta
		if _flag_left <= 0.0:
			_start()
	if _leave_t >= 0.0:
		_swim_off(delta)
		return
	if not _started or not is_instance_valid(_z) or _z.health.is_dead():
		return
	var st := BakunawaRules.stage(GameState.s)
	if st not in BakunawaRules.LIVE:
		return
	_t += delta
	if st == "rise" and _t >= BakunawaRules.RISE_SEC:
		_z.untargetable = false
		st = "fly"
	if st == "stun":
		_stun_left -= delta
		if _stun_left <= 0.0:
			_brain().stunned = false
			st = "fly"
	else:
		_noise = maxf(0.0, _noise - BakunawaRules.NOISE_FALL * delta)
		if _noise >= BakunawaRules.NOISE_FULL:
			st = "stun"
			_stun_left = BakunawaRules.STUN_SEC
			_noise = 0.0
			_dive_t = -1.0
			_brain().stunned = true
			GameState.host_event("bakunawa_stun", {})
	if _t >= BakunawaRules.TOTAL_SEC:
		_give_up()
		return
	_move(delta, st)
	_write(st)
	if _test == "noise" and st == "fly":
		_noise += 30.0 * delta
	elif _test == "win" and _t >= 10.0:
		_z.untargetable = false
		_z.apply_hit(1000000, 1, _z.global_position)


func _brain() -> BakunawaBrain:
	return _z._brain as BakunawaBrain


## Where the head goes this tick: circling, diving at a player, or crashed at the crossroads when stunned.
func _move(delta: float, st: String) -> void:
	var goal := BakunawaRules.circle(_t)
	if st == "stun":
		goal = STUN_AT
	elif st == "fly":
		goal = _dive_goal(delta, goal)
	var before := _z.global_position
	# One smoothing for every case: a dive or a crash is a goal the head flies to quickly, so no jump on a state change.
	_z.global_position = before.lerp(goal, 1.0 - exp(-8.0 * delta)) if st == "stun" or _dive_t >= 0.0 else goal
	var d := _z.global_position - before
	if Vector2(d.x, d.z).length() > 0.001:
		_z.rotation.y = lerp_angle(_z.rotation.y, atan2(d.x, d.z), 1.0 - exp(-6.0 * delta))


## Dives at a player every DIVE_EVERY seconds: a ring warns, the head drops, hits where it lands, climbs back.
func _dive_goal(delta: float, circling: Vector3) -> Vector3:
	if _dive_t < 0.0:
		if _t >= _dive_at:
			var who := _pick_victim()
			if who != Vector3.INF:
				_dive_t = 0.0
				_dive_from = _z.global_position
				_dive_to = Vector3(who.x, 0.9, who.z)
				_dive_at = _t + BakunawaRules.DIVE_EVERY
				GameState.host_event("bakunawa_dive", {"x": who.x, "z": who.z})
			else:
				_dive_at = _t + 1.0
		return circling
	var before := _dive_t
	_dive_t += delta
	var warn := BakunawaRules.DIVE_WARN
	if _dive_t < warn:   # dropping onto the ring
		return _dive_from.lerp(_dive_to, ease(_dive_t / warn, 2.0))
	if before < warn:    # the landing
		_land()
	var back := _dive_t - warn
	if back >= BakunawaRules.DIVE_BACK:
		_dive_t = -1.0
		return circling
	return _dive_to.lerp(circling, ease(back / BakunawaRules.DIVE_BACK, 0.5))


## The living players, taking turns (the next one after the last it dived at).
func _pick_victim() -> Vector3:
	var list: Array[Player] = _living_players()
	if list.is_empty():
		return Vector3.INF
	_dive_n += 1
	return list[_dive_n % list.size()].global_position


func _land() -> void:
	for p in _living_players():
		if Vector2(p.global_position.x - _dive_to.x, p.global_position.z - _dive_to.z).length() <= BakunawaRules.DIVE_R:
			p.apply_damage(BakunawaRules.DIVE_DMG)
	# (every peer's BakunawaShow shakes the ground itself)


func _living_players() -> Array[Player]:
	var out: Array[Player] = []
	var root := get_parent().get_node_or_null("Players") if get_parent() else null
	if root:
		for p in root.get_children():
			if p is Player and p.hp > 0 and not p.downed:
				out.append(p)
	return out


## Time is up: it lets go of the moon and swims off. No penalty.
func _give_up() -> void:
	if BakunawaRules.stage(GameState.s) not in BakunawaRules.LIVE:
		return
	_write("gone", true)
	GameState.host_event("bakunawa_end", {"won": false, "coins": 0})
	_leave_t = 0.0
	_z.untargetable = true


func _swim_off(delta: float) -> void:
	_leave_t += delta
	if is_instance_valid(_z):
		_z.global_position += Vector3(0.0, 5.0, 0.0) * delta + _z.global_basis.z * 6.0 * delta
	if _leave_t >= LEAVE_SEC:
		_leave_t = -1.0
		if is_instance_valid(_z):
			_z.queue_free()
		_z = null


## The killing blow: the light comes back and the town is rewarded. The first of won / gone wins.
func _on_won(_type: String, _by: int) -> void:
	if not multiplayer.is_server() or BakunawaRules.stage(GameState.s) not in BakunawaRules.LIVE:
		return
	var s: Dictionary = GameState.s
	var coins := BakunawaRules.reward(TownRules.night(s))
	s.money = int(s.money) + coins
	s["materials"] = s.get("materials", {})
	s.materials["moonstone"] = int(s.materials.get("moonstone", 0)) + 1
	s.store_hp = mini(StoreRules.store_hp_max(s), int(s.store_hp) + WIN_STORE_HP)
	for p in _living_players():
		p.heal_by.rpc_id(p.name.to_int(), WIN_HEAL)
	for e in night.enemies.get_children():   # every creature freezes while the light returns
		if e is Zombie and e != _z and not e.health.is_dead():
			e.apply_status("freeze", 0.0, FREEZE_SEC)
	_write("won", true)
	if BookRules.record(s, "bakunawa"):   # it pays no bounty, so it is not counted by the night's kills
		GameState.host_event("book_new", {"type": "bakunawa"})
	if Zombie.LOG:
		print("BAKUNAWA won +%d money=%d moonstone=%d store=%d" % [coins, int(s.money), int(s.materials.moonstone), int(s.store_hp)])
	GameState.host_event("bakunawa_end", {"won": true, "coins": coins})


## The pot at `peer`'s feet was banged (a request from any peer, the host's too). False = nothing happened:
## the guard against a double tap, a spam, a bang from too far or while it is stunned.
func bang(peer: int) -> bool:
	if not multiplayer.is_server() or not is_instance_valid(_z):
		return false
	var p := get_parent().get_node_or_null("Players/%d" % peer) as Player
	if p == null or p.downed or not BakunawaRules.pot_near(GameState.s, p.global_position):
		return false
	var now := Time.get_ticks_msec()
	if float(now - int(_bang_ms.get(peer, -100000))) / 1000.0 < BakunawaRules.BANG_CD:
		return false
	var together := false
	for other in _bang_ms:
		if other != peer and float(now - int(_bang_ms[other])) / 1000.0 <= BakunawaRules.TOGETHER_SEC:
			together = true
	_bang_ms[peer] = now
	_noise = minf(BakunawaRules.NOISE_FULL, _noise + (BakunawaRules.NOISE_TOGETHER if together else BakunawaRules.NOISE_BANG))
	GameState.host_event("bakunawa_bang", {"by": peer, "x": p.global_position.x, "z": p.global_position.z, "together": together}, true)
	return true


## Writes the state the snapshot carries (`st`, whole seconds `left`, whole `noise`), 4 times a second at most.
func _write(st: String, now := false) -> void:
	_write_t -= get_physics_process_delta_time()
	var key := "%s|%d|%d" % [st, ceili(BakunawaRules.TOTAL_SEC - _t), int(_noise)]
	if not now and (_write_t > 0.0 or key == _written):
		return
	_write_t = WRITE_EVERY
	_written = key
	var n: Dictionary = GameState.s.night
	n["bakunawa"] = {"st": st, "left": maxi(0, ceili(BakunawaRules.TOTAL_SEC - _t)), "noise": int(_noise)}
	GameState.touch(true)


# --- Every peer ----------------------------------------------------------------------------

func _process(_delta: float) -> void:
	_lineup_tick(_delta)
	var world := get_parent()
	var me := world.get("_me") as Player if world else null
	if me == null or not is_instance_valid(me) or me.downed or not Input.is_action_just_pressed("interact"):
		return
	if not BakunawaRules.pot_near(GameState.s, me.global_position):
		return
	var now := Time.get_ticks_msec()
	if float(now - _my_bang_ms) / 1000.0 < BakunawaRules.BANG_CD:
		return
	_my_bang_ms = now
	GameState.request("bakunawa_bang")


## The night, the store or the day ended with it still out: it is gone, no event, no reward.
func _on_event(name: String, _data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	if name == "night_start" and not _lineup_kinds.is_empty():
		get_tree().create_timer(2.0).timeout.connect(_stand_lineup.bind(_lineup_kinds))
	if name not in ["dawn", "store_fell", "day_start"]:
		return
	if BakunawaRules.stage(GameState.s) in BakunawaRules.LIVE:
		_write("gone", true)
	if is_instance_valid(_z):
		_z.queue_free()
	_z = null
	_started = false
	_leave_t = -1.0
	_dive_t = -1.0


# --- --lineup: a row of creatures in front of the store, for a look ---------------------------

func _stand_lineup(kinds: PackedStringArray) -> void:
	var x := -1.8 * (kinds.size() - 1)
	for k in kinds:
		var z: Zombie = ZOMBIE_SCENE.instantiate()
		z.type = k
		z.hold = true
		z.untargetable = true   # the towers would kill the row in seconds
		z.position = Vector3(x, 0.0, 2.5)
		night.enemies.add_child(z, true)
		_lineup.append(z)
		x += 3.6
	_lineup_t = 1.0


func _lineup_tick(delta: float) -> void:
	if _lineup.is_empty():
		return
	_lineup_t += delta
	for z in _lineup:
		if is_instance_valid(z) and z._brain:
			if z.type == "batibat" and fmod(_lineup_t, 5.0) < delta:
				z.brain_fx.rpc("sit", z.global_position)
			elif z.type == "balbal" and fmod(_lineup_t, 3.0) < delta:
				z.brain_fx.rpc("gulp", z.aim_point())
			if z.type == "bungisngis" and fmod(_lineup_t, 4.0) < delta:
				z.brain_fx.rpc("laugh", z.global_position + Vector3(2, 0, 4))
			elif z.type == "nuno" and fmod(_lineup_t, 6.0) < delta:
				z.brain_fx.rpc("dig" if int(_lineup_t / 6.0) % 2 == 0 else "rise", z.global_position)
