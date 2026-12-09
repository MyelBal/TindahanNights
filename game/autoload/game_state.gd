extends Node
## Shared game state. The host owns `s` and runs StoreRules; every change is broadcast as a snapshot.
## Players send requests with `request(action, args)`; results come back as `event` signals on all peers.

signal changed
## A snapshot that only moved night counters (kills, store hp, countdowns): the HUD polls them, nothing rebuilds.
signal changed_soft
signal event(name: String, data: Dictionary)

const SNAPSHOT_EVERY := 0.2

var s: Dictionary = StoreRules.new_game()
## Debug only (--fastday=N): speeds up the day clock and customers.
var speed := 1.0
var mem_data: Dictionary = {}
## Memory chapters 2 and up (ChapterRules scripts), by number.
var chapters: Dictionary = {}
var _mem_inputs := {}   # role -> {held, taps, peer} (MemInput)
var _rng := RandomNumberGenerator.new()
var _since_sync := 0.0
## Urgent changes (requests, builds, phases) are sent the same frame; soft ones (night counters) at most every
## 0.1 s. See SnapshotPacer.
var _dirty_urgent := false
var _dirty_soft := false
var _pacer := SnapshotPacer.new()
var _last_phase := ""
## A night with nothing changing still sends a snapshot this often (they are unreliable, so a lost one heals).
const NIGHT_HEARTBEAT := 1.0
## Snapshots seen on this peer (the host counts its own sends: call_local), for the --snap-log test flag.
var snaps_urgent := 0
var snaps_soft := 0
## s.peers is recomputed only when this is set (a peer came or went, a new game replaced `s`) or the test peers
## changed, not every frame.
var _peers_dirty := true
## Host: players whose link dropped (peer id -> {ms: when, k: their window, shut: whether we pulled its
## shutter}). They keep their place in s.peers (their window, what they held) for AWAY_KEEP_SEC; the next to
## join takes it over (PeerList.remap). While away, their window's shutter is down so its line moves next door
## instead of waiting at a window nobody serves; it opens again when they are back.
const AWAY_KEEP_SEC := 180.0
var _away := {}
var _test_peers_seen := -1
const _NO_PEERS: Array = []


func _ready() -> void:
	_rng.randomize()
	var f := FileAccess.open("res://data/memory_chapter1.json", FileAccess.READ)
	if f:
		mem_data = JSON.parse_string(f.get_as_text())
	chapters = ChapterRules.load_all()
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_peers_dirty = true
		if is_host() and not _away.is_empty():   # the dropped partner is back: their place, under the new id
			var old: int = _away.keys()[0]
			var info: Dictionary = _away[old]
			_away.erase(old)
			PeerList.remap(s, old, id)
			_reopen_away_window(info)
			print("NET partner back: %d is %d again" % [id, old]))
	# A new connection is a new session: the old snapshot numbers mean nothing (a host that restarted counts
	# from 1 again, and every snapshot at or below the old number would be dropped as stale).
	multiplayer.connected_to_server.connect(_reset_received)
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		_peers_dirty = true
		if is_host() and s.phase != "menu" and not Net.left_on_purpose(id):
			var k := WindowLines.player_window(s, id)   # s.peers still lists them here
			var shut: bool = s.phase == "day" and k > 0 and WindowLines.set_shut(s, k, false) == "down"
			_away[id] = {"ms": Time.get_ticks_msec(), "k": k, "shut": shut}
			print("NET %d away: window %d %s, main line %d" % [id, k, "shut" if shut else "as it was", s.queue.size()])
		_cap_streams.erase(id)
		_snap_acked.erase(id))
	Net.peer_joined.connect(func(id: int) -> void:
		if multiplayer.is_server():
			_send_join_snapshot(id))
	Net.connected.connect(_reset_received)   # a new session numbers its snapshots from the start again
	Net.peer_joined.connect(_send_capsule)


func is_host() -> bool:
	return multiplayer.is_server()


## The players connected now (s.peers also keeps a dropped partner's place for a while).
func present_players() -> Array:
	return WindowLines.peers(s).filter(func(p: Variant) -> bool: return not _away.has(int(p)))


## This machine's seat (TowerRules.SEATS): whose loadout the hotbar and the loadout screen show.
func my_seat() -> String:
	return TowerRules.seat(multiplayer.get_unique_id())


## Tests use --testsave so they never touch the real save.
var save_path := "user://save.dat"
## The command center's jump ({day, night}), read once by begin(); the game then plays on DevRules.SAVE.
var dev_start := {}
## Host, this session only (never saved): the command center's cheat, every player hit at least
## DevRules.CHEAT_DAMAGE.
var dev_damage := false


## Host only: start a new game, or continue the saved one, and open the store for the day.
func begin(continue_save := false) -> void:
	if not is_host():
		return
	var night := false
	if not dev_start.is_empty():   # the command center (DevPanel): a new game on its own save, on any date
		s = StoreRules.new_game()
		DevRules.jump(s, int(dev_start.day), bool(dev_start.night), DevRules.memory_titles().keys())
		dev_start = {}
		night = StoreRules.resumes_at_night(s)
	elif continue_save and has_save():
		s = load_save()
		night = StoreRules.resumes_at_night(s)
	else:
		SaveFile.set_aside(save_path)   # New game over an old one: that town is kept as save.dat.old
		s = StoreRules.new_game()
	if not s.has("towers"):
		s.towers = {}
	if not s.has("guns"):
		s.guns = GunRules.default_guns()
	if night:
		StoreRules.night_start(s, 0)
		_peers_dirty = true
		_dirty_urgent = true
		_emit("night_start", {"day": s.day})
		return
	StoreRules.start_day(s)
	_peers_dirty = true
	_dirty_urgent = true
	save_game()
	_emit("day_start", _day_start_news())


## Host: the Endless Siege (SiegeRules). Never begin(): no save is read, set aside or written.
func begin_siege(difficulty := "") -> void:
	if not is_host():
		return
	s = SiegeRules.new_game(difficulty)
	StoreRules.night_start(s, 0)
	_peers_dirty = true
	_dirty_urgent = true
	_emit("siege_start", {})
	_emit("night_start", {"day": s.day})


## The morning's news, carried by the day_start event itself: on a client the event lands before the snapshot
## with the new day's log, so a toast that read GameState.s.log there showed yesterday's (or nothing).
func _day_start_news() -> Dictionary:
	var lg: Dictionary = s.get("log", {})
	var lost_today := []
	for pid in PetRules.lost(s):
		if int(PetRules.PETS[pid].unlock_day) == int(s.day):
			lost_today.append(pid)
	return {"day": s.day, "store": StoreTiers.tier(s).name, "unlocked": lg.get("unlocked", []), "staff_left": lg.get("staff_left", []),
		"branch_income": int(lg.get("branch_income", 0)), "pets_new": lg.get("pets_new", []), "pets_lost": lost_today,
		"supplier_help": lg.get("supplier_help", [])}


func has_save() -> bool:
	return SaveFile.exists(save_path)


## Day number of the save, or 0.
func save_day() -> int:
	if not has_save():
		return 0
	return int(SaveFile.read(save_path).get("day", 0))   # 0: damaged beyond its backup, so no Continue


func load_save() -> Dictionary:
	var v := SaveFile.read(save_path)
	if v.is_empty():
		return StoreRules.new_game()
	PetRules.migrate(v)   # older saves: Queenchie's built-in headband becomes her heart_band accessory
	return v


## Host: write the whole state (binary Variant keeps int/float types exact).
func save_game() -> void:
	if not is_host():
		return
	if SiegeRules.on(s):   # the arcade mode never touches the campaign save
		return
	if not SaveFile.write(save_path, s):
		push_error("SAVE could not be written (disk full?): the last save is kept")
		event.emit("save_failed", {})


func _process(delta: float) -> void:
	Net.link.bulk_paused = _game_needs_link()
	_stream_capsules(delta)
	if not is_host() and _gate.waiting() > 0:
		_release_events()   # an event whose snapshot never came goes after EventGate.HOLD_MAX
	if not is_host() or s.phase == "menu":
		_away.clear()   # back at the title: nobody's place is kept into the next hosting
		return
	if s.phase == "memory":
		_memory_tick(delta)
	for id in _away.keys():
		if Time.get_ticks_msec() - int(_away[id].ms) > AWAY_KEEP_SEC * 1000.0:
			_reopen_away_window(_away[id])   # not back in time: their place goes (their window closes)
			_away.erase(id)
			_peers_dirty = true
	var test_peers: Array = s.test_peers if s.has("test_peers") else _NO_PEERS
	if _peers_dirty or test_peers.size() != _test_peers_seen or not s.has("peers"):
		_peers_dirty = false
		_test_peers_seen = test_peers.size()
		var real: Array = Array(multiplayer.get_peers()) if multiplayer.multiplayer_peer else []
		var ps := PeerList.of(real, test_peers, _away.keys())
		if ps != s.get("peers", []):
			s.peers = ps
			_dirty_urgent = true
	var before := float(s.get("clock", 0.0))
	if s.phase == "day":   # staff and the store only work in the day (both return at once otherwise)
		for e in StaffRules.tick(s, delta * speed, _rng):
			_emit(e, {})
			_dirty_urgent = true
		for e in StoreRules.tick(s, delta * speed, _rng):
			_emit(e, {})
			_dirty_urgent = true
			for x in DayFun.on_tick_event(s, e):
				_emit(x[0], x[1])
	if s.phase == "day" and ForestMoments.eleven_eleven(before, float(s.get("clock", 0.0))):   # 11:11: make a wish
		_emit("eleven", {"line": ForestMoments.ELEVEN_LINES[int(s.get("day", 1)) % ForestMoments.ELEVEN_LINES.size()]})
	if s.phase == "day":
		for x in DayFun.tick(s, _rng):
			_emit(x[0], x[1])
	if s.phase != _last_phase:   # a new phase always goes out at once
		_last_phase = s.phase
		_dirty_urgent = true
	_since_sync += delta
	var spread := Net.link.snap_scale()   # a relay that queues: periodic and soft snapshots go less often
	var every := (0.1 if s.phase == "memory" else SNAPSHOT_EVERY) * spread
	var periodic: bool = s.phase in ["day", "memory"] and _since_sync >= every
	var heartbeat: bool = s.phase == "night" and _since_sync >= NIGHT_HEARTBEAT * spread
	match _pacer.decide(_dirty_urgent or periodic, _dirty_soft or heartbeat, delta, spread):
		SnapshotPacer.URGENT:
			_since_sync = 0.0
			_dirty_urgent = false
			_dirty_soft = false
			_send_snapshot(SnapshotPacer.URGENT)
		SnapshotPacer.SOFT:
			_since_sync = 0.0
			_dirty_soft = false
			_send_snapshot(SnapshotPacer.SOFT)


# ------------------------------------------------------------------ memory capsule sharing

## The capsule's own ENet channel, so its reliable pieces never sit in sequence ahead of the game's messages
## on channel 0 at the partner's end.
const CAPSULE_CHANNEL := 2

var _cap_streams := {}   # host: peer id -> CapsuleStream still sending to that partner
var _cap_pack := {}      # host: the packed capsule, reused while the folder's capsule.json is unchanged
var _cap_copy: CapsuleSendCopy   # host: the small copy that is sent (CapsuleSendCopy), built on the first join
var _cap_waiting: Array[int] = []   # host: partners who joined while the copy was being built
# Partner: the capsule coming in. Every piece is also written to disk (CapsuleRules.PARTIAL), so a rejoin, even after
# a restart, resumes where it was instead of starting over (round 6).
var _cap_raw := 0
var _cap_hash := ""
var _cap_count := 0
var _cap_parts: Array = []   # the pieces so far, in order (each one is asked for after the last arrived)
var _cap_file: FileAccess    # CapsuleRules.PARTIAL, open for appending while pieces come in


## Host: send the memory capsule (letter, photos, videos) to a partner who just joined, once its small send copy
## is ready (CapsuleSendCopy: built in the background the first time, then reused). The pieces go out one per
## ask from _process (see CapsuleStream), never in a burst.
func _send_capsule(id: int) -> void:
	if not multiplayer.is_server():
		return
	if not _cap_waiting.has(id):
		_cap_waiting.append(id)
	if _cap_copy == null or (_cap_copy.done() and not CapsuleSendCopy.is_current(CapsuleRules.dir)):
		_cap_copy = CapsuleSendCopy.new(CapsuleRules.dir)
		_cap_copy.start()


## Host: the partners who were waiting get their stream once the send copy is done.
func _offer_capsule() -> void:
	if _cap_waiting.is_empty() or _cap_copy == null or not _cap_copy.done():
		return
	if _cap_copy.result.get("note", "") != "current":
		print("BREAD capsule send copy built: %s" % _cap_copy.result)
	var p := _packed_capsule(_cap_copy.folder())
	var peers := multiplayer.get_peers()
	for id in _cap_waiting:
		if peers.has(id):
			print("BREAD capsule offer %d bytes in %d parts to %d" % [p.blob.size(), p.parts.size(), id])
			_cap_streams[id] = CapsuleStream.new(int(p.raw), p.parts, str(p.hash))
	_cap_waiting.clear()


func _packed_capsule(folder: String) -> Dictionary:
	var json := folder + "/capsule.json"
	var stamp := "%s:%d" % [folder, FileAccess.get_modified_time(json) if FileAccess.file_exists(json) else -1]
	if _cap_pack.is_empty() or _cap_pack.stamp != stamp:
		var p := CapsuleRules.pack(folder)
		p["parts"] = CapsuleRules.chunks(p.blob, CapsuleStream.PIECE)
		p["hash"] = CapsuleRules.blob_hash(p.blob)
		p["stamp"] = stamp
		_cap_pack = p
	return _cap_pack


## The capsule waits while the game needs every bit of the relay: the night, the forest, and a memory scene,
## except the capsule part of a chapter (that one shows it).
func _game_needs_link() -> bool:
	match str(s.get("phase", "")):
		"night", "expedition":
			return true
		"memory":
			return int(s.get("memory", {}).get("chapter", 1)) < 2 				or str(ChapterRules.beat(chapter_data(), s.memory).get("kind", "")) != "capsule"
	return false


## Host: hand out at most one capsule message per partner this frame, at the pace the link can spare.
func _stream_capsules(delta: float) -> void:
	_offer_capsule()
	if _cap_streams.is_empty():
		return
	if multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		_cap_streams.clear()   # the session ended under the stream
		return
	for id in _cap_streams.keys():
		var st: CapsuleStream = _cap_streams[id]
		var m := st.step(delta, Net.link.bulk_rate(), CapsuleStream.MAX_IN_FLIGHT)
		if m.is_empty():
			continue
		if m[0] == "begin":
			_capsule_begin.rpc_id(id, m[1], m[2], m[3])
		else:
			_capsule_chunk.rpc_id(id, m[1], m[2])


## Partner -> host: "I have every piece below `next`; send that one" (`next` >= the count: I have it all).
@rpc("any_peer", "call_remote", "reliable", CAPSULE_CHANNEL)
func _capsule_ask(next: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var st: CapsuleStream = _cap_streams.get(id)
	if st == null:
		return
	st.ask(next)
	if st.done():
		_cap_streams.erase(id)
		print("BREAD capsule done for %d" % id)


@rpc("authority", "call_remote", "reliable", CAPSULE_CHANNEL)
func _capsule_begin(raw: int, count: int, hash: String) -> void:
	if CapsuleRules.has_copy(CapsuleRules.REMOTE_DIR, hash):
		CapsuleRules.dir = CapsuleRules.REMOTE_DIR   # already have this one from an earlier join
		print("BREAD capsule already here")
		_capsule_ask.rpc_id(1, count)
		return
	_cap_raw = raw
	_cap_hash = hash
	_cap_count = count
	if _cap_file:
		_cap_file.close()
	var r: Dictionary = CapsuleRules.resume_partial(CapsuleRules.REMOTE_DIR, "%s:%d:%d" % [hash, raw, count], count, CapsuleStream.PIECE)
	_cap_parts = r.parts
	_cap_file = r.file
	if not _cap_parts.is_empty():
		print("BREAD capsule resumes at piece %d of %d" % [_cap_parts.size(), count])
	_capsule_next()


@rpc("authority", "call_remote", "reliable", CAPSULE_CHANNEL)
func _capsule_chunk(i: int, data: PackedByteArray) -> void:
	if i != _cap_parts.size() or i >= _cap_count:
		return   # not the piece asked for (cannot happen on the in-order channel; fail closed anyway)
	_cap_parts.append(data)
	if _cap_file:
		_cap_file.store_buffer(data)
		_cap_file.flush()   # on disk before it is asked past: a crash loses at most this piece
	_capsule_next()



## Partner: ask for the next piece, or unpack when all are in.
func _capsule_next() -> void:
	if _cap_parts.size() < _cap_count:
		_capsule_ask.rpc_id(1, _cap_parts.size())
		return
	var blob := PackedByteArray()
	for part in _cap_parts:
		blob.append_array(part)
	_cap_parts = []
	if _cap_file:
		_cap_file.close()
		_cap_file = null
	DirAccess.remove_absolute(CapsuleRules.REMOTE_DIR + CapsuleRules.PARTIAL)
	DirAccess.remove_absolute(CapsuleRules.REMOTE_DIR + CapsuleRules.PARTIAL_OF)
	if CapsuleRules.unpack(blob, _cap_raw, CapsuleRules.REMOTE_DIR):
		CapsuleRules.mark_copy(CapsuleRules.REMOTE_DIR, _cap_hash)
		CapsuleRules.dir = CapsuleRules.REMOTE_DIR  # the partner views the host's capsule
		print("BREAD capsule received")
	_capsule_ask.rpc_id(1, _cap_count)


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
	var why := RequestRules.refusal(action, args, str(s.phase))
	if why != "":   # answered, so a button waiting for its result comes back; the fields a result has are not there
		print("REQUEST refused (%s): %s from %d" % [why, action.left(RequestRules.MAX_TEXT), peer])
		_emit("result", {"action": action.left(RequestRules.MAX_TEXT), "peer": peer, "result": "refused", "why": why}, true)
		return
	var r := {}
	if action in ["take", "return", "handover", "grab", "put_back", "stock", "cash", "ewallet", "utang"]:
		s.player_touch = s.clock  # the tindera waits while a player is working
	# A player serves their own window (WindowLines.plan): the serving rules run on its line and tray.
	var win := WindowLines.player_window(s, peer)
	if action in ["take", "return", "handover"] and win == 0 and StaffRules.serves_main(s):
		# The tindera has the main window: nothing a player does there may mix into her order.
		var pid: String = str(args[0]) if action != "handover" and not args.is_empty() else ""
		_emit("result", {"action": action, "peer": peer, "result": "tindera", "pid": pid})
		return
	match action:
		"take":
			r = {"result": WindowLines.as_window(s, win, func() -> Variant: return StoreRules.take_item(s, args[0])), "pid": args[0]}
		"return":
			r = {"result": WindowLines.as_window(s, win, func() -> Variant: return StoreRules.return_item(s, args[0])), "pid": args[0]}
		"handover":
			r = {"result": WindowLines.as_window(s, win, func() -> Variant: return StoreRules.handover(s, peer))}
			if r.result == "revealed":
				_emit("aswang_reveal", {})
		"shutter":   # args: [the state the player saw: down?]; only a real bool counts (fail closed)
			var own := WindowLines.own_window(s, peer)   # never the window a partner only helps at (fail closed)
			if own < 0:
				r = {"result": "not_yours"}
			elif args.size() == 1 and args[0] is bool and s.phase == "day":
				r = {"result": WindowLines.set_shut(s, own, bool(args[0]))}
				if r.result != "stale":
					_emit("window_shut", {"k": own, "peer": peer, "down": r.result == "down"})
			else:
				r = {"result": "bad"}   # not a bool, or not the day: every answer says what happened (StoreUI reads it)
		"cash":
			r = WindowLines.as_window(s, win, func() -> Variant: return StoreRules.resolve_cash(s, int(args[0])))
		"ewallet":
			r = WindowLines.as_window(s, win, func() -> Variant: return StoreRules.resolve_ewallet(s, bool(args[0])))
		"utang":
			r = WindowLines.as_window(s, win, func() -> Variant: return StoreRules.resolve_utang(s, bool(args[0])))
		"grab":
			r = {"result": StoreRules.grab_crate(s, peer, args[0]), "pid": args[0]}
		"put_back":
			var ok := args.size() == 1 and args[0] is String   # validated here: a peer sends this
			r = {"result": StoreRules.put_back(s, peer, args[0]) if ok else "bad", "pid": args[0] if ok else ""}
		"stock":
			r = {"moved": StoreRules.stock_shelf(s, peer, args[0]), "pid": args[0]}
			if int(r.moved) > 0:
				StoreRules.mark_stocked(s, args[0])
		"buy":
			r = {"result": StoreRules.buy_crates(s, args[0], int(args[1])), "pid": args[0]}
		"bulk_order":   # [order id (one per click of Place order), {pid: crates}]
			var ok_args := args.size() == 2 and args[0] is String and args[1] is Dictionary
			var money_before := int(s.money)
			r = {"id": args[0] if ok_args else "", "result": StoreRules.bulk_order(s, args[0], args[1], peer) if ok_args else "bad"}
			if r.result == "ok":   # for the partner's line ("Lara placed tomorrow's order: 8 boxes")
				r["boxes"] = StoreRules.order_boxes(args[1])
				r["cost"] = money_before - int(s.money)
		"gift_open":   # [the count the player saw]: two taps, or both players at once, open one gift
			r = GiftRules.open(s, int(args[0]), DayFun.today())
			if r.result == "ok":
				s.gift_ready = false
				# Not saved here: a mid-day save restarts that day on load (begin -> start_day) with its money kept,
				# which would let a day's sales be replayed. The closing save keeps the gift; a crash before it
				# gives the gift back, which costs nothing.
				_emit("gift_open", {"n": r.n, "pesos": r.pesos, "treats": r.treats, "ninth": r.ninth})
		"continue":
			_advance_phase()
			r = {"phase": s.phase}
		"build":
			r = {"result": TowerRules.build(s, int(args[0]), args[1]), "pad": int(args[0]), "type": args[1]}
		"upgrade":
			# [pad, branch, the level the player saw]: a second click on the same button upgrades nothing
			r = {"result": TowerRules.upgrade(s, int(args[0]), str(args[1]), int(args[2])), "pad": int(args[0])}
			var tw: Dictionary = s.towers.get(str(args[0]), {})
			if not tw.is_empty():
				r["name"] = TowerRules.display_name(tw.type, int(tw.level), TowerRules.branch_of(tw))
		"sell":
			r = {"refund": TowerRules.sell(s, int(args[0])), "pad": int(args[0])}
		"tmode":
			r = {"mode": TowerRules.cycle_mode(s, int(args[0])), "pad": int(args[0])}
		"pet":
			r = {"result": PetRules.pet(s, args[0]), "pid": args[0]}
		"pet_pick":
			r = {"result": PetRules.pick_up(s, args[0], peer), "pid": args[0]}
		"pet_drop":
			var at := Vector3(float(args[0]), float(args[1]), float(args[2]))
			if at.y < 0.05:   # on the floor: where the whole pet fits, clear of shelves and the counter
				at = StoreNav.free_floor(at, StoreNav.PET_R)
			r = {"pid": PetRules.put_down(s, peer, at)}
		"tindera_toggle":
			r = {"on": StaffRules.toggle_tindera(s, bool(args[0]))}
		"take_window":
			r = {"who": str(args[0]), "result": WindowLines.take_charge(s, str(args[0]), peer, bool(args[1]))}
		"tower_unlock":
			r = {"type": args[0], "result": TowerRules.unlock(s, args[0])}
		"store_up":   # [line, the level the buyer saw]: a repeat of the same click is "stale" and charges nothing
			r = {"id": str(args[0]), "result": StoreUpgrades.buy(s, str(args[0]), int(args[1]))}
			r["level"] = StoreUpgrades.level(s, r.id)   # the toast reads it here (a client's snapshot can lag)
		"tower_bp":
			r = {"bp": args[0], "result": TowerRules.buy_bp(s, args[0])}
		"tower_equip":   # the sender's own loadout (TowerRules.SEATS)
			var st := TowerRules.seat(peer)
			r = {"type": args[0], "result": TowerRules.equip(s, args[0], int(args[1]), st)}
			r["loadout"] = TowerRules.loadout(s, st)
		"pet_name":
			r = {"pid": args[0], "name": PetRules.rename(s, args[0], str(args[1]))}
		"pet_acc":
			r = {"pid": args[0], "result": PetRules.set_acc(s, args[0], str(args[1]))}
		"pet_pose":
			r = {"pid": args[0], "result": PetRules.set_pose(s, args[0], str(args[1]))}
		"rescue":
			r = {"pid": args[0], "result": PetRules.rescue(s, str(args[0]))}
			if r.result == "ok":
				_emit("pet_rescued", {"pid": args[0]})
		"melee_buy":
			r = {"id": args[0], "result": GunRules.buy_extra(s, str(args[0]))}
		"skill_up":
			# [skill, level seen]: required, so a double click upgrades once (fail closed without it)
			var ok_sk := args.size() == 2 and args[0] is String and args[1] is int
			r = {"id": args[0] if ok_sk else "", "result": SkillRules.skill_up(s, args[0], int(args[1])) if ok_sk else "bad"}
			r["level"] = SkillRules.level(s, r.id) if ok_sk and SkillRules.SKILLS.has(r.id) else 0
		"pet_coat":
			r = {"pid": args[0], "result": PetRules.set_coat(s, args[0], str(args[1]))}
		"ending_choice":   # the couple's choice after the finale; the first one made stands (duplicate-safe)
			r = {"result": CampaignRules.choose_ending(s, args[0] if args.size() > 0 and args[0] is String else "")}
		"pet_groom":
			r = {"pid": args[0], "result": PetRules.set_groom(s, args[0], str(args[1]))}
		"pet_trick":
			if PetRules.tricks(s, args[0]).has(str(args[1])):
				_emit("pet_trick", {"pid": args[0], "trick": str(args[1])})
		"buy_treat":   # [buy id (one per press of Buy), kind, how many]
			var ok_args := args.size() == 3 and args[0] is String and args[1] is String and args[2] is int
			r = {"id": args[0] if ok_args else "", "kind": args[1] if ok_args else "",
				"result": PetRules.buy_treat(s, args[0], args[1], args[2]) if ok_args else "bad"}
		"hold_treat":
			r = {"held": PetRules.hold_treat(s, peer, str(args[0]))}
		"give_treat":
			r = {"pid": args[0], "result": PetRules.give_treat(s, peer, args[0])}
		"pet_wear":
			r = {"acc": PetRules.next_acc(s, args[0]), "pid": args[0]}
		"expedition":
			if s.phase == "dawn" and not SiegeRules.on(s):
				ExpeditionRules.start(s)
				_emit("expedition_start", {"seed": s.expedition.seed})
		"picnic":   # sit at a picnic blanket (once each per trip): both of you there makes it a moment
			if s.phase == "expedition":
				r = ForestMoments.picnic(s, str(args[0]), _partner_near(peer), _rng)
				if r.result == "ok":
					_emit("picnic", {"peer": peer, "together": r.together, "line": r.line, "heal": r.heal})
		"wish":
			if s.phase == "expedition":
				r = ForestMoments.wish(s, _rng, _partner_near(peer))
				if r.result == "ok":
					_emit("wish", {"peer": peer, "line": r.line, "coins": r.coins})
		"chest":
			r = {"coins": ExpeditionRules.open_chest(s, int(args[0]), int(args[1]))} if s.phase == "expedition" else {"coins": 0}
			if int(r.coins) > 0:
				r["drop"] = LootRules.chest_drop(s, Vector2(int(args[0]), int(args[1])).length(), _rng)
		"vehicle_buy":
			r = {"result": VehicleRules.buy(s, str(args[0])), "id": str(args[0])}
		"ride":
			# Next to your partner while they ride: hop on behind them (angkas) instead.
			var partner := ""
			var near := false
			var players := get_tree().current_scene.get_node_or_null("Players") if get_tree().current_scene else null
			if players and players.has_node(str(peer)):
				var me := players.get_node(str(peer)) as Node3D
				for p in players.get_children():
					if p.name != str(peer):
						partner = str(p.name)
						near = (p as Node3D).global_position.distance_to(me.global_position) < 3.0
			r = VehicleRules.toggle(s, str(peer), partner, near)
		"buy_lot":
			r = {"result": "bad"}
			if s.phase == "expedition":
				var f := ExpeditionRules.feature(int(s.expedition.seed), int(args[0]), int(args[1]))
				if f.kind == "lot":
					var price := BranchRules.lot_price(s)
					r = {"result": BranchRules.buy(s, f.id, f.pos), "price": price}
					if r.result == "ok":
						r["name"] = BranchRules.find(s, f.id).name
		"branch_up":
			r = {"result": BranchRules.upgrade(s, str(args[0]), int(args[1])), "id": str(args[0])}
		"go_home":
			if s.phase == "expedition":
				s.phase = "dawn"
				_emit("expedition_end", {"coins": s.expedition.coins})
				_leave_dawn()
		"hire":
			r = {"result": StaffRules.hire(s, args[0]), "who": args[0]}
		"staff_off":
			r = {"result": "staff_off", "who": args[0], "off": StaffRules.set_day_off(s, str(args[0]), bool(args[1]))}
		"tier_up":
			# [tier seen]: required, so a double click upgrades once (fail closed without it)
			var ok_tier := args.size() == 1 and args[0] is int
			r = {"result": StoreTiers.upgrade(s, int(args[0])) if ok_tier else "bad", "name": StoreTiers.tier(s).name,
				"refund": int(s.get("tier_refund", 0))}
			s.erase("tier_refund")   # told once, in the result (a client used to read and erase its own stale copy)
		"gun_buy":
			r = {"result": GunRules.buy(s, args[0]), "gun": args[0]}
		"armor_up":
			# [tier seen]: required, so a double click upgrades once (fail closed without it)
			r = {"result": GunRules.armor_up(s, int(args[0])) if args.size() == 1 and args[0] is int else "bad", "tier": int(s.get("armor", 0))}
		"gun_up":
			# [gun, level seen]: required, so a double click upgrades once (fail closed without it)
			var ok_up := args.size() == 2 and args[0] is String and args[1] is int
			r = {"result": GunRules.upgrade(s, args[0], int(args[1])) if ok_up else "bad", "gun": args[0] if ok_up else ""}
		"skip_prep":
			var w := get_tree().current_scene
			if w and w.has_method("skip_prep"):
				w.skip_prep()
		"bakunawa_bang":   # a pot banged at the serpent (BakunawaEvent checks where and how often)
			var bw := get_tree().current_scene
			var bk := bw.get_node_or_null("Bakunawa") if bw else null
			r = {"result": "ok" if bk and bk.bang(peer) else "no"}
		"final_skip":   # [the day the player saw]: one vote a player while the final boss still speaks
			var fw := get_tree().current_scene
			var director: NightDirector = fw.get("_night") if fw else null
			r = {"result": director.vote_final_skip(peer, int(args[0])) if director else "late"}
		"speed":   # the fight at 1x or 2x (every peer follows s.night.speed)
			var now := int(s.night.get("speed", 1))
			if int(args[0]) == now:   # the speed the player saw: both pressing J at once is one change, not two
				s.night["speed"] = 1 if now == 2 else 2
			r = {"speed": int(s.night.get("speed", 1))}
		"bless_pick":   # [the offer's number, which card]: a second tap finds no offer
			r = BlessRules.pick(s, TowerRules.seat(peer), int(args[0]), int(args[1]))
			if r.result == "ok":
				_emit("bless_got", {"peer": peer, "id": r.id, "stacks": r.stacks, "auto": false, "synergy": r.synergy})
		"plush_grab":   # [plays seen, where the claw dropped]
			r = PlushRules.grab(s, TowerRules.seat(peer), int(args[0]), float(args[1]), _rng)
		"plush_fav":
			r = {"id": str(args[0]), "result": PlushRules.set_fav(s, TowerRules.seat(peer), str(args[0]))}
		"plush_give":   # [gifts seen, the friend]
			var seat := TowerRules.seat(peer)
			var together := present_players().any(func(p: Variant) -> bool: return TowerRules.seat(int(p)) != seat)
			r = {"id": str(args[1]), "result": PlushRules.give(s, seat, int(args[0]), str(args[1]), together)}
		"plush_boop":
			r = {"id": str(args[0]), "result": "ok" if PlushRules.owns(s, str(args[0])) else "none"}
		"plush_plate":   # [the step the player saw]
			r = {"result": PlushRules.plate(s, int(args[0]), str(s.carrying.get(str(peer), "")),
				PlushRules.is_ninth(s, int(Time.get_date_dict_from_system().day)))}
			r["step"] = PlushRules.plate_step(s)
	r["action"] = action
	r["peer"] = peer
	_emit("result", r)   # before the snapshot it belongs to (EventGate: the partner handles it once that lands)
	for x in DayFun.on_result(s, action, r, peer):
		_emit(x[0], x[1])
	_dirty_urgent = false   # sent right here: one snapshot per request, not this one and another next frame
	_dirty_soft = false
	_since_sync = 0.0
	_send_snapshot(SnapshotPacer.URGENT)


func _advance_phase() -> void:
	if SiegeRules.on(s):   # Play again from the siege's end screen; a second tap finds phase "night" and does nothing
		if s.phase == "dawn":
			begin_siege(DifficultyRules.id(s))
		return
	match s.phase:
		"summary":
			save_game()
			StoreRules.night_start(s, 0)
			_emit("night_start", {"day": s.day})
		"dawn":
			_leave_dawn()


## From dawn: the first memory chapter after night 1, otherwise straight into the next day.
func _leave_dawn() -> void:
	match "dawn":
		"dawn":
			if int(s.day) == 1 and not s.get("memories", []).has(1) and not mem_data.is_empty():
				MemoryRules.start(s)
				_mem_inputs.clear()
				_emit("memory_start", {"chapter": 1})
			elif ChapterRules.chapter_due(s, chapters.keys()) > 0:
				start_chapter(ChapterRules.chapter_due(s, chapters.keys()))
			else:
				StoreRules.next_day(s)
				save_game()
				_emit("day_start", _day_start_news())


## Host, the command center: end the memory or chapter on screen as if it had played (its reward paid).
func dev_skip_memory() -> void:
	if not is_host() or s.phase != "memory" or not s.has("memory"):
		return
	if int(s.memory.get("chapter", 1)) >= 2 and not bool(s.memory.get("done", false)):
		s.money = int(s.get("money", 0)) + int(chapter_data().get("reward_money", 0))
	s.memory.done = true
	s.memory.step = "done"


## Debug: jump straight into memory chapter 1 (host).
func debug_memory() -> void:
	if is_host():
		MemoryRules.start(s)
		_mem_inputs.clear()
		_emit("memory_start", {"chapter": 1})


## Host: begin memory chapter `ch` (2 and up).
func start_chapter(ch: int) -> void:
	if not is_host() or not chapters.has(ch):
		return
	ChapterRules.start(s, ch)
	_mem_inputs.clear()
	_dirty_urgent = true
	_emit("memory_start", {"chapter": ch})


## The script of the chapter playing now ({} for chapter 1, which MemoryRules runs).
func chapter_data() -> Dictionary:
	return chapters.get(int(s.get("memory", {}).get("chapter", 1)), {})


## Any peer: my keys for `role` ("him"/"her") changed, or I pressed one (MemInput.update). The host resolves role
## clashes. Reliable: a press sent once must arrive (user test 2026-11-27: her one-frame pen presses were lost).
func send_mem_input(role: String, held: Dictionary, taps: Dictionary) -> void:
	_mem_input.rpc_id(1, role, held, taps)


@rpc("any_peer", "call_local", "reliable")
func _mem_input(role: String, held, taps) -> void:
	if not is_host() or not (role == "her" or role == "him"):
		return
	var pkt := MemInput.clean(held, taps)
	if pkt.is_empty():
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0:
		peer = 1
	var holder: Dictionary = _mem_inputs.get(role, {})
	if not holder.is_empty() and int(holder.peer) != peer and _peer_here(int(holder.peer)):
		role = "her" if role == "him" else "him"   # both picked the same look: the second player takes the other part
		holder = _mem_inputs.get(role, {})
	var waiting: Dictionary = holder.get("taps", {}) if int(holder.get("peer", 0)) == peer else {}
	waiting.merge(pkt.taps, true)   # latched until the next tick reads them
	_mem_inputs[role] = {"held": pkt.held, "taps": waiting, "peer": peer}


## A role's player is here while connected (keys are sent only on change, so silence is not absence).
func _peer_here(peer: int) -> bool:
	return peer == 1 or (multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(peer))


func _memory_tick(delta: float) -> void:
	var inputs := {}
	var shown := {}
	var who := {}
	var key := MemInput.step_key(s.memory)
	for role in ["her", "him"]:
		var h: Dictionary = _mem_inputs.get(role, {})
		if not h.is_empty() and _peer_here(int(h.peer)):
			inputs[role] = MemInput.merge(h.held, h.taps, key)
			shown[role] = h.held
			who[role] = int(h.peer)
			h.taps = {}
		elif int(s.memory.get("chapter", 1)) >= 2:
			inputs[role] = ChapterRules.ai_inputs(role, s.memory, chapter_data())
			shown[role] = inputs[role]
		else:
			inputs[role] = MemoryRules.ai_inputs(role, s.memory)
			shown[role] = inputs[role]
	# The partner's screen runs the scene between snapshots (MemoryView): it needs the other role's keys, and
	# which role the host gave it.
	s.memory.held = shown
	s.memory.who = who
	var ev := ""
	if int(s.memory.get("chapter", 1)) >= 2:
		ev = ChapterRules.tick(s, delta, inputs, chapter_data())
		if ev == "done":
			s.money = int(s.get("money", 0)) + int(chapter_data().get("reward_money", 0))
	else:
		ev = MemoryRules.tick(s, delta, inputs, mem_data)
	if ev != "":
		_emit("mem_" + ev, {})
	if s.memory.step == "done":
		if not s.has("memories"):
			s.memories = []
		if not s.memories.has(int(s.memory.chapter)):   # the Monthsary comes back every month
			s.memories.append(int(s.memory.chapter))
		var closing := ChapterRules.back_to_closing(s)
		if not closing:
			StoreRules.next_day(s)
		save_game()
		_emit("memory_end", {})
		if not closing:
			_emit("day_start", _day_start_news())


## Is the other player within 3.5 m of `peer` (a moment shared by both)?
func _partner_near(peer: int) -> bool:
	var players := get_tree().current_scene.get_node_or_null("Players") if get_tree().current_scene else null
	if players == null or not players.has_node(str(peer)) or players.get_child_count() < 2:
		return false
	var me := players.get_node(str(peer)) as Node3D
	for p in players.get_children():
		if p != me and (p as Node3D).global_position.distance_to(me.global_position) < 3.5:
			return true
	return false


## Host helpers for systems that change state outside a request (night director, timers). `soft` marks a night
## counter nobody waits on (a kill, a store hit, a countdown): it is sent at most 10 times a second and emits
## `changed_soft` instead of `changed`. Anything a player or a panel acts on stays urgent (the default).
func touch(soft := false) -> void:
	if soft:
		_dirty_soft = true
	else:
		_dirty_urgent = true


func host_event(name: String, data: Dictionary, soft := false) -> void:
	if is_host():
		touch(soft)
		_emit(name, data, soft)


## Host: tell every peer. The event carries the number of the next snapshot (it holds the state this event
## follows), and one is due at once; a partner handles the event only once that snapshot is applied
## (EventGate). A `soft` event (a night counter: kill, store hit) carries 0 and is handled on arrival: its
## handlers use only its data.
func _emit(name: String, data: Dictionary, soft := false) -> void:
	# Breadcrumb in the log file (kept 40 runs, see project.godot): if the game ever crashes, the last
	# lines say what was happening. Noisy per-frame events are skipped.
	if name not in ["result", "store_hit", "arrive"]:
		print("BREAD %s %s day=%s phase=%s" % [Time.get_time_string_from_system(), name, s.get("day", 0), s.get("phase", "")])
	if not soft:
		_dirty_urgent = true
	_event.rpc(name, data, 0 if soft else _snap_seq + 1)
	if is_host() and name != "chapter_done" and s.phase != "menu" and not SiegeRules.on(s):
		CampaignRules.observe(s, name, data)
		for ch in CampaignRules.check(s):
			_dirty_urgent = true
			_event.rpc("chapter_done", ch, _snap_seq + 1)


var _gate := EventGate.new()


@rpc("authority", "call_local", "reliable")
func _event(name: String, data: Dictionary, after := 0) -> void:
	if is_host():
		event.emit(name, data)
		return
	for e in _gate.arrive(name, data, after, _rx_seq, Time.get_ticks_msec() / 1000.0):
		event.emit(e[0], e[1])


## Partner: handle the held events whose state has landed (or that waited too long).
func _release_events() -> void:
	for e in _gate.release(_rx_seq, Time.get_ticks_msec() / 1000.0):
		event.emit(e[0], e[1])


# ------------------------------------------------------------------ state snapshots (SnapshotCodec)

const SNAP_RING := 64      # snapshots kept on both sides as delta bases (6+ s at 10 a second)
var _snap_seq := 0         # host: the last snapshot number sent
var _snap_ring := {}       # host: seq -> SnapshotCodec.key_bytes of what that snapshot carried
var _snap_acked := {}      # host: peer id -> the newest seq that peer applied
var _rx_seq := 0           # partner: the newest snapshot applied
var _rx_ring := {}         # partner: seq -> the state as applied (never handed out: a pristine delta base)
## A snapshot bigger than this (compressed) goes reliably. An unreliable message over one datagram is split by
## ENet, and losing any piece loses all of it; over Tailscale the tunnel's 1280 B MTU splits it again. The round 6
## network check found a 2510 B snapshot sent unreliably; a real day 3 save's full snapshot is 2076 B (most
## deltas stay under 1000 B). Reliable, a big one arrives (if it lands after a newer small one it is dropped as
## stale, which is right). 1100 leaves room for the RPC's own header.
const SNAP_UNRELIABLE_MAX := 1100
## Host: snapshots sent since the last SNAPS line: count, the biggest (compressed bytes), how many went reliably.
var _snap_log := {"n": 0, "max": 0, "big": 0, "t": 0}


## Host: the state to every peer (each a delta against what it last confirmed), and to this machine's own UI.
func _send_snapshot(kind: int) -> void:
	_snapshot_landed(kind)
	var peers := multiplayer.get_peers() if multiplayer.multiplayer_peer else PackedInt32Array()
	if peers.is_empty():
		return
	var kb := _remember_sent()
	for id in peers:
		var base := int(_snap_acked.get(id, 0))
		var payload := SnapshotCodec.delta(s, kb, _snap_ring[base]) if _snap_ring.has(base) else SnapshotCodec.full(s)
		var p := SnapshotCodec.pack(payload)
		var b := base if _snap_ring.has(base) else 0
		var size: int = (p[1] as PackedByteArray).size()
		_note_snap(size)
		if size > SNAP_UNRELIABLE_MAX:
			_snap_reliable.rpc_id(id, _snap_seq, b, kind, p[0], p[1])
		else:
			_snap.rpc_id(id, _snap_seq, b, kind, p[0], p[1])


## Host: a partner who just joined gets the whole state, reliably: in the lobby no later snapshot would replace
## a lost one.
func _send_join_snapshot(id: int) -> void:
	_remember_sent()
	var p := SnapshotCodec.pack(SnapshotCodec.full(s))
	_note_snap((p[1] as PackedByteArray).size())
	_snap_reliable.rpc_id(id, _snap_seq, 0, SnapshotPacer.URGENT, p[0], p[1])


## Host: count a snapshot's size; every 10 s a SNAPS line says how many went, the biggest, and how many reliably.
func _note_snap(size: int) -> void:
	_snap_log.n += 1
	_snap_log.max = maxi(int(_snap_log.max), size)
	if size > SNAP_UNRELIABLE_MAX:
		_snap_log.big += 1
	var now := Time.get_ticks_msec()
	if now - int(_snap_log.t) >= 10000:
		print("SNAPS %d sent, biggest %d B, %d over %d B went reliably" % [_snap_log.n, _snap_log.max, _snap_log.big,
				SNAP_UNRELIABLE_MAX])
		_snap_log = {"n": 0, "max": 0, "big": 0, "t": now}


func _remember_sent() -> Dictionary:
	_snap_seq += 1
	var kb := SnapshotCodec.key_bytes(s)
	_snap_ring[_snap_seq] = kb
	_snap_ring.erase(_snap_seq - SNAP_RING)
	return kb


@rpc("authority", "call_remote", "unreliable_ordered")
func _snap(seq: int, base: int, kind: int, raw: int, data: PackedByteArray) -> void:
	_snap_in(seq, base, kind, raw, data)


## The join state, and any snapshot too big for one packet (SNAP_UNRELIABLE_MAX).
@rpc("authority", "call_remote", "reliable")
func _snap_reliable(seq: int, base: int, kind: int, raw: int, data: PackedByteArray) -> void:
	_snap_in(seq, base, kind, raw, data)


## Partner: apply a snapshot and confirm it. An older one (the reliable join state can land after a newer
## delta) or one whose base is gone is dropped: the host's next delta is against what was confirmed.
func _snap_in(seq: int, base: int, kind: int, raw: int, data: PackedByteArray) -> void:
	if is_host() or seq <= _rx_seq:
		return
	if base != 0 and not _rx_ring.has(base):
		return
	var payload := SnapshotCodec.unpack(raw, data)
	if payload.is_empty():
		return
	var state := SnapshotCodec.apply(_rx_ring.get(base, {}), payload)
	if state.is_empty():
		return
	_rx_seq = seq
	_rx_ring[seq] = state
	for old in _rx_ring.keys():
		if old <= seq - SNAP_RING:
			_rx_ring.erase(old)
	s = state.duplicate(true)
	_snap_ack.rpc_id(1, seq)
	Catalog.town = TownRules.id(s)
	_release_events()   # the events this state follows, now that their handlers read it (as on the host: events, then `changed`)
	_snapshot_landed(kind)


## Partner -> host: "I applied snapshot `seq`": the next delta is taken against it.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _snap_ack(seq: int) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if seq <= _snap_seq and seq > int(_snap_acked.get(id, 0)):   # never a number not sent yet (fail closed)
		_snap_acked[id] = seq


## Host: the shutter we pulled on an away player's window goes up again (they are back, or their place went).
func _reopen_away_window(info: Dictionary) -> void:
	if bool(info.get("shut", false)) and s.phase == "day":
		WindowLines.set_shut(s, int(info.k), true)
		print("NET window %d open again" % int(info.k))


func _reset_received() -> void:
	_rx_seq = 0
	_rx_ring.clear()
	_gate.clear()


## Every peer, when a snapshot lands (the host: when it sends): the UI hears of it. URGENT fires `changed`, SOFT
## (the 10 Hz night counters) only `changed_soft`.
func _snapshot_landed(kind: int) -> void:
	if kind == SnapshotPacer.SOFT:
		snaps_soft += 1
	else:
		snaps_urgent += 1
	Catalog.town = TownRules.id(s)
	if kind == SnapshotPacer.SOFT:
		changed_soft.emit()
	else:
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
