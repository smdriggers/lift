class_name ChartTableStation
extends Station

## The chart table in the nav/comms room (DESIGN.md §6.6). Its sheet shows the mission area,
## north up, and the ship's track over the ground, pencilled in as she flies. The host keeps the
## track (ChartTrack) and the laid course, and every peer draws them (ChartView) on the sheet,
## so anyone in the room can read it.
## At the table (the operator's peer):
## - the mouse moves a parallel rule from the ship's position; its course, distance and time at
##   the present ground speed are pencilled beside it;
## - the wheel zooms about the rule (up to 8x); at the sheet's edge the rule pushes it along;
## - left click lays that course on the chart; right click rubs it out;
## - Space passes the laid course (or the rule's, with none laid) to the helm as its standing
##   order, which an AI helmsman steers for (WheelStation, HelmsmanSim).
## Local frame: the operator stands at stand_offset facing -Z, which is north up the sheet.

## The paper (m): across the operator's view (local x) and away from them (local -z).
const SHEET_SIZE := Vector2(0.86, 0.55)
## The chart's texture, in pixels (same shape as the sheet).
const TEXTURE_SIZE := Vector2i(2048, 1310)
## Seconds between track samples on the host.
const SAMPLE_INTERVAL := 1.0
## Mouse travel (pixels) to cross the whole sheet.
const MOUSE_SPAN := 1400.0
## How far in the wheel zooms, and each click's factor.
const MAX_ZOOM := 8.0
const ZOOM_STEP := 1.3

## The ship's track over the ground: world (x, z, sortie time s). Host-kept, replicated.
var net_track: PackedVector3Array = PackedVector3Array()
## The laid course's end point, world (x, z); `net_course_laid` says whether there is one.
var net_course: Vector2 = Vector2.ZERO
var net_course_laid: bool = false

## The parallel rule's end, as 0..1 on the sheet (local, operator only).
var cursor: Vector2 = Vector2(0.6, 0.4)
## The area of the world the sheet shows (world x, z), set from the level at the start.
var area: Rect2 = Rect2(-10000.0, -10000.0, 20000.0, 20000.0)

## Zoom (1 = the whole chart) and the world point the sheet is centred on. Set by whoever works
## the table, replicated so everyone in the room reads the same sheet.
var net_zoom: float = 1.0
var net_view_center: Vector2 = Vector2.ZERO

var _track: ChartTrack = ChartTrack.new()
var _sample_time: float = 0.0
var _time: float = 0.0
var _last_sent: String = ""
var _view: ChartView


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["net_track", "net_course", "net_course_laid", "net_zoom", "net_view_center"])


func _ready() -> void:
	super._ready()
	var viewport := $ChartViewport as SubViewport
	viewport.size = TEXTURE_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view = viewport.get_node("ChartView") as ChartView
	_view.station = self
	_view.size = Vector2(TEXTURE_SIZE)
	var sheet := $Sheet as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = viewport.get_texture()
	mat.roughness = 0.95
	# A viewport texture has no mipmaps: plain linear, and the chart draws its lines bold enough.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sheet.material_override = mat
	(sheet.mesh as QuadMesh).size = SHEET_SIZE
	_setup_area.call_deferred()


## The sheet covers the level's islands, airfields and departure point, with room round them.
func _setup_area() -> void:
	var g := game()
	if g == null or g.world == null:
		return
	var marks := PackedVector2Array([g.world.start_xz])
	for isl: Array in g.world.charted_islands:
		var top: Vector4 = isl[1]
		marks.append(Vector2(top.x, top.z))
	for t: Vector4 in g.world.targets:
		marks.append(Vector2(t.x, t.z))
	for b: Vector3 in g.world.base_positions:
		marks.append(Vector2(b.x, b.z))
	area = ChartTrack.frame(marks, 5000.0, SHEET_SIZE.x / SHEET_SIZE.y)
	net_view_center = area.get_center()


# --- Host --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var g := game()
	if g == null or g.ship_controller == null:
		return
	_time += delta
	_sample_time -= delta
	if _sample_time > 0.0 and not net_track.is_empty():
		return
	_sample_time = SAMPLE_INTERVAL
	var p := g.ship_controller.display_pose.origin
	if _track.record(p.x, p.z, _time):
		net_track = _track.points.duplicate()


func _apply(v: Variant) -> void:
	var d: Dictionary = v
	if d.has("lay"):
		net_course = d["lay"]
		net_course_laid = true
	elif d.has("clear"):
		net_course_laid = false
	elif d.has("view"):
		var want: Array = d["view"]
		net_zoom = clampf(float(want[0]), 1.0, MAX_ZOOM)
		net_view_center = ChartTrack.view_rect(area, net_zoom, want[1]).get_center()
	elif d.has("helm"):
		var helm := game().ship.stations.get("Helm") as WheelStation
		if helm != null:
			helm.set_order(fposmod(float(d["helm"]), 360.0))


# --- Everyone ----------------------------------------------------------------------------

## The ship's position over the ground, world (x, z).
func ship_xz() -> Vector2:
	var o := game().ship_controller.display_pose.origin
	return Vector2(o.x, o.z)


## Where the parallel rule points, world (x, z).
func cursor_world() -> Vector2:
	return ChartTrack.from_sheet(view_area(), cursor)


## The part of the chart the sheet shows now (world x, z): all of `area` unless zoomed.
func view_area() -> Rect2:
	return ChartTrack.view_rect(area, net_zoom, net_view_center)


## Zooms by `factor` about the rule's end, so the point under it stays put.
func zoom_by(factor: float) -> void:
	var z := clampf(net_zoom * factor, 1.0, MAX_ZOOM)
	var size := area.size / z
	var centre := cursor_world() - cursor * size + size * 0.5
	submit({"view": [z, centre]})


## A course reading from the ship to world point `to`: "072°  18.4 km  12 min".
func reading(to: Vector2) -> String:
	var from := ship_xz()
	var dist := ChartTrack.distance(from, to)
	var gs := game().ship_controller.ground_speed()
	var eta := "-" if gs < 1.0 else "%d min" % int(round(dist / gs / 60.0))
	return "%03d°  %.1f km  %s" % [int(round(ChartTrack.bearing(from, to))) % 360, dist / 1000.0, eta]


## Is the local player working the table?
func is_local_operator() -> bool:
	return occupant != 0 and occupant == multiplayer.get_unique_id()


# --- Operator's peer ---------------------------------------------------------------------

func get_view_camera() -> Camera3D:
	return $ChartCamera as Camera3D


func local_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel := (event as InputEventMouseMotion).relative
		var moved := cursor + Vector2(rel.x, rel.y * SHEET_SIZE.x / SHEET_SIZE.y) / MOUSE_SPAN
		cursor = moved.clamp(Vector2.ZERO, Vector2.ONE)
		# Zoomed in, pushing the rule past the sheet's edge slides the sheet along.
		var over := moved - cursor
		if net_zoom > 1.0 and over != Vector2.ZERO:
			var v := view_area()
			submit({"view": [net_zoom, v.get_center() + over * v.size]})
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP)
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			lay_course(cursor_world())
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			clear_course()
			return true
	return false


func local_physics(_delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		pass_to_helm()


## Lays a course from the ship to world point `to` (autotests call it directly).
func lay_course(to: Vector2) -> void:
	_last_sent = "laid " + reading(to)
	submit({"lay": to})


func clear_course() -> void:
	_last_sent = "course rubbed out"
	submit({"clear": true})


## Sends the laid course (or the rule's) to the helm as its standing order.
func pass_to_helm() -> void:
	var to := net_course if net_course_laid else cursor_world()
	var deg := ChartTrack.bearing(ship_xz(), to)
	_last_sent = "helm: steer %03d" % (int(round(deg)) % 360)
	submit({"helm": deg})


## One line under the view: what the helm has been told, and the keys. The rule's and the laid
## course's readings are written on the chart itself, beside them (ChartView), so nothing covers it.
func hud_text() -> String:
	var helm := game().ship.stations.get("Helm") as WheelStation
	var told := "   helm: %s" % helm.order_text() if helm != null else ""
	if _last_sent != "" and not _last_sent.begins_with("helm"):
		told += "   (%s)" % _last_sent
	return "%s%s   [mouse rule   wheel zoom   LMB lay course   RMB rub out   Space course to helm]" % [display_name.capitalize(), told]


## For autotests: the readings the chart shows.
func readings_text() -> String:
	return "rule %s   laid %s   %s" % [reading(cursor_world()), reading(net_course) if net_course_laid else "-", hud_text()]
