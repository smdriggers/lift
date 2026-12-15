class_name Fighter
extends Node3D

## Enemy fighter (DESIGN.md §7.4, IMPLEMENTATION.md §4.7). Lives under World/Enemies, so its
## transform is in WORLD space. The host flies it with an arcade flight model and a small state
## machine; clients smooth toward the replicated pose.
##
## Attack run: APPROACH a point off the ship -> ATTACK (lead the ship, strafe in a firing window)
## -> BREAK away -> APPROACH again. Damage is located: hit spheres for engine, pilot, fuselage,
## wings and tail.

enum State { APPROACH, ATTACK, BREAK, DOWN }

const CRUISE_SPEED := 75.0
const ATTACK_SPEED := 88.0
const TURN_RATE_DEG := 40.0
const FIRE_RANGE := 650.0
const FIRE_CONE_DEG := 5.0
const BREAK_RANGE := 170.0
const MAX_HP := 100.0
const MIN_ALTITUDE := 150.0
const SMOKE_INTERVAL := 0.06
const CLIENT_SMOOTHING := 12.0
const DOWN_LIFETIME := 16.0

## [name, offset (fighter local), radius, damage multiplier]
const HIT_PARTS := [
	["engine", Vector3(0.0, 0.0, -2.7), 0.75, 1.0],
	["pilot", Vector3(0.0, 0.45, -0.3), 0.45, 1.0],
	["fuselage", Vector3(0.0, 0.0, 0.9), 0.85, 1.0],
	["wing_l", Vector3(-3.2, 0.0, -0.6), 1.1, 0.6],
	["wing_r", Vector3(3.2, 0.0, -0.6), 1.1, 0.6],
	["tail", Vector3(0.0, 0.35, 3.4), 0.8, 0.6],
]
const BOUNDING_RADIUS := 6.0

var fighter_id: int = 0
var game: Game
var hp: float = MAX_HP
var state: State = State.APPROACH
var velocity: Vector3 = Vector3.ZERO
var gun: GunData = GunData.enemy_fighter_gun()

# Replicated host -> clients.
var net_position: Vector3 = Vector3.ZERO
var net_rotation: Quaternion = Quaternion.IDENTITY
var net_velocity: Vector3 = Vector3.ZERO
var net_burning: bool = false
var net_down: bool = false:
	set(value):
		if value and not net_down and is_inside_tree() and game != null:
			game.fx.explosion(position)
		net_down = value

var _rng := RandomNumberGenerator.new()
var _state_time: float = 0.0
var _approach_offset: Vector3 = Vector3.ZERO
var _aim_point_ship: Vector3 = Vector3.ZERO
var _break_dir: Vector3 = Vector3.FORWARD
var _cooldown: float = 0.0
var _gun_side: float = 1.0
var _bank: float = 0.0
var _spin: float = 0.0
var _down_time: float = 0.0
var _smoke_timer: float = 0.0
var _last_hitter: int = 0
var _prop: MeshInstance3D


## Called by the spawner on every peer before the node enters the tree.
func setup(p_game: Game, id: int, pos: Vector3, yaw: float, seed_value: int) -> void:
	game = p_game
	fighter_id = id
	name = "Fighter_%d" % id
	_rng.seed = seed_value
	position = pos
	basis = Basis(Vector3.UP, yaw)
	velocity = -basis.z * CRUISE_SPEED
	net_position = position
	net_rotation = basis.get_rotation_quaternion()
	net_velocity = velocity
	_build_visual()

	var cfg := SceneReplicationConfig.new()
	for prop: String in ["net_position", "net_rotation", "net_velocity"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop: String in ["net_burning", "net_down"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _build_visual() -> void:
	_prop = build_model(self, ENEMY_PAINT)


## The enemy's red.
const ENEMY_PAINT := Color(0.5, 0.16, 0.12)


## The fighter's look (box fuselage, wings, tail, canopy and a propeller disc), nose to -z, as
## children of `parent` in `paint`. Returns the propeller disc, to spin about its y. Also used by
## the friendly patrol planes over the mooring (MooringBackdrop).
static func build_model(parent: Node3D, paint_color: Color) -> MeshInstance3D:
	var paint := GreyboxBuilder.make_material(paint_color, 0.3, 0.6, true)
	var dark := GreyboxBuilder.make_material(Color(0.15, 0.15, 0.16), 0.5, 0.5, true)
	_part(parent, Vector3(1.1, 1.1, 7.6), Vector3(0.0, 0.0, 0.2), paint)     # fuselage
	_part(parent, Vector3(10.5, 0.16, 1.9), Vector3(0.0, -0.1, -0.6), paint) # wings
	_part(parent, Vector3(3.8, 0.12, 1.0), Vector3(0.0, 0.2, 3.5), paint)    # tailplane
	_part(parent, Vector3(0.12, 1.3, 1.1), Vector3(0.0, 0.85, 3.5), paint)   # fin
	_part(parent, Vector3(0.7, 0.5, 1.0), Vector3(0.0, 0.7, -0.4), dark)     # canopy
	var disc := CylinderMesh.new()
	disc.top_radius = 1.4
	disc.bottom_radius = 1.4
	disc.height = 0.03
	disc.radial_segments = 16
	var prop := MeshInstance3D.new()
	prop.mesh = disc
	prop.position = Vector3(0.0, 0.0, -3.95)
	prop.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	var prop_mat := GreyboxBuilder.make_material(Color(0.1, 0.1, 0.1, 0.35), 0.0, 1.0, true)
	prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	prop.material_override = prop_mat
	parent.add_child(prop)
	return prop


static func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _ready() -> void:
	if is_multiplayer_authority():
		_enter(State.APPROACH)


func is_down() -> bool:
	return net_down


# --- Host simulation --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_state_time += delta
	if net_down:
		_fall(delta)
	else:
		_fly(delta)
	net_position = position
	net_rotation = basis.get_rotation_quaternion()
	# Over the ground: flying, the wind carries it as well; falling, velocity already is.
	net_velocity = velocity if net_down else velocity + game.ship_controller.net_wind


func _enter(s: State) -> void:
	state = s
	_state_time = 0.0
	match s:
		State.APPROACH:
			var bearing := _rng.randf() * TAU
			var dist := _rng.randf_range(850.0, 1250.0)
			_approach_offset = Vector3(cos(bearing) * dist, _rng.randf_range(-180.0, 220.0), sin(bearing) * dist)
		State.ATTACK:
			# Aim at a point on the lower hull, somewhere along its length.
			var z := _rng.randf_range(-80.0, 70.0)
			var a := _rng.randf_range(PI * 1.15, PI * 1.85)
			var r := ShipDims.hull_radius(z) * 0.95
			_aim_point_ship = Vector3(cos(a) * r, ShipDims.AXIS_Y + sin(a) * r, z)
		State.BREAK:
			var fwd := -basis.z
			var turn := deg_to_rad(_rng.randf_range(55.0, 85.0)) * (1.0 if _rng.randf() < 0.5 else -1.0)
			_break_dir = (Basis(Vector3.UP, turn) * fwd + Vector3.UP * _rng.randf_range(0.1, 0.5)).normalized()


func _fly(delta: float) -> void:
	var sc := game.ship_controller
	var pose := sc.display_pose
	var ship_vel := sc.net_velocity
	# The fighter flies through the air (velocity); the wind carries it, like the ship.
	var wind := sc.net_wind
	var fwd := -basis.z
	var desired := fwd
	var speed := CRUISE_SPEED
	match state:
		State.APPROACH:
			var to := (pose.origin + _approach_offset) - position
			desired = to.normalized()
			# A fighter scrambled from a base far off keeps closing until it's near.
			if to.length() < 250.0 or (_state_time > 25.0 and to.length() < 2500.0):
				_enter(State.ATTACK)
		State.ATTACK:
			speed = ATTACK_SPEED
			var aim := pose * _aim_point_ship
			var dist := position.distance_to(aim)
			desired = Ballistics.lead_direction(position, velocity + wind, aim, ship_vel, gun.muzzle_velocity, gun.drag)
			if dist < FIRE_RANGE and rad_to_deg(fwd.angle_to(desired)) < FIRE_CONE_DEG:
				_fire(delta)
			if dist < BREAK_RANGE or _state_time > 22.0:
				_enter(State.BREAK)
		State.BREAK:
			desired = _break_dir
			if _state_time > 4.5:
				_enter(State.APPROACH)

	if net_burning:
		speed *= 0.65
		desired = (desired + Vector3.DOWN * 0.25).normalized()
		hp -= 4.0 * delta
		if hp <= 0.0:
			_kill(_last_hitter)
			return
	if position.y < MIN_ALTITUDE and not net_burning:
		desired = (desired + Vector3.UP * 0.8).normalized()
	# Never ram the ship: steer away when very close.
	var ship_local := ShipFrame.world_to_ship_point(pose, position)
	if absf(ship_local.z) < ShipDims.LENGTH * 0.55 and Vector2(ship_local.x, ship_local.y - ShipDims.AXIS_Y).length() < ShipDims.RADIUS + 25.0:
		desired = (desired + (position - (pose * Vector3(0.0, ShipDims.AXIS_Y, ship_local.z))).normalized() * 2.0).normalized()

	var max_turn := deg_to_rad(TURN_RATE_DEG) * delta
	var ang := fwd.angle_to(desired)
	var new_fwd := fwd
	if ang > 0.0001:
		new_fwd = fwd.slerp(desired, minf(1.0, max_turn / ang)).normalized()
	var target_bank := clampf(fwd.cross(desired).y * 4.0, -1.3, 1.3)
	_bank = lerpf(_bank, target_bank, 1.0 - exp(-3.0 * delta))
	velocity = new_fwd * speed
	position += (velocity + wind) * delta
	_orient(new_fwd, _bank)


func _orient(fwd: Vector3, bank: float) -> void:
	var up := Vector3.UP if absf(fwd.y) < 0.98 else Vector3.BACK
	basis = Basis.looking_at(fwd, up) * Basis(Vector3.BACK, bank)


func _fire(delta: float) -> void:
	_cooldown -= delta
	while _cooldown <= 0.0:
		_cooldown += 1.0 / gun.rate_of_fire
		_gun_side = -_gun_side
		var muzzle := position + basis * Vector3(_gun_side * 1.6, -0.1, -1.5)
		var dir := Ballistics.disperse(-basis.z, gun.dispersion_deg, _rng)
		var tracer := _rng.randi_range(0, gun.tracer_interval - 1) == 0
		game.projectiles.fire(muzzle, dir * gun.muzzle_velocity + velocity + game.ship_controller.net_wind, ProjectileManager.TEAM_ENEMY, tracer, gun.damage, gun.drag, gun.lifetime)


func _fall(delta: float) -> void:
	_down_time += delta
	# Falling, velocity is over the ground; the air drags it towards the wind's.
	var wind := game.ship_controller.net_wind
	velocity += Ballistics.GRAVITY * delta
	velocity = wind + (velocity - wind) * exp(-0.15 * delta)
	position += velocity * delta
	_spin += delta * 2.5
	var fwd := velocity.normalized()
	_orient(fwd, _spin)
	if _down_time > DOWN_LIFETIME or position.y < 0.0:
		queue_free()


## Host: a round from `shooter` hit part index `part`.
func apply_hit(part: int, damage: float, shooter: int) -> void:
	if net_down:
		return
	var info: Array = HIT_PARTS[part]
	_last_hitter = shooter
	hp -= damage * float(info[3])
	var part_name: String = info[0]
	if part_name == "engine" and _rng.randf() < 0.3:
		net_burning = true
	var killed := hp <= 0.0 or (part_name == "pilot" and _rng.randf() < 0.5)
	game.notify_hit(shooter, killed)
	if killed:
		_kill(shooter)


func _kill(shooter: int) -> void:
	if net_down:
		return
	net_down = true
	net_burning = true
	state = State.DOWN
	_down_time = 0.0
	game.register_kill(shooter)


# --- Every peer -------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_multiplayer_authority():
		var k := 1.0 - exp(-CLIENT_SMOOTHING * delta)
		position = position.lerp(net_position + net_velocity / CLIENT_SMOOTHING, k)
		basis = Basis(basis.get_rotation_quaternion().slerp(net_rotation, k))
		velocity = net_velocity
	_prop.rotation.y += delta * 40.0
	if net_burning:
		_smoke_timer -= delta
		if _smoke_timer <= 0.0:
			_smoke_timer = SMOKE_INTERVAL
			game.fx.smoke(position + basis * Vector3(0.0, 0.0, -2.0))


## Index into HIT_PARTS of the part the segment a->b hits (world space), or -1.
func hit_test(a: Vector3, b: Vector3) -> int:
	if net_down:
		return -1
	if not Ballistics.segment_hits_sphere(a, b, position, BOUNDING_RADIUS):
		return -1
	for i: int in HIT_PARTS.size():
		var info: Array = HIT_PARTS[i]
		var offset: Vector3 = info[1]
		var radius: float = info[2]
		if Ballistics.segment_hits_sphere(a, b, position + basis * offset, radius):
			return i
	return -1
