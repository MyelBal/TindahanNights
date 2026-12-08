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
