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
const HILL_LIST := "monthsary_seen"
## Months in which the capsule memory has played in this save (same keys as HILL_LIST).
const CAPSULE_LIST := "monthsary_capsule"
## The places (see heart_point) in the order the lanterns leave the hands: the tip, mirrored pairs climbing,
## the dip, and last the ninth to the middle.
const RELEASE_PLACES := [4, 3, 5, 2, 6, 1, 7, 0, 8]
## Samples along one half of the heart: fine enough that the drawn ribbon has no visible corners.
const HALF_STEPS := 96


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
		return _month_key(date)
	if TownRules.id(s) == "barangay" and TownRules.night(s) == GAME_NIGHT and str(s.get("phase", "")) != "menu":
		return KEY_GAME
	return ""


static func _month_key(date: Dictionary) -> String:
	return "%04d-%02d" % [int(date.get("year", 0)), int(date.get("month", 0))]


static func _list(s: Dictionary, name: String) -> Array:
	var v: Variant = s.get(name, [])
	return v if v is Array else []


## The hill scene: the keys to mark right now ([] = nothing due).
static func due(s: Dictionary, date: Dictionary, together: bool) -> Array:
	return _due_in(_list(s, HILL_LIST), key_for(s, date), together)


## True when this save has had the hill scene at least once.
static func hill_seen(s: Dictionary) -> bool:
	return not _list(s, HILL_LIST).is_empty()


## The capsule memory (the gift itself): only on a real ninth, only when the host's capsule holds something.
static func capsule_due(s: Dictionary, date: Dictionary, together: bool, has_capsule: bool) -> Array:
	if not has_capsule or not is_ninth(date):
		return []
	return _due_in(_list(s, CAPSULE_LIST), _month_key(date), together)


## Alone: once per month. Together: once more, even if one of them already saw it alone ("2026-12+" is the
## shared one).
static func _due_in(seen: Array, key: String, together: bool) -> Array:
	if key == "":
		return []
	var shared := key + "+"
	if together:
		return [] if seen.has(shared) else [key, shared]
	return [] if seen.has(key) or seen.has(shared) else [key]


static func is_together(s: Dictionary) -> bool:
	var peers: Variant = s.get("peers", [1])
	return peers is Array and (peers as Array).size() > 1


## Host: marks the keys and hangs the lantern. False when nothing was new (a second call changes nothing).
static func celebrate(s: Dictionary, keys: Array) -> bool:
	if not _mark(s, HILL_LIST, keys):
		return false
	NeighbourRules.add_keepsake(s, LANTERN)
	return true


## Host: the capsule memory is starting. False when these keys were marked already.
static func mark_capsule(s: Dictionary, keys: Array) -> bool:
	return _mark(s, CAPSULE_LIST, keys)


static func _mark(s: Dictionary, name: String, keys: Array) -> bool:
	var seen := _list(s, name)
	var fresh := false
	for k in keys:
		if not seen.has(str(k)):
			seen.append(str(k))
			fresh = true
	if fresh:
		s[name] = seen
	return fresh


## The i-th lantern place on a unit heart (x right, y up, 2 wide, centred): 0..7 go clockwise from the dip at the
## top (0 = dip, 4 = bottom tip), evenly spaced along the line; 8 is the middle, where the ninth one goes.
static func heart_point(i: int) -> Vector2:
	var k := clampi(i, 0, HEART_COUNT - 1)
	if k == HEART_COUNT - 1:
		return Vector2.ZERO
	var around := HEART_COUNT - 1
	var right := k <= around / 2
	var p := _along_half(float(k if right else around - k) / float(around / 2))
	return Vector2(p.x if right else -p.x, p.y)


## The right half of the heart as a line from the dip over the lobe to the tip, HALF_STEPS + 1 points evenly spaced
## along it. The left half is its mirror.
static func heart_half_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in HALF_STEPS + 1:
		out.append(_along_half(float(i) / float(HALF_STEPS)))
	return out


static var _table_points := PackedVector2Array()
static var _table_lengths := PackedFloat32Array()


## The classic heart curve, sampled finely once, with the length run up to each sample (the curve's own parameter
## crowds points at the dip and the tip, so equal steps of it are not equal steps along the line).
static func _heart_table() -> void:
	if not _table_points.is_empty():
		return
	var raw := PackedVector2Array()
	var low := INF
	var high := -INF
	for i in 721:
		var t := PI * float(i) / 720.0
		var p := Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		raw.append(p)
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var run := 0.0
	for i in raw.size():
		var p := Vector2(raw[i].x, raw[i].y - (low + high) * 0.5) / 16.0
		if i > 0:
			run += p.distance_to(_table_points[i - 1])
		_table_points.append(p)
		_table_lengths.append(run)


## The point a share `f` (0 = the dip, 1 = the tip) of the way along the right half.
static func _along_half(f: float) -> Vector2:
	_heart_table()
	var want := clampf(f, 0.0, 1.0) * _table_lengths[_table_lengths.size() - 1]
	var i := clampi(_table_lengths.bsearch(want), 1, _table_lengths.size() - 1)
	var span := _table_lengths[i] - _table_lengths[i - 1]
	return _table_points[i - 1].lerp(_table_points[i], clampf((want - _table_lengths[i - 1]) / maxf(span, 0.000001), 0.0, 1.0))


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
