class_name JoinGuard
extends RefCounted
## The host's door check for everyone who connects. Once the port is open to the internet anyone who finds it
## can knock, so a partner from outside the home network must send the room secret from the invite code. Raw
## address joins from the same Wi-Fi or Tailscale need no code, as before. An address that sends a wrong secret
## MAX_FAILS times is turned away for BLOCK_SEC, so the secret cannot be guessed by trying.

const MAX_FAILS := 5
const BLOCK_SEC := 60.0
const MAX_TRACKED := 256   # addresses remembered at once: a flood of strangers cannot grow it without end

var _fails := {}   # remote address -> [failures, time of the first one]


## Equal bytes, compared in time that does not depend on where they differ (a timing difference would leak
## how much of a guess was right).
static func same(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return false
	var diff := 0
	for i in a.size():
		diff |= a[i] ^ b[i]
	return diff == 0


## The address without the IPv6 wrapper ENet may report for an IPv4 peer ("::ffff:192.168.1.5").
static func plain(ip: String) -> String:
	return ip.trim_prefix("::ffff:")


## The same home network or Tailscale: a raw-address join from there needs no code. Anything else, including
## an address in a form we do not read, is outside (fail closed).
static func trusted_network(ip: String) -> bool:
	var p := plain(ip).split(".")
	if p.size() != 4:
		return false
	for part in p:
		if not part.is_valid_int():
			return false
	var a := int(p[0])
	var b := int(p[1])
	return a == 127 or a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) \
		or (a == 100 and b >= 64 and b <= 127)


func blocked(ip: String, now: float) -> bool:
	var f: Array = _fails.get(plain(ip), [])
	if f.is_empty():
		return false
	if now - float(f[1]) >= BLOCK_SEC:
		_fails.erase(plain(ip))
		return false
	return int(f[0]) >= MAX_FAILS


## Let this partner in? `sent` is the secret they sent (empty for a raw-address join), `secret` this room's.
func admits(ip: String, sent: PackedByteArray, secret: PackedByteArray, now: float) -> bool:
	if blocked(ip, now):
		return false
	if not sent.is_empty():
		if not secret.is_empty() and same(sent, secret):
			_fails.erase(plain(ip))
			return true
	elif trusted_network(ip):
		return true
	_fail(plain(ip), now)
	return false


func _fail(ip: String, now: float) -> void:
	if not _fails.has(ip) and _fails.size() >= MAX_TRACKED:
		for k in _fails.keys():   # drop the ones whose window is over before refusing to remember more
			if now - float(_fails[k][1]) >= BLOCK_SEC:
				_fails.erase(k)
		if _fails.size() >= MAX_TRACKED:
			_fails.erase(_fails.keys()[0])
	var f: Array = _fails.get(ip, [0, now])
	f[0] = int(f[0]) + 1
	_fails[ip] = f


func tracked() -> int:
	return _fails.size()
