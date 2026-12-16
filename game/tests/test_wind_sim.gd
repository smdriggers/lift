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


func _stormy() -> WindSim:
	var sim := WindSim.new(90.0, 6.0)
	sim.storm_speed = 7.0
	sim.storm_gust = 4.0
	sim.storm_veer_deg = 15.0
	return sim


func test_no_storm_leaves_the_wind_alone() -> void:
	var sim := _stormy()
	for t: float in [0.0, 33.0, 512.0]:
		check_near(sim.speed_at(t, 0.0), 6.0, 1e-4, "speed at %d s" % int(t))
		check_near(sim.from_deg_at(t, WindSim.STORM_START), 90.0, 1e-4, "direction at %d s" % int(t))


func test_a_full_storm_blows_harder_gusts_and_swings() -> void:
	var sim := _stormy()
	var sum := 0.0
	var smin := INF
	var smax := -INF
	var lo := INF
	var hi := -INF
	for i: int in 3600:
		var s := sim.speed_at(float(i), 1.0)
		sum += s
		smin = minf(smin, s)
		smax = maxf(smax, s)
		var off := wrapf(sim.from_deg_at(float(i), 1.0) - 90.0, -180.0, 180.0)
		lo = minf(lo, off)
		hi = maxf(hi, off)
	check_near(sum / 3600.0, 13.0, 0.5, "mean up by 7 m/s")
	check(smin >= 8.99 and smax <= 17.01, "gusts within 4 m/s of it (%.1f..%.1f)" % [smin, smax])
	check(smax - smin > 5.0, "and does gust")
	check(lo >= -15.01 and hi <= 15.01 and hi - lo > 15.0, "swings within 15 deg (%.1f..%.1f)" % [lo, hi])


func test_wind_builds_with_the_storm() -> void:
	var last := -1.0
	for i: int in 11:
		var share := WindSim.storm_share(float(i) / 10.0)
		check(share >= last, "no weaker at storm %.1f" % (float(i) / 10.0))
		last = share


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
