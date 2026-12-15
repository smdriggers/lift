@tool
class_name ShipLamp
extends Node3D

## One of the ship's lamps (IMPLEMENTATION.md §15, lighting): an instance of
## scenes/ship/lamp.tscn in ship.tscn, at the point its fixture hangs from. Its `Light` and the
## `Halo` round the bulb are nodes in that scene; this script sets them from the ship's
## LightingData (assets/data/lighting.tres) by the lamp's kind, and follows that resource as it's
## edited, in the editor as well as in the game.

## Which kind of lamp this is: its energy, range and shadows come from LightingData.lamp().
@export_enum("keel", "dorsal", "side", "gondola", "bridge", "navcomms", "shaft", "platform") var kind: String = "keel":
	set(v):
		kind = v
		_apply()
## This lamp's energy against its kind's (1: as the kind says).
@export_range(0.0, 4.0, 0.01) var energy_scale: float = 1.0:
	set(v):
		energy_scale = v
		_apply()

## How much daylight there is (SkyLighting.daylight, 0 at night, 1 by day), for every lamp:
## SkyApply sets it. Lamps in windowed rooms dim with it (LightingData.day_dim).
static var daylight: float = 0.0
const GROUP := &"ship_lamps"

## The light, in the bulb (below this node for the caged lamps).
var light: OmniLight3D
var _halo: MeshInstance3D
var _halo_mat: ShaderMaterial
var _data: LightingData


## Set the daylight for every lamp (SkyApply calls this when it lights the sky).
static func set_daylight(d: float) -> void:
	if absf(d - daylight) < 0.002:
		return
	daylight = d
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(GROUP):
		(n as ShipLamp)._apply()


func _enter_tree() -> void:
	add_to_group(GROUP)
	if _data == null:
		_data = LightingData.ship()
	if not _data.changed.is_connected(_apply):
		_data.changed.connect(_apply)
	if light == null:
		light = get_node_or_null("Light") as OmniLight3D
		if light != null:
			_halo = light.get_node("Halo") as MeshInstance3D
			_halo_mat = _halo.material_override as ShaderMaterial
	_apply()


func _exit_tree() -> void:
	if _data != null and _data.changed.is_connected(_apply):
		_data.changed.disconnect(_apply)


func _apply() -> void:
	if light == null or _data == null:
		return
	var k := _data.lamp(StringName(kind))
	var day := lerpf(1.0, _data.day_dim, daylight) if _data.windowed(StringName(kind)) else 1.0
	var caged := _data.caged(StringName(kind))
	light.position = Vector3(0.0, -_data.caged_bulb_drop if caged else 0.0, 0.0)
	light.light_color = _data.lamp_color
	light.light_energy = k.x * energy_scale * day
	light.omni_range = k.y
	light.omni_attenuation = _data.lamp_attenuation
	light.light_size = _data.bulb_size
	light.shadow_enabled = k.z > 0.5
	light.light_cull_mask = ShipLighting.LAMP_MASK
	light.distance_fade_enabled = true
	light.distance_fade_begin = _data.lamp_fade_distance
	light.distance_fade_shadow = _data.shadow_distance
	# One length serves both: the shadow fades over it, and so does the whole light far off.
	light.distance_fade_length = _data.shadow_fade
	(_halo.mesh as QuadMesh).size = Vector2(_data.halo_size, _data.halo_size)
	# Never culled for being outside its tiny box before the vertex shader turns it.
	_halo.extra_cull_margin = _data.halo_size
	_halo_mat.set_shader_parameter("color", _data.lamp_color)
	_halo_mat.set_shader_parameter("energy", _data.halo_energy * day)
	_halo_mat.set_shader_parameter("near_fade", _data.halo_near_fade)
