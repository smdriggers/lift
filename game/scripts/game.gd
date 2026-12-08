class_name Game
extends Node3D

## One play session: the ship (static, ship space), the world that moves around it,
## the players, and the HUD. Built identically on every peer before connecting, so
## replicated node paths always exist.

var ship: ShipGreybox
var ship_controller: ShipController
var world: TestWorld
var players: Node3D
var spawner: MultiplayerSpawner
var environment: Environment

## Debug: start the local player at a named viewpoint (see ShipGreybox.debug_view).
var debug_view: String = ""
var debug_pitch_deg: float = 0.0
var debug_autowalk: bool = false

var _next_spawn_index: int = 0


func _ready() -> void:
	environment = _make_environment()
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

	ship = ShipGreybox.new()
	ship.name = "Ship"
	add_child(ship)
	ship_controller = ShipController.new()
	ship_controller.name = "ShipController"
	add_child(ship_controller)
	world = TestWorld.new()
	world.name = "World"
	world.ship = ship_controller
	world.environment = environment
	add_child(world)

	players = Node3D.new()
	players.name = "Players"
	add_child(players)
	spawner = MultiplayerSpawner.new()
	spawner.name = "PlayerSpawner"
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_function = _spawn_player
	add_child(spawner)

	var hud := Hud.new()
	hud.name = "Hud"
	hud.game = self
	add_child(hud)


## Host (and solo): spawn our own player and one for each peer that joins.
func begin_host() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_spawn_for(multiplayer.get_unique_id())


func _on_peer_connected(peer_id: int) -> void:
	print("[net] peer %d connected" % peer_id)
	_spawn_for(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[net] peer %d disconnected" % peer_id)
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
	if is_local:
		p.head.rotation.x = deg_to_rad(debug_pitch_deg)
		p.debug_autowalk = debug_autowalk
	return p


## Debug: a fixed camera outside the hull, in ship space.
func use_outside_camera() -> void:
	var cam := Camera3D.new()
	cam.name = "OutsideCamera"
	cam.far = 20000.0
	add_child(cam)
	cam.position = Vector3(-95.0, -22.0, -150.0)
	cam.look_at(Vector3(0.0, 6.0, -25.0))
	cam.current = true


func status_text() -> String:
	var sc := ship_controller
	var lines := PackedStringArray()
	lines.append("LIFT  M0 prototype   [%s]   players aboard: %d" % [Net.mode.to_upper(), players.get_child_count()])
	lines.append("Ship  %.1f m/s   hdg %03d   alt %d m   throttle %d%%   rudder %+d%%   autopilot %s" % [
		sc.speed(), int(sc.heading_deg()), int(sc.altitude()), int(sc.net_throttle * 100.0),
		int(sc.net_rudder * 100.0), "ON" if sc.net_autopilot else "OFF"])
	lines.append("WASD move  Shift sprint  Space jump  Mouse look  Esc free mouse   Ladder: W climbs, look down + W descends")
	if multiplayer.is_server():
		lines.append("Ship (host): P autopilot  Up/Down throttle  Left/Right rudder  PgUp/PgDn elevator")
	return "\n".join(lines)


func _make_environment() -> Environment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.74)
	sky_mat.sky_horizon_color = Color(0.72, 0.8, 0.88)
	sky_mat.ground_horizon_color = Color(0.74, 0.79, 0.85)
	sky_mat.ground_bottom_color = Color(0.62, 0.66, 0.72)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.79, 0.85)
	env.fog_density = 0.00018
	env.fog_sky_affect = 0.15
	env.fog_height_density = 0.015
	env.ssao_enabled = true
	env.glow_enabled = true
	return env
