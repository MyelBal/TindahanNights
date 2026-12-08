class_name SiegeRules
extends RefCounted
## Endless Siege, the arcade mode: no store day, no mornings, waves until the store falls, one score. Pure rules; the
## state (`s.mode == "siege"`) is a fresh game in memory that the campaign's save never sees (see GameState.begin_siege).
## Where it differs from a night: SiegeDirector makes the waves, NightDirector's _finish ends it at the dawn phase, and
## SiegeOver is drawn there in place of the dawn screen.

const MODE := "siege"
const PREP_SEC := 30.0
const MONEY := 900
const MAX_ALIVE := 60
const MAX_WAVE_SIZE := 34
const DIRECTOR := "res://scripts/night/siege_director.gd"
const NIGHT_DIRECTOR := "res://scripts/wave_director.gd"
## Each wave's creature kinds, in the order they join: [kind, first wave, weight in a wave's share]. A kind the
## game does not know (Zombie.STATS) is skipped, so a creature added later joins with one line here.
const KINDS := [
	["walker", 1, 5], ["runner", 2, 3], ["duwende", 3, 3], ["flyer", 4, 2], ["brute", 5, 2], ["santelmo", 7, 2], ["sigbin", 8, 2],
]
## A boss wave (every 5th) brings these in turn; from wave 20 it brings two.
const BOSSES := ["boss_kapre", "boss_aswang", "boss"]
## Creature HP grows 7% a wave.
const HP_STEP := 1.07
## Set by tests: where the best scores are kept instead of arcade.cfg.
static var path_override := ""
static var _known: Dictionary = {}


## Is this state the Endless Siege? Fails closed: a missing, mistyped or odd-cased mode reads as the campaign.
static func on(s: Dictionary) -> bool:
	var m: Variant = s.get("mode", "")
	return m is String and m == MODE


## The script that makes this game's waves.
static func director(s: Dictionary) -> String:
	return DIRECTOR if on(s) else NIGHT_DIRECTOR


## A siege game: day 2 (elites and the store's softer second-night damage), ₱900, the pistol and SMG, five towers.
static func new_game(difficulty := "") -> Dictionary:
	var s := StoreRules.new_game()
	s["mode"] = MODE
	s.day = 2
	s.money = 5000   # enough to buy the three towers' unlocks below, then set to what a siege starts with
	for t in ["cannon", "salt", "bomb"]:
		TowerRules.unlock(s, t)
	s["loadout"] = TowerRules.ORDER.duplicate()   # turret, wizard, cannon, salt, bomb: the hotbar fills itself
	s.money = MONEY
	s.guns["smg"] = {"level": 1}
	if difficulty != "":
		DifficultyRules.set_level(s, difficulty)   # an unknown level is refused and stays normal
	return s


static func _exists(kind: String) -> bool:
	if _known.is_empty():
		for k in (load("res://scripts/zombie.gd") as GDScript).get_script_constant_map()["STATS"]:
			_known[k] = true
	return _known.has(kind)


## Creatures in wave `k` (bosses aside).
static func size_of(k: int) -> int:
	return mini(MAX_WAVE_SIZE, 6 + int(2.2 * k))


## Wave `k`: {"types", "count", "interval_sec", "spawn_points", "crowd", "boss"?}.
static func wave(k: int) -> Dictionary:
	k = maxi(1, k)
	var kinds: Array = KINDS.filter(func(e: Array) -> bool: return int(e[1]) <= k and _exists(str(e[0])))
	var total := size_of(k)
	var weight := 0
	for e in kinds:
		weight += int(e[2])
	var types := {}
	var given := 0
	for e in kinds:
		var share := maxi(1, total * int(e[2]) / maxi(1, weight))
		types[str(e[0])] = share
		given += share
	types["walker"] = int(types.get("walker", 0)) + maxi(0, total - given)   # the remainder goes to the walkers
	while given > total:   # a share rounded up too far: trim the biggest, never below 1
		var big := ""
		for t in types:
			if big == "" or int(types[t]) > int(types[big]):
				big = str(t)
		if int(types[big]) <= 1:
			break
		types[big] = int(types[big]) - 1
		given -= 1
	var count := 0
	for t in types:
		count += int(types[t])
	var out := {"types": types, "count": count, "crowd": 1.0, "interval_sec": maxf(0.4, 1.2 - 0.05 * k),
		"spawn_points": LaneMap.lanes_for_night(1 + k / 3)}
	if k % 5 == 0:
		var first := (k / 5 - 1) % BOSSES.size()
		for i in (2 if k >= 20 else 1):
			var b: String = BOSSES[(first + i) % BOSSES.size()]
			if _exists(b):
				types[b] = int(types.get(b, 0)) + 1
				out.count = int(out.count) + 1
				out["boss"] = true
	return out


## Seconds from one wave's start to the next's.
static func gap(k: int) -> float:
	return maxf(14.0, 22.0 - 0.4 * k)


## The wave's creature HP multiplier.
static func hp_mult(k: int) -> float:
	return pow(HP_STEP, maxi(0, k - 1))


## The run's score: kills' bounty x 10 and 100 a wave. From s.night, so nothing new is synced.
static func score(s: Dictionary) -> int:
	var n: Variant = s.get("night", {})
	if not (n is Dictionary):
		return 0
	return int((n as Dictionary).get("bounty", 0)) * 10 + int((n as Dictionary).get("wave", 0)) * 100


static func _cfg_path() -> String:
	if path_override != "":
		return path_override
	return "user://arcade_test.cfg" if OS.get_cmdline_user_args().has("--testsave") else "user://arcade.cfg"


static func _level(difficulty: String) -> String:
	return difficulty if DifficultyRules.LEVELS.has(difficulty) else "normal"


## The best score on this machine for a difficulty (0 when none).
static func best(difficulty: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(_cfg_path()) != OK:
		return 0
	return maxi(0, int(cfg.get_value("siege", _level(difficulty), 0)))


## Keep `points` when it beats the best: true for a new best. Each player keeps their own.
static func submit(difficulty: String, points: int) -> bool:
	if points <= best(difficulty):
		return false
	var cfg := ConfigFile.new()
	cfg.load(_cfg_path())   # a missing file is a fresh one
	cfg.set_value("siege", _level(difficulty), points)
	return cfg.save(_cfg_path()) == OK
