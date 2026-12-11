class_name KeelBays
extends Node3D

## The contents of the keel bays (DESIGN.md §5.2, refs/keel-crew-quarters.jpg). Lives in
## ship space. Bays are open to the walkway, with no walls:
## - Water ballast bags at the positions BuoyancyData gives them. Each shrinks as it drains, so
##   the crew can see which bags are spent.
## - Fuel tanks hung in the bays just outside the keel's side walls.
## - Crew quarters amidships: low cots along both sides of the walkway, hammocks slung
##   parallel to it, and folding tables.
## The props are nodes in ship.tscn (ArtParts from blender/scripts/build_keel_props.py, with box
## colliders for the cots and tables); this script only drains the bags. The positions came from
## keeping clear of doors, ladders and hatches (ShipGreybox.keel_side_clear) when they were laid
## out; move them in the editor now.

const BAG_RADIUS := 0.45
## Crew quarters span this stretch of keel.
const QUARTERS := Vector2(12.0, 31.5)
const FUEL_TANK_Z := [-73.0, -39.0, -14.0, 36.0, 68.0, 92.0]
## Tanks lie this far out from the centreline, their axis this high above the keel floor
## (blender/scripts/build_keel.py builds their bearers and feed pipes from the layout dump).
const FUEL_TANK_X := 2.1
const FUEL_TANK_LIFT := 0.75

var game: Game
var _bags: Array[MeshInstance3D] = []


func _ready() -> void:
	var i := 0
	while has_node("BallastBag_%d" % i):
		_bags.append(get_node("BallastBag_%d" % i) as MeshInstance3D)
		i += 1


func _process(_delta: float) -> void:
	if game == null or game.ship_controller == null:
		return
	var sc := game.ship_controller
	var data := sc.buoyancy_data
	for i: int in _bags.size():
		var fill := clampf(sc.net_ballast[i] / data.ballast_bag_mass, 0.0, 1.0) if i < sc.net_ballast.size() else 1.0
		# An empty bag hangs limp rather than vanishing.
		var s := lerpf(0.25, 1.0, sqrt(fill))
		_bags[i].scale = Vector3(s, lerpf(0.5, 1.0, fill), s)
