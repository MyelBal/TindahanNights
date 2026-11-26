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


## `night`: the town's own night number (TownRules.night), not the running day.
func start(night: int, players: int) -> void:
	if not multiplayer.is_server():
		return
	stop()
	_rng.randomize()
	_waves = load("res://scripts/wave_director.gd").new()
	add_child(_waves)
	_waves.load_waves()
	# The campaign decides the night's difficulty (advent nights hold their boss night's) and its bosses.
	var n := maxi(1, CampaignRules.wave_night(GameState.s, night))
	_waves.must_bosses = CampaignRules.night_bosses(GameState.s)
	_waves.roster = TownRules.roster(GameState.s)
	# A capped night (WaveDirector.cap_crowd) has fewer creatures, each standing for several.
	_crowd = _waves.crowd_mult(n)
	_hp_mult = _waves.hp_mult(n, _waves.night_count()) * StoreTiers.night_mult(GameState.s) * DifficultyRules.hp_mult(GameState.s)
	_store_mult = _waves.store_dmg_mult(n) * _waves.dmg_mult(n, _crowd) * DifficultyRules.dmg_mult(GameState.s)
	_waves.spawn_requested.connect(_spawn)
	_waves.wave_started.connect(func(w: int) -> void:
		GameState.s.night.wave = w
		var wl: Array = _waves.waves_for_night(n)
		var horde: bool = w - 1 < wl.size() and bool(wl[w - 1].get("horde", false))
		GameState.host_event("wave", {"wave": w, "waves": GameState.s.night.waves, "horde": horde}))
	_waves.night_cleared.connect(func(_n: int) -> void: _finish())
	GameState.s.night.waves = _waves.waves_for_night(n).size()
	var counts := {}
	var lanes := {}
	for w in _waves.waves_for_night(n):
		for t in w.types:
			counts[t] = int(counts.get(t, 0)) + int(w.types[t])
		for l in w.spawn_points:
			lanes[l] = true
	var parts := []
	for t in counts:
		if int(counts[t]) > 0:
			parts.append("%d %s" % [counts[t], FolkloreModels.display_name(t)])
	GameState.s.night.preview = "Incoming: %s\nfrom %s" % [", ".join(parts), LaneMap.describe(lanes.keys()).to_upper()]
	GameState.s.night.lanes = lanes.keys()
	GameState.s.night.prep = int(PREP_SEC)
	GameState.touch()
	GameState.host_event("prep", {"seconds": int(PREP_SEC)})
	_running = true
	_prep = PREP_SEC
	_pending = {"n": n, "players": players}
	_raid = HouseRules.raid_chance(n)
	if OS.get_cmdline_user_args().has("--raid"):  # test flag: every creature raids a house
		_raid = 1.0


var _guard_t := 0.0
var _hp_mult := 1.0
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
			var bonus := int(round(sec * float(_waves.CALL_BONUS_PER_SEC)))
			GameState.s.money = int(GameState.s.money) + bonus
			GameState.host_event("next_wave", {"bonus": bonus})
			GameState.touch()


func stop() -> void:
	_running = false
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
	z.hp_mult = _hp_mult * (_waves.wave_mult(int(_waves.current_wave)) if _waves else 1.0) * (1.0 if type.begins_with("boss") else _crowd)
	z.killed.connect(_on_killed)
	z.set_meta("lane", lane)
	if type.begins_with("boss"):
		GameState.host_event("boss_arrive", {"type": type})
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


func _on_killed(type: String, by: int) -> void:
	var coins := StoreRules.night_kill(GameState.s, type)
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


func _finish() -> void:
	if not _running:
		return
	_running = false
	if enemies:   # sunrise: whatever is left burns away
		for e in enemies.get_children():
			e.queue_free()
	StoreRules.night_end(GameState.s)
	GameState.touch()
	GameState.host_event("dawn", GameState.s.night)
	get_tree().create_timer(0.5).timeout.connect(stop)
