class_name WindSim
extends RefCounted

## The wind over a level (DESIGN.md §6.6): a mean direction and speed that veer and gust slowly
## over a sortie, and blow harder and less steadily as a storm comes in. Everything in the air
## drifts with it: the ship, fighters, rounds and bombs.
## Pure logic: no Node dependencies. The level's Wind node holds the numbers.
## Directions are compass bearings (0 = north = world -Z, 90 = east = +X). `from_deg` is where
## the wind blows FROM, as a weather report gives it.

## Mean direction the wind blows from (degrees) and its mean speed (m/s).
var from_deg: float = 0.0
var speed: float = 0.0
## How far the direction swings either side of the mean (degrees), and the speed (m/s).
var veer_deg: float = 0.0
var gust: float = 0.0
## Seconds for the slowest swing; the faster swing is incommensurate with it.
var period: float = 600.0
## What a full storm adds: to the mean speed (m/s), to the gusts either side of it (m/s) and to
## the swing in direction either way (degrees).
var storm_speed: float = 0.0
var storm_gust: float = 0.0
var storm_veer_deg: float = 0.0

## The storm level (SkyLighting's 0-1) below which the wind doesn't feel it.
const STORM_START := 0.15
## Seconds for the slower swing of a squall's gusts, and of its direction.
const SQUALL_GUST_PERIOD := 47.0
const SQUALL_VEER_PERIOD := 71.0


func _init(p_from_deg: float = 0.0, p_speed: float = 0.0, p_veer_deg: float = 0.0, p_gust: float = 0.0, p_period: float = 600.0) -> void:
	from_deg = p_from_deg
	speed = p_speed
	veer_deg = p_veer_deg
	gust = p_gust
	period = maxf(p_period, 1.0)


## How much of the storm's extra wind blows at a storm level, 0-1.
static func storm_share(storm: float) -> float:
	return smoothstep(STORM_START, 1.0, storm)


## Direction the wind blows from at sortie time t (s) in a storm of 0-1, degrees 0-360.
func from_deg_at(t: float, storm: float = 0.0) -> float:
	var w := TAU / period
	var q := TAU / SQUALL_VEER_PERIOD
	var squall := storm_veer_deg * storm_share(storm) * (0.7 * sin(q * t + 0.9) + 0.3 * sin(q * 2.414 * t + 2.7))
	return fposmod(from_deg + veer_deg * (0.7 * sin(w * t) + 0.3 * sin(w * 2.618 * t + 1.3)) + squall, 360.0)


## Wind speed at sortie time t (s) in a storm of 0-1, m/s, never below zero.
func speed_at(t: float, storm: float = 0.0) -> float:
	var w := TAU / period
	var q := TAU / SQUALL_GUST_PERIOD
	var share := storm_share(storm)
	var squall := storm_gust * (0.6 * sin(q * t + 1.7) + 0.4 * sin(q * 2.618 * t + 0.6))
	return maxf(speed + gust * (0.6 * sin(w * 1.618 * t + 0.4) + 0.4 * sin(w * 4.236 * t + 2.1)) + share * (storm_speed + squall), 0.0)


## The air's velocity at sortie time t (m/s, world space, horizontal).
func velocity_at(t: float, storm: float = 0.0) -> Vector3:
	return velocity_from(from_deg_at(t, storm), speed_at(t, storm))


## A wind blowing from `from_bearing` (degrees) at `spd` m/s, as a world velocity.
static func velocity_from(from_bearing: float, spd: float) -> Vector3:
	return bearing_vector(from_bearing + 180.0) * spd


## Unit world vector along a compass bearing (degrees).
static func bearing_vector(bearing_deg: float) -> Vector3:
	var b := deg_to_rad(bearing_deg)
	return Vector3(sin(b), 0.0, -cos(b))


## Compass bearing (degrees 0-360) of a world vector's horizontal part.
static func bearing_of(v: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(v.x, -v.z)), 360.0)


## Where a wind of world velocity `wind` blows from, degrees 0-360.
static func from_of(wind: Vector3) -> float:
	return fposmod(bearing_of(wind) + 180.0, 360.0)
