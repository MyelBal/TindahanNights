extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd [-- --only=part_of_a_file_name]
## Runs every test_* method in res://tests/test_*.gd, then (a running tree, autoloads in) in live_*.gd; soak_*.gd
## only with --only. Exit code 1 on failure.

var _passed := 0
var _failed := 0


func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files())
	files.sort()
	var live: Array = []
	for f in files:
		if f.ends_with(".gd") and (only == "" or f.contains(only)):
			if f.begins_with("test_") and f != "test_case.gd":
				await _file(f)
			# soak_* take minutes: only when asked for by name.
			elif f.begins_with("live_") or (f.begins_with("soak_") and only != ""):
				live.append(f)
	if not live.is_empty():
		# After the first frame the tree runs and the autoloads are in, so a live test can play the real world.
		await process_frame
		for f in live:
			await _file(f)
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _file(f: String) -> void:
	var script: GDScript = load("res://tests/" + f)
	if script == null or not script.can_instantiate():
		_failed += 1
		print("FAIL ", f, " -> script failed to load")
		return
	var names: Array = []
	for m in script.get_script_method_list():
		if String(m["name"]).begins_with("test_"):
			names.append(String(m["name"]))
	if names.is_empty():
		_failed += 1
		print("FAIL ", f, " -> no tests found (compile error in a dependency?)")
		return
	var late := not f.begins_with("test_")
	for name: String in names:
		var t: TestCase = script.new()
		t.tree = self
		if late:
			await t.call(name)
		else:
			t.call(name)   # the plain tests stay synchronous: they run before the first frame
		if t.asserts == 0:
			t.failures.append("no assertion ran (a runtime error stopped it before its first check?)")
		if t.failures.is_empty():
			_passed += 1
			print("PASS ", f, "::", name)
		else:
			_failed += 1
			print("FAIL ", f, "::", name, " -> ", "; ".join(t.failures))
