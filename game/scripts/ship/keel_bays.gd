class_name KeelBays
extends Node3D

## Grey-box contents of the keel bays (DESIGN.md §5.2, refs/keel-crew-quarters.jpg). Lives in
## ship space. Bays are open to the walkway, with no walls:
## - Water ballast bags at the positions BuoyancyData gives them. Each shrinks as it drains, so
##   the crew can see which bags are spent.
## - Fuel tanks hung in the bays just outside the keel's side walls.
## - Crew quarters amidships: low cots along both sides of the walkway, hammocks slung
##   parallel to it, and folding tables.
## Anything that would block a door, ladder or hatch is skipped (ShipGreybox.keel_side_clear).

const BAG_RADIUS := 0.45
## Crew quarters span this stretch of keel.
const QUARTERS := Vector2(10.5, 27.5)
const FUEL_TANK_Z := [-64.0, -34.0, -12.0, 32.0, 60.0, 88.0]

var game: Game
var _bags: Array[MeshInstance3D] = []
var _mats: Dictionary = {}


func _ready() -> void:
	_mats["bag"] = GreyboxBuilder.make_material(Color(0.55, 0.5, 0.38), 0.0, 0.9)
	_mats["tank"] = GreyboxBuilder.make_material(Color(0.62, 0.63, 0.6), 0.7, 0.35)
	_mats["frame"] = GreyboxBuilder.make_material(Color(0.3, 0.31, 0.32), 0.8, 0.4)
	_mats["canvas"] = GreyboxBuilder.make_material(Color(0.78, 0.75, 0.66), 0.0, 0.95)
	_mats["wood"] = GreyboxBuilder.make_material(Color(0.42, 0.29, 0.17), 0.0, 0.7)
	_build_ballast_bags()
	_build_fuel_tanks()
	_build_quarters()


func _ship() -> ShipGreybox:
	return game.ship


func _box(size: Vector3, pos: Vector3, mat: StringName, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mats[mat]
	mi.position = pos
	add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.position = pos
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		add_child(body)


## Bag i hangs on alternate sides of the walkway, nudged along the keel if its spot is taken.
func _build_ballast_bags() -> void:
	var data := game.ship_controller.buoyancy_data
	for i: int in data.ballast_bag_count:
		var z: float = data.ballast_bag_z[i] if i < data.ballast_bag_z.size() else 0.0
		var side := -1.0 if i % 2 == 0 else 1.0
		for nudge: float in [0.0, 1.5, -1.5, 3.0, -3.0]:
			if _ship().keel_side_clear(z + nudge - BAG_RADIUS, z + nudge + BAG_RADIUS, side):
				z += nudge
				break
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = BAG_RADIUS
		m.height = BAG_RADIUS * 2.4
		mi.mesh = m
		mi.material_override = _mats["bag"]
		mi.position = Vector3(side * 0.95, ShipDims.keel_floor_y(z) + 0.75, z)
		mi.name = "BallastBag_%d" % i
		add_child(mi)
		_bags.append(mi)
		# The sling up to the keel girders.
		_box(Vector3(0.03, 1.0, 0.03), mi.position + Vector3(-side * 0.2, 0.9, 0.0), &"frame", false)


func _build_fuel_tanks() -> void:
	for zt: float in FUEL_TANK_Z:
		for side: float in [-1.0, 1.0]:
			var y := ShipDims.keel_floor_y(zt) + 0.75
			var mi := MeshInstance3D.new()
			var m := CylinderMesh.new()
			m.top_radius = 0.4
			m.bottom_radius = 0.4
			m.height = 2.2
			mi.mesh = m
			mi.material_override = _mats["tank"]
			# Outside the keel's side wall, in the bay under the gas cells, lying along the ship.
			mi.position = Vector3(side * 2.1, y, zt)
			mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
			add_child(mi)


## Crew quarters (refs/keel-crew-quarters.jpg): cots along both sides of the walkway, hammocks
## slung above them parallel to the walkway, and a folding table here and there.
func _build_quarters() -> void:
	var z := QUARTERS.x
	var k := 0
	while z + 2.0 <= QUARTERS.y:
		for side: float in [-1.0, 1.0]:
			if not _ship().keel_side_clear(z, z + 2.0, side):
				continue
			var floor_y := ShipDims.keel_floor_y(z + 1.0)
			if (k + int(side > 0.0)) % 3 == 2:
				# A folding table with a bench.
				_box(Vector3(0.5, 0.05, 0.9), Vector3(side * 0.85, floor_y + 0.42, z + 1.0), &"wood", true)
				_box(Vector3(0.3, 0.05, 0.6), Vector3(side * 0.95, floor_y + 0.25, z + 0.3), &"wood", false)
			else:
				# A low tube-frame cot along the walkway.
				_box(Vector3(0.6, 0.05, 1.9), Vector3(side * 0.88, floor_y + 0.32, z + 1.0), &"canvas", true)
				for e: float in [0.05, 1.95]:
					_box(Vector3(0.6, 0.3, 0.04), Vector3(side * 0.88, floor_y + 0.17, z + e), &"frame", false)
			# A hammock above, slung between the girders parallel to the walkway.
			if k % 2 == 0:
				_box(Vector3(0.45, 0.12, 1.8), Vector3(side * 0.95, floor_y + 1.05, z + 1.0), &"canvas", false)
		z += 2.4
		k += 1


func _process(_delta: float) -> void:
	var sc := game.ship_controller
	var data := sc.buoyancy_data
	for i: int in _bags.size():
		var fill := clampf(sc.net_ballast[i] / data.ballast_bag_mass, 0.0, 1.0) if i < sc.net_ballast.size() else 1.0
		# An empty bag hangs limp rather than vanishing.
		var s := lerpf(0.25, 1.0, sqrt(fill))
		_bags[i].scale = Vector3(s, lerpf(0.5, 1.0, fill), s)
