class_name NeighbourWatch
extends Node
## Listens for everything that tells the couple's story outside the cutscene kit:
##  - the neighbours: when a snapshot shows a story one step further, this peer says that step's line as a
##    subtitle in the neighbour's voice (a join or a load syncs silently);
##  - the Monthsary: the toast on the morning of the ninth, the host's "closed" trigger, the capsule memory that
##    follows the hill scene, and the keepsake toasts. The host decides, every peer plays its own copy (the event
##    "story_scene", id "monthsary"; "gift" says whether the host has a capsule).
## Added by World by path (`world` is set before it enters the tree).

const SAY_DELAY := 1.8            # after the customer's "Thank you!"
const CLOSE_WAIT := 1.2           # a quick press on Continue must not burn the celebration
const TOAST_POLL := 0.5
const MORNING_DELAY := 2.0        # after the loading screen is gone, or the toast fades behind it
const TOAST_COLOR := Color("ff9cc2")
const ID_MONTHSARY := "monthsary"

var world: Node3D
var _gs: Node
var _steps := {}                  # story id -> steps last seen, for the day in _day
var _day := -1


func _ready() -> void:
	_gs = get_node("/root/GameState")
	_gs.event.connect(_on_event)
	_gs.changed.connect(_on_changed)


# ------------------------------------------------------------------ neighbours

func _on_changed() -> void:
	var s: Dictionary = _gs.s
	var day := int(s.get("day", 0))
	var phase := str(s.get("phase", ""))
	if phase == "menu":
		return
	if day != _day:   # a load, a join or a new day: what is there already is not news
		_day = day
		_remember(s)
		return
	for story in NeighbourRules.STORIES:
		var id: String = story.id
		var now := NeighbourRules.steps(s, id)
		if now > int(_steps.get(id, 0)):
			_steps[id] = now
			get_tree().create_timer(SAY_DELAY).timeout.connect(_say.bind(story, now))


func _remember(s: Dictionary) -> void:
	_steps.clear()
	for story in NeighbourRules.STORIES:
		_steps[story.id] = NeighbourRules.steps(s, story.id)


func _say(story: Dictionary, step: int) -> void:
	if not is_inside_tree() or step < 1 or step > NeighbourRules.STEPS:
		return
	var who := str(story.name)
	var line := str(story.lines[step - 1])
	get_tree().call_group("subtitles", "say", who, line, false, "")
	var sfx := get_tree().root.get_node_or_null("Sfx")
	if sfx != null:
		sfx.babble(line, hash(story.id) + step, false, null, CustomerTalk.voice_of(who))
	if step == NeighbourRules.STEPS:
		_toast("Keepsake: %s. It hangs over the window. ♥" % NeighbourRules.keepsake_name(str(story.keepsake)))


# ------------------------------------------------------------------ the Monthsary

func _on_event(name: String, data: Dictionary) -> void:
	match name:
		"day_start":
			# Asked as if the capsule were there: a joiner cannot see the host's, and the words are the same.
			if _anything_due(true):
				get_tree().create_timer(MORNING_DELAY).timeout.connect(_morning_toast)
		"closed":
			if _gs.is_host() and _anything_due(_has_capsule()):
				get_tree().create_timer(CLOSE_WAIT).timeout.connect(_celebrate)
		"memory_end":
			if str(_gs.s.get("phase", "")) == "summary":   # the gift hands the closing screen back
				_reassert_panels.call_deferred()
		"story_scene":
			if str(data.get("id", "")) == ID_MONTHSARY:
				MonthsaryRules.mark_seen_here()
				if _gs.is_host():   # deferred: the director's handler of this same event starts the scene
					_follow_the_scene.call_deferred()
				_keepsake_toasts(bool(data.get("gift", false)), 0)


## The end of a memory shows the minimap again; the world re-reads which panel is open (and hides it over the
## closing screen's button) only when the panels say they changed.
func _reassert_panels() -> void:
	var ui = world.get("_store_ui") if is_instance_valid(world) else null
	if ui != null:
		ui.modal_changed.emit(ui.has_modal())


func _morning_toast() -> void:
	if not is_inside_tree() or not is_instance_valid(world):
		return
	if world.get("_loading") != null:
		get_tree().create_timer(MORNING_DELAY).timeout.connect(_morning_toast)
		return
	_toast("It's the ninth. After closing, meet on the hill. ♥")


func _has_capsule() -> bool:
	return CapsuleRules.has_content(CapsuleRules.load_data())


func _gift_keys(has_capsule: bool) -> Array:
	return MonthsaryRules.capsule_due(_gs.s, MonthsaryRules.today(), MonthsaryRules.is_together(_gs.s), has_capsule)


func _anything_due(has_capsule: bool) -> bool:
	return not MonthsaryRules.due(_gs.s, MonthsaryRules.today(), MonthsaryRules.is_together(_gs.s)).is_empty() \
			or not _gift_keys(has_capsule).is_empty()


## Host, CLOSE_WAIT after the closing screen opened: only if it is still open, ask again and send the scene.
## The hill also leads in when only the gift is due (the capsule was filled after the hill was seen).
func _celebrate() -> void:
	if not _gs.is_host() or str(_gs.s.get("phase", "")) != "summary" or not _anything_due(_has_capsule()):
		return
	var s: Dictionary = _gs.s
	MonthsaryRules.celebrate(s, MonthsaryRules.due(s, MonthsaryRules.today(), MonthsaryRules.is_together(s)))
	_gs.host_event("story_scene", {"id": ID_MONTHSARY, "gift": _has_capsule()})


## Host: when my own copy of the hill ends, watched or skipped, the capsule memory starts for both.
func _follow_the_scene() -> void:
	for c in world.get_children() if is_instance_valid(world) else []:
		if c is Cutscene and (c as Cutscene).spec.id == ID_MONTHSARY:
			(c as Cutscene).finished.connect(func(_id: String, _skipped: bool) -> void: _open_gift(), CONNECT_ONE_SHOT)
			return
	_open_gift()   # the scene was refused (another one is on screen): the gift must not be lost with it


## Host. Only over the closing screen: a scene cut short because the world moved on opens nothing, and the
## unmarked gift comes back at the next closing.
func _open_gift() -> void:
	if not is_inside_tree() or str(_gs.s.get("phase", "")) != "summary" or not _gs.chapters.has(ChapterRules.MONTHSARY):
		return
	if not MonthsaryRules.mark_capsule(_gs.s, _gift_keys(_has_capsule())):
		return
	_gs.start_chapter(ChapterRules.MONTHSARY)
	_gs.s.memory[ChapterRules.BACK] = "summary"


## Every peer: the toasts wait until the hill and the memory are both over (the HUD is hidden under them). Two
## quiet polls in a row, because a joiner's copy can end a moment before the memory's start reaches them.
func _keepsake_toasts(has_gift: bool, quiet: int) -> void:
	if not is_inside_tree():
		return
	var busy := Cutscene.is_playing() or str(_gs.s.get("phase", "")) == "memory"
	if not busy and quiet >= 1:
		_toast("Keepsake: the Ninth-night lantern. It stays lit. ♥")
		if not has_gift:
			get_tree().create_timer(4.0).timeout.connect(_toast.bind("Your gift is waiting. Play it together. ♥"))
		return
	get_tree().create_timer(TOAST_POLL).timeout.connect(_keepsake_toasts.bind(has_gift, 0 if busy else quiet + 1))


func _toast(text: String) -> void:
	var ui = world.get("_store_ui") if is_instance_valid(world) else null
	if ui != null and ui.has_method("toast"):
		ui.toast(text, TOAST_COLOR)
