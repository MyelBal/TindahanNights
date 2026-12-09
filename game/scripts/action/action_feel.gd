class_name ActionFeel
extends Node
## The combat's answers, on every peer: kill streaks and the Perfect Pair (the host counts and pays, then
## tells both), the camera punch, coins flying to the money pill, low health, a downed partner, a cleared
## wave, and the only hit-stop (alone only; World._process applies time_scale()).
## Others reach it by group: call_group("action_feel", "announce" / "coins_from", ...).

const LOW_HP := 30
const VERY_LOW_HP := 15
const BEAT_SEC := 0.9
const FAST_BEAT_SEC := 0.6
const WATCH_SEC := 0.1
const HIT_STOP_SCALE := 0.12
const HIT_STOP_SEC := 0.06
const BOSS_STOP_SEC := 0.18
const STOP_GAP_SEC := 0.4
const HIT_STOP_STREAK := 5
const CLEAR_SCALE := 0.35
const CLEAR_SLOW_SEC := 0.7
const CLEAR_GAP_SEC := 10.0
const CHIP_STREAK := 5
const COIN_GAP_MS := 60
const COIN_RESET_MS := 1200
const PAIR_RANK := 8
const DOWN_RANK := 9
const CLEAR_RANK := 6
const NOTE_RANK := 3

var hud: FeelHud
var _world: Node
var _alone_only_off := false   # --no-hitstop
var _clock := 0.0   # game seconds: a paused solo game keeps its streak
var _book := {}     # host: StreakRules' book
var _pair_at := -StreakRules.PAIR_CD
var _clear_at := -CLEAR_GAP_SEC
var _stop := 0.0
var _stop_gap := 0.0
var _slow := 0.0
var _watch_t := 0.0
var _beat_t := 0.0
var _downed := {}   # player name -> was down, at the last look
var _my_hp := 100
var _partner: Player   # the downed partner the arrow points at
var _coin_ms := 0
var _coin_step := 0
## --feel-demo: shows every look in turn, for screenshots.
var _demo := -1.0
var _demo_step := 0


func _ready() -> void:
	add_to_group(&"action_feel")
	_world = get_parent()
	var args := OS.get_cmdline_user_args()
	_alone_only_off = args.has("--no-hitstop")
	_demo = 0.0 if args.has("--feel-demo") else -1.0
	var layer := CanvasLayer.new()
	layer.layer = 2   # under StoreUI (3), so its panels cover the banners
	add_child(layer)
	hud = FeelHud.new()
	hud.coin_landed.connect(_on_coin_landed)
	layer.add_child(hud)
	GameState.event.connect(_on_event)
	add_child(BakunawaShow.new())   # the serpent night's look: its body, pots, light and moon picture


## World._process multiplies this into Engine.time_scale. Always 1.0 with a partner connected: slowing the
## host stalls both games, slowing a guest breaks its own prediction.
func time_scale(real_dt: float) -> float:
	_stop_gap = maxf(0.0, _stop_gap - real_dt)
	var scale := 1.0
	if _stop > 0.0:
		_stop -= real_dt
		scale = HIT_STOP_SCALE
	elif _slow > 0.0:
		_slow -= real_dt
		scale = CLEAR_SCALE
	if _alone_only_off or not multiplayer.get_peers().is_empty():
		return 1.0
	return scale


## A banner from another system.
func announce(title: String, sub: String, color: Color, sec: float) -> void:
	hud.banner(title, sub, color, sec, NOTE_RANK)


## Coins fly from a death at `at` (world) to the money pill.
func coins_from(at: Vector3, boss: bool) -> void:
	var ui: StoreUI = _world.get("_store_ui")
	var cam := get_viewport().get_camera_3d()
	if ui == null or cam == null or not ui.combat.visible or cam.is_position_behind(at):
		return
	hud.coins(cam.unproject_position(at), ui.combat.money_anchor() - Vector2(30, 7), 8 if boss else 3)


func _on_coin_landed() -> void:
	var now := Time.get_ticks_msec()
	if now - _coin_ms < COIN_GAP_MS:
		return
	_coin_step = 0 if now - _coin_ms > COIN_RESET_MS else _coin_step + 1
	_coin_ms = now
	Sfx.play_pitched("coin", minf(2.0, pow(1.06, _coin_step)), -12.0)


# ---------------------------------------------------------------- events

func _on_event(name: String, data: Dictionary) -> void:
	match name:
		"kill":
			_on_kill(data)
		"streak":
			_show_streak(data)
		"wave_clear":
			_show_cleared()
		"night_start", "expedition_start":
			_book.clear()
		"day_start", "memory_start":
			_book.clear()
			_stop = 0.0
			_slow = 0.0
			hud.clear()


func _on_kill(data: Dictionary) -> void:
	var by := int(data.get("by", 0))
	var boss := str(data.get("type", "")).begins_with("boss")
	var streak := 0
	if multiplayer.is_server():
		if _world.get_node("Players").has_node(str(by)):   # towers and traps have ids of their own
			streak = _count(by)
		_check_cleared.call_deferred()   # after the wave director has counted this death
	if by != multiplayer.get_unique_id():
		return
	var rig: CameraRig = _world.call("rig")
	rig.punch(2.5 if boss else 1.2)
	if _stop_gap <= 0.0 and (boss or streak >= HIT_STOP_STREAK):
		_stop = BOSS_STOP_SEC if boss else HIT_STOP_SEC
		_stop_gap = STOP_GAP_SEC


## Host: one more kill for `by`; pays and announces a tier or a Perfect Pair. Returns the streak's length.
func _count(by: int) -> int:
	var n := StreakRules.add(_book, by, _clock)
	var s: Dictionary = GameState.s
	s["streak_best"] = maxi(int(s.get("streak_best", 0)), n)
	var tier := StreakRules.tier_at(n)
	var pair := _clock - _pair_at >= StreakRules.PAIR_CD and StreakRules.pair(_book, _clock)
	if tier.is_empty() and not pair:
		return n
	if pair:
		_pair_at = _clock
	var pay := 0
	if str(s.get("phase", "")) == "night":   # the forest has no night to cap it: banners only
		var paid := int(s.night.get("streak_paid", 0))
		pay = StreakRules.allowed(paid, int(tier.get("pay", 0)) + (StreakRules.PAIR_PAY if pair else 0))
		s.night["streak_paid"] = paid + pay
		s.night["bounty"] = int(s.night.get("bounty", 0)) + pay
		s.money = int(s.get("money", 0)) + pay
	# Deferred: we are inside the kill's own signal.
	GameState.host_event.call_deferred("streak", {"by": by, "n": n, "pay": pay, "pair": pair}, true)
	return n


## Host: the last creature of the waves sent so far just fell.
func _check_cleared() -> void:
	var s: Dictionary = GameState.s
	if str(s.get("phase", "")) != "night" or FinalBossRules.stage(s) != "" or _clock - _clear_at < CLEAR_GAP_SEC:
		return
	var night := _world.get_node_or_null("NightDirector") as NightDirector
	if night == null or not night.wave_down():
		return
	_clear_at = _clock
	GameState.host_event("wave_clear", {}, true)


func _show_streak(data: Dictionary) -> void:
	var n := int(data.get("n", 0))
	var pay := int(data.get("pay", 0))
	var pair := bool(data.get("pair", false))
	if pair:
		hud.banner("Perfect Pair ♥", "+₱%d together" % pay if pay > 0 else "You two!", FeelHud.PINK, 1.4, PAIR_RANK)
		Snd.streak(self, 5)
	var i := StreakRules.tier_index(n)
	if i < 0:
		return
	var tier: Dictionary = StreakRules.TIERS[i]
	var by := int(data.get("by", 0))
	if by == multiplayer.get_unique_id():
		var money := "   +₱%d" % pay if pay > 0 and not pair else ""
		hud.banner(tier.text, "%d in a row%s" % [n, money], tier.color, 1.1, i + 1)
		if not pair:
			Snd.streak(self, i + 1)
	elif n >= CHIP_STREAK:
		var who := _world.get_node_or_null("Players/%d" % by) as Player
		var shown := NameRules.shown(who.display_name, "Your partner") if who else "Your partner"
		hud.chip("%s: %s" % [shown, tier.text], tier.color)


func _show_cleared() -> void:
	hud.banner("Wave cleared!", "", FeelHud.GOLD, 1.2, CLEAR_RANK)
	hud.glow()
	var rig: CameraRig = _world.call("rig")
	rig.punch(4.0)
	_slow = CLEAR_SLOW_SEC
	Snd.play(self, "chime", null, -6.0)


# ---------------------------------------------------------------- health, partner

func _process(delta: float) -> void:
	_clock += delta
	_watch_t -= delta
	if _watch_t <= 0.0:
		_watch_t = WATCH_SEC
		_watch()
	if _demo >= 0.0:
		_run_demo(delta)
	if hud.low:
		_beat_t -= delta
		if _beat_t <= 0.0:
			_beat_t = FAST_BEAT_SEC if _my_hp <= VERY_LOW_HP else BEAT_SEC
			hud.beat()
			Snd.play(self, "heartbeat", null, -5.0)
			Touch.feel("heartbeat")
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(_partner) and cam:
		_point_at(cam, _partner.global_position + Vector3(0, 1.2, 0))
	elif _demo < 0.0:
		hud.arrow = Vector2.INF
	hud.right_edge = Touch.safe_rect().end.x if Touch.active else hud.size.x
	hud.chip_left = Touch.safe_rect().position.x if Touch.mirrored() else -1.0


func _point_at(cam: Camera3D, at: Vector3) -> void:
	var p := cam.unproject_position(at)
	if cam.is_position_behind(at):   # a point behind projects mirrored: send the arrow the other way
		var mid := hud.size * 0.5
		p = mid + (mid - p).normalized() * hud.size.length()
	hud.arrow = p


## Look at the players: who just fell or got up, and whether I am nearly down. Night and forest only.
func _watch() -> void:
	_partner = null
	if str(GameState.s.get("phase", "")) not in ["night", "expedition"]:
		_downed.clear()
		hud.low = false
		return
	for p: Player in _world.get_node("Players").get_children():
		var mine := p.is_multiplayer_authority()
		var was: bool = _downed.get(p.name, false)
		_downed[p.name] = p.downed
		if mine:
			_my_hp = p.hp
			hud.low = not p.downed and p.hp <= LOW_HP
		elif p.downed:
			_partner = p
			if not was:
				var who := NameRules.shown(p.display_name, "Your partner")
				hud.banner("%s is down!" % who, "Get to them!", FeelHud.PINK, 2.2, DOWN_RANK)
		if was and not p.downed:
			_back_up(p)


func _back_up(p: Player) -> void:
	var ring := FxKit.ground("heal", FeelHud.PINK, 2.5)
	_world.add_child(ring)
	ring.global_position = p.global_position + Vector3(0, 0.1, 0)
	FxKit.play(ring, 1.0)
	hud.banner("Back on your feet ♥", "", FeelHud.PINK, 1.4, NOTE_RANK)
	Snd.play(self, "chime", null, -6.0)


# ---------------------------------------------------------------- --feel-demo

## From 4 s, every 1.5 s: the next tier, then the pair; at 12 s low health, at 16 s a downed partner.
func _run_demo(delta: float) -> void:
	var me: Player = _world.get("_me")
	if me == null:
		return
	_demo += delta
	if _demo >= 12.0 and _demo < 16.0:
		hud.low = true
	if _demo >= 16.0:
		_point_at(get_viewport().get_camera_3d(), me.global_position + Vector3(14, 1, 2))
	if _demo < 4.0 + 1.5 * _demo_step:
		return
	var tiers := StreakRules.TIERS.size()
	var my_id := multiplayer.get_unique_id()
	if _demo_step < tiers:
		var t: Dictionary = StreakRules.TIERS[_demo_step]
		_show_streak({"by": my_id, "n": t.n, "pay": t.pay})
		_show_streak({"by": 0, "n": 8, "pay": 0})
	elif _demo_step == tiers:
		_show_streak({"by": my_id, "n": 6, "pay": StreakRules.PAIR_PAY, "pair": true})
	elif _demo_step == tiers + 1:
		hud.banner("Your partner is down!", "Get to them!", FeelHud.PINK, 2.2, DOWN_RANK)
	_demo_step += 1
	for i in 3:
		var at := me.global_position + Vector3(-3.0 + 3.0 * i, 0.5, -2.0)
		coins_from(at, i == 1)
		HitPopup.show(_world, "HEAD 62" if i == 1 else "24", at + Vector3(0, 0.6, 0))
