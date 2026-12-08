extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd [-- --only=part_of_a_file_name]
## Runs every test_* method in res://tests/test_*.gd. Exit code 1 on failure.


func _init() -> void:
	var passed := 0
	var failed := 0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files())
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd" or (only != "" and not f.contains(only)):
			continue
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL ", f, " -> script failed to load")
			continue
		var found := 0
		for m in script.get_script_method_list():
			if String(m["name"]).begins_with("test_"):
				found += 1
		if found == 0:
			failed += 1
			print("FAIL ", f, " -> no tests found (compile error in a dependency?)")
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t: TestCase = script.new()
			t.tree = self
			t.call(name)
			if t.asserts == 0:
				t.failures.append("no assertion ran (a runtime error stopped it before its first check?)")
			if t.failures.is_empty():
				passed += 1
				print("PASS ", f, "::", name)
			else:
				failed += 1
				print("FAIL ", f, "::", name, " -> ", "; ".join(t.failures))
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
