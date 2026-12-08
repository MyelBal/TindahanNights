class_name StoryPage
extends RefCounted
## The pause menu's "Our story": the keepsakes, what the neighbours have told so far, and replays of the scenes
## this save has seen. The Monthsary has its own heading: it is a date, not one of the numbered memories.

const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const ROSE := Color("ff9cc2")
const DIM := Color("b9a98a")
## A replay takes the screen: only when nothing can hurt or hurry the player.
const REPLAY_PHASES := ["day", "summary", "dawn"]


## `menu` is the pause menu (it is closed before a replay: solo pauses the tree).
static func fill(page: VBoxContainer, menu: Node) -> void:
	var s: Dictionary = menu.get_tree().root.get_node("GameState").s
	var can_replay := str(s.get("phase", "")) in REPLAY_PHASES
	page.add_child(UiKit.label("THE MONTHSARY ♥", 30, ROSE))
	if MonthsaryRules.hill_seen(s) or MonthsaryRules.seen_here():
		page.add_child(_replay(menu, "monthsary", can_replay))
	else:
		page.add_child(UiKit.label("On December 9, after closing, meet on the hill.", 17, CREAM, false))
	var held := NeighbourRules.keepsakes(s)
	page.add_child(UiKit.label("KEEPSAKES  %d/%d" % [held.size(), NeighbourRules.KEEPSAKES.size()], 26, GOLD))
	for k in NeighbourRules.KEEPSAKES:
		var mine: bool = held.has(k[0])
		page.add_child(UiKit.label(str(k[1]) if mine else "???", 18, CREAM if mine else DIM, false))
	page.add_child(UiKit.label("NEIGHBOURS", 26, GOLD))
	for story in NeighbourRules.STORIES:
		_neighbour(page, story, NeighbourRules.steps(s, story.id))
	var seen: Variant = s.get("story_seen", [])
	if not seen is Array:
		return
	var scenes: Array = (seen as Array).filter(func(id: Variant) -> bool: return StoryScenes.display_name(str(id)) != "")
	if scenes.is_empty():
		return
	page.add_child(UiKit.label("SCENES", 26, GOLD))
	for id in scenes:
		page.add_child(_replay(menu, str(id), can_replay))


static func _neighbour(page: VBoxContainer, story: Dictionary, told: int) -> void:
	var who := str(story.name)
	if told == 0:
		page.add_child(UiKit.label("???", 18, DIM, false))
		return
	page.add_child(UiKit.label("%s  %d/%d" % [who, told, NeighbourRules.STEPS], 19, ROSE, false))
	for i in told:
		page.add_child(UiKit.label("\"%s\"" % story.lines[i], 16, CREAM, false, true))
	if told < NeighbourRules.STEPS:
		page.add_child(UiKit.label("What happens next? Keep serving %s." % who, 16, DIM, false, true))


static func _replay(menu: Node, id: String, enabled: bool) -> Button:
	var words := "Watch %s again" % StoryScenes.display_name(id).to_lower() if enabled else "%s (replay by day)" % StoryScenes.display_name(id)
	var b := UiKit.button(words, ROSE if id == "monthsary" else CREAM)
	b.custom_minimum_size = Vector2(0, 64)
	b.disabled = not enabled
	b.pressed.connect(func() -> void:
		# The menu hides at once and the scene refuses a second start, so a double press plays one scene.
		if not menu.get("visible"):
			return
		var world: Node = menu.get_tree().current_scene
		menu.call("close")
		var director: Variant = world.get("_story")
		if director != null:
			director.play(id))
	return b
