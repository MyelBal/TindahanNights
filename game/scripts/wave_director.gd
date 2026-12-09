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
const WAVE_GAP_SEC := 6.0
## A night is 4 to 10 waves (CampaignRules.WAVE_PLAN; WAVES, the most, only on Sitan's night): the night's creatures
## spread so each wave is bigger than the last, and the roster grows as the night goes on (UNLOCK: the first wave of a
## ten-wave night each kind may appear in; unlock_wave for a shorter one); the bosses close the last wave.
const WAVES := 10
const UNLOCK := {"walker": 1, "duwende": 2, "runner": 3, "flyer": 5, "brute": 6, "santelmo": 7, "sigbin": 8, "nuno": 4, "bungisngis": 6, "batibat": 7, "balbal": 8}
## The newer creatures join the nights as they go on (count by night): duwende swarms from night 2,
## santelmo fire spirits from night 3, armored sigbin from night 4.
static func newcomers(n: int) -> Dictionary:
	var out := {}
	if n >= 2:
		out["duwende"] = 6 + 3 * n
	if n >= 3:
		out["santelmo"] = 2 + n
	if n >= 4:
		out["sigbin"] = 1 + n / 2
	if n >= 2:
		out["nuno"] = 1 + n / 3
	if n >= 3:
		out["bungisngis"] = 1 + n / 3
	if n >= 9:
		out["batibat"] = mini(3, 1 + (n - 9) / 5)
	if n >= 12:
		out["balbal"] = mini(5, 2 + (n - 12) / 4)
	return out
## Calling the next wave early pays this much per second skipped.
const CALL_BONUS_PER_SEC := 2.0
## A ten-wave night's fight lasts NIGHT_SEC on the clock (it counts down on the HUD), each wave fewer takes
## LESS_SEC off it. The waves start wave_slot apart; at 0 the sun rises: whatever is left burns away and the night
## ends. Cleared sooner, it ends sooner.
const NIGHT_SEC := 240.0
const LESS_SEC := 15.0
## Each wave fewer also takes this share off the night's creatures, so a short night is not the same crowd at once.
## Those left pay more (pay), so the night is worth the same pesos.
const LESS_CREATURES := 0.05
## The next wave can be called only once the current one is all out, and not again for CALL_COOLDOWN.
const CALL_COOLDOWN := 12.0
## Hard mode: every night's creatures are tougher than the last, and every wave within a night too.
const NIGHT_HP_STEP := 0.1
const WAVE_HP_STEP := 0.06
## Spawn times are jittered by +/- this fraction of interval_sec (deterministic per seed).
const JITTER := 0.2
## Player-count factors. 2 or more players use the base counts from the JSON.
const SOLO_FACTOR := 0.85  # harder default (was 0.7)

## This town's creatures for the barangay's (TownRules.roster), set by NightDirector; empty = the barangay's.
var roster: Dictionary = {}
var nights: Array = []  # parsed "nights" array from the JSON

# Runtime state for a running night.
var night := 0
## Bosses tonight's last wave must bring (CampaignRules.night_bosses: an act's boss night, the siege);
## set before the night is built.
var must_bosses: Array = []
## The town's December calendar is running (CampaignRules.act before AFTER): its acts decide the bosses, so a
## night brings only `must_bosses` and none of the authored or endless ones. Before this, the Kapre Lord came on
## night 2, the Aswang Matriarch and the Tikbalang King on night 3 and a boss every night after, so the acts'
## boss nights (6, 15, 23) were nothing new. After the finale the endless nights rotate bosses again.
var calendar := false
## Tonight's waves (NightDirector: CampaignRules.wave_count); 0 = what the calendar gives that night.
var wave_total := 0
var running := false
## The finale with a final boss: the clock never brings sunrise; only clearing the night (then him) ends it.
var no_sunrise := false
var elapsed := 0.0
var alive := 0
var queue: Array[Dictionary] = []
var current_wave := 0
var _last_call := -999.0   # elapsed time of the last early call (CALL_COOLDOWN)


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


## Waves of a night (1-based). Nights past the authored ones are generated by `endless_night`.
## Empty array for night 0 or below.
func waves_for_night(n: int) -> Array:
	if nights.is_empty():
		load_waves()
	var base := []
	for entry in nights:
		if int(entry.get("night", 0)) == n:
			base = entry.get("waves", [])
	if base.is_empty() and n > nights.size() and not nights.is_empty():
		base = endless_night(nights[nights.size() - 1].get("waves", []), n - nights.size())
	if base.is_empty():
		return []
	# The authored waves say what comes; spread_waves paces it; the night decides from where (LaneMap: 2 to 10).
	var total := total_for(n)
	var out := spread_waves(base, newcomers(n), total)
	swap_roster(out, roster)
	if calendar:
		keep_bosses(out, must_bosses)
	add_bosses(out, must_bosses)
	var lanes := LaneMap.lanes_for_night(n)
	var crowd := cap_crowd(out, int(CAP_PER_LANE * lanes.size() * amount(total)))
	for w in out:
		w.spawn_points = lanes
		w["crowd"] = crowd
	return out


## How many waves night `n` has.
func total_for(n: int) -> int:
	return clampi(wave_total if wave_total > 0 else CampaignRules.waves_of(n), 2, WAVES)


## How long a night of `waves` waves lasts (s).
static func night_sec(waves: int) -> float:
	return NIGHT_SEC - LESS_SEC * float(WAVES - waves)


## Seconds between two waves' starts: a breather early in the month, quicker and quicker towards Sitan.
static func wave_slot(waves: int) -> float:
	return night_sec(waves) * 0.72 / float(maxi(1, waves))


## The share of a ten-wave night's creatures a night of `waves` waves brings.
static func amount(waves: int) -> float:
	return 1.0 - LESS_CREATURES * float(WAVES - waves)


## What each of them pays, times its bounty (never a boss).
static func pay(waves: int) -> float:
	return 1.0 / amount(waves)


## A boss's wave toughness: always a ten-wave night's last wave, so a shorter night never softens its boss. `_k`: the
## wave it comes with (the siege's bosses follow theirs).
static func boss_mult(_k: int) -> float:
	return wave_mult(WAVES)


## The first wave creature `type` may come in, in a night of `waves` waves. Wave 1 is always walkers alone.
static func unlock_wave(type: String, waves: int) -> int:
	var u := int(UNLOCK.get(type, 8))
	return 1 if u <= 1 else clampi(1 + roundi(float((u - 1) * (waves - 1)) / float(WAVES - 1)), 2, waves)


## Swap each creature kind for the town's own (TownRules.ROSTER: {barangay kind: town kind}, bosses too, so
## the endless nights' rotating bosses are the town's); kinds that map to the same one add up; unmapped kinds
## stay. Counts are kept.
static func swap_roster(waves: Array, roster: Dictionary) -> void:
	if roster.is_empty():
		return
	for w in waves:
		var out := {}
		for t in w.types:
			var to := str(roster.get(t, t))
			out[to] = int(out.get(to, 0)) + int(w.types[t])
		w.types = out


## Make sure the last wave brings one of each boss in `bosses` (the ones it already has count).
static func add_bosses(waves: Array, bosses: Array) -> void:
	if waves.is_empty() or bosses.is_empty():
		return
	var last: Dictionary = waves[waves.size() - 1]
	for b in bosses:
		if not str(b).begins_with("boss"):
			continue   # only bosses (fail closed on a bad name)
		if int(last.types.get(b, 0)) < 1:
			last.types[b] = 1
			last.count = int(last.count) + 1
	last["boss"] = true


## Take every boss out of `waves` (in place) except the kinds in `allowed`; a wave left with no boss is no
## longer a boss wave (build_spawn_queue would otherwise bring a default one).
static func keep_bosses(waves: Array, allowed: Array) -> void:
	for w in waves:
		var gone := false
		for t in (w.types as Dictionary).keys():
			if str(t).begins_with("boss") and not allowed.has(t):
				w.count = int(w.count) - int(w.types[t])
				w.types.erase(t)
				gone = true
		if gone and not (w.types as Dictionary).keys().any(func(t): return str(t).begins_with("boss")):
			w.erase("boss")
		if (w.types as Dictionary).is_empty():
			w.types["walker"] = 2   # never an empty wave
			w.count = 2


## Late nights stay readable and the frame rate holds: at most this many creatures (bosses aside) per
## open lane in a night. A night past it gets fewer, tougher creatures instead (cap_crowd, crowd_mult).
const CAP_PER_LANE := 30
## Creature damage grows this much per night after the first (on top of the cap's share).
const NIGHT_DMG_STEP := 0.02


## Cut the non-boss creatures of `waves` (in place) so they total at most `cap`, every kind keeping at
## least one where it appeared. Returns how many creatures each one left stands for (1.0 when under
## the cap): their HP is multiplied by it, so the night's total HP, the work the towers have to do,
## stays the same.
static func cap_crowd(waves: Array, cap: int) -> float:
	var before := 0
	for w in waves:
		for t in w.types:
			if not str(t).begins_with("boss"):
				before += int(w.types[t])
	if cap <= 0 or before <= cap:
		return 1.0
	var f := float(cap) / float(before)
	var after := 0
	for w in waves:
		var c := 0
		for t in w.types:
			if not str(t).begins_with("boss"):
				w.types[t] = maxi(1, int(round(int(w.types[t]) * f)))
				after += int(w.types[t])
			c += int(w.types[t])
		w.count = c
	return float(before) / float(maxi(1, after))


## How many creatures each one of night `n` stands for (cap_crowd; 1.0 under the cap).
func crowd_mult(n: int) -> float:
	var ws := waves_for_night(n)
	return float(ws[0].get("crowd", 1.0)) if not ws.is_empty() else 1.0


## Creature damage multiplier for night `n` whose creatures each stand for `crowd`: grows a little every
## night, and a capped night's fewer creatures hit harder (half the cut, so a leak hurts but is not lethal).
static func dmg_mult(n: int, crowd := 1.0) -> float:
	return (1.0 + NIGHT_DMG_STEP * maxi(0, n - 1)) * (1.0 + 0.5 * maxf(0.0, crowd - 1.0))


## Spread a night's creatures (the authored or endless waves) over `total` waves: each kind from its unlock_wave
## on, more in every later wave (weights 1, 2, 3...), so wave 1 is a few aswang and the last is the biggest and
## strangest mix; bosses (and a horde) close the last wave; spawns come faster late on.
static func spread_waves(base: Array, extra := {}, total := WAVES) -> Array:
	var totals := extra.duplicate()
	var bosses := {}
	var iv := 0.0
	var horde := false
	for w in base:
		iv += float(w.get("interval_sec", 1.5))
		horde = horde or bool(w.get("horde", false))
		for t in w.get("types", {}):
			var c := int(w.types[t])
			if str(t).begins_with("boss"):
				bosses[t] = int(bosses.get(t, 0)) + c
			elif c > 0:
				totals[t] = int(totals.get(t, 0)) + c
	iv /= maxf(1.0, base.size())
	var waves := []
	for k in total:
		waves.append({"types": {}, "count": 0})
	for t in totals:
		var first := unlock_wave(str(t), total) - 1
		var weight_sum := 0
		for k in range(first, total):
			weight_sum += k + 1
		var all := maxi(1, roundi(float(totals[t]) * amount(total)))
		var left := all
		for k in range(total - 1, first - 1, -1):   # largest share last, rounding leftovers into early waves
			var share := int(round(float(all) * float(k + 1) / float(weight_sum)))
			if k == first:
				share = left
			share = clampi(share, 0, left)
			left -= share
			if share > 0:
				waves[k].types[t] = share
	for k in total:
		var w: Dictionary = waves[k]
		if (w.types as Dictionary).is_empty():
			w.types["walker"] = 2   # never an empty wave
		w["interval_sec"] = maxf(0.45, iv * lerpf(1.15, 0.7, float(k) / float(maxi(1, total - 1))))
	var last: Dictionary = waves[total - 1]
	for b in bosses:
		last.types[b] = int(bosses[b])
	if not bosses.is_empty():
		last["boss"] = true
	if horde:
		last["horde"] = true
	for w in waves:
		var c := 0
		for t in w.types:
			c += int(w.types[t])
		w.count = c
	return waves


const BOSS_ROTATION := ["boss_kapre", "boss_aswang", "boss"]


## Nights past the authored ones (`extra` = 1 for the first). The last authored night grows 20% per
## extra night with more brutes, waves come faster, and the final wave brings a boss (rotating Kapre Lord,
## Aswang Matriarch, Tikbalang King); from extra night 3 on it brings two.
static func endless_night(last: Array, extra: int) -> Array:
	var out := []
	var grow := 1.0 + 0.2 * extra
	for w in last:
		var types: Dictionary = {}
		for t in w.get("types", {}):
			if str(t).begins_with("boss"):
				continue
			types[t] = int(round(int(w.types[t]) * grow))
		types["brute"] = int(types.get("brute", 0)) + extra
		types["flyer"] = int(types.get("flyer", 0)) + extra
		var count := 0
		for t in types:
			count += int(types[t])
		out.append({
			"count": count, "types": types,
			"interval_sec": maxf(0.5, float(w.get("interval_sec", 1.2)) * pow(0.93, extra)),
			"spawn_points": LaneMap.lanes_for_night(99),
		})
	var final: Dictionary = out[out.size() - 1]
	final["boss"] = true
	# Every third extra night the last wave is a HORDE: half again as many creatures around the bosses.
	if extra % 3 == 0:
		final["horde"] = true
		for t in final.types:
			final.types[t] = int(round(int(final.types[t]) * 1.5))
		var c := 0
		for t in final.types:
			c += int(final.types[t])
		final.count = c
	var bosses := 1 if extra < 3 else 2
	for i in bosses:
		var b: String = BOSS_ROTATION[(extra - 1 + i) % BOSS_ROTATION.size()]
		final.types[b] = int(final.types.get(b, 0)) + 1
		final.count = int(final.count) + 1
	return out


## Creature HP multiplier for a night (hard mode): +10% per night after the first, and +12% more per
## night past the authored ones.
static func hp_mult(n: int, authored: int) -> float:
	return 1.0 + NIGHT_HP_STEP * maxi(0, n - 1) + 0.12 * maxi(0, n - authored)


## Share of creature damage the store takes: the first nights are gentler, so a new player who has not
## learned towers yet does not lose the store (night 1 half, night 2 three quarters, full after).
static func store_dmg_mult(n: int) -> float:
	if n <= 1:
		return 0.5
	if n == 2:
		return 0.75
	return 1.0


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
	var wave_no := 0
	var slot := wave_slot(total_for(n))
	for wave in waves_for_night(n):
		wave_no += 1
		var t := FIRST_DELAY_SEC + (wave_no - 1) * slot
		var types: Dictionary = wave.get("types", {})
		if types.is_empty():
			types = {"walker": int(wave.get("count", 1))}
		var boss_wave := bool(wave.get("boss", false))
		var points: Array = wave.get("spawn_points", LaneMap.lanes_for_night(n))
		if points.is_empty():
			points = LaneMap.lanes_for_night(n)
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
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["delay"]) < float(b["delay"]))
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
	_last_call = -999.0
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
		if int(e["wave"]) > current_wave:   # only forward (a called wave overlaps the one before)
			current_wave = int(e["wave"])
			wave_started.emit(current_wave)
		due.append(e)
		alive += 1
		spawn_requested.emit(e["type"], e["spawn_point"])
	if time_left() <= 0.0 and not no_sunrise:   # sunrise
		running = false
		night_cleared.emit(night)
		return due
	_check_cleared()
	return due


## Seconds until sunrise.
func time_left() -> float:
	return maxf(0.0, night_sec(total_for(night)) + FIRST_DELAY_SEC - elapsed)


## Creature HP multiplier for wave `k` of a night (hard mode: later waves are tougher).
static func wave_mult(k: int) -> float:
	return 1.0 + WAVE_HP_STEP * maxi(0, k - 1)


## Seconds until the next wave starts (the earliest spawn of a later wave); -1 when the current wave is
## the last one.
## Pesos for calling the next wave `sec` seconds early. NightDirector pays it; the button shows it.
static func call_bonus(sec: float) -> int:
	return int(round(maxf(0.0, sec) * CALL_BONUS_PER_SEC))


func next_wave_in() -> float:
	for e in queue:   # sorted by delay
		if int(e["wave"]) > current_wave:
			return maxf(0.0, float(e["delay"]) - elapsed)
	return -1.0


## Is there a wave after the current one still to come?
func has_next() -> bool:
	for e in queue:
		if int(e["wave"]) > current_wave:
			return true
	return false


## Bring the next wave forward to now (its spawns keep their spacing). Returns the seconds skipped (the
## bonus is paid on them), 0 when there is no next wave.
func call_next() -> float:
	if not running or not can_call():
		return 0.0
	var idx := -1
	for i in queue.size():
		if int(queue[i]["wave"]) > current_wave:
			idx = i
			break
	if idx < 0:
		return 0.0
	var shift := float(queue[idx]["delay"]) - elapsed
	if shift <= 0.0:
		return 0.0
	for i in range(idx, queue.size()):
		queue[i]["delay"] = float(queue[i]["delay"]) - shift
	queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["delay"]) < float(b["delay"]))
	_last_call = elapsed
	return shift


## Can the next wave be called now? Only once every creature of the current wave is out, and not within
## CALL_COOLDOWN of the last call (so the night cannot be rushed to its last wave).
## The command center's Clear (DevPanel): what is still to come of the waves already out is dropped and the
## call cooldown is off, so the next wave can be called at once.
func dev_drop_called() -> void:
	var later: Array[Dictionary] = []
	for e in queue:
		if int(e["wave"]) > current_wave:
			later.append(e)
	queue = later
	_last_call = -999.0
	_check_cleared()


func can_call() -> bool:
	if elapsed - _last_call < CALL_COOLDOWN or current_wave <= 0:
		return false
	for e in queue:
		if int(e["wave"]) <= current_wave:
			return false
	return has_next()


## Call when a zombie died (or was removed).
func enemy_died() -> void:
	alive = maxi(alive - 1, 0)
	_check_cleared()


func _process(delta: float) -> void:
	if running and multiplayer.is_server():
		tick(delta * pace(get_tree().root.get_node_or_null("GameState")))


## The night's pace: 2 while the players have 2x speed on (the waves, the night clock and the creatures run
## twice as fast; towers, players and bullets keep their speed), else 1.
static func pace(gs: Node) -> float:
	if gs == null:
		return 1.0
	var s: Dictionary = gs.s
	var n: Dictionary = s.get("night", {})
	return 2.0 if s.get("phase", "") == "night" and int(n.get("speed", 1)) == 2 and int(n.get("prep", 0)) <= 0 else 1.0


## Every creature of the waves sent so far has appeared and died.
func wave_down() -> bool:
	if current_wave <= 0 or alive > 0:
		return false
	return not queue.any(func(e: Dictionary) -> bool: return int(e["wave"]) <= current_wave)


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
