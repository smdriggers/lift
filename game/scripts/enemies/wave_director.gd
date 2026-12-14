class_name WaveDirector
extends Node

## Host-only: sends the level's fighters (IMPLEMENTATION.md §4.7):
## - its timed waves, the FighterWave nodes under its "Waves" node, in order. Each comes its
##   `delay` after the one before it is shot down. After the last wave there are no more.
## - its airfields, the FighterBase nodes on its islands (DESIGN.md §7.4): each scrambles a
##   squadron from its island when the ship comes within range (FighterBaseSim), until it's spent
##   or its airfield has been bombed.

var game: Game
var enabled: bool = true
## The level's waves (TestWorld.waves()), the same on every peer.
var plan: Array[FighterWave] = []
## Host: one FighterBaseSim per airfield (TestWorld.bases order).
var bases: Array[FighterBaseSim] = []
## Host: the fighter ids each airfield has sent, for counting its squadron down.
var _base_fighters: Array = []

# Replicated host -> clients (for the HUD).
var net_wave: int = 0
var net_alive: int = 0
## Airfields still able to send fighters.
var net_bases_active: int = 0

var _cooldown: float = -1.0
var _next_id: int = 1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_wave", "net_alive", "net_bases_active"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


## Host: set up the level's airfields.
func setup_bases(world: TestWorld) -> void:
	bases.clear()
	_base_fighters.clear()
	for b: FighterBase in world.bases:
		bases.append(b.sim())
		_base_fighters.append([])
	net_bases_active = bases.size()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not enabled:
		return
	var alive := game.alive_fighters()
	net_alive = alive.size()
	_step_bases(delta, alive)
	if net_alive > 0 or net_wave >= plan.size():
		return
	if _cooldown < 0.0:
		_cooldown = plan[net_wave].delay
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = -1.0
		_spawn_wave(plan[net_wave])


func _step_bases(delta: float, alive: Array[Fighter]) -> void:
	var w := game.world
	var ship_pos := game.ship_controller.display_pose.origin
	var alive_ids := {}
	for f: Fighter in alive:
		alive_ids[f.fighter_id] = true
	var active := 0
	for i: int in bases.size():
		var sim := bases[i]
		var t := w.base_targets[i]
		if t >= 0 and t < game.net_targets_struck.size() and game.net_targets_struck[t] != 0 and not sim.knocked_out:
			sim.knocked_out = true
			print("[combat] airfield %d knocked out" % (i + 1))
		var ids: Array = (_base_fighters[i] as Array).filter(func(id: int) -> bool: return alive_ids.has(id))
		_base_fighters[i] = ids
		var at := w.base_positions[i]
		var n := sim.step(delta, Vector2(at.x - ship_pos.x, at.z - ship_pos.z).length(), ids.size())
		if n > 0:
			_scramble(i, at, n)
		if sim.active():
			active += 1
	net_bases_active = active


## Host: n fighters take off from airfield i at world point `at`, climbing towards the ship.
func _scramble(i: int, at: Vector3, n: int) -> void:
	var ship_pos := game.ship_controller.display_pose.origin
	var to_ship := ship_pos - at
	var yaw := atan2(-to_ship.x, -to_ship.z)
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	for k: int in n:
		var pos := at + Vector3(0.0, 60.0 + 15.0 * k, 0.0) + side * (40.0 * (float(k) - 0.5 * float(n - 1)))
		game.spawn_fighter(_next_id, pos, yaw, _rng.randi())
		(_base_fighters[i] as Array).append(_next_id)
		_next_id += 1
	net_alive += n
	print("[combat] airfield %d scrambles %d fighters (squadron %d of %d)" % [i + 1, n, bases[i].launched, bases[i].sorties])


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
