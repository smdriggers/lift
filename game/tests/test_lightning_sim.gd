extends TestCase


func _count(sim: LightningSim, storm: float, seconds: float) -> int:
	var n := 0
	for i: int in int(seconds * 10.0):
		n += sim.step(0.1, storm).size()
	return n


func test_no_lightning_without_a_storm() -> void:
	check(_count(LightningSim.new(), 0.3, 600.0) == 0, "calm or light rain: no strikes")


func test_full_storm_strikes_at_about_the_mean_rate() -> void:
	var sim := LightningSim.new(null, 7)
	var n := _count(sim, 1.0, 1000.0)
	var expected := 1000.0 / sim.data.lightning_interval_full
	check(n > expected * 0.6 and n < expected * 1.4, "about %d strikes, got %d" % [int(expected), n])


func test_stronger_storms_strike_more_often() -> void:
	var weak := _count(LightningSim.new(null, 3), 0.55, 1000.0)
	var full := _count(LightningSim.new(null, 3), 1.0, 1000.0)
	check(full > weak * 2, "full %d vs weak %d" % [full, weak])


func test_strikes_land_in_range() -> void:
	var sim := LightningSim.new(null, 11)
	for i: int in 20000:
		for s: Vector2 in sim.step(0.1, 1.0):
			var d := s.length()
			check(d >= sim.data.lightning_min_range - 0.01 and d <= sim.data.lightning_max_range + 0.01, "range %.0f" % d)


func test_same_seed_same_strikes() -> void:
	var a := LightningSim.new(null, 5)
	var b := LightningSim.new(null, 5)
	for i: int in 3000:
		check(a.step(0.1, 0.9) == b.step(0.1, 0.9), "deterministic")
