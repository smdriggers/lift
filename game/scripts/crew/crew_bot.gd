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
var health: float = 100.0
## Killed: gone for good (DESIGN.md §4.5 [Decided]). The body lies a few seconds, then despawns.
var net_dead: bool = false:
	set(value):
		if value and not net_dead and _body != null:
			_body.rotation.x = PI * 0.5
			_body.position = Vector3(0.0, 0.3, 0.0)
			for c: Node in get_children():
				if c is MeshInstance3D and c != _body:
					(c as MeshInstance3D).visible = false
		net_dead = value

## Host: the station it's heading to (or holding).
var target_station: Station = null
var walker: CrewWalker
var _body: MeshInstance3D
var _body_time: float = 0.0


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
	health = data.max_health
	for prop: String in ["net_climbing", "net_task", "health", "net_dead"]:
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


func is_dead() -> bool:
	return net_dead


## Host: take damage. Returns true if this killed the bot.
func apply_damage(amount: float) -> bool:
	if net_dead or not multiplayer.is_server():
		return false
	health = maxf(health - amount, 0.0)
	if health > 0.0:
		return false
	_leave_station()
	_end_damage_control()
	_end_gondola()
	target_station = null
	walker.set_path(position, game.nav.g, PackedInt64Array())
	net_task = "killed"
	net_dead = true
	var lost := game.net_crew_lost.duplicate()
	lost.append(crew_name)
	game.net_crew_lost = lost
	return true


## Ship-space centres of the body's hit spheres (matches Player.hit_centres).
func hit_centres() -> Array[Vector3]:
	return [position + Vector3(0.0, 0.45, 0.0), position + Vector3(0.0, 1.05, 0.0), position + Vector3(0.0, 1.55, 0.0)]


# --- Host orders -------------------------------------------------------------------

## Host: go and crew `station_name`. False if there's no way there.
func send_to_station(station_name: String) -> bool:
	if not game.ship.stations.has(station_name) or not game.nav.station_points.has(station_name):
		return false
	_end_damage_control()
	_end_gondola()
	return _go_station(station_name)


func _go_station(station_name: String) -> bool:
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


## Host (comms order): stand by on the keel, off any duty.
func order_keel() -> void:
	_end_damage_control()
	_end_gondola()
	stand_by_on_keel()


# --- Gondola crew (DESIGN.md §4.4) ----------------------------------------------------

## Host: the engine gondola this bot crews (0-3), or -1. Gondola crew aren't tied to one
## station: they take on whatever the gondola needs, most urgent first (_gondola_pick).
var gondola: int = -1
## What they're doing there: "gun", "telegraph", "fire", "repair" or "standby".
var gondola_task: String = ""
var _g_check: float = 0.0


func assign_gondola(i: int) -> void:
	_leave_station()
	_end_damage_control()
	target_station = null
	_stepping_aside = false
	gondola = i
	gondola_task = ""
	_g_check = 0.0
	net_task = "to gondola %d" % (i + 1)


func _end_gondola() -> void:
	if gondola >= 0:
		_drop_job()
	gondola = -1
	gondola_task = ""


## The job a gondola task takes up, so two of the gondola's crew never do the same one.
static func _gondola_claim(task: String) -> String:
	return "engine" if task == "fire" or task == "repair" else task


## What gondola crew should be doing now:
## - Put out an engine fire first, even off the gun.
## - Never leave the gun for anything else while a fighter is in its field of fire, and go
##   straight back to it from a fire.
## - Otherwise, in order: answer a telegraph order nobody has
##   answered; repair the engine once it's below `gondola_repair_below` (and on to full,
##   unless a fighter comes into the free gun's arc); man the gun; stand by in the aisle.
## Crew mates sharing the gondola split the jobs; a job a player is doing is theirs.
func _gondola_pick() -> String:
	var i := gondola
	var gun := game.ship.stations.get("GondolaGun_%d" % i) as TurretStation
	var eng := game.ship.stations.get("Engine_%d" % i) as EngineStation
	var ed := game.engine_damage
	var sc := game.ship_controller
	var me := occupant_id()
	var taken := {}
	for b: CrewBot in game.bots():
		if b != self and b.gondola == i and b.gondola_task != "":
			taken[_gondola_claim(b.gondola_task)] = true
	if ed.is_burning(i) and not taken.has("engine"):
		return "fire"
	var threat := gun != null and not gun.is_disabled() and gun.fighter_in_field(data.gunner_range)
	# On the gun, on the way to it, or just done with a fire (the one thing that takes them off
	# it): stay, or go back, while there's a fighter to shoot at.
	if threat and (gun.occupant == me or (gun.occupant == 0 and (gondola_task == "gun" or gondola_task == "fire"))):
		return "gun"
	var wants: Array[String] = []
	if eng != null and (eng.occupant == 0 or eng.occupant == me) and sc.ordered_setting(i) != sc.reply_setting(i):
		wants.append("telegraph")
	var health := ed.health_fraction(i)
	if not ed.is_burning(i) and health < 0.999:
		var topping_up := gondola_task == "repair" and not (threat and gun.occupant == 0)
		if health < data.gondola_repair_below or topping_up:
			wants.append("repair")
	if gun != null and (gun.occupant == 0 or gun.occupant == me):
		wants.append("gun")
	for w: String in wants:
		if not taken.has(_gondola_claim(w)):
			return w
	return "standby"


func _gondola_step(delta: float) -> void:
	_g_check -= delta
	if _g_check <= 0.0:
		_g_check = data.gondola_check_interval
		var want := _gondola_pick()
		if want != gondola_task or _gondola_stalled():
			_gondola_start(want)
		net_task = _gondola_text()
	if (gondola_task == "fire" or gondola_task == "repair") and walker.done():
		_work_job(delta)


## Sent to a station but not there and not on the way (no path, or it was taken and freed).
func _gondola_stalled() -> bool:
	if not walker.done() or (gondola_task != "gun" and gondola_task != "telegraph"):
		return false
	return crewing() == null and (target_station == null or target_station.occupant == 0)


func _gondola_start(task: String) -> void:
	_drop_job()
	gondola_task = task
	var i := gondola
	match task:
		"gun":
			_go_station("GondolaGun_%d" % i)
		"telegraph":
			_go_station("Engine_%d" % i)
		"fire", "repair":
			_leave_station()
			target_station = null
			var stand := game.engine_damage.work_point(i)
			if _go(game.nav.g.attach_point(stand)):
				_job = [game.engine_damage, i, stand, 0]
				var key := _job_key(game.engine_damage, i)
				if not game.job_claims.has(key):
					game.job_claims[key] = bot_id
		_:
			_leave_station()
			target_station = null
			_go(game.nav.g.attach_point(game.engine_damage.work_point(i)))


func _gondola_text() -> String:
	var what := "standing by"
	match gondola_task:
		"gun":
			what = "on the gun" if crewing() != null else "to the gun"
		"telegraph":
			what = "answering the telegraph" if crewing() != null else "to the engine controls"
		"fire", "repair":
			var prompt := String(game.engine_damage.hold_prompt(gondola))
			what = ("working: %s" if _at_job else "to %s") % prompt
	return "gondola %d: %s" % [gondola + 1, what]


# --- Damage control (DESIGN.md §8) ----------------------------------------------------

## Host: on damage-control duty (the comms panel's order; riggers start on it). The bot takes
## the most urgent unclaimed job (Game.damage_jobs), walks there and works it as a player
## would (the same hold time), then looks for the next.
var damage_control: bool = false
var _job: Array = [] # [node, id, stand point, priority]
var _at_job: bool = false
var _job_time: float = 0.0
var _dc_check: float = 0.0
var _dc_idle: bool = false


func start_damage_control() -> void:
	_end_gondola()
	_leave_station()
	target_station = null
	_stepping_aside = false
	_drop_job()
	damage_control = true
	_dc_idle = false
	_dc_check = 0.0
	net_task = "damage control"


func _end_damage_control() -> void:
	_drop_job()
	damage_control = false


static func _job_key(node: Node, id: int) -> String:
	return "%d:%d" % [node.get_instance_id(), id]


func _drop_job() -> void:
	if not _job.is_empty():
		var key := _job_key(_job[0], _job[1])
		if game.job_claims.get(key, 0) == bot_id:
			game.job_claims.erase(key)
	_job = []
	_at_job = false
	_job_time = 0.0


func _dc_step(delta: float) -> void:
	if _job.is_empty():
		_dc_check -= delta
		if _dc_check > 0.0:
			return
		_dc_check = 0.5
		if not _pick_job() and not _dc_idle:
			_dc_idle = true
			stand_by_on_keel()
			net_task = "damage control: standing by"
		return
	if _work_job(delta):
		net_task = "working: %s" % _job[0].call(&"hold_prompt", _job[1])


## Works the current hold-E job as a player would (the same hold time). True while working.
func _work_job(delta: float) -> bool:
	if _job.is_empty():
		return false
	var node: Node = _job[0]
	var id: int = _job[1]
	if not node.call(&"hold_available", id):
		_drop_job()
		return false
	if not _at_job:
		return false
	_job_time += delta
	if _job_time >= float(node.call(&"hold_time", id)):
		_job_time = 0.0
		node.call(&"hold_done", id)
	return true


## Takes the most urgent unclaimed job, nearest first; false if there's none it can reach.
func _pick_job() -> bool:
	var jobs := game.damage_jobs()
	jobs.sort_custom(func(a: Array, b: Array) -> bool:
		if a[3] != b[3]:
			return a[3] < b[3]
		return position.distance_squared_to(a[2]) < position.distance_squared_to(b[2]))
	for j: Array in jobs:
		var key := _job_key(j[0], j[1])
		if game.job_claims.has(key):
			continue
		if not _go(game.nav.g.attach_point(j[2])):
			continue
		game.job_claims[key] = bot_id
		_job = j
		_at_job = false
		_job_time = 0.0
		_dc_idle = false
		net_task = "to %s" % j[0].call(&"hold_prompt", j[1])
		return true
	return false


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
	if net_dead:
		_body_time += delta
		if _body_time >= data.body_time:
			queue_free()
		return
	var walking := not walker.done()
	if walking:
		walker.advance(delta)
		position = walker.position
		var h := walker.heading()
		if h != Vector3.ZERO:
			net_yaw = atan2(-h.x, -h.z)
		net_climbing = walker.climbing()
		if walker.done():
			_arrived()
	if gondola >= 0:
		_gondola_step(delta)
	elif walking:
		pass
	elif damage_control:
		_dc_step(delta)
	elif target_station != null and crewing() == null:
		_stand_by(delta)
	net_position = position
	rotation.y = net_yaw


func _arrived() -> void:
	if damage_control or (gondola >= 0 and not _job.is_empty()):
		_at_job = not _job.is_empty()
		return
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
		_go_station(st_name)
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
