extends TestCase

const JOG_SPEED := 2.0 # m/s, 6.6 ft/s from DESIGN.md §5.1


func test_keel_floor_is_zero_amidships() -> void:
	check_near(ShipDims.keel_floor_y(0.0), 0.0, 0.0001, "ship-space origin is on the keel floor")


func test_hull_radius_profile() -> void:
	var widest := 0.0
	var z := -ShipDims.LENGTH * 0.5
	while z < ShipDims.LENGTH * 0.5:
		widest = maxf(widest, ShipDims.hull_radius(z))
		z += 0.1
	check_near(widest, ShipDims.RADIUS, 0.01, "greatest radius is RADIUS")
	check(ShipDims.hull_radius(0.0) > ShipDims.RADIUS - 0.5, "nearly full radius amidships")
	check_near(ShipDims.hull_radius(-ShipDims.LENGTH * 0.5), 0.0, 0.0001, "zero at the nose")
	check_near(ShipDims.hull_radius(ShipDims.LENGTH * 0.5), 0.0, 0.0001, "zero at the tail")


func test_keel_runs_most_of_the_ship() -> void:
	var ext := ShipDims.keel_extent()
	check(ext.x < -85.0, "keel reaches well forward (got %.1f)" % ext.x)
	check(ext.y > 85.0, "keel reaches well aft (got %.1f)" % ext.y)
	check(ext.y > ShipDims.station_z(0.0), "keel reaches aft of main ring 0, under the fins (got %.1f)" % ext.y)
	check(ext.x < ShipDims.CONTROL_CAR_Z - 10.0, "keel passes over the control car and chin turret")


func test_keel_is_walkable() -> void:
	var ext := ShipDims.keel_extent()
	var z := ext.x
	while z <= ext.y:
		check(ShipDims.keel_slope(z) <= ShipDims.KEEL_MAX_SLOPE + 0.01, "slope at z=%.1f is walkable" % z)
		z += 1.0


func test_full_keel_jog_takes_about_a_minute_and_a_half() -> void:
	var ext := ShipDims.keel_extent()
	var seconds := (ext.y - ext.x) / JOG_SPEED
	check(seconds > 80.0 and seconds < 110.0, "keel jog time %.0f s (design: ~103 s for the full hull)" % seconds)


func test_gas_cells_cover_the_frame() -> void:
	check(ShipDims.GAS_CELL_COUNT == 17, "LZ 127's 17 cells")
	check(ShipDims.gas_cell_index(0.0) >= 0, "a cell amidships")
	check(ShipDims.gas_cell_index(-ShipDims.LENGTH * 0.5) == -1, "no cell at the nose tip")
	for i: int in ShipDims.GAS_CELL_COUNT:
		check(ShipDims.gas_cell_index(ShipDims.gas_cell_z(i)) == i, "cell %d centre maps back" % i)
	var total := 0.0
	for v: float in ShipDims.gas_cell_volumes():
		total += v
	check_near(total, ShipDims.GAS_VOLUME, 1.0, "volumes sum to the ship's capacity")


func test_hole_patch_points_by_height() -> void:
	var ladders: Array[Vector2] = [Vector2(ShipDims.frame_z(9), 1.0), Vector2(ShipDims.frame_z(10), 1.0)]
	var z := ShipDims.gas_cell_z(9) - 2.0
	var r := ShipDims.hull_radius(z)
	var low: Array = GasDamage.patch_for(Vector3(0.5, ShipDims.AXIS_Y - r * 0.95, z), ladders)
	check(low[1] == GasDamage.Kind.KEEL, "a low hit is patched from the keel")
	var flank: Array = GasDamage.patch_for(Vector3(r * 0.95, ShipDims.AXIS_Y + 3.5, z), ladders)
	check(flank[1] == GasDamage.Kind.FACE, "a hit high on the flank is patched from a ladder")
	var fp: Vector3 = flank[0]
	check_near(fp.z, ShipDims.frame_z(9) + ShipDims.CELL_GAP * 0.5, 0.001, "on the face by the nearer ring")
	check_near(fp.y, ShipDims.AXIS_Y + 3.5, 0.001, "at the hit's height")
	var side: Array = GasDamage.patch_for(Vector3(-r * 0.99, ShipDims.AXIS_Y + 1.0, z), ladders)
	check(side[1] == GasDamage.Kind.SIDE, "a hit square on the flank is patched from the side catwalk")
	var sp: Vector3 = side[0]
	check(sp.x < 0.0 and absf(sp.x) < ShipDims.side_catwalk_x(sp.z) - ShipDims.SIDE_CATWALK_HALF_WIDTH, "on the cell's port flank, inboard of the catwalk")
	check_near(sp.y, ShipDims.side_catwalk_y() + GasDamage.SIDE_HOLE_HEIGHT, 0.001, "at reach above the catwalk")
	var high: Array = GasDamage.patch_for(Vector3(-0.5, ShipDims.AXIS_Y + r * 0.95, z), ladders)
	check(high[1] == GasDamage.Kind.DORSAL, "a high hit is patched from the dorsal catwalk")
	check((high[0] as Vector3).x < 0.0, "on the side it was hit")
	var none: Array[Vector2] = []
	var no_ladder: Array = GasDamage.patch_for(Vector3(r * 0.95, ShipDims.AXIS_Y, z), none)
	check(no_ladder[1] == GasDamage.Kind.KEEL, "no ladder at either ring: back to the keel")
