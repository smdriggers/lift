extends TestCase

const DT := 1.0 / 60.0


func _run(m: ShipMotion, seconds: float) -> void:
	for i: int in int(seconds / DT):
		m.step(DT)


func test_full_throttle_reaches_max_speed_heading_minus_z() -> void:
	var m := ShipMotion.new()
	m.throttle = 1.0
	_run(m, 300.0)
	check_near(m.speed, m.data.max_speed, 0.05, "reaches max speed")
	check(m.position.z < -1000.0, "moved forward along -Z")
	check_near(m.position.x, 0.0, 0.001, "no sideways drift")
	check_near(m.position.y, 0.0, 0.001, "level flight holds altitude")


func test_zero_throttle_slows_down() -> void:
	var m := ShipMotion.new()
	m.speed = m.data.max_speed
	_run(m, 120.0)
	check(m.speed < m.data.max_speed * 0.01, "coasts to a near stop")


func test_astern_is_limited() -> void:
	var m := ShipMotion.new()
	m.throttle = -1.0
	_run(m, 300.0)
	check_near(m.speed, -m.data.max_speed * m.data.reverse_speed_fraction, 0.05, "astern speed capped")


func test_right_rudder_turns_to_starboard() -> void:
	var m := ShipMotion.new()
	m.speed = m.data.max_speed
	m.throttle = 1.0
	m.rudder = 1.0
	_run(m, 30.0)
	check(m.yaw < 0.0, "yaw decreases with starboard rudder")
	check(m.get_forward().x > 0.0, "nose swings to +X (starboard)")


func test_turn_rate_limit_at_full_speed() -> void:
	var m := ShipMotion.new()
	m.speed = m.data.max_speed
	m.throttle = 1.0
	m.rudder = 1.0
	_run(m, 10.0)
	check_near(rad_to_deg(-m.yaw), m.data.max_yaw_rate_deg * 10.0, 0.2, "turn rate matches max_yaw_rate_deg")


func test_up_elevator_climbs() -> void:
	var m := ShipMotion.new()
	m.speed = m.data.max_speed
	m.throttle = 1.0
	m.elevator = 1.0
	_run(m, 60.0)
	check(m.position.y > 50.0, "gains altitude with nose up")
	check_near(rad_to_deg(m.pitch), m.data.max_pitch_deg, 0.1, "pitch settles at max")


func test_buoyant_force_climbs_slowly_to_terminal_rate() -> void:
	var m := ShipMotion.new()
	m.vertical_force = 900.0 * 9.80665 # one ballast bag's worth of lift
	_run(m, 5.0)
	check(m.vertical_speed > 0.0 and m.vertical_speed < 1.0, "heavy: still slow after 5 s (%.2f m/s)" % m.vertical_speed)
	_run(m, 120.0)
	var terminal := sqrt(m.vertical_force / m.data.vertical_drag)
	check_near(m.vertical_speed, terminal, 0.05, "settles at the drag-limited rate")
	check(m.position.y > 100.0, "has climbed")


func test_negative_lift_sinks() -> void:
	var m := ShipMotion.new()
	m.vertical_force = -2000.0 * 9.80665
	_run(m, 60.0)
	check(m.vertical_speed < -2.0, "sinking (%.2f m/s)" % m.vertical_speed)
	check(m.get_velocity().y < -2.0, "velocity includes the sink, so rounds inherit it")


func test_trim_tilts_the_ship() -> void:
	var m := ShipMotion.new()
	m.trim_pitch = deg_to_rad(-3.0)
	for i: int in 3600:
		m.step(1.0 / 60.0)
	check_near(rad_to_deg(m.pitch), -3.0, 0.05, "settles at the trim angle")
	m.elevator = 0.5
	for i: int in 3600:
		m.step(1.0 / 60.0)
	check_near(rad_to_deg(m.pitch), -3.0 + 0.5 * m.data.max_pitch_deg, 0.05, "the elevator works on top of trim")
