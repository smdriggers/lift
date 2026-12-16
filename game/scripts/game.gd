class_name Game
extends Node3D

## One play session: the ship (static, ship space), the world that moves around it, players,
## enemies, rounds in flight, effects and the HUD. Built identically on every peer before
## connecting, so replicated node paths always exist.

## The ship (IMPLEMENTATION.md §5.3): its art, cover, lamps and probes are in the scene; its root
## (ShipGreybox) still builds the collision, stations and ladders in code.
## Used only if the level has no ship under its ShipStart.
const SHIP_SCENE := preload("res://scenes/ship/ship.tscn")
## The level (IMPLEMENTATION.md §15, levels): the world round the ship, its targets and waves.
const DEFAULT_LEVEL := "res://scenes/levels/halvard_raid.tscn"

## How the sortie ended (net_outcome).
enum Outcome { FLYING, WON, LOST }

signal hit_confirmed(killed: bool)
## A joiner's game was built for another level than the host's: main.gd rebuilds it for that one.
signal level_mismatch(level: String)
## The sortie was won or lost (net_outcome), once, on every peer. Main records a campaign
## mission's result from it (GameState, DESIGN.md §9.1).
signal sortie_ended(outcome: int)

var ship: ShipGreybox
var ship_controller: ShipController
var world: TestWorld
var players: Node3D
var enemies: Node3D
## AI crew (CrewBot), in ship space.
var crew: Node3D
var crew_spawner: MultiplayerSpawner
var _next_bot_id: int = 1
## Host: damage-control jobs taken by a bot, "node instance id:job id" -> bot id.
var job_claims: Dictionary = {}
var spawner: MultiplayerSpawner
var enemy_spawner: MultiplayerSpawner
var projectiles: ProjectileManager
var rain: RainFx
var fx: WorldFx
var debug_tools: DebugTools
var gas_damage: GasDamage
var bullet_holes: BulletHoles
var engine_damage: EngineDamage
var control_surfaces: ControlSurfaces
var keel_bays: KeelBays
## Crew waypoint graph of the ship (ship space), built once from the layout.
var nav: ShipNavBuilder
var waves: WaveDirector
var hud: Hud
var pause_menu: PauseMenu
var _outcome_shown: bool = false
## Seconds since the sortie began, on this peer.
var sortie_time: float = 0.0
var environment: Environment

## Debug: start the local player at a named viewpoint (see ShipGreybox.debug_view).
var debug_view: String = ""
var debug_pitch_deg: float = 0.0
var debug_autowalk: bool = false
## Debug: start altitude (m, NAN = default) and fog countdown (s, <= 0 = default) overrides.
var debug_start_altitude: float = NAN
var debug_start_heading: float = NAN
## The level to load (--level picks another). Every peer must load the same one.
var level_path: String = DEFAULT_LEVEL
## A level run on its own from the editor (Run Current Scene) sets this to its path and opens
## the main scene, which starts a solo game in it (TestWorld._run_directly).
static var direct_level: String = ""
## Debug: the sky at the start, (hour, clouds, storm); NAN parts come from the level.
var debug_sky: Vector3 = Vector3(NAN, NAN, NAN)
var debug_fog_countdown: float = -1.0
## Debug: uncrewed gondolas hold their throttle instead of using stand-in crews.
## Start with no AI crew aboard (tests that need every station free).
var debug_no_crew: bool = false
## Debug: take this station as soon as we spawn (e.g. "ChinTurret").
var debug_station: String = ""
var debug_autogun: bool = false
var combat_enabled: bool = true

# Replicated host -> clients.
## The level the host is playing (its level_path). A joiner built for another one rejoins with it.
var net_level: String = "":
	set(v):
		net_level = v
		if v != "" and v != level_path and not multiplayer.is_server():
			level_mismatch.emit.call_deferred(v)
var net_kills: int = 0
var net_ship_hits: int = 0
## 1 for each target ring a bomb has struck (TestWorld.targets order).
var net_targets_struck: PackedByteArray = PackedByteArray()
var _targets_shown: PackedByteArray = PackedByteArray()
## Names of AI crew killed this sortie (they don't come back: DESIGN.md §4.5).
var net_crew_lost: PackedStringArray = PackedStringArray()
## FLYING until every target in the level is struck (WON) or the ship is lost in the fog (LOST).
var net_outcome: int = Outcome.FLYING
## The weather and the hour, set by the host: (hour 0-24, cloud cover 0-1, storm 0-1).
## Every peer lights its sky from it (SkyLighting).
var net_sky: Vector3 = Vector3(14.0, 0.3, 0.0)
var sky_data: SkyData = SkyData.ship()
var _sky_shown: Vector3 = Vector3(-1.0, -1.0, -1.0)
## Host: real seconds per hour of sky time (the level's TimeOfDay); 0 holds the hour still.
var _seconds_per_hour: float = 0.0
## Host: the sky as it really is this frame. net_sky follows it in small steps (SKY_STEP), so
## the sky isn't re-lit and re-sent every frame.
var _sky_now: Vector3 = Vector3.ZERO
## Host: the changing weather, or null if it holds still.
var _weather: WeatherSim
const SKY_STEP := 0.003
## Debug: runs the clock and the weather this many times faster.
var debug_sky_speed: float = 1.0
var _lightning: LightningSim
## Debug: one strike ahead of the ship after 1.5 s, held lit (for screenshots).
var debug_lightning: bool = false
## Debug: no volumetric clouds (to compare frame times).
var debug_no_clouds: bool = false

var _next_spawn_index: int = 0


func _ready() -> void:
	add_to_group("game")
	world = (load(level_path) as PackedScene).instantiate() as TestWorld
	world.name = "World"
	var start := world.get_node_or_null("ShipStart") as Node3D
	# The ship sits in the level at ShipStart, to be seen and lit there in the editor. In play it
	# lives in ship space at the origin and the world moves round it (IMPLEMENTATION.md §3.1),
	# so it's taken out of the level and put under Game.
	ship = start.get_node_or_null("Ship") as ShipGreybox if start != null else null
	if ship != null:
		start.remove_child(ship)
		ship.owner = null
		ship.transform = Transform3D.IDENTITY
	else:
		ship = SHIP_SCENE.instantiate() as ShipGreybox
	ship.name = "Ship"
	add_child(ship)
	nav = ShipNavBuilder.build(ship)
	# The sky starts at the level's TimeOfDay, unless --time, --clouds or --storm set it.
	var tod := world.get_node_or_null("TimeOfDay") as TimeOfDay
	if tod != null:
		net_sky = tod.sky()
		_seconds_per_hour = tod.seconds_per_hour
		# A different sortie, different weather. Only the host's is used.
		_weather = tod.weather(randi())
		if _weather != null:
			net_sky.y = _weather.clouds
			net_sky.z = _weather.storm
	for i: int in 3:
		if not is_nan(debug_sky[i]):
			net_sky[i] = debug_sky[i]
	_sky_now = net_sky
	ship_controller = ShipController.new()
	ship_controller.name = "ShipController"
	# The ship starts at the level's ShipStart marker, facing its -Z.
	if start != null:
		ship_controller.start_xz = Vector2(start.position.x, start.position.z)
		ship_controller.start_altitude = start.position.y
		ship_controller.start_heading_deg = wrapf(-rad_to_deg(start.rotation.y), 0.0, 360.0)
	if not is_nan(debug_start_altitude):
		ship_controller.start_altitude = debug_start_altitude
	if not is_nan(debug_start_heading):
		ship_controller.start_heading_deg = debug_start_heading
	if debug_fog_countdown > 0.0:
		ship_controller.fog_data = FogFloorData.new()
		ship_controller.fog_data.countdown = debug_fog_countdown
	ship_controller.lowest_points = ship.lowest_points()
	# The level's wind carries the ship (and everything else in the air: DESIGN.md §6.6).
	ship_controller.wind = world.wind()
	add_child(ship_controller)
	ship_controller.bind_stations(
		ship.stations["Helm"] as WheelStation,
		ship.stations["Elevator"] as WheelStation,
		ship.stations["Telegraph_Port"] as TelegraphStation,
		ship.stations["Telegraph_Starboard"] as TelegraphStation,
		ship.stations["GasValves"] as GasValveStation)
	for i: int in ShipGreybox.ENGINE_GONDOLAS.size():
		ship_controller.engine_stations.append(ship.stations["Engine_%d" % i] as EngineStation)
	world.ship = ship_controller
	add_child(world)
	# The level's WorldEnvironment: the sky, fog and exposure follow net_sky (TestWorld.apply_sky).
	environment = world.environment
	environment.fog_density = sky_data.base_fog_density
	world.clouds.visible = not debug_no_clouds
	enemies = Node3D.new()
	enemies.name = "Enemies"
	world.add_child(enemies)
	# The world is on its own layer, which the ship's lamps leave alone (ShipLighting).
	ShipLighting.set_layer(world, ShipLighting.WORLD_LAYER)
	enemies.child_entered_tree.connect(func(n: Node) -> void:
		(func() -> void: ShipLighting.set_layer(n, ShipLighting.WORLD_LAYER)).call_deferred())

	fx = WorldFx.new()
	fx.name = "Fx"
	add_child(fx)
	fx.setup(world)
	# Rain in ship space, round the camera (it hides itself inside the hull and the cabins).
	rain = RainFx.new()
	add_child(rain)
	rain.setup(self)
	gas_damage = GasDamage.new()
	gas_damage.name = "GasDamage"
	gas_damage.game = self
	add_child(gas_damage)
	# The holes in the envelope's cover, part of ship.tscn.
	bullet_holes = ship.get_node_or_null("BulletHoles") as BulletHoles
	if bullet_holes != null:
		bullet_holes.setup(self)
	engine_damage = ship.get_node("EngineDamage") as EngineDamage
	engine_damage.setup(self)
	# The fins and the keel bays' props are parts of ship.tscn.
	control_surfaces = ship.get_node("ControlSurfaces") as ControlSurfaces
	control_surfaces.setup(self)
	ship_controller.surfaces = control_surfaces.sim
	keel_bays = ship.get_node("KeelBays") as KeelBays
	keel_bays.game = self
	projectiles = ProjectileManager.new()
	projectiles.name = "Projectiles"
	add_child(projectiles)
	projectiles.setup(self)

	players = Node3D.new()
	players.name = "Players"
	add_child(players)
	spawner = MultiplayerSpawner.new()
	spawner.name = "PlayerSpawner"
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_function = _spawn_player
	add_child(spawner)
	crew = Node3D.new()
	crew.name = "Crew"
	add_child(crew)
	crew_spawner = MultiplayerSpawner.new()
	crew_spawner.name = "CrewSpawner"
	crew_spawner.spawn_path = NodePath("../Crew")
	crew_spawner.spawn_function = _spawn_bot
	add_child(crew_spawner)
	enemy_spawner = MultiplayerSpawner.new()
	enemy_spawner.name = "EnemySpawner"
	enemy_spawner.spawn_path = NodePath("../World/Enemies")
	enemy_spawner.spawn_function = _spawn_fighter
	add_child(enemy_spawner)

	waves = WaveDirector.new()
	waves.name = "Waves"
	waves.game = self
	waves.enabled = combat_enabled
	waves.plan = world.waves()
	add_child(waves)
	waves.setup_bases(world)

	var cfg := SceneReplicationConfig.new()
	net_targets_struck.resize(world.targets.size())
	if multiplayer.is_server():
		net_level = level_path
	for prop: String in ["net_level", "net_kills", "net_ship_hits", "net_crew_lost", "net_targets_struck", "net_sky", "net_outcome"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)

	debug_tools = DebugTools.new()
	debug_tools.name = "DebugTools"
	debug_tools.game = self
	add_child(debug_tools)

	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.game = self
	add_child(pause_menu)


# --- Players --------------------------------------------------------------------

## Host (and solo): spawn our own player and one for each peer that joins.
func _process(delta: float) -> void:
	sortie_time += delta
	if _sky_shown != net_sky:
		_sky_shown = net_sky
		var sky := SkyLighting.evaluate(net_sky.x, net_sky.y, net_sky.z, sky_data)
		world.apply_sky(sky)
	if multiplayer.is_server():
		_advance_sky(delta * debug_sky_speed)
		if _lightning == null:
			_lightning = LightningSim.new(sky_data, 1)
		if debug_lightning and Time.get_ticks_msec() > 1500:
			debug_lightning = false
			world.lightning.hold = true
			var ahead := ship_controller.display_pose * Vector3(-700.0, 0.0, -1800.0)
			_rpc_lightning.rpc(ahead.x, ahead.z)
		for s: Vector2 in _lightning.step(delta, net_sky.z):
			var at := ship_controller.display_pose.origin
			_rpc_lightning.rpc(at.x + s.x, at.z + s.y)
	if _targets_shown != net_targets_struck:
		_targets_shown = net_targets_struck.duplicate()
		world.show_struck(_targets_shown)
	if net_outcome != Outcome.FLYING and not _outcome_shown:
		_outcome_shown = true
		sortie_ended.emit(net_outcome)
		# The sortie is over: after the banner has been read, offer the way back to the menu.
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if pause_menu != null and is_instance_valid(pause_menu):
				pause_menu.open("MISSION COMPLETE" if net_outcome == Outcome.WON else "MISSION FAILED"))
	if multiplayer.is_server() and net_outcome == Outcome.FLYING:
		_check_outcome()


## Host: run the clock and the weather on. --clouds and --storm hold theirs where they were put.
func _advance_sky(dt: float) -> void:
	if _seconds_per_hour > 0.0:
		_sky_now.x = fposmod(_sky_now.x + dt / _seconds_per_hour, 24.0)
	if _weather != null:
		_weather.step(dt)
		if is_nan(debug_sky.y):
			_sky_now.y = _weather.clouds
		if is_nan(debug_sky.z):
			_sky_now.z = _weather.storm
	ship_controller.storm = _sky_now.z
	var moved := (_sky_now - net_sky).abs()
	if maxf(moved.x, maxf(moved.y, moved.z)) >= SKY_STEP:
		net_sky = _sky_now


## Host: the sortie is won when every required target in the level is struck (optional ones,
## such as airfields, don't count: DESIGN.md §7.5), and lost when the ship is
## lost in the fog (DESIGN.md §6.5, §7.5). Either way the fighters stop coming. What follows is
## DESIGN.md §6.5 [Open].
func _check_outcome() -> void:
	if ship_controller.net_ship_lost:
		net_outcome = Outcome.LOST
	elif not net_targets_struck.is_empty() and required_struck() == world.required_count():
		net_outcome = Outcome.WON
	if net_outcome != Outcome.FLYING:
		waves.enabled = false
		print("[mission] %s" % ("target destroyed: mission complete" if net_outcome == Outcome.WON else "ship lost in the fog: mission failed"))


func begin_host() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_spawn_for(multiplayer.get_unique_id())
	if not debug_no_crew:
		_spawn_default_crew()


func _on_peer_connected(peer_id: int) -> void:
	print("[net] peer %d connected" % peer_id)
	_spawn_for(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[net] peer %d disconnected" % peer_id)
	for node: Node in get_tree().get_nodes_in_group("stations"):
		var s := node as Station
		if s != null and s.occupant == peer_id:
			s.occupant = 0
	var p := players.get_node_or_null(str(peer_id))
	if p != null:
		p.queue_free()


func _spawn_for(peer_id: int) -> void:
	spawner.spawn([peer_id, _next_spawn_index])
	_next_spawn_index += 1


## Runs on every peer with the same data.
func _spawn_player(data: Variant) -> Node:
	var args: Array = data
	var peer_id: int = args[0]
	var index: int = args[1]
	var xf := Transform3D(Basis.IDENTITY, ship.spawn_point(index))
	var is_local := peer_id == multiplayer.get_unique_id()
	if is_local and debug_view != "":
		xf = ship.debug_view(debug_view)
	var p := Player.new()
	p.setup(peer_id, xf.origin, xf.basis.get_euler().y)
	p.respawn_position = ship.spawn_point(index)
	if is_local:
		p.head.rotation.x = deg_to_rad(debug_pitch_deg)
		p.debug_autowalk = debug_autowalk
		if debug_station != "":
			_take_station_soon(debug_station)
	return p


func _take_station_soon(station_name: String) -> void:
	await get_tree().create_timer(0.3).timeout
	var s := ship.stations.get(station_name) as Station
	if s == null:
		push_warning("No station named %s" % station_name)
		return
	if s is TurretStation:
		(s as TurretStation).debug_autogun = debug_autogun
	s.request_enter()


func local_player() -> Player:
	return players.get_node_or_null(str(multiplayer.get_unique_id())) as Player


# --- AI crew ----------------------------------------------------------------------

## Host: spawn a crew bot on every peer at a ship-space point; returns it (host side).
func spawn_bot(pos: Vector3) -> CrewBot:
	var id := _next_bot_id
	_next_bot_id += 1
	return crew_spawner.spawn([id, pos]) as CrewBot


func _spawn_bot(data: Variant) -> Node:
	var args: Array = data
	var b := CrewBot.new()
	b.setup(self, args[0], args[1])
	return b


## Host: the solo crew (DESIGN.md §4.2), at their posts as the sortie starts. An empty post
## name is a rigger, on damage control (CrewBot) from the start; "@gondola_N" is gondola N's
## crew, who start at its gun.
func _spawn_default_crew() -> void:
	var posts := CrewData.new().default_posts
	for i: int in posts.size():
		var post := posts[i]
		var pos := ship.spawn_point(i) + Vector3(0.0, 0.0, 4.0 + float(i / 4) * 1.5)
		if post != "" and ship.stations.has(post):
			pos = (ship.global_transform.affine_inverse() * (ship.stations[post] as Station).stand_transform()).origin
		var gondola := CommsStation.gondola_of_post(post)
		if gondola >= 0:
			pos = (ship.global_transform.affine_inverse() * (ship.stations["GondolaGun_%d" % gondola] as Station).stand_transform()).origin
		var b := spawn_bot(pos)
		if gondola >= 0:
			b.assign_gondola(gondola)
		elif post != "":
			b.send_to_station(post)
		else:
			b.start_damage_control()


## Host: every damage-control job aboard, most urgent first: [node, id, stand point (ship
## space), priority]. Nodes are hold-E jobs (Player._update_hold), worked the same way by bots.
## Fires, then gas leaks, engine repairs, control cables, unmanned gun mounts.
func damage_jobs() -> Array:
	var out := []
	for j: Array in engine_damage.bot_jobs():
		out.append([engine_damage, j[0], j[1], 0 if engine_damage.is_burning(j[0]) else 2])
	for j: Array in gas_damage.bot_jobs():
		out.append([gas_damage, j[0], j[1], 1])
	for j: Array in control_surfaces.bot_jobs():
		out.append([control_surfaces, j[0], j[1], 3])
	for st: Station in ship.stations.values():
		var t := st as TurretStation
		if t != null and t.occupant == 0 and t.hold_available(0):
			out.append([t, 0, (ship.global_transform.affine_inverse() * t.stand_transform()).origin, 4])
	return out


## Host: is any player or AI crew member inside engine gondola i (ship space)?
func anyone_in_gondola(i: int) -> bool:
	for b: CrewBot in bots():
		if _in_gondola(i, b.position):
			return true
	for child: Node in players.get_children():
		var p := child as Player
		if p != null and not p.is_dead() and _in_gondola(i, p.position):
			return true
	return false


func _in_gondola(i: int, pos: Vector3) -> bool:
	var c := ship.gondola_centre(i)
	var h := ShipGreybox.GONDOLA_HALF
	return absf(pos.x - c.x) <= h.x and absf(pos.z - c.z) <= h.z and pos.y >= c.y - h.y - 0.3 and pos.y <= c.y + h.y


func bot_for_occupant(occupant: int) -> CrewBot:
	return crew.get_node_or_null("Bot_%d" % -occupant) as CrewBot


func bots() -> Array[CrewBot]:
	var out: Array[CrewBot] = []
	for child: Node in crew.get_children():
		var b := child as CrewBot
		if b != null and not b.is_queued_for_deletion() and not b.is_dead():
			out.append(b)
	return out


# --- Enemies and combat -----------------------------------------------------------

## Host: spawn a fighter on every peer.
func spawn_fighter(id: int, pos: Vector3, yaw: float, seed_value: int) -> void:
	enemy_spawner.spawn([id, pos, yaw, seed_value])


func _spawn_fighter(data: Variant) -> Node:
	var args: Array = data
	var f := Fighter.new()
	f.setup(self, args[0], args[1], args[2], args[3])
	return f


func alive_fighters() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for child: Node in enemies.get_children():
		var f := child as Fighter
		if f != null and not f.is_down() and not f.is_queued_for_deletion():
			out.append(f)
	return out


## Host: tell the shooter their round connected.
func notify_hit(shooter: int, killed: bool) -> void:
	if shooter == multiplayer.get_unique_id():
		hit_confirmed.emit(killed)
	elif shooter > 0:
		_rpc_hit_marker.rpc_id(shooter, killed)


## Host to everyone: lightning struck at world (x, z). Visual only.
@rpc("authority", "call_local", "unreliable")
func _rpc_lightning(x: float, z: float) -> void:
	world.strike_lightning(x, z)


@rpc("authority", "call_remote", "unreliable")
func _rpc_hit_marker(killed: bool) -> void:
	hit_confirmed.emit(killed)


func register_kill(_shooter: int) -> void:
	net_kills += 1


## Host: an enemy round hit the hull at world position `hit_world`.
func register_ship_hit(hit_world: Vector3) -> void:
	net_ship_hits += 1
	var p := ShipFrame.world_to_ship_point(ship_controller.display_pose, hit_world)
	gas_damage.register_hit(p)
	if bullet_holes != null:
		bullet_holes.add_hit(p)


## Host: an enemy round hit engine gondola i at world position `hit_world`.
func register_gondola_hit(i: int, _hit_world: Vector3) -> void:
	net_ship_hits += 1
	engine_damage.register_hit(i)


# --- Debug / HUD ------------------------------------------------------------------

## Debug: a fixed camera outside the hull, in ship space.
func use_outside_camera(from: Vector3 = Vector3(-95.0, -22.0, -150.0), at: Vector3 = Vector3(0.0, 6.0, -25.0)) -> void:
	var cam := Camera3D.new()
	cam.name = "OutsideCamera"
	cam.far = 20000.0
	add_child(cam)
	cam.position = from
	cam.look_at(at)
	cam.current = true


func status_text() -> String:
	var sc := ship_controller
	var lines := PackedStringArray()
	# Looked up at runtime (not the `Net` identifier) so scripts depending on Game still compile
	# in `-s` test/tool runs, where autoloads are not loaded.
	var net := get_node_or_null("/root/Net")
	var mode := str(net.get("mode")) if net != null else "offline"
	lines.append("LIFT  M4 prototype   [%s]   players aboard: %d   AI crew: %d   lost: %s" % [mode.to_upper(), players.get_child_count(),
		bots().size(), ", ".join(net_crew_lost) if not net_crew_lost.is_empty() else "none"])
	var wind := sc.net_wind
	lines.append("Ship  air %.1f m/s   ground %.1f m/s   hdg %03d   track %03d   wind %03d %.1f m/s   engines %d%%   rudder %+d%%   elevator %+d%%   autopilot %s" % [
		sc.speed(), sc.ground_speed(), int(sc.heading_deg()), int(sc.ground_track_deg()), int(WindSim.from_of(wind)), Vector2(wind.x, wind.z).length(), int(sc.net_throttle * 100.0),
		int(sc.net_rudder * 100.0), int(sc.net_elevator * 100.0), "ON (P)" if sc.net_autopilot else "OFF (P)"])
	lines.append("Lift  " + sc.buoyancy_text())
	lines.append("Engines  " + engine_damage.status_text() + "     Controls  " + control_surfaces.status_text())
	lines.append("Wave %d/%d   airfields active %d/%d   fighters %d   kills %d   hull hits taken %d   objectives struck %d/%d   targets struck %d/%d" % [
		waves.net_wave, waves.plan.size(), waves.net_bases_active, world.bases.size(), waves.net_alive, net_kills, net_ship_hits,
		required_struck(), world.required_count(), targets_struck(), net_targets_struck.size()])
	if debug_tools != null:
		lines.append(debug_tools.status_text())
	return "\n".join(lines)


## Host: a bomb has landed at world point `pos`; strike any target ring it fell inside.
func register_bomb_impact(pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var struck := net_targets_struck.duplicate()
	for i: int in world.targets.size():
		var t := world.targets[i]
		if absf(pos.y - t.y) < 2.0 and Vector2(pos.x - t.x, pos.z - t.z).length() <= t.w:
			struck[i] = 1
	if struck != net_targets_struck:
		net_targets_struck = struck


func targets_struck() -> int:
	var n := 0
	for b: int in net_targets_struck:
		n += b
	return n


## Struck targets that count towards winning.
## The sortie so far, for the inter-mission screen's debrief (DESIGN.md §9.2).
func debrief() -> Dictionary:
	var struck := 0
	for b: int in net_targets_struck:
		struck += 1 if b != 0 else 0
	return {
		"level": level_path.get_file().get_basename(),
		"outcome": net_outcome,
		"seconds": sortie_time,
		"kills": net_kills,
		"ship_hits": net_ship_hits,
		"crew_lost": net_crew_lost.duplicate(),
		"required_struck": required_struck(),
		"required_total": world.required_count() if world != null else 0,
		"targets_struck": struck,
	}


func required_struck() -> int:
	var n := 0
	for i: int in net_targets_struck.size():
		if net_targets_struck[i] != 0 and world.is_required(i):
			n += 1
	return n
