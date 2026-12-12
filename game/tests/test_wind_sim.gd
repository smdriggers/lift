extends TestCase


func test_bearings_match_the_compass() -> void:
	check(WindSim.bearing_vector(0.0).distance_to(Vector3(0.0, 0.0, -1.0)) < 1e-5, "north is -Z")
	check(WindSim.bearing_vector(90.0).distance_to(Vector3(1.0, 0.0, 0.0)) < 1e-5, "east is +X")
	check_near(WindSim.bearing_of(Vector3(-1.0, 0.0, 0.0)), 270.0, 1e-3, "west")
	check_near(WindSim.bearing_of(Vector3(0.0, 5.0, 1.0)), 180.0, 1e-3, "south, ignoring height")


func test_wind_blows_away_from_where_it_comes_from() -> void:
	var w := WindSim.velocity_from(270.0, 10.0)
	check(w.distance_to(Vector3(10.0, 0.0, 0.0)) < 1e-4, "a westerly blows east")
	check_near(WindSim.from_of(w), 270.0, 1e-3, "and reads back as from the west")


func test_steady_wind_holds_still() -> void:
	var sim := WindSim.new(45.0, 8.0)
	for t: float in [0.0, 100.0, 1000.0]:
		check_near(sim.from_deg_at(t), 45.0, 1e-4, "direction at %d s" % int(t))
		check_near(sim.speed_at(t), 8.0, 1e-4, "speed at %d s" % int(t))


func test_veer_and_gust_stay_in_bounds_and_move() -> void:
	var sim := WindSim.new(350.0, 6.0, 20.0, 2.0, 600.0)
	var lo := INF
	var hi := -INF
	var smin := INF
	var smax := -INF
	var t := 0.0
	while t < 3600.0:
		var off := wrapf(sim.from_deg_at(t) - 350.0, -180.0, 180.0)
		lo = minf(lo, off)
		hi = maxf(hi, off)
		smin = minf(smin, sim.speed_at(t))
		smax = maxf(smax, sim.speed_at(t))
		t += 5.0
	check(lo >= -20.01 and hi <= 20.01, "veers within 20 deg (%.1f..%.1f)" % [lo, hi])
	check(hi - lo > 15.0, "and does veer")
	check(smin >= 3.99 and smax <= 8.01, "gusts within 2 m/s (%.1f..%.1f)" % [smin, smax])
	check(smax - smin > 1.5, "and does gust")


func test_ship_drifts_with_the_wind() -> void:
	var m := ShipMotion.new()
	m.wind = Vector3(5.0, 0.0, 0.0)
	m.throttle = 0.0
	for i: int in 600:
		m.step(1.0 / 60.0)
	check_near(m.position.x, 50.0, 0.01, "stopped, she drifts 5 m/s downwind")
	check_near(m.get_air_velocity().length(), 0.0, 1e-4, "with no airspeed")


func test_rounds_drift_with_the_air() -> void:
	# A round fired with the wind's velocity (from something carried by it) keeps it: no drag.
	var wind := Vector3(8.0, 0.0, 0.0)
	var v := Ballistics.step_velocity(wind, 0.001, 0.1, wind)
	check(Vector2(v.x - 8.0, v.z).length() < 1e-5, "no horizontal drag at the air's speed")
	# Dropped from rest over the ground, the air pushes it downwind.
	v = Ballistics.step_velocity(Vector3.ZERO, 0.001, 0.1, wind)
	check(v.x > 0.0, "pushed downwind")


func test_bombsight_allows_for_drift() -> void:
	var wind := Vector3(0.0, 0.0, 10.0)
	var still := BombsightSim.predict_impact(Vector3(0.0, 400.0, 0.0), Vector3.ZERO, 0.0008, 0.0)
	var windy := BombsightSim.predict_impact(Vector3(0.0, 400.0, 0.0), Vector3.ZERO, 0.0008, 0.0, PackedFloat32Array(), wind)
	check(windy.z > still.z + 1.0, "the bomb lands downwind (%.1f m)" % (windy.z - still.z))
