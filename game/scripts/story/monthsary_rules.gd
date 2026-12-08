class_name MonthsaryRules
extends RefCounted
## The ninth of the month: when the celebration is due and what it leaves behind. Pure rules, no nodes.
## The host decides (GameState.s.monthsary_seen), a device remembers only that it has seen the scene
## (so the title can offer a replay).

const SEEN_SECTION := "story"
const SEEN_KEY := "monthsary_seen"
const LANTERN := "lantern"
const HEART_COUNT := 9
## The game's own ninth night is the barangay's night 9 (December 9 in the game's calendar).
const GAME_NIGHT := 9
const KEY_GAME := "game"
const CLEFT_SPREAD := 0.022

static var _heart_cache: Array = []


static func is_ninth(date: Dictionary) -> bool:
	return int(date.get("day", 0)) == 9


## The system date; the test flag --monthsary pretends it is the ninth.
static func today() -> Dictionary:
	var d := Time.get_date_dict_from_system()
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if str(a).begins_with("--monthsary"):
			d["day"] = 9
	return d


## True when a test flag forces the scene to play itself from the title (--monthsary=play).
static func autoplay_flag() -> bool:
	return (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--monthsary=play")


## The celebration key this moment belongs to, or "" (a real ninth wins over the game's own).
static func key_for(s: Dictionary, date: Dictionary) -> String:
	if is_ninth(date):
		return "%04d-%02d" % [int(date.get("year", 0)), int(date.get("month", 0))]
	if TownRules.id(s) == "barangay" and TownRules.night(s) == GAME_NIGHT and str(s.get("phase", "")) != "menu":
		return KEY_GAME
	return ""


static func _seen(s: Dictionary) -> Array:
	var v: Variant = s.get("monthsary_seen", [])
	return v if v is Array else []


## The keys to mark right now ([] = nothing due). Alone: once per month. Together: once more, even if one
## of them already saw it alone ("2026-12+" is the shared one).
static func due(s: Dictionary, date: Dictionary, together: bool) -> Array:
	var key := key_for(s, date)
	if key == "":
		return []
	var seen := _seen(s)
	var shared := key + "+"
	if together:
		return [] if seen.has(shared) else [key, shared]
	return [] if seen.has(key) or seen.has(shared) else [key]


static func is_together(s: Dictionary) -> bool:
	var peers: Variant = s.get("peers", [1])
	return peers is Array and (peers as Array).size() > 1


## Host: marks the keys and hangs the lantern. False when nothing was new (a second call changes nothing).
static func celebrate(s: Dictionary, keys: Array) -> bool:
	if not s.has("monthsary_seen") or not s.monthsary_seen is Array:
		s.monthsary_seen = []
	var fresh := false
	for k in keys:
		if not s.monthsary_seen.has(str(k)):
			s.monthsary_seen.append(str(k))
			fresh = true
	if not fresh:
		return false
	NeighbourRules.add_keepsake(s, LANTERN)
	return true


## The i-th of 9 lantern places on a unit heart (x right, y up, both within 1.1 of the middle). The points are
## equally far apart along the outline, so the nine lanterns read as a heart: i = 0 is the bottom tip, then
## the pairs climb both sides (1 left, 2 right, 3 left, ...), which is also the order they leave the hands.
static func heart_point(i: int) -> Vector2:
	var table := _heart_table()
	var k := (clampi(i, 0, HEART_COUNT - 1) + 1) / 2
	var sign_ := 1.0 if i % 2 == 1 else -1.0
	var frac := sign_ * float(k) / float(HEART_COUNT)
	if k == 4:   # the pair either side of the cleft: nudged apart, the notch makes their chord short
		frac -= sign_ * CLEFT_SPREAD
	return _along(table, frac)


## The heart curve sampled around from the bottom tip, with the distance walked at each sample.
static func _heart_table() -> Array:
	if not _heart_cache.is_empty():
		return _heart_cache
	var n := 720
	var total := 0.0
	var prev := _curve(PI)
	_heart_cache.append([0.0, prev])
	for j in range(1, n + 1):
		var p := _curve(PI + TAU * float(j) / float(n))
		total += p.distance_to(prev)
		_heart_cache.append([total, p])
		prev = p
	return _heart_cache


static func _curve(t: float) -> Vector2:
	var x := 16.0 * pow(sin(t), 3.0)
	var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
	return Vector2(x, y) / 17.0


## The point `frac` of the way round the outline from the tip (negative: the other way round).
static func _along(table: Array, frac: float) -> Vector2:
	var total: float = table[table.size() - 1][0]
	var want := fposmod(frac, 1.0) * total
	for j in range(1, table.size()):
		if float(table[j][0]) >= want:
			var a: Array = table[j - 1]
			var b: Array = table[j]
			var span := float(b[0]) - float(a[0])
			var w := 0.0 if span <= 0.0 else (want - float(a[0])) / span
			return (a[1] as Vector2).lerp(b[1], w)
	return table[0][1]


## The settings autoload, looked up at run time (a static script cannot name it, and tests run without one).
static func _game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Game") if tree != null else null


static func seen_here() -> bool:
	var g := _game()
	if g == null:
		return false
	var cfg := ConfigFile.new()
	if cfg.load(str(g.call("_path"))) != OK:
		return false
	return bool(cfg.get_value(SEEN_SECTION, SEEN_KEY, false))


static func mark_seen_here() -> void:
	var g := _game()
	if g != null:
		g.call("_save", SEEN_SECTION, SEEN_KEY, true)
