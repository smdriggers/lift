class_name EngineSim
extends RefCounted

## Engine gondolas and the telegraph loop (DESIGN.md §6.1, IMPLEMENTATION.md §4.5). Pure logic.
## The bridge sets an ORDER per gondola. A crewed gondola ACKNOWLEDGES it after a reaction
## delay and moves its throttle toward the acknowledged setting. An uncrewed gondola ignores
## new orders and holds its last throttle.

const SETTING_NAMES := ["ASTERN", "STOP", "SLOW", "HALF", "FULL", "FLANK"]
const SETTING_THROTTLE := [-1.0, 0.0, 0.3, 0.55, 0.8, 1.0]
const DEFAULT_ORDER := 3

var ack_delay: float = 2.0
var throttle_rate: float = 0.25
var orders: PackedInt32Array = PackedInt32Array()
var acks: PackedInt32Array = PackedInt32Array()
var throttles: PackedFloat32Array = PackedFloat32Array()
var crewed: Array[bool] = []
var _timers: PackedFloat32Array = PackedFloat32Array()


func _init(count: int = 4) -> void:
	for i: int in count:
		orders.append(DEFAULT_ORDER)
		acks.append(DEFAULT_ORDER)
		throttles.append(0.0)
		crewed.append(true)
		_timers.append(0.0)


func count() -> int:
	return orders.size()


func set_order(i: int, order: int) -> void:
	orders[i] = clampi(order, 0, SETTING_NAMES.size() - 1)


func step(dt: float) -> void:
	for i: int in count():
		if not crewed[i]:
			_timers[i] = 0.0
			continue
		if acks[i] != orders[i]:
			_timers[i] += dt
			if _timers[i] >= ack_delay:
				acks[i] = orders[i]
				_timers[i] = 0.0
		else:
			_timers[i] = 0.0
		var target: float = SETTING_THROTTLE[acks[i]]
		throttles[i] = move_toward(throttles[i], target, throttle_rate * dt)


## Combined throttle for ShipMotion: the mean of all gondolas.
func total_throttle() -> float:
	var sum := 0.0
	for t: float in throttles:
		sum += t
	return sum / float(maxi(count(), 1))


static func setting_name(order: int) -> String:
	return SETTING_NAMES[clampi(order, 0, SETTING_NAMES.size() - 1)]
