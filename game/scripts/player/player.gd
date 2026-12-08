class_name Player
extends CharacterBody3D

## First-person crew member, simulated in ship space (the interior never moves).
## The owning peer simulates its own movement; position and look replicate to everyone else.
## M0 shortcut: movement is owner-authoritative. Host reconciliation comes later (IMPLEMENTATION.md §6).

const GRAVITY := 9.81
const KILL_Y := -60.0
const LOOK_DOWN_PITCH := -0.35

## DESIGN.md §5.1: a jog of 6.6 ft/s (2 m/s) is the reference pace along the keel.
@export var walk_speed: float = 2.0
@export var sprint_speed: float = 3.5
@export var climb_speed: float = 1.6
@export var jump_velocity: float = 3.2
@export var mouse_sensitivity: float = 0.0025

var peer_id: int = 1
var respawn_position: Vector3 = Vector3.ZERO
## Test hook: walk forward without input (used by the network autotest).
var debug_autowalk: bool = false
var head: Node3D
var camera: Camera3D
var body_mesh: MeshInstance3D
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

	set_multiplayer_authority(p_peer_id, true)


func _ready() -> void:
	var local := is_multiplayer_authority()
	camera.current = local
	body_mesh.visible = not local
	if local and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * mouse_sensitivity, -1.5, 1.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if debug_autowalk:
		input = Vector2(0.0, -1.0)
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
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
				velocity.y = jump_velocity
			elif not _ladders.is_empty() and input.y < 0.0 and not looking_down and _facing_ladder():
				velocity.y = climb_speed
		else:
			velocity.y -= GRAVITY * delta
	move_and_slide()

	if position.y < KILL_Y:
		respawn()


## On a ladder: W climbs (or descends when looking down), S does the opposite. No gravity.
func _climb(input: Vector2, wish: Vector3, speed: float, looking_down: bool) -> void:
	var vertical := -input.y * climb_speed
	if looking_down:
		vertical = -vertical
	velocity = Vector3(wish.x * speed * 0.5, vertical, wish.z * speed * 0.5)
	if Input.is_action_just_pressed("jump"):
		velocity = -_ladder_facing() * 2.0 + Vector3.UP


func _facing_ladder() -> bool:
	return (-transform.basis.z).dot(_ladder_facing()) > 0.5


func _ladder_facing() -> Vector3:
	if _ladders.is_empty():
		return Vector3.ZERO
	return _ladders[_ladders.size() - 1].get_meta(&"facing", Vector3.ZERO)


func ladder_entered(area: Area3D) -> void:
	if not _ladders.has(area):
		_ladders.append(area)


func ladder_exited(area: Area3D) -> void:
	_ladders.erase(area)


func respawn() -> void:
	position = respawn_position
	velocity = Vector3.ZERO
