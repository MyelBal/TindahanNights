extends "res://scripts/wave_director.gd"
## The Endless Siege's wave director: the same host-side machinery as a night (spawn requests, the call-next-wave
## button, the pace), but the waves are made as it goes (SiegeRules.wave) and there is no sunrise and no "cleared":
## only the store falling ends it. Two waves are always queued ahead, so the queue is never empty.

var _made := 0                 # waves put in the queue so far
var _next_at := 0.0            # when the next made wave starts (seconds on the night clock)
var _seed_rng := RandomNumberGenerator.new()


## The build phase's preview and the night's wave count: the first three waves.
func waves_for_night(_n: int) -> Array:
	return [SiegeRules.wave(1), SiegeRules.wave(2), SiegeRules.wave(3)]


func start_night(n: int, _players: int, rng_seed: int) -> void:
	night = n
	queue = []
	elapsed = 0.0
	alive = 0
	current_wave = 0
	_last_call = -999.0
	_made = 0
	_next_at = FIRST_DELAY_SEC
	_seed_rng.seed = rng_seed
	_make_wave()
	_make_wave()
	running = true


## Creatures first, as the parent does: top the queue up to two waves ahead; hold the clock while 60 are out.
func tick(delta: float) -> Array[Dictionary]:
	if not running:
		return []
	while _made < current_wave + 2:
		_make_wave()
	if alive >= SiegeRules.MAX_ALIVE:
		return []   # the wave clock waits for the towers to thin them (a phone cannot draw more)
	return super.tick(delta)


## Calling the next wave early pulls the waves not made yet forward by the same time.
func call_next() -> float:
	var got := super.call_next()
	_next_at -= got
	return got


## There is no sunrise.
func time_left() -> float:
	return 3600.0


## The queue is never empty, and "cleared" is not how a siege ends.
func _check_cleared() -> void:
	pass


## Creature HP multiplier for wave `k`.
static func wave_mult(k: int) -> float:
	return SiegeRules.hp_mult(k)


static func boss_mult(k: int) -> float:
	return SiegeRules.hp_mult(k)


func _make_wave() -> void:
	_made += 1
	var k := _made
	var w := SiegeRules.wave(k)
	var players := _players_now()
	var bosses: Array[String] = []
	var mobs: Array[String] = []
	for t in w.types:
		var base := int(w.types[t])
		if str(t).begins_with("boss"):
			for i in base:
				bosses.append(str(t))
		else:
			for i in scaled_count(base, players):
				mobs.append(str(t))
	_shuffle(mobs, _seed_rng)
	var order: Array[String] = bosses + mobs
	var points: Array = w.spawn_points
	var t := _next_at
	for i in order.size():
		if i > 0:
			t += float(w.interval_sec) * (1.0 + _seed_rng.randf_range(-JITTER, JITTER))
		queue.append({"type": order[i], "spawn_point": points[_seed_rng.randi_range(0, points.size() - 1)], "delay": t, "wave": k})
	queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["delay"]) < float(b["delay"]))
	_next_at += SiegeRules.gap(k)


## Players in the game now (the host's peers), 2 when there is no game to ask (a test).
func _players_now() -> int:
	if not is_inside_tree():
		return 2
	var gs := get_tree().root.get_node_or_null("GameState")
	return maxi(1, (gs.s.get("peers", []) as Array).size()) if gs else 2
