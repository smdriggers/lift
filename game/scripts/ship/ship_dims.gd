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
