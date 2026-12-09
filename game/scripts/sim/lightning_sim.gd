class_name LightningSim
extends RefCounted

## When and where lightning strikes in a storm (IMPLEMENTATION.md §15). Pure logic: no Node
## dependencies. The host steps it and tells every peer about each strike.

var data: SkyData
var _rng := RandomNumberGenerator.new()
var _until_next: float = -1.0


func _init(p_data: SkyData = null, seed_value: int = 1) -> void:
	data = p_data if p_data != null else SkyData.new()
	_rng.seed = seed_value


## Mean seconds between strikes for a storm strength, or INF when there's no lightning.
func mean_interval(storm: float) -> float:
	if storm < data.lightning_threshold:
		return INF
	var k := inverse_lerp(data.lightning_threshold, 1.0, minf(storm, 1.0))
	return lerpf(data.lightning_interval_weak, data.lightning_interval_full, k)


## Advances the clock. Returns the strikes this step as offsets from the ship (world
## horizontal metres: x, z), at most one per call.
func step(dt: float, storm: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var mean := mean_interval(storm)
	if is_inf(mean):
		_until_next = -1.0
		return out
	if _until_next < 0.0:
		_until_next = -mean * log(1.0 - _rng.randf() * 0.999)
	_until_next -= dt
	if _until_next <= 0.0:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(data.lightning_min_range, data.lightning_max_range)
		out.append(Vector2(cos(ang), sin(ang)) * dist)
		_until_next = -mean * log(1.0 - _rng.randf() * 0.999)
	return out
