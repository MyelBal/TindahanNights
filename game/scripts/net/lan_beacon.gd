class_name LanBeacon
extends Node
## The radio behind "find my partner's game on this Wi-Fi" (LanRules has the packet format and the checks).
## Two jobs, one per node:
##   serve(): the hosting game answers asks on LanRules.LAN_PORT, while it waits for a partner.
##   find():  the Join screen asks the network every second and lists who answered (`hosts`, `changed`).
## UDP only says where a game is; joining still goes through Net and its door check. On Android,
## set_broadcast_enabled also takes the Wi-Fi multicast lock, without which the phone drops broadcasts.

signal changed

const ASK_EVERY := 1.0
## A host not heard from for this long left the list (closed, or started playing).
const FORGET_SEC := 3.5
## Packets read per frame at most: a flood cannot stall the game.
const MAX_READS := 32

## find(): "ip:port" -> {ip, port, day, version, name, same_version, seen}
var hosts := {}

var _udp: PacketPeerUDP
var _serving := false
## serve(): returns {port, day, name}, or {} while not answering (a partner is already in).
var _info: Callable
var _ask_t := 0.0
var _swept := false
var _window_start := 0.0
var _replies_in_window := 0


## Answer asks with what `info` returns. False when the port is taken (another copy of the game hosts here):
## the partner then types the address, as before.
func serve(info: Callable) -> bool:
	stop()
	_info = info
	_udp = PacketPeerUDP.new()
	if _udp.bind(LanRules.LAN_PORT) != OK:
		push_warning("LAN beacon: UDP %d busy, the Join screen will not list this game" % LanRules.LAN_PORT)
		_udp = null
		return false
	_udp.set_broadcast_enabled(true)   # Android: the multicast lock, so broadcast asks reach this phone
	_serving = true
	return true


## Start asking the network. Replies fill `hosts`.
func find() -> bool:
	stop()
	_udp = PacketPeerUDP.new()
	if _udp.bind(0) != OK:
		_udp = null
		return false
	_udp.set_broadcast_enabled(true)
	_ask_t = ASK_EVERY   # ask on the first frame
	return true


func stop() -> void:
	if _udp != null:
		_udp.close()
		_udp = null
	_serving = false
	_swept = false
	if not hosts.is_empty():
		hosts.clear()
		changed.emit()


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if _udp == null:
		return
	if _serving:
		_answer()
	else:
		_ask(delta)
		_read_replies()


func _answer() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for _i in MAX_READS:
		if _udp.get_available_packet_count() == 0:
			return
		var data := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if data.get_string_from_utf8() != LanRules.ASK or not NetLanKind.is_lan(JoinGuard.plain(ip)):
			continue
		if now - _window_start >= 1.0:
			_window_start = now
			_replies_in_window = 0
		if _replies_in_window >= LanRules.MAX_REPLIES_PER_SEC:
			continue
		var info: Dictionary = _info.call() if _info.is_valid() else {}
		if info.is_empty():
			continue
		_replies_in_window += 1
		_udp.set_dest_address(ip, port)
		_udp.put_packet(LanRules.reply(int(info.port), int(info.day), LanRules.version(), str(info.name)))


func _ask(delta: float) -> void:
	_ask_t += delta
	if _ask_t < ASK_EVERY:
		return
	_ask_t = 0.0
	var ask := LanRules.ASK.to_utf8_buffer()
	var mine := IP.get_local_addresses()
	var lan: PackedStringArray = []
	for a in mine:
		if NetLanKind.is_lan(str(a)):
			lan.append(str(a))
	var targets := LanRules.broadcast_targets(lan)
	if not _swept:   # once: networks that drop broadcasts (some hotspots, mesh Wi-Fi) still answer one by one
		_swept = true
		for ip in lan:
			targets.append_array(LanRules.sweep_targets(ip))
	for t in targets:
		_udp.set_dest_address(t, LanRules.LAN_PORT)
		_udp.put_packet(ask)
	_forget_old()


func _read_replies() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var any := false
	for _i in MAX_READS:
		if _udp.get_available_packet_count() == 0:
			break
		var data := _udp.get_packet()
		var h := LanRules.parse_reply(data, _udp.get_packet_ip())
		if h.is_empty():
			continue
		var key := "%s:%d" % [h.ip, h.port]
		any = any or not hosts.has(key) or hosts[key].day != h.day or hosts[key].name != h.name
		h.seen = now
		hosts[key] = h
	if any:
		changed.emit()


func _forget_old() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var gone: Array = []
	for k in hosts:
		if now - float(hosts[k].seen) > FORGET_SEC:
			gone.append(k)
	for k in gone:
		hosts.erase(k)
	if not gone.is_empty():
		changed.emit()
