class_name ShipDims
extends RefCounted

## Ship dimensions and hull profile, in ship space (DESIGN.md §5.1).
## Ship space: origin amidships at keel-floor level, forward = -Z, up = +Y, meters.

const LENGTH := 236.6          # LZ 127 Graf Zeppelin (the user's call, 2026-12-09)
const RADIUS := 15.25          # 30.5 m greatest diameter / 2
const AXIS_Y := 14.4978        # hull centreline height above the keel floor amidships (z = 0, where
                               # the radius is 15.0 m: the greatest is further forward)
const KEEL_FLOOR_OFFSET := 0.5 # keel floor sits this far above the hull bottom
const KEEL_MAX_SLOPE := 0.3    # the keel stops where the hull curves up more steeply than this
const KEEL_MIN_RADIUS := 5.5   # ...or where the tail cone gets thinner than this (about ring 0)
const CONTROL_CAR_Z := -71.0   # centre of the control car (front gondola)
## Drawing stations (the LZ 127 plan's metres, measured forward from main ring 0) to ship z.
const STATION_ZERO_Z := 99.2

## The hull's outline, measured off refs/graf-zeppelin-plan.webp: (u, r/RADIUS) with u running
## 0 at the nose to 1 at the tail. A blunt nose, a long nearly parallel middle and a long
## tapering tail cone.
const PROFILE := [Vector2(0.0000, 0.000), Vector2(0.0027, 0.084), Vector2(0.0060, 0.143), Vector2(0.0141, 0.303), Vector2(0.0222, 0.403), Vector2(0.0304, 0.487), Vector2(0.0385, 0.546), Vector2(0.0466, 0.605), Vector2(0.0548, 0.655), Vector2(0.0629, 0.697), Vector2(0.0710, 0.731), Vector2(0.0792, 0.765), Vector2(0.0873, 0.790), Vector2(0.0954, 0.815), Vector2(0.1036, 0.832), Vector2(0.1117, 0.857), Vector2(0.1280, 0.882), Vector2(0.1443, 0.916), Vector2(0.1605, 0.941), Vector2(0.1768, 0.950), Vector2(0.1931, 0.966), Vector2(0.2093, 0.983), Vector2(0.2419, 0.992), Vector2(0.2744, 1.000), Vector2(0.3720, 1.000), Vector2(0.4534, 0.992), Vector2(0.5022, 0.983), Vector2(0.5347, 0.975), Vector2(0.5672, 0.966), Vector2(0.5916, 0.958), Vector2(0.6161, 0.941), Vector2(0.6405, 0.924), Vector2(0.6649, 0.899), Vector2(0.6893, 0.874), Vector2(0.7137, 0.840), Vector2(0.7381, 0.807), Vector2(0.7625, 0.773), Vector2(0.7869, 0.731), Vector2(0.8113, 0.681), Vector2(0.8275, 0.647), Vector2(0.8438, 0.613), Vector2(0.8601, 0.571), Vector2(0.8764, 0.529), Vector2(0.8926, 0.479), Vector2(0.9089, 0.420), Vector2(0.9252, 0.370), Vector2(0.9414, 0.319), Vector2(0.9577, 0.252), Vector2(0.9740, 0.185), Vector2(0.9902, 0.101), Vector2(0.9967, 0.050), Vector2(1.0000, 0.000)]


static func station_z(station: float) -> float:
	return STATION_ZERO_Z - station


## Hull radius at a station along the ship. Zero at the nose and tail.
static func hull_radius(z: float) -> float:
	var u := (z + LENGTH * 0.5) / LENGTH
	if u <= 0.0 or u >= 1.0:
		return 0.0
	var n := PROFILE.size()
	var i := 0
	while i < n - 2 and (PROFILE[i + 1] as Vector2).x < u:
		i += 1
	var p0: Vector2 = PROFILE[i]
	var p1: Vector2 = PROFILE[i + 1]
	# Cubic Hermite with finite-difference slopes: smooth enough for normals and the keel's slope.
	var m0 := _profile_slope(i)
	var m1 := _profile_slope(i + 1)
	var h := p1.x - p0.x
	var t := (u - p0.x) / h
	var t2 := t * t
	var t3 := t2 * t
	var r := (2.0 * t3 - 3.0 * t2 + 1.0) * p0.y + (t3 - 2.0 * t2 + t) * h * m0 		+ (-2.0 * t3 + 3.0 * t2) * p1.y + (t3 - t2) * h * m1
	return RADIUS * clampf(r, 0.0, 1.0)


static func _profile_slope(i: int) -> float:
	var n := PROFILE.size()
	var a: Vector2 = PROFILE[maxi(i - 1, 0)]
	var b: Vector2 = PROFILE[mini(i + 1, n - 1)]
	return (b.y - a.y) / (b.x - a.x)


## Height of the keel walkway at z. It follows the bottom of the hull.
static func keel_floor_y(z: float) -> float:
	return AXIS_Y - hull_radius(z) + KEEL_FLOOR_OFFSET


static func keel_slope(z: float) -> float:
	return absf(keel_floor_y(z + 0.25) - keel_floor_y(z - 0.25)) / 0.5


## Fore and aft ends of the keel corridor: (z_forward, z_aft).
static func keel_extent() -> Vector2:
	var z_fwd := 0.0
	while z_fwd > -LENGTH * 0.5 + 1.0 and keel_slope(z_fwd - 0.5) <= KEEL_MAX_SLOPE and hull_radius(z_fwd - 0.5) >= KEEL_MIN_RADIUS:
		z_fwd -= 0.5
	var z_aft := 0.0
	while z_aft < LENGTH * 0.5 - 1.0 and keel_slope(z_aft + 0.5) <= KEEL_MAX_SLOPE and hull_radius(z_aft + 0.5) >= KEEL_MIN_RADIUS:
		z_aft += 0.5
	return Vector2(z_fwd, z_aft)


# --- Frame rings and gas cells (LZ 127: main rings 10-15 m apart, 17 cells) ----------

## Main ring stations from the plan (refs/graf-zeppelin-plan.webp), tail to nose.
const RING_STATIONS := [-14.5, -2.0, 10.0, 20.0, 35.0, 50.0, 65.0, 80.0, 95.0, 110.0, 125.0, 140.0,
	155.0, 170.0, 185.0, 195.0, 207.5, 215.0]
const FRAME_RINGS := 18
## Sides of each main ring's polygon. The longitudinals run along every second corner.
const RING_SIDES := 20
const GAS_CELL_COUNT := FRAME_RINGS - 1
## Gas cells: the gap between neighbouring cells at a frame ring (room for a ring ladder),
## and the headroom kept over them for the dorsal catwalk. Cell bottoms sit CELL_ABOVE_KEEL
## over the keel floor.
const CELL_GAP := 1.6
const CELL_ABOVE_KEEL := 2.8
## The dorsal catwalk floor sits this far below the top of the hull.
const DORSAL_BELOW_TOP := 2.2
## A single 0.6 m plank (the user's call, 2026-12-09): ring ladders top out on small landings beside it.
const DORSAL_HALF_WIDTH := 0.3
## The landing at the top of each ring ladder (and the foot of the dorsal-gun ladder) reaches this
## far out from the centreline, on the ladder's side.
const DORSAL_LANDING_X := 1.25


## Ring i, numbered nose to tail like the old frame (ring 0 is the foremost).
static func frame_z(i: int) -> float:
	return station_z(RING_STATIONS[FRAME_RINGS - 1 - i])


## Length of gas cell i (between rings i and i + 1).
static func cell_length(i: int) -> float:
	return frame_z(i + 1) - frame_z(i)


## Centre of gas cell i (cells sit between consecutive frame rings).
static func gas_cell_z(i: int) -> float:
	return (frame_z(i) + frame_z(i + 1)) * 0.5


## Index of the gas cell at z, or -1 if z is outside every cell.
static func gas_cell_index(z: float) -> int:
	if z < frame_z(0) or z >= frame_z(FRAME_RINGS - 1):
		return -1
	for i: int in GAS_CELL_COUNT:
		if z < frame_z(i + 1):
			return i
	return -1


## Height of the dorsal catwalk floor at z. It follows the top of the hull.
# --- Side catwalks (DESIGN.md §5.3) ----------------------------------------------

## Floor of the side catwalks, below the hull axis: they run along both flanks at mid-height.
const SIDE_CATWALK_BELOW_AXIS := 0.5
## Narrow: 0.5 m of plank.
const SIDE_CATWALK_HALF_WIDTH := 0.25
## The outer edge sits this far in from the envelope, just inside the frame rings.
const SIDE_CATWALK_INSET := 0.4


static func side_catwalk_y() -> float:
	return AXIS_Y - SIDE_CATWALK_BELOW_AXIS


## Distance of a side catwalk's centreline from the ship's centreline at z (either side).
static func side_catwalk_x(z: float) -> float:
	return hull_radius(z) - SIDE_CATWALK_INSET - SIDE_CATWALK_HALF_WIDTH


## Fore and aft ends of the side catwalks: a metre past the first and last ring ladders.
static func side_catwalk_extent(ring_ladders: Array[Vector2]) -> Vector2:
	if ring_ladders.is_empty():
		return Vector2.ZERO
	return Vector2(ring_ladders[0].x - 1.0, ring_ladders[ring_ladders.size() - 1].x + 1.0)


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


## Full volume of each gas cell, m³. Proportions follow the hull; the total is the LZ 127's
## lifting-gas capacity (75,000 m³; its other 30,000 m³ was Blau-gas fuel, not modelled).
const GAS_VOLUME := 75000.0


static func gas_cell_volumes() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := 0.0
	for i: int in GAS_CELL_COUNT:
		var r := maxf(hull_radius(gas_cell_z(i)) - 0.5, 0.0)
		out.append(r * r * cell_length(i))
		total += r * r * cell_length(i)
	for i: int in GAS_CELL_COUNT:
		out[i] = out[i] / total * GAS_VOLUME
	return out
