class_name ControlSurfaces
extends Node3D

## Tail fins with their rudders and elevators, and their damage (DESIGN.md §8 [Proposed]).
## Lives in ship space. Four cruciform fins at the tail: the top and bottom ones carry the
## rudders, the side ones the elevators, each deflecting with what the ship is actually getting.
## Enemy rounds that hit a fin wear down its surface (ControlSurfaceSim, host only); crew repair
## it at the cable quadrants at the aft end of the keel by holding E.

const FIN_Z0 := 78.0
const FIN_Z1 := 96.0
const SURFACE_LENGTH := 3.5
const SPAN := 6.0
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


## Distance from the hull axis to the middle of each fin's span.
static func fin_offset() -> float:
	return ShipDims.hull_radius((FIN_Z0 + FIN_Z1) * 0.5) - 0.5 + SPAN * 0.5


func _build_fins() -> void:
	# Outside the hull, so fog applies (like the envelope).
	var fin_mat := GreyboxBuilder.make_material(Color(0.55, 0.53, 0.48), 0.0, 0.8, true)
	var surf_mat := GreyboxBuilder.make_material(Color(0.45, 0.42, 0.36), 0.0, 0.8, true)
	var axis := Vector3(0.0, ShipDims.AXIS_Y, 0.0)
	var zc := (FIN_Z0 + FIN_Z1) * 0.5
	for f: Array in FINS:
		var dir: Vector3 = f[0]
		var radial := axis + dir * fin_offset()
		var vertical := absf(dir.y) > 0.5
		var size := Vector3(THICKNESS, SPAN, FIN_Z1 - FIN_Z0) if vertical else Vector3(SPAN, THICKNESS, FIN_Z1 - FIN_Z0)
		var fin := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		fin.mesh = box
		fin.material_override = fin_mat
		fin.position = Vector3(radial.x, radial.y, zc)
		add_child(fin)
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
		var half := size * 0.5
		half.z = (FIN_Z1 + SURFACE_LENGTH - FIN_Z0) * 0.5
		var centre := Vector3(radial.x, radial.y, (FIN_Z0 + FIN_Z1 + SURFACE_LENGTH) * 0.5)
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
