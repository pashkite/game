extends SceneTree

const TestAssertScript = preload("res://tests/test_assert.gd")

func _collect_test_files(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if dir.current_is_dir():
			if not fname.begins_with("."):
				_collect_test_files(dir_path.path_join(fname), out)
		elif fname.begins_with("test_") and fname.ends_with(".gd"):
			out.append(dir_path.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()

func _initialize() -> void:
	var files: Array[String] = []
	_collect_test_files("res://tests/unit", files)
	_collect_test_files("res://tests/integration", files)
	files.sort()

	var total_tests: int = 0
	var total_assertions_passed: int = 0
	var total_assertions_failed: int = 0
	var failed_tests: Array[String] = []

	for fpath in files:
		var script_res: Variant = load(fpath)
		if script_res == null or not (script_res is GDScript):
			printerr("[ERROR] Failed to load test script: %s" % fpath)
			total_assertions_failed += 1
			continue
		var suite: Object = (script_res as GDScript).new()
		var method_list: Array[Dictionary] = suite.get_method_list()
		var test_methods: Array[String] = []
		for m in method_list:
			var mname: String = str(m.get("name", ""))
			if mname.begins_with("test_"):
				test_methods.append(mname)
		test_methods.sort()
		for mname in test_methods:
			total_tests += 1
			var t := TestAssertScript.new()
			t.begin_test("%s::%s" % [fpath.get_file(), mname])
			suite.call(mname, t)
			total_assertions_passed += t.passed
			total_assertions_failed += t.failed
			if t.failed > 0:
				failed_tests.append("%s::%s" % [fpath.get_file(), mname])
			else:
				print("[PASS] %s::%s (%d assertions)" % [fpath.get_file(), mname, t.passed])

	print("=== TEST SUMMARY ===")
	print("Suites: %d | Tests: %d | Assertions Passed: %d | Assertions Failed: %d" % [
		files.size(), total_tests, total_assertions_passed, total_assertions_failed
	])

	if total_tests == 0:
		printerr("[ERROR] Zero tests executed!")
		quit(1)
		return
	if total_assertions_failed > 0:
		printerr("[ERROR] Failed tests: %s" % str(failed_tests))
		quit(1)
		return

	quit(0)
