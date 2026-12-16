class_name WeatherSim
extends RefCounted

## The weather over a sortie (DESIGN.md §10.1): cloud cover and storm, each kept inside the
## level's range. It goes in spells: the weather holds for a while, then eases over to a new mix
## drawn from the ranges and holds again. Storms come with heavy cloud. Pure logic: no Node
## dependencies. The level's TimeOfDay holds the numbers and the host steps it.

var clouds: float = 0.0
var storm: float = 0.0

## (min, max) of cloud cover and storm, 0-1. Equal ends hold that value.
var clouds_range: Vector2
var storm_range: Vector2
## (min, max) seconds a spell holds, and seconds the change to the next one takes.
var hold_range: Vector2
var change_range: Vector2

var _rng := RandomNumberGenerator.new()
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _changing: bool = false
var _phase_time: float = 0.0
var _phase_length: float = 0.0


## Starts at (p_clouds, p_storm), brought inside the ranges, or at a mix drawn from them if
## `random_start`. The same seed gives the same weather.
func _init(p_clouds: float, p_storm: float, p_clouds_range: Vector2, p_storm_range: Vector2,
		p_hold_range: Vector2, p_change_range: Vector2, seed_value: int, random_start: bool = false) -> void:
	clouds_range = _ordered(p_clouds_range).clamp(Vector2.ZERO, Vector2.ONE)
	storm_range = _ordered(p_storm_range).clamp(Vector2.ZERO, Vector2.ONE)
	hold_range = _ordered(p_hold_range).maxf(1.0)
	change_range = _ordered(p_change_range).maxf(1.0)
	_rng.seed = seed_value
	var start := _draw() if random_start else Vector2(
		clampf(p_clouds, clouds_range.x, clouds_range.y), clampf(p_storm, storm_range.x, storm_range.y))
	clouds = start.x
	storm = start.y
	_from = start
	_to = start
	_phase_length = _rng.randf_range(hold_range.x, hold_range.y)


## Advances the weather by dt seconds.
func step(dt: float) -> void:
	_phase_time += maxf(dt, 0.0)
	while _phase_time >= _phase_length:
		_phase_time -= _phase_length
		if _changing:
			_changing = false
			_from = _to
			_phase_length = _rng.randf_range(hold_range.x, hold_range.y)
		else:
			_changing = true
			_to = _draw()
			_phase_length = _rng.randf_range(change_range.x, change_range.y)
	var now := _from.lerp(_to, smoothstep(0.0, 1.0, _phase_time / _phase_length)) if _changing else _from
	clouds = now.x
	storm = now.y


## A new (clouds, storm) from the ranges. How stormy it can be rises with how cloudy it is.
func _draw() -> Vector2:
	var cloud_k := _rng.randf()
	var storm_k := clampf(cloud_k * cloud_k * _rng.randf_range(0.3, 1.2), 0.0, 1.0)
	return Vector2(lerpf(clouds_range.x, clouds_range.y, cloud_k), lerpf(storm_range.x, storm_range.y, storm_k))


static func _ordered(r: Vector2) -> Vector2:
	return Vector2(minf(r.x, r.y), maxf(r.x, r.y))
