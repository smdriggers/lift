@tool
class_name TimeOfDay
extends Node

## A level's time of day and weather (IMPLEMENTATION.md §15, levels). The game starts the sky
## here (unless --time, --clouds or --storm say otherwise). In play the clock runs at
## seconds_per_hour and the weather changes inside the ranges below (WeatherSim). In the editor, changing them lights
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
@export_range(0.0, 3600.0, 0.5, "or_greater") var seconds_per_hour: float = 0.0

@export_group("Weather in play")
## Let the weather change over the sortie. Off holds `clouds` and `storm` as they are.
@export var weather_changes: bool = false
## Least and most cloud cover (x, y), 0-1. Narrow it to theme the mission.
@export var clouds_range: Vector2 = Vector2(0.1, 0.85)
## Least and most storm (x, y), 0-1. It rains from 0.2 and there's lightning from 0.45.
@export var storm_range: Vector2 = Vector2(0.0, 0.5)
## Start in a mix drawn from the ranges, instead of at `clouds` and `storm`.
@export var random_start: bool = false
## Shortest and longest a spell of weather holds, in real seconds.
@export var hold_seconds: Vector2 = Vector2(120.0, 300.0)
## Shortest and longest the change to the next spell takes, in real seconds.
@export var change_seconds: Vector2 = Vector2(60.0, 150.0)


func _ready() -> void:
	_preview()


## The sky state the game starts with: (hour, cloud cover, storm), as Game.net_sky.
func sky() -> Vector3:
	return Vector3(hour, clouds, storm)


## The sortie's weather, or null if it holds still.
func weather(seed_value: int) -> WeatherSim:
	if not weather_changes:
		return null
	return WeatherSim.new(clouds, storm, clouds_range, storm_range, hold_seconds, change_seconds, seed_value, random_start)


## Editor only: light the level (the game lights it from Game.net_sky).
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var level := get_parent()
	var sun := level.get_node_or_null("Sun") as DirectionalLight3D
	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var l := SkyLighting.evaluate(hour, clouds, storm, SkyData.ship())
	SkyApply.apply(l, sun, we.environment if we != null else null, level.get_node_or_null("SkyFill") as SkyFill)
