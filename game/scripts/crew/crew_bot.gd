class_name CrewBot
extends Node3D

## An AI crew member (DESIGN.md §8, IMPLEMENTATION.md §4.6). Lives under Game/Crew in ship
## space, like players. The host runs it: it paths along the ship's nav graph (ShipNavGraph)
## with a CrewWalker and takes stations as occupant -bot_id (players use their positive peer
## id). Clients only smooth toward the replicated pose.

const CLIENT_SMOOTHING := 14.0
const NAMES := ["Hale", "Okafor", "Brandt", "Moreau", "Kowalski", "Ishida", "Reyes", "Lindqvist",
	"Abara", "Fenwick", "Dvorak", "Castell"]

var bot_id: int = 0
var game: Game
var data: CrewData
var crew_name: String = ""

# Replicated host -> clients.
var net_position: Vector3 = Vector3.ZERO
var net_yaw: float = 0.0
var net_climbing: bool = false
## What the bot is doing, for the HUD and the bridge's crew panel.
var net_task: String = "idle"

## Host: the station it's heading to (or holding).
var target_station: Station = null
var walker: CrewWalker
var _body: MeshInstance3D


## Called by the spawner on every peer before the node enters the tree.
func setup(p_game: Game, id: int, pos: Vector3) -> void:
	game = p_game
	bot_id = id
	name = "Bot_%d" % id
	crew_name = NAMES[(id - 1) % NAMES.size()]
	data = CrewData.new()
	position = pos
	net_position = pos
	walker = CrewWalker.new(data)
	walker.position = pos
	_build_visual()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_position", "net_yaw"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop: String in ["net_climbing", "net_task"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _build_visual() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	_body = MeshInstance3D.new()
	_body.mesh = capsule
	_body.position = Vector3(0.0, 0.875, 0.0)
	# Crew overalls: khaki, so bots read differently from players' colours.
	_body.material_override = GreyboxBuilder.make_material(Color(0.52, 0.47, 0.33), 0.0, 0.8)
	add_child(_body)
	var dark := GreyboxBuilder.make_material(Color(0.2, 0.22, 0.25), 0.0, 0.7)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.24
	cm.height = 0.12
	cap.mesh = cm
	cap.position = Vector3(0.0, 1.72, 0.0)
	cap.material_override = dark
	add_child(cap)
	# Peak so you can tell which way it faces.
	var peak := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.3, 0.03, 0.14)
	peak.mesh = pm
	peak.position = Vector3(0.0, 1.68, -0.28)
	peak.material_override = dark
	add_child(peak)


## The id this bot uses as a station occupant.
func occupant_id() -> int:
	return -bot_id


## Ship-space centres of the body's hit spheres (matches Player.hit_centres).
func hit_centres() -> Array[Vector3]:
	return [position + Vector3(0.0, 0.45, 0.0), position + Vector3(0.0, 1.05, 0.0), position + Vector3(0.0, 1.55, 0.0)]


# --- Host orders -------------------------------------------------------------------

## Host: go and crew `station_name`. False if there's no way there.
func send_to_station(station_name: String) -> bool:
	var st := game.ship.stations.get(station_name) as Station
	if st == null or not game.nav.station_points.has(station_name):
		return false
	_leave_station()
	if not _go(game.nav.station_points[station_name]):
		return false
	_stepping_aside = false
	target_station = st
	net_task = "to %s" % st.display_name
	return true


## Host: walk to a ship-space point (the nearest nav point to it).
func send_to_point(pos: Vector3, task: String = "moving") -> bool:
	_leave_station()
	target_station = null
	if not _go(game.nav.g.nearest(pos)):
		return false
	net_task = task
	return true


## Host: leave any post and wait on the keel amidships, a little aft of the spawn.
func stand_by_on_keel() -> bool:
	var z := 2.0 + float(bot_id % 6) * 1.2
	return send_to_point(Vector3(0.0, ShipDims.keel_floor_y(z), z), "standing by on the keel")


func _go(goal: int) -> bool:
	var g := game.nav.g
	var start := g.nearest(position, 0.6)
	var ids := g.path(start, goal)
	if ids.is_empty():
		return false
	walker.speed = data.run_speed
	walker.set_path(position, g, ids)
	return true


func _leave_station() -> void:
	for st: Station in game.ship.stations.values():
		if st.occupant == occupant_id():
			st.occupant = 0


## The station this bot is crewing, or null.
func crewing() -> Station:
	if target_station != null and target_station.occupant == occupant_id():
		return target_station
	return null


func moving() -> bool:
	return not walker.done()


# --- Simulation ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if not walker.done():
		walker.advance(delta)
		position = walker.position
		var h := walker.heading()
		if h != Vector3.ZERO:
			net_yaw = atan2(-h.x, -h.z)
		net_climbing = walker.climbing()
		if walker.done():
			_arrived()
	elif target_station != null and crewing() == null:
		_stand_by(delta)
	net_position = position
	rotation.y = net_yaw


func _arrived() -> void:
	if _stepping_aside:
		_stepping_aside = false
		return
	if target_station == null:
		return # a point errand: its task text (e.g. "standing by on the keel") stands
	var xf := game.ship.global_transform.affine_inverse() * target_station.stand_transform()
	position = xf.origin
	walker.position = position
	# Face the station: it faces local -Z and its operator stands at +Z looking along -Z.
	var fwd := -xf.basis.z
	net_yaw = atan2(-fwd.x, -fwd.z)
	if target_station.occupant == 0:
		target_station._server_enter(occupant_id())
	if crewing() != null:
		net_task = "at %s" % target_station.display_name
	else:
		net_task = "waiting at %s" % target_station.display_name


var _standby_check: float = 0.0


## Relieved at its post (a player took over) or found it taken: wait beside it and take it
## back once it's free (DESIGN.md §4.4: it keeps that job until moved).
func _stand_by(delta: float) -> void:
	_standby_check -= delta
	if _standby_check > 0.0:
		return
	_standby_check = 0.5
	var st_name := String(target_station.name)
	if target_station.occupant == 0:
		send_to_station(st_name)
		return
	net_task = "standing by at %s" % target_station.display_name
	var g := game.nav.g
	var sp: int = game.nav.station_points[st_name]
	if position.distance_to(g.position(sp)) < 0.3:
		# Step out of the way, to the nav point the station hangs off.
		var aside := g.neighbours(sp)
		if not aside.is_empty():
			walker.speed = data.walk_speed
			walker.set_path(position, g, PackedInt64Array([aside[0]]))
			# Arriving there mustn't count as reaching the post.
			_stepping_aside = true


var _stepping_aside: bool = false


func _process(delta: float) -> void:
	if multiplayer.is_server():
		return
	var k := 1.0 - exp(-CLIENT_SMOOTHING * delta)
	position = position.lerp(net_position, k)
	rotation.y = lerp_angle(rotation.y, net_yaw, k)
