class_name NetLanKind
extends RefCounted
## A private home-network IPv4 address (192.168.x, 10.x, 172.16-31.x): what the same Wi-Fi or a phone's hotspot
## hands out. (Net.address_kind says the same for the Host screen; this one has no autoload behind it, so the
## LAN rules load in tests on their own.)


static func is_lan(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4:
		return false
	for part in p:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return false
	var a := int(p[0])
	var b := int(p[1])
	return a == 192 and b == 168 or a == 10 or a == 172 and b >= 16 and b <= 31
