extends Node
## Night wave director. Host only: it builds a deterministic spawn queue from data/waves.json
## and, while a night runs, asks for spawns when their time comes (signal spawn_requested).
## Whoever owns the world spawns the zombie at the named spawn point and calls enemy_died()
## when it dies, so the director knows when the night is cleared. Each spawn request counts
## as one alive enemy (call enemy_died() too if a requested spawn could not be made).
##
## The logic functions (waves_for_night, scaled_count, build_spawn_queue, is_night_cleared, tick)
## work without a scene tree, so tests can call them directly.

signal wave_started(n: int)
signal night_cleared(night: int)
signal spawn_requested(type: String, spawn_point: String)

const DEFAULT_PATH := "res://data/waves.json"
## Seconds from night start to the first spawn.
const FIRST_DELAY_SEC := 3.0
## Pause between the last spawn of one wave and the first spawn of the next.
const WAVE_GAP_SEC := 10.0
## Spawn times are jittered by +/- this fraction of interval_sec (deterministic per seed).
const JITTER := 0.2
## Player-count factors. 2 or more players use the base counts from the JSON.
const SOLO_FACTOR := 0.7

var nights: Array = []  # parsed "nights" array from the JSON

# Runtime state for a running night.
var night := 0
var running := false
var elapsed := 0.0
var alive := 0
var queue: Array[Dictionary] = []
var current_wave := 0


func load_waves(path: String = DEFAULT_PATH) -> void:
	nights = []
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("WaveDirector: cannot read %s" % path)
		return
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("nights")) != TYPE_ARRAY:
		push_error("WaveDirector: bad wave data in %s" % path)
		return
	nights = data["nights"]


## Waves of a night (1-based). Empty array for an unknown night.
func waves_for_night(n: int) -> Array:
	if nights.is_empty():
		load_waves()
	for entry in nights:
		if int(entry.get("night", 0)) == n:
			return entry.get("waves", [])
	return []


func night_count() -> int:
	if nights.is_empty():
		load_waves()
	return nights.size()


## Enemy count for this many players. 1 player = 0.7x, 2+ players = 1.0x. At least 1 when base > 0.
static func scaled_count(base: int, players: int) -> int:
	if base <= 0:
		return 0
	var factor := SOLO_FACTOR if players <= 1 else 1.0
	return maxi(1, roundi(base * factor))


## Every spawn of a night in time order: {type, spawn_point, delay, wave}.
## delay = seconds from night start. Same night/players/seed always gives the same queue.
func build_spawn_queue(n: int, players: int, rng_seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var t := FIRST_DELAY_SEC
	var wave_no := 0
	for wave in waves_for_night(n):
		wave_no += 1
		var types: Dictionary = wave.get("types", {})
		if types.is_empty():
			types = {"walker": int(wave.get("count", 1))}
		var boss_wave := bool(wave.get("boss", false))
		var points: Array = wave.get("spawn_points", ["north"])
		if points.is_empty():
			points = ["north"]
		var interval := float(wave.get("interval_sec", 1.5))
		var bosses: Array[String] = []
		var mobs: Array[String] = []
		for type_name in types:
			var base := int(types[type_name])
			if type_name.begins_with("boss"):
				for i in base:  # the boss is never scaled
					bosses.append(type_name)
				continue
			for i in scaled_count(base, players):
				mobs.append(type_name)
		_shuffle(mobs, rng)
		if boss_wave and bosses.is_empty():
			bosses.append("boss")
		var order: Array[String] = bosses + mobs
		for i in order.size():
			if i > 0:
				t += interval * (1.0 + rng.randf_range(-JITTER, JITTER))
			var point: String = points[rng.randi_range(0, points.size() - 1)]
			out.append({"type": order[i], "spawn_point": point, "delay": t, "wave": wave_no})
		t += WAVE_GAP_SEC
	return out


static func is_night_cleared(alive_count: int, queue_left: int) -> bool:
	return alive_count <= 0 and queue_left <= 0


# --- Runtime (host) ---------------------------------------------------------------

func start_night(n: int, players: int, rng_seed: int) -> void:
	night = n
	queue = build_spawn_queue(n, players, rng_seed)
	elapsed = 0.0
	alive = 0
	current_wave = 0
	running = not queue.is_empty()


func stop() -> void:
	running = false
	queue.clear()


## Advance the night clock. Emits wave_started / spawn_requested for each due entry
## and returns those entries. Emits night_cleared when nothing is left.
func tick(delta: float) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	if not running:
		return due
	elapsed += delta
	while not queue.is_empty() and float(queue[0]["delay"]) <= elapsed:
		var e: Dictionary = queue.pop_front()
		if int(e["wave"]) != current_wave:
			current_wave = int(e["wave"])
			wave_started.emit(current_wave)
		due.append(e)
		alive += 1
		spawn_requested.emit(e["type"], e["spawn_point"])
	_check_cleared()
	return due


## Call when a zombie died (or was removed).
func enemy_died() -> void:
	alive = maxi(alive - 1, 0)
	_check_cleared()


func _process(delta: float) -> void:
	if running and multiplayer.is_server():
		tick(delta)


func _check_cleared() -> void:
	if running and is_night_cleared(alive, queue.size()):
		running = false
		night_cleared.emit(night)


static func _shuffle(arr: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
