class_name FinalSkipHold
extends Control
## "Hold to skip" over the final boss's speech, bottom right: any key, gamepad button or finger held HOLD_SEC.
## A tap does nothing, and neither does what was already down when the hint appeared or the mouse: hands are on
## the fire button when he arrives. It only sends this player's vote; the host decides (FinalBossRules.vote_skip).
## No autoload by name here: tests compile this file.

signal held   # once, this player's vote

const HOLD_SEC := 0.8
const SHOW_AT := 1.0   # seconds into the scene: its opening fades are done, and a key in flight is not a hold
const SIZE := Vector2(360, 56)
const BAR_H := 8.0
const CREAM := Color("e9c6bb")
const GOLD := Color("ffd166")

var voted := false
var voters := 0     # how many of the players have held, from the host's state
var players := 1
var _down := {}     # input id -> true, for presses that began while the hint was up
var _t := 0.0       # how long something has been held
var _age := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE


func armed() -> bool:
	return _age >= SHOW_AT and not voted


func press(id: String) -> void:
	if armed():
		_down[id] = true


func release(id: String) -> void:
	_down.erase(id)
	if _down.is_empty():
		_t = 0.0


## One frame: `blocked` while a menu is over the scene (its keys are the menu's).
func step(delta: float, blocked := false) -> void:
	_age += delta
	if blocked:
		_down.clear()
		_t = 0.0
	if voted or _down.is_empty():
		return
	_t += delta
	if _t >= HOLD_SEC:
		voted = true
		_down.clear()
		held.emit()


func progress() -> float:
	return 1.0 if voted else clampf(_t / HOLD_SEC, 0.0, 1.0)


func text() -> String:
	if voted:
		return "Waiting for your partner... %d/%d" % [voters, players] if players > 1 else "Skipping..."
	return "Hold to skip" if players <= 1 or voters == 0 else "Hold to skip  %d/%d" % [voters, players]


func _input(event: InputEvent) -> void:
	var id := ""
	if event is InputEventKey:
		if (event as InputEventKey).keycode == KEY_ESCAPE or event.is_echo():
			return   # Escape stays the pause menu's
		id = "key%d" % (event as InputEventKey).physical_keycode
	elif event is InputEventJoypadButton:
		id = "pad%d" % (event as InputEventJoypadButton).button_index
	elif event is InputEventScreenTouch:
		id = "finger%d" % (event as InputEventScreenTouch).index
	else:
		return
	if event.is_pressed():
		press(id)
	else:
		release(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:   # the release would never arrive
		_down.clear()
		_t = 0.0


func _draw() -> void:
	if _age < SHOW_AT:
		return
	var font := get_theme_default_font()
	var line := text()
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var x := size.x - w
	draw_string_outline(font, Vector2(x, 28), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color("1a0606"))
	draw_string(font, Vector2(x, 28), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CREAM)
	var track := Rect2(x, 38, w, BAR_H)
	draw_rect(track, Color(CREAM, 0.22))
	draw_rect(Rect2(track.position, Vector2(w * progress(), BAR_H)), GOLD)
