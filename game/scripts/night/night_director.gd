class_name NightDirector
extends Node
## Host-side night: asks WaveDirector when to spawn, spawns folklore creatures on three lanes through a
## MultiplayerSpawner, pays bounties, applies store damage and ends the night at dawn (or when the store falls).

const ZOMBIE_SCENE := preload("res://scenes/zombie.tscn")
## Lane spawn points at the map edge and the store wall each lane attacks.
const LANES := {
	"north": {"spawn": Vector3(0, 0, -20.5), "attack": Vector3(0, 0, -12.6)},
	"east": {"spawn": Vector3(20.5, 0, -6.0), "attack": Vector3(5.6, 0, -8.5)},
	"west": {"spawn": Vector3(-20.5, 0, -6.0), "attack": Vector3(-5.6, 0, -8.5)},
}

var enemies: Node3D
var spawner: MultiplayerSpawner
var _waves: Node
var _rng := RandomNumberGenerator.new()
var _running := false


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


func start(night: int, players: int) -> void:
	if not multiplayer.is_server():
		return
	stop()
	_rng.randomize()
	_waves = load("res://scripts/wave_director.gd").new()
	add_child(_waves)
	_waves.load_waves()
	var n := clampi(night, 1, _waves.night_count())
	_waves.spawn_requested.connect(_spawn)
	_waves.wave_started.connect(func(w: int) -> void:
		GameState.s.night.wave = w
		GameState.host_event("wave", {"wave": w, "waves": GameState.s.night.waves}))
	_waves.night_cleared.connect(func(_n: int) -> void: _finish())
	GameState.s.night.waves = _waves.waves_for_night(n).size()
	GameState.touch()
	_running = true
	_waves.start_night(n, players, _rng.randi())


func stop() -> void:
	_running = false
	if _waves:
		_waves.queue_free()
		_waves = null
	if enemies:
		for e in enemies.get_children():
			e.queue_free()


func _spawn(type: String, lane: String) -> void:
	var l: Dictionary = LANES.get(lane, LANES["north"])
	var z := ZOMBIE_SCENE.instantiate()
	z.type = type
	z.store_pos = l.attack
	var side := Vector3(-l.spawn.z, 0, l.spawn.x).normalized()
	z.position = l.spawn + side * _rng.randf_range(-3.0, 3.0)
	z.killed.connect(_on_killed)
	z.hit_store.connect(_on_hit_store)
	enemies.add_child(z, true)


func _on_killed(type: String, by: int) -> void:
	var coins := StoreRules.night_kill(GameState.s, type)
	GameState.host_event("kill", {"type": type, "by": by, "coins": coins})
	if _waves:
		_waves.enemy_died()


func _on_hit_store(dmg: int) -> void:
	if not _running:
		return
	var fell := StoreRules.night_store_hit(GameState.s, dmg)
	GameState.touch()
	GameState.host_event("store_hit", {"hp": GameState.s.store_hp})
	if fell:
		GameState.host_event("store_fell", {})
		_finish()


func _finish() -> void:
	if not _running:
		return
	_running = false
	StoreRules.night_end(GameState.s)
	GameState.touch()
	GameState.host_event("dawn", GameState.s.night)
	get_tree().create_timer(0.5).timeout.connect(stop)
