class_name ShipNavBuilder
extends RefCounted

## Builds the crew waypoint graph (ShipNavGraph) from the greybox ship layout. It follows the
## same numbers ShipGreybox builds with, so if a walkway moves, move its points here too;
## --autotest-nav checks every walked edge has floor under it.

var ship: ShipGreybox
var g := ShipNavGraph.new()
## Keel points by z, along the centreline. Filled by _keel_z() requests, then chained.
var _keel_req: Array[float] = []
var _keel_ids: Dictionary = {} # z (snapped) -> id
## Station name -> nav point id at its stand position.
var station_points: Dictionary = {}


static func build(s: ShipGreybox) -> ShipNavBuilder:
	var b := ShipNavBuilder.new()
	b.ship = s
	b._build()
	return b


func _build() -> void:
	var ext := ShipDims.keel_extent()
	# Ask for the keel points other parts connect to first, then chain the keel.
	var links: Array = [] # [keel_z, id]
	links.append_array(_control_car())
	links.append_array(_turret_pit())
	links.append_array(_gondolas())
	links.append_array(_end_ladders(ext))
	var dorsal := _dorsal(ext)
	links.append_array(_ring_ladders(dorsal))
	for i: int in 2:
		_keel_req.append(ControlSurfaces.repair_point(i).z)
	_chain_keel(ext)
	for l: Array in links:
		g.connect_points(_keel_ids[snappedf(l[0], 0.01)], l[1])
	_stations()


func _keel(z: float) -> Vector3:
	return Vector3(0.0, ShipDims.keel_floor_y(z), z)


func _chain_keel(ext: Vector2) -> void:
	var zs: Array[float] = []
	var z := ext.x + 0.3
	while z < ext.y - 0.3:
		zs.append(z)
		z += ShipGreybox.BAY_LENGTH
	zs.append(ext.y - 0.3)
	zs.append_array(_keel_req)
	zs.sort()
	var prev := -1
	for zz: float in zs:
		var key := snappedf(zz, 0.01)
		if _keel_ids.has(key):
			continue
		var id := g.add_point(_keel(zz))
		_keel_ids[key] = id
		if prev >= 0:
			g.connect_points(prev, id)
		prev = id


func _req(z: float) -> float:
	_keel_req.append(z)
	return z


## A ladder: walk to `bottom`, climb to `top`, step off to `off`. Returns [bottom, off] ids.
func _ladder(bottom: Vector3, top: Vector3, off: Vector3) -> Array[int]:
	var b := g.add_point(bottom)
	var t := g.add_point(top)
	var o := g.add_point(off)
	g.connect_points(b, t, true)
	g.connect_points(t, o)
	return [b, o]


func _control_car() -> Array:
	var f := ship.car_floor_y
	var zm := (ship.hatch_z0 + ship.hatch_z1) * 0.5
	var zp := ship.car_z + ShipGreybox.PARTITION_OFFSET
	var zf := ship.car_z - ShipGreybox.CAR_HALF_LENGTH
	var keel_top := maxf(ShipDims.keel_floor_y(ship.hatch_z0), ShipDims.keel_floor_y(ship.hatch_z1))
	var kz := _req(ship.hatch_z1 + 0.45)
	# Climbing up faces aft and steps out aft of the hatch; the bottom is the car floor.
	var hx := ShipGreybox.HATCH_X
	var l := _ladder(Vector3(hx, f, zm), Vector3(hx, keel_top, zm), _keel(kz) + Vector3(hx, 0.0, 0.0))
	var nav_mid := g.add_point(Vector3(0.0, f, zp + 1.2))
	var door := g.add_point(Vector3(0.0, f, zp))
	var bridge_aft := g.add_point(Vector3(0.0, f, zp - 0.8))
	var bridge_mid := g.add_point(Vector3(0.0, f, zf + 2.3))
	var bridge_fwd := g.add_point(Vector3(0.0, f, zf + 1.4))
	g.connect_points(l[0], nav_mid)
	g.connect_points(nav_mid, door)
	g.connect_points(door, bridge_aft)
	g.connect_points(bridge_aft, bridge_mid)
	g.connect_points(bridge_mid, bridge_fwd)
	return [[kz, l[1]]]


func _turret_pit() -> Array:
	var y := ship.turret_floor_y
	var hz0 := ship.turret_z + 0.5
	var hz1 := ship.turret_z + 1.5
	var keel_top := maxf(ShipDims.keel_floor_y(hz0), ShipDims.keel_floor_y(hz1))
	var kz := _req(hz1 + 0.45)
	var zm := (hz0 + hz1) * 0.5
	var hx := ShipGreybox.HATCH_X
	var l := _ladder(Vector3(hx, y, zm), Vector3(hx, keel_top, zm), _keel(kz) + Vector3(hx, 0.0, 0.0))
	var mid := g.add_point(Vector3(0.0, y, ship.turret_z + 0.2))
	g.connect_points(l[0], mid)
	return [[kz, l[1]]]


func _gondolas() -> Array:
	var out: Array = []
	for i: int in ShipGreybox.ENGINE_GONDOLAS.size():
		var gd: Vector2 = ShipGreybox.ENGINE_GONDOLAS[i]
		var side := gd.x
		var z := gd.y
		var c := ship.gondola_centre(i)
		var fy := c.y - ShipGreybox.GONDOLA_HALF.y
		var xi := c.x - side * ShipGreybox.GONDOLA_HALF.x
		var kz := _req(z)
		var door := g.add_point(_keel(z) + Vector3(side * 1.2, 0.0, 0.0))
		var landing := g.add_point(Vector3(xi + side * 0.35, fy, z))
		var mid := g.add_point(Vector3(c.x, fy, z))
		var fwd := g.add_point(Vector3(c.x, fy, z - 2.6))
		var aisle := g.add_point(Vector3(c.x, fy, z + 2.0))
		g.connect_points(door, landing)
		g.connect_points(landing, mid)
		g.connect_points(mid, fwd)
		g.connect_points(mid, aisle)
		out.append([kz, door])
	return out


func _end_ladders(ext: Vector2) -> Array:
	var out: Array = []
	for end: float in [-1.0, 1.0]:
		var zl := (ext.x + 0.4) if end < 0.0 else (ext.y - 0.4)
		var yk := ShipDims.keel_floor_y(zl)
		var yp := yk + ShipGreybox.END_PLATFORM_Y_ABOVE_KEEL
		var x := ShipGreybox.SHAFT_SIDE * ShipGreybox.SHAFT_X
		var kz := _req(zl)
		# Nose: climb facing forward, step off forward. Tail: the same, aft.
		var l := _ladder(Vector3(x, yk, zl), Vector3(x, yp, zl), Vector3(x, yp, zl + end * 0.6))
		var mid := g.add_point(Vector3(0.0, yp, zl + end * 1.4))
		g.connect_points(l[1], mid)
		var bottom := l[0]
		out.append([kz, bottom])
	return out


## The dorsal catwalk points along the centreline, keyed by snapped z; and the dorsal gun.
func _dorsal(ext: Vector2) -> Dictionary:
	var zs: Array[float] = []
	var z := ext.x + 0.3
	while z < ext.y - 0.3:
		zs.append(z)
		z += ShipGreybox.BAY_LENGTH
	zs.append(ext.y - 0.3)
	for rl: Vector2 in ship.ring_ladders:
		zs.append(rl.x + 0.7)
	var zt := ship.dorsal_gun_z
	zs.append(zt)
	zs.sort()
	var ids: Dictionary = {}
	var prev := -1
	for zz: float in zs:
		var key := snappedf(zz, 0.01)
		if ids.has(key):
			continue
		var id := g.add_point(Vector3(0.0, ShipDims.dorsal_floor_y(zz), zz))
		ids[key] = id
		if prev >= 0:
			g.connect_points(prev, id)
		prev = id
	# Dorsal gun: a short ladder at SHAFT_X from the catwalk up through the envelope.
	var x := ShipGreybox.SHAFT_SIDE * ShipGreybox.SHAFT_X
	var y_top := ShipDims.AXIS_Y + ShipDims.hull_radius(zt) + 0.1
	var l := _ladder(Vector3(x, ShipDims.dorsal_floor_y(zt), zt), Vector3(x, y_top, zt), Vector3(x, y_top, zt + 0.6))
	g.connect_points(ids[snappedf(zt, 0.01)], l[0])
	var round_hole := g.add_point(Vector3(0.0, y_top, zt + 0.6))
	var plat := g.add_point(Vector3(0.0, y_top, zt - 0.4))
	g.connect_points(l[1], round_hole)
	g.connect_points(round_hole, plat)
	return ids


func _ring_ladders(dorsal: Dictionary) -> Array:
	var out: Array = []
	for rl: Vector2 in ship.ring_ladders:
		var z := rl.x
		var x := rl.y * ShipGreybox.SHAFT_X
		var yd := ShipDims.dorsal_floor_y(z)
		var kz := _req(z)
		var l := _ladder(Vector3(x, ShipDims.keel_floor_y(z), z), Vector3(x, yd, z), Vector3(x, ShipDims.dorsal_floor_y(z + 0.7), z + 0.7))
		g.connect_points(l[1], dorsal[snappedf(z + 0.7, 0.01)])
		out.append([kz, l[0]])
	_side_catwalks()
	return out


## The side catwalks, one chain per flank, and the cross-gangways that join them to the ring
## ladders part-way up: climb to the gangway, step off sideways, walk out to the flank.
func _side_catwalks() -> void:
	var ext := ShipDims.side_catwalk_extent(ship.ring_ladders)
	if ext == Vector2.ZERO:
		return
	var y := ShipDims.side_catwalk_y()
	var zs: Array[float] = []
	var z := ext.x + 0.3
	while z < ext.y - 0.3:
		zs.append(z)
		z += ShipGreybox.BAY_LENGTH
	zs.append(ext.y - 0.3)
	for rl: Vector2 in ship.ring_ladders:
		zs.append(rl.x)
	zs.sort()
	var chains: Dictionary = {} # side -> {snapped z: id}
	for side: float in [-1.0, 1.0]:
		var ids: Dictionary = {}
		var prev := -1
		for zz: float in zs:
			var key := snappedf(zz, 0.01)
			if ids.has(key):
				continue
			var id := g.add_point(Vector3(side * ShipDims.side_catwalk_x(zz), y, zz))
			ids[key] = id
			if prev >= 0:
				g.connect_points(prev, id)
			prev = id
		chains[side] = ids
	for rl: Vector2 in ship.ring_ladders:
		var lx := rl.y * ShipGreybox.SHAFT_X
		var bottom := g.nearest(Vector3(lx, ShipDims.keel_floor_y(rl.x), rl.x), 0.05)
		var top := g.nearest(Vector3(lx, ShipDims.dorsal_floor_y(rl.x), rl.x), 0.05)
		var mid := g.split_edge(bottom, top, Vector3(lx, y, rl.x))
		for side: float in [-1.0, 1.0]:
			var step := g.add_point(Vector3(lx + side * (ShipGreybox.GANGWAY_LADDER_GAP + 0.2), y, rl.x))
			g.connect_points(mid, step)
			g.connect_points(step, chains[side][snappedf(rl.x, 0.01)])


## Each station gets a point at its stand position, joined to the nearest point on its level.
func _stations() -> void:
	for st_name: String in ship.stations:
		var st: Station = ship.stations[st_name]
		var p := ship.global_transform.affine_inverse() * st.stand_transform().origin
		var near := g.nearest(p, 0.4)
		var id := g.add_point(p)
		if near >= 0:
			g.connect_points(id, near)
		station_points[st_name] = id
