class_name ChartView
extends Control

## Draws the chart table's sheet (DESIGN.md §6.6) into its SubViewport: the mission area north
## up, with a 5 km grid, compass rose and scale, the charted islands by name, the targets (the
## objective marked as such, struck ones crossed out), enemy airfields, the departure point, the
## ship's pencilled track with a tick every five minutes, her position and heading, the laid
## course, and (for the operator) the parallel rule. Redrawn a few times a second, and only
## while someone is near enough to read it.

const REDRAW_INTERVAL := 0.25
## Past this distance from the camera (m) the chart isn't redrawn.
const READ_DISTANCE := 9.0
const GRID := 5000.0
const TICK_EVERY := 300.0

const PAPER := Color(0.91, 0.87, 0.76)
const PAPER_EDGE := Color(0.78, 0.72, 0.58)
const GRID_INK := Color(0.42, 0.52, 0.62, 0.45)
const INK := Color(0.13, 0.12, 0.11)
const SOFT_INK := Color(0.25, 0.23, 0.2, 0.8)
const LAND := Color(0.80, 0.70, 0.50)
const LAND_EDGE := Color(0.42, 0.33, 0.22)
const RED := Color(0.72, 0.1, 0.08)
const TRACK := Color(0.55, 0.08, 0.06)
const PENCIL := Color(0.22, 0.22, 0.24, 0.85)

var station: ChartTableStation
## The part of the world the sheet shows, as of this redraw (the station's zoom).
var _area: Rect2 = Rect2(-10000.0, -10000.0, 20000.0, 20000.0)
var _grid: float = GRID
var _wait: float = 0.0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	if station == null:
		return
	_wait -= delta
	var operating := station.is_local_operator()
	if _wait > 0.0 and not operating:
		return
	_wait = REDRAW_INTERVAL
	var cam := station.get_viewport().get_camera_3d()
	if not operating and cam != null and cam.global_position.distance_to(station.global_position) > READ_DISTANCE:
		return
	queue_redraw()
	(get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


## World (x, z) to a point on the sheet, in pixels.
func _px(world_xz: Vector2) -> Vector2:
	return ChartTrack.to_sheet(_area, world_xz) * size


func _m_to_px(m: float) -> float:
	return m / _area.size.x * size.x


func _draw() -> void:
	if station == null or station.game() == null:
		return
	_area = station.view_area()
	var g := station.game()
	var w := g.world
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	_draw_grid()
	_draw_islands(w)
	_draw_targets(g, w)
	_draw_bases(w)
	var dep := _px(w.start_xz)
	draw_colored_polygon(PackedVector2Array([dep + Vector2(0, -14), dep + Vector2(12, 9), dep + Vector2(-12, 9)]), INK)
	_text(dep + Vector2(18, 8), "DEPARTURE", 22, INK)
	_draw_track()
	_draw_ship(g)
	if station.net_course_laid:
		_draw_course(station.net_course, INK, true)
	if station.is_local_operator():
		_draw_course(station.cursor_world(), PENCIL, false)
	_draw_rose(Vector2(210, size.y - 220), 95.0)
	_draw_scale(Vector2(size.x - 470, size.y - 70))
	var title := w.chart_title if w.chart_title != "" else "OPERATIONS CHART"
	_text(Vector2(40, 64), title, 40, INK)
	var grid_text := String.num(_grid / 1000.0) + " km"
	var zoom_text := "" if station.net_zoom <= 1.01 else "   Zoom x%.1f" % station.net_zoom
	_text(Vector2(40, 100), "True bearings. Grid %s. Heights of island tops in metres.%s" % [grid_text, zoom_text], 22, SOFT_INK)
	draw_rect(Rect2(Vector2(14, 14), size - Vector2(28, 28)), PAPER_EDGE, false, 4.0)


func _draw_grid() -> void:
	var a := _area
	_grid = ChartTrack.grid_step(a.size.x)
	var x := ceilf(a.position.x / _grid) * _grid
	while x < a.end.x:
		var p := _px(Vector2(x, a.position.y)).x
		draw_line(Vector2(p, 0), Vector2(p, size.y), GRID_INK, 2.0)
		_text(Vector2(p + 6, size.y - 22), String.num(snappedf(x / 1000.0, 0.1)), 18, GRID_INK.darkened(0.3))
		x += _grid
	var z := ceilf(a.position.y / _grid) * _grid
	while z < a.end.y:
		var p := _px(Vector2(a.position.x, z)).y
		draw_line(Vector2(0, p), Vector2(size.x, p), GRID_INK, 2.0)
		_text(Vector2(size.x - 60, p - 6), String.num(snappedf(-z / 1000.0, 0.1)), 18, GRID_INK.darkened(0.3))
		z += _grid


## An island's outline: a lumpy ring, the same every time for the same name.
func _island_outline(c: Vector2, r: float, seed_name: String) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_name)
	var lumps: Array[float] = []
	for k: int in 4:
		lumps.append(rng.randf_range(0.0, TAU))
	var pts := PackedVector2Array()
	for i: int in 28:
		var t := TAU * i / 28.0
		var k := 1.0 + 0.16 * sin(2.0 * t + lumps[0]) + 0.1 * sin(3.0 * t + lumps[1]) + 0.07 * sin(5.0 * t + lumps[2])
		pts.append(c + Vector2(cos(t), sin(t)) * r * k)
	return pts


func _draw_islands(w: TestWorld) -> void:
	for isl: Array in w.charted_islands:
		var n: String = isl[0]
		var top: Vector4 = isl[1]
		var c := _px(Vector2(top.x, top.z))
		var r := maxf(_m_to_px(top.w), 13.0)
		var pts := _island_outline(c, r, n)
		draw_colored_polygon(pts, LAND)
		pts.append(pts[0])
		draw_polyline(pts, LAND_EDGE, 3.0, true)
		_text(c + Vector2(r + 10, -6), n.to_upper(), 26, INK)
		_text(c + Vector2(r + 10, 22), "%d" % int(round(top.y)), 18, SOFT_INK)


func _draw_targets(g: Game, w: TestWorld) -> void:
	for i: int in w.targets.size():
		if w.base_targets.has(i):
			continue
		var t := w.targets[i]
		var c := _px(Vector2(t.x, t.z))
		var req := w.is_required(i)
		draw_arc(c, 20.0, 0.0, TAU, 32, RED, 4.0, true)
		if req:
			draw_arc(c, 30.0, 0.0, TAU, 32, RED, 3.0, true)
		draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), RED, 3.0)
		draw_line(c + Vector2(0, -8), c + Vector2(0, 8), RED, 3.0)
		_text(c + Vector2(-40, 58), "OBJECTIVE" if req else "TARGET", 24, RED)
		if i < g.net_targets_struck.size() and g.net_targets_struck[i] != 0:
			_strike_out(c, 34.0)


func _draw_bases(w: TestWorld) -> void:
	var g := station.game()
	for i: int in w.base_positions.size():
		var b := w.base_positions[i]
		var c := _px(Vector2(b.x, b.z))
		# Crossed runways.
		var d1 := Vector2(1, -0.35).normalized() * 22.0
		var d2 := Vector2(0.35, 1).normalized() * 18.0
		draw_line(c - d1, c + d1, RED, 7.0)
		draw_line(c - d2, c + d2, RED, 7.0)
		_text(c + Vector2(-48, 52), "AIRFIELD", 22, RED)
		var t := w.base_targets[i]
		if t >= 0 and t < g.net_targets_struck.size() and g.net_targets_struck[t] != 0:
			_strike_out(c, 30.0)


func _strike_out(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), INK, 5.0)
	draw_line(c + Vector2(-r, r), c + Vector2(r, -r), INK, 5.0)


func _draw_track() -> void:
	var tr := station.net_track
	if tr.size() >= 1:
		var pts := PackedVector2Array()
		for p: Vector3 in tr:
			pts.append(_px(Vector2(p.x, p.y)))
		# The pencil runs on to where she is now.
		pts.append(_px(station.ship_xz()))
		if pts.size() >= 2:
			draw_polyline(pts, TRACK, 4.0, true)
	for tick: Vector3 in ChartTrack.time_ticks(tr, TICK_EVERY):
		var c := _px(Vector2(tick.x, tick.y))
		draw_circle(c, 7.0, TRACK, false, 3.0)
		_text(c + Vector2(10, -10), "+%d" % int(round(tick.z / 60.0)), 20, TRACK)


func _draw_ship(g: Game) -> void:
	var c := _px(station.ship_xz()).clamp(Vector2(20, 20), size - Vector2(20, 20))
	var h := deg_to_rad(g.ship_controller.heading_deg())
	var fwd := Vector2(sin(h), -cos(h))
	var side := Vector2(-fwd.y, fwd.x)
	var hull := PackedVector2Array([c + fwd * 26.0, c + side * 9.0 - fwd * 8.0, c - fwd * 20.0, c - side * 9.0 - fwd * 8.0])
	draw_colored_polygon(hull, INK)
	draw_line(c + fwd * 26.0, c + fwd * 90.0, INK, 3.0)


## A pencil line from the ship to world point `to`, with its course and distance written on it.
func _draw_course(to: Vector2, ink: Color, laid: bool) -> void:
	var a := _px(station.ship_xz())
	var b := _px(to)
	if laid:
		var n := int(a.distance_to(b) / 24.0)
		for k: int in n:
			if k % 2 == 0:
				draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), ink, 4.0)
		draw_circle(b, 10.0, ink, false, 4.0)
	else:
		draw_line(a, b, ink, 2.0, true)
		draw_line(b + Vector2(-16, 0), b + Vector2(16, 0), ink, 2.0)
		draw_line(b + Vector2(0, -16), b + Vector2(0, 16), ink, 2.0)
	var mid := a.lerp(b, 0.5)
	var dir := (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.RIGHT
	# The laid course is written above its line and the rule's below, so the two never overprint.
	var off := Vector2(-dir.y, dir.x)
	if off.y > 0.0:
		off = -off
	off *= 30.0 if laid else -46.0
	_text(mid + off + Vector2(-90, 8), station.reading(to), 26 if laid else 24, ink)


func _draw_rose(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 64, INK, 3.0, true)
	draw_arc(c, r * 0.82, 0.0, TAU, 64, SOFT_INK, 1.5, true)
	for k: int in 36:
		var t := TAU * k / 36.0
		var d := Vector2(sin(t), -cos(t))
		draw_line(c + d * r * (0.88 if k % 9 else 0.7), c + d * r, INK, 2.0)
	var north := PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(14, 0), c + Vector2(-14, 0)])
	draw_colored_polygon(north, INK)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.95), c + Vector2(10, 0), c + Vector2(-10, 0)]), SOFT_INK)
	_text(c + Vector2(-11, -r - 14), "N", 32, INK)


func _draw_scale(at: Vector2) -> void:
	# The longest round length that takes under a third of the sheet.
	var metres := 100.0
	for m: float in [10000.0, 5000.0, 2000.0, 1000.0, 500.0, 200.0]:
		if m <= _area.size.x / 3.0:
			metres = m
			break
	var len := _m_to_px(metres)
	for k: int in 5:
		var x0 := at.x + len * k / 5.0
		draw_rect(Rect2(Vector2(x0, at.y), Vector2(len / 5.0, 12)), INK if k % 2 == 0 else PAPER)
	draw_rect(Rect2(at, Vector2(len, 12)), INK, false, 2.0)
	_text(at + Vector2(-6, -12), "0", 20, INK)
	_text(at + Vector2(len - 30, -12), String.num(metres / 1000.0) + " km" if metres >= 1000.0 else "%d m" % int(metres), 20, INK)


func _text(at: Vector2, s: String, px: int, col: Color) -> void:
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
