class_name Station
extends Node3D

## Base for every operable station (IMPLEMENTATION.md §4.2).
## Occupancy and station state live on the host and replicate (ON_CHANGE). The occupant's peer
## runs local_physics()/local_input() and sends values to the host with submit().
## Local frame: the operator stands at stand_offset and faces local -Z.
## Each station type is a scene (scenes/stations/), placed in ship.tscn: its parts are nodes the
## script finds by name, and its `Interact` Area3D is the volume a player aims at to use it.

const INTERACT_LAYER := 16

## What the HUD calls this station ("the helm").
@export var display_name: String = "Station"
## Where the operator stands, in the station's frame (they face -Z).
@export var stand_offset: Vector3 = Vector3(0.0, 0.0, 0.7)

## Peer id of whoever is operating this station; 0 = nobody.
var occupant: int = 0:
	set(value):
		if value == occupant:
			return
		var previous := occupant
		occupant = value
		if is_inside_tree():
			_occupant_changed(previous, value)


func _ready() -> void:
	add_to_group("stations")
	($Interact as Area3D).set_meta(&"station", self)

	var cfg := SceneReplicationConfig.new()
	var props := PackedStringArray(["occupant"])
	props.append_array(_synced_properties())
	for prop: String in props:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


# --- Overridables ---------------------------------------------------------------

## Extra properties to replicate from the host.
func _synced_properties() -> PackedStringArray:
	return PackedStringArray()


## Host: apply a value sent by the occupant.
func _apply(_value: Variant) -> void:
	pass


## Occupant's peer, every physics tick while operating.
func local_physics(_delta: float) -> void:
	pass


## Occupant's peer. Return true if the event was consumed.
func local_input(_event: InputEvent) -> bool:
	return false


## Called on the occupant's peer when they take or leave the station.
func local_entered() -> void:
	pass


func local_exited() -> void:
	pass


## Optional camera to look through while operating.
func get_view_camera() -> Camera3D:
	return null


func hud_text() -> String:
	return display_name


func prompt_text() -> String:
	if occupant < 0:
		return "Take over %s" % display_name
	return "Take %s" % display_name


# --- Shared ---------------------------------------------------------------------

func game() -> Game:
	return get_tree().get_first_node_in_group("game") as Game


## Ship-space transform where the operator stands, facing the station.
func stand_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, stand_offset)


func request_enter() -> void:
	if multiplayer.is_server():
		_server_enter(multiplayer.get_unique_id())
	else:
		_rpc_enter.rpc_id(1)


func request_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_unique_id())
	else:
		_rpc_leave.rpc_id(1)


func submit(value: Variant) -> void:
	if multiplayer.is_server():
		_server_submit(multiplayer.get_unique_id(), value)
	else:
		_rpc_submit.rpc_id(1, value)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_enter() -> void:
	_server_enter(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_leave() -> void:
	_server_leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit(value: Variant) -> void:
	_server_submit(multiplayer.get_remote_sender_id(), value)


func _server_enter(peer: int) -> void:
	# A player takes over from an AI crew member (occupant < 0), who stands by (CrewBot).
	if occupant > 0 or (occupant < 0 and peer < 0):
		return
	for node: Node in get_tree().get_nodes_in_group("stations"):
		var s := node as Station
		if s != null and s.occupant == peer:
			s.occupant = 0
	occupant = peer


func _server_leave(peer: int) -> void:
	if occupant == peer:
		occupant = 0


func _server_submit(peer: int, value: Variant) -> void:
	if peer == occupant:
		_apply(value)


func _occupant_changed(previous: int, current: int) -> void:
	var g := game()
	if g == null:
		return
	var me := multiplayer.get_unique_id()
	var player := g.local_player()
	if player == null:
		return
	if current == me:
		player.attach_station(self)
	elif previous == me and player.station == self:
		player.detach_station()


## Station-space centre of the Interact volume.
func interact_point() -> Vector3:
	return ($Interact as Node3D).position
