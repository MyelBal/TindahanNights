class_name NetFeed
extends Node
## The fixed network tick (docs/NETCODE.md "One tick a direction"). Each machine sends one TickCodec packet a
## tick: the joiner its own player, the host its player (and any other player) plus the creatures every
## CREATURE_EVERY ticks. Before this, every player and every creature had its own engine sync on its own timer,
## the players' every rendered frame: on 144 Hz screens ~230 packets a second each way, and over a relay that
## charges ~170 bytes of tunnel per packet that alone filled a throttled link (user test 2026-11-27).
##
## The tick rate comes from Net.link (LinkGovernor): 30 a second on a clear link, fewer while the relay
## queues. Each packet echoes the other machine's newest timestamp, so both machines measure the round trip
## (and feed it to their governor) without a separate ping. Players are drawn by NetInterp on the sender's
## clock; creatures glide to their newest position (Zombie._follow_net).

const CREATURE_EVERY := 2   # ticks between creature updates (15 a second at the full rate)
const CHANNEL := 1          # its own ENet channel: a reliable message waiting on channel 0 never holds a tick

var players: Node           # the world's Players node (names are peer ids)

var _acc := 0.0
var _tick := 0
var _heard := {}            # peer id -> [their newest ms, my ms when it came]: echoed back to them
var _newest := {}           # peer id -> the newest sender frame taken: an older packet is dropped
var _rr := 0                # where this tick's creature list starts (more than a packet holds go round-robin)
var _session: MultiplayerPeer   # the connection the figures above belong to


func _physics_process(delta: float) -> void:
	var mp := multiplayer.multiplayer_peer
	if mp == null or mp is OfflineMultiplayerPeer or mp.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_same_session()
	var peers := multiplayer.get_peers()
	if peers.is_empty() or players == null:
		return
	_acc += delta
	var every := 1.0 / Net.link.tick_rate()
	if _acc < every:
		return
	_acc = minf(_acc - every, every)   # never a burst of catch-up ticks
	_tick += 1
	var now := Time.get_ticks_msec()
	if Net.link.step(now / 1000.0):
		print("NET link %s at %.0f s" % [Net.link.describe(), now / 1000.0])
	var frame := Engine.get_physics_frames()
	if multiplayer.is_server():
		var creatures := _creatures() if _tick % CREATURE_EVERY == 0 else []
		for id in peers:
			_tick_in.rpc_id(id, _packet(id, frame, now, _players_for(id), creatures))
	else:
		_tick_in.rpc_id(1, _packet(1, frame, now, _players_for(1), []))


func _packet(to: int, frame: int, now: int, ps: Array, cs: Array) -> PackedByteArray:
	var h: Array = _heard.get(to, [0, 0])
	return TickCodec.encode(frame, now, h[0], now - int(h[1]) if int(h[0]) != 0 else 0, ps, cs)


## The players `to` should see: the joiner sends only its own, the host every one but the receiver's own.
func _players_for(to: int) -> Array:
	var out := []
	var me := multiplayer.get_unique_id()
	for n in players.get_children():
		var p := n as Player
		if p == null or not p.is_inside_tree():
			continue
		var id := p.name.to_int()
		if id == to or id <= 0 or (not multiplayer.is_server() and id != me):
			continue
		out.append([id, p.global_position, p.aim_yaw, p.aim_pitch, p.moving,
			p.ghost_at if p.ghost != "" else Vector3.INF])
	return out


## Host: this tick's creatures, at most a packet's worth, the rest on the next creature ticks.
func _creatures() -> Array:
	var all := Zombie.by_net_id.values()
	if all.is_empty():
		return []
	var n := mini(all.size(), TickCodec.MAX_CREATURES)
	_rr = _rr % all.size()
	var out := []
	for i in n:
		var z: Variant = all[(_rr + i) % all.size()]
		if is_instance_valid(z) and (z as Zombie).is_inside_tree():
			out.append([z.net_id, z.position, z.rotation.y])
	_rr += n
	return out


@rpc("any_peer", "call_remote", "unreliable", CHANNEL)
func _tick_in(data) -> void:
	if typeof(data) != TYPE_PACKED_BYTE_ARRAY:
		return
	var from := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() and from != 1:
		return   # a joiner hears only the host
	_same_session()
	var d := TickCodec.decode(data)
	if d.is_empty():
		return
	var frame: int = d.frame
	if _newest.has(from) and not _is_newer(frame, int(_newest[from])):
		return   # unreliable and unsequenced: an older tick that arrived late
	_newest[from] = frame
	var now := Time.get_ticks_msec()
	_heard[from] = [int(d.t), now]
	if int(d.echo) != 0:
		Net.link.sample(((now - int(d.echo) - int(d.hold)) & 0xffffffff) / 1000.0, now / 1000.0)
	var arrival := Time.get_ticks_usec() / 1000000.0
	var sent := frame / float(Engine.physics_ticks_per_second)
	for e in d.players:
		var pid: int = e[0]
		if multiplayer.is_server() and pid != from:
			continue   # a joiner moves only its own player (authz)
		var p := players.get_node_or_null(str(pid)) as Player if players else null
		if p == null or p.is_multiplayer_authority():
			continue   # never my own: I move it
		p.net_sample(sent, arrival, e[1], e[2], e[3], e[4], e[5])
	if from == 1:
		for c in d.creatures:
			var z: Variant = Zombie.by_net_id.get(c[0])
			if is_instance_valid(z):
				(z as Zombie).net_pos = c[1]
				(z as Zombie).net_yaw = c[2]


## Frame numbers wrap at 2^32 (after ~2 years at 60 a second); "newer" is the near side of the circle.
static func _is_newer(a: int, b: int) -> bool:
	var d := (a - b) & 0xffffffff
	return d != 0 and d < 0x80000000


## A partner left: forget what was heard from them (a rejoin starts a fresh clock).
func forget(id: int) -> void:
	_heard.erase(id)
	_newest.erase(id)


## A new connection (hosting again, joining another session): the old frame numbers and echoes are not this
## one's, and keeping them would drop every packet of a host whose clock started later.
func _same_session() -> void:
	if multiplayer.multiplayer_peer != _session:
		_session = multiplayer.multiplayer_peer
		_heard.clear()
		_newest.clear()
