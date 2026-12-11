class_name BombTarget
extends Node3D

## A bombing target in a level (DESIGN.md §7.5): painted red-and-white rings. A bomb landing
## inside the outer ring strikes it, and the rings turn `struck_material`. Strike every target
## in the level to win it. The node sits on the ground at the rings' centre; its MeshInstance3D
## children are the rings, and the widest one sets the radius that counts.

@export var struck_material: Material

var _struck: bool = false
## Each ring's own material, to put back.
var _paint: Dictionary = {}


## Radius of the outer ring (m): the widest ring mesh, as scaled.
func radius() -> float:
	var r := 0.0
	for c: Node in get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh is CylinderMesh:
			r = maxf(r, (mi.mesh as CylinderMesh).top_radius * mi.scale.x)
	return r * scale.x


func set_struck(struck: bool) -> void:
	if struck == _struck:
		return
	_struck = struck
	for c: Node in get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		if not _paint.has(mi):
			_paint[mi] = mi.material_override
		mi.material_override = struck_material if struck else _paint[mi]
