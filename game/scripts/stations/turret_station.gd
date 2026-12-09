class_name TurretStation
extends Station

## A crewed turret gun (DESIGN.md §7.2-7.3). The occupant aims with the mouse; the heavy mount
## slews after the aim. Rounds are physical (Ballistics) and inherit the ship's velocity.
## The occupant's peer fires and broadcasts rounds; the host applies damage.
## Ammo and heat are tracked by the occupant and reported to the host for the next gunner.
##
## Look: MG42/DP (perforated jacket, flared cone muzzle, stamped steel and wood).
## Size and handling: Browning M2 (big, spade grips, pintle mount, belt from an ammo box).

const AIM_SEND_INTERVAL := 0.05
const STATE_SEND_INTERVAL := 0.5
const ZOOM_FOV := 38.0
const NORMAL_FOV := 70.0
const MODEL_PATH := "res://assets/models/turret_gun.glb"

static var _model: PackedScene

var gun: GunData = GunData.new()
var ammo: int = 100
var heat: float = 0.0
## Replicated: the gun is jammed (the next gunner inherits it).
var jammed: bool = false
## Replicated, host-owned: the mount's health. At zero the gun is disabled.
var health: float = 100.0
## Mount angles relative to the station's forward (-Z), radians.
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0
## Test hook: aim and fire automatically at the nearest fighter (and clear jams).
var debug_autogun: bool = false
## Test hooks: hold the trigger / the charging handle.
var debug_trigger: bool = false
var debug_hold_reload: bool = false

var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _local_ammo: int = 100
var _local_heat: float = 0.0
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _overheated: bool = false
var _shots: int = 0
var _aim_send: float = 0.0
var _state_send: float = 0.0
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()
var _jam: GunJamSim

var _yaw_node: Node3D
var _pitch_node: Node3D
var _muzzle: Node3D
var _camera: Camera3D


static func make(p_name: String, p_display: String, p_gun: GunData = null) -> TurretStation:
	var s := TurretStation.new()
	s.name = p_name
	s.display_name = p_display
	if p_gun != null:
		s.gun = p_gun
		s._jam = GunJamSim.new(p_gun)
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.3, -0.2)
	interact_size = Vector3(0.8, 0.6, 1.6)
	stand_offset = Vector3(0.0, 0.0, 0.95)
	ammo = gun.ammo_per_box
	health = gun.max_health
	_rng.randomize()
	_jam = GunJamSim.new(gun)


func _build() -> void:
	_yaw_node = Node3D.new()
	_yaw_node.name = "Yaw"
	_yaw_node.position = Vector3(0.0, 1.3, 0.0)
	add_child(_yaw_node)
	_pitch_node = Node3D.new()
	_pitch_node.name = "Pitch"
	_yaw_node.add_child(_pitch_node)
	if not _attach_model():
		_build_greybox()
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0.0, 0.0, -2.0)
	_pitch_node.add_child(_muzzle)
	_camera = Camera3D.new()
	_camera.name = "SightCamera"
	_camera.position = Vector3(0.0, 0.34, 0.95)
	_camera.fov = NORMAL_FOV
	_camera.near = 0.05
	_camera.far = 20000.0
	_pitch_node.add_child(_camera)


## M7 art: blender/scripts/build_turret_gun.py exports the mount, yoke and gun about their own
## pivots (station origin, then the yaw pivot for both the yoke and the gun). Visual only.
func _attach_model() -> bool:
	if _model == null:
		if not ResourceLoader.exists(MODEL_PATH):
			return false
		_model = load(MODEL_PATH) as PackedScene
	var art := _model.instantiate() as Node3D
	var parents := {"Gun_mount": self as Node3D, "Gun_yaw": _yaw_node, "Gun_pitch": _pitch_node}
	for node: Node in art.find_children("*", "MeshInstance3D", true, false):
		var parent: Node3D = parents.get(String(node.name))
		if parent == null:
			continue
		node.get_parent().remove_child(node)
		node.owner = null
		(node as MeshInstance3D).transform = Transform3D.IDENTITY
		parent.add_child(node)
	art.free()
	return true


## The grey-box gun, used when the model hasn't been exported.
func _build_greybox() -> void:
	var steel := GreyboxBuilder.make_material(Color(0.2, 0.21, 0.22), 0.8, 0.4)
	var wood := GreyboxBuilder.make_material(Color(0.42, 0.27, 0.15), 0.0, 0.7)
	var olive := GreyboxBuilder.make_material(Color(0.32, 0.34, 0.24), 0.2, 0.7)
	# Pintle post.
	_mesh(self, _cyl(0.07, 0.07, 1.25), Vector3(0.0, 0.62, 0.0), Vector3.ZERO, steel)
	_mesh(_yaw_node, _box(Vector3(0.22, 0.12, 0.3)), Vector3(0.0, -0.02, 0.0), Vector3.ZERO, steel)
	# Receiver, perforated jacket (drawn as slotted segments), barrel, flared cone muzzle.
	_mesh(_pitch_node, _box(Vector3(0.2, 0.24, 0.9)), Vector3(0.0, 0.0, 0.05), Vector3.ZERO, steel)
	for i: int in 5:
		_mesh(_pitch_node, _cyl(0.085, 0.085, 0.14), Vector3(0.0, 0.0, -0.5 - 0.19 * float(i)), Vector3(PI * 0.5, 0.0, 0.0), steel)
	_mesh(_pitch_node, _cyl(0.035, 0.035, 1.4), Vector3(0.0, 0.0, -1.0), Vector3(PI * 0.5, 0.0, 0.0), steel)
	_mesh(_pitch_node, _cyl(0.035, 0.11, 0.3), Vector3(0.0, 0.0, -1.85), Vector3(-PI * 0.5, 0.0, 0.0), steel)
	# Spade grips and a wooden cheek piece.
	for gx: float in [-0.12, 0.12]:
		_mesh(_pitch_node, _box(Vector3(0.05, 0.16, 0.05)), Vector3(gx, -0.04, 0.6), Vector3.ZERO, wood)
	_mesh(_pitch_node, _box(Vector3(0.3, 0.03, 0.03)), Vector3(0.0, 0.03, 0.56), Vector3.ZERO, steel)
	# Ammo box on the left of the receiver.
	_mesh(_pitch_node, _box(Vector3(0.18, 0.26, 0.34)), Vector3(-0.22, -0.05, 0.0), Vector3.ZERO, olive)


func _mesh(parent: Node3D, m: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 12
	return c


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["ammo", "heat", "jammed", "health"])


func _apply(v: Variant) -> void:
	var d: Dictionary = v
	ammo = int(d.get("ammo", ammo))
	heat = float(d.get("heat", heat))
	jammed = bool(d.get("jammed", jammed))


func _process(_delta: float) -> void:
	_yaw_node.rotation.y = aim_yaw
	_pitch_node.rotation.x = aim_pitch


func get_view_camera() -> Camera3D:
	return _camera


func local_entered() -> void:
	_local_ammo = ammo
	_local_heat = heat
	_target_yaw = aim_yaw
	_target_pitch = aim_pitch
	_reload_left = 0.0
	_overheated = _local_heat >= 1.0
	_jam.jammed = jammed
	_jam.clear_progress = 0.0


func local_exited() -> void:
	_camera.fov = NORMAL_FOV
	_submit_state()


func _submit_state() -> void:
	var state := {"ammo": _local_ammo, "heat": _local_heat, "jammed": _jam.jammed}
	if occupant < 0 and multiplayer.is_server():
		_apply(state)
	else:
		submit(state)


func local_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var sens := 0.0022 * (_camera.fov / NORMAL_FOV)
		_target_yaw = _target_yaw - mm.relative.x * sens
		_target_pitch = _target_pitch - mm.relative.y * sens
		_clamp_targets()
		return true
	return false


func _clamp_targets() -> void:
	var lim := deg_to_rad(gun.yaw_limit_deg)
	_target_yaw = clampf(_target_yaw, -lim, lim)
	_target_pitch = clampf(_target_pitch, deg_to_rad(gun.pitch_min_deg), deg_to_rad(gun.pitch_max_deg))


func local_physics(delta: float) -> void:
	if debug_autogun:
		_autogun()
	_camera.fov = lerpf(_camera.fov, ZOOM_FOV if Input.is_action_pressed("aim") else NORMAL_FOV, 1.0 - exp(-12.0 * delta))
	var trigger := Input.is_action_pressed("fire") or debug_trigger or (debug_autogun and _autogun_on_target)
	var holding := Input.is_action_pressed("reload") or debug_hold_reload or debug_autogun
	_gun_step(delta, trigger, holding, Input.is_action_just_pressed("reload"), debug_autogun)
	_shake = maxf(0.0, _shake - delta * 6.0)
	_camera.h_offset = _rng.randf_range(-1.0, 1.0) * 0.012 * _shake
	_camera.v_offset = _rng.randf_range(-1.0, 1.0) * 0.012 * _shake


## The gun itself, for whoever crews it: slew, cool, clear jams, reload, fire, report.
func _gun_step(delta: float, trigger: bool, holding: bool, reload_pressed: bool, auto_reload: bool) -> void:
	var slew := deg_to_rad(gun.slew_rate_deg) * delta
	aim_yaw = move_toward(aim_yaw, _target_yaw, slew)
	aim_pitch = move_toward(aim_pitch, _target_pitch, slew)
	_process(delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	_local_heat = maxf(0.0, _local_heat - gun.cooling_per_second * delta)
	if _overheated and _local_heat <= gun.overheat_recover:
		_overheated = false

	if _jam.jammed:
		# R works the charging handle instead of reloading.
		if _jam.work(delta, holding):
			_submit_state()
	elif _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_local_ammo = gun.ammo_per_box
	elif reload_pressed and _local_ammo < gun.ammo_per_box:
		_reload_left = gun.reload_time

	while trigger and not is_disabled() and _cooldown <= 0.0 and _reload_left <= 0.0 and not _overheated and _local_ammo > 0 and not _jam.jammed:
		_fire_round()
		_cooldown += 1.0 / gun.rate_of_fire
		if _jam.after_shot(_local_heat, _rng.randf()):
			_submit_state()
	if _local_ammo == 0 and _reload_left <= 0.0 and auto_reload:
		_reload_left = gun.reload_time

	_aim_send -= delta
	if _aim_send <= 0.0:
		_aim_send = AIM_SEND_INTERVAL
		_rpc_aim.rpc(aim_yaw, aim_pitch)
	_state_send -= delta
	if _state_send <= 0.0:
		_state_send = STATE_SEND_INTERVAL
		_submit_state()


func _fire_round() -> void:
	var g := game()
	var pose := g.ship_controller.display_pose
	var dir_ship := Ballistics.disperse(-_muzzle.global_transform.basis.z, gun.dispersion_deg, _rng)
	var pos_w := pose * _muzzle.global_position
	var vel_w := ShipFrame.muzzle_velocity_world(pose, g.ship_controller.net_velocity, dir_ship, gun.muzzle_velocity)
	_shots += 1
	g.projectiles.fire(pos_w, vel_w, ProjectileManager.TEAM_SHIP, _shots % gun.tracer_interval == 0, gun.damage, gun.drag, gun.lifetime)
	g.fx.flash(pos_w)
	_local_ammo -= 1
	_local_heat += gun.heat_per_shot
	if _local_heat >= 1.0:
		_local_heat = 1.0
		_overheated = true
	_shake = minf(1.0, _shake + 0.35)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_aim(yaw: float, pitch: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender == occupant or (sender == 1 and occupant < 0):
		aim_yaw = yaw
		aim_pitch = pitch


# --- Aiming helpers (auto-gunner now, AI gunners in M4) ---------------------------

var _autogun_on_target: bool = false


## Sets the mount target to hit a world-space target; returns the angular error in degrees.
func aim_at_world(target_pos: Vector3, target_vel: Vector3) -> float:
	var g := game()
	var pose := g.ship_controller.display_pose
	var muzzle_w := pose * _muzzle.global_position
	var dir_w := Ballistics.lead_direction(muzzle_w, g.ship_controller.net_velocity, target_pos, target_vel, gun.muzzle_velocity, gun.drag)
	var dir_local := global_transform.basis.inverse() * ShipFrame.world_to_ship_dir(pose, dir_w)
	_target_yaw = atan2(-dir_local.x, -dir_local.z)
	_target_pitch = asin(clampf(dir_local.y, -1.0, 1.0))
	_clamp_targets()
	var current := -_muzzle.global_transform.basis.z
	return rad_to_deg(current.angle_to(ShipFrame.world_to_ship_dir(pose, dir_w)))


func _autogun() -> void:
	_autogun_on_target = false
	var g := game()
	var best: Fighter = null
	var best_d := 1100.0
	var me := g.ship_controller.display_pose.origin
	for f: Fighter in g.alive_fighters():
		var d := f.position.distance_to(me)
		if d < best_d:
			best_d = d
			best = f
	if best != null:
		_autogun_on_target = aim_at_world(best.position, best.velocity) < 1.0


# --- AI gunner (host) ----------------------------------------------------------------

var _bot_offset: Vector3 = Vector3.ZERO
var _bot_retarget: float = 0.0
var _bot_target: Fighter = null


func _occupant_changed(previous: int, current: int) -> void:
	var host := is_inside_tree() and multiplayer.is_server()
	# A bot hands the gun over as it is, before a host player picks it up (in super).
	if host and previous < 0:
		_apply({"ammo": _local_ammo, "heat": _local_heat, "jammed": _jam.jammed})
	super(previous, current)
	if host and current < 0:
		local_entered() # the bot picks up the gun as it was left
		_bot_target = null


func _physics_process(delta: float) -> void:
	if occupant >= 0 or not multiplayer.is_server():
		return
	if _crew_data == null:
		_crew_data = CrewData.new()
	if is_disabled():
		# A bot gunner repairs its own shot-out mount, at a player's pace.
		_autogun_on_target = false
		_bot_repair += delta
		if _bot_repair >= gun.repair_time:
			_bot_repair = 0.0
			_server_repair()
		return
	_bot_repair = 0.0
	_bot_aim(delta, _crew_data)
	_gun_step(delta, _autogun_on_target, true, false, true)


var _crew_data: CrewData = null
var _bot_repair: float = 0.0


## An AI gunner picks the nearest fighter in range and leads it, with a lead error that it
## re-rolls every few seconds: worse than a good human gunner (DESIGN.md §4.4).
func _bot_aim(delta: float, crew: CrewData) -> void:
	_autogun_on_target = false
	var g := game()
	var me := g.ship_controller.display_pose * global_position
	_bot_retarget -= delta
	if _bot_target == null or _bot_target.is_down() or not is_instance_valid(_bot_target) or _bot_retarget <= 0.0:
		_bot_retarget = crew.gunner_retarget_time
		_bot_target = null
		var best_d := crew.gunner_range
		for f: Fighter in g.alive_fighters():
			var d := f.position.distance_to(me)
			if d < best_d:
				best_d = d
				_bot_target = f
		var err := deg_to_rad(crew.gunner_aim_error_deg)
		_bot_offset = Vector3(_rng.randfn(0.0, err), _rng.randfn(0.0, err), _rng.randfn(0.0, err))
	if _bot_target == null:
		return
	var d := _bot_target.position.distance_to(me)
	var miss := _bot_offset * d
	_autogun_on_target = aim_at_world(_bot_target.position + miss, _bot_target.velocity) < crew.gunner_fire_cone_deg


func hud_text() -> String:
	var status := ""
	if is_disabled():
		status = "   DISABLED - leave and repair it at the mount"
	elif _jam.jammed:
		var bar := int(clampf(_jam.clear_progress / gun.jam_clear_time, 0.0, 1.0) * 10.0)
		status = "   JAMMED - hold R to clear [%s%s]" % ["#".repeat(bar), "-".repeat(10 - bar)]
	elif _reload_left > 0.0:
		status = "   RELOADING %.1fs" % _reload_left
	elif _overheated:
		status = "   OVERHEATED"
	elif _local_ammo == 0:
		status = "   EMPTY - press R"
	return "%s   ammo %d/%d   heat %d%%%s   [LMB fire, RMB zoom, R reload / clear jam]" % [
		display_name.capitalize(), _local_ammo, gun.ammo_per_box, int(_local_heat * 100.0), status]


func is_disabled() -> bool:
	return health <= 0.0


## Ship-space centre of the gun, for hits on the mount.
func mount_centre() -> Vector3:
	return _pitch_node.global_position if _pitch_node != null else global_position + Vector3(0.0, 1.3, 0.0)


## Host: an enemy round hit the mount.
func register_hit() -> void:
	if multiplayer.is_server():
		health = maxf(health - gun.damage_per_hit, 0.0)


# --- Hold-E job at the mount (Player._update_focus picks this over taking the station) ---

func hold_available(_id: int) -> bool:
	# Free, or crewed by an AI gunner (a player can lend a hand; DESIGN.md §8).
	return occupant <= 0 and health < gun.max_health - 0.001


func hold_time(_id: int) -> float:
	return gun.repair_time


func hold_prompt(_id: int) -> String:
	return "repair %s (%d%%)" % [display_name, int(round(health / gun.max_health * 100.0))]


func hold_done(_id: int) -> void:
	if multiplayer.is_server():
		_server_repair()
	else:
		_rpc_repair.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_repair() -> void:
	if multiplayer.is_server():
		_server_repair()


func _server_repair() -> void:
	if occupant <= 0:
		health = minf(health + gun.repair_amount, gun.max_health)


## The gun is jammed, as the local gunner sees it.
func local_jammed() -> bool:
	return _jam.jammed


func local_ammo() -> int:
	return _local_ammo


func muzzle_world_position() -> Vector3:
	return game().ship_controller.display_pose * _muzzle.global_position
