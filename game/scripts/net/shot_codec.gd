class_name ShotCodec
extends RefCounted
## Compact gunfire messages (docs/NETCODE.md "Shots"). User test 2026-11-27 round 6: with many creatures the
## guest held fire and saw no bullets and no hit feedback while the host saw her shooting. Every pellet was a
## replicated node (a reliable spawn and despawn to every peer), so her own rounds showed a round trip late,
## or never during a relay stall, and auto fire flooded the link. Now the shooter draws its own rounds at once,
## the host simulates the damaging ones without replicating them, and only these small messages travel:
##
##   shot  (host -> other peers, unreliable): u32 shooter, 3 f32 origin, 3 s16 unit direction, u8 gun index
##         (GunRules.ORDER), u8 level, u16 seed. The seed picks the pellet pattern, so every screen draws the
##         same pellets the host simulates.
##   hits  (host -> the shooter, unreliable, one packet per frame): u8 count, then each: 3 f32 where it landed,
##         u16 damage, u8 zone (ZONES), u8 flags (KILLED), u16 seed of the shot.
## decode_*() fail closed: a wrong size, an unknown gun or zone, a level out of range, a value that is not
## finite or a direction that is not a unit vector returns {} / [].

const SHOT_SIZE := 26
const HIT_SIZE := 18
const MAX_HITS := 64          # 1 + 64 * 18 = 1153 B: under the ~1200 B a packet may carry unsplit
const ZONES := ["", "head", "body", "legs"]
const KILLED := 1


static func encode_shot(shooter: int, origin: Vector3, dir: Vector3, gun: String, level: int, seed: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(shooter & 0xffffffff)
	_put_vec(b, origin)
	var d := dir.normalized()
	for v in [d.x, d.y, d.z]:
		b.put_16(roundi(clampf(v, -1.0, 1.0) * 32767.0))
	b.put_u8(maxi(0, GunRules.ORDER.find(gun)))
	b.put_u8(clampi(level, 1, GunRules.MAX_LEVEL))
	b.put_u16(seed & 0xffff)
	return b.data_array


## {shooter, origin, dir, gun, level, seed}, or {} when the bytes are not a shot.
static func decode_shot(data: PackedByteArray) -> Dictionary:
	if data.size() != SHOT_SIZE:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var shooter := b.get_u32()
	var origin := _get_vec(b)
	var dir := Vector3(b.get_16(), b.get_16(), b.get_16()) / 32767.0
	var gi := b.get_u8()
	var level := b.get_u8()
	var seed := b.get_u16()
	if not origin.is_finite() or absf(dir.length() - 1.0) > 0.01 or gi >= GunRules.ORDER.size() \
			or level < 1 or level > GunRules.MAX_LEVEL:
		return {}
	return {"shooter": shooter, "origin": origin, "dir": dir.normalized(), "gun": GunRules.ORDER[gi], "level": level, "seed": seed}


## `hits`: [[at, damage, zone, killed, seed], ...]; at most MAX_HITS are written (the caller sends the rest next).
static func encode_hits(hits: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var n := mini(hits.size(), MAX_HITS)
	b.put_u8(n)
	for i in n:
		var h: Array = hits[i]
		_put_vec(b, h[0])
		b.put_u16(clampi(int(h[1]), 0, 0xffff))
		b.put_u8(maxi(0, ZONES.find(str(h[2]))))
		b.put_u8(KILLED if bool(h[3]) else 0)
		b.put_u16(int(h[4]) & 0xffff)
	return b.data_array


## The hits in encode_hits()'s shape, or [] when the bytes are not a hits message.
static func decode_hits(data: PackedByteArray) -> Array:
	if data.is_empty() or data[0] > MAX_HITS or data.size() != 1 + data[0] * HIT_SIZE:
		return []
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var out := []
	for i in b.get_u8():
		var at := _get_vec(b)
		var dmg := b.get_u16()
		var zi := b.get_u8()
		var flags := b.get_u8()
		var seed := b.get_u16()
		if not at.is_finite() or zi >= ZONES.size() or flags > KILLED:
			return []
		out.append([at, dmg, ZONES[zi], flags == KILLED, seed])
	return out


static func _put_vec(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_vec(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())
