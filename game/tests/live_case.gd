class_name LiveCase
extends TestCase
## Base for live_*.gd / soak_*.gd: the real world scene, played by a host with no window. The autoloads are reached
## by path, because the runner compiles its scripts before they exist.

var world: Node
var gs: Node


## A fresh world. `siege` opens the Endless Siege's night; otherwise a new solo game by day.
func open_world(siege: bool) -> void:
	gs = tree.root.get_node("GameState")
	gs.save_path = "user://save_test.dat"   # never a player's save
	world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	tree.root.add_child(world)
	tree.current_scene = world
	await frames(5)
	if siege:
		world._start_siege()
		await seconds(2.0)   # the siege opens a second after the player stands in the world
	else:
		world._start_solo()
		await seconds(1.0)


func close_world() -> void:
	Engine.time_scale = 1.0
	world._night.stop()
	tree.unload_current_scene()   # out of the tree at once: nothing of it runs without a scene
	await frames(5)


func frames(n: int) -> void:
	for i in n:
		await tree.physics_frame


## Game seconds (follows Engine.time_scale).
func seconds(s: float) -> void:
	await tree.create_timer(s, true, true).timeout


# --- Whole nights, played by the game's own test bots ---------------------------------------

const FAST := 8.0
## A night ends by itself at sunrise (WaveDirector.NIGHT_SEC); this long past it, something is stuck.
const GIVE_UP_SEC := 800.0

var heard: Array = []   # the names of the events of the night being played
var downs := 0


## A campaign night `n` in its build phase. `money` is what the tower bot may spend (it keeps 200).
func open_night(n: int, money: int, shoot := true, build := true) -> void:
	await open_world(false)
	gs.s.day = n
	# The tower bot asks for these in turn and waits on one still locked, so all are open (their price is not counted).
	gs.s.money = 100000
	for kind in ["wizard", "cannon", "salt"]:
		TowerRules.unlock(gs.s, kind)
	gs.s["loadout"] = TowerRules.ORDER.duplicate()
	gs.s.money = money + 200
	world.get("_me").bot = shoot
	world._args["storebot"] = ""
	world._args["autopay"] = ""
	world._args["hold-dawn"] = ""
	if not build:
		world._args["no-towers"] = ""
	gs.s.phase = "summary"
	gs._advance_phase()
	await frames(10)


## Fast-forward until the night is over, or `until` answers true. Prints one SOAK line; returns how it ended:
## "store_fell", "cleared", "sunrise", "until" or "STUCK".
func play_night(label: String, until := Callable()) -> String:
	heard.clear()
	downs = 0
	var hear := func(name: String, _data: Dictionary) -> void:
		heard.append(name)
	gs.event.connect(hear)
	world._ff = FAST
	var me: Node = world.get("_me")
	var down := false
	var t := 0.0
	var how := "STUCK"
	var left: Array = []
	var clock := 0.0
	var low := int(gs.s.store_hp)
	while t < GIVE_UP_SEC:
		await seconds(1.0)
		t += 1.0
		if me.downed and not down:
			downs += 1
		down = me.downed
		if str(gs.s.phase) == "night":   # dawn repairs the store: read it before
			low = mini(low, int(gs.s.store_hp))
		var waves: Node = world._night._waves
		if is_instance_valid(waves):
			clock = waves.elapsed
			left = []
			for e in world.get_node("Enemies").get_children():
				if not e.health.is_dead():
					left.append("%s%s" % [e.type, "(untargetable)" if e.untargetable else ""])
		if str(gs.s.phase) != "night":
			how = "store_fell" if heard.has("store_fell") else ("sunrise" if clock >= 243.0 else "cleared")
			break
		if until.is_valid() and until.call():
			how = "until"
			break
	world._ff = 1.0
	gs.event.disconnect(hear)
	var kinds := {}
	for k: String in left:
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("SOAK %s: %s at %.0f s, wave %d/%d, store lowest %d/%d, downs %d, bounty %d, towers %d, alive at the end %s" % [label, how,
		clock, int(gs.s.night.get("wave", 0)), int(gs.s.night.get("waves", 0)), 0 if how == "store_fell" else low,
		StoreRules.store_hp_max(gs.s), downs, int(gs.s.night.get("bounty", 0)), gs.s.towers.size(), str(kinds)])
	return how
