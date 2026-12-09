extends TestCase

const DT := 1.0 / 60.0


func _run(f: FogFloorSim, seconds: float, lowest: float) -> void:
	for i: int in int(round(seconds / DT)):
		f.step(DT, lowest, 0.0)


func test_clear_of_fog_nothing_happens() -> void:
	var f := FogFloorSim.new()
	_run(f, 120.0, 50.0)
	check(not f.in_fog and not f.lost, "safe above the fog")
	check_near(f.time_left, f.data.countdown, 0.001, "full clock")


func test_countdown_runs_in_fog_and_recovers() -> void:
	var f := FogFloorSim.new()
	_run(f, 20.0, -5.0)
	check(f.in_fog, "in fog")
	check_near(f.time_left, f.data.countdown - 20.0, 0.05, "20 s gone")
	_run(f, 5.0, 10.0)
	check(not f.in_fog, "climbed out")
	check_near(f.time_left, f.data.countdown - 20.0 + 5.0 * f.data.recover_rate, 0.05, "recovering")


func test_ship_lost_when_clock_runs_out() -> void:
	var f := FogFloorSim.new()
	_run(f, f.data.countdown - 1.0, -5.0)
	check(not f.lost, "not yet")
	_run(f, 1.5, -5.0)
	check(f.lost, "lost at zero")
	_run(f, 10.0, 100.0)
	check(f.lost, "climbing out afterwards doesn't undo it")
