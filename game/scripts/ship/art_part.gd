@tool
class_name ArtPart
extends MeshInstance3D

## One named part of a Blender model, placed as its own node in a scene: a station's lever, a
## gun's yoke, a bomb, a fin. The Blender scripts export each part about its own pivot
## (build_station_props.py, build_keel_props.py, build_turret_gun.py, build_bomb_bay.py,
## build_fins.py); pick the model in `source` and the part in `part`. The mesh is read from the
## model when the scene loads and isn't saved in the scene, so re-exporting from Blender updates
## every part that uses it. Visual only: colliders and interaction volumes are separate nodes.

const SOURCES: Array[String] = [
	"res://assets/models/station_props.glb",
	"res://assets/models/keel_props.glb",
	"res://assets/models/turret_gun.glb",
	"res://assets/models/bomb_bay.glb",
	"res://assets/models/fins.glb",
	"res://assets/models/cable_quadrants.glb",
]

## The model the part comes from.
@export_file("*.glb") var source: String = "":
	set(value):
		source = value
		_refresh()
## The part's name in the model (the Blender object's name).
@export var part: String = "":
	set(value):
		part = value
		_refresh()

## source -> {part name: Mesh}
static var _models: Dictionary = {}
## source -> {part name: render layers}, as the import script set them.
static var _layers: Dictionary = {}


## A new ArtPart showing `p_part` from whichever model has it, or null if none does.
static func make(p_part: String) -> ArtPart:
	for src: String in SOURCES:
		if parts_of(src).has(p_part):
			var a := ArtPart.new()
			a.name = p_part
			a.source = src
			a.part = p_part
			a.layers = _layers[src][p_part]
			return a
	return null


## The mesh of `p_part` in model `src`, or null.
static func mesh_of(src: String, p_part: String) -> Mesh:
	return parts_of(src).get(p_part) as Mesh


## Every part in model `src`, by name.
static func parts_of(src: String) -> Dictionary:
	if _models.has(src):
		return _models[src]
	var parts := {}
	var layers := {}
	_models[src] = parts
	_layers[src] = layers
	if src == "" or not ResourceLoader.exists(src):
		return parts
	var scene := load(src) as PackedScene
	if scene == null:
		return parts
	var art := scene.instantiate()
	for node: Node in art.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		parts[String(mi.name)] = mi.mesh
		layers[String(mi.name)] = mi.layers
	art.free()
	return parts


func _refresh() -> void:
	mesh = mesh_of(source, part)


func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		# Shown, but read from the model rather than saved in the scene.
		property.usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY
	elif property.name == "part" and source != "":
		var names: Array = parts_of(source).keys()
		names.sort()
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = ",".join(PackedStringArray(names))
