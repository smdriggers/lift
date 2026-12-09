class_name ControlSurfaces
extends Node3D

## Tail fins with their rudders and elevators, and their damage (DESIGN.md §8 [Proposed]).
## Lives in ship space. Four cruciform fins at the tail: the top and bottom ones carry the
## rudders, the side ones the elevators, each deflecting with what the ship is actually getting.
## Enemy rounds that hit a fin wear down its surface (ControlSurfaceSim, host only); crew repair
## it at the cable quadrants at the aft end of the keel by holding E.

## LZ 127's long, low fins (refs/graf-zeppelin-plan.webp): the root runs from FIN_Z0 back to the
## trailing edge at FIN_Z1; the leading edge sweeps out to the tip, which runs from FIN_TIP_Z0 to
## FIN_Z1 at TIP_RADIUS from the hull axis (about the hull's own greatest radius).
const FIN_Z0 := 77.3
const FIN_TIP_Z0 := 87.0
const FIN_Z1 := 102.3
const TIP_RADIUS := 15.0
const SURFACE_LENGTH := 3.5
const THICKNESS := 0.3
## Fins as (radial direction, surface index).
const FINS := [[Vector3.UP, ControlSurfaceSim.RUDDER], [Vector3.DOWN, ControlSurfaceSim.RUDDER],
		[Vector3.LEFT, ControlSurfaceSim.ELEVATOR], [Vector3.RIGHT, ControlSurfaceSim.ELEVATOR]]

var game: Game
var data: ControlSurfaceData
## Host only.
var sim: ControlSurfaceSim

## Replicated host -> clients: [rudder, elevator] health.
var net_health: PackedFloat32Array = PackedFloat32Array([100.0, 100.0])

var _pivots: Array[Node3D] = []
## Ship-space hit boxes, one per fin, stored as AABB(centre, half extents).
var _boxes: Array[AABB] = []


func setup(p_game: Game, p_data: ControlSurfaceData = null) -> void:
	game = p_game
	data = p_data if p_data != null else ControlSurfaceData.new()
	sim = ControlSurfaceSim.new(data)
	net_health = sim.health.duplicate()


func _ready() -> void:
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:net_health")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)
	_build_fins()
	_build_repair_points()


## Distance from the hull axis to the middle of each fin's span (at the trailing edge).
static func fin_offset() -> float:
	return (_root_r(FIN_Z1) + TIP_RADIUS) * 0.5


## Where the fin's root meets the hull at z (sunk a little into the envelope).
static func _root_r(z: float) -> float:
	return ShipDims.hull_radius(z) - 0.5


## The fin's outline in its own plane, as (distance from the axis, z).
static func outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(TIP_RADIUS, FIN_TIP_Z0))
	pts.append(Vector2(TIP_RADIUS, FIN_Z1))
	var n := 8
	for k: int in n + 1:
		var z := lerpf(FIN_Z1, FIN_Z0, float(k) / n)
		pts.append(Vector2(_root_r(z), z))
	return pts


## A flat slab of the outline, `thick` through, in the plane spanned by `radial` and the ship's
## z axis, centred on the hull axis.
static func _slab(outline_pts: PackedVector2Array, radial: Vector3, thick: float) -> ArrayMesh:
	var axis := Vector3(0.0, ShipDims.AXIS_Y, 0.0)
	var across := radial.cross(Vector3.BACK).normalized()
	var tris := Geometry2D.triangulate_polygon(outline_pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(p: Vector2, side: float) -> Vector3:
		return axis + radial * p.x + Vector3(0.0, 0.0, p.y) + across * side * thick * 0.5
	for side: float in [-1.0, 1.0]:
		for t: int in range(0, tris.size(), 3):
			var idx := [tris[t], tris[t + 1], tris[t + 2]] if side > 0.0 else [tris[t], tris[t + 2], tris[t + 1]]
			for i: int in idx:
				st.add_vertex(pt.call(outline_pts[i], side))
	var n := outline_pts.size()
	for i: int in n:
		var a := outline_pts[i]
		var b := outline_pts[(i + 1) % n]
		var q := [pt.call(a, -1.0), pt.call(b, -1.0), pt.call(b, 1.0), pt.call(a, 1.0)]
		for tri: Array in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
			for k: int in tri:
				st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()


func _build_fins() -> void:
	# Outside the hull, so fog applies (like the envelope).
	var fin_mat := GreyboxBuilder.make_material(Color(0.55, 0.53, 0.48), 0.0, 0.8, true)
	var surf_mat := GreyboxBuilder.make_material(Color(0.45, 0.42, 0.36), 0.0, 0.8, true)
	var axis := Vector3(0.0, ShipDims.AXIS_Y, 0.0)
	var shape := outline()
	var span := TIP_RADIUS - _root_r(FIN_Z1)
	var low := _root_r(FIN_Z1)
	for z: float in [FIN_Z0, FIN_TIP_Z0, FIN_Z1]:
		low = minf(low, _root_r(z))
	for f: Array in FINS:
		var dir: Vector3 = f[0]
		var radial := axis + dir * fin_offset()
		var vertical := absf(dir.y) > 0.5
		var fin := MeshInstance3D.new()
		fin.mesh = _slab(shape, dir, THICKNESS)
		fin.material_override = fin_mat
		add_child(fin)
		var size := Vector3(THICKNESS, span, 0.0) if vertical else Vector3(span, THICKNESS, 0.0)
		# The control surface hinges on the fin's trailing edge.
		var pivot := Node3D.new()
		pivot.position = Vector3(radial.x, radial.y, FIN_Z1)
		add_child(pivot)
		var surf := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(size.x * (0.5 if vertical else 1.0), size.y * (1.0 if vertical else 0.5), SURFACE_LENGTH)
		surf.mesh = sbox
		surf.material_override = surf_mat
		surf.position = Vector3(0.0, 0.0, SURFACE_LENGTH * 0.5)
		pivot.add_child(surf)
		_pivots.append(pivot)
		var reach := TIP_RADIUS - low
		var half := (Vector3(THICKNESS, reach, 0.0) if vertical else Vector3(reach, THICKNESS, 0.0)) * 0.5
		half.z = (FIN_Z1 + SURFACE_LENGTH - FIN_Z0) * 0.5
		var mid := axis + dir * (low + TIP_RADIUS) * 0.5
		var centre := Vector3(mid.x, mid.y, (FIN_Z0 + FIN_Z1 + SURFACE_LENGTH) * 0.5)
		_boxes.append(AABB(centre, half))


## Cable quadrants at the aft end of the keel, port side: rudder aft, elevator forward of it.
func _build_repair_points() -> void:
	var ext := ShipDims.keel_extent()
	var mat := GreyboxBuilder.make_material(Color(0.2, 0.21, 0.22), 0.8, 0.4)
	for i: int in 2:
		var p := repair_point(i)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.25, 0.5, 0.5)
		mi.mesh = box
		mi.material_override = mat
		mi.position = p
		add_child(mi)
		var area := Area3D.new()
		area.name = "CableQuadrant_%s" % ControlSurfaceSim.NAMES[i]
		area.collision_layer = Station.INTERACT_LAYER
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta(&"hold", self)
		area.set_meta(&"hold_id", i)
		area.position = p
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.5, 0.7, 0.7)
		cs.shape = shape
		area.add_child(cs)
		add_child(area)
	if ext.y < FIN_Z0:
		push_warning("ControlSurfaces: the keel ends forward of the fins")


## Ship-space position of the cable quadrant for surface i.
static func repair_point(i: int) -> Vector3:
	var ext := ShipDims.keel_extent()
	var z := ext.y - (2.5 if i == ControlSurfaceSim.RUDDER else 4.0)
	return Vector3(-0.85, ShipDims.keel_floor_y(z) + 1.0, z)


## Which fin the ship-space segment a->b hits first: (surface index, t), or (-1, 2).
func hit_test(a: Vector3, b: Vector3) -> Vector2:
	var best := Vector2(-1.0, 2.0)
	# Cheap reject: both ends forward of the fins.
	if a.z < FIN_Z0 - 5.0 and b.z < FIN_Z0 - 5.0:
		return best
	for k: int in _boxes.size():
		var t := Ballistics.segment_box_t(a, b, _boxes[k].position, _boxes[k].size)
		if t >= 0.0 and t < best.y:
			best = Vector2(float(FINS[k][1]), t)
	return best


## Host: a round hit surface i's fin.
func register_hit(i: int) -> void:
	if multiplayer.is_server():
		sim.hit(i)
		net_health = sim.health.duplicate()


func authority(i: int) -> float:
	return sim.authority(i) if sim != null else 1.0


func health_fraction(i: int) -> float:
	return net_health[i] / data.max_health


func status_text() -> String:
	var parts := PackedStringArray()
	for i: int in 2:
		var h := health_fraction(i)
		parts.append("%s %s" % [ControlSurfaceSim.NAMES[i], "SHOT AWAY" if h <= 0.0 else "%d%%" % int(round(h * 100.0))])
	return "  ".join(parts)


## Host: damaged control cables as AI damage-control jobs: [i, where the worker stands].
func bot_jobs() -> Array:
	var out := []
	for i: int in 2:
		if hold_available(i):
			var z := repair_point(i).z
			out.append([i, Vector3(0.0, ShipDims.keel_floor_y(z), z)])
	return out


# --- Hold-E job (see Player._update_hold) ---

func hold_available(i: int) -> bool:
	return health_fraction(i) < 0.999


func hold_time(_i: int) -> float:
	return data.repair_time


func hold_prompt(i: int) -> String:
	return "repair the %s cables (%d%%)" % [ControlSurfaceSim.NAMES[i], int(round(health_fraction(i) * 100.0))]


func hold_done(i: int) -> void:
	if multiplayer.is_server():
		_server_repair(i)
	else:
		_rpc_repair.rpc_id(1, i)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_repair(i: int) -> void:
	if multiplayer.is_server():
		_server_repair(i)


func _server_repair(i: int) -> void:
	if i >= 0 and i < 2:
		sim.repair(i)
		net_health = sim.health.duplicate()


func _process(_delta: float) -> void:
	var sc := game.ship_controller
	var defl := deg_to_rad(data.max_deflection_deg)
	for k: int in _pivots.size():
		if int(FINS[k][1]) == ControlSurfaceSim.RUDDER:
			_pivots[k].rotation = Vector3(0.0, -sc.net_rudder * defl, 0.0)
		else:
			_pivots[k].rotation = Vector3(sc.net_elevator * defl, 0.0, 0.0)
