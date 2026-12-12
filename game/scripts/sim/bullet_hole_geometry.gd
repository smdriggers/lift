class_name BulletHoleGeometry
extends RefCounted

## Where bullet holes sit on the envelope's outer cover, and how far light coming in through one
## travels before something stops it (DESIGN.md §6.4, IMPLEMENTATION.md §15, bullet holes).
## Pure logic: no Node dependencies. Ship space; a hole is (z, angle round the hull), with angle 0
## to starboard (+X) and PI/2 at the top.

## The envelope is a surface of revolution with this many flat panels round it
## (blender/scripts/build_envelope.py N_AROUND). A panel lies inside the true circle between its
## edges (3 cm mid-panel amidships), so holes are placed on the panel, not the circle.
const ENVELOPE_SIDES := 48
## The hull-exit search steps along the ray this far at a time, then refines.
const MARCH_STEP := 0.5


## The angle round the hull of ship-space point p.
static func angle_of(p: Vector3) -> float:
	return atan2(p.y - ShipDims.AXIS_Y, p.x)


## The centre angle of the envelope panel at angle a.
static func panel_centre(a: float) -> float:
	var step := TAU / ENVELOPE_SIDES
	return (floorf(a / step) + 0.5) * step


## Distance from the hull axis to the envelope's flat panel at (z, a).
static func panel_radius(z: float, a: float) -> float:
	var step := TAU / ENVELOPE_SIDES
	return ShipDims.hull_radius(z) * cos(step * 0.5) / cos(a - panel_centre(a))


## The point on the envelope at (z, a), moved `offset` along the outward normal (negative is
## inside the cover).
static func surface_point(z: float, a: float, offset: float = 0.0) -> Vector3:
	var r := panel_radius(z, a)
	return Vector3(r * cos(a), ShipDims.AXIS_Y + r * sin(a), z) + surface_normal(z, a) * offset


## The envelope's outward normal at (z, a): the panel's, tilted fore or aft by the hull's taper.
static func surface_normal(z: float, a: float) -> Vector3:
	var c := panel_centre(a)
	var slope := ShipDims.hull_radius(z + 0.5) - ShipDims.hull_radius(z - 0.5)
	return Vector3(cos(c), sin(c), -slope).normalized()


## How far light entering at `origin` (just inside the cover) and travelling along `dir` (unit)
## goes before it meets a gas cell or leaves the hull again, at most max_len. Walkways and the
## rest of the structure are not included (the game ray-casts against their collision).
static func beam_length(origin: Vector3, dir: Vector3, max_len: float) -> float:
	var t := minf(max_len, cell_hit(origin, dir, max_len))
	return minf(t, hull_exit(origin, dir, t))


## Distance along the ray to the first gas cell it hits, or INF. Cells are cylinders along the
## ship, between their rings less half the gap between cells (as GasDamage places their faces).
static func cell_hit(origin: Vector3, dir: Vector3, max_len: float) -> float:
	var best := INF
	var z_lo := minf(origin.z, origin.z + dir.z * max_len)
	var z_hi := maxf(origin.z, origin.z + dir.z * max_len)
	for i: int in ShipDims.GAS_CELL_COUNT:
		var z0 := ShipDims.frame_z(i) + ShipDims.CELL_GAP * 0.5
		var z1 := ShipDims.frame_z(i + 1) - ShipDims.CELL_GAP * 0.5
		if z1 < z_lo or z0 > z_hi:
			continue
		var r := ShipDims.gas_cell_radius(i)
		if r <= 0.0:
			continue
		var cy := ShipDims.gas_cell_axis_y(i)
		var ox := origin.x
		var oy := origin.y - cy
		# The cylinder's side.
		var a := dir.x * dir.x + dir.y * dir.y
		var b := 2.0 * (ox * dir.x + oy * dir.y)
		var c := ox * ox + oy * oy - r * r
		if c < 0.0 and origin.z >= z0 and origin.z <= z1:
			return 0.0
		if a > 1e-9:
			var disc := b * b - 4.0 * a * c
			if disc >= 0.0:
				var t := (-b - sqrt(disc)) / (2.0 * a)
				var z := origin.z + dir.z * t
				if t >= 0.0 and t < best and z >= z0 and z <= z1:
					best = t
		# Its ends.
		if absf(dir.z) > 1e-9:
			for zc: float in [z0, z1]:
				var t := (zc - origin.z) / dir.z
				if t >= 0.0 and t < best:
					var px := ox + dir.x * t
					var py := oy + dir.y * t
					if px * px + py * py <= r * r:
						best = t
	return best


## Distance along the ray to where it leaves the hull again, searched up to max_len (returns
## max_len if it doesn't). It stops EXIT_MARGIN short of the hull's circle on the way out: the
## panels lie up to 3 cm inside the circle, and a beam stopped any later would show through on
## the outside. A ray starting just inside the cover only counts as leaving once it's heading
## back out, so a beam coming in at a shallow angle isn't cut off at its hole.
static func hull_exit(origin: Vector3, dir: Vector3, max_len: float) -> float:
	var prev := 0.0
	var prev_depth := _depth(origin)
	var t := MARCH_STEP
	while t < max_len + MARCH_STEP:
		var tt := minf(t, max_len)
		var d := _depth(origin + dir * tt)
		if d < EXIT_MARGIN and d < prev_depth:
			var lo := prev
			var hi := tt
			for k: int in 5:
				var mid := (lo + hi) * 0.5
				if _depth(origin + dir * mid) >= EXIT_MARGIN:
					lo = mid
				else:
					hi = mid
			return lo
		prev = tt
		prev_depth = d
		t += MARCH_STEP
	return max_len


const EXIT_MARGIN := 0.08


## How far inside the hull's circle p is (negative outside).
static func _depth(p: Vector3) -> float:
	return fast_hull_radius(p.z) - Vector2(p.x, p.y - ShipDims.AXIS_Y).length()


## Step of the hull-radius table, metres.
const TABLE_STEP := 0.1
static var _radius_table: PackedFloat32Array = PackedFloat32Array()


## ShipDims.hull_radius from a table (to within a millimetre): the ray march calls it a lot.
static func fast_hull_radius(z: float) -> float:
	if _radius_table.is_empty():
		var n := int(ShipDims.LENGTH / TABLE_STEP) + 2
		_radius_table.resize(n)
		for i: int in n:
			_radius_table[i] = ShipDims.hull_radius(-ShipDims.LENGTH * 0.5 + i * TABLE_STEP)
	var f := (z + ShipDims.LENGTH * 0.5) / TABLE_STEP
	if f <= 0.0 or f >= _radius_table.size() - 1:
		return 0.0
	var i := int(f)
	return lerpf(_radius_table[i], _radius_table[i + 1], f - i)


## Holes packed for the network: 4 bytes each, z in centimetres (signed 16-bit) and the angle in
## 1/65536 of a turn.
static func pack(z: float, a: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(4)
	out.encode_s16(0, clampi(roundi(z * 100.0), -32767, 32767))
	out.encode_u16(2, posmod(roundi(a / TAU * 65536.0), 65536))
	return out


## The (z, angle) of hole i in a packed array.
static func unpack(bytes: PackedByteArray, i: int) -> Vector2:
	var z := float(bytes.decode_s16(i * 4)) / 100.0
	var a := float(bytes.decode_u16(i * 4 + 2)) / 65536.0 * TAU
	return Vector2(z, wrapf(a, -PI, PI))
