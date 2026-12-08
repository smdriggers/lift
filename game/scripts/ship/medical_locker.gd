class_name MedicalLocker
extends Node3D

## The medical locker on the keel amidships, near where crew respawn (DESIGN.md §8 [Proposed]).
## A wounded crew member holds E on it to be treated: each treatment restores some health on
## the host. It stands in for the crew quarters' medical locker until the keel bays are built.

const SIZE := Vector3(0.3, 0.7, 0.6)

var game: Game


static func position_in_ship() -> Vector3:
	var z := 5.0
	return Vector3(-0.95, ShipDims.keel_floor_y(z) + 0.9, z)


func _ready() -> void:
	var p := position_in_ship()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = SIZE
	mi.mesh = box
	mi.material_override = GreyboxBuilder.make_material(Color(0.75, 0.73, 0.68), 0.1, 0.6)
	mi.position = p
	add_child(mi)
	# A red cross on the face towards the walkway.
	var cross_mat := GreyboxBuilder.make_material(Color(0.7, 0.08, 0.06), 0.0, 0.7)
	for s: Vector3 in [Vector3(0.02, 0.3, 0.1), Vector3(0.02, 0.1, 0.3)]:
		var c := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = s
		c.mesh = cb
		c.material_override = cross_mat
		c.position = p + Vector3(SIZE.x * 0.5 + 0.01, 0.05, 0.0)
		add_child(c)
	var area := Area3D.new()
	area.name = "MedicalLocker"
	area.collision_layer = Station.INTERACT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"hold", self)
	area.set_meta(&"hold_id", 0)
	area.position = p
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE + Vector3(0.2, 0.2, 0.2)
	cs.shape = shape
	area.add_child(cs)
	add_child(area)


# --- Hold-E job (see Player._update_hold). Only offered to the local player while hurt. ---

func hold_available(_id: int) -> bool:
	var p := game.local_player()
	return p != null and not p.is_dead() and p.vitals.health < p.data.max_health - 0.5


func hold_time(_id: int) -> float:
	var p := game.local_player()
	return p.data.treat_time if p != null else 2.5


func hold_prompt(_id: int) -> String:
	return "treat your wounds"


func hold_done(_id: int) -> void:
	if multiplayer.is_server():
		_server_treat(multiplayer.get_unique_id())
	else:
		_rpc_treat.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_treat() -> void:
	if multiplayer.is_server():
		_server_treat(multiplayer.get_remote_sender_id())


func _server_treat(peer_id: int) -> void:
	var p := game.players.get_node_or_null(str(peer_id)) as Player
	if p == null:
		return
	# Only someone standing at the locker.
	if p.position.distance_to(position_in_ship()) > 3.0:
		return
	p.vitals.treat()
