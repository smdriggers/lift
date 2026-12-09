class_name GreyboxBuilder
extends RefCounted

## Collects grey-box boxes and emits them efficiently:
## visual boxes are batched into one MultiMesh per material, and colliders all go
## on a single StaticBody3D (layer 1, "ship structure").

var root: Node3D
var body: StaticBody3D
var _materials: Dictionary = {} # StringName -> Material
var _instances: Dictionary = {} # StringName -> Array of Transform3D
## False while building a space whose art model replaces its grey-box look (IMPLEMENTATION.md
## §5.3): boxes then only make colliders, and mesh() adds nothing.
var visuals: bool = true


func _init(p_root: Node3D) -> void:
	root = p_root
	body = StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)


func material(key: StringName, mat: Material) -> void:
	_materials[key] = mat
	_instances[key] = []


func get_material(key: StringName) -> Material:
	return _materials[key]


## A box centred at `centre`. `key` = &"" gives an invisible collider.
func box(centre: Vector3, size: Vector3, key: StringName, collide: bool = true, rot: Basis = Basis.IDENTITY) -> void:
	if key != &"" and visuals:
		var list: Array = _instances[key]
		list.append(Transform3D(rot * Basis.from_scale(size), centre))
	if collide:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.transform = Transform3D(rot, centre)
		body.add_child(cs)


## A square-section beam from a to b (visual only).
func strut(a: Vector3, b: Vector3, thickness: float, key: StringName) -> void:
	var d := b - a
	if d.length() < 0.001:
		return
	box((a + b) * 0.5, Vector3(thickness, thickness, d.length()), key, false, basis_along(d))


## A standalone mesh instance (for named parts such as *_glass, or non-box shapes).
func mesh(m: Mesh, xform: Transform3D, key: StringName, node_name: String = "") -> MeshInstance3D:
	if not visuals:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xform
	mi.material_override = _materials[key]
	if key == &"glass":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node_name != "":
		mi.name = node_name
	root.add_child(mi)
	return mi


func finish() -> void:
	var unit := BoxMesh.new()
	for key: StringName in _instances:
		var list: Array = _instances[key]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = list.size()
		for i: int in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Kit_" + String(key)
		mmi.multimesh = mm
		mmi.material_override = _materials[key]
		root.add_child(mmi)


## Basis whose local Z points along `dir`.
static func basis_along(dir: Vector3) -> Basis:
	var z := dir.normalized()
	var ref := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(z).normalized()
	var y := z.cross(x)
	return Basis(x, y, z)


## `fog`: false (default) for anything aboard the ship, so the interior stays clear while
## the sky and the fog floor fog over outside; true for things out in the world.
static func make_material(color: Color, metallic: float, roughness: float, fog: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.disable_fog = not fog
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m
