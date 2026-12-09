extends TestCase


func _heading(m: ShipMotion) -> float:
	return fposmod(-rad_to_deg(m.yaw), 360.0)


func test_heading_error_wraps() -> void:
	check_near(HelmsmanSim.heading_error(10.0, 350.0), 20.0, 1e-4, "across north to starboard")
	check_near(HelmsmanSim.heading_error(350.0, 10.0), -20.0, 1e-4, "across north to port")
	check_near(HelmsmanSim.heading_error(90.0, 90.0), 0.0, 1e-4, "on course")


func test_holds_a_new_heading() -> void:
	var m := ShipMotion.new()
	var crew := CrewData.new()
	m.throttle = 1.0
	m.speed = m.data.max_speed
	var wheel := 0.0
	var dt := 1.0 / 30.0
	var max_err_after := 0.0
	var prev := _heading(m)
	for i: int in int(240.0 / dt):
		var h := _heading(m)
		var rate := HelmsmanSim.heading_error(h, prev) / dt
		prev = h
		var want := HelmsmanSim.rudder_for(HelmsmanSim.heading_error(90.0, h), rate, crew)
		wheel = HelmsmanSim.turn_wheel(wheel, want, WheelStation.TURN_RATE, dt)
		m.rudder = wheel
		m.step(dt)
		if i * dt > 150.0:
			max_err_after = maxf(max_err_after, absf(HelmsmanSim.heading_error(90.0, _heading(m))))
	check(max_err_after < 2.0, "settles on 090 and holds it (worst %.2f deg)" % max_err_after)


func test_holds_a_new_altitude() -> void:
	var m := ShipMotion.new()
	var crew := CrewData.new()
	m.throttle = 1.0
	m.speed = m.data.max_speed
	m.position.y = 600.0
	var wheel := 0.0
	var dt := 1.0 / 30.0
	var peak := 600.0
	for i: int in int(200.0 / dt):
		var climb := m.get_velocity().y
		var want := HelmsmanSim.elevator_for(700.0 - m.position.y, climb, crew)
		wheel = HelmsmanSim.turn_wheel(wheel, want, WheelStation.TURN_RATE, dt)
		m.elevator = wheel
		m.step(dt)
		peak = maxf(peak, m.position.y)
	check(absf(m.position.y - 700.0) < 5.0, "reaches 700 m (%.1f)" % m.position.y)
	check(peak < 715.0, "without a big overshoot (peak %.1f)" % peak)
