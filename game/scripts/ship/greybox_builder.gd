class_name GreyboxBuilder
extends RefCounted

## Helpers left from the grey-box: a basis along a direction, and the plain materials the few
## code-made things use (station lamps, effects, the test world). The ship's collision and its
## parts are nodes in ship.tscn now.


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
