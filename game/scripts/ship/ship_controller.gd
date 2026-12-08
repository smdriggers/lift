class_name ShipController
extends Node

## Owns the ship's pose in the world. The host steps ShipMotion and replicates the result;
## clients smooth toward it. Everyone reads display_pose (IMPLEMENTATION.md §3.1).
##
## M0 has no helm station yet: the host flies the ship with debug keys or the autopilot.

const START_POSITION := Vector3(0.0, 600.0, 0.0)
const THROTTLE_RATE := 0.35   # throttle change per second while a key is held
const CLIENT_SMOOTHING := 12.0

@export var data: ShipData

var motion: ShipMotion
var autopilot: bool = true
## The ship's world pose for this frame, on every peer.
var display_pose: Transform3D = Transform3D.IDENTITY

# Replicated host -> clients.
var net_position: Vector3 = START_POSITION
var net_rotation: Quaternion = Quaternion.IDENTITY
var net_velocity: Vector3 = Vector3.ZERO
var net_throttle: float = 0.0
var net_rudder: float = 0.0
var net_autopilot: bool = true

var _time: float = 0.0


func _ready() -> void:
	if data == null:
		data = ShipData.new()
	motion = ShipMotion.new(data)
	motion.position = START_POSITION
	display_pose = motion.get_transform()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_position", "net_rotation", "net_velocity", "net_throttle", "net_rudder", "net_autopilot"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_time += delta
	if Input.is_action_just_pressed("ship_autopilot"):
		autopilot = not autopilot
	if autopilot:
		motion.throttle = move_toward(motion.throttle, 0.6, THROTTLE_RATE * delta)
		motion.rudder = 0.6
		motion.elevator = 0.5 * sin(_time * 0.04)
	else:
		var t := Input.get_axis("ship_throttle_down", "ship_throttle_up")
		motion.throttle = clampf(motion.throttle + t * THROTTLE_RATE * delta, -1.0, 1.0)
		motion.rudder = Input.get_axis("ship_rudder_left", "ship_rudder_right")
		motion.elevator = Input.get_axis("ship_elevator_down", "ship_elevator_up")
	motion.step(delta)
	net_position = motion.position
	net_rotation = motion.get_basis().get_rotation_quaternion()
	net_velocity = motion.get_velocity()
	net_throttle = motion.throttle
	net_rudder = motion.rudder
	net_autopilot = autopilot


func _process(delta: float) -> void:
	if is_multiplayer_authority():
		# Extrapolate between physics ticks so the world moves smoothly at any frame rate.
		var lead := Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
		display_pose = Transform3D(motion.get_basis(), motion.position + motion.get_velocity() * lead)
	else:
		var k := 1.0 - exp(-CLIENT_SMOOTHING * delta)
		# Aim ahead by v/k so the exponential follower has no steady-state lag.
		var target := net_position + net_velocity / CLIENT_SMOOTHING
		var rot := display_pose.basis.get_rotation_quaternion().slerp(net_rotation, k)
		display_pose = Transform3D(Basis(rot), display_pose.origin.lerp(target, k))


func speed() -> float:
	return net_velocity.length()


## Compass heading in degrees, 0 = world -Z ("north"), increasing to starboard.
func heading_deg() -> float:
	return fposmod(-rad_to_deg(display_pose.basis.get_euler().y), 360.0)


func altitude() -> float:
	return display_pose.origin.y
