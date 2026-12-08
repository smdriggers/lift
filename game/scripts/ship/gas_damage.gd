class_name GasDamage
extends Node3D

## Gas-cell holes and patching (DESIGN.md §6.4). Lives in ship space.
## The host turns envelope hits into BuoyancySim holes and replicates where each hole can be
## patched from. A hole is patched from the keel walkway, on the underside of its cell
## (cells hang 2.8 m above the plank), by holding E on it.

## Patch points sit this far above the keel floor (just under the cell fabric).
const PATCH_HEIGHT := 2.75
const OPEN_COLOR := Color(0.08, 0.06, 0.05)
const PATCHED_COLOR := Color(0.55, 0.45, 0.3)

var game: Game

# Replicated host -> clients, indexed by hole id.
var net_points: PackedVector3Array = PackedVector3Array()
var net_open: PackedByteArray = PackedByteArray()
var net_area: PackedFloat32Array = PackedFloat32Array()

var _visuals: Array[MeshInstance3D] = []
var _areas: Array[Area3D] = []
var _open_mat: StandardMaterial3D
var _patched_mat: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	_open_mat = GreyboxBuilder.make_material(OPEN_COLOR, 0.0, 0.9)
	_open_mat.emission_enabled = true
	_open_mat.emission = Color(0.35, 0.05, 0.02)
	_patched_mat = GreyboxBuilder.make_material(PATCHED_COLOR, 0.0, 0.9)
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_points", "net_open", "net_area"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


## Where a hit at ship-space `pos` can be patched from: under its cell, above the keel.
static func patch_point_for(pos: Vector3) -> Vector3:
	var ext := ShipDims.keel_extent()
	var z := clampf(pos.z, ext.x + 1.0, ext.y - 1.0)
	# Off to the side of the keel's top centre strut, on the side the hit came from.
	var side := -1.0 if pos.x < 0.0 else 1.0
	var x := side * clampf(absf(pos.x) * 0.06, 0.4, 0.7)
	return Vector3(x, ShipDims.keel_floor_y(z) + PATCH_HEIGHT, z)


## Host: record an envelope hit at ship-space `pos`. Returns the hole id, or -1 if the hit
## missed every gas cell.
func register_hit(pos: Vector3) -> int:
	if not multiplayer.is_server():
		return -1
	var b := game.ship_controller.buoyancy
	var cell := ShipDims.gas_cell_index(pos.z)
	if cell < 0:
		return -1
	var id := b.add_damage(cell, pos)
	var points := net_points.duplicate()
	var open := net_open.duplicate()
	var area := net_area.duplicate()
	if id >= points.size():
		points.append(patch_point_for(pos))
		open.append(1)
		area.append(b.hole_area[id])
	else:
		area[id] = b.hole_area[id]
	net_points = points
	net_open = open
	net_area = area
	return id


func open_count() -> int:
	var n := 0
	for o: int in net_open:
		n += o
	return n


func cell_of(id: int) -> int:
	return ShipDims.gas_cell_index(net_points[id].z) if id >= 0 and id < net_points.size() else -1


## Any peer: ask the host to patch hole `id`.
func request_patch(id: int) -> void:
	if multiplayer.is_server():
		_server_patch(id)
	else:
		_rpc_patch.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_patch(id: int) -> void:
	if multiplayer.is_server():
		_server_patch(id)


func _server_patch(id: int) -> void:
	if id < 0 or id >= net_open.size() or net_open[id] == 0:
		return
	game.ship_controller.buoyancy.patch_hole(id)
	var open := net_open.duplicate()
	open[id] = 0
	net_open = open


# --- Hold-E job (see Player._update_hold) ---

func hold_available(id: int) -> bool:
	return id >= 0 and id < net_open.size() and net_open[id] != 0


func hold_time(_id: int) -> float:
	return game.ship_controller.buoyancy_data.patch_time


func hold_prompt(id: int) -> String:
	return "patch the hole in gas cell %d" % (cell_of(id) + 1)


func hold_done(id: int) -> void:
	request_patch(id)


func _process(delta: float) -> void:
	_time += delta
	while _visuals.size() < net_points.size():
		_add_visual(_visuals.size())
	for id: int in _visuals.size():
		var mi := _visuals[id]
		var is_open := id < net_open.size() and net_open[id] != 0
		var r := sqrt(net_area[id] / PI) if id < net_area.size() else 0.1
		if is_open:
			var pulse := 1.0 + 0.08 * sin(_time * 9.0 + float(id))
			mi.scale = Vector3(r * 2.0 * pulse + 0.25, 1.0, r * 2.0 * pulse + 0.25)
			mi.material_override = _open_mat
		else:
			mi.scale = Vector3(r * 2.0 + 0.4, 1.0, r * 2.0 + 0.4)
			mi.material_override = _patched_mat
		var shape := _areas[id].get_child(0) as CollisionShape3D
		shape.disabled = not is_open


func _add_visual(id: int) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.position = net_points[id]
	mi.name = "Hole_%d" % id
	add_child(mi)
	_visuals.append(mi)
	var area := Area3D.new()
	area.collision_layer = Station.INTERACT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"hold", self)
	area.set_meta(&"hold_id", id)
	area.position = net_points[id] + Vector3(0.0, -0.15, 0.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.35, 0.8)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	_areas.append(area)
