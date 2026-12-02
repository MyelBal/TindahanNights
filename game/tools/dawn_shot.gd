extends Node
## Dev tool: shows the dawn screen over a made-up night and saves PNGs, for looking at the report and the voice
## from below (OmenBanner) without playing to a dawn. Uses the --testsave save path: the real save is untouched.
## Usage: Godot --path game res://tools/dawn_shot.tscn -- ABS_OUT_PREFIX [omen_id] --testsave
## (a scene, not -s: the dawn screen needs the autoloads)
##   omen_id: first, kapre, aswang, king (default kapre), or none. Writes PREFIX_omen.png (the line fully
##   shown) and PREFIX_after.png (the report once the line has gone). The night is a wrecked one so the
##   bayanihan line shows too; in play a line only comes after a night the store survived (OmenRules.due).

var _out := ""
var _t := 0.0
var _shot := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 and not args[0].begins_with("--") else "user://dawn_shot"
	var id := args[1] if args.size() > 1 and not args[1].begins_with("--") else "kapre"
	var s: Dictionary = GameState.s
	s.money = 312
	s.day = 6
	s.night = {"wave": 10, "waves": 10, "kills": 141, "bounty": 1180, "damage": 250, "destroyed": true,
		"by_type": {"walker": 60, "duwende": 30, "runner": 25, "flyer": 10, "brute": 15, "boss_kapre": 1},
		"repair": 156, "repair_hp": 250, "house_damage": 40, "houses_lost": 0, "house_repair": 0, "bayanihan": 384}
	for o in OmenRules.OMENS.boss_sitan:
		if o.id == id:
			s.night.omen = str(o.text)
	add_child(DawnScreen.new())


func _process(delta: float) -> void:
	_t += delta
	var at := [4.6, OmenRules.SHOW_SEC + 0.6]   # the whole line is up by 4.4 s; it is gone at SHOW_SEC
	if _shot < at.size() and _t >= float(at[_shot]):
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s_%s.png" % [_out, ["omen", "after"][_shot]])
		_shot += 1
	if _shot >= at.size():
		get_tree().quit()
