class_name TestAssert
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []
var current_test: String = ""

func begin_test(name: String) -> void:
	current_test = name

func ok(cond: bool, msg: String = "") -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		var line: String = "[FAIL] %s: %s" % [current_test, msg if not msg.is_empty() else "expected true"]
		failures.append(line)
		printerr(line)

func eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		var line: String = "[FAIL] %s: %s (expected=%s, actual=%s)" % [current_test, msg, str(expected), str(actual)]
		failures.append(line)
		printerr(line)

func approx(actual: float, expected: float, eps: float = 1e-5, msg: String = "") -> void:
	if absf(actual - expected) <= eps:
		passed += 1
	else:
		failed += 1
		var line: String = "[FAIL] %s: %s (expected=%.6f, actual=%.6f, eps=%.6f)" % [current_test, msg, expected, actual, eps]
		failures.append(line)
		printerr(line)
