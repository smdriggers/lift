class_name ShipNavGraph
extends RefCounted

## Waypoint graph of the walkable ship (IMPLEMENTATION.md §4.6), in ship space. Pure logic.
## Points sit at foot height on walkways, floors and ladder ends. Edges are walked, climbed
## (ladders) or jumped (short gaps such as the keel hatches, which players hop too). AI crew path along it with A*. It's built once from the ship layout
## (ShipGreybox._build_nav): the interior never moves in ship space.

enum Edge {WALK, CLIMB, JUMP}

var _astar := AStar3D.new()
## Edges that aren't plain walks: key "a:b" with a < b -> Edge.
var _kind: Dictionary = {}
var _next_id: int = 0


func add_point(pos: Vector3) -> int:
	var id := _next_id
	_next_id += 1
	_astar.add_point(id, pos)
	return id


func connect_points(a: int, b: int, climb: bool = false) -> void:
	connect_kind(a, b, Edge.CLIMB if climb else Edge.WALK)


## Joins a and b with a ladder (CLIMB), a gap to hop (JUMP) or a plain walk.
func connect_kind(a: int, b: int, kind: Edge) -> void:
	if a == b:
		return
	_astar.connect_points(a, b, true)
	if kind != Edge.WALK:
		_kind[_key(a, b)] = kind
	else:
		_kind.erase(_key(a, b))


func disconnect_points(a: int, b: int) -> void:
	_astar.disconnect_points(a, b, true)
	_kind.erase(_key(a, b))


func remove_point(id: int) -> void:
	for n: int in _astar.get_point_connections(id):
		_kind.erase(_key(id, n))
	_astar.remove_point(id)


func point_count() -> int:
	return _astar.get_point_count()


func position(id: int) -> Vector3:
	return _astar.get_point_position(id)


func edge_kind(a: int, b: int) -> Edge:
	return _kind.get(_key(a, b), Edge.WALK)


func is_climb(a: int, b: int) -> bool:
	return edge_kind(a, b) == Edge.CLIMB


func neighbours(id: int) -> PackedInt64Array:
	return _astar.get_point_connections(id)


## Nearest point to `pos`, preferring points within `max_dy` of its height. -1 if the graph is empty.
func nearest(pos: Vector3, max_dy: float = 1.5) -> int:
	var best := -1
	var best_d := INF
	for id: int in _astar.get_point_ids():
		var p := _astar.get_point_position(id)
		var d := p.distance_to(pos)
		if absf(p.y - pos.y) > max_dy:
			d += 1000.0
		if d < best_d:
			best_d = d
			best = id
	return best


## Point ids from a to b inclusive, or empty if unreachable.
func path(a: int, b: int) -> PackedInt64Array:
	if not _astar.has_point(a) or not _astar.has_point(b):
		return PackedInt64Array()
	return _astar.get_id_path(a, b)


## Length of a path in metres.
func path_length(ids: PackedInt64Array) -> float:
	var t := 0.0
	for i: int in range(1, ids.size()):
		t += position(ids[i - 1]).distance_to(position(ids[i]))
	return t


## Adds a point on the edge a-b (keeping it a ladder if it was one) and returns its id. Used to
## stop part-way up a ladder, e.g. to patch a hole on a gas cell's face.
func split_edge(a: int, b: int, pos: Vector3) -> int:
	var kind := edge_kind(a, b)
	var id := add_point(pos)
	disconnect_points(a, b)
	connect_kind(a, id, kind)
	connect_kind(id, b, kind)
	return id


## A point on the graph for an arbitrary spot (where a job is worked from: part-way up a ladder,
## beside the catwalk): the nearest point on any edge, split in if it isn't within `snap` m of
## an end. -1 if the graph has no edges.
func attach_point(pos: Vector3, snap: float = 0.3) -> int:
	var best_d := INF
	var best_a := -1
	var best_b := -1
	var best_p := Vector3.ZERO
	for a: int in _astar.get_point_ids():
		var pa := _astar.get_point_position(a)
		for b: int in _astar.get_point_connections(a):
			if b < a:
				continue
			var p := Geometry3D.get_closest_point_to_segment(pos, pa, _astar.get_point_position(b))
			var d := p.distance_squared_to(pos)
			if d < best_d:
				best_d = d
				best_a = a
				best_b = b
				best_p = p
	if best_a < 0:
		return nearest(pos)
	if best_p.distance_to(position(best_a)) <= snap:
		return best_a
	if best_p.distance_to(position(best_b)) <= snap:
		return best_b
	return split_edge(best_a, best_b, best_p)


func _key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]
