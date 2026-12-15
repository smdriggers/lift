@tool
extends EditorScenePostImport

## Post-import for the ship's Blender art (IMPLEMENTATION.md §5.2). Set as the import script on
## every glb in assets/models. It prepares the art once, at import, instead of every load:
##  - materials keep the sky fog off (the interior stays clear of it), except the outer cover's;
##  - M_Glass becomes the ship's glass material (assets/materials/glass.tres, where the
##    window-rain shader will go), and *_glass meshes cast no shadow (they let the sun in);
##  - the envelope gets its inside face: the same mesh drawn with the cover's own shader (the
##    outer face is one-sided, so without it you'd see the sky from inside the hull);
##  - the engine propellers go on the layer the lamps leave alone (they spin every frame);
##  - what's on the outside of the hull (the envelope's outer face, the gondola rigging) goes on
##    ShipLighting.EXTERIOR_LAYER;
##  - what's inside the cover goes on ShipLighting.HULL_INTERIOR_LAYER alone, which the sun and the
##    sky fill lights leave out of their shadow casters.

const GLASS := preload("res://assets/materials/glass.tres")
## Assets wholly inside the cover.
const INTERIOR_ASSETS: Array[String] = ["keel", "keel_props", "gas_cells", "cable_quadrants"]
const COVER := preload("res://assets/materials/cover_inner.tres")


func _post_import(scene: Node) -> Object:
	var asset := get_source_file().get_file().get_basename()
	var swapped := {} # Material -> Material
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var name := String(mi.name)
		var glass := name.ends_with("_glass")
		if glass:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			if not swapped.has(src):
				if src.resource_name == "M_Glass":
					swapped[src] = GLASS
				else:
					if src is BaseMaterial3D and asset != "envelope":
						(src as BaseMaterial3D).disable_fog = true
					swapped[src] = src
			mi.mesh.surface_set_material(i, swapped[src])
		if _inside_hull(asset, name):
			mi.layers = ShipLighting.HULL_INTERIOR_LAYER
		if name == "EngineGondola_prop":
			# It spins beside the gondola lamps, which leave it alone (ShipLighting.NO_LAMP_LAYER).
			mi.layers = ShipLighting.NO_LAMP_LAYER
		if asset == "gondola_rigging":
			# Outside the hull: the gondola struts and their mounting plates.
			mi.layers = ShipLighting.EXTERIOR_LAYER
		if asset == "envelope" and name == "Envelope":
			# The outer face, on the outside's layer.
			mi.layers = ShipLighting.EXTERIOR_LAYER
			var inner := MeshInstance3D.new()
			inner.name = "EnvelopeInner"
			inner.mesh = mi.mesh
			inner.material_override = COVER
			# The outer face casts the hull's shadow; this one would only double it.
			inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.get_parent().add_child(inner)
			inner.owner = scene
	return scene


## Inside the cover, where the sun and the sky fill lights can't reach. What stands at an opening
## (the bay doors, the end turrets, the gangways out to the gondolas, the platforms) still casts.
static func _inside_hull(asset: String, name: String) -> bool:
	if asset in INTERIOR_ASSETS:
		return true
	if asset == "hull_internals":
		for p: String in ["Dorsal_", "Envelope_seams_", "Frame_", "Ladder_", "RopeLadder_", "Side_"]:
			if name.begins_with(p):
				return true
	if asset == "bomb_bay":
		return name in ["Bay_frame", "Bay_racks", "Bomb"]
	return false
