class_name StationArt
extends RefCounted

## Modelled props (M7 detail pass): blender/scripts/build_station_props.py (station hardware)
## and build_keel_props.py (the keel bays' contents) export every prop as a named mesh about its
## own pivot. Stations and KeelBays call `add` for each part and fall back to their grey-box
## geometry when it returns null (the model not exported). Visual only: interaction volumes and
## colliders stay in the scripts.

const PATHS: Array[String] = ["res://assets/models/station_props.glb", "res://assets/models/keel_props.glb"]

static var _meshes: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	_loaded = true
	for path: String in PATHS:
		if not ResourceLoader.exists(path):
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var art := scene.instantiate() as Node3D
		for node: Node in art.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name)] = (node as MeshInstance3D).mesh
		art.free()


## True when the props models are available.
static func available() -> bool:
	if not _loaded:
		_load()
	return not _meshes.is_empty()


static func mesh(part: String) -> Mesh:
	if not _loaded:
		_load()
	return _meshes.get(part) as Mesh


## A MeshInstance3D of `part` under parent at `xform` (the part's pivot), or null if missing.
static func add(parent: Node3D, part: String, xform: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var m := mesh(part)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = m
	mi.transform = xform
	parent.add_child(mi)
	return mi
