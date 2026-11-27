class_name SnapshotCodec
extends RefCounted
## How the host's state travels to the partner: only the top-level keys that changed since a state the partner
## confirmed (its "base"), compressed. The whole state (4.5 KB, 3+ packets) went out 5-10 times a second before;
## over a Tailscale relay a little slower than that the backlog grew until the partner dropped (user test
## 2026-11-27, reproduced with tools/slow_link.py at 160 kbit/s: 0.08 s -> 20 s round trip, then a disconnect).
## A delta is usually the clock, the spawn timer and the customer queue: well under one packet.
##
## The base scheme is the classic one (Quake 3 / Source): the sender keeps what it sent by sequence number, the
## receiver acknowledges what it applied, and the next delta is taken against the newest acknowledged state. A
## lost packet costs nothing: the next delta is still against a state the receiver has.

const MAX_RAW := 4 * 1024 * 1024   # a decoded payload over this is refused (a damaged or hostile packet)


## Each top-level value as bytes: what deltas compare (one encoding per send, shared by every peer).
static func key_bytes(s: Dictionary) -> Dictionary:
	var out := {}
	for k in s:
		out[k] = var_to_bytes(s[k])
	return out


static func full(s: Dictionary) -> Dictionary:
	return {"f": s}


## The keys of `s` whose bytes differ from `base_kb` ("c"), and the keys gone since ("r").
static func delta(s: Dictionary, now_kb: Dictionary, base_kb: Dictionary) -> Dictionary:
	var c := {}
	for k in now_kb:
		if not base_kb.has(k) or base_kb[k] != now_kb[k]:
			c[k] = s[k]
	var r := []
	for k in base_kb:
		if not now_kb.has(k):
			r.append(k)
	return {"c": c, "r": r}


## [raw size, compressed bytes].
static func pack(payload: Dictionary) -> Array:
	var raw := var_to_bytes(payload)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


## The payload, or {} if the bytes are damaged (fail closed: the caller drops the packet).
static func unpack(raw_size: int, data: PackedByteArray) -> Dictionary:
	if raw_size <= 0 or raw_size > MAX_RAW:
		return {}
	var raw := data.decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != raw_size:
		return {}
	var v = bytes_to_var(raw)
	if not (v is Dictionary) or not (v.has("f") or (v.get("c") is Dictionary and v.get("r") is Array)):
		return {}
	return v


## The new state: the full one, or `base` (left untouched) with the delta applied.
static func apply(base: Dictionary, payload: Dictionary) -> Dictionary:
	if payload.has("f"):
		return payload.f if payload.f is Dictionary else {}
	var out := base.duplicate(true)
	for k in payload.c:
		out[k] = payload.c[k]
	for k in payload.r:
		out.erase(k)
	return out
