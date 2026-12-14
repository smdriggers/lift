class_name BridgeInstruments
extends Node

## The bridge's working instruments (DESIGN.md §6.1). Their moving parts are separate objects in
## control_car.glb, each pivoted where it turns (blender/scripts/car_bridge.py, MOVING), and this
## node turns them about their local z from the ship's replicated state, so every peer reads the
## same dials:
##  - the binnacle compass card and the repeater compass card (heading);
##  - airspeed (mph), altimeter and variometer, and the inclinometer bubble (pitch);
##  - the rudder and elevator angle indicators;
##  - the wind indicators (DESIGN.md §6.6): a card that turns with the heading, with an arrow on
##    it pointing where the wind comes from, and the wind speed in mph;
##  - the engine board: a tachometer per gondola and a lamp, amber when the engine is damaged,
##    red (flashing) when it's burning, steady red when it's out.
## Needles ease towards their readings, like a damped movement.

## Dial ranges.
const AIRSPEED_MAX_MPH := 80.0
const WIND_MAX_MPH := 40.0
const MPH_PER_MS := 2.23694
const ALT_MAX := 2000.0
const CLIMB_MAX := 6.0
## The bubble's travel either side of centre (radians round its arc) and the pitch that takes it there.
const BUBBLE_TRAVEL := 0.3
const BUBBLE_PITCH_DEG := 15.0
## Needle sweeps (degrees), as built in car_bridge.py.
const SWEEP_FULL := 270.0
const SWEEP_ANGLE := 120.0
## How fast needles and cards follow their readings (1/s).
const NEEDLE_RATE := 6.0
const CARD_RATE := 2.5
const ENGINE_COUNT := 4

## The control car's art (the control_car.glb instance in ship.tscn).
@export var art: Node3D

var _parts: Dictionary = {} # part name -> Node3D
var _rest: Dictionary = {} # part name -> Transform3D
var _shown: Dictionary = {} # part name -> current angle (radians)
var _lamp_amber: StandardMaterial3D
var _lamp_red: StandardMaterial3D
var _time: float = 0.0


func _ready() -> void:
	if art == null:
		art = get_node_or_null("../ControlCarArt") as Node3D
	if art == null:
		return
	var names := ["Bridge_compass_card", "Bridge_repeater_card", "Bridge_incline_bubble",
		"Bridge_needle_airspeed", "Bridge_needle_altitude", "Bridge_needle_climb",
		"Bridge_needle_rudder", "Bridge_needle_elevator",
		"Bridge_wind_card", "Bridge_needle_wind_dir", "Bridge_needle_wind_speed"]
	for i: int in ENGINE_COUNT:
		names.append("Bridge_needle_engine_%d" % i)
		names.append("Bridge_lamp_engine_%d" % i)
	for n: String in names:
		var node := art.find_child(n, true, false) as Node3D
		if node == null:
			push_warning("BridgeInstruments: %s not in the control car art" % n)
			continue
		_parts[n] = node
		_rest[n] = node.transform
		_shown[n] = 0.0
	_lamp_amber = _lamp_material(Color(1.0, 0.6, 0.15))
	_lamp_red = _lamp_material(Color(1.0, 0.12, 0.06))


static func _lamp_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 4.0
	return m


## Needle angle about the face normal for a reading `frac` (0..1) on a dial of `sweep_deg`:
## 0 at the start of the scale (lower left), clockwise to the end.
static func needle_angle(frac: float, sweep_deg: float) -> float:
	var sw := deg_to_rad(sweep_deg)
	return -(-sw * 0.5 + sw * clampf(frac, 0.0, 1.0))


## Card angle about the card's normal for a compass heading (degrees, 0 north, clockwise).
static func card_angle(heading_deg: float) -> float:
	return deg_to_rad(heading_deg)


## The wind arrow's angle on its dial for a wind from `from_deg` with the ship heading
## `heading_deg`: it points at from_deg on the card, which has turned with the heading, so it
## stands (from - heading) clockwise of the lubber mark.
static func wind_arrow_angle(from_deg: float, heading_deg: float) -> float:
	return -deg_to_rad(wrapf(from_deg - heading_deg, -180.0, 180.0))


## Bubble angle round its arc for a pitch (degrees, nose up positive): it runs to the high end.
static func bubble_angle(pitch_deg: float) -> float:
	return clampf(pitch_deg / BUBBLE_PITCH_DEG, -1.0, 1.0) * BUBBLE_TRAVEL


func _process(delta: float) -> void:
	_time += delta
	var g := get_tree().get_first_node_in_group("game") as Game
	if g == null or g.ship_controller == null:
		return
	var sc := g.ship_controller
	var heading := sc.heading_deg()
	_turn_card("Bridge_compass_card", card_angle(heading), delta)
	_turn_card("Bridge_repeater_card", card_angle(heading), delta)
	_turn("Bridge_needle_airspeed", needle_angle(sc.speed() * MPH_PER_MS / AIRSPEED_MAX_MPH, SWEEP_FULL), delta)
	_turn("Bridge_needle_altitude", needle_angle(sc.altitude() / ALT_MAX, SWEEP_FULL), delta)
	_turn("Bridge_needle_climb", needle_angle(0.5 + 0.5 * sc.climb_rate() / CLIMB_MAX, SWEEP_FULL), delta)
	_turn("Bridge_needle_rudder", needle_angle(0.5 + 0.5 * sc.net_rudder, SWEEP_ANGLE), delta)
	_turn("Bridge_needle_elevator", needle_angle(0.5 + 0.5 * sc.net_elevator, SWEEP_ANGLE), delta)
	var wind := Vector2(sc.net_wind.x, sc.net_wind.z)
	_turn_card("Bridge_wind_card", card_angle(heading), delta)
	if wind.length() > 0.05:
		_turn_card("Bridge_needle_wind_dir", wind_arrow_angle(WindSim.from_of(sc.net_wind), heading), delta)
	_turn("Bridge_needle_wind_speed", needle_angle(wind.length() * MPH_PER_MS / WIND_MAX_MPH, SWEEP_FULL), delta)
	var fwd := -sc.display_pose.basis.z
	var pitch := rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0)))
	_turn("Bridge_incline_bubble", bubble_angle(pitch), delta)
	var dmg := g.engine_damage
	for i: int in ENGINE_COUNT:
		_turn("Bridge_needle_engine_%d" % i, needle_angle(absf(sc.engine_throttle(i)), SWEEP_FULL), delta)
		var lamp := _parts.get("Bridge_lamp_engine_%d" % i) as MeshInstance3D
		if lamp == null:
			continue
		var mat: Material = null
		if dmg != null:
			var health := dmg.health_fraction(i)
			if health <= 0.0:
				mat = _lamp_red
			elif dmg.is_burning(i):
				mat = _lamp_red if fmod(_time, 0.8) < 0.4 else null
			elif health < 0.999:
				mat = _lamp_amber
		lamp.material_override = mat


func _turn(part: String, angle: float, delta: float) -> void:
	if not _parts.has(part):
		return
	var a := lerpf(float(_shown[part]), angle, 1.0 - exp(-NEEDLE_RATE * delta))
	_set_angle(part, a)


## Cards take the short way round.
func _turn_card(part: String, angle: float, delta: float) -> void:
	if not _parts.has(part):
		return
	var cur := float(_shown[part])
	var a := cur + wrapf(angle - cur, -PI, PI) * (1.0 - exp(-CARD_RATE * delta))
	_set_angle(part, wrapf(a, -PI, PI))


func _set_angle(part: String, a: float) -> void:
	_shown[part] = a
	var rest: Transform3D = _rest[part]
	(_parts[part] as Node3D).transform = Transform3D(rest.basis * Basis(Vector3(0.0, 0.0, 1.0), a), rest.origin)
