extends TestCase


func _sim(seed_value: int, random_start: bool = false) -> WeatherSim:
	return WeatherSim.new(0.3, 0.0, Vector2(0.1, 0.8), Vector2(0.0, 0.5),
		Vector2(60.0, 120.0), Vector2(30.0, 60.0), seed_value, random_start)


func test_starts_at_the_given_weather_and_holds() -> void:
	var w := _sim(1)
	check_near(w.clouds, 0.3, 0.0001, "starting cloud")
	w.step(59.0)
	check_near(w.clouds, 0.3, 0.0001, "still holding cloud")
	check_near(w.storm, 0.0, 0.0001, "still holding storm")


func test_stays_inside_its_ranges() -> void:
	var w := _sim(2)
	var ok := true
	for i: int in 20000:
		w.step(1.0)
		ok = ok and w.clouds >= 0.0999 and w.clouds <= 0.8001 and w.storm >= -0.0001 and w.storm <= 0.5001
	check(ok, "five hours inside the ranges")


func test_varies_over_a_sortie() -> void:
	var w := _sim(3)
	var low := 1.0
	var high := 0.0
	for i: int in 7200:
		w.step(1.0)
		low = minf(low, w.clouds)
		high = maxf(high, w.clouds)
	check(high - low > 0.35, "cloud cover ranges widely (%.2f to %.2f)" % [low, high])


func test_changes_smoothly() -> void:
	var w := _sim(4)
	var worst := 0.0
	var last := Vector2(w.clouds, w.storm)
	for i: int in 72000:
		w.step(0.1)
		var now := Vector2(w.clouds, w.storm)
		worst = maxf(worst, maxf(absf(now.x - last.x), absf(now.y - last.y)))
		last = now
	check(worst < 0.005, "no jumps (largest step %.4f)" % worst)


func test_a_start_outside_the_ranges_is_brought_in() -> void:
	var w := WeatherSim.new(0.1, 0.0, Vector2(0.8, 1.0), Vector2(0.4, 0.8), Vector2(60.0, 120.0), Vector2(30.0, 60.0), 5)
	check_near(w.clouds, 0.8, 0.0001, "cloud brought up to the range")
	check_near(w.storm, 0.4, 0.0001, "storm brought up to the range")


func test_fixed_ranges_never_change() -> void:
	var w := WeatherSim.new(0.6, 0.2, Vector2(0.6, 0.6), Vector2(0.2, 0.2), Vector2(10.0, 20.0), Vector2(5.0, 10.0), 6)
	for i: int in 600:
		w.step(1.0)
	check_near(w.clouds, 0.6, 0.0001, "cloud held")
	check_near(w.storm, 0.2, 0.0001, "storm held")


func test_same_seed_same_weather() -> void:
	var a := _sim(7)
	var b := _sim(7)
	for i: int in 1000:
		a.step(1.0)
		b.step(1.0)
	check_near(a.clouds, b.clouds, 0.0001, "same cloud")
	check_near(a.storm, b.storm, 0.0001, "same storm")


func test_random_start_differs_by_seed() -> void:
	check(absf(_sim(8, true).clouds - _sim(9, true).clouds) > 0.001, "different sorties open differently")


func test_storms_come_with_cloud() -> void:
	var w := _sim(10, true)
	var ok := true
	for i: int in 2000:
		var m := w._draw()
		var cloud_k := inverse_lerp(0.1, 0.8, m.x)
		ok = ok and m.y <= 0.5 * minf(1.0, cloud_k * cloud_k * 1.2) + 0.0001
	check(ok, "a clear sky is never stormy")
