class_name Ballistics
extends RefCounted

## Projectile physics in WORLD space (IMPLEMENTATION.md §4.3). Pure logic.
## Rounds are integrated with gravity plus quadratic drag, and hit-tested with swept segments.

const GRAVITY := Vector3(0.0, -9.81, 0.0)


## New velocity after dt: gravity plus drag opposing motion through the air (a = -k |u| u, where
## u = vel - wind is the velocity through the air). The wind (m/s, world) defaults to still air.
static func step_velocity(vel: Vector3, drag: float, dt: float, wind: Vector3 = Vector3.ZERO) -> Vector3:
	var u := vel - wind
	return vel + (GRAVITY - u * u.length() * drag) * dt


## Time for a round to travel `distance` under quadratic drag (ignoring gravity):
## v(t) = v0 / (1 + k v0 t)  =>  d(t) = ln(1 + k v0 t) / k.
static func flight_time(distance: float, muzzle_speed: float, drag: float) -> float:
	if drag < 1e-7:
		return distance / muzzle_speed
	return (exp(drag * distance) - 1.0) / (drag * muzzle_speed)


## True if the segment a->b passes within `radius` of `centre`.
static func segment_hits_sphere(a: Vector3, b: Vector3, centre: Vector3, radius: float) -> bool:
	var ab := b - a
	var len2 := ab.length_squared()
	var t := 0.0
	if len2 > 1e-9:
		t = clampf((centre - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(centre) <= radius * radius


## Where the segment a->b first comes within `radius` of `centre`, as a fraction 0..1 along it.
## 0 if a starts inside; -1 if it misses.
static func segment_sphere_t(a: Vector3, b: Vector3, centre: Vector3, radius: float) -> float:
	var d := b - a
	var f := a - centre
	var c := f.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var aa := d.length_squared()
	if aa < 1e-12:
		return -1.0
	var bb := 2.0 * f.dot(d)
	var disc := bb * bb - 4.0 * aa * c
	if disc < 0.0:
		return -1.0
	var t := (-bb - sqrt(disc)) / (2.0 * aa)
	return t if t >= 0.0 and t <= 1.0 else -1.0


## Where the segment a->b first enters the axis-aligned box centred on `centre` with half extents
## `half`, as a fraction 0..1 along the segment. 0 if a starts inside; -1 if it misses.
static func segment_box_t(a: Vector3, b: Vector3, centre: Vector3, half: Vector3) -> float:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for k: int in 3:
		var lo := centre[k] - half[k]
		var hi := centre[k] + half[k]
		if absf(d[k]) < 1e-9:
			if a[k] < lo or a[k] > hi:
				return -1.0
			continue
		var ta := (lo - a[k]) / d[k]
		var tb := (hi - a[k]) / d[k]
		if ta > tb:
			var tmp := ta
			ta = tb
			tb = tmp
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return -1.0
	return t0


## Aim direction to hit a moving target. Accounts for the shooter's velocity (inherited by the
## round), target motion, gravity drop and drag slowdown. Used by AI gunners, enemy fighters
## and the optional lead-assist reticle.
static func lead_direction(shooter_pos: Vector3, shooter_vel: Vector3, target_pos: Vector3, target_vel: Vector3, muzzle_speed: float, drag: float) -> Vector3:
	var rel_vel := target_vel - shooter_vel
	var aim := target_pos
	for i: int in 8:
		var t := flight_time(shooter_pos.distance_to(aim), muzzle_speed, drag)
		aim = target_pos + rel_vel * t - GRAVITY * (0.5 * t * t)
	return (aim - shooter_pos).normalized()


## Returns `dir` randomly deflected within a cone of `half_angle_deg`.
static func disperse(dir: Vector3, half_angle_deg: float, rng: RandomNumberGenerator) -> Vector3:
	if half_angle_deg <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var r := tan(deg_to_rad(half_angle_deg)) * sqrt(rng.randf())
	var a := rng.randf() * TAU
	return (dir + side * (cos(a) * r) + up * (sin(a) * r)).normalized()
