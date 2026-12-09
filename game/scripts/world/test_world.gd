class_name TestWorld
extends Node3D

## M0 test sky: floating islands, clouds, the sun and the fog floor, all in WORLD space.
## Each frame this node takes the inverse of the ship's pose, so the world moves around the
## static ship interior (IMPLEMENTATION.md §3.1). Deterministic (seeded) so every peer matches.

const FOG_FLOOR_Y := 0.0
## Five islands, each with a target ring (DESIGN.md §7.5), all within ISLAND_RANGE of the start.
const ISLAND_COUNT := 5
const ISLAND_RANGE := 4000.0
const CLOUD_COUNT := 110
const WORLD_HALF_EXTENT := 7000.0
const SEED := 1337

## Fog density when the camera is deep inside the fog floor (visibility near zero).
const IN_FOG_DENSITY := 0.12
const IN_FOG_DEPTH := 12.0

var ship: ShipController
var environment: Environment
var _base_fog_density: float = -1.0
## Island tops for bombs to strike: (x, top y, z, radius), world space.
var island_tops: Array[Vector4] = []
## Target rings painted on island tops: (x, y, z, radius), world space.
var targets: Array[Vector4] = []
var _target_marks: Array[Node3D] = []
var _struck_mat: StandardMaterial3D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_build_sun()
	_build_fog_floor()
	_build_islands(rng)
	_build_targets(BombData.new())
	_build_clouds(rng)


func _process(_delta: float) -> void:
	if ship == null:
		return
	var pose := ship.display_pose
	transform = ShipFrame.world_root_transform(pose)
	if environment != null:
		environment.sky_rotation = pose.basis.inverse().get_euler()
		# Height fog thickens toward the fog floor; fog_height is in scene (ship) space.
		environment.fog_height = (transform * Vector3(0.0, FOG_FLOOR_Y + 120.0, 0.0)).y
		# Inside the fog floor the view closes in.
		if _base_fog_density < 0.0:
			_base_fog_density = environment.fog_density
		var cam := get_viewport().get_camera_3d()
		var depth := 0.0
		if cam != null:
			depth = FOG_FLOOR_Y - (pose * cam.global_position).y
		var k := clampf(depth / IN_FOG_DEPTH, 0.0, 1.0)
		environment.fog_density = lerpf(_base_fog_density, IN_FOG_DENSITY, k * k)


func _build_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-38.0, 30.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300.0
	add_child(sun)


func _build_fog_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000.0, 40000.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.83, 0.87)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "FogFloor"
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(0.0, FOG_FLOOR_Y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_islands(rng: RandomNumberGenerator) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 0.08
	cone.height = 1.0
	cone.radial_segments = 10
	cone.rings = 2
	var cap := CylinderMesh.new()
	cap.top_radius = 1.0
	cap.bottom_radius = 0.97
	cap.height = 1.0
	cap.radial_segments = 10
	cap.rings = 1
	var rocks: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var buildings: Array[Transform3D] = []
	var placed := 0
	while placed < ISLAND_COUNT:
		var pos := Vector3(rng.randf_range(-ISLAND_RANGE, ISLAND_RANGE), 0.0, rng.randf_range(-ISLAND_RANGE, ISLAND_RANGE))
		var dist := Vector2(pos.x, pos.z).length()
		if dist < 600.0 or dist > ISLAND_RANGE:
			continue
		placed += 1
		pos.y = rng.randf_range(250.0, 950.0)
		var r := rng.randf_range(40.0, 260.0)
		var h := r * rng.randf_range(1.2, 2.2)
		var spin := Basis(Vector3.UP, rng.randf() * TAU)
		rocks.append(Transform3D(spin * Basis.from_scale(Vector3(r, h, r)), pos + Vector3(0.0, -h * 0.5 - 3.0, 0.0)))
		caps.append(Transform3D(spin * Basis.from_scale(Vector3(r, 4.0, r)), pos + Vector3(0.0, -2.0, 0.0)))
		island_tops.append(Vector4(pos.x, pos.y, pos.z, r))
		for i: int in rng.randi_range(0, 5):
			var a := rng.randf() * TAU
			var d := rng.randf() * r * 0.6
			var s := Vector3(rng.randf_range(10.0, 30.0), rng.randf_range(8.0, 40.0), rng.randf_range(10.0, 30.0))
			# Buildings stand clear of the target ring in the middle.
			d = maxf(d, BombData.new().target_radius + maxf(s.x, s.z) * 0.75 + 5.0)
			if d > r * 0.92:
				continue
			var bpos := pos + Vector3(cos(a) * d, s.y * 0.5, sin(a) * d)
			buildings.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(s), bpos))
	_multimesh("IslandRock", cone, rocks, GreyboxBuilder.make_material(Color(0.42, 0.36, 0.3), 0.0, 1.0, true))
	_multimesh("IslandGrass", cap, caps, GreyboxBuilder.make_material(Color(0.32, 0.45, 0.22), 0.0, 1.0, true))
	_multimesh("IslandBuildings", BoxMesh.new(), buildings, GreyboxBuilder.make_material(Color(0.66, 0.6, 0.54), 0.0, 0.9, true))


## Concentric red-and-white rings on every island, nearest the start first, for the bomb aimer.
func _build_targets(data: BombData) -> void:
	var tops := island_tops.duplicate()
	tops.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
	var red := GreyboxBuilder.make_material(Color(0.75, 0.12, 0.1), 0.0, 0.9)
	var white := GreyboxBuilder.make_material(Color(0.92, 0.9, 0.85), 0.0, 0.9)
	_struck_mat = GreyboxBuilder.make_material(Color(0.12, 0.11, 0.1), 0.0, 1.0)
	for top: Vector4 in tops:
		var mark := Node3D.new()
		mark.name = "Target_%d" % targets.size()
		mark.position = Vector3(top.x, top.y, top.z)
		add_child(mark)
		var r := data.target_radius
		for k: int in 4:
			var disc := MeshInstance3D.new()
			var m := CylinderMesh.new()
			m.top_radius = r * (1.0 - 0.25 * k)
			m.bottom_radius = m.top_radius
			m.height = 0.1
			m.radial_segments = 32
			disc.mesh = m
			disc.material_override = white if k % 2 == 0 else red
			disc.position.y = 0.15 + 0.05 * k
			mark.add_child(disc)
		targets.append(Vector4(top.x, top.y, top.z, r))
		_target_marks.append(mark)


## Blacken the rings that have been struck.
func show_struck(struck: PackedByteArray) -> void:
	for i: int in mini(struck.size(), _target_marks.size()):
		if struck[i] != 0:
			for c: Node in _target_marks[i].get_children():
				(c as MeshInstance3D).material_override = _struck_mat


func _build_clouds(rng: RandomNumberGenerator) -> void:
	var puff := SphereMesh.new()
	puff.radial_segments = 16
	puff.rings = 8
	var puffs: Array[Transform3D] = []
	for i: int in CLOUD_COUNT:
		var centre := Vector3(rng.randf_range(-WORLD_HALF_EXTENT, WORLD_HALF_EXTENT), rng.randf_range(300.0, 1400.0), rng.randf_range(-WORLD_HALF_EXTENT, WORLD_HALF_EXTENT))
		for j: int in rng.randi_range(3, 6):
			var s := Vector3(rng.randf_range(60.0, 200.0), rng.randf_range(25.0, 55.0), rng.randf_range(60.0, 200.0))
			var offset := Vector3(rng.randf_range(-150.0, 150.0), rng.randf_range(-15.0, 15.0), rng.randf_range(-150.0, 150.0))
			puffs.append(Transform3D(Basis.from_scale(s), centre + offset))
	var mat := GreyboxBuilder.make_material(Color(0.96, 0.97, 0.99), 0.0, 1.0, true)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.58, 0.62)
	var mmi := _multimesh("Clouds", puff, puffs, mat)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _multimesh(node_name: String, m: Mesh, xforms: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi
