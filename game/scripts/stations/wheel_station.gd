class_name WheelStation
extends Station

## A ship's wheel: the helm (rudder) or the elevator wheel (altitude).
## The wheel stays where you leave it. Hold C to centre it.

const TURN_RATE := 0.6       # wheel travel per second (full lock = 1.0)
const WHEEL_TURNS := 2.5     # visual rotation in radians at full lock

## -1 .. 1. Helm: + = starboard. Elevator: + = nose up.
var value: float = 0.0
var use_strafe_keys: bool = true
var value_label_neg: String = "PORT"
var value_label_pos: String = "STBD"
## True for the helm (rudder), false for the elevator wheel.
var is_helm: bool = true
## Replicated, host-owned: the bridge's standing order for an AI at this wheel (DESIGN.md §4.4):
## a compass heading (deg) at the helm, an altitude (m) at the elevator. -1 = none yet; an AI
## taking the wheel then holds what the ship is doing.
var order: float = -1.0
var _crew_data: CrewData = null
var _last_heading: float = NAN
var _wheel: Node3D
var _local_value: float = 0.0


static func make_helm() -> WheelStation:
	var s := WheelStation.new()
	s.name = "Helm"
	s.display_name = "the helm"
	return s


static func make_elevator() -> WheelStation:
	var s := WheelStation.new()
	s.name = "Elevator"
	s.display_name = "the elevator wheel"
	s.use_strafe_keys = false
	s.is_helm = false
	s.value_label_neg = "DOWN"
	s.value_label_pos = "UP"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.15, 0.0)
	interact_size = Vector3(1.0, 1.0, 0.4)
	stand_offset = Vector3(0.0, 0.0, 0.75)


func _build() -> void:
	_wheel = Node3D.new()
	_wheel.position = Vector3(0.0, 1.15, 0.0)
	add_child(_wheel)
	# Not "Wheel_wheel": the glTF importer reads a "_wheel" suffix as a VehicleWheel3D.
	if StationArt.add(_wheel, "Wheel_body") != null:
		return
	# Aluminium, with a web of lightening holes like the Graf Zeppelin's control-room wheels and
	# girders (M7 art pass); a knob on the rim shows how far it's turned.
	var alu := GreyboxBuilder.make_material(Color(0.62, 0.63, 0.65), 0.8, 0.45)
	alu.cull_mode = BaseMaterial3D.CULL_DISABLED
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var wood := GreyboxBuilder.make_material(Color(0.3, 0.19, 0.11), 0.0, 0.6)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.385
	rim.outer_radius = 0.42
	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = rim
	rim_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	rim_mi.material_override = alu
	_wheel.add_child(rim_mi)
	var web := MeshInstance3D.new()
	web.mesh = perforated_ring(0.24, 0.39, 8, 0.012)
	web.material_override = alu
	_wheel.add_child(web)
	for i: int in 3:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.5, 0.035, 0.02)
		var smi := MeshInstance3D.new()
		smi.mesh = spoke
		smi.rotation = Vector3(0.0, 0.0, PI / 3.0 * float(i))
		smi.material_override = alu
		_wheel.add_child(smi)
	var knob := CylinderMesh.new()
	knob.top_radius = 0.022
	knob.bottom_radius = 0.026
	knob.height = 0.12
	var knob_mi := MeshInstance3D.new()
	knob_mi.mesh = knob
	knob_mi.position = Vector3(0.0, 0.4, 0.07)
	knob_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	knob_mi.material_override = wood
	_wheel.add_child(knob_mi)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.07
	hub.bottom_radius = 0.07
	hub.height = 0.12
	var hub_mi := MeshInstance3D.new()
	hub_mi.mesh = hub
	hub_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	hub_mi.material_override = brass
	_wheel.add_child(hub_mi)


## A flat ring in the XY plane, `thick` deep in Z, with one round lightening hole in each of
## `cells` sectors. Each sector's outline (inner arc, radial edge, outer arc, radial edge) is
## joined to its hole by quads; the hole walls and the ring's rims close it.
static func perforated_ring(r_in: float, r_out: float, cells: int, thick: float) -> ArrayMesh:
	const PER_SIDE := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := TAU / float(cells)
	var r_mid := (r_in + r_out) * 0.5
	var hole := 0.36 * minf(r_out - r_in, step * r_mid)
	var h := thick * 0.5
	for c: int in cells:
		var a0 := step * float(c)
		var a1 := a0 + step
		var centre := Vector2(cos(a0 + step * 0.5), sin(a0 + step * 0.5)) * r_mid
		var outline: Array[Vector2] = []
		var rim_edge: Array[bool] = [] # true where the edge from this point is on the inner or outer rim
		for i: int in PER_SIDE:
			var a := lerpf(a0, a1, float(i) / PER_SIDE)
			outline.append(Vector2(cos(a), sin(a)) * r_in)
			rim_edge.append(true)
		for i: int in PER_SIDE:
			outline.append(Vector2(cos(a1), sin(a1)) * lerpf(r_in, r_out, float(i) / PER_SIDE))
			rim_edge.append(false)
		for i: int in PER_SIDE:
			var a := lerpf(a1, a0, float(i) / PER_SIDE)
			outline.append(Vector2(cos(a), sin(a)) * r_out)
			rim_edge.append(true)
		for i: int in PER_SIDE:
			outline.append(Vector2(cos(a0), sin(a0)) * lerpf(r_out, r_in, float(i) / PER_SIDE))
			rim_edge.append(false)
		var n := outline.size()
		for k: int in n:
			var j := (k + 1) % n
			var p0 := outline[k]
			var p1 := outline[j]
			var q0 := centre + (p0 - centre).normalized() * hole
			var q1 := centre + (p1 - centre).normalized() * hole
			for z: float in [h, -h]:
				_quad(st, Vector3(p0.x, p0.y, z), Vector3(p1.x, p1.y, z), Vector3(q1.x, q1.y, z), Vector3(q0.x, q0.y, z))
			_quad(st, Vector3(q0.x, q0.y, h), Vector3(q1.x, q1.y, h), Vector3(q1.x, q1.y, -h), Vector3(q0.x, q0.y, -h))
			if rim_edge[k]:
				_quad(st, Vector3(p0.x, p0.y, h), Vector3(p1.x, p1.y, h), Vector3(p1.x, p1.y, -h), Vector3(p0.x, p0.y, -h))
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["value", "order"])


func _apply(v: Variant) -> void:
	value = clampf(float(v), -1.0, 1.0)


func _process(_delta: float) -> void:
	_wheel.rotation.z = -value * WHEEL_TURNS


# --- AI helmsman / elevator man (host) ----------------------------------------------------

## Host: set the standing order (comms panel or speaking tube).
func set_order(v: float) -> void:
	order = fposmod(v, 360.0) if is_helm else maxf(v, 0.0)


func _occupant_changed(previous: int, current: int) -> void:
	super(previous, current)
	if is_inside_tree() and multiplayer.is_server() and current < 0 and order < 0.0:
		var sc := game().ship_controller
		set_order(sc.heading_deg() if is_helm else sc.altitude())


func _physics_process(delta: float) -> void:
	if occupant >= 0 or not multiplayer.is_server():
		_last_heading = NAN
		return
	if _crew_data == null:
		_crew_data = CrewData.new()
	var sc := game().ship_controller
	var want := 0.0
	if is_helm:
		var h := sc.heading_deg()
		var rate := 0.0 if is_nan(_last_heading) else HelmsmanSim.heading_error(h, _last_heading) / delta
		_last_heading = h
		want = HelmsmanSim.rudder_for(HelmsmanSim.heading_error(order, h), rate, _crew_data)
	else:
		want = HelmsmanSim.elevator_for(order - sc.altitude(), sc.climb_rate(), _crew_data)
	value = HelmsmanSim.turn_wheel(value, want, TURN_RATE, delta)


## The order as the bridge reads it.
func order_text() -> String:
	if order < 0.0:
		return "none"
	return "steer %03d" % int(round(order)) if is_helm else "hold %d m" % int(round(order))


func local_entered() -> void:
	_local_value = value


func local_physics(delta: float) -> void:
	var input := Input.get_axis("move_left", "move_right") if use_strafe_keys else Input.get_axis("move_back", "move_forward")
	var v := _local_value + input * TURN_RATE * delta
	if Input.is_action_pressed("station_center"):
		v = move_toward(v, 0.0, TURN_RATE * 2.0 * delta)
	v = clampf(v, -1.0, 1.0)
	if not is_equal_approx(v, _local_value):
		_local_value = v
		submit(v)


func hud_text() -> String:
	var keys := "A/D" if use_strafe_keys else "W/S"
	var side := value_label_pos if value > 0.02 else (value_label_neg if value < -0.02 else "CENTRE")
	return "%s   %d%% %s   [%s turn, C centre]" % [display_name.capitalize(), int(absf(value) * 100.0), side, keys]
