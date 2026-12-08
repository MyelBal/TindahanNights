class_name TierInsideWatch
extends Node
## Plays the "first step inside" sweep for THIS device's player, once per store tier: when they are standing in the
## new store in a calm phase with nothing else on screen. Remembered in the device's settings, never in the save
## (a joined player has no say in the host's save, and each of them should see it).

const SECTION := "story_seen"
const CALM_PHASES := ["day", "summary", "dawn"]
const EVERY := 0.4

var world: Node
var _wait := 0.0


static func key(tier: int) -> String:
	return "tier_in_%d" % tier


## Is the sweep due? Pure (tested): a grown store, a calm phase, standing inside it, not seen on this device.
static func due(tier: int, phase: String, at: Vector3, seen: bool) -> bool:
	if seen or tier < 2 or tier > 5 or not phase in CALM_PHASES:
		return false
	return at.y < 3.0 and StoreLayout.footprint(tier).has_point(Vector2(at.x, at.z))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var gs := get_node_or_null("/root/GameState")
	var game := get_node_or_null("/root/Game")
	if gs == null or game == null or not is_instance_valid(world) or not bool(world.get("_in_game")) or Cutscene.is_playing():
		return
	var me = world.get("_me")
	var ui = world.get("_store_ui")
	if not is_instance_valid(me) or (is_instance_valid(ui) and ui.has_modal()):
		return
	var tier := int((gs.s as Dictionary).get("store_tier", 1))
	var cfg := ConfigFile.new()
	var seen: bool = cfg.load(str(game.call("_path"))) == OK and bool(cfg.get_value(SECTION, key(tier), false))
	if not due(tier, str(gs.s.get("phase", "")), (me as Node3D).global_position, seen):
		return
	if Cutscene.play(world, StoryScenes.spec("tier_in", gs.s)) != null:
		game.call("_save", SECTION, key(tier), true)
