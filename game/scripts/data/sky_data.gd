@tool
class_name SkyData
extends Resource

## Look of the sky through the day and in any weather (IMPLEMENTATION.md §15, lighting).
## Read by SkyLighting. Starting values, tuned by eye. The game's values are
## assets/data/sky.tres (PATH): edit it in the inspector, and the ship preview scene follows.

## The game's tuned values.
const PATH := "res://assets/data/sky.tres"

@export_group("Sun path")
@export var sunrise_hour: float = 6.0
@export var sunset_hour: float = 18.0
## How high the sun gets at midday.
@export var noon_elevation_deg: float = 62.0
## The moon is a fixed light at night, opposite the sun's midday bearing.
@export var moon_elevation_deg: float = 22.0

@export_group("Light")
@export var sun_energy: float = 1.6
@export var moon_energy: float = 0.2
@export var noon_sun_color: Color = Color(1.0, 0.95, 0.86)
@export var low_sun_color: Color = Color(1.0, 0.48, 0.2)
@export var moon_color: Color = Color(0.55, 0.65, 0.95)
## Fraction of direct light a full overcast takes away; a storm takes the rest of the margin.
@export var overcast_dimming: float = 0.8
@export var storm_dimming: float = 0.95

@export_group("Sky colours")
@export var day_zenith: Color = Color(0.22, 0.42, 0.76)
@export var day_horizon: Color = Color(0.70, 0.80, 0.90)
@export var golden_zenith: Color = Color(0.12, 0.14, 0.34)
@export var golden_horizon: Color = Color(1.0, 0.52, 0.26)
@export var golden_glow: Color = Color(1.0, 0.42, 0.16)
@export var night_zenith: Color = Color(0.006, 0.01, 0.03)
@export var night_horizon: Color = Color(0.03, 0.045, 0.08)
@export var overcast_day: Color = Color(0.60, 0.63, 0.67)
@export var overcast_night: Color = Color(0.02, 0.022, 0.028)
@export var storm_color: Color = Color(0.20, 0.22, 0.25)

@export_group("Clouds")
## The cloud layer, world altitude (m). The ship flies in and out of it.
@export var cloud_base: float = 420.0
@export var cloud_top: float = 1500.0
## A full overcast and a storm are a ceiling over the ship rather than a fog round it.
@export var overcast_cloud_base: float = 950.0
@export var storm_cloud_base: float = 850.0
@export var storm_cloud_top: float = 3400.0
## Fraction of the sky covered at cloud cover 0 and 1.
@export var coverage_clear: float = 0.18
@export var coverage_overcast: float = 0.92
@export var cloud_density: float = 0.05

@export_group("Night sky")
@export var milky_way: float = 0.6
## Phase of the moon, 0 = new, 0.5 = full, 1 = new again.
@export var moon_phase: float = 0.62

@export_group("Lightning")
## Storms below this make no lightning.
@export var lightning_threshold: float = 0.45
## Mean seconds between strikes at the threshold and in a full storm.
@export var lightning_interval_weak: float = 25.0
@export var lightning_interval_full: float = 5.0
## Strikes land this far from the ship (m).
@export var lightning_min_range: float = 600.0
@export var lightning_max_range: float = 6000.0

@export_group("Exposure and fog")
@export var day_exposure: float = 1.05
@export var night_exposure: float = 1.7
@export var storm_exposure: float = 1.35
@export var base_fog_density: float = 0.00018
## Fog multiplier at full overcast and in a full storm.
@export var overcast_fog: float = 1.6
@export var storm_fog: float = 6.0
## Fog never gets thicker than this lets an island (or anything solid) show: at `min_visibility`
## metres at least `visibility_floor` of what's there comes through the fog (the user, 2026-12-14:
## an island must be seen from 1 km in the storm). It caps the storm's thickening, not the fog floor.
@export var min_visibility: float = 1000.0
@export_range(0.05, 1.0, 0.01) var visibility_floor: float = 0.6


## The game's sky values (PATH), or the defaults if that file is missing.
static func ship() -> SkyData:
	if ResourceLoader.exists(PATH):
		return load(PATH) as SkyData
	return SkyData.new()
