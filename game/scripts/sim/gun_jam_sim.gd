class_name GunJamSim
extends RefCounted

## Gun jams (DESIGN.md §8 [Proposed]). Pure logic. Each shot may jam the gun, more likely the
## hotter it is. A jammed gun can't fire until its gunner works the charging handle for
## jam_clear_time.

var data: GunData
var jammed: bool = false
## Seconds the charging handle has been worked on the current jam.
var clear_progress: float = 0.0


func _init(p_data: GunData = null) -> void:
	data = p_data if p_data != null else GunData.new()


## Chance that one shot at `heat` (0..1) jams the gun.
func jam_chance(heat: float) -> float:
	var h := clampf(heat, 0.0, 1.0)
	return lerpf(data.jam_chance_cold, data.jam_chance_hot, h * h)


## Called after each shot. Returns true if that shot jammed the gun.
func after_shot(heat: float, roll: float) -> bool:
	if not jammed and roll < jam_chance(heat):
		jammed = true
		clear_progress = 0.0
		return true
	return false


## Work the charging handle for dt seconds while `holding`. Letting go starts over.
## Returns true on the step that clears the jam.
func work(dt: float, holding: bool) -> bool:
	if not jammed:
		clear_progress = 0.0
		return false
	if not holding:
		clear_progress = 0.0
		return false
	clear_progress += dt
	if clear_progress >= data.jam_clear_time:
		jammed = false
		clear_progress = 0.0
		return true
	return false
