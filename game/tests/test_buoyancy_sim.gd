extends TestCase

const DT := 1.0 / 60.0
const H := 600.0


func _sim() -> BuoyancySim:
	var b := BuoyancySim.new(ShipDims.gas_cell_volumes())
	b.weigh_off(H)
	return b


func _run(b: BuoyancySim, seconds: float, h: float = H, throttle: float = 0.0) -> void:
	for i: int in int(seconds / DT):
		b.step(DT, h, throttle)


func test_air_density_matches_isa() -> void:
	check_near(BuoyancySim.air_density(0.0), 1.225, 0.0001, "sea level")
	check_near(BuoyancySim.air_density(1000.0), 1.112, 0.002, "1000 m")
	check_near(BuoyancySim.altitude_for_density(BuoyancySim.air_density(1500.0)), 1500.0, 0.5, "inverse")


func test_weigh_off_is_neutral_with_headroom() -> void:
	var b := _sim()
	check_near(b.net_lift_kg(), 0.0, 1.0, "neutral after weigh-off")
	check(b.pressure_height() > H + 500.0, "pressure height well above the start (got %.0f)" % b.pressure_height())
	_run(b, 10.0)
	check_near(b.net_lift_kg(), 0.0, 1.0, "stays neutral with nothing happening")


func test_ballast_release_adds_lift_and_runs_out() -> void:
	var b := _sim()
	b.release_ballast(0)
	_run(b, 1.0)
	check_near(b.net_lift_kg(), b.data.ballast_drain_rate, 1.0, "draining bag lightens the ship at the drain rate")
	_run(b, 10.0)
	check_near(b.net_lift_kg(), b.data.ballast_bag_mass, 1.0, "the whole bag is gone")
	check_near(b.ballast[0], 0.0, 0.001, "bag empty")
	check_near(b.ballast[1], b.data.ballast_bag_mass, 0.001, "other bags untouched")


func test_ballast_can_be_stopped_part_way() -> void:
	var b := _sim()
	b.release_ballast(0)
	_run(b, 3.0)
	b.stop_ballast(0)
	var left := b.ballast[0]
	check_near(left, b.data.ballast_bag_mass - 3.0 * b.data.ballast_drain_rate, 1.0, "three seconds' worth let out")
	check(left > 0.0, "some water kept")
	_run(b, 10.0)
	check_near(b.ballast[0], left, 0.001, "shut valve holds the rest")
	check_near(b.net_lift_kg(), b.data.ballast_bag_mass - left, 1.0, "lift gained is just what was dropped")
	b.release_ballast(0)
	_run(b, 20.0)
	check_near(b.ballast[0], 0.0, 0.001, "reopened, it drains the rest")
	check(b.ballast_released[0] == 0, "an empty bag's valve shuts itself")
	b.release_ballast(0)
	check(b.ballast_released[0] == 0, "an empty bag can't be opened")


func test_venting_loses_lift_permanently() -> void:
	var b := _sim()
	b.vent_open = 1.0
	_run(b, 5.0)
	b.vent_open = 0.0
	var lost := -b.net_lift_kg()
	check_near(lost, b.data.vent_rate * 5.0 * b.data.lift_per_std_m3, 5.0, "lift lost matches vent rate")
	_run(b, 5.0)
	check_near(-b.net_lift_kg(), lost, 0.5, "lift does not come back")


func test_holes_leak_until_patched() -> void:
	var b := _sim()
	var id := b.add_damage(10, Vector3(0, 5, 0))
	check(b.open_hole_count() == 1, "one hole")
	var expected := b.leak_rate(H) * 10.0 * b.data.lift_per_std_m3
	var before := b.net_lift_kg()
	_run(b, 10.0)
	var lost := before - b.net_lift_kg()
	check(expected > 0.1, "an open hole has a leak rate")
	check_near(lost, expected, expected * 0.05, "hole leaks at its rate")
	b.patch_hole(id)
	check(b.open_hole_count() == 0, "patched")
	_run(b, 10.0)
	check_near(before - b.net_lift_kg(), lost, 0.01, "patch stops the leak but lost gas stays lost")


func test_nearby_hits_grow_one_hole() -> void:
	var b := _sim()
	var a := b.add_damage(4, Vector3(0, 5, 0))
	var c := b.add_damage(4, Vector3(1, 5, 0))
	var d := b.add_damage(4, Vector3(8, 5, 0))
	var e := b.add_damage(5, Vector3(1, 5, 0))
	check(a == c, "close hit enlarges the same hole")
	check(a != d, "far hit opens a new hole")
	check(a != e, "a hit in another cell opens a new hole")
	check_near(b.hole_area[a], 2.0 * b.data.hole_area_per_hit, 0.0001, "hole doubled")


func test_climbing_past_pressure_height_vents() -> void:
	var b := _sim()
	var ph := b.pressure_height()
	_run(b, 1.0, ph - 50.0)
	check(not b.auto_venting, "no venting below pressure height")
	var gas_before := b.total_gas()
	_run(b, 1.0, ph + 200.0)
	check(b.auto_venting, "venting above pressure height")
	check(b.total_gas() < gas_before, "gas lost")
	check_near(b.pressure_height(), ph + 200.0, 1.0, "new pressure height is where we climbed to")


func test_fuel_burn_lightens_the_ship() -> void:
	var b := _sim()
	_run(b, 60.0, H, 1.0)
	check_near(b.net_lift_kg(), b.data.fuel_burn_at_full * 60.0, 0.1, "a minute at full burns fuel")


func test_condensers_refill_a_bag_only_with_the_engines_running() -> void:
	var b := _sim()
	b.release_ballast(0)
	_run(b, 10.0)
	check_near(b.ballast[0], 0.0, 0.001, "bag drained")
	b.fill_ballast(0)
	check(b.ballast_released[0] == 0, "filling shuts the bag's release valve")
	_run(b, 10.0)
	check_near(b.ballast[0], 0.0, 0.001, "no water with the engines stopped")
	_run(b, 60.0, H, 1.0)
	check_near(b.ballast[0], b.data.water_recovery_at_full * 60.0, 0.5, "a minute at full recovers water")
	_run(b, 60.0, H, 0.5)
	check_near(b.ballast[0], b.data.water_recovery_at_full * 90.0, 0.5, "half throttle recovers half as fast")
	_run(b, 900.0, H, 1.0)
	check_near(b.ballast[0], b.data.ballast_bag_mass, 0.001, "stops when the bag is full")
	check_near(b.water_recovered, b.data.ballast_bag_mass, 0.5, "recovered total")
	check_near(b.ballast[1], b.data.ballast_bag_mass, 0.001, "other bags untouched")


func test_fill_toggles_and_release_cancels_it() -> void:
	var b := _sim()
	b.fill_ballast(2)
	check(b.fill_bag == 2, "filling bag 2")
	b.fill_ballast(2)
	check(b.fill_bag == -1, "the same bag again stops filling")
	b.fill_ballast(3)
	b.release_ballast(3)
	check(b.fill_bag == -1, "releasing the bag being filled stops the fill")
	b.fill_ballast(9)
	check(b.fill_bag == -1, "no such bag")


func _trim_sim() -> BuoyancySim:
	var vols := PackedFloat32Array([3000.0, 3000.0, 3000.0, 3000.0])
	var zs := PackedFloat32Array([-60.0, -20.0, 20.0, 60.0])
	var b := BuoyancySim.new(vols, null, zs)
	b.weigh_off(500.0)
	return b


func test_weighed_off_level() -> void:
	check_near(_trim_sim().trim_deg(), 0.0, 1e-4, "level after weigh-off")


func test_losing_gas_forward_trims_nose_down() -> void:
	var b := _trim_sim()
	b.gas[0] *= 0.5
	check(b.trim_deg() < -0.5, "nose down (%.2f°)" % b.trim_deg())
	b = _trim_sim()
	b.gas[3] *= 0.5
	check(b.trim_deg() > 0.5, "losing gas aft: nose up (%.2f°)" % b.trim_deg())


func test_dropping_ballast_forward_trims_nose_up() -> void:
	var b := _trim_sim()
	b.ballast[0] = 0.0
	var fwd := b.trim_deg()
	check(fwd > 0.0, "forward bag dropped: nose up (%.2f°)" % fwd)
	b.ballast[b.ballast.size() - 1] = 0.0
	check_near(b.trim_deg(), 0.0, 0.05, "then the matching aft bag levels it again")


func test_trim_is_capped() -> void:
	var b := _trim_sim()
	b.data.trim_stiffness = 1000.0
	b.gas[0] = 0.0
	b.gas[1] = 0.0
	check_near(absf(b.trim_deg()), b.data.max_trim_deg, 1e-4, "capped")


func test_dropping_ordnance_lightens_and_trims() -> void:
	var d := BuoyancyData.new()
	var b := BuoyancySim.new(PackedFloat32Array([30000.0, 30000.0]), d, PackedFloat32Array([-20.0, 20.0]))
	b.ordnance_mass = 2000.0
	b.ordnance_z = -5.0
	b.weigh_off(500.0)
	var lift0 := b.net_lift_kg()
	b.drop_ordnance(500.0)
	check_near(b.net_lift_kg() - lift0, 500.0, 1e-3, "500 kg of bombs gone: 500 kg more lift")
	check(b.trim_moment() > 0.0, "weight gone from forward of amidships: nose up")
	b.drop_ordnance(5000.0)
	check_near(b.ordnance_mass, 0.0, 1e-6, "never below empty")
