class_name GasDamage
extends Node3D

## Gas-cell holes and patching (DESIGN.md §6.4). Lives in ship space.
## The host turns envelope hits into BuoyancySim holes and replicates where each hole can be
## patched from, by holding E on it:
## - hits low on the hull: the underside of the cell, from the keel walkway;
## - hits on the flanks: the cell's end face beside the nearest ring ladder, at about the
##   height of the hit, from the ladder;
## - hits high on the hull: the top of the cell, beside the dorsal catwalk;
## - hits square on the flanks, about mid-height: the side of the cell, from the side catwalk.

## Patch points sit this far above the keel floor (just under the cell fabric).
const PATCH_HEIGHT := 2.75
const OPEN_COLOR := Color(0.08, 0.06, 0.05)
const PATCHED_COLOR := Color(0.55, 0.45, 0.3)
## Where a hole is patched from.
enum Kind { KEEL, FACE, DORSAL, SIDE }
## Hits above / below this fraction of the hull radius from the axis go to the top / bottom.
const BAND := 0.55
## Hits within this fraction of the hull radius of the axis go to the side catwalks.
const SIDE_BAND := 0.2
## Side holes sit this high above the side catwalk floor.
const SIDE_HOLE_HEIGHT := 1.3

var game: Game

# Replicated host -> clients, indexed by hole id.
var net_points: PackedVector3Array = PackedVector3Array()
var net_open: PackedByteArray = PackedByteArray()
var net_area: PackedFloat32Array = PackedFloat32Array()
var net_kind: PackedByteArray = PackedByteArray()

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
	for prop: String in ["net_points", "net_open", "net_area", "net_kind"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


## Where a hit at ship-space `pos` is patched from: (point, Kind). `ring_ladders` are the
## ship's ring ladders as (z, side).
static func patch_for(pos: Vector3, ring_ladders: Array[Vector2]) -> Array:
	var r := ShipDims.hull_radius(pos.z)
	var rel := pos.y - ShipDims.AXIS_Y
	var cell := ShipDims.gas_cell_index(pos.z)
	if rel > BAND * r and cell >= 0:
		return [dorsal_point_for(pos, cell), Kind.DORSAL]
	var side_ext := ShipDims.side_catwalk_extent(ring_ladders)
	if absf(rel) <= SIDE_BAND * r and cell >= 0 and pos.z > side_ext.x + 0.5 and pos.z < side_ext.y - 0.5:
		return [side_point_for(pos, cell, side_ext), Kind.SIDE]
	if rel >= -BAND * r and cell >= 0:
		# The nearer of the cell's two rings that has a ladder.
		var best := Vector2(INF, 0.0)
		for rl: Vector2 in ring_ladders:
			if (absf(rl.x - ShipDims.frame_z(cell)) < 0.01 or absf(rl.x - ShipDims.frame_z(cell + 1)) < 0.01) \
					and absf(rl.x - pos.z) < absf(best.x - pos.z):
				best = rl
		if best.x != INF:
			return [face_point_for(pos, cell, best), Kind.FACE]
	return [patch_point_for(pos), Kind.KEEL]


## A hole on the end face of `cell` beside ring ladder `rl` (z, side), at about the hit's height.
static func face_point_for(pos: Vector3, cell: int, rl: Vector2) -> Vector3:
	var fore_ring := absf(rl.x - ShipDims.frame_z(cell)) < 0.01
	var z := rl.x + (ShipDims.CELL_GAP * 0.5 if fore_ring else -ShipDims.CELL_GAP * 0.5)
	var y := clampf(pos.y, ShipDims.keel_floor_y(rl.x) + ShipDims.CELL_ABOVE_KEEL + 0.8, ShipDims.dorsal_floor_y(rl.x) - 0.8)
	var x := rl.y * 0.75 + clampf(pos.x * 0.05, -0.6, 0.6)
	return Vector3(x, y, z)


## A hole on the flank of `cell`, facing the side catwalk on the side the hit came from.
static func side_point_for(pos: Vector3, cell: int, side_ext: Vector2) -> Vector3:
	var z0 := maxf(ShipDims.frame_z(cell) + ShipDims.CELL_GAP * 0.5 + 0.4, side_ext.x + 0.5)
	var z1 := minf(ShipDims.frame_z(cell + 1) - ShipDims.CELL_GAP * 0.5 - 0.4, side_ext.y - 0.5)
	var z := clampf(pos.z, z0, maxf(z0, z1))
	var y := ShipDims.side_catwalk_y() + SIDE_HOLE_HEIGHT
	var cr := ShipDims.gas_cell_radius(cell)
	var dy := y - ShipDims.gas_cell_axis_y(cell)
	var side := -1.0 if pos.x < 0.0 else 1.0
	return Vector3(side * (sqrt(maxf(cr * cr - dy * dy, 0.0)) + 0.03), y, z)


## A hole on top of `cell`, just off the side of the dorsal catwalk.
static func dorsal_point_for(pos: Vector3, cell: int) -> Vector3:
	var ext := ShipDims.keel_extent()
	var z0 := maxf(ShipDims.frame_z(cell) + ShipDims.CELL_GAP * 0.5 + 0.5, ext.x + 1.0)
	var z1 := minf(ShipDims.frame_z(cell + 1) - ShipDims.CELL_GAP * 0.5 - 0.5, ext.y - 1.0)
	var z := clampf(pos.z, z0, maxf(z0, z1))
	var side := -1.0 if pos.x < 0.0 else 1.0
	return Vector3(side * (ShipDims.DORSAL_HALF_WIDTH + 0.35), ShipDims.dorsal_floor_y(z) - 0.12, z)


## Where a hit at ship-space `pos` can be patched from the keel: under its cell, above the walkway.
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
	var kind := net_kind.duplicate()
	if id >= points.size():
		var ladders: Array[Vector2] = game.ship.ring_ladders if game.ship != null else ([] as Array[Vector2])
		var patch := patch_for(pos, ladders)
		points.append(patch[0])
		kind.append(patch[1])
		open.append(1)
		area.append(b.hole_area[id])
	else:
		area[id] = b.hole_area[id]
	net_points = points
	net_open = open
	net_area = area
	net_kind = kind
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

## Host: open holes as AI damage-control jobs: [id, where the worker stands (ship space)].
## Keel holes are worked from the walkway under them, face holes from the ring ladder (hands at
## the hole), top holes from the dorsal catwalk.
func bot_jobs() -> Array:
	var out := []
	for id: int in net_open.size():
		if net_open[id] == 0:
			continue
		var p := net_points[id]
		match int(net_kind[id]):
			Kind.FACE:
				out.append([id, p - Vector3(0.0, 1.4, 0.0)])
			Kind.DORSAL:
				out.append([id, Vector3(0.0, ShipDims.dorsal_floor_y(p.z), p.z)])
			Kind.SIDE:
				out.append([id, Vector3(signf(p.x) * ShipDims.side_catwalk_x(p.z), ShipDims.side_catwalk_y(), p.z)])
			_:
				out.append([id, Vector3(0.0, ShipDims.keel_floor_y(p.z), p.z)])
	return out


func hold_available(id: int) -> bool:
	return id >= 0 and id < net_open.size() and net_open[id] != 0


func hold_time(_id: int) -> float:
	return game.ship_controller.buoyancy_data.patch_time


func kind_of(id: int) -> int:
	return net_kind[id] if id >= 0 and id < net_kind.size() else Kind.KEEL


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
	var kind := kind_of(id)
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.position = net_points[id]
	if kind == Kind.FACE:
		# Stood up on the cell's end face: its axis along the ship.
		mi.basis = Basis(Vector3.RIGHT, PI * 0.5)
	elif kind == Kind.SIDE:
		# Stood up on the cell's flank: its axis across the ship.
		mi.basis = Basis(Vector3.BACK, PI * 0.5)
	mi.name = "Hole_%d" % id
	add_child(mi)
	_visuals.append(mi)
	var area := Area3D.new()
	area.collision_layer = Station.INTERACT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"hold", self)
	area.set_meta(&"hold_id", id)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match kind:
		Kind.FACE:
			# Towards the ladder gap from the face.
			var ring_dir := -1.0 if fmod(net_points[id].z - ShipDims.frame_z(0) + 100.0 * ShipDims.frame_spacing(), ShipDims.frame_spacing()) < ShipDims.frame_spacing() * 0.5 else 1.0
			area.position = net_points[id] + Vector3(0.0, 0.0, ring_dir * 0.15)
			box.size = Vector3(0.8, 0.8, 0.35)
		Kind.DORSAL:
			area.position = net_points[id] + Vector3(0.0, 0.15, 0.0)
			box.size = Vector3(0.8, 0.35, 0.8)
		Kind.SIDE:
			# Out from the flank towards the catwalk.
			area.position = net_points[id] + Vector3(signf(net_points[id].x) * 0.15, 0.0, 0.0)
			box.size = Vector3(0.35, 0.8, 0.8)
		_:
			area.position = net_points[id] + Vector3(0.0, -0.15, 0.0)
			box.size = Vector3(0.8, 0.35, 0.8)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	_areas.append(area)
