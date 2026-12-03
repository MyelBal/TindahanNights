class_name LanRules
extends RefCounted
## Finding the partner's game on the same Wi-Fi without typing an address (version 1 plays on one network
## only). A joining game asks the whole network on LAN_PORT ("is anyone hosting Tindahan Nights?"); a hosting
## game answers with its port, its player's name, the day and the game version. An answer only says where to
## connect: the join itself still passes Net's check (a home-network address needs no code). Pure, so the
## packet format and the checks are tested headless (LanBeacon does the sending).

const LAN_PORT := 7778
const ASK := "TNLAN1?"
const REPLY_TAG := "TNLAN1"
## Longest answer read; anything longer is not ours (fail closed).
const MAX_REPLY := 160
## The host answers at most this many asks a second (a broken or hostile device cannot make it flood).
const MAX_REPLIES_PER_SEC := 20


## The game's version (project.godot application/config/version): both games must match to play.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


## The host's answer: "TNLAN1|port|day|version|name" (the name last: it is the only free text).
static func reply(port: int, day: int, ver: String, name: String) -> PackedByteArray:
	var safe := NameRules.clean(name).replace("|", " ")
	return ("%s|%d|%d|%s|%s" % [REPLY_TAG, port, maxi(0, day), ver.replace("|", ""), safe]).to_utf8_buffer()


## A received answer from `ip`, or {} when it is not a well-formed answer from this network:
## {ip, port, day, version, name, same_version}.
static func parse_reply(data: PackedByteArray, ip: String) -> Dictionary:
	if data.is_empty() or data.size() > MAX_REPLY or not JoinGuard.trusted_network(ip) or ip.begins_with("100."):
		return {}
	var parts := data.get_string_from_utf8().split("|")
	if parts.size() != 5 or parts[0] != REPLY_TAG:
		return {}
	if not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return {}
	var port := int(parts[1])
	var day := int(parts[2])
	var ver := parts[3].strip_edges()
	if port < 1 or port > 65535 or day < 0 or ver == "" or ver.length() > 24:
		return {}
	return {"ip": JoinGuard.plain(ip), "port": port, "day": day, "version": ver,
		"name": NameRules.clean(parts[4]), "same_version": ver == version()}


## Where to send the ask: the whole-network broadcast, and each of this device's networks' own broadcast
## address (some routers drop the first). `ips`: this device's IPv4 addresses.
static func broadcast_targets(ips: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = ["255.255.255.255"]
	for ip in ips:
		var p := ip.split(".")
		if p.size() == 4 and NetLanKind.is_lan(ip):
			var b := "%s.%s.%s.255" % [p[0], p[1], p[2]]
			if not out.has(b):
				out.append(b)
	return out


## Every other address of `ip`'s /24 network: asked one by one once, for the networks (some phone hotspots,
## mesh Wi-Fi) that drop broadcasts. Empty when `ip` is not a home-network address.
static func sweep_targets(ip: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var p := ip.split(".")
	if p.size() != 4 or not NetLanKind.is_lan(ip):
		return out
	for i in range(1, 255):
		var t := "%s.%s.%s.%d" % [p[0], p[1], p[2], i]
		if t != ip:
			out.append(t)
	return out


## The join box's text for a found host: the address, with the port only when it is not the usual one.
static func address_for(host: Dictionary, default_port: int) -> String:
	var ip := str(host.get("ip", ""))
	return ip if int(host.get("port", default_port)) == default_port else "%s:%d" % [ip, int(host.port)]
