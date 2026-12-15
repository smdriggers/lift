class_name CloudLayer
extends MeshInstance3D

## The volumetric cloud layer (IMPLEMENTATION.md §15, clouds): a full-screen quad running
## clouds.gdshader, which raymarches the cloud slab in world space. Visual only. The clouds drift
## with the level's wind (ShipController.net_wind); the drift is local to each peer.

var ship: ShipController
var _mat: ShaderMaterial
var _wind := Vector2.ZERO


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad
	custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/clouds.gdshader")
	_mat.render_priority = -100  # before the glass and other transparents
	_mat.set_shader_parameter("shape_noise", _noise_3d(FastNoiseLite.TYPE_PERLIN, 64, 3.0, 5, false))
	_mat.set_shader_parameter("detail_noise", _noise_3d(FastNoiseLite.TYPE_CELLULAR, 32, 4.0, 3, true))
	_mat.set_shader_parameter("weather_map", _noise_2d())
	material_override = _mat
	# No cloud inside the envelope: size the shader's hull from the ship's outline.
	var z_nose := 0.0
	var z_tail := 0.0
	var z := -ShipDims.LENGTH
	while z < ShipDims.LENGTH:
		if ShipDims.hull_radius(z) > 0.5:
			z_nose = minf(z_nose, z)
			z_tail = maxf(z_tail, z)
		z += 0.5
	_mat.set_shader_parameter("hull_centre", Vector3(0.0, ShipDims.AXIS_Y, (z_nose + z_tail) * 0.5))
	_mat.set_shader_parameter("hull_size", Vector2(ShipDims.RADIUS + 0.3, (z_tail - z_nose) * 0.5 + 0.3))


func _noise_3d(kind: FastNoiseLite.NoiseType, size: int, freq: float, octaves: int, invert: bool) -> NoiseTexture3D:
	var n := FastNoiseLite.new()
	n.noise_type = kind
	n.seed = 4242 + size
	n.frequency = freq / float(size)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	var tex := NoiseTexture3D.new()
	tex.width = size
	tex.height = size
	tex.depth = size
	tex.seamless = true
	tex.invert = invert
	tex.normalize = true
	tex.noise = n
	return tex


func _noise_2d() -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 77
	n.frequency = 3.0 / 256.0
	n.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.normalize = true
	tex.noise = n
	return tex


func apply(l: SkyLighting) -> void:
	_mat.set_shader_parameter("cloud_base", l.cloud_base)
	_mat.set_shader_parameter("cloud_top", l.cloud_top)
	_mat.set_shader_parameter("coverage", l.cloud_coverage)
	_mat.set_shader_parameter("density", l.cloud_density)
	_mat.set_shader_parameter("darkness", l.cloud_darkness)
	_mat.set_shader_parameter("light_dir", l.light_dir)
	_mat.set_shader_parameter("light_color", l.light_color)
	_mat.set_shader_parameter("light_energy", l.light_energy)
	_mat.set_shader_parameter("ambient_color", l.cloud_ambient)
	_mat.set_shader_parameter("horizon_color", l.horizon)


## Where the scene sits in the world, for a scene with no ShipController (the mooring backdrop
## is in world space: identity). In play the ship's pose sets it every frame.
func set_scene_to_world(t: Transform3D) -> void:
	_mat.set_shader_parameter("scene_to_world", t)


## A lightning strike lights the cloud round world point `pos` (set_flash drives it).
func flash_at(pos: Vector3) -> void:
	_mat.set_shader_parameter("flash_pos", pos)


func set_flash(v: float) -> void:
	_mat.set_shader_parameter("flash", v)


func _process(delta: float) -> void:
	# The shader samples at p + wind_offset, so a pattern carried along the wind needs the offset
	# to run against it.
	if ship != null:
		_wind -= Vector2(ship.net_wind.x, ship.net_wind.z) * delta
	_mat.set_shader_parameter("wind_offset", _wind)
	if ship != null:
		_mat.set_shader_parameter("scene_to_world", ship.display_pose)
