class_name HelmsmanSim
extends RefCounted

## AI helmsman and elevator man (DESIGN.md §4.4): hold an ordered compass heading with the
## rudder, or an ordered altitude with the elevator, turning the wheel no faster than a player
## can (WheelStation.TURN_RATE). Pure logic.


## Shortest signed turn from `heading` to `target`, degrees (+ = to starboard).
static func heading_error(target_deg: float, heading_deg: float) -> float:
	return wrapf(target_deg - heading_deg, -180.0, 180.0)


## Wheel position to steer for: proportional on the error, damped by the turn rate (deg/s,
## + = turning to starboard). + rudder = starboard.
static func rudder_for(error_deg: float, turn_rate_deg_s: float, data: CrewData) -> float:
	return clampf(error_deg * data.helm_gain - turn_rate_deg_s * data.helm_damping, -1.0, 1.0)


## Elevator position for an altitude error (m, + = below the ordered height) and climb rate
## (m/s). + elevator = nose up.
static func elevator_for(error_m: float, climb_m_s: float, data: CrewData) -> float:
	return clampf(error_m * data.elevator_gain - climb_m_s * data.elevator_damping, -1.0, 1.0)


## Moves a wheel from `current` toward `wanted` at `rate` (full lock per second).
static func turn_wheel(current: float, wanted: float, rate: float, dt: float) -> float:
	return move_toward(current, wanted, rate * dt)
