class_name TestCase
extends RefCounted
## Base for headless tests. Methods starting with `test_` are run by run_tests.gd.

var failures: Array[String] = []
## Assertions this test ran. A runtime error stops a test without failing it, so the runner fails a test that
## ran none (its first assertion never reached).
var asserts := 0
## The runner's tree, for tests whose nodes must be inside it (world-space positions).
var tree: SceneTree


func assert_eq(actual, expected, msg := "") -> void:
	asserts += 1
	if actual != expected:
		failures.append("expected %s, got %s %s" % [str(expected), str(actual), msg])


func assert_true(cond: bool, msg := "") -> void:
	asserts += 1
	if not cond:
		failures.append("expected true %s" % msg)


func assert_almost(actual: float, expected: float, eps := 0.001, msg := "") -> void:
	asserts += 1
	if absf(actual - expected) > eps:
		failures.append("expected ~%f, got %f %s" % [expected, actual, msg])


func assert_vec_almost(actual: Vector3, expected: Vector3, eps := 0.001, msg := "") -> void:
	asserts += 1
	if not actual.is_equal_approx(expected) and actual.distance_to(expected) > eps:
		failures.append("expected %s, got %s %s" % [str(expected), str(actual), msg])
