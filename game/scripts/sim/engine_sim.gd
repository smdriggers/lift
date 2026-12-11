class_name EngineSim
extends RefCounted

## Engine gondolas and the telegraph loop (DESIGN.md §6.1, IMPLEMENTATION.md §4.5). Pure logic.
## The bridge sets an ORDER per gondola. A crewed gondola ACKNOWLEDGES it after a reaction
## delay and moves its throttle toward the acknowledged setting. An uncrewed gondola ignores
## new orders and holds its last throttle.
##
## Crew per gondola:
## - CREW_STANDIN: acknowledges by itself after ack_delay (stand-in for AI crew until M4).
## - CREW_MANUAL: a player at the gondola's engine station sets the reply with set_reply().
## - CREW_PRESENT: someone is in the gondola but not at the reply handle (an AI gondola crew
##   member at the gun, say). New orders wait for them; the engines keep running up to the
##   setting already acknowledged.
## - CREW_NONE: nobody there. The gondola holds its last throttle (DESIGN.md §6.1 [Decided]).

const SETTING_NAMES := ["ASTERN", "STOP", "SLOW", "HALF", "FULL", "FLANK"]
const SETTING_THROTTLE := [-1.0, 0.0, 0.3, 0.55, 0.8, 1.0]
const DEFAULT_ORDER := 3
const CREW_NONE := 0
const CREW_STANDIN := 1
const CREW_MANUAL := 2
const CREW_PRESENT := 3

var ack_delay: float = 2.0
var throttle_rate: float = 0.25
var orders: PackedInt32Array = PackedInt32Array()
var acks: PackedInt32Array = PackedInt32Array()
var throttles: PackedFloat32Array = PackedFloat32Array()
var crew: PackedInt32Array = PackedInt32Array()
## Fraction of full power each gondola's engines can give (from EngineDamageSim).
var power: PackedFloat32Array = PackedFloat32Array()
var _timers: PackedFloat32Array = PackedFloat32Array()


func _init(count: int = 4) -> void:
	for i: int in count:
		orders.append(DEFAULT_ORDER)
		acks.append(DEFAULT_ORDER)
		throttles.append(0.0)
		crew.append(CREW_STANDIN)
		power.append(1.0)
		_timers.append(0.0)


func count() -> int:
	return orders.size()


func set_order(i: int, order: int) -> void:
	orders[i] = clampi(order, 0, SETTING_NAMES.size() - 1)


func set_crew(i: int, mode: int) -> void:
	crew[i] = mode


## A crew member at gondola i moved the reply handle to `reply`.
func set_reply(i: int, reply: int) -> void:
	if crew[i] == CREW_MANUAL:
		acks[i] = clampi(reply, 0, SETTING_NAMES.size() - 1)


func step(dt: float) -> void:
	for i: int in count():
		if crew[i] == CREW_NONE:
			_timers[i] = 0.0
			continue
		if crew[i] == CREW_MANUAL or crew[i] == CREW_PRESENT:
			_timers[i] = 0.0
		elif acks[i] != orders[i]:
			_timers[i] += dt
			if _timers[i] >= ack_delay:
				acks[i] = orders[i]
				_timers[i] = 0.0
		else:
			_timers[i] = 0.0
		var target: float = SETTING_THROTTLE[acks[i]]
		throttles[i] = move_toward(throttles[i], target, throttle_rate * dt)


## Combined thrust for ShipMotion: the mean of all gondolas' throttle times their power.
func total_throttle() -> float:
	var sum := 0.0
	for i: int in count():
		sum += throttles[i] * power[i]
	return sum / float(maxi(count(), 1))


## Thrust split across the ship, -1 .. 1. sides[i] is -1 for a port gondola, 1 for starboard.
## Positive when starboard pushes harder than port.
func differential(sides: Array) -> float:
	var sum := 0.0
	for i: int in count():
		sum += throttles[i] * power[i] * float(sides[i])
	return sum / float(maxi(count(), 1))


static func setting_name(order: int) -> String:
	return SETTING_NAMES[clampi(order, 0, SETTING_NAMES.size() - 1)]
