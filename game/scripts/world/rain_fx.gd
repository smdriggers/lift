class_name RainFx
extends MultiMeshInstance3D

## Rain (IMPLEMENTATION.md §15, weather). A field of thin streaks in a box round the camera,
## animated on the GPU (rain.gdshader). It lives in ship space, like the camera, and the streaks
## move at the rain's velocity relative to the ship: the air's own motion (wind and the fall)
## minus the ship's, turned into ship space, so a fast ship drags the rain back past the windows
## and a turn swings it round. Streaks inside the envelope and the cabins are hidden in the
## shader, so only the view outside is wet. It rains when the storm is up (the level's `storm`);
## the heavier the storm, the more there is. Visual only and local to each peer.

const COUNT := 5000
const BOX := 44.0
## How fast a raindrop falls through still air (m/s).
const FALL_SPEED := 9.0
## The storm level at which rain starts and where it's at its heaviest.
const STORM_START := 0.2
const STORM_FULL := 0.75

var game: Game
var _mat: ShaderMaterial
var _drift := Vector3.ZERO
var _amount: float = 0.0


func setup(p_game: Game) -> void:
	game = p_game
	name = "Rain"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/rain.gdshader")
	_mat.render_priority = 10
	quad.material = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for i: int in COUNT:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf()) * BOX))
		# x: which share it belongs to (shown when below the rain's amount); y: its own variation.
		multimesh.set_instance_custom_data(i, Color(float(i) / float(COUNT), rng.randf(), 0.0, 0.0))
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The hull's envelope, as the clouds see it, and the cabins that stay dry.
	var z_nose := 0.0
	var z_tail := 0.0
	var z := -ShipDims.LENGTH
	while z < ShipDims.LENGTH:
		if ShipDims.hull_radius(z) > 0.5:
			z_nose = minf(z_nose, z)
			z_tail = maxf(z_tail, z)
		z += 0.5
	_mat.set_shader_parameter("box", BOX)
	_mat.set_shader_parameter("hull_centre", Vector3(0.0, ShipDims.AXIS_Y, (z_nose + z_tail) * 0.5))
	_mat.set_shader_parameter("hull_size", Vector2(ShipDims.RADIUS + 0.2, (z_tail - z_nose) * 0.5 + 0.2))
	var centres := PackedVector3Array()
	var halves := PackedVector3Array()
	var car_half := Vector3(ShipGreybox.CAR_HALF_WIDTH, ShipGreybox.CAR_HEIGHT * 0.5, ShipGreybox.CAR_HALF_LENGTH) + Vector3.ONE * 0.05
	centres.append(Vector3(0.0, game.ship.car_floor_y + ShipGreybox.CAR_HEIGHT * 0.5, game.ship.car_z))
	halves.append(car_half)
	for i: int in ShipGreybox.ENGINE_GONDOLAS.size():
		centres.append(game.ship.gondola_centre(i))
		halves.append(ShipGreybox.GONDOLA_HALF + Vector3.ONE * 0.05)
	_mat.set_shader_parameter("cabin_centre", centres)
	_mat.set_shader_parameter("cabin_half", halves)
	visible = false


func _process(delta: float) -> void:
	if game == null or game.ship_controller == null:
		return
	var storm := game.net_sky.z
	var want := clampf((storm - STORM_START) / (STORM_FULL - STORM_START), 0.0, 1.0)
	_amount = move_toward(_amount, want, delta * 0.25)
	visible = _amount > 0.01
	if not visible:
		return
	var sc := game.ship_controller
	# The rain's velocity past the ship, in ship space.
	var rel_world := sc.net_wind + Vector3(0.0, -FALL_SPEED, 0.0) - sc.net_velocity
	var rel := sc.display_pose.basis.inverse() * rel_world
	_drift = Vector3(fposmod(_drift.x + rel.x * delta, BOX), fposmod(_drift.y + rel.y * delta, BOX), fposmod(_drift.z + rel.z * delta, BOX))
	var speed := maxf(rel.length(), 0.001)
	_mat.set_shader_parameter("drift", _drift)
	_mat.set_shader_parameter("fall_dir", rel / speed)
	_mat.set_shader_parameter("streak_length", clampf(speed * 0.05, 0.8, 6.0))
	_mat.set_shader_parameter("amount", _amount)
	# Grey-blue, brighter by day; the lightning's flash isn't modelled here.
	var tone := lerpf(0.34, 0.85, ShipLamp.daylight)
	_mat.set_shader_parameter("color", Color(tone * 0.9, tone * 0.95, tone, lerpf(0.35, 0.6, _amount)))
