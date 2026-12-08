class_name TestCase
extends RefCounted

## Base class for unit tests run by tests/run_tests.gd.
## Each `test_*` method is one test; record problems with check()/check_near().

var failures: PackedStringArray = PackedStringArray()
var current_test: String = ""


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [current_test, message])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(actual - expected) <= tolerance, "%s (got %.4f, expected %.4f ± %.4f)" % [message, actual, expected, tolerance])
