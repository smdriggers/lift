class_name ShipDims
extends RefCounted

## Ship dimensions and hull profile, in ship space (DESIGN.md §5.1).
## Ship space: origin amidships at keel-floor level, forward = -Z, up = +Y, meters.

const LENGTH := 207.3          # 680 ft
const RADIUS := 12.0           # 79 ft diameter / 2, rounded
const AXIS_Y := 11.5           # hull centreline height above the keel floor amidships
const KEEL_FLOOR_OFFSET := 0.5 # keel floor sits this far above the hull bottom
const KEEL_MAX_SLOPE := 0.3    # the keel stops where the hull curves up more steeply than this
const PROFILE_EXPONENT := 0.45 # hull fullness: lower = blunter ends
const CONTROL_CAR_Z := -62.0   # centre of the control car (front gondola)


## Hull radius at a station along the ship. Zero at the nose and tail.
static func hull_radius(z: float) -> float:
	var u := (z + LENGTH * 0.5) / LENGTH
	var k := clampf(4.0 * u * (1.0 - u), 0.0, 1.0)
	return RADIUS * pow(k, PROFILE_EXPONENT)


## Height of the keel walkway at z. It follows the bottom of the hull.
static func keel_floor_y(z: float) -> float:
	return AXIS_Y - hull_radius(z) + KEEL_FLOOR_OFFSET


static func keel_slope(z: float) -> float:
	return absf(keel_floor_y(z + 0.25) - keel_floor_y(z - 0.25)) / 0.5


## Fore and aft ends of the keel corridor: (z_forward, z_aft).
static func keel_extent() -> Vector2:
	var z_fwd := 0.0
	while z_fwd > -LENGTH * 0.5 + 1.0 and keel_slope(z_fwd - 0.5) <= KEEL_MAX_SLOPE:
		z_fwd -= 0.5
	var z_aft := 0.0
	while z_aft < LENGTH * 0.5 - 1.0 and keel_slope(z_aft + 0.5) <= KEEL_MAX_SLOPE:
		z_aft += 0.5
	return Vector2(z_fwd, z_aft)


# --- Frame rings and gas cells (DESIGN.md §5.1: about 20 cells) -------------

const FRAME_RINGS := 21
const FRAME_END_MARGIN := 8.0  # first and last ring sit this far in from nose and tail
const GAS_CELL_COUNT := FRAME_RINGS - 1
## Gas cells: the gap between neighbouring cells at a frame ring (room for a ring ladder),
## and the headroom kept over them for the dorsal catwalk. Cell bottoms sit CELL_ABOVE_KEEL
## over the keel floor.
const CELL_GAP := 1.6
const CELL_ABOVE_KEEL := 2.8
## The dorsal catwalk floor sits this far below the top of the hull.
const DORSAL_BELOW_TOP := 2.2
const DORSAL_HALF_WIDTH := 1.1


static func frame_spacing() -> float:
	return (LENGTH - 2.0 * FRAME_END_MARGIN) / float(FRAME_RINGS - 1)


static func frame_z(i: int) -> float:
	return -LENGTH * 0.5 + FRAME_END_MARGIN + frame_spacing() * i


## Centre of gas cell i (cells sit between consecutive frame rings).
static func gas_cell_z(i: int) -> float:
	return frame_z(i) + frame_spacing() * 0.5


## Index of the gas cell at z, or -1 if z is outside every cell.
static func gas_cell_index(z: float) -> int:
	var u := (z - frame_z(0)) / frame_spacing()
	if u < 0.0 or u >= float(GAS_CELL_COUNT):
		return -1
	return int(u)


## Height of the dorsal catwalk floor at z. It follows the top of the hull.
static func dorsal_floor_y(z: float) -> float:
	return AXIS_Y + hull_radius(z) - DORSAL_BELOW_TOP


## Radius of gas cell i, drawn as a cylinder: it fits between the keel and the dorsal
## catwalk at both of its ends.
static func gas_cell_radius(i: int) -> float:
	var r := minf(hull_radius(frame_z(i)), hull_radius(frame_z(i + 1)))
	return maxf(r - (CELL_ABOVE_KEEL + DORSAL_BELOW_TOP + KEEL_FLOOR_OFFSET + 0.1) * 0.5, 0.0)


## Height of gas cell i's axis.
static func gas_cell_axis_y(i: int) -> float:
	var r := minf(hull_radius(frame_z(i)), hull_radius(frame_z(i + 1)))
	return AXIS_Y - r + KEEL_FLOOR_OFFSET + CELL_ABOVE_KEEL + gas_cell_radius(i)


## Full volume of each gas cell, m³. Proportions follow the hull; the total is the
## Shenandoah's gas capacity (2,100,000 ft³ ≈ 59,500 m³).
const GAS_VOLUME := 59500.0


static func gas_cell_volumes() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := 0.0
	for i: int in GAS_CELL_COUNT:
		var r := maxf(hull_radius(gas_cell_z(i)) - 0.5, 0.0)
		out.append(r * r)
		total += r * r
	for i: int in GAS_CELL_COUNT:
		out[i] = out[i] / total * GAS_VOLUME
	return out
