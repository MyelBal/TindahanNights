class_name PetCodec
extends RefCounted
## The pets' state, host -> guests (docs/NETCODE.md "Pets"). User test 2026-11-27 round 6: each screen ran its
## own pet AI, so Queenie stood by the door looking at her on one screen and napped by the shelf on the other.
## Now only the host runs the AI and sends where each pet is and how it holds itself; guests draw that.
##
## Layout, little endian: u32 host ms, u8 count, then each pet (PET bytes):
##   u8 pet index (PetRules.ORDER), 3 f32 position, u16 yaw, s8 head yaw, s8 head pitch (both /127 * PI),
##   s8 body tilt x, s8 body tilt z (/127 * PI), s8 body lift (cm), u8 body height (scale y * 100),
##   u8 flags (HEARTS, ZZZ, GRUMPY).
## decode() fails closed: a wrong size, an unknown pet or a value that is not finite returns {}.

const HEAD := 5
const PET := 22
const HEARTS := 1
const ZZZ := 2
const GRUMPY := 4
const ALL_FLAGS := HEARTS | ZZZ | GRUMPY


## `pets`: [{pid, pos, yaw, head (Vector2: yaw, pitch), tilt (Vector2: x, z), lift, height, flags}, ...].
static func encode(t_ms: int, pets: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(t_ms & 0xffffffff)
	var known := pets.filter(func(p): return PetRules.ORDER.has(str(p.pid)))
	b.put_u8(known.size())
	for p: Dictionary in known:
		b.put_u8(PetRules.ORDER.find(str(p.pid)))
		var pos: Vector3 = p.pos
		b.put_float(pos.x)
		b.put_float(pos.y)
		b.put_float(pos.z)
		b.put_u16(roundi(fposmod(float(p.yaw), TAU) / TAU * 65535.0))
		var head: Vector2 = p.head
		var tilt: Vector2 = p.tilt
		for a in [head.x, head.y, tilt.x, tilt.y]:
			b.put_8(_angle8(a))
		b.put_8(clampi(roundi(float(p.lift) * 100.0), -127, 127))
		b.put_u8(clampi(roundi(float(p.height) * 100.0), 0, 255))
		b.put_u8(int(p.flags) & ALL_FLAGS)
	return b.data_array


## {t, pets} with pets in encode()'s shape (angles back in radians), or {} when the bytes are not one.
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < HEAD or data.size() != HEAD + data[4] * PET:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var t := b.get_u32()
	var out := []
	for i in b.get_u8():
		var idx := b.get_u8()
		var pos := Vector3(b.get_float(), b.get_float(), b.get_float())
		var yaw := float(b.get_u16()) / 65535.0 * TAU
		var hy := float(b.get_8()) / 127.0 * PI
		var hp := float(b.get_8()) / 127.0 * PI
		var tx := float(b.get_8()) / 127.0 * PI
		var tz := float(b.get_8()) / 127.0 * PI
		var lift := float(b.get_8()) / 100.0
		var height := float(b.get_u8()) / 100.0
		var flags := b.get_u8()
		if idx >= PetRules.ORDER.size() or not pos.is_finite() or flags > ALL_FLAGS:
			return {}
		out.append({"pid": PetRules.ORDER[idx], "pos": pos, "yaw": yaw, "head": Vector2(hy, hp), "tilt": Vector2(tx, tz),
			"lift": lift, "height": height, "flags": flags})
	return {"t": t, "pets": out}


static func _angle8(a: float) -> int:
	return clampi(roundi(wrapf(a, -PI, PI) / PI * 127.0), -127, 127)
