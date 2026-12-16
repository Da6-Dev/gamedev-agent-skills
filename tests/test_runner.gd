# Run with: godot --headless --path . --script res://tests/test_runner.gd
extends SceneTree


func _initialize() -> void:
	await process_frame # Wait for root to enter tree before spawning scenes/timers

	var total_passed: int = 0
	var total_failed: int = 0

	var unit_suite := TestKnightComponents.new()
	unit_suite.run_all()
	print("[Unit: TestKnightComponents] %d passed, %d failed" % [unit_suite.passed, unit_suite.failed])
	total_passed += unit_suite.passed
	total_failed += unit_suite.failed

	var int_suite := TestKnightPlayerIntegration.new(self)
	await int_suite.run_all()
	print("[Integration: TestKnightPlayerIntegration] %d passed, %d failed" % [int_suite.passed, int_suite.failed])
	total_passed += int_suite.passed
	total_failed += int_suite.failed

	await process_frame
	await process_frame
	print("Results: %d passed, %d failed" % [total_passed, total_failed])
	quit(1 if total_failed > 0 else 0)
