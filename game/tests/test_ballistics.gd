extends TestCase

const DT := 1.0 / 240.0


## Flies a round and returns its closest approach to a moving target.
func _miss_distance(shooter_pos: Vector3, shooter_vel: Vector3, dir: Vector3, speed: float, drag: float, target_pos: Vector3, target_vel: Vector3) -> float:
	var p := shooter_pos
	var v := dir * speed + shooter_vel
	var best := INF
	var t := 0.0
	while t < 4.0:
		var rel0 := p - (target_pos + target_vel * t)
		v = Ballistics.step_velocity(v, drag, DT)
		p += v * DT
		t += DT
		var rel1 := p - (target_pos + target_vel * t)
		# Closest point of this step's relative path to the target (avoids sampling error).
		var seg := rel1 - rel0
		var k := clampf(-rel0.dot(seg) / maxf(seg.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, (rel0 + seg * k).length())
	return best


func test_no_drag_matches_free_fall() -> void:
	var v := Vector3(500.0, 0.0, 0.0)
	var p := Vector3.ZERO
	for i: int in 240:
		v = Ballistics.step_velocity(v, 0.0, DT)
		p += v * DT
	check_near(p.x, 500.0, 0.01, "horizontal travel in 1 s")
	check_near(p.y, -4.905, 0.03, "drop after 1 s is g/2")


func test_drag_slows_rounds() -> void:
	var v := Vector3(520.0, 0.0, 0.0)
	for i: int in 240:
		v = Ballistics.step_velocity(v, 0.00006, DT)
	check(v.length() < 520.0 * 0.99, "slower after 1 s")
	check(v.length() > 520.0 * 0.85, "but not absurdly so")


func test_flight_time_with_and_without_drag() -> void:
	check_near(Ballistics.flight_time(500.0, 500.0, 0.0), 1.0, 0.0001, "no drag: d / v")
	check(Ballistics.flight_time(500.0, 500.0, 0.00006) > 1.0, "drag makes it longer")


func test_segment_sphere() -> void:
	check(Ballistics.segment_hits_sphere(Vector3(-10, 0.5, 0), Vector3(10, 0.5, 0), Vector3.ZERO, 1.0), "passes through")
	check(not Ballistics.segment_hits_sphere(Vector3(-10, 2, 0), Vector3(10, 2, 0), Vector3.ZERO, 1.0), "passes above")
	check(not Ballistics.segment_hits_sphere(Vector3(2, 0, 0), Vector3(10, 0, 0), Vector3.ZERO, 1.0), "stops short")


func test_lead_hits_crossing_fighter_no_drag() -> void:
	var shooter_vel := Vector3(0.0, 0.0, -27.0)
	var target := Vector3(300.0, 60.0, -450.0)
	var target_vel := Vector3(-70.0, 5.0, 20.0)
	var dir := Ballistics.lead_direction(Vector3.ZERO, shooter_vel, target, target_vel, 520.0, 0.0)
	var miss := _miss_distance(Vector3.ZERO, shooter_vel, dir, 520.0, 0.0, target, target_vel)
	check(miss < 0.5, "miss %.2f m" % miss)


func test_lead_hits_with_drag_and_range() -> void:
	var shooter_vel := Vector3(0.0, 0.0, -27.0)
	var target := Vector3(-500.0, -120.0, -500.0)
	var target_vel := Vector3(40.0, 0.0, -60.0)
	var dir := Ballistics.lead_direction(Vector3.ZERO, shooter_vel, target, target_vel, 520.0, 0.00006)
	var miss := _miss_distance(Vector3.ZERO, shooter_vel, dir, 520.0, 0.00006, target, target_vel)
	check(miss < 2.5, "miss %.2f m at ~720 m with drag" % miss)


func test_aiming_straight_at_a_crossing_target_misses() -> void:
	var target := Vector3(0.0, 0.0, -600.0)
	var target_vel := Vector3(70.0, 0.0, 0.0)
	var miss := _miss_distance(Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD, 520.0, 0.00006, target, target_vel)
	check(miss > 20.0, "leading matters: miss without lead is %.1f m" % miss)


func test_dispersion_stays_in_cone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 200:
		var d := Ballistics.disperse(Vector3.FORWARD, 0.5, rng)
		check(rad_to_deg(d.angle_to(Vector3.FORWARD)) <= 0.5001, "inside cone")


func test_segment_box() -> void:
	var c := Vector3(0.0, 0.0, 10.0)
	var h := Vector3(1.0, 1.0, 2.0)
	check_near(Ballistics.segment_box_t(Vector3.ZERO, Vector3(0.0, 0.0, 16.0), c, h), 0.5, 0.0001, "enters the near face halfway along")
	check(Ballistics.segment_box_t(Vector3(3.0, 0.0, 0.0), Vector3(3.0, 0.0, 20.0), c, h) < 0.0, "a parallel miss")
	check(Ballistics.segment_box_t(Vector3.ZERO, Vector3(0.0, 0.0, 5.0), c, h) < 0.0, "stops short")
	check_near(Ballistics.segment_box_t(c, c + Vector3(5.0, 0.0, 0.0), c, h), 0.0, 0.0001, "starts inside")


func test_segment_sphere_t() -> void:
	var c := Vector3(0.0, 0.0, 10.0)
	check_near(Ballistics.segment_sphere_t(Vector3.ZERO, Vector3(0.0, 0.0, 20.0), c, 1.0), 0.45, 0.0001, "enters at z = 9")
	check(Ballistics.segment_sphere_t(Vector3(2.0, 0.0, 0.0), Vector3(2.0, 0.0, 20.0), c, 1.0) < 0.0, "passes beside it")
	check(Ballistics.segment_sphere_t(Vector3.ZERO, Vector3(0.0, 0.0, 8.0), c, 1.0) < 0.0, "stops short")
	check_near(Ballistics.segment_sphere_t(c, c + Vector3.UP, c, 1.0), 0.0, 0.0001, "starts inside")
