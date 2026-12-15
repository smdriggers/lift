class_name ControlSurfaces
extends Node3D

## Tail fins with their rudders and elevators, and their damage (DESIGN.md §8 [Proposed]).
## Lives in ship space. Four cruciform fins at the tail: the top and bottom ones carry the
## rudders, the side ones the elevators, each deflecting with what the ship is actually getting.
## Enemy rounds that hit a fin wear down its surface (ControlSurfaceSim, host only); crew repair
## it at the cable quadrants at the aft end of the keel by holding E.
## The parts are nodes in ship.tscn: the fins (ArtParts from blender/scripts/build_fins.py), each
## surface on a `Hinge_<Top|Bottom|Port|Starboard>` node that swings it, and the quadrants
## (`Quadrant_*` with their `CableQuadrant_*` Area3Ds). The hit boxes come from the constants
## below, which build_fins.py also builds to (layout "fins").

## LZ 127's long, low fins (refs/graf-zeppelin-plan.webp): the root runs from FIN_Z0 back to the
## trailing edge at FIN_Z1; the leading edge sweeps out to the tip, which runs from FIN_TIP_Z0 to
## FIN_Z1 at TIP_RADIUS from the hull axis (about the hull's own greatest radius).
const FIN_Z0 := 77.3
const FIN_TIP_Z0 := 87.0
const FIN_Z1 := 102.3
const TIP_RADIUS := 15.0
## How far a quadrant's pointer swings at full rudder or elevator (rad): the scale's end marks.
const POINTER_SWING := 0.7854
const SURFACE_LENGTH := 3.5
const THICKNESS := 0.3
## How far the fin's root sinks into the envelope.
const ROOT_INSET := 0.5
## Fins as (radial direction, surface index), with their hinge nodes' names in HINGES.
const HINGES := ["Hinge_Top", "Hinge_Bottom", "Hinge_Port", "Hinge_Starboard"]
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
## Each cable quadrant's pointer, turned with its surface (see _process).
var _pointers: Array[Node3D] = []
## The damage look of each fin's surface, under its hinge (built on the first frame).
var _damage_fx: Array[ControlSurfaceFx] = []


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
	for h: String in HINGES:
		_pivots.append(get_node(h) as Node3D)
	_hit_boxes()
	for i: int in 2:
		_pointers.append(get_node("Quadrant_%s/Pointer" % ControlSurfaceSim.NAMES[i]) as Node3D)
	for i: int in 2:
		var area := get_node("CableQuadrant_%s" % ControlSurfaceSim.NAMES[i]) as Area3D
		area.set_meta(&"hold", self)
		area.set_meta(&"hold_id", i)
	if ShipDims.keel_extent().y < FIN_Z0:
		push_warning("ControlSurfaces: the keel ends forward of the fins")


## Distance from the hull axis to the middle of each fin's span (at the trailing edge).
static func fin_offset() -> float:
	return (_root_r(FIN_Z1) + TIP_RADIUS) * 0.5


## Where the fin's root meets the hull at z (sunk a little into the envelope).
static func _root_r(z: float) -> float:
	return ShipDims.hull_radius(z) - ROOT_INSET


## A box round each fin and its surface, for hit_test.
func _hit_boxes() -> void:
	var axis := Vector3(0.0, ShipDims.AXIS_Y, 0.0)
	var low := _root_r(FIN_Z1)
	for z: float in [FIN_Z0, FIN_TIP_Z0, FIN_Z1]:
		low = minf(low, _root_r(z))
	for f: Array in FINS:
		var dir: Vector3 = f[0]
		var vertical := absf(dir.y) > 0.5
		var reach := TIP_RADIUS - low
		var half := (Vector3(THICKNESS, reach, 0.0) if vertical else Vector3(reach, THICKNESS, 0.0)) * 0.5
		half.z = (FIN_Z1 + SURFACE_LENGTH - FIN_Z0) * 0.5
		var mid := axis + dir * (low + TIP_RADIUS) * 0.5
		var centre := Vector3(mid.x, mid.y, (FIN_Z0 + FIN_Z1 + SURFACE_LENGTH) * 0.5)
		_boxes.append(AABB(centre, half))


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


## One damage-look node under each hinge: the surface's root and tip lie along the fin from the
## hinge node, the root 0.05 m off the hull (build_fins.py).
func _make_damage_fx() -> void:
	var hits := ceili(data.max_health / data.damage_per_hit)
	for k: int in _pivots.size():
		var dir: Vector3 = FINS[k][0]
		var hinge_r := (_pivots[k].position - Vector3(0.0, ShipDims.AXIS_Y, 0.0)).dot(dir)
		var fx := ControlSurfaceFx.new()
		fx.setup(_pivots[k], dir, ShipDims.hull_radius(FIN_Z1) + 0.05 - hinge_r, TIP_RADIUS - hinge_r, k + 1, hits)
		_damage_fx.append(fx)


func _process(_delta: float) -> void:
	if game == null:
		return
	if _damage_fx.is_empty():
		_make_damage_fx()
	var sc := game.ship_controller
	var defl := deg_to_rad(data.max_deflection_deg)
	for k: int in _pivots.size():
		if int(FINS[k][1]) == ControlSurfaceSim.RUDDER:
			_pivots[k].rotation = Vector3(0.0, sc.net_rudder * defl, 0.0)
		else:
			_pivots[k].rotation = Vector3(-sc.net_elevator * defl, 0.0, 0.0)
	var air_speed := sc.net_velocity.distance_to(sc.net_wind)
	for k: int in _damage_fx.size():
		_damage_fx[k].update_state(health_fraction(int(FINS[k][1])), air_speed)
	# The quadrants' pointers swing over their scales with the surfaces (the rudder's about y, the
	# elevator's about x), 45 degrees at full deflection.
	_pointers[ControlSurfaceSim.RUDDER].rotation = Vector3(0.0, -sc.net_rudder * POINTER_SWING, 0.0)
	_pointers[ControlSurfaceSim.ELEVATOR].rotation = Vector3(sc.net_elevator * POINTER_SWING, 0.0, 0.0)
