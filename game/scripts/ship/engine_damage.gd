class_name EngineDamage
extends Node3D

## Engine damage, fire and repair in the four engine gondolas (DESIGN.md §8 [Proposed]).
## Lives in ship space. The host owns the EngineDamageSim, feeds each engine's power to EngineSim
## and replicates health and fires. Crew fight a fire and repair the engine by holding E on the
## engine block. Its parts are nodes in ship.tscn, per gondola i: `Fire_i` and `Smoke_i` (emitters
## over both engine blocks, on while it burns), `FireLight_i`, and the blocks' hold-E volumes
## `EngineBlock_i_0` and `EngineBlock_i_1`.

var game: Game
var data: EngineDamageData
## Host only.
var sim: EngineDamageSim

# Replicated host -> clients, one entry per gondola.
var net_health: PackedFloat32Array = PackedFloat32Array()
var net_burning: PackedByteArray = PackedByteArray()

var _fires: Array[Node3D] = []
var _smokes: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _time: float = 0.0


func setup(p_game: Game, p_data: EngineDamageData = null) -> void:
	game = p_game
	data = p_data if p_data != null else EngineDamageData.new()
	var n := ShipGreybox.ENGINE_GONDOLAS.size()
	sim = EngineDamageSim.new(n, data)
	net_health = sim.health.duplicate()
	net_burning = sim.burning.duplicate()


func _ready() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_health", "net_burning"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)
	for i: int in ShipGreybox.ENGINE_GONDOLAS.size():
		_fires.append(get_node("Fire_%d" % i) as Node3D)
		_smokes.append(get_node("Smoke_%d" % i) as Node3D)
		_lights.append(get_node("FireLight_%d" % i) as OmniLight3D)
		# Both engines share one health (the gondola's power plant); either block is a hold-E target.
		for k: int in 2:
			var area := get_node("EngineBlock_%d_%d" % [i, k]) as Area3D
			area.set_meta(&"hold", self)
			area.set_meta(&"hold_id", i)


## Ship-space centre of gondola i's outboard engine block.
func engine_block_centre(i: int) -> Vector3:
	return game.ship.engine_blocks(i)[1]


## Host: a round hit gondola i.
func register_hit(i: int) -> void:
	if not multiplayer.is_server() or sim == null:
		return
	sim.hit(i)
	_publish()


func health_fraction(i: int) -> float:
	return net_health[i] / data.max_health if i < net_health.size() else 1.0


func is_burning(i: int) -> bool:
	return i < net_burning.size() and net_burning[i] != 0


## Short status for the HUD, e.g. "1 100%  2 64% FIRE  3 OUT  4 100%".
func status_text() -> String:
	var parts := PackedStringArray()
	for i: int in net_health.size():
		var s := "%d " % (i + 1)
		s += "OUT" if net_health[i] <= 0.0 else "%d%%" % int(round(health_fraction(i) * 100.0))
		if is_burning(i):
			s += " FIRE"
		parts.append(s)
	return "  ".join(parts)


## Host: engines to fight fires on or repair, as AI damage-control jobs: [i, where the worker
## stands (the aisle beside the engines)].
func bot_jobs() -> Array:
	var out := []
	for i: int in net_health.size():
		if hold_available(i):
			out.append([i, work_point(i)])
	return out


## Ship-space point in gondola i's aisle where whoever works its engines stands.
func work_point(i: int) -> Vector3:
	var c := game.ship.gondola_centre(i)
	return Vector3(c.x, c.y - ShipGreybox.GONDOLA_HALF.y, c.z + 2.0)


# --- Hold-E job (see Player._update_hold) ---

func hold_available(i: int) -> bool:
	return is_burning(i) or health_fraction(i) < 0.999


func hold_time(i: int) -> float:
	return data.extinguish_time if is_burning(i) else data.repair_time


func hold_prompt(i: int) -> String:
	if is_burning(i):
		return "put out the fire in engine %d" % (i + 1)
	return "repair engine %d (%d%%)" % [i + 1, int(round(health_fraction(i) * 100.0))]


func hold_done(i: int) -> void:
	if multiplayer.is_server():
		_server_work(i)
	else:
		_rpc_work.rpc_id(1, i)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_work(i: int) -> void:
	if multiplayer.is_server():
		_server_work(i)


func _server_work(i: int) -> void:
	if i < 0 or i >= sim.count():
		return
	if sim.burning[i] != 0:
		sim.extinguish(i)
	else:
		sim.repair(i)
	_publish()


func _publish() -> void:
	if sim.health != net_health:
		net_health = sim.health.duplicate()
	if sim.burning != net_burning:
		net_burning = sim.burning.duplicate()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or sim == null:
		return
	sim.step(delta)
	var engines := game.ship_controller.engines
	for i: int in sim.count():
		engines.power[i] = sim.power(i)
	_publish()


func _process(delta: float) -> void:
	_time += delta
	for i: int in _fires.size():
		var burning := is_burning(i)
		for ps: Node in _fires[i].get_children():
			(ps as CPUParticles3D).emitting = burning
		for ps: Node in _smokes[i].get_children():
			(ps as CPUParticles3D).emitting = burning or health_fraction(i) < 0.5
		_lights[i].visible = burning
		if burning:
			_lights[i].light_energy = 1.0 + 0.3 * sin(_time * 23.0 + float(i)) + 0.2 * sin(_time * 7.0)
