class_name PlayerVitals
extends Node

## A crew member's health. Host-authoritative (this node stays owned by the host even though
## its Player is owned by its peer). Killed players drop their station and respawn on the keel
## amidships after a delay (DESIGN.md §4.4 [Decided]).

signal died
signal revived

var data: PlayerData
var player: Player

var health: float = 100.0
var dead: bool = false:
	set(value):
		if value == dead:
			return
		dead = value
		if dead:
			died.emit()
		else:
			revived.emit()
## Whole seconds until respawn, for the HUD.
var respawn_in: int = 0

var _respawn_timer: float = 0.0


func _init(p_player: Player, p_data: PlayerData) -> void:
	player = p_player
	data = p_data
	name = "Vitals"
	health = data.max_health
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["health", "dead", "respawn_in"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


## Host: take damage. Returns true if this killed the player.
func apply_damage(amount: float) -> bool:
	if not multiplayer.is_server() or dead:
		return false
	health = maxf(health - amount, 0.0)
	if health > 0.0:
		return false
	dead = true
	_respawn_timer = data.respawn_delay
	respawn_in = ceili(_respawn_timer)
	for node: Node in get_tree().get_nodes_in_group("stations"):
		var s := node as Station
		if s != null and s.occupant == player.peer_id:
			s.occupant = 0
	return true


## Host: one treatment at the medical locker.
func treat() -> void:
	if multiplayer.is_server() and not dead:
		health = Wounds.treated(health, data)


func is_wounded() -> bool:
	return Wounds.is_wounded(health, data)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not dead:
		return
	_respawn_timer -= delta
	respawn_in = maxi(ceili(_respawn_timer), 0)
	if _respawn_timer <= 0.0:
		health = data.max_health
		dead = false
