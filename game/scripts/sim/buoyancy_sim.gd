class_name BuoyancySim
extends RefCounted

## Static lift for the ship: gas cells, masses, ballast, venting, leaks and pressure height
## (DESIGN.md §6.2–6.4, IMPLEMENTATION.md §4.4). Pure logic: no Node dependencies.
##
## Gas is tracked per cell as standard volume (sea-level m³). At altitude h the gas fills
## std * RHO0 / rho(h) m³. When that exceeds the cell's volume the excess vents
## automatically: that's the pressure height, a soft ceiling.

const G := 9.80665
## Sea-level air density, kg/m³ (ISA).
const RHO0 := 1.225

var data: BuoyancyData
## Full volume of each cell, m³.
var max_volume: PackedFloat64Array
## Gas in each cell, standard m³. Float64: per-tick leaks are tiny next to a cell's contents.
var gas: PackedFloat64Array
## Water left in each ballast bag, kg.
var ballast: PackedFloat32Array
## 1 while a bag is draining.
var ballast_released: PackedByteArray
## The bag the exhaust condensers' water goes to, or -1 (none).
var fill_bag: int = -1
## Water recovered over the sortie, kg (debrief and tests).
var water_recovered: float = 0.0
var fuel_mass: float
## Ship-space z of each gas cell's centre, for trim. Zeros = no trim from the gas.
var cell_z: PackedFloat32Array = PackedFloat32Array()
## Trim moment at weigh-off: the ship starts level.
var trim_baseline: float = 0.0
var ordnance_mass: float
## Ship-space z of the bomb bay, for trim.
var ordnance_z: float = 0.0
## Bridge gas valve, 0 (shut) .. 1 (fully open).
var vent_open: float = 0.0

# Holes, as parallel arrays indexed by hole id. Patched holes stay listed (ids are stable).
var hole_cell: PackedInt32Array = PackedInt32Array()
var hole_area: PackedFloat32Array = PackedFloat32Array()
var hole_position: PackedVector3Array = PackedVector3Array()
var hole_patched: PackedByteArray = PackedByteArray()

## True while some cell is full at pressure height (its automatic valve is venting).
var auto_venting: bool = false
## Totals for the debrief and tests, standard m³.
var gas_vented: float = 0.0
var gas_leaked: float = 0.0


func _init(p_volumes: PackedFloat32Array, p_data: BuoyancyData = null, p_cell_z: PackedFloat32Array = PackedFloat32Array()) -> void:
	cell_z = p_cell_z.duplicate()
	cell_z.resize(p_volumes.size())
	data = p_data if p_data != null else BuoyancyData.new()
	max_volume = PackedFloat64Array()
	for v: float in p_volumes:
		max_volume.append(v)
	gas = PackedFloat64Array()
	gas.resize(max_volume.size())
	ballast = PackedFloat32Array()
	ballast_released = PackedByteArray()
	for i: int in data.ballast_bag_count:
		ballast.append(data.ballast_bag_mass)
		ballast_released.append(0)
	fuel_mass = data.fuel_mass
	ordnance_mass = data.ordnance_mass


## ISA troposphere air density at altitude h (m), kg/m³.
static func air_density(h: float) -> float:
	return RHO0 * pow(maxf(1.0 - 2.25577e-5 * h, 0.05), 4.2559)


## Altitude at which the air has density rho (inverse of air_density).
static func altitude_for_density(rho: float) -> float:
	return (1.0 - pow(rho / RHO0, 1.0 / 4.2559)) / 2.25577e-5


func cell_count() -> int:
	return max_volume.size()


func total_gas() -> float:
	var t := 0.0
	for g: float in gas:
		t += g
	return t


func total_capacity() -> float:
	var t := 0.0
	for v: float in max_volume:
		t += v
	return t


## How full cell i is at altitude h, 0..1.
func cell_fill(i: int, h: float) -> float:
	if max_volume[i] <= 0.0:
		return 0.0
	return gas[i] * RHO0 / air_density(h) / max_volume[i]


func ballast_remaining() -> float:
	var t := 0.0
	for b: float in ballast:
		t += b
	return t


func total_mass() -> float:
	return data.structure_mass + data.crew_mass + data.ammo_mass + fuel_mass + ordnance_mass + ballast_remaining()


func gross_lift_kg() -> float:
	return total_gas() * data.lift_per_std_m3


## Static lift minus weight, kg. Positive = the ship wants to rise.
func net_lift_kg() -> float:
	return gross_lift_kg() - total_mass()


func net_force() -> float:
	return net_lift_kg() * G


## Altitude at which the current gas would fill the cells completely.
func pressure_height() -> float:
	var cap := total_capacity()
	if cap <= 0.0 or total_gas() <= 0.0:
		return 0.0
	return altitude_for_density(RHO0 * total_gas() / cap)


## Set the gas so the ship is neutrally buoyant at altitude h, filling cells in proportion
## to their size (the ground crew's weigh-off). Returns false if the cells can't hold enough.
func weigh_off(h: float) -> bool:
	var needed := total_mass() / data.lift_per_std_m3
	var capacity_std := total_capacity() * air_density(h) / RHO0
	var fraction := minf(needed / capacity_std, 1.0) if capacity_std > 0.0 else 0.0
	for i: int in cell_count():
		gas[i] = max_volume[i] * air_density(h) / RHO0 * fraction
	trim_baseline = 0.0
	trim_baseline = trim_moment()
	return needed <= capacity_std + 0.001


## Nose-up pitching moment from where lift and weight sit along the ship, relative to the
## weigh-off, kg·m. Lift forward and weight aft push the nose up. Fuel, crew, ammo and
## structure are treated as centred; ballast bags and gas cells are placed.
func trim_moment() -> float:
	var m := 0.0
	for i: int in cell_count():
		m -= gas[i] * data.lift_per_std_m3 * cell_z[i]
	for b: int in ballast.size():
		var z: float = data.ballast_bag_z[b] if b < data.ballast_bag_z.size() else 0.0
		m += ballast[b] * z
	m += ordnance_mass * ordnance_z
	return m - trim_baseline


## Trim angle, degrees, nose up positive.
func trim_deg() -> float:
	return clampf(trim_moment() / data.trim_stiffness, -data.max_trim_deg, data.max_trim_deg)


## A bomb has left the racks: its weight is gone at once (IMPLEMENTATION.md §4.8).
func drop_ordnance(kg: float) -> void:
	ordnance_mass = maxf(ordnance_mass - kg, 0.0)


func release_ballast(bag: int) -> void:
	if bag >= 0 and bag < ballast.size() and ballast[bag] > 0.0:
		ballast_released[bag] = 1
		if fill_bag == bag:
			fill_bag = -1


## Shut bag `bag`'s release valve, keeping whatever water is left in it.
func stop_ballast(bag: int) -> void:
	if bag >= 0 and bag < ballast.size():
		ballast_released[bag] = 0


## Send the condensers' water to `bag`, shutting its release valve; the same bag again (or -1)
## stops filling.
func fill_ballast(bag: int) -> void:
	if bag < 0 or bag >= ballast.size() or bag == fill_bag:
		fill_bag = -1
		return
	fill_bag = bag
	ballast_released[bag] = 0


## Record a hit on cell `cell` at ship-space `pos`. A hit near an existing open hole in the
## same cell enlarges it; otherwise a new hole opens. Returns the hole id.
func add_damage(cell: int, pos: Vector3) -> int:
	if cell < 0 or cell >= cell_count():
		return -1
	for id: int in hole_cell.size():
		if hole_cell[id] == cell and hole_patched[id] == 0 and hole_position[id].distance_to(pos) <= data.hole_merge_radius:
			hole_area[id] = minf(hole_area[id] + data.hole_area_per_hit, data.max_hole_area)
			return id
	hole_cell.append(cell)
	hole_area.append(data.hole_area_per_hit)
	hole_position.append(pos)
	hole_patched.append(0)
	return hole_cell.size() - 1


func patch_hole(id: int) -> void:
	if id >= 0 and id < hole_patched.size():
		hole_patched[id] = 1


func open_hole_count() -> int:
	var n := 0
	for p: int in hole_patched:
		if p == 0:
			n += 1
	return n


## Current total leak, standard m³/s, at altitude h.
func leak_rate(h: float) -> float:
	var t := 0.0
	for id: int in hole_cell.size():
		if hole_patched[id] == 0:
			t += _hole_leak(id, h)
	return t


func _hole_leak(id: int, h: float) -> float:
	var c := hole_cell[id]
	if gas[c] <= 0.0:
		return 0.0
	return hole_area[id] * data.leak_rate_per_m2 * clampf(cell_fill(c, h), 0.0, 1.0)


## Advance by dt at altitude h. `throttle` is the mean engine throttle magnitude, 0..1.
func step(dt: float, h: float, throttle: float = 0.0) -> void:
	fuel_mass = maxf(fuel_mass - data.fuel_burn_at_full * clampf(throttle, 0.0, 1.0) * dt, 0.0)

	if fill_bag >= 0 and fill_bag < ballast.size():
		var room := maxf(data.ballast_bag_mass - ballast[fill_bag], 0.0)
		var water := minf(data.water_recovery_at_full * clampf(throttle, 0.0, 1.0) * dt, room)
		ballast[fill_bag] += water
		water_recovered += water

	for b: int in ballast.size():
		if ballast_released[b] != 0:
			ballast[b] = maxf(ballast[b] - data.ballast_drain_rate * dt, 0.0)
			if ballast[b] <= 0.0:
				ballast_released[b] = 0

	for id: int in hole_cell.size():
		if hole_patched[id] == 0:
			var c := hole_cell[id]
			var loss := minf(_hole_leak(id, h) * dt, gas[c])
			gas[c] -= loss
			gas_leaked += loss

	if vent_open > 0.0:
		var total := total_gas()
		if total > 0.0:
			var vent := minf(data.vent_rate * clampf(vent_open, 0.0, 1.0) * dt, total)
			for i: int in cell_count():
				var loss := vent * gas[i] / total
				gas[i] -= loss
			gas_vented += vent

	# Pressure height: gas expanding past a full cell escapes through the automatic valves.
	auto_venting = false
	var rho_ratio := air_density(h) / RHO0
	for i: int in cell_count():
		var full_std := max_volume[i] * rho_ratio
		if gas[i] >= full_std * (1.0 - 1e-9) and full_std > 0.0:
			gas_vented += maxf(gas[i] - full_std, 0.0)
			gas[i] = full_std
			auto_venting = true
