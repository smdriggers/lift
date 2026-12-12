class_name ShipMotion
extends RefCounted

## Integrates the ship's pose in WORLD space from its control inputs.
## Pure logic: no Node dependencies (IMPLEMENTATION.md §3.2).
## Conventions: forward = -Z, up = +Y. yaw 0 faces -Z; positive yaw turns to port (left).
## Vertical motion has two parts: flying along the pitched nose (dynamic lift from the
## elevator), and a buoyant climb/sink driven by `vertical_force` from BuoyancySim.

var data: ShipData
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var speed: float = 0.0

## -1 (full astern) .. 1 (full ahead).
var throttle: float = 0.0
## -1 (hard to port) .. 1 (hard to starboard).
var rudder: float = 0.0
## Engine thrust split across the ship, -1 .. 1: positive when the starboard engines push
## harder than the port ones, which swings the nose to port (positive yaw).
var differential: float = 0.0
## Current turn rate from the differential, rad/s. Builds up over a few seconds.
var differential_yaw_rate: float = 0.0
## -1 (nose down) .. 1 (nose up).
var elevator: float = 0.0
## Net static lift, N (positive = up). Set each tick from BuoyancySim.
var vertical_force: float = 0.0
## Ship mass, kg. Set each tick from BuoyancySim.
var mass: float = 52000.0
## Buoyant climb rate, m/s (world up).
var vertical_speed: float = 0.0
## Static trim from BuoyancySim, radians, nose up positive. Added to what the elevator asks for.
var trim_pitch: float = 0.0
## The air's velocity over the ground, m/s (WindSim). The ship flies through the air, so the
## wind carries her: her ground velocity is her air velocity plus this (DESIGN.md §6.6).
var wind: Vector3 = Vector3.ZERO


func _init(p_data: ShipData = null) -> void:
	data = p_data if p_data != null else ShipData.new()


func step(dt: float) -> void:
	var t := clampf(throttle, -1.0, 1.0)
	var target_speed := t * data.max_speed
	if t < 0.0:
		target_speed *= data.reverse_speed_fraction
	speed += (target_speed - speed) * (1.0 - exp(-data.speed_response * dt))

	var speed_fraction := clampf(absf(speed) / data.max_speed, 0.0, 1.0)
	var steerage := lerpf(data.min_steerage_fraction, 1.0, speed_fraction)
	var direction := -1.0 if speed < 0.0 else 1.0
	yaw -= clampf(rudder, -1.0, 1.0) * deg_to_rad(data.max_yaw_rate_deg) * steerage * direction * dt
	var target_rate := clampf(differential, -1.0, 1.0) * deg_to_rad(data.max_differential_yaw_rate_deg)
	differential_yaw_rate += (target_rate - differential_yaw_rate) * (1.0 - exp(-data.differential_yaw_response * dt))
	yaw += differential_yaw_rate * dt

	var target_pitch := clampf(elevator, -1.0, 1.0) * deg_to_rad(data.max_pitch_deg) + trim_pitch
	pitch += (target_pitch - pitch) * (1.0 - exp(-data.pitch_response * dt))

	var drag := data.vertical_drag * vertical_speed * absf(vertical_speed)
	vertical_speed += (vertical_force - drag) / (mass + data.added_mass) * dt

	position += get_velocity() * dt


func get_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


func get_forward() -> Vector3:
	return get_basis() * Vector3.FORWARD


## Velocity over the ground (world space): through the air, plus the wind.
func get_velocity() -> Vector3:
	return get_air_velocity() + wind


## Velocity through the air.
func get_air_velocity() -> Vector3:
	return get_forward() * speed + Vector3.UP * vertical_speed


func get_transform() -> Transform3D:
	return Transform3D(get_basis(), position)
