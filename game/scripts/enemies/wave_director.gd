class_name WaveDirector
extends Node

## Host-only: sends fighters in waves (IMPLEMENTATION.md §4.7). Wave N has N+1 fighters
## (capped); the next wave comes a short while after the last fighter goes down.
## M1 placeholder for mission-driven waves (MissionData, M6).

const FIRST_DELAY := 6.0
const BETWEEN_WAVES := 10.0
const MAX_PER_WAVE := 6
const SPAWN_DISTANCE := 2400.0

var game: Game
var enabled: bool = true

# Replicated host -> clients (for the HUD).
var net_wave: int = 0
var net_alive: int = 0

var _cooldown: float = FIRST_DELAY
var _next_id: int = 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_wave", "net_alive"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not enabled:
		return
	net_alive = game.alive_fighters().size()
	if net_alive > 0:
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = BETWEEN_WAVES
		_spawn_wave()


func _spawn_wave() -> void:
	net_wave += 1
	var count := mini(net_wave + 1, MAX_PER_WAVE)
	var ship_pos := game.ship_controller.display_pose.origin
	var bearing := _rng.randf() * TAU
	for i: int in count:
		var b := bearing + _rng.randf_range(-0.35, 0.35)
		var pos := ship_pos + Vector3(cos(b) * SPAWN_DISTANCE, _rng.randf_range(-120.0, 260.0), sin(b) * SPAWN_DISTANCE)
		pos += Vector3(_rng.randf_range(-80, 80), 0.0, _rng.randf_range(-80, 80))
		var to_ship := ship_pos - pos
		var yaw := atan2(-to_ship.x, -to_ship.z)
		game.spawn_fighter(_next_id, pos, yaw, _rng.randi())
		_next_id += 1
	net_alive = count
	print("[combat] wave %d: %d fighters" % [net_wave, count])
