class_name ShipFrame
extends RefCounted

## Conversions between SHIP space (static interior at the origin) and WORLD space
## (sky, islands, enemies, projectiles). See IMPLEMENTATION.md §3.1.
## `pose` is the ship's transform in world space.


## Transform for the World root node: puts the ship at the origin.
static func world_root_transform(pose: Transform3D) -> Transform3D:
	return pose.affine_inverse()


static func ship_to_world_point(pose: Transform3D, p: Vector3) -> Vector3:
	return pose * p


static func world_to_ship_point(pose: Transform3D, p: Vector3) -> Vector3:
	return pose.affine_inverse() * p


static func ship_to_world_dir(pose: Transform3D, d: Vector3) -> Vector3:
	return pose.basis * d


static func world_to_ship_dir(pose: Transform3D, d: Vector3) -> Vector3:
	return pose.basis.inverse() * d


## World-space launch velocity for a projectile fired from the ship:
## muzzle velocity along the barrel plus the ship's own velocity (DESIGN.md §7.2).
static func muzzle_velocity_world(pose: Transform3D, ship_velocity: Vector3, barrel_dir_ship: Vector3, muzzle_speed: float) -> Vector3:
	return ship_to_world_dir(pose, barrel_dir_ship.normalized()) * muzzle_speed + ship_velocity
