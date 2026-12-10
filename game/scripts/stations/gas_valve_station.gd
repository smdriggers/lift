class_name GasValveStation
extends Station

## Bridge gas-valve control (DESIGN.md §6.3): opens the cell valves to dump lift. Venting is
## quick and permanent for the sortie. W opens, S closes; the lever stays where it's left.
## The panel carries the buoyancy gauges: altimeter, variometer, static lift and gas, and a
## trim gauge below them (needle up = level).

const LEVER_RATE := 1.5
const LEVER_SWING := deg_to_rad(70.0)
## Gauge ranges.
const ALT_MAX := 2000.0
const CLIMB_MAX := 6.0
const LIFT_RANGE := 3000.0
const TRIM_RANGE_DEG := 10.0

## 0 (shut) .. 1 (fully open).
var value: float = 0.0
var _local_value: float = 0.0
var _lever: Node3D
var _altimeter: Gauge
var _variometer: Gauge
var _lift: Gauge
var _gas: Gauge
var _trim: Gauge


static func make() -> GasValveStation:
	var s := GasValveStation.new()
	s.name = "GasValves"
	s.display_name = "the gas valves"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.2, -0.05)
	interact_size = Vector3(0.9, 0.7, 0.3)
	stand_offset = Vector3(0.0, 0.0, 0.75)


func _build() -> void:
	if StationArt.available():
		# Modelled pedestal, panel and lever quadrant (build_station_props.py).
		StationArt.add(self, "GasValve_body")
		_add_gauges()
		_lever = Node3D.new()
		_lever.position = Vector3(0.0, 1.0, -0.06)
		add_child(_lever)
		StationArt.add(_lever, "GasValve_lever")
		return
	var metal := GreyboxBuilder.make_material(Color(0.25, 0.27, 0.28), 0.8, 0.45)
	var red := GreyboxBuilder.make_material(Color(0.7, 0.12, 0.08), 0.2, 0.5)
	var panel := BoxMesh.new()
	panel.size = Vector3(0.9, 0.55, 0.06)
	var pmi := MeshInstance3D.new()
	pmi.mesh = panel
	pmi.position = Vector3(0.0, 1.45, -0.12)
	pmi.material_override = metal
	add_child(pmi)
	var post := BoxMesh.new()
	post.size = Vector3(0.14, 1.175, 0.1)
	var post_mi := MeshInstance3D.new()
	post_mi.mesh = post
	post_mi.position = Vector3(0.0, 0.588, -0.14)
	post_mi.material_override = metal
	add_child(post_mi)
	_add_gauges()
	_lever = Node3D.new()
	_lever.position = Vector3(0.0, 1.0, -0.06)
	add_child(_lever)
	var arm := BoxMesh.new()
	arm.size = Vector3(0.04, 0.32, 0.04)
	var ami := MeshInstance3D.new()
	ami.mesh = arm
	ami.position = Vector3(0.0, 0.16, 0.0)
	ami.material_override = metal
	_lever.add_child(ami)
	var knob := SphereMesh.new()
	knob.radius = 0.04
	knob.height = 0.08
	var kmi := MeshInstance3D.new()
	kmi.mesh = knob
	kmi.position = Vector3(0.0, 0.33, 0.0)
	kmi.material_override = red
	_lever.add_child(kmi)


func _add_gauges() -> void:
	_altimeter = _gauge("ALT", Vector3(-0.32, 1.52, -0.08))
	_variometer = _gauge("CLIMB", Vector3(-0.11, 1.52, -0.08))
	_lift = _gauge("LIFT", Vector3(0.11, 1.52, -0.08))
	_gas = _gauge("GAS", Vector3(0.32, 1.52, -0.08))
	_trim = _gauge("TRIM", Vector3(0.32, 1.28, -0.08))


func _gauge(caption: String, pos: Vector3) -> Gauge:
	var g := Gauge.make(caption)
	g.position = pos
	add_child(g)
	return g


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["value"])


func _apply(v: Variant) -> void:
	value = clampf(float(v), 0.0, 1.0)


func _process(_delta: float) -> void:
	_lever.rotation.x = value * LEVER_SWING # pulled towards the user
	var g := game()
	if g == null or g.ship_controller == null:
		return
	var sc := g.ship_controller
	_altimeter.set_fraction(sc.altitude() / ALT_MAX)
	_variometer.set_fraction(0.5 + 0.5 * sc.climb_rate() / CLIMB_MAX)
	_lift.set_fraction(0.5 + 0.5 * sc.net_lift_kg / LIFT_RANGE)
	_gas.set_fraction(sc.net_gas_fraction)
	_trim.set_fraction(0.5 + 0.5 * sc.net_trim_deg / TRIM_RANGE_DEG)


func local_entered() -> void:
	_local_value = value


func local_physics(delta: float) -> void:
	var input := Input.get_axis("move_back", "move_forward")
	var v := clampf(_local_value + input * LEVER_RATE * delta, 0.0, 1.0)
	if not is_equal_approx(v, _local_value):
		_local_value = v
		submit(v)


func hud_text() -> String:
	var g := game()
	var sc := g.ship_controller if g != null else null
	var state := "SHUT" if value < 0.01 else "OPEN %d%%" % int(value * 100.0)
	var line := "Gas valves %s   [W open, S close]" % state
	if sc != null:
		line += "\n" + sc.buoyancy_text()
	return line
