class_name BombBaySim
extends RefCounted

## The bomb bay's racks and clamshell doors (DESIGN.md §7.5). Pure logic: no Node dependencies.
##
## Slots are numbered rack by rack: slot = rack * 6 + row * 2 + col. Racks 0 and 1 stand on the
## port side (forward, aft), racks 2 and 3 on the starboard side. Row 0 is the bottom row.
## Bombs leave bottom row first, alternating port and starboard, so the upper bombs fall
## through empty stations. Bombs only release with the doors fully open; closing them cancels
## the rest of a stick.

const ROWS := 3
const COLS := 2

var data: BombData
## 1 where a bomb hangs.
var loaded: PackedByteArray = PackedByteArray()
## Release order, bottom row first.
var order: PackedInt32Array = PackedInt32Array()
var doors_wanted: bool = false
## 0 = shut, 1 = fully open.
var door: float = 0.0
## Bombs still to drop in the current stick.
var queued: int = 0
var _cooldown: float = 0.0


func _init(p_data: BombData = null) -> void:
	data = p_data if p_data != null else BombData.new()
	for s: int in data.capacity():
		loaded.append(1)
	for row: int in ROWS:
		for col: int in COLS:
			for rack: int in [0, 2, 1, 3]:
				if rack < data.racks:
					order.append(slot(rack, row, col))


static func slot(rack: int, row: int, col: int) -> int:
	return rack * ROWS * COLS + row * COLS + col


static func rack_of(s: int) -> int:
	return s / (ROWS * COLS)


static func row_of(s: int) -> int:
	return (s % (ROWS * COLS)) / COLS


static func col_of(s: int) -> int:
	return s % COLS


## -1 for a port rack, +1 for starboard.
static func side_of(s: int) -> float:
	return -1.0 if rack_of(s) < 2 else 1.0


func count_loaded() -> int:
	var n := 0
	for b: int in loaded:
		n += b
	return n


func doors_open() -> bool:
	return door >= 1.0 - 1e-4


func set_doors(open: bool) -> void:
	doors_wanted = open


## Ask for n bombs (1 = single, more = a stick). Refused with the doors not fully open.
## Returns how many are now waiting to drop.
func release(n: int) -> int:
	if not doors_open() or n <= 0:
		return queued
	queued = mini(queued + n, count_loaded())
	return queued


## The next bomb to leave, or -1 when the racks are empty.
func next_slot() -> int:
	for s: int in order:
		if loaded[s] != 0:
			return s
	return -1


## Advance by dt. Returns the slots released this step.
func step(dt: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	door = move_toward(door, 1.0 if doors_wanted else 0.0, dt / maxf(data.door_time, 0.01))
	if not doors_open():
		queued = 0
	_cooldown = maxf(_cooldown - dt, 0.0)
	if queued > 0 and _cooldown <= 0.0:
		var s := next_slot()
		if s < 0:
			queued = 0
		else:
			loaded[s] = 0
			out.append(s)
			queued -= 1
			_cooldown = data.stick_interval
	return out
