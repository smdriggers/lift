@tool
class_name TimeOfDay
extends Node

## A level's time of day and weather (IMPLEMENTATION.md §15, levels). The game starts the sky
## here (unless --time, --clouds or --storm say otherwise). In the editor, changing them lights
## the level as the game would at that hour and weather: the level's Sun, its WorldEnvironment
## (sky, fog, exposure) and the light inside the ship's hull. Hand edits to the Sun stay until
## one of these changes again.

@export_range(0.0, 24.0, 0.05) var hour: float = 14.0:
	set(v):
		hour = v
		_preview()
@export_range(0.0, 1.0, 0.01) var clouds: float = 0.3:
	set(v):
		clouds = v
		_preview()
@export_range(0.0, 1.0, 0.01) var storm: float = 0.0:
	set(v):
		storm = v
		_preview()
## In play, real seconds for each hour of sky time: 0 holds the hour still. At 10, sunrise to
## sunset (SkyData sunrise_hour to sunset_hour, 12 hours) takes two minutes.
@export_range(0.0, 600.0, 0.5) var seconds_per_hour: float = 0.0


func _ready() -> void:
	_preview()


## The sky state the game starts with: (hour, cloud cover, storm), as Game.net_sky.
func sky() -> Vector3:
	return Vector3(hour, clouds, storm)


## Editor only: light the level (the game lights it from Game.net_sky).
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var level := get_parent()
	var sun := level.get_node_or_null("Sun") as DirectionalLight3D
	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var l := SkyLighting.evaluate(hour, clouds, storm, SkyData.ship())
	SkyApply.apply(l, sun, we.environment if we != null else null, level.get_node_or_null("SkyFill") as SkyFill)
