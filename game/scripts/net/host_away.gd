class_name HostAway
extends Node
## The hosting phone left the screen (a call, the home button). Android stops its game loop, so the guest is told
## first, both games hold, and the host says when it is back. A child of Net (the RPCs need the same path on both).
##
## Nobody can be left stuck: a host that is back always lets go; the guest can leave at any time, and after
## WAIT_MS gets the usual reconnect screen (which is also what a host app the OS killed leads to). Only the host
## can hold the game: a guest phone that leaves changes nothing for the host.
##
## Test flag --fake-away=T:D: leave the screen T seconds after the start and come back D seconds later.

signal came_back(who: String)
signal gave_up
signal leave_pressed

const WAIT_MS := 60000
## While held, neither side may time the silent link out before the guest's own WAIT_MS is over.
const PATIENT_MIN_MS := 75000
const PATIENT_MAX_MS := 90000
## The host stays patient this long after it is back: what it sent before it left has to be answered first.
const SETTLE_SEC := 5.0

var _host_held := false
var _since_ms := -1   # guest: when the host stepped away (-1: it has not)
var _who := ""
var _layer: CanvasLayer
var _leave: Button


static func should_tell(is_server: bool, peers: int) -> bool:
	return is_server and peers > 0


static func waited_out(since_ms: int, now_ms: int) -> bool:
	return since_ms >= 0 and now_ms - since_ms >= WAIT_MS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().server_closed.connect(func(_on_purpose: bool) -> void: _let_go())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fake-away="):
			var t := a.trim_prefix("--fake-away=").split(":")
			get_tree().create_timer(float(t[0])).timeout.connect(step_away)
			get_tree().create_timer(float(t[0]) + float(t[1])).timeout.connect(come_back)


func holding() -> bool:
	return _host_held or _since_ms >= 0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			step_away()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			come_back()


func step_away() -> void:
	var enet := _enet()
	if _host_held or enet == null or not should_tell(multiplayer.is_server(), multiplayer.get_peers().size()):
		return
	_host_held = true
	_set_patient(true)
	_stepped_away.rpc(get_node("/root/Game").my_name)
	enet.host.flush()   # the loop stops after this notification: send it now or never
	get_tree().paused = true
	print("AWAY host stepped away: game held")


func come_back() -> void:
	if not _host_held:
		return
	_host_held = false
	get_tree().paused = false
	var enet := _enet()
	if enet != null:
		_came_back.rpc()
		enet.host.flush()
	get_tree().create_timer(SETTLE_SEC).timeout.connect(func() -> void:
		if not _host_held:
			_set_patient(false))
	print("AWAY host is back: game released")


@rpc("authority", "call_remote", "reliable")
func _stepped_away(raw_name: String) -> void:
	_who = NameRules.shown(raw_name, "Your partner")
	_since_ms = Time.get_ticks_msec()
	_set_patient(true)
	_show()
	get_tree().paused = true
	print("AWAY the host stepped away: waiting")


@rpc("authority", "call_remote", "reliable")
func _came_back() -> void:
	if _since_ms < 0:
		return
	_let_go()
	_set_patient(false)
	print("AWAY the host is back")
	came_back.emit(_who)


func _process(_delta: float) -> void:
	if not holding():
		return
	get_tree().paused = true   # (the pause menu's Resume would otherwise let the held game run)
	if waited_out(_since_ms, Time.get_ticks_msec()):
		print("AWAY waited %d s: reconnect or leave" % (WAIT_MS / 1000))
		_let_go()
		gave_up.emit()


## Drop the guest's message and let the game run (the host's own hold ends only in come_back).
func _let_go() -> void:
	if _since_ms < 0:
		return
	_since_ms = -1
	if _layer != null:
		_layer.visible = false
	get_tree().paused = false


func _enet() -> ENetMultiplayerPeer:
	var p := multiplayer.multiplayer_peer
	return p as ENetMultiplayerPeer if p is ENetMultiplayerPeer \
			and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED else null


func _set_patient(on: bool) -> void:
	var enet := _enet()
	if enet == null:
		return
	for id in multiplayer.get_peers():
		var peer := enet.get_peer(id)
		if peer == null:
			continue
		if on:
			peer.set_timeout(get_parent().PEER_TIMEOUT_LIMIT, PATIENT_MIN_MS, PATIENT_MAX_MS)
		else:
			peer.set_timeout(get_parent().PEER_TIMEOUT_LIMIT, get_parent().PEER_TIMEOUT_MIN_MS,
					get_parent().PEER_TIMEOUT_MAX_MS)


func _show() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 125   # over every panel and cutscene: the game under it is not running
		add_child(_layer)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.65)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		_layer.add_child(dim)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 24)
		dim.add_child(box)
		var line := UiKit.label("", 28, UiKit.CREAM, false)
		line.name = "Line"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
		_leave = UiKit.button("Leave the game", UiKit.CREAM, "sm")
		_leave.custom_minimum_size = Vector2(300, TouchRules.TAP_MIN)
		_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_leave.pressed.connect(func() -> void:
			_leave.disabled = true   # a double tap leaves once
			_let_go()
			leave_pressed.emit())
		box.add_child(_leave)
	_leave.disabled = false
	(_layer.find_child("Line", true, false) as Label).text = "%s stepped away. The night waits." % _who
	_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
