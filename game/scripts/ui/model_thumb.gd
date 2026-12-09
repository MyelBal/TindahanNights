class_name ModelThumb
extends TextureRect
## A picture of a 3D model, rendered once: the evolution tree's tower forms, the pet panel's accessories.
## Each key is rendered once in a small throwaway SubViewport, then kept as a plain texture for the rest of
## the session, so reopening a panel or clicking around renders nothing new.

const PX := 160
static var _cache := {}   # key -> Texture2D

var _key := ""
var _build: Callable      # () -> Node3D: the model to picture
var _fit := 0.92          # camera distance as a share of the model's bounding sphere: less is closer


## A tower form (TowerModels) at a level and branch.
static func tower(type: String, level: int, branch := "a") -> ModelThumb:
	return ModelThumb.new().setup("tower:%s:%d:%s" % [type, level, branch],
		func() -> Node3D: return TowerModels.build(type, level, branch).root)


func setup(key: String, build: Callable, fit := 0.92) -> ModelThumb:
	_key = key
	_build = build
	_fit = fit
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture = _cache.get(_key)
	return self


func _ready() -> void:
	if texture == null and _key != "" and DisplayServer.get_name() != "headless":
		_request(get_tree(), _key, _build, _fit)
		set_process(true)
	else:
		set_process(false)


## Picks up its picture once the render lands (the render belongs to the tree's root, not to this node, so
## closing the panel mid-render frees nothing that is still being drawn).
func _process(_delta: float) -> void:
	if _cache.has(_key):
		texture = _cache[_key]
		set_process(false)


static var _pending := {}   # keys being rendered right now


static func _request(tree: SceneTree, key: String, build: Callable, fit := 0.92) -> void:
	if _cache.has(key) or _pending.has(key):
		return
	_pending[key] = true
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_4X)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b9b0e0")
	e.ambient_light_energy = 0.9
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.2
	vp.add_child(sun)
	var model: Node3D = build.call()
	vp.add_child(model)
	# Frame the whole model, seen from the front and a little above.
	var box := FolkloreModels.mesh_box(model)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var radius := maxf(0.05, box.size.length() * 0.5)
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * fit
	var center := box.get_center()
	var eye := center + Vector3(0.55, 0.45, 1.0).normalized() * dist
	cam.transform = Transform3D(Basis.looking_at(center - eye, Vector3.UP), eye)   # look_at needs the tree
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	tree.root.add_child.call_deferred(vp)   # the root may be busy adding the armory right now
	# Read the picture back two frames on, when the one render has surely landed (the first frame may draw
	# before the deferred add). The dictionary holds the callback so it can disconnect itself.
	var st := {"frames": 0}
	st.cb = func() -> void:
		st.frames += 1
		if st.frames < 2:
			return
		RenderingServer.frame_post_draw.disconnect(st.cb)
		if is_instance_valid(vp) and vp.is_inside_tree():
			var img := vp.get_texture().get_image()
			if img != null and not img.is_empty():
				_cache[key] = ImageTexture.create_from_image(img)
			vp.queue_free()
		_pending.erase(key)
	RenderingServer.frame_post_draw.connect(st.cb)
