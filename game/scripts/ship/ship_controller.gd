class_name ShipController
extends Node

## Owns the ship's pose in the world. The host steps ShipMotion and EngineSim from the bridge
## stations and replicates the result; clients smooth toward it. Everyone reads display_pose
## (IMPLEMENTATION.md §3.1).
##
## Control sources (host):
## - Rudder: the helm wheel. Elevator: the elevator wheel.
## - Throttle: the telegraphs set orders; EngineSim gondolas acknowledge and spool.
## - Buoyancy: BuoyancySim gives net static lift; the gas valves and ballast panel change it.
## - Debug autopilot (P, host): steers in a gentle circle while nobody holds the helm.
##   Taking the helm switches it off.

const DEFAULT_START_ALTITUDE := 600.0
const CLIENT_SMOOTHING := 12.0
## Gondola sides, matching ShipGreybox.ENGINE_GONDOLAS order.
const GONDOLA_SIDES := [-1, 1, -1, 1]

@export var data: ShipData
@export var buoyancy_data: BuoyancyData
@export var fog_data: FogFloorData
@export var bomb_data: BombData
## Altitude the ship starts (and is weighed off) at, m.
@export var start_altitude: float = DEFAULT_START_ALTITUDE
## Compass heading at the start, degrees (0 = world -Z).
@export var start_heading_deg: float = 0.0
## Where on the map it starts (world x, z): the level's ShipStart marker.
@export var start_xz: Vector2 = Vector2.ZERO
## Ship-space points at the bottom of the ship, checked against the fog floor.
var lowest_points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])

var motion: ShipMotion
var engines: EngineSim
## Rudder and elevator damage (host): scales the helm and elevator wheel. Set by Game.
var surfaces: ControlSurfaceSim
## Host only: the authoritative buoyancy state.
var buoyancy: BuoyancySim
## Host only: the fog-floor countdown.
var fog: FogFloorSim
## Host only: the level's wind (its Wind node), or none. Set by Game before _ready.
var wind: WindSim
## Host only: how stormy it is, 0-1 (Game keeps it up to date). It strengthens the wind.
var storm: float = 0.0
var autopilot: bool = true
## The ship's world pose for this frame, on every peer.
var display_pose: Transform3D = Transform3D.IDENTITY

var helm: WheelStation
var elevator_wheel: WheelStation
var telegraphs: Dictionary = {} # side (int) -> TelegraphStation
var gas_valves: GasValveStation
## Engine stations, one per gondola (same order as GONDOLA_SIDES).
var engine_stations: Array[EngineStation] = []

# Replicated host -> clients.
var net_position: Vector3 = Vector3(0.0, DEFAULT_START_ALTITUDE, 0.0)
var net_rotation: Quaternion = Quaternion.IDENTITY
var net_velocity: Vector3 = Vector3.ZERO
## The wind (the air's velocity over the ground, m/s). net_velocity includes it.
var net_wind: Vector3 = Vector3.ZERO
var net_throttle: float = 0.0
var net_rudder: float = 0.0
var net_elevator: float = 0.0
var net_autopilot: bool = true
var net_engine_acks: PackedInt32Array = PackedInt32Array([3, 3, 3, 3])
var net_engine_throttles: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
# Buoyancy readouts (gauges and HUD).
var net_lift_kg: float = 0.0
var net_mass_kg: float = 0.0
var net_pressure_height: float = 0.0
var net_gas_fraction: float = 1.0
var net_leak_kg_s: float = 0.0
var net_auto_venting: bool = false
var net_ballast: PackedFloat32Array = PackedFloat32Array()
## 1 for each ballast bag whose release valve is open (draining).
var net_ballast_open: PackedByteArray = PackedByteArray()
## The ballast bag being refilled from the exhaust condensers, or -1.
var net_fill_bag: int = -1
var net_open_holes: int = 0
## Static trim, degrees, nose up positive.
var net_trim_deg: float = 0.0
# Fog floor.
var net_fog_time_left: float = 60.0
var net_in_fog: bool = false
var net_ship_lost: bool = false
var net_fog_clearance: float = 0.0

var _time: float = 0.0
var _initial_gas: float = 1.0


func _ready() -> void:
	if data == null:
		data = ShipData.new()
	motion = ShipMotion.new(data)
	motion.position = Vector3(start_xz.x, start_altitude, start_xz.y)
	motion.yaw = -deg_to_rad(start_heading_deg)
	net_position = motion.position
	engines = EngineSim.new(GONDOLA_SIDES.size())
	if buoyancy_data == null:
		buoyancy_data = BuoyancyData.new()
	var cell_z := PackedFloat32Array()
	for i: int in ShipDims.GAS_CELL_COUNT:
		cell_z.append(ShipDims.gas_cell_z(i))
	buoyancy = BuoyancySim.new(ShipDims.gas_cell_volumes(), buoyancy_data, cell_z)
	# The racks are full at weigh-off (DESIGN.md §7.5).
	if bomb_data == null:
		bomb_data = BombData.new()
	buoyancy.ordnance_mass = bomb_data.load_mass()
	buoyancy.ordnance_z = BombBay.BAY_Z
	buoyancy.weigh_off(start_altitude)
	if fog_data == null:
		fog_data = FogFloorData.new()
	fog = FogFloorSim.new(fog_data)
	net_fog_time_left = fog.time_left
	_initial_gas = buoyancy.total_gas()
	net_ballast = buoyancy.ballast.duplicate()
	net_ballast_open = buoyancy.ballast_released.duplicate()
	display_pose = motion.get_transform()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_position", "net_rotation", "net_velocity", "net_wind", "net_throttle", "net_rudder", "net_elevator", "net_autopilot", "net_engine_acks", "net_engine_throttles",
			"net_lift_kg", "net_mass_kg", "net_pressure_height", "net_gas_fraction", "net_leak_kg_s", "net_auto_venting", "net_ballast", "net_ballast_open", "net_fill_bag", "net_open_holes", "net_trim_deg",
			"net_fog_time_left", "net_in_fog", "net_ship_lost", "net_fog_clearance"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func bind_stations(p_helm: WheelStation, p_elevator: WheelStation, port: TelegraphStation, starboard: TelegraphStation, p_gas_valves: GasValveStation) -> void:
	helm = p_helm
	elevator_wheel = p_elevator
	telegraphs = {-1: port, 1: starboard}
	gas_valves = p_gas_valves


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
		var es: EngineStation = engine_stations[i] if i < engine_stations.size() else null
		# A player works the reply handle; AI crew answer after a short delay (as the M3
		# stand-ins did); someone elsewhere in the gondola keeps the engines running to the
		# setting already answered; an empty gondola holds its throttle (DESIGN.md §4.4, §6.1).
		if es != null and es.occupant > 0:
			engines.set_crew(i, EngineSim.CREW_MANUAL)
		elif es != null and es.occupant < 0:
			engines.set_crew(i, EngineSim.CREW_STANDIN)
		elif _game() != null and _game().anyone_in_gondola(i):
			engines.set_crew(i, EngineSim.CREW_PRESENT)
		else:
			engines.set_crew(i, EngineSim.CREW_NONE)
	engines.step(delta)
	motion.throttle = engines.total_throttle()
	motion.differential = engines.differential(GONDOLA_SIDES)

	if autopilot:
		motion.rudder = 0.6
	elif helm != null:
		motion.rudder = helm.value
	if autopilot and (elevator_wheel == null or elevator_wheel.occupant == 0):
		motion.elevator = 0.5 * sin(_time * 0.04)
	elif elevator_wheel != null:
		motion.elevator = elevator_wheel.value
	if surfaces != null:
		motion.rudder *= surfaces.authority(ControlSurfaceSim.RUDDER)
		motion.elevator *= surfaces.authority(ControlSurfaceSim.ELEVATOR)

	buoyancy.vent_open = gas_valves.value if gas_valves != null else 0.0
	buoyancy.step(delta, motion.position.y, _mean_abs_throttle())
	motion.vertical_force = buoyancy.net_force()
	motion.trim_pitch = deg_to_rad(buoyancy.trim_deg())
	motion.mass = buoyancy.total_mass()

	if wind != null:
		motion.wind = wind.velocity_at(_time, storm)
	motion.step(delta)
	_step_fog(delta)
	_publish_buoyancy()
	net_position = motion.position
	net_rotation = motion.get_basis().get_rotation_quaternion()
	net_velocity = motion.get_velocity()
	net_wind = motion.wind
	net_throttle = motion.throttle
	net_rudder = motion.rudder
	net_elevator = motion.elevator
	net_autopilot = autopilot
	net_engine_acks = engines.acks.duplicate()
	var thr := engines.throttles.duplicate()
	for i: int in thr.size():
		thr[i] *= engines.power[i]
	net_engine_throttles = thr


var _game_node: Game = null


func _game() -> Game:
	if _game_node == null and is_inside_tree():
		_game_node = get_tree().get_first_node_in_group("game") as Game
	return _game_node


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


## The order the bridge telegraph is showing for gondola i.
func ordered_setting(i: int) -> int:
	var t := telegraphs.get(GONDOLA_SIDES[i]) as TelegraphStation
	return t.order if t != null else EngineSim.DEFAULT_ORDER


## The setting gondola i has acknowledged (its reply handle).
func reply_setting(i: int) -> int:
	return net_engine_acks[i] if i < net_engine_acks.size() else EngineSim.DEFAULT_ORDER


func engine_throttle(i: int) -> float:
	return net_engine_throttles[i] if i < net_engine_throttles.size() else 0.0


## Host: the crew at gondola i moved its reply handle.
func set_engine_reply(i: int, reply: int) -> void:
	if is_multiplayer_authority():
		engines.set_crew(i, EngineSim.CREW_MANUAL)
		engines.set_reply(i, reply)
		net_engine_acks = engines.acks.duplicate()


func _mean_abs_throttle() -> float:
	var t := 0.0
	for th: float in engines.throttles:
		t += absf(th)
	return t / maxf(float(engines.count()), 1.0)


func _step_fog(delta: float) -> void:
	var pose := motion.get_transform()
	var lowest := INF
	for p: Vector3 in lowest_points:
		lowest = minf(lowest, (pose * p).y)
	fog.step(delta, lowest, TestWorld.FOG_FLOOR_Y)
	net_fog_clearance = lowest - TestWorld.FOG_FLOOR_Y
	net_fog_time_left = fog.time_left
	net_in_fog = fog.in_fog
	net_ship_lost = fog.lost


func _publish_buoyancy() -> void:
	net_lift_kg = buoyancy.net_lift_kg()
	net_mass_kg = buoyancy.total_mass()
	net_pressure_height = buoyancy.pressure_height()
	net_gas_fraction = buoyancy.total_gas() / _initial_gas
	net_leak_kg_s = buoyancy.leak_rate(motion.position.y) * buoyancy.data.lift_per_std_m3
	net_auto_venting = buoyancy.auto_venting
	if net_ballast != buoyancy.ballast:
		net_ballast = buoyancy.ballast.duplicate()
	if net_ballast_open != buoyancy.ballast_released:
		net_ballast_open = buoyancy.ballast_released.duplicate()
	net_fill_bag = buoyancy.fill_bag
	net_open_holes = buoyancy.open_hole_count()
	net_trim_deg = buoyancy.trim_deg()


## Host: a bomb has dropped from the racks.
func drop_ordnance(kg: float) -> void:
	if is_multiplayer_authority():
		buoyancy.drop_ordnance(kg)


## Host: start draining ballast bag `bag`.
func release_ballast(bag: int) -> void:
	if is_multiplayer_authority():
		buoyancy.release_ballast(bag)
		net_ballast_open = buoyancy.ballast_released.duplicate()


## Host: shut ballast bag `bag`'s valve, keeping what's left in it.
func stop_ballast(bag: int) -> void:
	if is_multiplayer_authority():
		buoyancy.stop_ballast(bag)
		net_ballast_open = buoyancy.ballast_released.duplicate()


## Whether ballast bag `bag` is draining (any peer).
func ballast_draining(bag: int) -> bool:
	return bag >= 0 and bag < net_ballast_open.size() and net_ballast_open[bag] != 0


## Host: send the exhaust condensers' water to ballast bag `bag` (the same bag again stops it).
func fill_ballast(bag: int) -> void:
	if is_multiplayer_authority():
		buoyancy.fill_ballast(bag)
		net_fill_bag = buoyancy.fill_bag


## One-line buoyancy summary for the HUD.
func buoyancy_text() -> String:
	var ballast := 0.0
	for b: float in net_ballast:
		ballast += b
	var t := "alt %d m   climb %+.1f m/s   static lift %+d kg   gas %d%%   ballast %d kg   pressure height %d m" % [
		int(altitude()), climb_rate(), int(net_lift_kg), int(net_gas_fraction * 100.0), int(ballast), int(net_pressure_height)]
	if absf(net_trim_deg) >= 0.5:
		t += "   trim %.1f° %s" % [absf(net_trim_deg), "nose up" if net_trim_deg > 0.0 else "nose down"]
	if net_fill_bag >= 0:
		t += "   refilling bag %d" % (net_fill_bag + 1)
	if net_auto_venting:
		t += "   AUTO-VENTING"
	if net_open_holes > 0:
		t += "   %d holes leaking %.1f kg/s" % [net_open_holes, net_leak_kg_s]
	if net_in_fog:
		t += "   IN THE FOG"
	elif net_fog_clearance < 150.0:
		t += "   fog %d m below" % int(net_fog_clearance)
	return t


## Climb rate, m/s.
func climb_rate() -> float:
	return net_velocity.y


## The order the gondolas on `side` have acknowledged (the fore gondola on that side).
func acknowledged_order(side: int) -> int:
	for i: int in GONDOLA_SIDES.size():
		if GONDOLA_SIDES[i] == side and i < net_engine_acks.size():
			return net_engine_acks[i]
	return EngineSim.DEFAULT_ORDER


## Airspeed, m/s: through the air, as the bridge's airspeed dial reads it.
func speed() -> float:
	return (net_velocity - net_wind).length()


## Speed over the ground, m/s (horizontal): what the track on the chart shows.
func ground_speed() -> float:
	return Vector2(net_velocity.x, net_velocity.z).length()


## Course made good over the ground, degrees (0 north, clockwise).
func ground_track_deg() -> float:
	return WindSim.bearing_of(net_velocity)


## Compass heading in degrees, 0 = world -Z ("north"), increasing to starboard.
func heading_deg() -> float:
	return fposmod(-rad_to_deg(display_pose.basis.get_euler().y), 360.0)


func altitude() -> float:
	return display_pose.origin.y
