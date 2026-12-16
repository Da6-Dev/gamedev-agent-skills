class_name HeadlessTestSuite
extends RefCounted
## Lightweight assertion base class for Godot --headless SceneTree tests.

var passed: int = 0
var failed: int = 0


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected true, got false" % label)


func assert_false(cond: bool, label: String) -> void:
	if not cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected false, got true" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected %s, got %s" % [label, str(expected), str(actual)])


func assert_ne(actual: Variant, unexpected: Variant, label: String) -> void:
	if actual != unexpected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected value != %s" % [label, str(unexpected)])


func assert_gt(actual: float, threshold: float, label: String) -> void:
	if actual > threshold:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected %.4f > %.4f" % [label, actual, threshold])


func assert_lt(actual: float, threshold: float, label: String) -> void:
	if actual < threshold:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected %.4f < %.4f" % [label, actual, threshold])


func assert_approx(actual: float, expected: float, tolerance: float, label: String) -> void:
	if absf(actual - expected) <= tolerance:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected %.4f +- %.4f, got %.4f" % [label, expected, tolerance, actual])


func assert_not_null(obj: Variant, label: String) -> void:
	if obj != null:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]: expected non-null value" % label)


func record_error(label: String) -> void:
	failed += 1
	push_error("FAIL [%s]: test aborted early (runtime error?)" % label)
