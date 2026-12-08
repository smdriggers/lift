extends Node

## Session management (autoload "Net"). Solo is a host with no remote peers, so there is
## only one code path (IMPLEMENTATION.md §6).

const DEFAULT_PORT := 24680
const MAX_CLIENTS := 3 # up to 4 players per ship (DESIGN.md §1.3)

## "none", "solo", "host" or "client".
var mode: String = "none"


func start_solo() -> Error:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = "solo"
	return OK


## bind_ip "*" listens on all interfaces; "127.0.0.1" keeps it local (no firewall prompt).
func start_host(port: int = DEFAULT_PORT, bind_ip: String = "*") -> Error:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = "host"
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = "client"
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = "none"
