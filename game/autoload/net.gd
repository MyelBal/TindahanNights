extends Node
## All networking goes through here, so the peer type (ENet today, relay/WebRTC later)
## can change without touching gameplay code.

signal connected
signal connection_failed(reason: String)
signal peer_joined(id: int)
signal peer_left(id: int)
signal server_closed

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 2
const JOIN_TIMEOUT_SEC := 5.0

var _join_timer: SceneTreeTimer


func _ready() -> void:
	multiplayer.peer_connected.connect(func(id: int) -> void: peer_joined.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail("Could not reach host"))
	multiplayer.server_disconnected.connect(_on_server_closed)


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


func host(port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_join_timer = get_tree().create_timer(JOIN_TIMEOUT_SEC)
	_join_timer.timeout.connect(_on_join_timeout.bind(_join_timer))
	return OK


## Offline play: the local player is the "host" with id 1.
func solo() -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func leave() -> void:
	_join_timer = null
	var p := multiplayer.multiplayer_peer
	if p != null and not (p is OfflineMultiplayerPeer):
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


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
		_fail("Could not reach the host (timed out). Same Wi-Fi? On the host PC: network set to Private, and Tindahan Nights allowed in the firewall.")


func _fail(reason: String) -> void:
	leave()
	connection_failed.emit(reason)


func _on_server_closed() -> void:
	leave()
	server_closed.emit()
