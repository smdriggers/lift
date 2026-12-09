extends TestCase


func test_no_drag_matches_free_fall() -> void:
	var h := 500.0
	var v := 20.0
	var t := PackedFloat32Array([0.0])
	var p := BombsightSim.predict_impact(Vector3(0.0, h, 0.0), Vector3(v, 0.0, 0.0), 0.0, 0.0, t)
	var t_fall := sqrt(2.0 * h / 9.81)
	check_near(t[0], t_fall, 0.1, "fall time")
	check_near(p.x, v * t_fall, 2.0, "carried forward by the ship's speed")
	check_near(p.y, 0.0, 1e-3, "on the ground plane")


func test_drag_shortens_the_throw() -> void:
	var a := BombsightSim.predict_impact(Vector3(0.0, 600.0, 0.0), Vector3(25.0, 0.0, 0.0), 0.0, 0.0)
	var b := BombsightSim.predict_impact(Vector3(0.0, 600.0, 0.0), Vector3(25.0, 0.0, 0.0), 1.6e-4, 0.0)
	check(b.x < a.x, "drag lands it shorter (%.1f < %.1f)" % [b.x, a.x])


func test_below_ground_has_no_impact() -> void:
	var p := BombsightSim.predict_impact(Vector3(0.0, 10.0, 0.0), Vector3.ZERO, 0.0, 20.0)
	check(p.x == INF, "already below the plane")


func test_matches_the_falling_bomb_model() -> void:
	# Fly a bomb exactly as BombBay does at 60 Hz and compare.
	var drag := 1.6e-4
	var pos := Vector3(3.0, 450.0, -7.0)
	var vel := Vector3(-12.0, 0.5, 18.0)
	var predicted := BombsightSim.predict_impact(pos, vel, drag, 100.0)
	var p := pos
	var v := vel
	for i: int in 60 * 60:
		var a := p
		v = Ballistics.step_velocity(v, drag, 1.0 / 60.0)
		p += v / 60.0
		if p.y <= 100.0:
			p = a.lerp(p, (a.y - 100.0) / (a.y - p.y))
			break
	check(predicted.distance_to(p) < 1.5, "prediction within 1.5 m of the flown bomb (%.2f)" % predicted.distance_to(p))

