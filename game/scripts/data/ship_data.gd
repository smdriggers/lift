class_name ShipData
extends Resource

## Tunables for ship flight (DESIGN.md §6.1). Starting values; balance in the inspector.

## Top speed at full throttle on all engines, m/s (Shenandoah normal speed, about 60 mph).
@export var max_speed: float = 27.0
## Astern speed as a fraction of max_speed.
@export var reverse_speed_fraction: float = 0.25
## How quickly speed approaches the throttle target, 1/s. Low = heavy ship.
@export var speed_response: float = 0.05
## Turn rate at full rudder and full speed, degrees per second.
@export var max_yaw_rate_deg: float = 1.5
## Turn rate with the engines fully split (one side flank, the other astern), degrees per
## second. Works at any speed, including stopped: the ship pivots on her engines.
@export var max_differential_yaw_rate_deg: float = 3.0
## How quickly the differential turn builds up and dies away, 1/s.
@export var differential_yaw_response: float = 0.5
## Rudder authority left at zero airspeed, as a fraction of full authority.
@export var min_steerage_fraction: float = 0.15
## Nose-up / nose-down pitch at full elevator, degrees.
@export var max_pitch_deg: float = 6.0
## How quickly pitch follows the elevator, 1/s.
@export var pitch_response: float = 0.3

@export_group("Vertical motion (buoyancy)")
## Quadratic drag against climbing and sinking, N per (m/s)². High = slow, heavy height changes.
@export var vertical_drag: float = 1100.0
## Air the hull drags along when it moves up or down, kg (added mass).
@export var added_mass: float = 40000.0
