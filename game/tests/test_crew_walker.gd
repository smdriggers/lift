extends TestCase


func _graph() -> ShipNavGraph:
	# Floor 0 -> 4 m along z, hop a 1 m gap, then a 3 m ladder straight up.
	var g := ShipNavGraph.new()
	var a := g.add_point(Vector3(0, 0, 0))
	var b := g.add_point(Vector3(0, 0, 4))
	var c := g.add_point(Vector3(0, 0, 5))
	var d := g.add_point(Vector3(0, 3, 5))
	g.connect_points(a, b)
	g.connect_kind(b, c, ShipNavGraph.Edge.JUMP)
	g.connect_points(c, d, true)
	return g


func _walker() -> CrewWalker:
	var g := _graph()
	var w := CrewWalker.new(CrewData.new())
	w.speed = 2.0
	w.set_path(Vector3(0, 0, 0), g, g.path(0, 3))
	return w


func test_walks_hops_and_climbs_in_time() -> void:
	var w := _walker()
	var data := CrewData.new()
	var expect := 4.0 / 2.0 + data.jump_time + 3.0 / data.climb_speed
	check_near(w.time_left(), expect, 1e-3, "time estimate")
	var t := 0.0
	while not w.done() and t < 30.0:
		w.advance(1.0 / 60.0)
		t += 1.0 / 60.0
	check(w.done(), "arrives")
	check_near(t, expect, 0.05, "takes as long as estimated")
	check(w.position.is_equal_approx(Vector3(0, 3, 5)), "ends at the top (%s)" % w.position)


func test_jump_arcs_and_climb_is_vertical() -> void:
	var w := _walker()
	w.advance(2.0) # end of the walk
	check(not w.climbing() and w.current_kind() == ShipNavGraph.Edge.JUMP, "now hopping")
	w.advance(CrewData.new().jump_time * 0.5)
	check(w.position.y > 0.3, "mid-hop is in the air (%.2f)" % w.position.y)
	w.advance(CrewData.new().jump_time * 0.5 + 0.5)
	check(w.climbing(), "on the ladder")
	check(w.heading() == Vector3.ZERO, "no flat heading while climbing")


func test_big_step_crosses_segments() -> void:
	var w := _walker()
	w.advance(100.0)
	check(w.done() and w.position.is_equal_approx(Vector3(0, 3, 5)), "one long step finishes")
