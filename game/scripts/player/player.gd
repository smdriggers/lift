class_name Player
extends CharacterBody3D

## First-person crew member, simulated in ship space (the interior never moves).
## The owning peer simulates its own movement; position and look replicate to everyone else.
## M0 shortcut: movement is owner-authoritative. Host reconciliation comes later (IMPLEMENTATION.md §6).
##
## Stations: look at one and press E to take it; E again to leave. While operating, movement
## keys go to the station, and the view may switch to the station's camera (turrets).

const GRAVITY := 9.81
const KILL_Y := -60.0
const LOOK_DOWN_PITCH := -0.35
const INTERACT_RANGE := 2.3

@export var mouse_sensitivity: float = 0.0025

var peer_id: int = 1
## Where this crew member respawns after being killed: the keel, amidships.
var respawn_position: Vector3 = Vector3.ZERO
var data: PlayerData
var vitals: PlayerVitals
## Test hook: walk forward without input (used by the network autotest).
var debug_autowalk: bool = false
var head: Node3D
var camera: Camera3D
var body_mesh: MeshInstance3D
## The station this (local) player is operating, if any.
var station: Station = null
## The station under the crosshair, if any (local player only).
var focus: Station = null
## The hold-E job under the crosshair (a gas-cell hole, an engine fire...), or null (local player only).
## Colliders carry meta "hold" (a node with hold_prompt/hold_time/hold_done/hold_available) and "hold_id".
var focus_hold: Node = null
var focus_hold_id: int = -1
## Seconds E has been held on the focused job.
var hold_progress: float = 0.0
## Debug: behave as if E were held (autotests).
var debug_hold_interact: bool = false
var _ladders: Array[Area3D] = []


## Builds the player. Called by the spawner on every peer before the node enters the tree.
func setup(p_peer_id: int, spawn: Vector3, yaw: float) -> void:
	peer_id = p_peer_id
	name = str(p_peer_id)
	respawn_position = spawn
	position = spawn
	rotation.y = yaw
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)

	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.75
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, 0.875, 0.0)
	add_child(cs)

	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	body_mesh = MeshInstance3D.new()
	body_mesh.mesh = capsule
	body_mesh.position = Vector3(0.0, 0.875, 0.0)
	body_mesh.material_override = GreyboxBuilder.make_material(Color.from_hsv(fmod(float(p_peer_id) * 0.618, 1.0), 0.55, 0.85), 0.0, 0.7)
	add_child(body_mesh)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 1.6, 0.0)
	add_child(head)
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 20000.0
	camera.fov = 75.0
	head.add_child(camera)

	var cfg := SceneReplicationConfig.new()
	for path: NodePath in [NodePath(".:position"), NodePath(".:rotation"), NodePath("Head:rotation")]:
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)

	data = PlayerData.new()
	vitals = PlayerVitals.new(self, data)
	add_child(vitals)
	vitals.died.connect(_on_died)
	vitals.revived.connect(_on_revived)

	set_multiplayer_authority(p_peer_id, true)
	# Health is decided by the host.
	vitals.set_multiplayer_authority(1, true)


func _ready() -> void:
	var local := is_multiplayer_authority()
	camera.current = local
	body_mesh.visible = not local
	if local and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Stations -------------------------------------------------------------------

func attach_station(s: Station) -> void:
	station = s
	velocity = Vector3.ZERO
	var stand := s.stand_transform()
	position = stand.origin
	rotation.y = stand.basis.get_euler().y
	head.rotation.x = 0.0
	var cam := s.get_view_camera()
	_take_view(cam if cam != null else camera)
	s.local_entered()


func detach_station() -> void:
	var s := station
	station = null
	_take_view(camera)
	if s != null:
		s.local_exited()


## Make `cam` the view, unless the F2 orbit camera is up: then it stays, and F2 comes back to
## whatever view the player has by then (DebugTools.toggle_orbit).
func _take_view(cam: Camera3D) -> void:
	var g := get_tree().get_first_node_in_group("game") as Game if is_inside_tree() else null
	if g != null and g.debug_tools != null and g.debug_tools.orbiting():
		return
	cam.current = true


# --- Input ----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or vitals.dead:
		return
	if event.is_action_pressed("interact"):
		if station != null:
			station.request_leave()
		elif focus != null:
			focus.request_enter()
		return
	if station != null and station.local_input(event):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * mouse_sensitivity, -1.5, 1.5)
	elif event.is_action_pressed("ui_cancel"):
		var g := get_tree().get_first_node_in_group("game") as Game
		if g != null and g.pause_menu != null:
			g.pause_menu.open()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if vitals.dead:
		focus = null
		focus_hold = null
		hold_progress = 0.0
		return
	if station != null:
		focus = null
		station.local_physics(delta)
		return
	_update_focus()
	_update_hold(delta)

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if debug_autowalk:
		input = Vector2(0.0, -1.0)
	var speed := data.sprint_speed if Input.is_action_pressed("sprint") else data.walk_speed
	var wish := transform.basis * Vector3(input.x, 0.0, input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var looking_down := head.rotation.x < LOOK_DOWN_PITCH

	if not _ladders.is_empty() and not is_on_floor():
		_climb(input, wish, speed, looking_down)
	else:
		velocity.x = wish.x * speed
		velocity.z = wish.z * speed
		if is_on_floor():
			velocity.y = 0.0
			if Input.is_action_just_pressed("jump"):
				velocity.y = data.jump_velocity
			elif not _ladders.is_empty() and input.y < 0.0 and not looking_down and _facing_ladder():
				velocity.y = data.climb_speed
		else:
			velocity.y -= GRAVITY * delta
	move_and_slide()

	if position.y < KILL_Y:
		respawn()


func _update_focus() -> void:
	focus = null
	var prev_hold := focus_hold
	var prev_id := focus_hold_id
	focus_hold = null
	focus_hold_id = -1
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * INTERACT_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to, Station.INTERACT_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider := hit["collider"] as Node
		if collider != null and collider.has_meta(&"station"):
			var s := collider.get_meta(&"station") as Station
			if s != null and s.occupant <= 0:
				# A damaged station is repaired (hold E) before it can be used again.
				if s.has_method(&"hold_available") and s.call(&"hold_available", 0):
					focus_hold = s
					focus_hold_id = 0
				else:
					focus = s
		elif collider != null and collider.has_meta(&"hold"):
			var h := collider.get_meta(&"hold") as Node
			var id := int(collider.get_meta(&"hold_id", 0))
			if h != null and h.call(&"hold_available", id):
				focus_hold = h
				focus_hold_id = id
	if focus_hold != prev_hold or focus_hold_id != prev_id:
		hold_progress = 0.0


## Hold E on a job (patch a hole, fight a fire, repair an engine) until it's done.
func _update_hold(delta: float) -> void:
	var holding := Input.is_action_pressed("interact") or debug_hold_interact
	if focus_hold == null or not holding:
		hold_progress = 0.0
		return
	hold_progress += delta
	if hold_progress >= float(focus_hold.call(&"hold_time", focus_hold_id)):
		focus_hold.call(&"hold_done", focus_hold_id)
		hold_progress = 0.0


## HUD text for the focused job: its prompt and a progress bar.
func hold_text() -> String:
	if focus_hold == null:
		return ""
	var t := maxf(float(focus_hold.call(&"hold_time", focus_hold_id)), 0.01)
	var bar := int(clampf(hold_progress / t, 0.0, 1.0) * 20.0)
	return "Hold E  %s   [%s%s]" % [focus_hold.call(&"hold_prompt", focus_hold_id), "#".repeat(bar), "-".repeat(20 - bar)]

## On a ladder: W climbs (or descends when looking down), S does the opposite. No gravity.
func _climb(input: Vector2, wish: Vector3, speed: float, looking_down: bool) -> void:
	var vertical := -input.y * data.climb_speed
	if looking_down:
		vertical = -vertical
	var horizontal := Vector3(wish.x, 0.0, wish.z) * speed * 0.5
	# Pushing towards the rungs only climbs, unless we're at the top and stepping off.
	var facing := _ladder_facing()
	var area := _ladders[_ladders.size() - 1]
	var near_top := position.y >= (area as Ladder).top - 1.15
	var along := horizontal.dot(facing)
	if along > 0.0 and not near_top:
		horizontal -= facing * along
	velocity = Vector3(horizontal.x, vertical, horizontal.z)
	if Input.is_action_just_pressed("jump"):
		velocity = -_ladder_facing() * 2.0 + Vector3.UP


func _facing_ladder() -> bool:
	return (-transform.basis.z).dot(_ladder_facing()) > 0.5


func _ladder_facing() -> Vector3:
	if _ladders.is_empty():
		return Vector3.ZERO
	return (_ladders[_ladders.size() - 1] as Ladder).facing


func ladder_entered(area: Area3D) -> void:
	if not _ladders.has(area):
		_ladders.append(area)


func ladder_count() -> int:
	return _ladders.size()


func ladder_exited(area: Area3D) -> void:
	_ladders.erase(area)


func is_dead() -> bool:
	return vitals.dead


## Ship-space centres of the body's hit spheres.
func hit_centres() -> Array[Vector3]:
	return [position + Vector3(0.0, 0.45, 0.0), position + Vector3(0.0, 1.05, 0.0), position + Vector3(0.0, 1.55, 0.0)]


func _on_died() -> void:
	body_mesh.visible = false
	if is_multiplayer_authority():
		# Slump: look down at the deck until respawn.
		head.rotation.x = -1.2


func _on_revived() -> void:
	body_mesh.visible = not is_multiplayer_authority()
	if is_multiplayer_authority():
		if station != null:
			detach_station()
		head.rotation.x = 0.0
		respawn()


func respawn() -> void:
	position = respawn_position
	velocity = Vector3.ZERO
