extends SceneTree
## Headless rules tests. Run from the repository root:
##   godot --headless --path game --script tests/run_all.gd
## Exits with code 0 when every test passes, 1 otherwise.

const TEST_FILES := [
	"res://tests/test_mana.gd",
	"res://tests/test_arena.gd",
	"res://tests/test_match.gd",
	"res://tests/test_gestures.gd",
	"res://tests/test_hand.gd",
	"res://tests/test_casting.gd",
]


func _init() -> void:
	var failures := 0
	var total := 0
	for path in TEST_FILES:
		var script = load(path)
		if script == null or not script.can_instantiate():
			total += 1
			failures += 1
			print("  FAIL  could not load %s" % path)
			continue
		var suite = script.new()
		for method in suite.get_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			suite.errors.clear()
			suite.checks = 0
			suite.call(name)
			# A script error stops a test early without recording a failure,
			# so a test that made no checks at all counts as failed.
			if suite.checks == 0:
				suite.errors.append("made no checks (did it crash? see SCRIPT ERROR above)")
			if suite.errors.is_empty():
				print("  PASS  %s.%s" % [path.get_file().get_basename(), name])
			else:
				failures += 1
				print("  FAIL  %s.%s" % [path.get_file().get_basename(), name])
				for e in suite.errors:
					print("        " + e)
	print("%d tests, %d failed" % [total, failures])
	quit(1 if failures > 0 else 0)
