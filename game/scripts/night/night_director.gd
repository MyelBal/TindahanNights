class_name NightDirector
extends Node
## Host-side night: asks WaveDirector when to spawn, spawns folklore creatures on the night's open lanes (LaneMap) through a
## MultiplayerSpawner, pays bounties, applies store damage and ends the night at dawn (or when the store falls).

const ZOMBIE_SCENE := preload("res://scenes/zombie.tscn")

var enemies: Node3D
var spawner: MultiplayerSpawner
var _waves: Node
var _rng := RandomNumberGenerator.new()
var _running := false
var _prep := 0.0
var _pending := {}
## The TowerManager (World sets it): the final boss's skills land on its towers.
var towers: Node
## The Bakunawa night's host logic (a child of the world; a wave may start it: BakunawaRules.wave).
var bakunawa: BakunawaEvent
static var LOG := OS.get_cmdline_user_args().has("--log")
var force_intro := false     # the command center's call-in: the next boss plays its entrance even if seen
var _last_boss_lane := ""   # the cave the last sub-boss came out of: the final boss breaks out of it
var _final: Node3D          # the final boss (host), once summoned
var _final_t := 0.0         # seconds since the summon (the cutscene's clock on the host)
var _tour: Array = []       # the houses he still means to smash, in order (FinalBossRules.house_tour)
var _final_lane := ""
var _fight_t := 0.0         # seconds since he woke (host)
var _stall_until := 0.0     # he stands rooted, casting, until _fight_t reaches this
var _blink := {}            # his blink under way: {"t", "to", "face", "moved"}
var _goons: Array = []      # what climbed out of the pit with him, still climbing: [{z, t}]
var _goons_out := 0         # how many have come in all
var _skill_cd := {}         # his skills: seconds to the next cast
var _skill_warn := {}       # and those warned, landing when this reaches 0

## Build phase before the waves: 2 minutes 30 seconds (skip with the button or N).
const PREP_SEC := 150.0


## Called by the world on every peer so node paths match; only the host ever starts a night.
func setup(world: Node3D) -> void:
	enemies = Node3D.new()
	enemies.name = "Enemies"
	world.add_child(enemies)
	spawner = MultiplayerSpawner.new()
	spawner.name = "EnemySpawner"
	world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(enemies)
	spawner.add_spawnable_scene(ZOMBIE_SCENE.resource_path)
	bakunawa = BakunawaEvent.new()
	bakunawa.name = "Bakunawa"
	bakunawa.night = self
	world.add_child(bakunawa)


## `night`: the town's own night number (TownRules.night), not the running day.
func start(night: int, players: int) -> void:
	if not multiplayer.is_server():
		return
	stop()
	_rng.randomize()
	_waves = load(SiegeRules.director(GameState.s)).new()
	add_child(_waves)
	_waves.load_waves()
	# The campaign decides the night's difficulty (advent nights hold their boss night's) and its bosses.
	var n := maxi(1, CampaignRules.wave_night(GameState.s, night))
	_waves.must_bosses = CampaignRules.night_bosses(GameState.s)
	_waves.calendar = CampaignRules.act(GameState.s) < CampaignRules.AFTER
	_waves.roster = TownRules.roster(GameState.s)
	_waves.wave_total = CampaignRules.wave_count(GameState.s)
	# A capped night (WaveDirector.cap_crowd) has fewer creatures, each standing for several.
	_crowd = _waves.crowd_mult(n)
	_hp_mult = _waves.hp_mult(n, _waves.night_count()) * StoreTiers.night_mult(GameState.s) * DifficultyRules.hp_mult(GameState.s)
	_store_mult = _waves.store_dmg_mult(n) * _waves.dmg_mult(n, _crowd) * DifficultyRules.dmg_mult(GameState.s)
	_waves.spawn_requested.connect(_spawn)
	_waves.wave_started.connect(func(w: int) -> void:
		GameState.s.night.wave = w
		if is_instance_valid(bakunawa):
			bakunawa.on_wave(w)
		var wl: Array = _waves.waves_for_night(n)
		var horde: bool = w - 1 < wl.size() and bool(wl[w - 1].get("horde", false))
		GameState.host_event("wave", {"wave": w, "waves": GameState.s.night.waves, "horde": horde}))
	_waves.night_cleared.connect(func(_n: int) -> void: _on_cleared())
	# A finale with a final boss has no sunrise: it ends when the night is cleared and he has fallen.
	_waves.no_sunrise = FinalBossRules.boss_for(GameState.s) != "" and CampaignRules.night_kind(GameState.s) == "finale"
	GameState.s.night.erase("final")
	_last_boss_lane = ""
	_final = null
	_goons.clear()
	_goons_out = 0
	_skill_cd.clear()
	_skill_warn.clear()
	GameState.s.night.waves = _waves.waves_for_night(n).size()
	GameState.s.night.pay = 1.0 if SiegeRules.on(GameState.s) else _waves.pay(int(GameState.s.night.waves))
	var counts := {}
	var lanes := {}
	for w in _waves.waves_for_night(n):
		for t in w.types:
			counts[t] = int(counts.get(t, 0)) + int(w.types[t])
		for l in w.spawn_points:
			lanes[l] = true
	GameState.s.night.preview = "Incoming: %s\nfrom %s" % [NightPreview.line(counts), LaneMap.describe(lanes.keys()).to_upper()]
	GameState.s.night.lanes = lanes.keys()
	var prep := SiegeRules.PREP_SEC if SiegeRules.on(GameState.s) else PREP_SEC
	GameState.s.night.prep = int(prep)
	GameState.touch()
	GameState.host_event("prep", {"seconds": int(prep)})
	_running = true
	_prep = prep
	_pending = {"n": n, "players": players}
	_raid = HouseRules.raid_chance(n)
	if OS.get_cmdline_user_args().has("--raid"):  # test flag: every creature raids a house
		_raid = 1.0


var _guard_t := 0.0
var _hp_mult := 1.0


## Tonight's creature toughness (the Bakunawa's own HP follows it).
func hp_mult() -> float:
	return _hp_mult


## How many creatures each one tonight stands for (WaveDirector.cap_crowd): their HP. Never a boss's.
var _crowd := 1.0
var _store_mult := 1.0
var _raid := 0.0


var _ot_sent := -1


func _process(delta: float) -> void:
	if _waves and _running:
		var left := int(ceil(_waves.time_left()))
		var nxt := int(ceil(_waves.next_wave_in()))
		if left != _ot_sent or nxt != int(GameState.s.night.get("next_in", -9)):   # the countdowns, for the HUD
			_ot_sent = left
			GameState.s.night["left"] = left
			GameState.s.night["next_in"] = nxt   # to the next wave; -1 on the last wave
			GameState.touch(true)
	if _running and FinalBossRules.stage(GameState.s) in ["summon", "awake"]:
		_final_tick(delta)
	if _running and _prep <= 0.0:
		_guard_t -= delta
		var slow := PetRules.guard_slow(GameState.s)
		if _guard_t <= 0.0 and slow > 0.0 and enemies:
			_guard_t = 1.0
			for e in enemies.get_children():
				if absf(e.global_position.x) < 7.5 and e.global_position.z > -14.5 and e.global_position.z < -2.5:
					e.apply_status("slow", slow, 1.2)
	if _waves and _running and _prep <= 0.0:
		var nx: bool = _waves.can_call()
		if nx != bool(GameState.s.night.get("next", false)):
			GameState.s.night["next"] = nx
			GameState.touch(true)
	if not _running or _prep <= 0.0:
		return
	var before := int(ceil(_prep))
	_prep -= delta
	var now := maxi(0, int(ceil(_prep)))
	if now != before:
		GameState.s.night.prep = now
		GameState.touch(true)
	if _prep <= 0.0 and _waves:
		_waves.start_night(_pending.n, _pending.players, _rng.randi())


## Host: skip the rest of the build phase; during the fight, call the next wave now (a bonus per second
## skipped).
func skip_prep() -> void:
	if _prep > 0.0:
		_prep = 0.01
	elif _waves and _running:
		var sec: float = _waves.call_next()
		if sec > 0.0:
			var bonus: int = _waves.call_bonus(sec)
			GameState.s.money = int(GameState.s.money) + bonus
			GameState.host_event("next_wave", {"bonus": bonus})
			GameState.touch()


## The command center's Clear (host): the rest of the waves already out is dropped, every creature out dies,
## and the next wave comes now (in the build phase, the first). On the last wave that clears the night.
func dev_clear() -> void:
	if _waves:
		_waves.dev_drop_called()
	if enemies:
		for e in enemies.get_children():
			if e.has_method("dev_kill"):
				e.dev_kill()
	skip_prep()


func stop() -> void:
	_running = false
	_final = null
	if _waves:
		_waves.queue_free()
		_waves = null
	if enemies:
		for e in enemies.get_children():
			e.queue_free()


func _spawn(type: String, lane: String) -> void:
	var pt := Prof.begin()
	_spawn_one(type, lane)
	Prof.end("spawn", pt)


func _spawn_one(type: String, lane: String) -> void:
	var p := LaneMap.path(lane)
	var start := LaneMap.approach_point(lane)
	var z := ZOMBIE_SCENE.instantiate()
	z.type = type
	# Walk down the hill trail to the lane, then follow it to the one spot at the store's front. Flyers follow
	# it too (over it, in the air): from the back lanes they used to fly straight over the store.
	z.path = p.slice(0, p.size() - 1)
	z.store_pos = p[p.size() - 1]
	z.keep_out = StoreLayout.footprint(int(GameState.s.get("store_tier", 1))).grow(0.45)
	var dir := (p[0] - start).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	z.position = start + side * _rng.randf_range(-0.6, 0.6)
	z.elite = not type.begins_with("boss") and int(GameState.s.day) >= 2 and _rng.randf() < minf(0.35, 0.08 + 0.03 * int(GameState.s.day))
	var boss := type.begins_with("boss")
	var step := 1.0
	if _waves:
		step = _waves.boss_mult(int(_waves.current_wave)) if boss else _waves.wave_mult(int(_waves.current_wave))
	z.hp_mult = _hp_mult * step * (1.0 if boss else _crowd * BlessRules.foe_mult(GameState.s))
	if type.begins_with("boss"):   # before _on_killed: that one may clear the night and summon from this lane
		z.killed.connect(func(_t: String, _by: int) -> void: _last_boss_lane = lane)
	z.killed.connect(_on_killed.bind(z.elite))
	z.set_meta("lane", lane)
	if type.begins_with("boss"):
		var intro := StoryDirector.claim_intro(GameState.s, type, Cutscene.is_playing() or BossEntranceCam.is_claimed(),
				force_intro or OS.get_cmdline_user_args().has("--boss-intro"))
		force_intro = false
		GameState.host_event("boss_arrive", {"type": type, "intro": intro})
	var raid := {}
	if _raid > 0.0 and not (type in FolkloreModels.FLYING) and not type.begins_with("boss") and _rng.randf() < _raid:
		raid = HouseRules.target_for_lane(GameState.s, lane)
	if raid.is_empty():
		z.hit_store.connect(_on_hit_store.bind(z))
	else:
		# Breaks off the lane after waypoint `wp` and goes for the neighbor's house.
		z.path = p.slice(0, int(raid.wp) + 1)
		z.store_pos = raid.point
		z.set_meta("house", int(raid.id))
		z.set_meta("raid_wp", int(raid.wp))
		z.hit_store.connect(_on_hit_house.bind(int(raid.id), z))
	enemies.add_child(z, true)


## Host: a raider hit house `id`. When it falls, every raider on it turns back toward the store.
func _on_hit_house(dmg: int, id: int, z: Node) -> void:
	if not _running:
		return
	var r := HouseRules.hit(GameState.s, id, maxi(1, int(round(dmg * _store_mult))))
	GameState.touch(true)   # soft; a house falling sends its own urgent event below
	if r == "fell":
		GameState.host_event("house_fell", {"id": id, "name": HouseRules.name_of(id)})
		for e in enemies.get_children():
			if e.has_meta("house") and int(e.get_meta("house")) == id:
				_retarget_store(e)
	elif r == "hit":
		var hp := HouseRules.hp(GameState.s, id)
		if hp + dmg >= HouseRules.HP:  # first hit this night
			GameState.host_event("house_hit", {"id": id, "name": HouseRules.name_of(id)}, true)
	else:
		_retarget_store(z)


func _retarget_store(e: Node) -> void:
	e.remove_meta("house")
	for c in e.hit_store.get_connections():
		e.hit_store.disconnect(c.callable)
	e.hit_store.connect(_on_hit_store.bind(e))
	# Back to its own path where it left it, then on to the store's front like the rest.
	var lp := LaneMap.path(str(e.get_meta("lane", "south_w")))
	e.path = lp.slice(int(e.get_meta("raid_wp", 0)) + 1, lp.size() - 1)
	e._wp = 0
	e.store_pos = lp[lp.size() - 1]


## Host: an expedition ambush creature at `pos` that hunts players (no lane).
func spawn_ambush(type: String, pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var z := ZOMBIE_SCENE.instantiate()
	z.type = type
	z.store_pos = pos
	z.position = pos
	z.hunter = true
	z.killed.connect(func(t: String, by: int) -> void:
		var gs := get_tree().root.get_node("GameState")
		var coins := ExpeditionRules.ambush_kill(gs.s, t)
		gs.host_event("kill", {"type": t, "by": by, "coins": coins}, true))
	enemies.add_child(z, true)


## Host: nothing of the waves sent so far is left (the "Wave cleared!" moment).
func wave_down() -> bool:
	return is_instance_valid(_waves) and _waves.wave_down()


## Host: every kill of the night goes through here: the bounty, the dawn's tally and the Talaan.
func _count_kill(type: String) -> int:
	var coins := StoreRules.night_kill(GameState.s, type)
	if BookRules.record(GameState.s, type):
		GameState.host_event("book_new", {"type": type})
	return coins


func _on_killed(type: String, by: int, elite := false) -> void:
	var coins := _count_kill(type)
	var full := BlessRules.coins(GameState.s, by, coins * (2 if elite else 1))   # an elite pays double; Lucky Coins
	GameState.s.money = int(GameState.s.money) + full - coins
	GameState.s.night.bounty = int(GameState.s.night.bounty) + full - coins
	coins = full
	if type.begins_with("boss"):
		GameState.host_event("boss_down", {"type": type})
	GameState.host_event("kill", {"type": type, "by": by, "coins": coins}, true)
	if _waves:
		_waves.enemy_died()


func _on_hit_store(dmg: int, z: Node) -> void:
	if not _running:
		return
	var fell := StoreRules.night_store_hit(GameState.s, maxi(1, int(round(dmg * _store_mult))))
	_wire_back(z)
	if fell:
		GameState.host_event("store_fell", {})
		_finish()
		return
	# One sync and one event per frame however many hit: 200 creatures at the wall sent 200 events a second,
	# each a network message and a HUD shake.
	if not _store_hit_queued:
		_store_hit_queued = true
		_flush_store_hits.call_deferred()


var _store_hit_queued := false


func _flush_store_hits() -> void:
	_store_hit_queued = false
	if not _running:
		return
	GameState.touch(true)
	GameState.host_event("store_hit", {"hp": GameState.s.store_hp}, true)


## Barbed wire on the store (StoreUpgrades "wire"): the creature that just hit it takes damage back.
## Nobody's kill (shooter 0); what it dealt is tallied for the dawn screen.
func _wire_back(z: Node) -> void:
	var back := StoreUpgrades.wire_damage(GameState.s)
	if back <= 0 or not is_instance_valid(z) or z.health.is_dead():
		return
	var hp0: int = z.health.hp
	z.apply_hit(back, 0, z.global_position + Vector3(0, 0.6, 0))
	StoreRules.night_wire(GameState.s, hp0 - maxi(0, int(z.health.hp)), z.health.is_dead())


## The night is cleared (every creature dead) or, on an ordinary night, the sun is up.
func _on_cleared() -> void:
	if FinalBossRules.should_summon(GameState.s):
		_summon()
	else:
		_finish()


## Host: the finale is cleared: summon the town's final boss (once: the stage machine refuses a second).
## Every peer plays the cutscene from the event; he waits untargetable under his cave until it bursts.
func _summon() -> void:
	if not FinalBossRules.advance(GameState.s, "", "summon"):
		return
	var boss := FinalBossRules.boss_for(GameState.s)
	var lane := FinalBossRules.pick_lane(_last_boss_lane, GameState.s.night.get("lanes", []))
	var f: Dictionary = GameState.s.night.final
	f["boss"] = boss
	f["lane"] = lane
	# nothing else can hold the screen by his wake: his own scene stops any other
	f["intro"] = StoryDirector.claim_intro(GameState.s, boss, false, OS.get_cmdline_user_args().has("--boss-intro"))
	_final_t = 0.0
	_final = _spawn_final(boss, lane)
	GameState.touch()
	GameState.host_event("final_boss", {"boss": boss, "lane": lane, "intro": f.intro})


## Host: a player held "skip" over his speech (FinalBossRules.vote_skip).
func vote_final_skip(peer: int, seen: int) -> String:
	var r := FinalBossRules.vote_skip(GameState.s, peer, seen, _final_t)
	if r == "ok":
		GameState.touch()
	return r


## Host, alone: the player skipped his entrance, so he wakes now instead of standing held until it would have ended.
## (With a partner he waits: they may still be watching.)
func end_final_entrance() -> void:
	_final_t = maxf(_final_t, float(FinalBossRules.BEATS.awake) + BossCamPath.total(str(GameState.s.night.final.get("boss", ""))))


func _spawn_final(boss: String, lane: String) -> Node3D:
	var p := LaneMap.path(lane)
	var z := ZOMBIE_SCENE.instantiate()
	z.type = boss
	z.path = p.slice(0, p.size() - 1)
	z.store_pos = p[p.size() - 1]
	z.keep_out = StoreLayout.footprint(int(GameState.s.get("store_tier", 1))).grow(0.45)
	z.position = FinalBossRules.pit_side(lane, FinalBossRules.REST_OUT) + Vector3(0, 0.2, 0)   # FinalScene draws him climbing out of the pit to here
	z.hp_mult = float(FinalBossRules.hp(_hp_mult, int(_pending.get("players", 1)))) / float(z.STATS[boss].hp)   # the zombie script has no class_name: its constants through the instance
	z.untargetable = true
	z.hold = true
	var town := -CaveMouth.out_dir(lane)
	z.rotation.y = atan2(town.x, town.z)   # he waits facing the town (a held creature does not turn)
	z.killed.connect(_on_final_killed)
	z.set_meta("lane", lane)
	_final_lane = lane
	_tour = FinalBossRules.house_tour(GameState.s, lane)
	_wire_final(z)
	enemies.add_child(z, true)
	return z


## Host: what climbs out of the pit: the pack while he speaks, then a few more through the fight. Each is held
## and untargetable while it climbs, and the first ones until he wakes.
func _tick_goons(delta: float, fight: float) -> void:
	for g: Dictionary in _goons.duplicate():
		if not is_instance_valid(g.z):
			_goons.erase(g)
			continue
		g.t = float(g.t) + delta
		if fight >= 0.0 and float(g.t) >= FinalBossRules.GOON_CLIMB:
			g.z.hold = false
			g.z.untargetable = false
			_goons.erase(g)
	if _goons_out >= FinalBossRules.goons_due(_final_t, fight):
		return
	if enemies.get_child_count() > FinalBossRules.GOON_ALIVE:   # he is one of them
		return
	var g := FinalBossRules.goon(str(GameState.s.night.final.get("boss", "")), _final_lane, _goons_out)
	_goons_out += 1
	if not g.is_empty():
		_goons.append({"z": _spawn_goon(g), "t": 0.0})


func _spawn_goon(g: Dictionary) -> Node3D:
	var p := LaneMap.path(g.lane)
	var z := ZOMBIE_SCENE.instantiate()
	z.type = g.type
	z.path = p.slice(0, p.size() - 1)
	z.store_pos = p[p.size() - 1]
	z.keep_out = StoreLayout.footprint(int(GameState.s.get("store_tier", 1))).grow(0.45)
	z.position = g.at
	var town := -CaveMouth.out_dir(g.lane)
	z.rotation.y = atan2(town.x, town.z)
	z.hp_mult = _hp_mult
	z.untargetable = true
	z.hold = true
	z.set_meta("lane", g.lane)
	# Never _on_killed: it counts the wave's creatures, and the last one of those ends the night.
	z.killed.connect(_on_goon_killed)
	z.hit_store.connect(_on_hit_store.bind(z))
	enemies.add_child(z, true)
	return z


func _on_goon_killed(type: String, by: int) -> void:
	var coins := _count_kill(type)
	GameState.host_event("kill", {"type": type, "by": by, "coins": coins}, true)


## Host: blink him in front of the next standing house of his tour, or, when none is left, back to his pit
## to walk his lane to the store (no blink if he never toured: he is already on it).
func _final_next(z: Node3D) -> void:
	_wire_final(z)   # a fallen house rewires its raiders to the plain store handler (_retarget_store)
	while not _tour.is_empty():
		var stop: Dictionary = _tour.pop_front()
		var id := int(stop.id)
		if HouseRules.hp(GameState.s, id) <= 0:
			continue
		var c := HouseRules.center(id)
		var at: Vector3 = stop.point
		var out := Vector3(at.x - c.x, 0.0, at.z - c.z).normalized()
		z.set_meta("house", id)
		z.path = PackedVector3Array()
		z._wp = 0
		z.store_pos = at
		_blink_to(z, at + out * 1.2, c)   # a step back from the wall: he strides in to strike
		return
	z.remove_meta("house")
	if not z.has_meta("toured"):
		return
	var lp := LaneMap.path(_final_lane)
	z.path = lp.slice(0, lp.size() - 1)
	z._wp = 0
	z.store_pos = lp[lp.size() - 1]
	_blink_to(z, FinalBossRules.pit_side(_final_lane, 1.5), lp[mini(1, lp.size() - 1)])


## Host: his strikes go to _on_final_hit (his tour's house, else the store), never the plain handlers.
func _wire_final(z: Node) -> void:
	for c in z.hit_store.get_connections():
		z.hit_store.disconnect(c.callable)
	z.hit_store.connect(_on_final_hit.bind(z))


## Host: start a blink to `to` (every peer plays its smoke from "final_blink"); _final_tick moves him.
func _blink_to(z: Node3D, to: Vector3, face: Vector3) -> void:
	z.set_meta("toured", true)
	z.untargetable = true
	_blink = {"t": 0.0, "to": to, "face": face, "moved": false}
	var from := z.global_position
	GameState.host_event("final_blink", {"fx": from.x, "fz": from.z, "tx": to.x, "tz": to.z})
	if LOG:
		print("FINAL blink %s -> %s" % [from, to])


## Host: he hit what he stands at: a house on his tour (the next one once it falls) or the store.
func _on_final_hit(dmg: int, z: Node) -> void:
	if not z.has_meta("house"):
		_on_hit_store(dmg, z)
		return
	var id := int(z.get_meta("house"))
	_on_hit_house(dmg, id, z)   # when it falls, every raider on it turns to the store: he goes on with his tour
	if HouseRules.hp(GameState.s, id) <= 0:
		_final_next(z)


## Host, while he is out: the cutscene's beats (he is held where his climb out of the pit ends), then the
## fight: his skills on a cycle, each warned WARN seconds before it lands on the towers around him.
func _final_tick(delta: float) -> void:
	var st := FinalBossRules.stage(GameState.s)
	if st == "summon":
		_final_t += delta
		# counted here, not on the vote: the last one waited on may leave instead of voting
		if FinalBossRules.skip_agreed(GameState.s, GameState.present_players(), _final_t):
			_final_t = float(FinalBossRules.BEATS.awake)   # his entrance flight still runs from here
			GameState.host_event("final_skipped", {})
		_tick_goons(delta, -1.0)
		if is_instance_valid(_final):
			_final.hold = true
		# he stays held and untargetable through the entrance camera's flight back to the players too
		var entrance := BossCamPath.total(str(GameState.s.night.final.get("boss", ""))) if bool(GameState.s.night.final.get("intro", false)) else 0.0
		if _final_t >= float(FinalBossRules.BEATS.awake) + entrance and FinalBossRules.advance(GameState.s, "summon", "awake"):
			if is_instance_valid(_final):
				_final.untargetable = false
				_final.hold = false
				_fight_t = 0.0
				_stall_until = 0.0
				_final_next(_final)
			for k in FinalBossRules.SKILL_ORDER:
				_skill_cd[k] = float(FinalBossRules.FIRST_CAST[k])
			GameState.touch()
			GameState.host_event("final_awake", {"boss": str(GameState.s.night.final.get("boss", ""))})
			if LOG:
				print("FINAL awake at ", _final.global_position if is_instance_valid(_final) else Vector3.INF)
		return
	if not is_instance_valid(_final) or towers == null:
		return
	_fight_t += delta
	_tick_goons(delta, _fight_t)
	_tick_blink(delta)
	_final.hold = not _blink.is_empty() or _fight_t < _stall_until
	for k in FinalBossRules.SKILL_ORDER:
		if _skill_warn.has(k):
			_skill_warn[k] = float(_skill_warn[k]) - delta
			if float(_skill_warn[k]) <= 0.0:
				_skill_warn.erase(k)
				var hit: Array = towers.afflict_around(k, _final.global_position)
				GameState.host_event("boss_skill_hit", {"skill": k, "pads": hit})
				if LOG:
					print("FINAL %s from %s hit %s" % [k, _final.global_position, hit])
			continue
		if not _blink.is_empty():
			continue   # no casting mid-blink: the cooldown waits
		_skill_cd[k] = float(_skill_cd.get(k, 0.0)) - delta
		if float(_skill_cd[k]) <= 0.0:
			_skill_cd[k] = float(FinalBossRules.SKILLS[k].cd)
			_skill_warn[k] = FinalBossRules.WARN
			_stall_until = maxf(_stall_until, _fight_t + FinalBossRules.CAST_SEC)
			var at := _final.global_position
			GameState.host_event("boss_skill", {"skill": k, "x": at.x, "z": at.z, "r": float(FinalBossRules.SKILLS[k].r)})


## Host: his blink. At its half he is moved (a little above the ground: he settles once it ends), turned to
## what he came for; at its end he can be hit again.
func _tick_blink(delta: float) -> void:
	if _blink.is_empty():
		return
	_blink.t = float(_blink.t) + delta
	if not _blink.moved and float(_blink.t) >= FinalBossRules.BLINK_SEC * 0.5:
		_blink.moved = true
		var to: Vector3 = _blink.to
		_final.global_position = Vector3(to.x, maxf(to.y, 0.0) + 0.2, to.z)
		var f: Vector3 = (_blink.face as Vector3) - to
		_final.rotation.y = atan2(f.x, f.z)
	if float(_blink.t) >= FinalBossRules.BLINK_SEC:
		_blink.clear()
		_final.untargetable = false


## Host: the final boss fell. The rot heals back while his body breaks apart, then dawn.
func _on_final_killed(type: String, by: int) -> void:
	var coins := _count_kill(type)
	GameState.host_event("kill", {"type": type, "by": by, "coins": coins}, true)
	if FinalBossRules.advance(GameState.s, "awake", "down"):
		if LOG:
			print("FINAL down; dawn in %.1f s" % float(FinalBossRules.DEATH_BEATS.end))
		GameState.touch()
		GameState.host_event("final_down", {"boss": type})
		# His goons fall with him: they must not go on beating at the store while everyone watches him die.
		for e in enemies.get_children():
			if e != _final and not e.health.is_dead():
				e.untargetable = false
				e.apply_hit(int(e.health.max_hp) * 10, 0, e.global_position + Vector3(0, 0.6, 0))
		get_tree().create_timer(float(FinalBossRules.DEATH_BEATS.end)).timeout.connect(_finish)


## Test flag --final-boss (host): end the waves now and summon the final boss (the act must be the finale).
func debug_summon() -> void:
	if not _running or _waves == null:
		return
	_prep = 0.0
	_waves.queue.clear()
	_waves.alive = 0
	_waves.running = false
	_waves.no_sunrise = true
	for e in enemies.get_children():
		e.queue_free()
	_on_cleared()


func _finish() -> void:
	if not _running:
		return
	_running = false
	if LOG:
		print("NIGHT finished, stage ", FinalBossRules.stage(GameState.s))
	if SiegeRules.on(GameState.s):   # the arcade mode ends here: no repairs, no omen, no campaign
		if enemies:
			for e in enemies.get_children():
				e.queue_free()
		GameState.s.phase = "dawn"
		GameState.touch()
		GameState.host_event("dawn", GameState.s.night)
		get_tree().create_timer(0.5).timeout.connect(stop)
		return
	var burn := _sunrise()
	StoreRules.night_end(GameState.s)
	OmenRules.at_dawn(GameState.s)   # a voice from below, at a few dawns before the finale
	GameState.touch()
	GameState.host_event("dawn", GameState.s.night)
	get_tree().create_timer(0.5 + burn).timeout.connect(stop)


## Sunrise: the sun catches every creature left. They stop and burn away, one in three runs for the trees first
## (Zombie.sunrise, played on every peer); the bodies go when stop() runs. Returns how long the last one takes.
const SUNRISE_STAGGER := 1.2
const FLEE_EVERY := 3


func _sunrise() -> float:
	if enemies == null:
		return 0.0
	var last := -1.0
	var i := 0
	for e in enemies.get_children():
		if e is Zombie and e.state != Zombie.State.DEAD and not e.is_queued_for_deletion():
			var wait := randf() * SUNRISE_STAGGER
			e.sunrise.rpc(i % FLEE_EVERY == 0 and not str(e.type).begins_with("boss"), wait)
			last = maxf(last, wait)
			i += 1
		else:
			e.queue_free()
	return 0.0 if last < 0.0 else last + Zombie.DOOM_SEC + 0.2
