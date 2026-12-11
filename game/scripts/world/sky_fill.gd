@tool
class_name SkyFill
extends Node3D

## The light from the sky, as four soft directional lights low in the sky to the north, east,
## south and west (IMPLEMENTATION.md §15, lighting). They cast shadows, so the sky only lights
## what it can reach: through windows, doorways, hatches and holes. Spaces closed off from the
## sky stay dark (ambient light is off: assets/data/sky_environment.tres). Each light takes the
## sky's colour in its own direction, so the sunward side is warmer and brighter, and they all
## fade with the sky at night. They're fixed to the world, so the light on the ship shifts as it
## turns.
##
## Its children are the four lights, in order north, east, south, west. Edit their shadow settings
## freely: the sky sets only their direction, colour and energy. Specular is off on all four, so
## only the sun and the lamps make highlights.

## How bright each light is. The light's colour is the sky's, so this scales the sky.
@export_range(0.0, 2.0, 0.01) var energy: float = 0.35:
	set(v):
		energy = v
		_refresh()
## How high above the horizon the lights are, in degrees.
@export_range(0.0, 89.0, 0.5) var elevation_degrees: float = 15.0:
	set(v):
		elevation_degrees = v
		_refresh()

## Compass directions (world space: +X east, +Z south, as SkyLighting).
const AZIMUTHS: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]

var _last: SkyLighting


## Light the four for the sky state `l`.
func apply(l: SkyLighting) -> void:
	_last = l
	_refresh()


func _refresh() -> void:
	if _last == null or not is_inside_tree():
		return
	var e := deg_to_rad(elevation_degrees)
	var lights := _lights()
	for i: int in mini(lights.size(), AZIMUTHS.size()):
		var d := AZIMUTHS[i] * cos(e) + Vector3.UP * sin(e)
		var light := lights[i]
		light.basis = Basis.looking_at(-d, Vector3.UP)
		var c := sky_colour(_last, d)
		light.light_color = c
		light.light_energy = energy
		light.visible = energy > 0.0 and c.get_luminance() > 0.0005


## The sky's colour looking along `d` (world space), as assets/shaders/sky.gdshader draws it:
## horizon to zenith, plus the sunrise and sunset glow on the sun's side.
static func sky_colour(l: SkyLighting, d: Vector3) -> Color:
	var h := d.y
	var col: Color
	if h >= 0.0:
		col = l.horizon.lerp(l.zenith, pow(clampf(h, 0.0, 1.0), 0.45))
	else:
		col = l.horizon.lerp(l.ground, clampf(-h * 4.0, 0.0, 1.0))
	var c := maxf(d.dot(l.sun_dir.normalized()), 0.0)
	var around := pow(c, 3.0) * 0.8 + pow(c, 24.0) * 0.8
	var g := l.glow * around * exp(-absf(h) * 4.0) * 2.2
	col += Color(l.glow_color.r * g, l.glow_color.g * g, l.glow_color.b * g, 0.0)
	col.a = 1.0
	return col


func _lights() -> Array[DirectionalLight3D]:
	var out: Array[DirectionalLight3D] = []
	for c: Node in get_children():
		if c is DirectionalLight3D:
			out.append(c as DirectionalLight3D)
	return out
