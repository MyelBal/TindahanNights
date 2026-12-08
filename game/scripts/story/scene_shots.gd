class_name SceneShots
extends Node
## Test tool (--scene-shots=1.5,3 --shot=ABS.png): saves the screen at exact moments of the playing cutscene's own
## clock (seconds since launch drift with the boot time and with each saved picture). Writes <shot>_<moment>.png.

var scene: Cutscene
var path := ""
var times: Array = []


func _process(_delta: float) -> void:
	if not is_instance_valid(scene) or times.is_empty():
		queue_free()
		return
	if float(scene.get("_t")) < float(times[0]):
		return
	var at := str(times.pop_front())
	await RenderingServer.frame_post_draw
	var file := "%s_%s.png" % [path.get_basename(), at]
	get_viewport().get_texture().get_image().save_png(file)
	print("SCENE SHOT ", file)
