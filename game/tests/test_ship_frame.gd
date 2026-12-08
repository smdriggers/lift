extends TestCase

var pose := Transform3D(Basis.from_euler(Vector3(0.08, 1.2, 0.0)), Vector3(1200.0, 640.0, -3500.0))


func test_world_root_puts_ship_at_origin() -> void:
	var root := ShipFrame.world_root_transform(pose)
	check((root * pose.origin).length() < 0.001, "ship origin maps to scene origin")


func test_point_round_trip() -> void:
	var p := Vector3(3.0, -2.0, 40.0)
	var back := ShipFrame.world_to_ship_point(pose, ShipFrame.ship_to_world_point(pose, p))
	# float32 at ~3.5 km from the world origin: allow a millimetre.
	check(back.distance_to(p) < 0.001, "ship -> world -> ship returns the same point (error %.6f m)" % back.distance_to(p))


func test_world_root_matches_world_to_ship() -> void:
	var w := Vector3(900.0, 500.0, -3000.0)
	var via_root := ShipFrame.world_root_transform(pose) * w
	check(via_root.is_equal_approx(ShipFrame.world_to_ship_point(pose, w)), "World node placement agrees with world_to_ship_point")


func test_directions_ignore_translation() -> void:
	var d := Vector3(0.0, 0.0, -1.0)
	check_near(ShipFrame.ship_to_world_dir(pose, d).length(), 1.0, 0.0001, "unit length kept")
	check(ShipFrame.world_to_ship_dir(pose, ShipFrame.ship_to_world_dir(pose, d)).is_equal_approx(d), "direction round trip")


func test_projectiles_inherit_ship_velocity() -> void:
	var ship_vel := Vector3(0.0, 0.0, -27.0)
	var level := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var fwd := ShipFrame.muzzle_velocity_world(level, ship_vel, Vector3.FORWARD, 500.0)
	var aft := ShipFrame.muzzle_velocity_world(level, ship_vel, Vector3.BACK, 500.0)
	check_near(fwd.length(), 527.0, 0.001, "firing ahead adds ship speed")
	check_near(aft.length(), 473.0, 0.001, "firing astern subtracts ship speed")
