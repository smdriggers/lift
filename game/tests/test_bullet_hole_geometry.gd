extends TestCase


func test_holes_sit_on_the_envelope() -> void:
	for a: float in [0.0, 0.7, PI * 0.5, 2.5, -1.2]:
		var p := BulletHoleGeometry.surface_point(10.0, a)
		var rho := Vector2(p.x, p.y - ShipDims.AXIS_Y).length()
		var r := ShipDims.hull_radius(10.0)
		check(rho <= r + 0.001 and rho > r - 0.05, "on the panel, inside the true circle (a=%.2f, %.3f vs %.3f)" % [a, rho, r])
		check_near(BulletHoleGeometry.angle_of(p), a, 0.001, "angle round trip")


func test_normal_points_out() -> void:
	var n := BulletHoleGeometry.surface_normal(0.0, 0.3)
	check(n.dot(Vector3(cos(0.3), sin(0.3), 0.0)) > 0.99, "amidships the normal points straight out")
	var nose := BulletHoleGeometry.surface_normal(-ShipDims.LENGTH * 0.45, PI * 0.5)
	check(nose.z < -0.2, "near the nose it leans forward (z %.2f)" % nose.z)


func test_light_from_above_stops_on_the_cell_top() -> void:
	var cell := ShipDims.gas_cell_index(0.0)
	var z := ShipDims.gas_cell_z(cell)
	var o := BulletHoleGeometry.surface_point(z, PI * 0.5, -0.02)
	var top := ShipDims.gas_cell_axis_y(cell) + ShipDims.gas_cell_radius(cell)
	check_near(BulletHoleGeometry.beam_length(o, Vector3.DOWN, 40.0), o.y - top, 0.01, "stops on the cell")


func test_light_down_the_gap_between_cells_goes_on() -> void:
	var z := ShipDims.frame_z(ShipDims.gas_cell_index(0.0))
	var o := BulletHoleGeometry.surface_point(z, PI * 0.5, -0.02)
	var t := BulletHoleGeometry.beam_length(o, Vector3.DOWN, 40.0)
	check(t > 2.0 * ShipDims.hull_radius(z) - 1.0, "falls the height of the hull (%.1f m)" % t)


func test_light_leaving_the_hull_stops_there() -> void:
	# In at a shallow angle across the top, it leaves again a chord's length on (2 r sin 11°).
	var o := BulletHoleGeometry.surface_point(0.0, PI * 0.5, -0.02)
	var d := Vector3(1.0, -0.2, 0.0).normalized()
	var t := BulletHoleGeometry.hull_exit(o, d, 60.0)
	var chord := 2.0 * ShipDims.hull_radius(0.0) * sin(atan(0.2))
	check(t < chord and t > chord - 0.6, "leaves a chord on, short of the cover (%.2f of %.2f m)" % [t, chord])


func test_packing_round_trip() -> void:
	var bytes := BulletHoleGeometry.pack(-87.234, -2.9)
	bytes.append_array(BulletHoleGeometry.pack(101.5, 1.0))
	var h0 := BulletHoleGeometry.unpack(bytes, 0)
	var h1 := BulletHoleGeometry.unpack(bytes, 1)
	check_near(h0.x, -87.23, 0.006, "z to the centimetre")
	check_near(h0.y, -2.9, 0.0002, "angle")
	check_near(h1.x, 101.5, 0.006, "second z")
	check_near(h1.y, 1.0, 0.0002, "second angle")


func test_fast_hull_radius_matches() -> void:
	var worst := 0.0
	var z := -ShipDims.LENGTH * 0.5
	while z < ShipDims.LENGTH * 0.5:
		worst = maxf(worst, absf(BulletHoleGeometry.fast_hull_radius(z) - ShipDims.hull_radius(z)))
		z += 0.037
	check(worst < 0.005, "table within 5 mm of the profile (worst %.4f m)" % worst)
