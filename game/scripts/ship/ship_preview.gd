@tool
class_name ShipPreview
extends Node3D

## The ship in the editor, lit as in the game (IMPLEMENTATION.md §15, lighting). Its Sun and
## WorldEnvironment are ordinary nodes: select and edit them. Changing hour, clouds or storm here
## sets the sun, sky, fog, exposure and the light inside the hull as the game would at that time
## and weather (SkyLighting); after that, hand edits stay until you change one again.
##  - assets/data/lighting.tres: the lamps, halos and interior reflections (ShipLamp follows it);
##  - assets/data/sky.tres: how the sky, sun and fog change with the hour and weather;
##  - assets/data/sky_environment.tres (the WorldEnvironment): ambient light, SSAO, SSIL, glow,
##    tonemapping. The game's level uses the same file.
## Editor only: the game puts the ship in a level (scenes/levels/).

@export_range(0.0, 24.0, 0.05) var hour: float = 14.0:
	set(v):
		hour = v
		apply_sky()
@export_range(0.0, 1.0, 0.01) var clouds: float = 0.3:
	set(v):
		clouds = v
		apply_sky()
@export_range(0.0, 1.0, 0.01) var storm: float = 0.0:
	set(v):
		storm = v
		apply_sky()


func _ready() -> void:
	apply_sky()


## Light the preview for `hour`, `clouds` and `storm`.
func apply_sky() -> void:
	if not is_inside_tree():
		return
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	var l := SkyLighting.evaluate(hour, clouds, storm, SkyData.ship())
	SkyApply.apply(l, sun, we.environment if we != null else null, get_node_or_null("SkyFill") as SkyFill)
