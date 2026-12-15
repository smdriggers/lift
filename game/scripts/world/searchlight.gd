class_name Searchlight
extends Node3D

## An island's searchlight (IMPLEMENTATION.md §15, levels): a lamp on a pedestal that throws a
## long shaft of light up into the sky. It sweeps the sky on its own, and swings onto the ship
## when she comes within `track_range`. By day it's nearly invisible, so it only shows at dusk,
## at night and in the storm. The shaft is a cone mesh (searchlight_beam.gdshader) and its light a
## SpotLight3D that lights the world only (the ship's lamps and shadows are its own business).
## Islands with a BombTarget add them (Island), so a level needs no setup.

## How fast the beam sweeps round the sky when it has nothing to follow (deg/s).
@export var sweep_speed_deg: float = 11.0
## The beam's elevation swings between these (deg above the horizon).
@export var elevation_min_deg: float = 38.0
@export var elevation_max_deg: float = 78.0
## It swings onto the ship within this distance (m), and follows her at this rate (rad/s).
@export var track_range: float = 3500.0
@export var track_rate: float = 1.4
## Offsets this light's sweep from its neighbours' (0..1 of a turn).
@export_range(0.0, 1.0, 0.01) var phase: float = 0.0
## Spot light energy at night.
@export var light_energy: float = 12.0

@onready var _pivot: Node3D = $Pivot
@onready var _light: SpotLight3D = $Pivot/Light
@onready var _beam: MeshInstance3D = $Pivot/Beam
@onready var _lens: MeshInstance3D = $Pivot/Lens
var _beam_mat: ShaderMaterial
var _lens_mat: StandardMaterial3D
var _t: float = 0.0
var _follow: float = 0.0  # 0: sweeping, 1: on the ship
var _dir: Vector3 = Vector3.UP


func _ready() -> void:
	_beam_mat = _beam.material_override as ShaderMaterial
	_lens_mat = _lens.material_override as StandardMaterial3D
	_light.light_cull_mask = ShipLighting.WORLD_LAYER
	# Far off, only the shaft shows; the light itself fades out well before it.
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 3200.0
	_light.distance_fade_length = 600.0
	_beam.visibility_range_end = 14000.0
	_beam.visibility_range_end_margin = 500.0
	_beam.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_t = phase * TAU / maxf(deg_to_rad(sweep_speed_deg), 0.01)
	_dir = _sweep_direction()
	_aim(_dir)
	# The world's visuals all go on the world layer (the ship's lamps leave it alone).
	ShipLighting.set_layer(self, ShipLighting.WORLD_LAYER)


func _process(delta: float) -> void:
	_t += delta
	# The ship is at the origin of the scene (the world moves round her: IMPLEMENTATION.md §3.1).
	var to_ship := to_local(Vector3.ZERO) - _pivot.position
	var in_range := to_ship.length() < track_range and to_ship.y > 0.0
	_follow = move_toward(_follow, 1.0 if in_range else 0.0, delta * 0.6)
	var want := _sweep_direction()
	if _follow > 0.0:
		want = want.slerp(to_ship.normalized(), smoothstep(0.0, 1.0, _follow))
	var ang := _dir.angle_to(want)
	if ang > 0.0001:
		_dir = _dir.slerp(want, minf(1.0, track_rate * delta / ang)).normalized()
	_aim(_dir)
	# Dim by day: bright at night and in the storm's gloom.
	var dark := 1.0 - smoothstep(0.35, 0.85, ShipLamp.daylight)
	_beam_mat.set_shader_parameter("intensity", dark)
	_light.light_energy = light_energy * dark
	_light.visible = dark > 0.01
	_beam.visible = dark > 0.01
	_lens_mat.emission_energy_multiplier = 1.0 + 7.0 * dark


func _sweep_direction() -> Vector3:
	var yaw := _t * deg_to_rad(sweep_speed_deg)
	var k := 0.5 + 0.5 * sin(_t * 0.23 + phase * TAU * 3.0)
	var el := deg_to_rad(lerpf(elevation_min_deg, elevation_max_deg, k))
	return Vector3(sin(yaw) * cos(el), sin(el), -cos(yaw) * cos(el))


func _aim(dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	_pivot.basis = Basis.looking_at(dir, up)
