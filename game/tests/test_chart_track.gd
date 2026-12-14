extends TestCase


func test_bearings_are_true_compass_courses() -> void:
	check_near(ChartTrack.bearing(Vector2.ZERO, Vector2(0.0, -1000.0)), 0.0, 1e-3, "north is -z")
	check_near(ChartTrack.bearing(Vector2.ZERO, Vector2(1000.0, 0.0)), 90.0, 1e-3, "east is +x")
	check_near(ChartTrack.bearing(Vector2.ZERO, Vector2(-1000.0, 1000.0)), 225.0, 1e-3, "south-west")
	check_near(ChartTrack.distance(Vector2(3.0, 4.0), Vector2.ZERO), 5.0, 1e-5, "distance")


func test_track_pencils_every_spacing() -> void:
	var t := ChartTrack.new(150.0)
	var added := 0
	for i: int in 100:
		if t.record(float(i) * 20.0, 0.0, float(i)):
			added += 1
	check(added == t.points.size(), "returns whether a point went down")
	# 2 km in 20 m steps: a point at the start, then every 160 m (the first step past 150 m).
	check(t.points.size() >= 12 and t.points.size() <= 14, "about one point per 150 m (%d)" % t.points.size())
	check_near(t.length(), 1920.0, 1.0, "the track's length follows the ship")
	check(not t.record(1985.0, 0.0, 200.0), "standing still adds nothing")


func test_track_thins_its_old_half() -> void:
	var t := ChartTrack.new(10.0, 100)
	for i: int in 400:
		t.record(float(i) * 20.0, 0.0, float(i))
	check(t.points.size() <= 100, "kept within its cap (%d)" % t.points.size())
	check_near(t.points[0].x, 0.0, 1e-3, "keeps the departure")
	check_near(t.points[t.points.size() - 1].x, 399.0 * 20.0, 1e-3, "and the latest point")


func test_time_ticks_fall_on_whole_intervals() -> void:
	var track := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(600.0, 0.0, 600.0), Vector3(600.0, 600.0, 1200.0)])
	var ticks := ChartTrack.time_ticks(track, 300.0)
	check(ticks.size() == 4, "ticks at 300, 600, 900 and 1200 s (%d)" % ticks.size())
	check(ticks[0].distance_to(Vector3(300.0, 0.0, 300.0)) < 1e-3, "the first halfway along the first leg")
	check(ticks[2].distance_to(Vector3(600.0, 300.0, 900.0)) < 1e-3, "the third on the second leg")


func test_zoomed_view_stays_inside_the_chart() -> void:
	var area := Rect2(-10000.0, -8000.0, 30000.0, 20000.0)
	check(ChartTrack.view_rect(area, 1.0, Vector2(123.0, 456.0)) == area, "no zoom shows it all")
	var v := ChartTrack.view_rect(area, 4.0, Vector2(5000.0, 0.0))
	check_near(v.size.x, 7500.0, 1e-3, "a quarter of the width at 4x")
	check_near(v.get_center().x, 5000.0, 1e-3, "centred where asked")
	var edge := ChartTrack.view_rect(area, 4.0, Vector2(99999.0, -99999.0))
	check(area.encloses(edge), "pushed past the edge it stops at the edge")
	check_near(edge.end.x, area.end.x, 1e-3, "flush with the east edge")
	check_near(edge.position.y, area.position.y, 1e-3, "flush with the north edge")


func test_grid_gets_finer_as_the_view_narrows() -> void:
	check_near(ChartTrack.grid_step(40000.0), 5000.0, 1e-3, "5 km over a wide view")
	check_near(ChartTrack.grid_step(10000.0), 2000.0, 1e-3, "2 km at 10 km across")
	check(ChartTrack.grid_step(3000.0) < ChartTrack.grid_step(10000.0), "finer still when close")


func test_frame_fits_the_marks_at_the_sheet_shape() -> void:
	var marks := PackedVector2Array([Vector2(0.0, 0.0), Vector2(40000.0, -10000.0), Vector2(15000.0, 2000.0)])
	var area := ChartTrack.frame(marks, 5000.0, 1.5)
	check_near(area.size.x / area.size.y, 1.5, 1e-4, "the sheet's shape")
	for m: Vector2 in marks:
		check(area.grow(-4999.0).has_point(m), "every mark well inside: %s" % m)
	var uv := ChartTrack.to_sheet(area, Vector2(40000.0, -10000.0))
	check(ChartTrack.from_sheet(area, uv).distance_to(Vector2(40000.0, -10000.0)) < 1e-2, "sheet and world round-trip")
	check(ChartTrack.to_sheet(area, Vector2(0.0, -10000.0)).y < ChartTrack.to_sheet(area, Vector2(0.0, 2000.0)).y, "north is up the sheet")
