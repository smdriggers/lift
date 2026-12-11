class_name WaveDirector
extends Node

## Host-only: sends the level's fighter waves (IMPLEMENTATION.md §4.7), the FighterWave nodes
## under its "Waves" node, in order. Each comes its `delay` after the one before it is shot
## down. After the last wave there are no more.

var game: Game
var enabled: bool = true
## The level's waves (TestWorld.waves()), the same on every peer.
var plan: Array[FighterWave] = []

# Replicated host -> clients (for the HUD).
var net_wave: int = 0
var net_alive: int = 0

var _cooldown: float = -1.0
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
	if net_alive > 0 or net_wave >= plan.size():
		return
	if _cooldown < 0.0:
		_cooldown = plan[net_wave].delay
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = -1.0
		_spawn_wave(plan[net_wave])


## Every wave has been sent and shot down.
func all_down() -> bool:
	return net_wave >= plan.size() and net_alive == 0


func _spawn_wave(wave: FighterWave) -> void:
	net_wave += 1
	var count := wave.fighters
	var ship_pos := game.ship_controller.display_pose.origin
	var bearing := _rng.randf() * TAU
	for i: int in count:
		var b := bearing + _rng.randf_range(-0.35, 0.35)
		var pos := ship_pos + Vector3(cos(b) * wave.distance, _rng.randf_range(-120.0, 260.0), sin(b) * wave.distance)
		pos += Vector3(_rng.randf_range(-80, 80), 0.0, _rng.randf_range(-80, 80))
		var to_ship := ship_pos - pos
		var yaw := atan2(-to_ship.x, -to_ship.z)
		game.spawn_fighter(_next_id, pos, yaw, _rng.randi())
		_next_id += 1
	net_alive = count
	print("[combat] wave %d of %d: %d fighters" % [net_wave, plan.size(), count])
