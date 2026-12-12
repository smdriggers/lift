class_name BombsightSim
extends RefCounted

## Where a bomb let go now would land (DESIGN.md §7.5). Pure logic: no Node dependencies.
## It steps the same gravity-plus-drag model the falling bombs use (Ballistics), from the
## release point with the ship's velocity, down to a given height, in the wind (it drifts the
## bomb downwind as it falls).

const STEP := 0.05
const MAX_TIME := 120.0


## World-space impact point on the plane y = ground_y, or x = INF if it never gets there.
## The fall time is written to out_time[0] when out_time isn't empty.
static func predict_impact(pos: Vector3, vel: Vector3, drag: float, ground_y: float, out_time: PackedFloat32Array = PackedFloat32Array(), wind: Vector3 = Vector3.ZERO) -> Vector3:
	var p := pos
	var v := vel
	var t := 0.0
	if p.y <= ground_y:
		return Vector3(INF, INF, INF)
	while t < MAX_TIME:
		var nv := Ballistics.step_velocity(v, drag, STEP, wind)
		var np := p + nv * STEP
		if np.y <= ground_y:
			var k := (p.y - ground_y) / maxf(p.y - np.y, 1e-6)
			if not out_time.is_empty():
				out_time[0] = t + STEP * k
			return p.lerp(np, k)
		p = np
		v = nv
		t += STEP
	return Vector3(INF, INF, INF)

