class_name ShipController
extends Node

## Owns the ship's pose in the world. The host steps ShipMotion and EngineSim from the bridge
## stations and replicates the result; clients smooth toward it. Everyone reads display_pose
## (IMPLEMENTATION.md §3.1).
##
## Control sources (host):
## - Rudder: the helm wheel. Elevator: the elevator wheel.
## - Throttle: the telegraphs set orders; EngineSim gondolas acknowledge and spool.
## - Debug autopilot (P, host): steers in a gentle circle while nobody holds the helm.
##   Taking the helm switches it off.

const START_POSITION := Vector3(0.0, 600.0, 0.0)
const CLIENT_SMOOTHING := 12.0
## Gondola sides, matching ShipGreybox.ENGINE_GONDOLAS order.
const GONDOLA_SIDES := [-1, 1, -1, 1]

@export var data: ShipData

var motion: ShipMotion
var engines: EngineSim
var autopilot: bool = true
## The ship's world pose for this frame, on every peer.
var display_pose: Transform3D = Transform3D.IDENTITY

var helm: WheelStation
var elevator_wheel: WheelStation
var telegraphs: Dictionary = {} # side (int) -> TelegraphStation

# Replicated host -> clients.
var net_position: Vector3 = START_POSITION
var net_rotation: Quaternion = Quaternion.IDENTITY
var net_velocity: Vector3 = Vector3.ZERO
var net_throttle: float = 0.0
var net_rudder: float = 0.0
var net_elevator: float = 0.0
var net_autopilot: bool = true
var net_engine_acks: PackedInt32Array = PackedInt32Array([3, 3, 3, 3])

var _time: float = 0.0


func _ready() -> void:
	if data == null:
		data = ShipData.new()
	motion = ShipMotion.new(data)
	motion.position = START_POSITION
	engines = EngineSim.new(GONDOLA_SIDES.size())
	display_pose = motion.get_transform()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_position", "net_rotation", "net_velocity", "net_throttle", "net_rudder", "net_elevator", "net_autopilot", "net_engine_acks"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func bind_stations(p_helm: WheelStation, p_elevator: WheelStation, port: TelegraphStation, starboard: TelegraphStation) -> void:
	helm = p_helm
	elevator_wheel = p_elevator
	telegraphs = {-1: port, 1: starboard}


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_time += delta
	if Input.is_action_just_pressed("ship_autopilot"):
		autopilot = not autopilot
	if helm != null and helm.occupant != 0:
		autopilot = false

	for i: int in engines.count():
		var t := telegraphs.get(GONDOLA_SIDES[i]) as TelegraphStation
		if t != null:
			engines.set_order(i, t.order)
	engines.step(delta)
	motion.throttle = engines.total_throttle()

	if autopilot:
		motion.rudder = 0.6
	elif helm != null:
		motion.rudder = helm.value
	if autopilot and (elevator_wheel == null or elevator_wheel.occupant == 0):
		motion.elevator = 0.5 * sin(_time * 0.04)
	elif elevator_wheel != null:
		motion.elevator = elevator_wheel.value

	motion.step(delta)
	net_position = motion.position
	net_rotation = motion.get_basis().get_rotation_quaternion()
	net_velocity = motion.get_velocity()
	net_throttle = motion.throttle
	net_rudder = motion.rudder
	net_elevator = motion.elevator
	net_autopilot = autopilot
	net_engine_acks = engines.acks.duplicate()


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


## The order the gondolas on `side` have acknowledged (the fore gondola on that side).
func acknowledged_order(side: int) -> int:
	for i: int in GONDOLA_SIDES.size():
		if GONDOLA_SIDES[i] == side and i < net_engine_acks.size():
			return net_engine_acks[i]
	return EngineSim.DEFAULT_ORDER


func speed() -> float:
	return net_velocity.length()


## Compass heading in degrees, 0 = world -Z ("north"), increasing to starboard.
func heading_deg() -> float:
	return fposmod(-rad_to_deg(display_pose.basis.get_euler().y), 360.0)


func altitude() -> float:
	return display_pose.origin.y
