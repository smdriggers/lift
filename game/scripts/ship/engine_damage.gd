class_name EngineDamage
extends Node3D

## Engine damage, fire and repair in the four engine gondolas (DESIGN.md §8 [Proposed]).
## Lives in ship space. The host owns the EngineDamageSim, feeds each engine's power to EngineSim
## and replicates health and fires. Crew fight a fire and repair the engine by holding E on the
## engine block.

const FIRE_COLOR := Color(1.0, 0.45, 0.12)

var game: Game
var data: EngineDamageData
## Host only.
var sim: EngineDamageSim

# Replicated host -> clients, one entry per gondola.
var net_health: PackedFloat32Array = PackedFloat32Array()
var net_burning: PackedByteArray = PackedByteArray()

var _fires: Array[CPUParticles3D] = []
var _smokes: Array[CPUParticles3D] = []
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
		_build_engine(i)


## Ship-space centre of gondola i's engine block (matches ShipGreybox._build_engine_gondolas).
func engine_block_centre(i: int) -> Vector3:
	var c := game.ship.gondola_centre(i)
	var side: float = (ShipGreybox.ENGINE_GONDOLAS[i] as Vector2).x
	return Vector3(c.x + side * 0.55, c.y - ShipGreybox.GONDOLA_HALF.y + 0.6, c.z + 0.2)


func _build_engine(i: int) -> void:
	var p := engine_block_centre(i)
	# Hold-E target: the whole engine block.
	var area := Area3D.new()
	area.name = "EngineBlock_%d" % i
	area.collision_layer = Station.INTERACT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(&"hold", self)
	area.set_meta(&"hold_id", i)
	area.position = p
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.3, 3.1)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	# Fire on top of the block, smoke from a damaged engine, and the fire's glow.
	var fire := _particles(Vector3(0.8, 0.1, 2.6), FIRE_COLOR * 1.6, 0.6, 1.2, 40, true)
	fire.position = p + Vector3(0.0, 0.65, 0.0)
	add_child(fire)
	_fires.append(fire)
	var smoke := _particles(Vector3(0.8, 0.1, 2.0), Color(0.12, 0.11, 0.1, 0.7), 2.5, 0.9, 24, false)
	smoke.position = p + Vector3(0.0, 0.7, 0.0)
	add_child(smoke)
	_smokes.append(smoke)
	var light := OmniLight3D.new()
	light.light_color = FIRE_COLOR
	light.omni_range = 4.0
	light.position = p + Vector3(0.0, 1.0, 0.0)
	light.visible = false
	add_child(light)
	_lights.append(light)


func _particles(extents: Vector3, color: Color, life: float, rise: float, amount: int, additive: bool) -> CPUParticles3D:
	# A soft round puff rather than a hard square.
	var puff := Gradient.new()
	puff.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	puff.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = puff
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	quad.material = mat
	var ps := CPUParticles3D.new()
	ps.mesh = quad
	ps.amount = amount
	ps.lifetime = life
	ps.emitting = false
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = extents * 0.5
	ps.direction = Vector3.UP
	ps.spread = 15.0
	ps.gravity = Vector3(0.0, rise, 0.0)
	ps.initial_velocity_min = 0.2
	ps.initial_velocity_max = 0.6
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.r, color.g, color.b, 0.0))
	ps.color_ramp = ramp
	return ps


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
		_fires[i].emitting = burning
		_smokes[i].emitting = burning or health_fraction(i) < 0.5
		_lights[i].visible = burning
		if burning:
			_lights[i].light_energy = 1.0 + 0.3 * sin(_time * 23.0 + float(i)) + 0.2 * sin(_time * 7.0)
