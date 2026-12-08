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
