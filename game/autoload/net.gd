extends Node
## All networking goes through here, so the peer type (ENet today, relay/WebRTC later)
## can change without touching gameplay code.

signal connected
signal connection_failed(reason: String)
signal peer_joined(id: int)
signal peer_left(id: int)
## The host's connection ended. `on_purpose`: the host said goodbye first (quit or went back to the title);
## otherwise the link dropped and the guest tries to reconnect (World).
signal server_closed(on_purpose: bool)
## The internet check the Host screen started has an answer: read `online` and invite_code().
signal online_changed

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 2
const JOIN_TIMEOUT_SEC := 8.0   # over the internet the first handshake can take a few round trips
const AUTH_TIMEOUT_SEC := 4.0   # a connection that never sends its secret is dropped after this
## The first byte of every join message: a different build's message is refused instead of misread.
const AUTH_VERSION := 1
## Version 1 plays on one network only (the same Wi-Fi or a phone's hotspot): no router port, no invite code.
## The Host screen hides the online part and the Join screen lists the games it finds (LanBeacon).
const LAN_ONLY := true

## This hosting's room secret (in the invite code), made fresh each time the Host screen opens.
var secret := PackedByteArray()
## The router's answer for playing online (PortOpener): {} before the Host screen asks, {state: "checking"}
## while it asks, then {state, external_ip}.
var online := {}
var _opener: PortOpener
var _closing: Array[PortOpener] = []   # closed openers still working in the background (PortOpener.busy)
var _guard := JoinGuard.new()
var _join_secret := PackedByteArray()
var _join_by_code := false
var _join_timer: SceneTreeTimer


## The hosting game's answer for the Join screen's search: {name, day} (World sets it; the port is added here).
var lan_info := Callable()
var _beacon: LanBeacon
## The host's phone left the screen: both games hold (HostAway).
var away: HostAway
var _host_port := DEFAULT_PORT


func _ready() -> void:
	_beacon = LanBeacon.new()
	_beacon.name = "LanBeacon"
	add_child(_beacon)
	away = HostAway.new()
	away.name = "Away"
	add_child(away)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_tune_peer(id)
		peer_joined.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail(_unreachable()))
	multiplayer.server_disconnected.connect(_on_server_closed)
	(multiplayer as SceneMultiplayer).peer_authenticating.connect(_on_authenticating)


## Quitting while hosting online: take the port down before the process ends (blocking is fine here).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _opener != null:
			_closing.append(_opener)
			_opener = null
		for o in _closing:
			o.shutdown()
		_closing.clear()


## Parses "host", "host:port". Returns {ok, host, port, error}.
static func parse_address(text: String) -> Dictionary:
	var t := text.strip_edges()
	var out := {"ok": false, "host": "", "port": DEFAULT_PORT, "error": ""}
	if t.is_empty():
		out.error = "Enter your partner's address"
		return out
	var host := t
	var colon := t.rfind(":")
	if colon != -1:
		host = t.substr(0, colon)
		var p := t.substr(colon + 1)
		if not p.is_valid_int() or int(p) < 1 or int(p) > 65535:
			out.error = "Port must be a number from 1 to 65535"
			return out
		out.port = int(p)
	var re := RegEx.create_from_string("^[A-Za-z0-9.-]+$")
	if host.is_empty() or re.search(host) == null:
		out.error = "Address can only use letters, numbers, dots and dashes"
		return out
	out.host = host
	out.ok = true
	return out


## What the join box holds: an invite code (online, with the room secret) or a plain address (same Wi-Fi or
## Tailscale). {ok, host, port, secret, error, code}.
static func parse_join(text: String) -> Dictionary:
	var r := InviteCode.parse(text) if InviteCode.looks_like(text) else parse_address(text)
	r["code"] = InviteCode.looks_like(text)
	if not r.has("secret"):
		r["secret"] = PackedByteArray()
	return r


## The Host screen opened: make this hosting's secret and ask the router to open the port (PortOpener,
## in the background; online_changed when it answers). `fake`: the --upnp-fake test flag's state.
func prepare_online(fake := "") -> void:
	if _opener != null:
		return   # already asking or open: one router request per Host screen
	secret = Crypto.new().generate_random_bytes(InviteCode.SECRET_LEN)
	online = {"state": "checking"}
	_opener = PortOpener.new()
	_opener.done.connect(func(result: Dictionary) -> void:
		online = result
		online_changed.emit())
	_opener.start(DEFAULT_PORT, fake)


## Hosting is over (or the Host screen was closed): the port goes back down and the code stops working.
func close_online() -> void:
	if _opener != null:
		_opener.close()
		_closing.append(_opener)
		_opener = null
	_closing = _closing.filter(func(o: PortOpener) -> bool: return o.busy())
	online = {}
	secret = PackedByteArray()


## The code to send the partner, or "" when the internet cannot reach this PC. "refused" still gets one: the
## router would not open the port itself, but one forwarded by hand (the Host screen says how) works.
func invite_code() -> String:
	if not str(online.get("state", "")) in ["open", "refused"]:
		return ""
	return InviteCode.make(str(online.external_ip), DEFAULT_PORT, secret)


func host(port: int = DEFAULT_PORT) -> Error:
	_drop_peer()
	finish_parting()   # the old server must let go of the port first
	_said_bye.clear()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	var sm := multiplayer as SceneMultiplayer
	sm.auth_callback = _host_auth
	sm.auth_timeout = AUTH_TIMEOUT_SEC
	multiplayer.multiplayer_peer = peer
	_host_port = port
	if _beacon != null:
		_beacon.serve(_lan_answer)
	return OK


## What the beacon tells a searching partner: {} once someone is in (the game is full).
func _lan_answer() -> Dictionary:
	if not multiplayer.get_peers().is_empty() or not lan_info.is_valid():
		return {}
	var info: Dictionary = lan_info.call()
	return {"port": _host_port, "day": int(info.get("day", 0)), "name": str(info.get("name", ""))}


## `join_secret`: the room secret from an invite code; empty for a plain-address join.
func join(address: String, port: int = DEFAULT_PORT, join_secret := PackedByteArray()) -> Error:
	_drop_peer()
	_said_bye.clear()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	_join_secret = join_secret
	_join_by_code = not join_secret.is_empty()
	last_join = {"address": address, "port": port, "secret": join_secret}
	var sm := multiplayer as SceneMultiplayer
	# Set on the joining side too: without it Godot lets the connection through unchecked and the host,
	# waiting for the secret, drops it.
	sm.auth_callback = func(_id: int, _data: PackedByteArray) -> void: pass
	sm.auth_timeout = AUTH_TIMEOUT_SEC
	multiplayer.multiplayer_peer = peer
	_join_timer = get_tree().create_timer(JOIN_TIMEOUT_SEC)
	_join_timer.timeout.connect(_on_join_timeout.bind(_join_timer))
	return OK


## The last join's address, port and room secret, so a dropped guest can reconnect by itself (World).
var last_join := {}


## Join the same host again (after the link dropped). ERR_UNCONFIGURED when there was no join.
func rejoin() -> Error:
	if last_join.is_empty():
		return ERR_UNCONFIGURED
	return join(str(last_join.address), int(last_join.port), last_join.secret)


## Offline play: the local player is the "host" with id 1.
func solo() -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func leave() -> void:
	_drop_peer()
	close_online()


## The link goes without a goodbye: the host keeps this player's place, as for a dropped link.
func cut_link() -> void:
	var p := multiplayer.multiplayer_peer
	if p != null and not (p is OfflineMultiplayerPeer):
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


## The connection goes; the open port stays (host() calls this first, after the Host screen opened it).
## Leaving a partner on purpose says goodbye first (_bye) and keeps the old connection open a moment
## (_parting), so the goodbye arrives before the disconnect: Godot drops packets that come in the same poll as
## the disconnect, and the partner would then wait for a reconnect that never comes.
func _drop_peer() -> void:
	_join_timer = null
	if _beacon != null:
		_beacon.stop()
	link = LinkGovernor.new()   # solo play after a slow session must not keep its backed-off rates
	var p := multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED \
			and not multiplayer.get_peers().is_empty():
		_bye.rpc()
		(p as ENetMultiplayerPeer).host.flush()
		_parting.append({"peer": p, "close_ms": Time.get_ticks_msec() + BYE_GRACE_MS})
	elif p != null and not (p is OfflineMultiplayerPeer):
		p.close()
	(multiplayer as SceneMultiplayer).auth_callback = Callable()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


const BYE_GRACE_MS := 300
## Connections left on purpose, still open for BYE_GRACE_MS so the goodbye is resent if lost: {peer, close_ms}.
var _parting: Array[Dictionary] = []
## Peer ids that said goodbye before their connection ended (the host's 1 on the guest's side).
var _said_bye := {}


@rpc("any_peer", "call_remote", "reliable")
func _bye() -> void:
	_said_bye[multiplayer.get_remote_sender_id()] = true


## Whether peer `id` left on purpose (said goodbye) rather than losing the link.
func left_on_purpose(id: int) -> bool:
	return _said_bye.has(id)


## Close every parting connection now (quitting the game, or hosting again on the same port).
func finish_parting() -> void:
	for d in _parting:
		(d.peer as MultiplayerPeer).close()
	_parting.clear()


func _poll_parting() -> void:
	var now := Time.get_ticks_msec()
	for i in range(_parting.size() - 1, -1, -1):
		var p: MultiplayerPeer = _parting[i].peer
		p.poll()   # nobody else polls it now: this resends the goodbye if it was lost
		if now >= int(_parting[i].close_ms):
			p.close()
			_parting.remove_at(i)


## Both sides: a connection is being checked. The joining side sends its secret and is done; the host turns
## away an address that failed too often at once, and otherwise waits for the secret (_host_auth).
func _on_authenticating(id: int) -> void:
	var sm := multiplayer as SceneMultiplayer
	if not multiplayer.is_server():
		var msg := PackedByteArray([AUTH_VERSION])
		msg.append_array(_join_secret)
		sm.send_auth(id, msg)
		sm.complete_auth(id)
		return
	if _guard.blocked(_remote_ip(id), Time.get_ticks_msec() / 1000.0):
		sm.disconnect_peer(id)


## Host: the joining partner's message ([AUTH_VERSION] + secret). In, or dropped (JoinGuard counts it).
func _host_auth(id: int, data: PackedByteArray) -> void:
	var sm := multiplayer as SceneMultiplayer
	var ok := data.size() >= 1 and data[0] == AUTH_VERSION \
		and _guard.admits(_remote_ip(id), data.slice(1), secret, Time.get_ticks_msec() / 1000.0)
	if ok:
		sm.complete_auth(id)
	else:
		sm.disconnect_peer(id)


## "" when it cannot be read: JoinGuard treats that as outside the home network (fail closed).
func _remote_ip(id: int) -> String:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p == null:
		return ""
	var pp := p.get_peer(id)
	return pp.get_remote_address() if pp != null else ""


func _unreachable() -> String:
	if _join_by_code:
		return "Could not reach your partner. Ask them for a fresh code (it changes each time they host). If their Host screen says it cannot host online, you host instead, or both use Tailscale (free)."
	return "Could not reach the host (timed out). Same Wi-Fi? On the host PC: network set to Private, and Tindahan Nights allowed in the firewall."


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


# ------------------------------------------------------------------ link health (both sides)
## This connection's congestion control (docs/NETCODE.md "Bandwidth"): NetFeed feeds it round trips and asks it
## for the tick rate; GameState asks it how often to send snapshots and how much capsule may be on the way.
var link := LinkGovernor.new()
## ENet drops a peer whose reliable messages go unanswered for 5 s (after a few resends). A relay that queued
## for seconds, then a burst at 6 PM, dropped the partner to the title screen (user test 2026-11-27). Round 6:
## she still dropped after about 10 s of a dead relay, so a link now rides out 35 s of silence (60 s at most for
## a message resent the whole time); past that the guest reconnects by itself (World) and the host keeps her
## place (GameState.AWAY_KEEP_SEC).
const PEER_TIMEOUT_LIMIT := 32
const PEER_TIMEOUT_MIN_MS := 35000
const PEER_TIMEOUT_MAX_MS := 60000
const STAT_EVERY := 10.0
var _stat_t := 0.0


## A new connection (the partner joined, or I reached the host): fresh link figures, patient timeouts.
func _tune_peer(id: int) -> void:
	link = LinkGovernor.new()
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var pp := p.get_peer(id) if p != null else null
	if pp != null:
		pp.set_timeout(PEER_TIMEOUT_LIMIT, PEER_TIMEOUT_MIN_MS, PEER_TIMEOUT_MAX_MS)


## Every STAT_EVERY s while connected, on both machines, one NETSTAT line in the log: what the next real
## session's logs need to say whether the link was the problem (ENet's own byte counts: no tunnel cost).
func _log_stats(delta: float) -> void:
	_stat_t += delta
	if _stat_t < STAT_EVERY:
		return
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var conn := p.host if p != null else null
	if conn == null:
		return
	var up := conn.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	var up_n := conn.pop_statistic(ENetConnection.HOST_TOTAL_SENT_PACKETS)
	var down := conn.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	var down_n := conn.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS)
	var ids := multiplayer.get_peers()
	var pp := p.get_peer(ids[0]) if not ids.is_empty() else null
	var loss := pp.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / ENetPacketPeer.PACKET_LOSS_SCALE * 100.0 \
		if pp != null else -1.0
	print("NETSTAT %.0f s %s | up %.1f KB/s %d pkt/s, down %.1f KB/s %d pkt/s, loss %.1f%%" % [
		Time.get_ticks_msec() / 1000.0, link.describe(), up / 1024.0 / _stat_t, roundi(up_n / _stat_t),
		down / 1024.0 / _stat_t, roundi(down_n / _stat_t), loss])
	_stat_t = 0.0


# ------------------------------------------------------------------ link check (the joining side)
## The round trip as the game feels it: a reliable message on the game's channel to the host and back. ENet's
## own figure misses a backed-up send queue; this one does not. Logged when slow (or every time with --log),
## so the logs of an online test say whether the link was the problem.
const PING_EVERY := 2.0
const PING_SLOW_MS := 250
var last_rtt_ms := -1
var _ping_t := 0.0
var _ping_log := OS.get_cmdline_user_args().has("--log")


func _process(delta: float) -> void:
	if not _parting.is_empty():
		_poll_parting()
	var p := multiplayer.multiplayer_peer
	if not (p is ENetMultiplayerPeer) or p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED \
			or multiplayer.get_peers().is_empty():
		_ping_t = 0.0
		_stat_t = 0.0
		return
	_log_stats(delta)
	if multiplayer.is_server():
		return
	_ping_t += delta
	if _ping_t >= PING_EVERY:
		_ping_t = 0.0
		_ping.rpc_id(1, Time.get_ticks_msec())


@rpc("any_peer", "call_remote", "reliable")
func _ping(sent_ms: int) -> void:
	if multiplayer.is_server():
		_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_ms)


@rpc("authority", "call_remote", "reliable")
func _pong(sent_ms: int) -> void:
	last_rtt_ms = Time.get_ticks_msec() - sent_ms
	if _ping_log or last_rtt_ms >= PING_SLOW_MS:
		print("NET rtt %d ms at %.0f s" % [last_rtt_ms, Time.get_ticks_msec() / 1000.0])


## Non-loopback IPv4 addresses for the host to read out: the real Wi-Fi/Ethernet one first, then the
## other LAN ones, then Tailscale.
static func local_addresses() -> PackedStringArray:
	var out := order_addresses(IP.get_local_addresses())
	var best := pick_lan(IP.get_local_interfaces())
	if best != "":
		if out.has(best):
			out.remove_at(out.find(best))
		out.insert(0, best)
	return out


## The address a partner on the same Wi-Fi types to join: the IPv4 LAN address of the real network adapter
## (Wi-Fi first, then Ethernet), not a virtual one (WSL/Hyper-V "vEthernet", VirtualBox, VMware, Bluetooth),
## which also have 192.168.x addresses but are unreachable from another PC. "" when there is none.
## `ifaces`: IP.get_local_interfaces() ([{friendly, addresses}]).
static func pick_lan(ifaces: Array) -> String:
	var best := ""
	var best_score := -1
	for i in ifaces:
		var fname := str(i.get("friendly", "")).to_lower()
		if fname.begins_with("vethernet") or fname.contains("virtual") or fname.contains("vmware") \
				or fname.contains("bluetooth") or fname.contains("loopback") or fname.contains("hyper-v"):
			continue
		var score := 3 if fname.begins_with("wi-fi") or fname.contains("wireless") or fname.contains("wlan") \
			else (2 if fname.begins_with("ethernet") else 1)
		for a in i.get("addresses", []):
			var ip := str(a)
			if address_kind(ip) == "lan" and score > best_score:
				best = ip
				best_score = score
	return best


## LAN first (192.168.x, 10.x, 172.16-31.x: what a partner on the same Wi-Fi types), then Tailscale (100.x),
## then anything else; IPv6, loopback and link-local are left out.
static func order_addresses(all: Array) -> PackedStringArray:
	var lan: PackedStringArray = []
	var ts: PackedStringArray = []
	var other: PackedStringArray = []
	for a in all:
		var ip := str(a)
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if address_kind(ip) == "lan":
			lan.append(ip)
		elif address_kind(ip) == "tailscale":
			ts.append(ip)
		else:
			other.append(ip)
	return lan + ts + other


## "lan" (a private home network address), "tailscale" (100.64-127.x) or "other".
static func address_kind(ip: String) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return "other"
	var a := int(p[0])
	var b := int(p[1])
	if a == 192 and b == 168 or a == 10 or a == 172 and b >= 16 and b <= 31:
		return "lan"
	if a == 100 and b >= 64 and b <= 127:
		return "tailscale"
	return "other"


## "Same Wi-Fi: 192.168.1.5   Tailscale: 100.80.1.2" for the title screen and the host's banner.
static func describe_addresses(ips: PackedStringArray) -> String:
	if ips.is_empty():
		return "no network"
	var parts: PackedStringArray = []
	for ip in ips:
		var k := address_kind(ip)
		parts.append(("Same Wi-Fi: " if k == "lan" else ("Tailscale: " if k == "tailscale" else "")) + ip)
	return "   ".join(parts)


func _on_connected() -> void:
	_join_timer = null
	connected.emit()


func _on_join_timeout(timer: SceneTreeTimer) -> void:
	if timer != _join_timer:
		return
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer \
			and multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		_fail(_unreachable())


func _fail(reason: String) -> void:
	leave()
	connection_failed.emit(reason)


func _on_server_closed() -> void:
	var on_purpose := left_on_purpose(1)
	leave()
	server_closed.emit(on_purpose)
