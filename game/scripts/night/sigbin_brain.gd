class_name SigbinBrain
extends CreatureBrain
## The Sigbin is the one you do not see: its body is hidden and only the ember eyes float in the dark.
## Walk up to it, shoot the eyes, light it with a Parol Beacon, or fight near the store. Every peer works the look out from its own copy;
## only the host's `veiled` flag (towers skip a veiled one) matters to the fight.

const SEE_PLAYER := 7.0   # m: a living player this close sees it
const SEE_HIT := 2.5      # s after a hit
const SEE_STORE := 10.0   # m from the store: towers always get a fair shot
const LINGER := 1.0       # s it stays seen after the last reason ends
const THINK := 0.2

var _since_hit := 99.0
var _linger := LINGER
var _seen := true         # starts revealed
var _drawn := true        # what the meshes show
var _stamp := 0           # msec of the last look: host_step and animate share one, so they never disagree
var _last_flash := 0.0


## Is it seen right now? Pure: the five reasons of the design.
static func revealed(player_d: float, since_hit: float, burning: bool, store_d: float, lit := false) -> bool:
	return player_d < SEE_PLAYER or since_hit < SEE_HIT or burning or store_d < SEE_STORE or lit


## Does a tower `d` flat metres off light it? Only a Parol that is up and awake.
static func lights(type: String, d: float, reach: float, up: bool, status: Dictionary) -> bool:
	return type == "parol" and d <= reach and up 		and float(status.get("stun", 0.0)) <= 0.0 and float(status.get("sleep", 0.0)) <= 0.0


## Every peer, from its own copy of the towers.
func _lit() -> bool:
	for tw in towers_within(z.global_position, 0.0, INF):
		var d := Vector2(tw.global_position.x - z.global_position.x, tw.global_position.z - z.global_position.z).length()
		if lights(tw.type, d, float(tw._st.get("range", 0.0)), tw.lift >= 0.98, tw.status):
			return true
	return false


func host_step(_delta: float) -> bool:
	_refresh()
	z.veiled = not _seen
	return false


func animate(delta: float) -> void:
	super.animate(delta)
	if z._flash > _last_flash:   # a fresh hit (Zombie.show_hit runs on every peer) restarts the clock
		_since_hit = 0.0
	_last_flash = z._flash
	_since_hit += delta
	_refresh()
	if _seen != _drawn:
		_drawn = _seen
		for mi: MeshInstance3D in z._mats:
			if is_instance_valid(mi):
				mi.visible = _seen
		_puff()


## Looks again at most every THINK seconds. Seen while any reason holds, and LINGER after the last one.
func _refresh() -> void:
	var now_ms := Time.get_ticks_msec()
	var dt := float(now_ms - _stamp) / 1000.0
	if dt < THINK:
		return
	_stamp = now_ms
	var near := 99.0
	for p in living_players():
		near = minf(near, Vector2(p.global_position.x - z.global_position.x, p.global_position.z - z.global_position.z).length())
	var store := z.store_pos if z.store_pos != Vector3.ZERO else _trunk_end()
	var sd := Vector2(store.x - z.global_position.x, store.z - z.global_position.z).length()
	if revealed(near, _since_hit, z._burn_t > 0.0 or z._burn_vis > 0.0, sd, _lit()):
		_linger = LINGER
	else:
		_linger = maxf(0.0, _linger - dt)
	_seen = _linger > 0.0


## A client has no store_pos: the south trunk's last point stands in for it.
static func _trunk_end() -> Vector3:
	var p := LaneMap.path("south_w")
	return p[p.size() - 1] if p.size() > 0 else Vector3.ZERO


func _puff() -> void:
	if not z.is_inside_tree():
		return
	var host := z.get_tree().current_scene
	if host == null:
		return
	var bits := FxKit.bits(Color("8c8794"), 8)
	host.add_child(bits)
	bits.global_position = z.global_position + Vector3(0, 0.6, 0)
	FxKit.play(bits, 0.5)
