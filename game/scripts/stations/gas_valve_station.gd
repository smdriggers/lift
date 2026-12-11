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
@onready var _lever: Node3D = $Lever
@onready var _altimeter: Gauge = $Altimeter
@onready var _variometer: Gauge = $Variometer
@onready var _lift: Gauge = $LiftGauge
@onready var _gas: Gauge = $GasGauge
@onready var _trim: Gauge = $TrimGauge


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
