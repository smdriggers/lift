class_name FighterBaseSim
extends RefCounted

## An enemy airfield on an island (DESIGN.md §7.4): it scrambles a squadron when the ship comes
## within range, sends another a while after each is shot down while she's still in range, and
## sends no more once its airfield has been bombed or its squadrons are spent. Pure logic.

var squadron: int = 3
var sorties: int = 3
## Horizontal distance from the base at which it scrambles (m).
var scramble_range: float = 8000.0
## Seconds after a squadron is shot down before the next can go.
var rearm_time: float = 90.0

## Squadrons sent so far.
var launched: int = 0
## The airfield has been bombed: nothing more takes off.
var knocked_out: bool = false
var _rearm: float = 0.0


func _init(p_squadron: int = 3, p_sorties: int = 3, p_range: float = 8000.0, p_rearm: float = 90.0) -> void:
	squadron = p_squadron
	sorties = p_sorties
	scramble_range = p_range
	rearm_time = p_rearm


## Advance by dt with the ship `ship_distance` metres off (horizontally) and `airborne` of this
## base's fighters still flying. Returns how many fighters take off now (0 or a squadron).
func step(dt: float, ship_distance: float, airborne: int) -> int:
	if knocked_out or launched >= sorties:
		return 0
	if airborne > 0:
		_rearm = rearm_time
		return 0
	_rearm = maxf(_rearm - dt, 0.0)
	if ship_distance > scramble_range or (launched > 0 and _rearm > 0.0):
		return 0
	launched += 1
	_rearm = rearm_time
	return squadron


## True while the base can still send fighters.
func active() -> bool:
	return not knocked_out and launched < sorties
