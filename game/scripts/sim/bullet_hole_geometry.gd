class_name BulletHoleGeometry
extends RefCounted

## Where bullet holes sit on the envelope's outer cover, and how far light coming in through one
## travels before something stops it (DESIGN.md §6.4, IMPLEMENTATION.md §15, bullet holes).
## Pure logic: no Node dependencies. Ship space; a hole is (z, angle round the hull), with angle 0
## to starboard (+X) and PI/2 at the top.

## The envelope's outer cover follows the frame under it (blender/scripts/build_envelope.py builds
## the same surface from the numbers `--dump-layout` writes):
##  - round the hull it's flat between the main rings' corners (ShipDims.RING_SIDES of them, the
##    first at half a side from +X), touching the hull outline at the corners;
##  - between two rings it sags inward, most in the middle of each panel between longitudinals
##    (they run along every second corner, and the cover is laced to them), up to COVER_SAG at
##    full radius;
##  - past the first and last rings the facets fade out over COVER_FACET_FADE so the cover meets
##    the round nose and tail domes.
const COVER_SAG := 0.2
const COVER_FACET_FADE := 1.2
## The hull-exit search steps along the ray this far at a time, then refines.
const MARCH_STEP := 0.5


## The angle round the hull of ship-space point p.
static func angle_of(p: Vector3) -> float:
	return atan2(p.y - ShipDims.AXIS_Y, p.x)


## The centre angle of the ring side (flat facet) at angle a.
static func facet_centre(a: float) -> float:
	var step := TAU / ShipDims.RING_SIDES
	return roundf(a / step) * step


## How much of the facets shows at z: 1 between the first and last rings, fading to 0 past them.
static func facet_weight(z: float) -> float:
	var z0 := ShipDims.frame_z(0)
	var z1 := ShipDims.frame_z(ShipDims.FRAME_RINGS - 1)
	if z < z0:
		return clampf(1.0 - (z0 - z) / COVER_FACET_FADE, 0.0, 1.0)
	if z > z1:
		return clampf(1.0 - (z - z1) / COVER_FACET_FADE, 0.0, 1.0)
	return 1.0


## How far the cover sags in at (z, a), beyond the flat facet.
static func cover_sag(z: float, a: float) -> float:
	var i := ShipDims.gas_cell_index(z)
	if i < 0:
		return 0.0
	var z0 := ShipDims.frame_z(i)
	var u := (z - z0) / (ShipDims.frame_z(i + 1) - z0)
	var step := TAU / ShipDims.RING_SIDES
	var v := fposmod(a / step - 0.5, 2.0) * 0.5
	return COVER_SAG * fast_hull_radius(z) / ShipDims.RADIUS * sin(PI * clampf(u, 0.0, 1.0)) * sin(PI * v)


## Distance from the hull axis to the cover at (z, a).
static func cover_radius(z: float, a: float) -> float:
	return _cover_radius(z, a, ShipDims.hull_radius(z))


## cover_radius, given the hull outline's radius r at z.
static func _cover_radius(z: float, a: float, r: float) -> float:
	var step := TAU / ShipDims.RING_SIDES
	var facet := r * cos(step * 0.5) / cos(a - facet_centre(a))
	return lerpf(r, facet, facet_weight(z)) - cover_sag(z, a)


## The point on the envelope at (z, a), moved `offset` along the outward normal (negative is
## inside the cover).
static func surface_point(z: float, a: float, offset: float = 0.0) -> Vector3:
	var p := _cover_point(z, a)
	if offset == 0.0:
		return p
	return p + surface_normal(z, a) * offset


static func _cover_point(z: float, a: float) -> Vector3:
	var r := cover_radius(z, a)
	return Vector3(r * cos(a), ShipDims.AXIS_Y + r * sin(a), z)


## The envelope's outward normal at (z, a), from the surface either side (a facet's normal at
## a corner is the one on the side of `a`).
static func surface_normal(z: float, a: float) -> Vector3:
	var da := 0.002
	var dz := 0.05
	var c := facet_centre(a)
	var step := TAU / ShipDims.RING_SIDES
	# Stay on a's own facet so a corner doesn't average two.
	var a0 := clampf(a - da, c - step * 0.5, c + step * 0.5)
	var a1 := clampf(a + da, c - step * 0.5, c + step * 0.5)
	var ta := _cover_point(z, a1) - _cover_point(z, a0)
	var tz := _cover_point(z + dz, a) - _cover_point(z - dz, a)
	var n := ta.cross(tz).normalized()
	# Outward: away from the axis.
	if n.dot(Vector3(cos(a), sin(a), 0.0)) < 0.0:
		n = -n
	return n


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
## max_len if it doesn't). It stops EXIT_MARGIN short of the cover on the way out: the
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


## How far inside the cover p is (negative outside).
static func _depth(p: Vector3) -> float:
	var q := Vector2(p.x, p.y - ShipDims.AXIS_Y)
	return _cover_radius(p.z, q.angle(), fast_hull_radius(p.z)) - q.length()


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
