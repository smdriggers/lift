class_name ChartTrack
extends RefCounted

## The chart table's arithmetic (DESIGN.md §6.6). Pure logic: no Node dependencies.
## - The track: the ship's path over the ground, pencilled in as she flies. A point goes down
##   whenever she has gone `spacing` metres from the last one, so turns draw as curves and a
##   long sortie stays a few hundred points.
## - Courses: the true bearing and distance between two points on the chart.
## - The chart's frame: which part of the world the sheet shows, north up.
## Points are world (x, z, sortie time s); bearings are compass degrees (0 north = -Z, 90 east = +X).

## Minimum ground distance between pencilled points (m).
var spacing: float = 150.0
## Points kept at most; past this every other old point is thinned out.
var max_points: int = 1500
var points: PackedVector3Array = PackedVector3Array()


func _init(p_spacing: float = 150.0, p_max_points: int = 1500) -> void:
	spacing = p_spacing
	max_points = p_max_points


## The ship is at world (x, z) at sortie time t. Returns true if a point went down.
func record(x: float, z: float, t: float) -> bool:
	if not points.is_empty():
		var last := points[points.size() - 1]
		if Vector2(x - last.x, z - last.y).length() < spacing:
			return false
	points.append(Vector3(x, z, t))
	if points.size() > max_points:
		_thin()
	return true


## Halve the older half of the track, keeping the first point and the recent half.
func _thin() -> void:
	var keep := PackedVector3Array()
	var half := points.size() / 2
	for i: int in points.size():
		if i >= half or i % 2 == 0:
			keep.append(points[i])
	points = keep


## Total ground distance along the track (m).
func length() -> float:
	var d := 0.0
	for i: int in range(1, points.size()):
		d += Vector2(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y).length()
	return d


## Where the track crosses each whole `every` seconds of sortie time: (x, z, t) per tick.
static func time_ticks(track: PackedVector3Array, every: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in range(1, track.size()):
		var a := track[i - 1]
		var b := track[i]
		var k := floorf(a.z / every) + 1.0
		while k * every <= b.z:
			var u := (k * every - a.z) / maxf(b.z - a.z, 1e-6)
			out.append(Vector3(lerpf(a.x, b.x, u), lerpf(a.y, b.y, u), k * every))
			k += 1.0
	return out


## True bearing from world (x, z) `from` to `to`, degrees 0-360.
static func bearing(from: Vector2, to: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.y - from.y))), 360.0)


static func distance(from: Vector2, to: Vector2) -> float:
	return from.distance_to(to)


## The world rectangle (x, z) a chart of aspect `aspect` (width / height) shows: every point in
## `marks` with `margin` metres round them, widened to the sheet's shape. North (-z) is up the
## sheet, east (+x) to the right.
static func frame(marks: PackedVector2Array, margin: float, aspect: float) -> Rect2:
	if marks.is_empty():
		return Rect2(-10000.0, -10000.0, 20000.0, 20000.0)
	var r := Rect2(marks[0], Vector2.ZERO)
	for p: Vector2 in marks:
		r = r.expand(p)
	r = r.grow(margin)
	var want_w := r.size.y * aspect
	if r.size.x < want_w:
		r = r.grow_individual((want_w - r.size.x) * 0.5, 0.0, (want_w - r.size.x) * 0.5, 0.0)
	else:
		var want_h := r.size.x / aspect
		r = r.grow_individual(0.0, (want_h - r.size.y) * 0.5, 0.0, (want_h - r.size.y) * 0.5)
	return r


## The part of `area` a sheet zoomed by `zoom` (1 = the whole chart) shows, centred on world
## `center` but kept inside `area`.
static func view_rect(area: Rect2, zoom: float, center: Vector2) -> Rect2:
	var z := maxf(zoom, 1.0)
	var size := area.size / z
	var pos := center - size * 0.5
	pos.x = clampf(pos.x, area.position.x, area.end.x - size.x)
	pos.y = clampf(pos.y, area.position.y, area.end.y - size.y)
	return Rect2(pos, size)


## The coarsest of the grid spacings (m) that still gives at least `min_lines` lines across `width` metres.
static func grid_step(width: float, min_lines: int = 4) -> float:
	for step: float in [5000.0, 2000.0, 1000.0, 500.0, 200.0]:
		if width / step >= float(min_lines):
			return step
	return 100.0


## World (x, z) to the sheet's 0..1 coordinates (u right = east, v down = south).
static func to_sheet(area: Rect2, world_xz: Vector2) -> Vector2:
	return (world_xz - area.position) / area.size


static func from_sheet(area: Rect2, uv: Vector2) -> Vector2:
	return area.position + uv * area.size
