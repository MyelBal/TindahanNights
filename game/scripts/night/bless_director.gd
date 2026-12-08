class_name BlessDirector
extends Node
## Deals the night's charm cards (the host decides; every peer has the node so the explosion's rpc path matches).
## "prep": a clean slate. "wave": whatever is still open is picked for its player, then, when a round is due, new cards
## and PICK_SEC + 1 s to choose. "dawn": the cards go. The deadline lives here, not in the state: a timer in the
## snapshot would make it dirty every second, so each screen draws its own bar from when it sees a new offer.

var _gs: Node
var _rng := RandomNumberGenerator.new()
var _left := 0.0


func _init() -> void:
	name = "BlessDirector"   # before it joins the tree: the rpc path must read the same on every peer


func _ready() -> void:
	_rng.randomize()
	_gs = get_node("/root/GameState")
	_gs.event.connect(_on_event)


func _on_event(event_name: String, data: Dictionary) -> void:
	match event_name:
		"prep":
			_forget_angels()
			if _gs.is_host():
				_gs.s["bless"] = BlessRules.fresh()
				_test_charms()
				_gs.touch()
		"wave":
			if not _gs.is_host():
				return
			_auto_all()
			if BlessRules.round_due(_gs.s, int(data.get("wave", 0))):
				BlessRules.open_round(_gs.s, _rng)
				_left = BlessRules.PICK_SEC + 1.0   # a second past the bar: a slow link's last tap still counts
				_gs.host_event("bless_offer", {"n": BlessRules.round_no(_gs.s)})
		"dawn":
			if _gs.is_host() and _gs.s.get("bless", null) is Dictionary:
				(_gs.s.bless as Dictionary)["offer"] = {}
				_gs.touch()


## Test flags --bless=id:2,id and --bless-guest=id: charms held from the start of the night (the look of a fight).
func _test_charms() -> void:
	for seat in BlessRules.SEATS:
		var spec := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bless=" if seat == "host" else "--bless-guest="):
				spec = a.get_slice("=", 1)
		for part in spec.split(",", false):
			var id := part.get_slice(":", 0)
			if BlessRules.CHARMS.has(id):
				if not (_gs.s.bless.got.get(seat, null) is Dictionary):
					_gs.s.bless.got[seat] = {}
				_gs.s.bless.got[seat][id] = clampi(int(part.get_slice(":", 1)) if ":" in part else 1, 1, int(BlessRules.CHARMS[id].max))


func _process(delta: float) -> void:
	if not _gs.is_host() or _left <= 0.0:
		return
	if not _any_open():
		_left = 0.0
		return
	_left -= delta
	if _left <= 0.0:
		_auto_all()


func _any_open() -> bool:
	return not BlessRules.offer(_gs.s, "host").is_empty() or not BlessRules.offer(_gs.s, "guest").is_empty()


## Host: pick for every seat that has not chosen, and tell both screens.
func _auto_all() -> void:
	if not (_gs.s.get("bless", null) is Dictionary):
		return
	for got: Array in BlessRules.auto_all(_gs.s):
		var r: Dictionary = got[1]
		_gs.host_event("bless_got", {"peer": _peer_of(str(got[0])), "id": r.id, "stacks": r.stacks, "auto": true, "synergy": r.synergy})
	_left = 0.0


## The peer id that sits in `seat`: the host is 1; the guest is whoever else is in.
func _peer_of(seat: String) -> int:
	if seat == "host":
		return 1
	for p in _gs.s.get("peers", []):
		if int(p) != 1:
			return int(p)
	return 0


## Every peer: a new night's Guardian Angel is ready again.
func _forget_angels() -> void:
	var me = get_parent().get("_me")
	if me != null and is_instance_valid(me):
		me.set("_angels_used", 0)


## The firecracker's bang, drawn on every screen.
@rpc("authority", "call_local", "unreliable")
func _blast_fx(at: Vector3, r: float) -> void:
	var fx := FxKit.orb("flash", Color("ffb347"), r)
	get_tree().current_scene.add_child(fx)
	fx.global_position = at + Vector3(0, 0.5, 0)
	FxKit.play(fx, 0.25)
	Snd.play(self, "boom", at, -10.0)
