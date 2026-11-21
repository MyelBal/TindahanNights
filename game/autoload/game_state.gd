extends Node
## Shared game state. The host owns `s` and runs StoreRules; every change is broadcast as a snapshot.
## Players send requests with `request(action, args)`; results come back as `event` signals on all peers.

signal changed
signal event(name: String, data: Dictionary)

const SNAPSHOT_EVERY := 0.2

var s: Dictionary = StoreRules.new_game()
## Debug only (--fastday=N): speeds up the day clock and customers.
var speed := 1.0
var _rng := RandomNumberGenerator.new()
var _since_sync := 0.0
var _dirty := false


func _ready() -> void:
	_rng.randomize()
	Net.peer_joined.connect(func(id: int) -> void:
		if multiplayer.is_server():
			_snapshot.rpc_id(id, s))


func is_host() -> bool:
	return multiplayer.is_server()


## Host only: fresh save (later: load from disk) and open day 1.
func begin() -> void:
	if not is_host():
		return
	s = StoreRules.new_game()
	StoreRules.start_day(s)
	_dirty = true
	_emit("day_start", {"day": s.day})


func _process(delta: float) -> void:
	if not is_host() or s.phase == "menu":
		return
	for e in StoreRules.tick(s, delta * speed, _rng):
		_emit(e, {})
		_dirty = true
	_since_sync += delta
	if _dirty or (s.phase == "day" and _since_sync >= SNAPSHOT_EVERY):
		_since_sync = 0.0
		_dirty = false
		_snapshot.rpc(s)


## Any peer: ask the host to do something. Actions: take, return, handover, cash, ewallet, utang,
## grab, stock, buy, continue.
func request(action: String, args: Array = []) -> void:
	_request.rpc_id(1, action, args)


@rpc("any_peer", "call_local", "reliable")
func _request(action: String, args: Array) -> void:
	if not is_host():
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0:
		peer = 1
	var r := {}
	match action:
		"take":
			r = {"result": StoreRules.take_item(s, args[0]), "pid": args[0]}
		"return":
			r = {"result": StoreRules.return_item(s, args[0]), "pid": args[0]}
		"handover":
			r = {"result": StoreRules.handover(s, peer)}
		"cash":
			r = StoreRules.resolve_cash(s, int(args[0]))
		"ewallet":
			r = StoreRules.resolve_ewallet(s, bool(args[0]))
		"utang":
			r = StoreRules.resolve_utang(s, bool(args[0]))
		"grab":
			r = {"result": StoreRules.grab_crate(s, peer, args[0]), "pid": args[0]}
		"stock":
			r = {"moved": StoreRules.stock_shelf(s, peer, args[0]), "pid": args[0]}
		"buy":
			r = {"result": StoreRules.buy_crates(s, args[0], int(args[1])), "pid": args[0]}
		"continue":
			_advance_phase()
			r = {"phase": s.phase}
		"build":
			r = {"result": TowerRules.build(s, int(args[0]), args[1]), "pad": int(args[0]), "type": args[1]}
		"upgrade":
			r = {"result": TowerRules.upgrade(s, int(args[0])), "pad": int(args[0])}
			var tw: Dictionary = s.towers.get(str(args[0]), {})
			if not tw.is_empty():
				r["name"] = TowerRules.display_name(tw.type, int(tw.level))
		"sell":
			r = {"refund": TowerRules.sell(s, int(args[0])), "pad": int(args[0])}
		"skip_prep":
			var w := get_tree().current_scene
			if w and w.has_method("skip_prep"):
				w.skip_prep()
	r["action"] = action
	r["peer"] = peer
	_dirty = true
	_snapshot.rpc(s)
	_emit("result", r)


func _advance_phase() -> void:
	match s.phase:
		"summary":
			StoreRules.night_start(s, 0)
			_emit("night_start", {"day": s.day})
		"dawn":
			StoreRules.next_day(s)
			_emit("day_start", {"day": s.day})


## Host helpers for systems that change state outside a request (night director, timers).
func touch() -> void:
	_dirty = true


func host_event(name: String, data: Dictionary) -> void:
	if is_host():
		_dirty = true
		_emit(name, data)


func _emit(name: String, data: Dictionary) -> void:
	_event.rpc(name, data)


@rpc("authority", "call_local", "reliable")
func _event(name: String, data: Dictionary) -> void:
	event.emit(name, data)


@rpc("authority", "call_local", "unreliable_ordered")
func _snapshot(state: Dictionary) -> void:
	if not is_host():
		s = state
	changed.emit()


## Convenience for UI.
func clock_text() -> String:
	var minutes := int(6 * 60 + s.clock * 12 * 60)
	var h := minutes / 60
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, minutes % 60, ampm]
