extends SceneTree

## Minimal headless test runner. Runs every `test_*` method in res://tests/test_*.gd.
## Usage: godot --headless --path game -s res://tests/run_tests.gd
## Exit code 0 = all passed.


func _initialize() -> void:
	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files := dir.get_files()
	files.sort()
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		var suite: TestCase = script.new()
		for method: Dictionary in suite.get_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			suite.current_test = "%s::%s" % [file.get_basename(), method_name]
			var before := suite.failures.size()
			suite.call(method_name)
			if suite.failures.size() > before:
				failed += 1
				for i: int in range(before, suite.failures.size()):
					print("  FAIL  ", suite.failures[i])
			else:
				print("  ok    ", suite.current_test)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
