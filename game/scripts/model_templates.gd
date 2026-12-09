class_name ModelTemplates
extends RefCounted
## Voxel models (creatures, towers) are built once per kind, kept as templates, and handed out as copies that
## share the meshes and materials. Meshing a model costs 10-20 ms on a PC and several times that on a phone, so
## a template built the moment it is first needed is a visible stall in the middle of play (the first Kapre of a
## night, a tower's first upgrade).
##
## queue() lines templates up for a background worker (WorkerThreadPool, one at a time), which builds them while
## the game runs; tick(), every frame on the main thread, only adopts finished ones. The user: "some models ...
## could be still pending to load but when playing ... it cant be seen by the player that something is still
## loading". A copy_of() that needs a template still in the queue builds it on the spot, as before the queue
## existed; one the worker is building right now is waited for.
##
## Only the main thread touches the store and the queue. The worker builds nodes that are outside the scene tree
## (allowed off the main thread) and meshes (the RenderingServer is thread-safe); the one shared state it reaches,
## VoxelMesher's list of materials, has its own lock.

static var _store := {}            # key -> template dictionary (its nodes never enter the scene tree)
static var _queue: Array = []       # [key, maker: Callable], built in order
static var _task := -1              # the worker task running now, or -1
static var _task_key := ""
static var _task_box := {}          # the worker writes its result here ("out")
static var _drop := {}              # one-off keys forgotten while the worker built them: freed when done


## A fresh copy of the model `key`, built by `maker` (a Callable returning the model dictionary) the first time.
## `root_key` names the dictionary entry holding the model's root node.
static func copy_of(key: String, maker: Callable, root_key: String) -> Dictionary:
	if not _store.has(key) and key == _task_key:
		_finish_task()
	if not _store.has(key):
		_store[key] = maker.call()
	return copy(_store[key], root_key)


## Lines a template up for the background worker (nothing when it is built or already lined up).
static func queue(key: String, maker: Callable) -> void:
	if _store.has(key) or key == _task_key or _queued(key) >= 0:
		return
	_queue.append([key, maker])


## A one-off model (a customer walking in, each one different): built ahead of every template in line, handed
## over once by take() and never kept. `maker` may return any model (a Node3D).
static func order(key: String, maker: Callable) -> void:
	if _store.has(key) or key == _task_key or _queued(key) >= 0:
		return
	_queue.push_front([key, maker])
	tick()   # straight to the worker when it is idle


## The finished one-off model for `key` (now the caller's), or null while it is still being built.
static func take(key: String) -> Variant:
	if key == _task_key and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
	if not _store.has(key):
		return null
	var out = _store[key]
	_store.erase(key)
	return out


## A one-off model nobody will take (the customer left first): out of the line, or freed once built.
static func forget(key: String) -> void:
	var i := _queued(key)
	if i >= 0:
		_queue.remove_at(i)
	elif key == _task_key:
		_drop[key] = true
	elif _store.has(key):
		_free(_store[key])
		_store.erase(key)


## Every frame, main thread: adopts the worker's finished template and starts the next one.
static func tick() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish_task()
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		if _store.has(q[0]):
			continue   # copy_of built it on the spot while it waited in the line
		var box := {}
		var maker: Callable = q[1]
		_task_key = q[0]
		_task_box = box
		_task = WorkerThreadPool.add_task(func() -> void: box["out"] = maker.call(), false, "model template")
		return


## Waits for the template being built now (the world is closing, or copy_of needs it this frame).
static func drain() -> void:
	if _task >= 0:
		_finish_task()


## Templates still to build (lined up or in the worker).
static func pending() -> int:
	return _queue.size() + (1 if _task >= 0 else 0)


static func has(key: String) -> bool:
	return _store.has(key)


static func _finish_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	if _drop.has(_task_key):
		_drop.erase(_task_key)
		_free(_task_box.get("out"))
	elif _task_box.has("out") and not _store.has(_task_key):
		_store[_task_key] = _task_box["out"]
	_task = -1
	_task_key = ""
	_task_box = {}


static func _queued(key: String) -> int:
	for i in _queue.size():
		if _queue[i][0] == key:
			return i
	return -1


## Frees a model nobody holds: a node tree, or a template dictionary's root.
static func _free(model: Variant) -> void:
	if model is Node:
		(model as Node).free()
	elif model is Dictionary:
		for v in (model as Dictionary).values():
			if v is Node and (v as Node).get_parent() == null:
				(v as Node).free()


## A fresh model from a template: every node the template's dictionary points at is found again in the copy, by
## its child indexes (the parts have no names, and a copy gets new generated ones).
static func copy(t: Dictionary, root_key: String) -> Dictionary:
	var src: Node3D = t[root_key]
	var model := src.duplicate() as Node3D
	var out := {root_key: model}
	for k in t:
		if k == root_key:
			continue
		var v = t[k]
		if v is Node:
			out[k] = _same(src, model, v)
		elif v is Array:
			out[k] = (v as Array).map(func(n): return _same(src, model, n) if n is Node else n)
		else:
			out[k] = v
	return out


## In `dup`, the node at the place `n` has under `src`.
static func _same(src: Node, dup: Node, n: Node) -> Node:
	var idx: Array[int] = []
	var at := n
	while at != src:
		idx.push_front(at.get_index())
		at = at.get_parent()
	var out := dup
	for i in idx:
		out = out.get_child(i)
	return out
