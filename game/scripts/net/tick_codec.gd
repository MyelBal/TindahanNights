class_name TickCodec
extends RefCounted
## The network tick's packet (NetFeed, docs/NETCODE.md): one small binary message a tick in each direction
## instead of one engine sync message per player and per creature, each on its own timer (on a 144 Hz screen
## that was a packet almost every frame, and a relay charges for every packet).
##
## Layout, little endian:
##   head      u8 version, u32 sender physics frame, u32 sender ms, u32 echo ms, u16 hold ms
##   players   u8 count, then each: u32 peer id, 3 f32 position, u16 yaw, s16 pitch, u8 flags
##             (MOVING, GHOST), and 3 f32 tower ghost position when GHOST is set
##   creatures u8 count, then each: u32 id, 3 f32 position, u16 yaw
## `echo` is the newest sender ms this machine heard from the other one and `hold` how long it held it, so
## the other machine reads its round trip as now - echo - hold (the timestamp echo of TCP and QUIC).
## decode() fails closed: a wrong version, a count over the limits, a size that does not add up exactly or a
## value that is not finite returns {}.

const VERSION := 1
const MAX_PLAYERS := 8
## Per packet: more go round-robin over later ticks (NetFeed). 56 keeps the fullest packet (two players with
## tower ghosts, 56 creatures: 1091 B) inside one ~1200 B datagram, under the Tailscale tunnel's 1280 B MTU: an
## unreliable message ENet has to split is lost whole when any piece is (round 6 network check; 64 made 1219 B).
const MAX_CREATURES := 56
const MOVING := 1
const GHOST := 2
const HEAD := 15
const PLAYER := 21
const GHOST_EXTRA := 12
const CREATURE := 18
const PITCH_RANGE := PI / 2.0


## `players`: [[peer id, position, yaw, pitch, moving, ghost position or Vector3.INF], ...];
## `creatures`: [[id, position, yaw], ...].
static func encode(frame: int, t_ms: int, echo_ms: int, hold_ms: int, players: Array, creatures: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(VERSION)
	b.put_u32(frame & 0xffffffff)
	b.put_u32(t_ms & 0xffffffff)
	b.put_u32(echo_ms & 0xffffffff)
	b.put_u16(clampi(hold_ms, 0, 0xffff))
	b.put_u8(mini(players.size(), MAX_PLAYERS))
	for i in mini(players.size(), MAX_PLAYERS):
		var p: Array = players[i]
		var ghost: Vector3 = p[5]
		b.put_u32(int(p[0]))
		_put_vec(b, p[1])
		b.put_u16(_yaw16(float(p[2])))
		b.put_16(roundi(clampf(float(p[3]) / PITCH_RANGE, -1.0, 1.0) * 32767.0))
		b.put_u8((MOVING if bool(p[4]) else 0) | (GHOST if ghost.is_finite() else 0))
		if ghost.is_finite():
			_put_vec(b, ghost)
	b.put_u8(mini(creatures.size(), MAX_CREATURES))
	for i in mini(creatures.size(), MAX_CREATURES):
		var c: Array = creatures[i]
		b.put_u32(int(c[0]))
		_put_vec(b, c[1])
		b.put_u16(_yaw16(float(c[2])))
	return b.data_array


## {frame, t, echo, hold, players, creatures} in encode()'s shapes, or {} when the packet is not one.
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < HEAD + 2 or data[0] != VERSION:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.seek(1)
	var out := {"frame": b.get_u32(), "t": b.get_u32(), "echo": b.get_u32(), "hold": b.get_u16(),
		"players": [], "creatures": []}
	var np := b.get_u8()
	if np > MAX_PLAYERS:
		return {}
	for i in np:
		if b.get_position() + PLAYER > data.size():
			return {}
		var id := b.get_u32()
		var pos := _get_vec(b)
		var yaw := b.get_u16() / 65536.0 * TAU
		var pitch := b.get_16() / 32767.0 * PITCH_RANGE
		var flags := b.get_u8()
		var ghost := Vector3.INF
		if flags & ~(MOVING | GHOST) != 0 or id == 0 or not pos.is_finite():
			return {}
		if flags & GHOST:
			if b.get_position() + GHOST_EXTRA > data.size():
				return {}
			ghost = _get_vec(b)
			if not ghost.is_finite():
				return {}
		out.players.append([id, pos, yaw, pitch, flags & MOVING != 0, ghost])
	if b.get_position() + 1 > data.size():
		return {}
	var nc := b.get_u8()
	if nc > MAX_CREATURES or b.get_position() + nc * CREATURE != data.size():
		return {}
	for i in nc:
		var id := b.get_u32()
		var pos := _get_vec(b)
		var yaw := b.get_u16() / 65536.0 * TAU
		if not pos.is_finite():
			return {}
		out.creatures.append([id, pos, yaw])
	return out


static func _put_vec(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_vec(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())


static func _yaw16(yaw: float) -> int:
	return roundi(fposmod(yaw, TAU) / TAU * 65536.0) & 0xffff
