class_name InviteCode
extends RefCounted
## What the host sends their partner to join over the internet (user: "making this available online not just
## LAN"): the host's internet address, the port and the room secret packed into 16 letters and digits shown as
## "K7QM-2D9X-4HRT-0BCA". One thing to copy and paste, and whoever merely finds the open port cannot join:
## the host checks the secret (JoinGuard).

## Crockford base32: no I, L, O or U, so a code read aloud or retyped is not misread; parse() takes the
## look-alikes (O for 0, I and L for 1) anyway.
const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SECRET_LEN := 4
const BYTES := 10   # 4 address + 2 port + 4 secret = 80 bits = exactly 16 characters
const LEN := 16


## "" when the address is not plain IPv4, the port is out of range or the secret is the wrong size.
static func make(ip: String, port: int, secret: PackedByteArray) -> String:
	var parts := ip.split(".")
	if parts.size() != 4 or port < 1 or port > 65535 or secret.size() != SECRET_LEN:
		return ""
	var b := PackedByteArray()
	for p in parts:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return ""
		b.append(int(p))
	b.append(port >> 8)
	b.append(port & 255)
	b.append_array(secret)
	var out := ""
	var bits := 0
	var nbits := 0
	for byte in b:
		bits = (bits << 8) | byte
		nbits += 8
		while nbits >= 5:
			nbits -= 5
			out += ALPHABET[(bits >> nbits) & 31]
		bits &= (1 << nbits) - 1
	return "-".join([out.substr(0, 4), out.substr(4, 4), out.substr(8, 4), out.substr(12, 4)])


## Typed or pasted text in the canonical form: upper case, no dashes or spaces, look-alike letters mapped.
static func normalize(text: String) -> String:
	return text.strip_edges().to_upper().replace("-", "").replace(" ", "") \
		.replace("O", "0").replace("I", "1").replace("L", "1")


## The join box takes a code or a plain address: a code has no dots or colons and 16 characters.
static func looks_like(text: String) -> bool:
	return not text.contains(".") and not text.contains(":") and normalize(text).length() == LEN


## {ok, host, port, secret, error}. Anything off fails closed with a message for the join screen.
static func parse(text: String) -> Dictionary:
	var out := {"ok": false, "host": "", "port": 0, "secret": PackedByteArray(), "error": ""}
	var t := normalize(text)
	if t.length() != LEN:
		out.error = "An invite code has 16 letters and numbers, like K7QM-2D9X-4HRT-0BCA."
		return out
	var b := PackedByteArray()
	var bits := 0
	var nbits := 0
	for c in t:
		var v := ALPHABET.find(c)
		if v == -1:
			out.error = "That code has a letter codes never use (%s): check it was copied whole." % c
			return out
		bits = (bits << 5) | v
		nbits += 5
		if nbits >= 8:
			nbits -= 8
			b.append((bits >> nbits) & 255)
		bits &= (1 << nbits) - 1
	var port := (b[4] << 8) | b[5]
	if b[0] == 0 or port == 0:
		out.error = "That invite code is not a real one: copy it again from your partner's Host screen."
		return out
	out.host = "%d.%d.%d.%d" % [b[0], b[1], b[2], b[3]]
	out.port = port
	out.secret = b.slice(6, 10)
	out.ok = true
	return out
