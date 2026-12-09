class_name CrewWalker
extends RefCounted

## Moves a crew bot along a nav path (ShipNavGraph point positions, ship space). Pure logic:
## walk or run along walked edges, climb ladders at climb speed, hop jump edges in a fixed
## time on a low arc.

var points: PackedVector3Array = PackedVector3Array()
## Edge kind (ShipNavGraph.Edge) from points[i] to points[i + 1].
var kinds: PackedInt32Array = PackedInt32Array()
var speed: float = 2.0
var climb_speed: float = 1.6
var jump_time: float = 0.45
var jump_height: float = 0.35

var position: Vector3 = Vector3.ZERO
## The segment being travelled: points[index] -> points[index + 1].
var index: int = 0
var _along: float = 0.0


func _init(data: CrewData = null) -> void:
	if data != null:
		climb_speed = data.climb_speed
		jump_time = data.jump_time
		jump_height = data.jump_height
		speed = data.walk_speed


## Path from `from` (wherever the bot stands) through the graph points `ids`.
func set_path(from: Vector3, g: ShipNavGraph, ids: PackedInt64Array) -> void:
	points = PackedVector3Array([from])
	kinds = PackedInt32Array()
	for i: int in ids.size():
		points.append(g.position(ids[i]))
		kinds.append(ShipNavGraph.Edge.WALK if i == 0 else g.edge_kind(ids[i - 1], ids[i]))
	position = from
	index = 0
	_along = 0.0


func done() -> bool:
	return index >= points.size() - 1


func current_kind() -> int:
	return ShipNavGraph.Edge.WALK if done() else kinds[index]


func climbing() -> bool:
	return current_kind() == ShipNavGraph.Edge.CLIMB


## Flat direction of travel, or zero when climbing straight up or stopped.
func heading() -> Vector3:
	if done():
		return Vector3.ZERO
	var d := points[index + 1] - points[index]
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


func advance(dt: float) -> void:
	var left := dt
	while left > 0.0 and not done():
		var a := points[index]
		var b := points[index + 1]
		var seg := a.distance_to(b)
		var kind := kinds[index]
		# Rate in metres of this segment per second.
		var rate := speed
		if kind == ShipNavGraph.Edge.CLIMB:
			rate = climb_speed
		elif kind == ShipNavGraph.Edge.JUMP:
			rate = seg / jump_time
		if seg < 1e-4:
			index += 1
			_along = 0.0
			continue
		var step := rate * left
		if _along + step >= seg:
			left -= (seg - _along) / rate
			index += 1
			_along = 0.0
			position = b
		else:
			_along += step
			left = 0.0
			var s := _along / seg
			position = a.lerp(b, s)
			if kind == ShipNavGraph.Edge.JUMP:
				position.y += 4.0 * jump_height * s * (1.0 - s)


## Seconds to finish the path from here.
func time_left() -> float:
	var t := 0.0
	for i: int in range(index, points.size() - 1):
		var seg := points[i].distance_to(points[i + 1])
		if i == index:
			seg -= _along
		match kinds[i]:
			ShipNavGraph.Edge.CLIMB:
				t += seg / climb_speed
			ShipNavGraph.Edge.JUMP:
				t += jump_time * (seg / maxf(points[i].distance_to(points[i + 1]), 1e-4))
			_:
				t += seg / speed
	return t
