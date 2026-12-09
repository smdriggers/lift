extends TestCase


func _ladder_graph() -> ShipNavGraph:
	# A keel with a ladder up to a catwalk: k0 - k1 - k2 on the floor, k1 climbs to t, t - c.
	var g := ShipNavGraph.new()
	var k0 := g.add_point(Vector3(0, 0, 0))
	var k1 := g.add_point(Vector3(0, 0, 10))
	var k2 := g.add_point(Vector3(0, 0, 20))
	var t := g.add_point(Vector3(0, 20, 10))
	var c := g.add_point(Vector3(0, 20, 0))
	g.connect_points(k0, k1)
	g.connect_points(k1, k2)
	g.connect_points(k1, t, true)
	g.connect_points(t, c)
	return g


func test_path_goes_up_the_ladder() -> void:
	var g := _ladder_graph()
	var p := g.path(0, 4)
	check(p.size() == 4, "k0, k1, top, catwalk (%s)" % [p])
	check(g.is_climb(p[1], p[2]), "the middle step is a climb")
	check(not g.is_climb(p[0], p[1]), "the first is a walk")
	check_near(g.path_length(p), 10.0 + 20.0 + 10.0, 1e-4, "length")


func test_unreachable_is_empty() -> void:
	var g := _ladder_graph()
	var lone := g.add_point(Vector3(50, 0, 0))
	check(g.path(0, lone).is_empty(), "no path to an unconnected point")


func test_nearest_prefers_same_level() -> void:
	var g := _ladder_graph()
	# Right under the catwalk end: the floor point is farther in straight line terms but level.
	check(g.nearest(Vector3(0, 0.5, 3)) == 0, "the floor point, not the catwalk above")
	check(g.nearest(Vector3(0, 19.8, 2)) == 4, "the catwalk point from up there")


func test_split_ladder_keeps_climb() -> void:
	var g := _ladder_graph()
	var mid := g.split_edge(1, 3, Vector3(0, 12, 10))
	check(g.is_climb(1, mid) and g.is_climb(mid, 3), "both halves are ladder")
	var p := g.path(0, mid)
	check(p.size() == 3 and p[2] == mid, "path stops part-way up")


func test_jump_edges() -> void:
	var g := ShipNavGraph.new()
	var a := g.add_point(Vector3(0, 0, 0))
	var b := g.add_point(Vector3(0, 0, 1.2))
	g.connect_kind(a, b, ShipNavGraph.Edge.JUMP)
	check(g.edge_kind(b, a) == ShipNavGraph.Edge.JUMP, "a jump either way")
	check(not g.is_climb(a, b), "not a ladder")
	var m := g.split_edge(a, b, Vector3(0, 0, 0.6))
	check(g.edge_kind(a, m) == ShipNavGraph.Edge.JUMP, "split keeps the kind")
	g.connect_points(a, b)
	check(g.edge_kind(a, b) == ShipNavGraph.Edge.WALK, "reconnecting as a walk clears it")


func test_attach_point_splits_the_nearest_edge() -> void:
	var g := _ladder_graph()
	var n0 := g.point_count()
	# Beside the ladder, 12 m up: lands on the ladder edge, which stays a climb.
	var mid := g.attach_point(Vector3(0.4, 12, 10.3))
	check(g.point_count() == n0 + 1, "one point added")
	check(g.position(mid).is_equal_approx(Vector3(0, 12, 10)), "on the ladder (%s)" % g.position(mid))
	check(g.is_climb(1, mid), "still a ladder")
	# Close to an existing point: reuse it.
	check(g.attach_point(Vector3(0.1, 0.0, 10.1)) == 1, "snaps to the keel point")
	check(g.point_count() == n0 + 1, "nothing added")
