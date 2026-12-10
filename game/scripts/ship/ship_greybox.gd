class_name ShipGreybox
extends Node3D

## Grey-box blockout of the ship in ship space (M0 spike).
## Ship space: origin amidships at keel-floor level, forward = -Z, up = +Y, meters.
## Procedural so numbers are quick to tweak; replaced by the Blender kits later.
##
## Walkable in M0: the keel corridor (full length), the control car (bridge forward,
## nav/comms aft) and the ladder shaft between them. Gondolas and turrets are visual only.

const BAY_LENGTH := 2.5
const KEEL_HALF_WIDTH := 1.5
const KEEL_HEIGHT := 2.8
const PLANK_HALF_WIDTH := 0.35
const KEEL_LAMP_EVERY := 8

const CAR_HALF_WIDTH := 1.6
const CAR_HALF_LENGTH := 4.5
const CAR_HEIGHT := 2.4
const CAR_GAP := 1.5            # hull bottom to control-car roof
## Streamlined car: the belly sits this far under the floor, the lower edges curve round with
## this radius, and the nose is rounded in plan over CAR_NOSE_LENGTH down to CAR_NOSE_TIP of
## the full width.
const CAR_BELLY_DEPTH := 0.35
const CAR_LOWER_RADIUS := 0.75
const CAR_NOSE_LENGTH := 1.6
const CAR_NOSE_TIP := 0.1
const WALL := 0.1
const PARTITION_OFFSET := -0.5  # relative to car centre; the bridge is forward of it
const DOOR_HALF_WIDTH := 0.45
const HATCH_HALF_WIDTH := 0.4
## The floor hatches (control car, chin turret) sit beside the walkway on the starboard side,
## like the ring ladders, so the centre plank runs past them unbroken.
const HATCH_X := 0.75
## Depth of a hatch ladder's grab zone, measured from its rungs.
const LADDER_GRAB_DEPTH := 0.35
const HATCH_Z0 := 3.3           # relative to car centre
const HATCH_Z1 := 4.4

const TURRET_OFFSET := -9.5     # chin turret pit centre, relative to car centre
const TURRET_DEPTH := 2.7       # keel floor to turret-pit floor
const TUB_RADIUS := 1.7
const TUB_WALL := 1.05

const RING_SIDES := 20
const GONDOLA_DOOR_HALF := 0.6    # half-width of the keel door and catwalk landing, along z
const GONDOLA_HALF := Vector3(1.4, 1.3, 4.25)
const GONDOLA_GUN_Z := -1.9       # gun window centre, relative to gondola centre
const GONDOLA_WINDOW_HALF := 0.7
const ENGINE_BLOCK_SIZE := Vector3(0.6, 1.1, 2.8)
const CATWALK_HALF_WIDTH := 0.4
## Ladders up from the keel sit beside the walkway on this side, at this x.
const SHAFT_SIDE := 1.0
const SHAFT_X := 0.75
## The nose and tail ladders stand this far in from the keel's ends: their rungs 0.2 m clear of
## the keel's end frame, which they're bracketed to (toe room for a climber).
const END_LADDER_INSET := 0.5
const SHAFT_WALL_HEIGHT := 0.8
## The top turret's ladder runs up frame ring 9, between two gas cells.
## The ring nearest amidships-forward with a ladder; used for the top_ladder debug view.
const VIEW_LADDER_RING := 9
## The nose and tail guns sit in glazed domes (the user's call, 2026-12-09): the envelope ends
## in a clean circular cut where the hull's radius is DOME_RADIUS, and a framed glass hemisphere
## of that radius caps it, facing straight forward at the nose and straight aft at the tail. The
## platform from the keel runs out at the side catwalks' height to the cut and on into the dome.
const DOME_RADIUS := 1.9
## Wide enough that the ladder hole (SHAFT_X ± 0.45) sits inside the rails.
const END_PLATFORM_HALF := 1.25
## Art pass (M7): the control car and chin-turret mount, built by
## blender/scripts/build_control_car.py in ship space. Visual only.
const CAR_MODEL_PATH := "res://assets/models/control_car.glb"
## The keel corridor (blender/scripts/build_keel.py, built from `layout`), in ship space.
## Visual only; the bomb bay's stretch stays grey-box.
const KEEL_MODEL_PATH := "res://assets/models/keel.glb"
## The hull frame, dorsal and side catwalks, cross-gangways, rope ring ladders, the gun platforms
## and their ladders (blender/scripts/build_hull_internals.py, built from `layout`), in ship
## space. Visual only. The gas cells stay grey-box.
const INTERNALS_MODEL_PATH := "res://assets/models/hull_internals.glb"
## The gas cells' art (blender/scripts/build_gas_cells.py): netted, pillowed bags with their
## valves. It replaces the grey-box cylinders; the cells have no collision either way.
const CELLS_MODEL_PATH := "res://assets/models/gas_cells.glb"
## The engine gondola module (blender/scripts/build_engine_gondola.py), built as a starboard
## gondola about its centre. Visual only. The port gondolas use a mirrored copy built in
## Blender (so its lettering reads the right way round); without it, the starboard model is
## mirrored here with a negative scale.
const GONDOLA_MODEL_PATH := "res://assets/models/engine_gondola.glb"
const GONDOLA_PORT_MODEL_PATH := "res://assets/models/engine_gondola_port.glb"
## The gondolas' struts, wires and catwalks (blender/scripts/build_gondola_rigging.py), in ship
## space. Visual only: the catwalk's collision stays grey-box.
const RIGGING_MODEL_PATH := "res://assets/models/gondola_rigging.glb"
## The catwalk's opening in the envelope runs from this far below its deck (the stringers) to
## this far above it (a walker's head), where each crosses the envelope.
const ENVELOPE_DOOR_BELOW := -0.4
const ENVELOPE_DOOR_HEAD := 2.2
## Propeller turn rate at full throttle (rev/s), and how quickly it spins up or down.
const PROP_REV_PER_S := 5.0
const PROP_SPIN_RATE := 0.8
## Each hangs midway between two main rings (LZ 127 ring stations 110/125, 125/140, 50/65, 35/50).
const ENGINE_GONDOLAS := [Vector2(-1.0, -33.3), Vector2(1.0, -18.3), Vector2(-1.0, 41.7), Vector2(1.0, 56.7)]

var car_z: float
var car_floor_y: float
var hatch_z0: float
var hatch_z1: float
var turret_z: float
var turret_floor_y: float
## Operable stations by name: Helm, Elevator, Telegraph_Port, Telegraph_Starboard, ChinTurret.
var stations: Dictionary = {}

var _b: GreyboxBuilder
var _ladder_count: int = 0
var _hatches: Array[Vector2] = [] # (z_fwd, z_aft) openings in the keel floor
var _side_doors: Array[Vector3] = [] # (z_fwd, z_aft, side) openings in the keel's side walls
var _shafts: Array[Vector3] = [] # (z_fwd, z_aft, side) keel side walls cut low for a ladder
## The bomb bay's door opening along the keel (z_fwd, z_aft): no keel floor covers or side walls,
## the catwalk railed instead.
var _bay: Vector2 = Vector2(BombBay.BAY_Z - BombBay.DOOR_HALF_Z, BombBay.BAY_Z + BombBay.DOOR_HALF_Z)
var bomb_bay: BombBay
## Ring ladders from the keel to the dorsal catwalk: (z, side) — side is the keel side (x sign).
var ring_ladders: Array[Vector2] = []
## Where the short ladder from the dorsal catwalk up to the dorsal gun stands.
var dorsal_gun_z: float = 0.0
## Each gondola's propeller (art or grey-box disc) and its current spin (rev/s).
var _props: Array[Node3D] = []
var _prop_spin: PackedFloat32Array = PackedFloat32Array()
var _prop_axes: Array[Vector3] = []
## What the art scripts need to know about the grey-box's layout (keel segments, lamps, gondola
## hangers and catwalks), in ship space. `--dump-layout` writes it to blender/data/ for them.
var layout: Dictionary = {"keel": [], "keel_lamps": [], "keel_ends": [], "gondolas": [], "frame": {},
	"ladders": [], "ring_ladders": [], "platforms": [], "dorsal": [], "dorsal_lamps": [], "dorsal_ends": [], "dorsal_landings": [],
	"side_catwalks": [], "side_ends": [], "side_lamps": [], "gangways": [],
	"profile": {}, "end_turrets": [], "gas_cells": [], "fuel_tanks": []}
var _internals_art: PackedScene = null
var _cells_art: PackedScene = null


func _ready() -> void:
	car_z = ShipDims.CONTROL_CAR_Z
	hatch_z0 = car_z + HATCH_Z0
	hatch_z1 = car_z + HATCH_Z1
	car_floor_y = ShipDims.keel_floor_y(car_z) - ShipDims.KEEL_FLOOR_OFFSET - CAR_GAP - WALL - CAR_HEIGHT
	turret_z = car_z + TURRET_OFFSET
	turret_floor_y = ShipDims.keel_floor_y(turret_z) - TURRET_DEPTH
	_hatches = [Vector2(hatch_z0, hatch_z1), Vector2(turret_z + 0.5, turret_z + 1.5)]
	for g: Vector2 in ENGINE_GONDOLAS:
		_side_doors.append(Vector3(g.y - GONDOLA_DOOR_HALF, g.y + GONDOLA_DOOR_HALF, g.x))
	var ext := ShipDims.keel_extent()
	for zc: float in [ext.x + END_LADDER_INSET, ext.y - END_LADDER_INSET]:
		_shafts.append(Vector3(zc - 0.5, zc + 0.5, SHAFT_SIDE))
	# The keel's sloped wall is cut low over each hatch and the landing aft of it (where a
	# climber steps off), or there'd be no headroom that far out from the centreline.
	for hz: Vector2 in _hatches:
		_shafts.append(Vector3(hz.x - 0.2, hz.y + 1.0, signf(HATCH_X)))
	_plan_ring_ladders(ext)
	for rl: Vector2 in ring_ladders:
		_shafts.append(Vector3(rl.x - 0.5, rl.x + 0.5, rl.y))
	dorsal_gun_z = ext.x + 2.5
	_b = GreyboxBuilder.new(self)
	if ResourceLoader.exists(INTERNALS_MODEL_PATH):
		_internals_art = load(INTERNALS_MODEL_PATH) as PackedScene
	if ResourceLoader.exists(CELLS_MODEL_PATH):
		_cells_art = load(CELLS_MODEL_PATH) as PackedScene
	for rl: Vector2 in ring_ladders:
		(layout["ring_ladders"] as Array).append([rl.x, rl.y])
	var prof: Array = []
	for p: Vector2 in ShipDims.PROFILE:
		prof.append([p.x, p.y])
	layout["profile"] = {"length": ShipDims.LENGTH, "radius": ShipDims.RADIUS, "axis_y": ShipDims.AXIS_Y,
		"keel_floor_offset": ShipDims.KEEL_FLOOR_OFFSET, "control_car_z": ShipDims.CONTROL_CAR_Z, "table": prof}
	var tanks: Array = []
	for zt: float in KeelBays.FUEL_TANK_Z:
		for side: float in [-1.0, 1.0]:
			tanks.append([side * KeelBays.FUEL_TANK_X, ShipDims.keel_floor_y(zt) + KeelBays.FUEL_TANK_LIFT, zt])
	layout["fuel_tanks"] = tanks
	_define_materials()
	_build_envelope()
	_build_frame_and_gas_cells()
	_build_keel()
	# M7 art: the control car and chin-turret model replaces their grey-box look. The grey-box
	# still builds their collision, ladders, stations and lamps (IMPLEMENTATION.md §5.3).
	var car_art: PackedScene = null
	if ResourceLoader.exists(CAR_MODEL_PATH):
		car_art = load(CAR_MODEL_PATH) as PackedScene
	_b.visuals = car_art == null
	_build_control_car()
	_build_turret_pit()
	_b.visuals = true
	if car_art != null:
		_add_art(car_art, "ControlCarArt")
	_build_engine_gondolas()
	_build_hull_turrets()
	_build_dorsal()
	_build_side_catwalks()
	_build_speaking_tubes()
	_build_bomb_bay()
	if _internals_art != null:
		_add_art(_internals_art, "HullInternalsArt")
	if _cells_art != null:
		_add_art(_cells_art, "GasCellsArt")
	_b.finish()


## Instance an art model exported in ship space. Its materials are copied with fog off, like the
## grey-box's (the interior stays clear of the sky fog), and M_Glass becomes the ship's glass
## material, where the window-rain shader will go.
func _add_art(scene: PackedScene, node_name: String) -> Node3D:
	var art := scene.instantiate() as Node3D
	art.name = node_name
	add_child(art)
	var swapped: Dictionary = {} # Material -> Material
	for node: Node in art.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if String(mi.name).ends_with("_glass"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # let the sun in
		for i: int in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			if not swapped.has(src):
				if src.resource_name == "M_Glass":
					swapped[src] = _b.get_material(&"glass")
				elif src is BaseMaterial3D:
					var m := src.duplicate() as BaseMaterial3D
					m.disable_fog = true
					swapped[src] = m
				else:
					swapped[src] = src
			mi.set_surface_override_material(i, swapped[src])
	return art


func _add_station(s: Station, xf: Transform3D) -> void:
	s.transform = xf
	add_child(s)
	stations[String(s.name)] = s


# --- Public -------------------------------------------------------------------

## Player spawn on the central keel, amidships (DESIGN.md §4.5).
func spawn_point(index: int) -> Vector3:
	var z := (float(index % 4) - 1.5) * 1.2
	return Vector3(0.0, ShipDims.keel_floor_y(z) + 0.05, z)


## Ship-space points at the very bottom of the ship (control car, under the engine
## gondolas, and fore and aft), checked against the fog floor.
func lowest_points() -> PackedVector3Array:
	var min_y := 0.0
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		min_y = minf(min_y, box.position.y)
	return PackedVector3Array([Vector3(0.0, min_y, car_z), Vector3(0.0, min_y, -70.0), Vector3(0.0, min_y, 70.0)])


## Named debug viewpoints (feet position + facing) for testing and screenshots.
func debug_view(view: String) -> Transform3D:
	match view:
		"bridge":
			return Transform3D(Basis.IDENTITY, Vector3(0.0, car_floor_y + 0.02, car_z + PARTITION_OFFSET - 1.0))
		"gondola_walk_0", "gondola_walk_1", "gondola_walk_2", "gondola_walk_3":
			# On the keel at a gondola door, facing out along the catwalk.
			var gi := int(view.right(1))
			var g: Vector2 = ENGINE_GONDOLAS[gi]
			return Transform3D(Basis(Vector3.UP, -g.x * PI * 0.5), Vector3(g.x * 0.2, ShipDims.keel_floor_y(g.y) + 0.05, g.y))
		"catwalk_0", "catwalk_1", "catwalk_2", "catwalk_3":
			# Halfway down a gondola catwalk, looking back up at the keel door.
			var ends := catwalk_ends(int(view.right(1)))
			var side: float = (ENGINE_GONDOLAS[int(view.right(1))] as Vector2).x
			return Transform3D(Basis(Vector3.UP, -side * PI * 0.5) * Basis(Vector3.UP, PI), ends[0].lerp(ends[1], 0.55) + Vector3(0.0, 0.05, 0.0))
		"gondola_0", "gondola_1", "gondola_2", "gondola_3":
			# Inside a gondola, in the aisle between the engines, looking forward.
			var gi := int(view.right(1))
			var c := gondola_centre(gi)
			return Transform3D(Basis.IDENTITY, Vector3(c.x, c.y - GONDOLA_HALF.y + 0.05, c.z + 2.5))
		"top_ladder", "nose_ladder", "tail_ladder":
			# At the foot of a ladder, facing the rungs. top_ladder is a ring ladder up to the dorsal catwalk.
			var ext := ShipDims.keel_extent()
			var zl := ShipDims.frame_z(VIEW_LADDER_RING)
			var x := SHAFT_SIDE * SHAFT_X
			var yaw := PI
			if view == "nose_ladder":
				zl = ext.x + END_LADDER_INSET
				yaw = 0.0
			elif view == "tail_ladder":
				zl = ext.y - END_LADDER_INSET
			else:
				for rl: Vector2 in ring_ladders:
					if absf(rl.x - zl) < 0.1:
						x = rl.y * SHAFT_X
			return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, ShipDims.keel_floor_y(zl) + 0.05, zl))
		"side_catwalk":
			# On the starboard side catwalk amidships, looking forward.
			return Transform3D(Basis.IDENTITY, Vector3(ShipDims.side_catwalk_x(2.0), ShipDims.side_catwalk_y() + 0.05, 2.0))
		"side_gangway":
			# On the cross-gangway at a ring ladder near amidships, looking out to port.
			var rl := ring_ladders[ring_ladders.size() / 2]
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.0, ShipDims.side_catwalk_y() + 0.05, rl.x))
		"nose_turret", "tail_turret":
			# Inside an end turret, behind the gun, looking out.
			var end := -1.0 if view == "nose_turret" else 1.0
			var c := end_turret_centre(end)
			return Transform3D(Basis.IDENTITY if end < 0.0 else Basis(Vector3.UP, PI), Vector3(0.0, ShipDims.side_catwalk_y() + 0.05, c.z - end * 0.9))
		"dorsal":
			# On the dorsal catwalk amidships, looking forward.
			return Transform3D(Basis.IDENTITY, Vector3(-0.1, ShipDims.dorsal_floor_y(2.0) + 0.05, 2.0))
		"dorsal_gun":
			# Standing on the dorsal gun platform, aft of the hatch, looking forward at the gun.
			var yt := ShipDims.AXIS_Y + ShipDims.hull_radius(dorsal_gun_z) + 0.1
			return Transform3D(Basis.IDENTITY, Vector3(-0.5, yt + 0.05, dorsal_gun_z + 0.7))
		"nose_walk", "tail_walk":
			# On the walkway into an end turret, a little past its ladder, looking out to the dome.
			var e := -1.0 if view == "nose_walk" else 1.0
			var port := end_port(e)
			return Transform3D(Basis.IDENTITY if e < 0.0 else Basis(Vector3.UP, PI), Vector3(-0.3, port.y + 0.05, port.x + e * 1.5))
		"dorsal_gun_ladder":
			# On the dorsal catwalk at the foot of the ladder up to the dorsal gun.
			return Transform3D(Basis.IDENTITY, Vector3(SHAFT_X, ShipDims.dorsal_floor_y(dorsal_gun_z) + 0.05, dorsal_gun_z + 0.6))
		"quarters":
			# On the keel aft of the crew quarters, looking forward along them.
			return Transform3D(Basis.IDENTITY, Vector3(0.0, ShipDims.keel_floor_y(33.5) + 0.05, 33.5))
		"ballast_fwd":
			# On the keel aft of the forward ballast bags, looking forward.
			return Transform3D(Basis.IDENTITY, Vector3(0.0, ShipDims.keel_floor_y(-44.0) + 0.05, -44.0))
		"keel_mid":
			return Transform3D(Basis.IDENTITY, Vector3(0.0, ShipDims.keel_floor_y(7.5) + 0.05, 7.5))
		"bridge_stbd":
			var zf := car_z - CAR_HALF_LENGTH
			return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.6, car_floor_y + 0.02, zf + 2.75))
		"bridge_port":
			# On the bridge facing port: the elevator wheel and its instrument board.
			var zf := car_z - CAR_HALF_LENGTH
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.5, car_floor_y + 0.02, zf + 2.6))
		"nav":
			return Transform3D(Basis.IDENTITY, Vector3(0.0, car_floor_y + 0.02, car_z + 2.6))
		"nav_aft":
			# In nav/comms just aft of the partition doorway, looking aft.
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, car_floor_y + 0.02, car_z + PARTITION_OFFSET + 0.4))
		"nav_port", "nav_stbd":
			# In the nav/comms aisle, facing the radio desk (port) or the chart table (starboard).
			var s := 1.0 if view == "nav_port" else -1.0
			return Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.15, car_floor_y + 0.02, car_z + PARTITION_OFFSET + 1.9))
		"ladder":
			var z := hatch_z1 + 1.6
			return Transform3D(Basis.IDENTITY, Vector3(0.0, ShipDims.keel_floor_y(z) + 0.05, z))
		"turret":
			return Transform3D(Basis.IDENTITY, Vector3(0.0, turret_floor_y + 0.02, turret_z + 0.45))
		"turret_ladder":
			# In the turret tub, forward of its ladder, facing aft toward the rungs.
			return Transform3D(Basis(Vector3.UP, PI), Vector3(HATCH_X, turret_floor_y + 0.02, turret_z + 0.55))
		"ladder_base":
			# In the car just forward of the hatch, facing aft toward the ladder.
			return Transform3D(Basis(Vector3.UP, PI), Vector3(HATCH_X, car_floor_y + 0.02, hatch_z0 - 0.5))
		"bomb_bay":
			# On the catwalk at the forward end of the bomb bay, looking aft down the bay.
			var zb := BombBay.BAY_Z - BombBay.DOOR_HALF_Z + 0.3
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, ShipDims.keel_floor_y(zb) + 0.05, zb))
		"bomb_bay_port":
			# Mid-bay on the catwalk, facing the port racks.
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, ShipDims.keel_floor_y(BombBay.BAY_Z) + 0.05, BombBay.BAY_Z + 0.4))
		"bomb_panel":
			# Standing at the bomb release panel (port side of the catwalk), facing it.
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.3, ShipDims.keel_floor_y(BombBay.PANEL_Z) + 0.05, BombBay.PANEL_Z))
		"bombsight":
			# Standing at the bombsight (port side of the catwalk, beside the panel), facing it.
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.3, ShipDims.keel_floor_y(BombBay.SIGHT_Z) + 0.05, BombBay.SIGHT_Z))
		"keel_aft":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.05, -4.0))
	return Transform3D(Basis.IDENTITY, spawn_point(0))


# --- Materials ----------------------------------------------------------------

func _define_materials() -> void:
	_b.material(&"girder", GreyboxBuilder.make_material(Color(0.55, 0.57, 0.6), 0.6, 0.45))
	_b.material(&"plank", GreyboxBuilder.make_material(Color(0.33, 0.34, 0.36), 0.7, 0.55))
	_b.material(&"cover", GreyboxBuilder.make_material(Color(0.45, 0.42, 0.37), 0.0, 1.0))
	_b.material(&"car_wall", GreyboxBuilder.make_material(Color(0.78, 0.74, 0.65), 0.0, 0.8))
	_b.material(&"carpet", GreyboxBuilder.make_material(Color(0.38, 0.16, 0.13), 0.0, 1.0))
	_b.material(&"brass", GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35))
	_b.material(&"wood", GreyboxBuilder.make_material(Color(0.45, 0.3, 0.18), 0.0, 0.7))
	_b.material(&"leather", GreyboxBuilder.make_material(Color(0.55, 0.3, 0.17), 0.0, 0.6))
	_b.material(&"curtain", GreyboxBuilder.make_material(Color(0.9, 0.88, 0.8), 0.0, 1.0))
	_b.material(&"gunmetal", GreyboxBuilder.make_material(Color(0.18, 0.19, 0.2), 0.8, 0.4))
	_b.material(&"gondola", GreyboxBuilder.make_material(Color(0.6, 0.62, 0.64), 0.5, 0.5))
	_b.material(&"prop", GreyboxBuilder.make_material(Color(0.12, 0.12, 0.12), 0.2, 0.6))
	_b.material(&"gascell", GreyboxBuilder.make_material(Color(0.74, 0.68, 0.56), 0.0, 1.0))
	var envelope := GreyboxBuilder.make_material(Color(0.72, 0.73, 0.74), 0.3, 0.55, true)
	envelope.cull_mode = BaseMaterial3D.CULL_DISABLED
	_b.material(&"envelope", envelope)
	# M_Glass: the window-rain shader replaces this later (zeppelin-blender-brief.md §1).
	var glass := StandardMaterial3D.new()
	glass.resource_name = "M_Glass"
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.85, 0.95, 0.12)
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_b.material(&"glass", glass)


# --- Hull ---------------------------------------------------------------------

func _build_envelope() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_long := 140
	var n_around := 48
	# From the nose dome's rim to the tail dome's.
	var z_nose := end_turret_centre(-1.0).z
	var z_tail := end_turret_centre(1.0).z
	# Doorways where the gondola catwalks pass through: extra cuts at their edges, along the ship
	# and round it (all the way round, so there are no cracks), and no skin inside them.
	var doors: Array[Vector4] = []
	for idx: int in ENGINE_GONDOLAS.size():
		doors.append(_envelope_door(idx))
	# And openings where the shafts pass through it: the control car's and the chin turret's
	# below the keel, and the dorsal gun's hatch on top (art-polish-list.md items 6 and 15).
	doors.append_array(_envelope_openings())
	var door_list: Array = []
	for d: Vector4 in doors:
		door_list.append([d.x, d.y, d.z, d.w])
	layout["envelope"] = {"z_nose": z_nose, "z_tail": z_tail, "doors": door_list}
	var cuts: Array[float] = [_bay.x, _bay.y]
	var angles: Array[float] = []
	for j: int in n_around + 1:
		angles.append(TAU * float(j) / n_around)
	for d: Vector4 in doors:
		cuts.append_array([d.x, d.y])
		angles.append_array([d.z, d.w])
	angles.sort()
	var zl: Array[float] = cuts.duplicate()
	for i: int in n_long + 1:
		# Denser towards the blunt nose and the tail cone.
		var z := lerpf(z_nose, z_tail, 0.5 - 0.5 * cos(PI * float(i) / n_long))
		var clear := true
		for cz: float in cuts:
			if absf(z - cz) <= 0.3:
				clear = false
		if clear:
			zl.append(z)
	zl.sort()
	for i: int in zl.size() - 1:
		var z0 := zl[i]
		var z1 := zl[i + 1]
		var in_bay := z0 >= _bay.x - 0.001 and z1 <= _bay.y + 0.001
		var zm := (z0 + z1) * 0.5
		for j: int in angles.size() - 1:
			var a0 := angles[j]
			var a1 := angles[j + 1]
			if a1 - a0 < 1e-5:
				continue
			# The bomb-bay doors fill the hull underside here.
			var am := (a0 + a1) * 0.5
			if in_bay and sin(am) < 0.0 and absf(ShipDims.hull_radius(z0) * cos(am)) < BombBay.DOOR_HALF_X:
				continue
			var doorway := false
			for d: Vector4 in doors:
				if zm > d.x and zm < d.y and am > d.z and am < d.w:
					doorway = true
			if doorway:
				continue
			_hull_vertex(st, z0, a0)
			_hull_vertex(st, z1, a0)
			_hull_vertex(st, z1, a1)
			_hull_vertex(st, z0, a0)
			_hull_vertex(st, z1, a1)
			_hull_vertex(st, z0, a1)
	_b.mesh(st.commit(), Transform3D.IDENTITY, &"envelope", "Envelope")


## The nose (end -1) or tail (end 1) gun: (ladder z at the keel's end, platform y, gun z). The
## gun stands at the centre of the end turret.
func end_port(end: float) -> Vector3:
	var ext := ShipDims.keel_extent()
	var zl := (ext.x + END_LADDER_INSET) if end < 0.0 else (ext.y - END_LADDER_INSET)
	return Vector3(zl, ShipDims.side_catwalk_y(), end_turret_centre(end).z + end * 0.7)


## Centre of the nose (end -1) or tail (end 1) dome's rim, on the hull axis: where the hull's
## radius comes down to DOME_RADIUS.
func end_turret_centre(end: float) -> Vector3:
	var z := 0.0
	while absf(z) < ShipDims.LENGTH * 0.5 - 0.05 and ShipDims.hull_radius(z + end * 0.01) > DOME_RADIUS:
		z += end * 0.01
	return Vector3(0.0, ShipDims.AXIS_Y, z)


## Where the railed platform ends: at the dome's rim.
func _end_platform_tip(end: float) -> float:
	return end_turret_centre(end).z - end * 0.05


## The two ends of gondola idx's catwalk: the keel door's sill and the gondola door's.
func catwalk_ends(idx: int) -> Array[Vector3]:
	var g: Vector2 = ENGINE_GONDOLAS[idx]
	var c := gondola_centre(idx)
	return [Vector3(g.x * KEEL_HALF_WIDTH, ShipDims.keel_floor_y(g.y), g.y),
		Vector3(c.x - g.x * GONDOLA_HALF.x, c.y - GONDOLA_HALF.y, g.y)]


## The opening cut in the envelope for gondola idx's catwalk: (z_fwd, z_aft, angle_lo, angle_hi),
## angles as _build_envelope measures them round the hull. Near the keel the hull's underside is
## nearly flat, so the catwalk leaves through the belly: the opening runs round the hull from
## where the catwalk's stringers cross the envelope to where a walker's head does.
func _envelope_door(idx: int) -> Vector4:
	var ends := catwalk_ends(idx)
	var angs: Array[float] = []
	for dy: float in [ENVELOPE_DOOR_BELOW, ENVELOPE_DOOR_HEAD]:
		var q := _hull_crossing(ends[0] + Vector3(0.0, dy, 0.0), ends[1] + Vector3(0.0, dy, 0.0))
		angs.append(fposmod(atan2(q.y - ShipDims.AXIS_Y, q.x), TAU))
	var half_z := CATWALK_HALF_WIDTH + 0.28
	var z := ends[0].z
	return Vector4(z - half_z, z + half_z, minf(angs[0], angs[1]), maxf(angs[0], angs[1]))


## Openings cut in the envelope for the shafts through it, as (z0, z1, angle0, angle1) like the
## gondola doorways: the control car's and chin turret's hatches through the underside (the
## shaft's walls and a margin), and the dorsal gun's hatch (its platform's ladder hole).
func _envelope_openings() -> Array[Vector4]:
	var out: Array[Vector4] = []
	var margin := 0.12
	var hx0 := HATCH_X - HATCH_HALF_WIDTH - margin
	var hx1 := HATCH_X + HATCH_HALF_WIDTH + margin
	for hz: Vector2 in _hatches:
		var r := ShipDims.hull_radius((hz.x + hz.y) * 0.5)
		out.append(Vector4(hz.x - margin, hz.y + margin, PI * 1.5 + asin(hx0 / r), PI * 1.5 + asin(hx1 / r)))
	var zt := dorsal_gun_z
	var rt := ShipDims.hull_radius(zt)
	var dx0 := SHAFT_SIDE * SHAFT_X - 0.45
	var dx1 := SHAFT_SIDE * SHAFT_X + 0.45
	out.append(Vector4(zt - 0.45, zt + 0.45, PI * 0.5 - asin(dx1 / rt), PI * 0.5 - asin(dx0 / rt)))
	return out


## Where the line a -> b (a inside the hull) passes out through the envelope.
static func _hull_crossing(a: Vector3, b: Vector3) -> Vector3:
	var lo := 0.0
	var hi := 1.0
	for _i: int in 40:
		var m := (lo + hi) * 0.5
		var q := a.lerp(b, m)
		if Vector2(q.x, q.y - ShipDims.AXIS_Y).length() < ShipDims.hull_radius(q.z):
			lo = m
		else:
			hi = m
	return a.lerp(b, lo)


func _hull_vertex(st: SurfaceTool, z: float, a: float) -> void:
	var r := ShipDims.hull_radius(z)
	var dr := (ShipDims.hull_radius(z + 0.1) - ShipDims.hull_radius(z - 0.1)) / 0.2
	st.set_normal(Vector3(cos(a), sin(a), -dr).normalized())
	st.add_vertex(Vector3(r * cos(a), ShipDims.AXIS_Y + r * sin(a), z))


func _build_frame_and_gas_cells() -> void:
	var rings: Array = []
	for i: int in ShipDims.FRAME_RINGS:
		rings.append([ShipDims.frame_z(i), ShipDims.hull_radius(ShipDims.frame_z(i)) - 0.25])
	layout["frame"] = {"sides": RING_SIDES, "rings": rings, "ring_girder": 0.22, "longitudinal": 0.16,
		"bay": [_bay.x, _bay.y], "bay_half_x": BombBay.DOOR_HALF_X, "axis_y": ShipDims.AXIS_Y}
	var prev: Array[Vector3] = []
	for i: int in ShipDims.FRAME_RINGS:
		var z := ShipDims.frame_z(i)
		var r := ShipDims.hull_radius(z) - 0.25
		var pts: Array[Vector3] = []
		for k: int in RING_SIDES:
			# Half-step offset so the bottom of each ring is a flat segment under the keel.
			var a := TAU * (float(k) + 0.5) / RING_SIDES
			pts.append(Vector3(r * cos(a), ShipDims.AXIS_Y + r * sin(a), z))
		_b.visuals = _internals_art == null
		for k: int in RING_SIDES:
			_b.strut(pts[k], pts[(k + 1) % RING_SIDES], 0.22, &"girder")
		if not prev.is_empty():
			for k: int in range(0, RING_SIDES, 2):
				# None across the bomb-bay door opening.
				if prev[k].z < _bay.x and pts[k].z > _bay.y and pts[k].y < ShipDims.AXIS_Y and absf(pts[k].x) < BombBay.DOOR_HALF_X:
					continue
				_b.strut(prev[k], pts[k], 0.16, &"girder")
		prev = pts
		_b.visuals = true
		if i < ShipDims.GAS_CELL_COUNT:
			var zm := ShipDims.gas_cell_z(i)
			var cell_r := ShipDims.gas_cell_radius(i)
			# Cells stop short of the nose and tail turrets' platforms, which run in at mid-height.
			var half_len := (ShipDims.cell_length(i) - ShipDims.CELL_GAP) * 0.5
			var c0 := zm - half_len
			var c1 := zm + half_len
			c0 = maxf(c0, end_port(-1.0).x + 1.2)
			c1 = minf(c1, end_port(1.0).x - 1.2)
			if cell_r > 1.0 and c1 - c0 > 1.0:
				(layout["gas_cells"] as Array).append({"index": i, "z0": c0, "z1": c1, "y": ShipDims.gas_cell_axis_y(i), "r": cell_r})
				_b.visuals = _cells_art == null
				var cyl := CylinderMesh.new()
				cyl.top_radius = cell_r
				cyl.bottom_radius = cell_r
				cyl.height = c1 - c0
				cyl.radial_segments = 24
				cyl.rings = 1
				var xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, ShipDims.gas_cell_axis_y(i), (c0 + c1) * 0.5))
				_b.mesh(cyl, xf, &"gascell", "GasCell_%02d" % i)
				_b.visuals = true


# --- Keel corridor ------------------------------------------------------------

func _build_keel() -> void:
	var keel_art: PackedScene = null
	if ResourceLoader.exists(KEEL_MODEL_PATH):
		keel_art = load(KEEL_MODEL_PATH) as PackedScene
	var ext := ShipDims.keel_extent()
	var zs: Array[float] = []
	var z := ext.x
	while z < ext.y - 0.5:
		var clear := true
		for hz: Vector2 in _hatches:
			if z > hz.x - 0.5 and z < hz.y + 0.5:
				clear = false
		if clear:
			zs.append(z)
		z += BAY_LENGTH
	zs.append(ext.y)
	for hz: Vector2 in _hatches:
		zs.append(hz.x)
		zs.append(hz.y)
	zs.append(_bay.x)
	zs.append(_bay.y)
	for d: Vector3 in _side_doors + _shafts:
		if d.x > ext.x and d.x < ext.y:
			zs.append(d.x)
		if d.y > ext.x and d.y < ext.y:
			zs.append(d.y)
	zs.sort()

	var wall_len := Vector2(KEEL_HALF_WIDTH, KEEL_HEIGHT).length()
	var wall_angle := atan2(KEEL_HEIGHT, KEEL_HALF_WIDTH)
	for i: int in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		if zb - za < 0.01:
			continue
		var a := Vector3(0.0, ShipDims.keel_floor_y(za), za)
		var b := Vector3(0.0, ShipDims.keel_floor_y(zb), zb)
		var c := (a + b) * 0.5
		var rot := GreyboxBuilder.basis_along(b - a)
		var seg := (b - a).length()
		var h := seg * 0.5
		var is_hatch := false
		for hz: Vector2 in _hatches:
			if is_equal_approx(za, hz.x) and is_equal_approx(zb, hz.y):
				is_hatch = true
		_b.box(c + rot * Vector3(0.0, -0.025, 0.0), Vector3(PLANK_HALF_WIDTH * 2.0, 0.05, seg), &"plank", true, rot)
		var bay := za >= _bay.x - 0.001 and zb <= _bay.y + 0.001
		_b.visuals = keel_art == null
		(layout["keel"] as Array).append({
			"za": za, "zb": zb, "ya": a.y, "yb": b.y, "hatch": is_hatch, "bomb_bay": bay, "index": i,
			"door": [_is_side_door(za, zb, -1.0), _is_side_door(za, zb, 1.0)],
			"shaft": [_in_shaft(za, zb, -1.0), _in_shaft(za, zb, 1.0)]})
		if bay:
			_bay_catwalk(c, rot, seg)
		for side: float in [-1.0, 1.0]:
			if bay:
				# Over the bomb bay the keel is open girderwork: no floor cover, no wall, and frames
				# only at the bay's ends (the racks stand inside the keel's triangle).
				if is_equal_approx(za, _bay.x):
					_b.strut(c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, -h), c + rot * Vector3(0.0, KEEL_HEIGHT, -h), 0.1, &"girder")
				if is_equal_approx(zb, _bay.y):
					_b.strut(c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, h), c + rot * Vector3(0.0, KEEL_HEIGHT, h), 0.1, &"girder")
				_b.strut(c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, -h), c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, h), 0.12, &"girder")
				continue
			# Over a hatch, the cover on its side starts beyond the opening.
			var inner := HATCH_X + HATCH_HALF_WIDTH if is_hatch and side == signf(HATCH_X) else PLANK_HALF_WIDTH
			var cover_w := KEEL_HALF_WIDTH - inner
			_b.box(c + rot * Vector3(side * (inner + cover_w * 0.5), -0.03, 0.0), Vector3(cover_w, 0.06, seg), &"cover", true, rot)
			var base_a := c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, -h)
			var base_b := c + rot * Vector3(side * KEEL_HALF_WIDTH, 0.0, h)
			var apex_a := c + rot * Vector3(0.0, KEEL_HEIGHT, -h)
			var apex_b := c + rot * Vector3(0.0, KEEL_HEIGHT, h)
			_b.strut(base_a, apex_a, 0.1, &"girder")
			if _is_side_door(za, zb, side):
				# Door out to an engine-gondola catwalk: no wall, no floor girder, a door post aft.
				_b.strut(base_b, apex_b, 0.1, &"girder")
				continue
			# Sloped side wall of the triangular keel: collision only, girders drawn below.
			# Beside a ladder shaft it's cut low so climbers clear it.
			var wall_rot := rot * Basis(Vector3.BACK, -side * wall_angle)
			var f := SHAFT_WALL_HEIGHT / KEEL_HEIGHT if _in_shaft(za, zb, side) else 1.0
			_b.box(c + rot * Vector3(side * KEEL_HALF_WIDTH * (1.0 - f * 0.5), KEEL_HEIGHT * f * 0.5, 0.0), Vector3(wall_len * f, 0.08, seg), &"", true, wall_rot)
			_b.strut(base_a, base_b, 0.12, &"girder")
			if i % 2 == 0:
				_b.strut(base_a, apex_b, 0.07, &"girder")
			else:
				_b.strut(apex_a, base_b, 0.07, &"girder")
		_b.strut(c + rot * Vector3(0.0, KEEL_HEIGHT, -h), c + rot * Vector3(0.0, KEEL_HEIGHT, h), 0.12, &"girder")

		if i % KEEL_LAMP_EVERY == 0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.82, 0.55)
			lamp.light_energy = 1.4
			lamp.omni_range = 9.0
			lamp.position = c + rot * Vector3(0.0, KEEL_HEIGHT - 0.5, 0.0)
			add_child(lamp)
			(layout["keel_lamps"] as Array).append([lamp.position.x, lamp.position.y, lamp.position.z])

	_b.visuals = keel_art == null
	for end_z: float in [zs[0], zs[zs.size() - 1]]:
		var y := ShipDims.keel_floor_y(end_z)
		(layout["keel_ends"] as Array).append([end_z, y])
		_b.box(Vector3(0.0, y + KEEL_HEIGHT * 0.5, end_z), Vector3(KEEL_HALF_WIDTH * 2.0, KEEL_HEIGHT, 0.1), &"girder")
	_b.visuals = true
	if keel_art != null:
		_add_art(keel_art, "KeelArt")


# --- Control car --------------------------------------------------------------

func _build_control_car() -> void:
	var f := car_floor_y
	var w := CAR_HALF_WIDTH
	var hgt := CAR_HEIGHT
	var zf := car_z - CAR_HALF_LENGTH
	var zr := car_z + CAR_HALF_LENGTH
	var zp := car_z + PARTITION_OFFSET
	var outer_w := 2.0 * (w + WALL)

	# Floor: carpet runner on the bridge, riveted plates in nav/comms.
	# Floor plates stop short of the curved lower edges.
	var floor_w := 2.0 * (w - 0.1)
	# Through the rounded nose the floor narrows with it, in short slices.
	var nose_end := zf + CAR_NOSE_LENGTH
	var slices := 8
	for k: int in slices:
		var za := lerpf(zf, nose_end, float(k) / slices)
		var zb := lerpf(zf, nose_end, float(k + 1) / slices)
		var sw := 2.0 * (w * _car_width_scale(za, zf) - 0.1)
		_b.box(Vector3(0.0, f - WALL * 0.5, (za + zb) * 0.5), Vector3(sw, WALL, zb - za), &"carpet")
	_b.box(Vector3(0.0, f - WALL * 0.5, (nose_end + zp) * 0.5), Vector3(floor_w, WALL, zp - nose_end), &"carpet")
	_b.box(Vector3(0.0, f - WALL * 0.5, (zp + zr) * 0.5), Vector3(floor_w, WALL, zr - zp), &"plank")

	# The streamlined shell: the bridge is glazed floor to ceiling and the glass wraps round the
	# curved lower edges and the nose, so the crew can see down past their feet while lining up
	# a bombing run. Nav/comms is solid below and above a band of windows.
	var glass_end := zf + 2.0
	_build_car_shell(f, zf, zp, zr, glass_end)
	for side: float in [-1.0, 1.0]:
		var x := side * (w + WALL * 0.5)
		# Curtains, half drawn, in nav/comms.
		_b.box(Vector3(x - side * 0.08, f + 1.55, zp + 0.5), Vector3(0.03, 0.95, 0.6), &"curtain", false)
		_b.box(Vector3(x - side * 0.08, f + 1.55, zr - 1.6), Vector3(0.03, 0.95, 0.6), &"curtain", false)

	# Rear wall.
	_b.box(Vector3(0.0, f + hgt * 0.5, zr + WALL * 0.5), Vector3(outer_w, hgt, WALL), &"car_wall")
	# Partition between bridge and nav/comms, with a doorway.
	var pw := w - DOOR_HALF_WIDTH
	for side: float in [-1.0, 1.0]:
		_b.box(Vector3(side * (DOOR_HALF_WIDTH + pw * 0.5), f + hgt * 0.5, zp), Vector3(pw, hgt, 0.08), &"car_wall")
	_b.box(Vector3(0.0, f + 2.2, zp), Vector3(DOOR_HALF_WIDTH * 2.0, 0.4, 0.08), &"car_wall")

	# Roof: glazed over the front of the bridge (part of the shell), hatch up to the keel at the rear.
	var ry := f + hgt + WALL * 0.5
	_b.box(Vector3(0.0, ry, (glass_end + hatch_z0) * 0.5), Vector3(outer_w, WALL, hatch_z0 - glass_end), &"car_wall")
	var hw := HATCH_HALF_WIDTH
	var hx := HATCH_X
	for span: Vector2 in [Vector2(-(w + WALL), hx - hw), Vector2(hx + hw, w + WALL)]:
		_b.box(Vector3((span.x + span.y) * 0.5, ry, (hatch_z0 + hatch_z1) * 0.5), Vector3(span.y - span.x, WALL, hatch_z1 - hatch_z0), &"car_wall")
	_b.box(Vector3(0.0, ry, (hatch_z1 + zr + WALL) * 0.5), Vector3(outer_w, WALL, zr + WALL - hatch_z1), &"car_wall")

	# Shaft from the roof hatch up to the keel floor.
	var keel_lo := minf(ShipDims.keel_floor_y(hatch_z0), ShipDims.keel_floor_y(hatch_z1))
	var keel_hi := maxf(ShipDims.keel_floor_y(hatch_z0), ShipDims.keel_floor_y(hatch_z1))
	var y_bot := f + hgt + WALL
	var y_top := keel_lo - 0.06
	var ym := (y_top + y_bot) * 0.5
	var sh := y_top - y_bot
	var hz := hatch_z1 - hatch_z0
	for side: float in [-1.0, 1.0]:
		_b.box(Vector3(hx + side * (hw + 0.04), ym, (hatch_z0 + hatch_z1) * 0.5), Vector3(0.08, sh, hz + 0.16), &"car_wall")
	_b.box(Vector3(hx, ym, hatch_z0 - 0.04), Vector3(2.0 * hw, sh, 0.08), &"car_wall")
	_b.box(Vector3(hx, ym, hatch_z1 + 0.04), Vector3(2.0 * hw, sh, 0.08), &"car_wall")

	# Ladder on the aft side of the shaft, from the car floor to above the keel floor.
	var ladder_z := hatch_z1 - 0.08
	var ladder_top := keel_hi + 1.0
	for side: float in [-1.0, 1.0]:
		_b.strut(Vector3(hx + side * 0.22, f, ladder_z), Vector3(hx + side * 0.22, ladder_top, ladder_z), 0.05, &"brass")
	var rung_y := f + 0.3
	while rung_y < ladder_top - 0.3:
		_b.box(Vector3(hx, rung_y, ladder_z), Vector3(0.44, 0.035, 0.035), &"brass", false)
		rung_y += 0.3
	# The grab zone is a slot beside the rungs, so you take the ladder already under the opening
	# rather than under the roof's lip.
	_add_ladder(Vector3(hx, (f + ladder_top) * 0.5, ladder_z - LADDER_GRAB_DEPTH * 0.5), Vector3(0.7, ladder_top - f, LADDER_GRAB_DEPTH), Vector3.BACK)

	_build_bridge_fixtures(f, zf, zp)
	_build_navcomms_fixtures(f, zp, zr)

	# Hangers from the car roof up to the hull.
	var hull_y := ShipDims.keel_floor_y(car_z) - ShipDims.KEEL_FLOOR_OFFSET
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var top := Vector3(sx * w * 0.9, f + hgt + WALL, car_z + sz * (CAR_HALF_LENGTH - 0.6))
			_b.strut(top, Vector3(sx * 2.4, hull_y + 0.3, top.z + sz * 1.5), 0.08, &"girder")

	for lamp_z: float in [zf + 2.5, zp + 2.0]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.82, 0.55)
		lamp.light_energy = 0.9 if lamp_z < zp else 1.3
		lamp.omni_range = 5.0
		lamp.shadow_enabled = lamp_z > zp
		lamp.position = Vector3(0.0, f + hgt - 0.35, lamp_z)
		add_child(lamp)
	var probe := ReflectionProbe.new()
	probe.name = "NavCommsProbe"
	probe.position = Vector3(0.0, f + hgt * 0.5, (zp + zr) * 0.5)
	probe.size = Vector3(w * 2.0, hgt, zr - zp)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)


func _build_bridge_fixtures(f: float, zf: float, zp: float) -> void:
	# Helm wheel (rudder): front centre, facing aft.
	_b.box(Vector3(0.0, f + 0.5, zf + 0.55), Vector3(0.2, 1.0, 0.2), &"wood")
	_add_station(WheelStation.make_helm(), Transform3D(Basis.IDENTITY, Vector3(0.0, f, zf + 0.75)))
	# Elevator wheel (altitude): port side, facing inboard; the operator faces port.
	_b.box(Vector3(-1.34, f + 0.5, zf + 2.4), Vector3(0.2, 1.0, 0.2), &"wood")
	_add_station(WheelStation.make_elevator(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.12, f, zf + 2.4)))
	# Gas valves (with the buoyancy gauges) and the ballast panel, starboard side, facing
	# inboard; the operator faces starboard.
	var face_stbd := Basis(Vector3.UP, -PI * 0.5)
	_add_station(GasValveStation.make(), Transform3D(face_stbd, Vector3(1.32, f, zf + 2.2)))
	_add_station(BallastStation.make(), Transform3D(face_stbd, Vector3(1.32, f, zf + 3.3)))
	# Engine telegraphs in the front corners (aft of the round nose): one per side, each orders
	# that side's gondolas.
	for side: int in [-1, 1]:
		_b.box(Vector3(float(side) * 1.1, f + 0.55, zf + 1.0), Vector3(0.25, 1.1, 0.25), &"", true)
		_add_station(TelegraphStation.make(side), Transform3D(Basis.IDENTITY, Vector3(float(side) * 1.1, f, zf + 1.0)))
	# Speaking tube by the partition, port side: crew orders from the bridge (DESIGN.md §4.4).
	_add_station(CommsStation.make_tube("Tube_Bridge", "the bridge speaking tube"), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.9, f, zp - 0.4)))


func _build_navcomms_fixtures(f: float, zp: float, zr: float) -> void:
	# Fold-down chart table, starboard.
	_b.box(Vector3(1.25, f + 0.9, zp + 1.4), Vector3(0.6, 0.05, 1.2), &"wood")
	# Radio operator's desk and set, port, with the internal comms panel (crew orders).
	_b.box(Vector3(-1.25, f + 0.75, zp + 1.5), Vector3(0.6, 0.05, 1.4), &"wood")
	_b.box(Vector3(-1.4, f + 1.08, zp + 1.5), Vector3(0.35, 0.6, 0.7), &"gunmetal")
	_add_station(CommsStation.make(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.95, f, zp + 1.5)))
	# Leather seats on tubular frames.
	for seat_x: float in [-0.75, 0.75]:
		_b.box(Vector3(seat_x, f + 0.45, zp + 1.5), Vector3(0.45, 0.08, 0.45), &"leather")
		_b.box(Vector3(seat_x, f + 0.75, zp + 1.75), Vector3(0.45, 0.55, 0.08), &"leather", false)
	# Canvas bunk slung overhead, port.
	_b.box(Vector3(-1.15, f + 2.05, zr - 2.0), Vector3(0.7, 0.05, 1.9), &"curtain", false)
	# Overhead tank, starboard.
	var tank := CylinderMesh.new()
	tank.top_radius = 0.18
	tank.bottom_radius = 0.18
	tank.height = 2.5
	_b.mesh(tank, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.25, f + 2.15, zp + 2.2)), &"gondola")
	# Carrier-pigeon crate.
	_b.box(Vector3(-1.2, f + 0.2, zr - 0.7), Vector3(0.5, 0.4, 0.6), &"wood")


func _glass_panel(node_name: String, centre: Vector3, size: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	_b.mesh(m, Transform3D(Basis.IDENTITY, centre), &"glass", node_name)
	_b.box(centre, size, &"", true)


func _add_ladder(centre: Vector3, size: Vector3, facing: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Ladder_%d" % _ladder_count
	_ladder_count += 1
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitorable = false
	area.position = centre
	area.set_meta(&"facing", facing)
	area.set_meta(&"top", centre.y + size.y * 0.5)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Player:
			(body as Player).ladder_entered(area)
	)
	area.body_exited.connect(func(body: Node3D) -> void:
		if body is Player:
			(body as Player).ladder_exited(area)
	)
	add_child(area)


# --- Visual-only exterior parts (walkable from M3) ----------------------------

## Chin turret: an open gun tub hanging out of the keel forward of and above the control car
## (DESIGN.md §5.2). Reached by a ladder down through a hatch in the keel floor.
func _build_turret_pit() -> void:
	var y := turret_floor_y
	var zc := turret_z + 0.2
	var keel_y := ShipDims.keel_floor_y(turret_z)
	var hull_y := keel_y - ShipDims.KEEL_FLOOR_OFFSET
	var hz0 := turret_z + 0.5
	var hz1 := turret_z + 1.5

	# Tub floor (round visual, square collider kept inside by the wall) and waist-high wall.
	var disc := CylinderMesh.new()
	disc.top_radius = TUB_RADIUS
	disc.bottom_radius = TUB_RADIUS
	disc.height = 0.08
	disc.radial_segments = 24
	_b.mesh(disc, Transform3D(Basis.IDENTITY, Vector3(0.0, y - 0.04, zc)), &"plank", "TurretTubFloor")
	_b.box(Vector3(0.0, y - 0.04, zc), Vector3(TUB_RADIUS * 2.0, 0.08, TUB_RADIUS * 2.0), &"", true)
	var segs := 18
	var seg_w := 2.0 * TUB_RADIUS * sin(PI / segs) + 0.06
	for i: int in segs:
		var a := TAU * (float(i) + 0.5) / segs
		var c := Vector3(sin(a) * TUB_RADIUS, y + TUB_WALL * 0.5, zc + cos(a) * TUB_RADIUS)
		_b.box(c, Vector3(seg_w, TUB_WALL, 0.08), &"gondola", true, Basis(Vector3.UP, a))
	# Hangers from the tub rim up to the hull.
	# (Spread wide of the aft quarter, where the access shaft comes down.)
	for a: float in [PI * 0.5, PI * 0.8, PI * 1.2, PI * 1.5]:
		var rim := Vector3(sin(a) * TUB_RADIUS, y + TUB_WALL, zc + cos(a) * TUB_RADIUS)
		_b.strut(rim, Vector3(sin(a) * 1.0, hull_y + 0.3, zc + cos(a) * 1.0), 0.08, &"girder")

	# Short shaft through the hull bottom, and the ladder from the tub floor to the keel.
	var hw := HATCH_HALF_WIDTH
	var hx := HATCH_X
	var y_top := minf(ShipDims.keel_floor_y(hz0), ShipDims.keel_floor_y(hz1)) - 0.06
	var ym := (y_top + hull_y) * 0.5
	var sh := maxf(y_top - hull_y, 0.1)
	for side: float in [-1.0, 1.0]:
		_b.box(Vector3(hx + side * (hw + 0.04), ym, (hz0 + hz1) * 0.5), Vector3(0.08, sh, hz1 - hz0 + 0.16), &"car_wall")
	_b.box(Vector3(hx, ym, hz0 - 0.04), Vector3(2.0 * hw, sh, 0.08), &"car_wall")
	_b.box(Vector3(hx, ym, hz1 + 0.04), Vector3(2.0 * hw, sh, 0.08), &"car_wall")
	var ladder_z := hz1 - 0.08
	var ladder_top := maxf(ShipDims.keel_floor_y(hz0), ShipDims.keel_floor_y(hz1)) + 1.0
	for side: float in [-1.0, 1.0]:
		_b.strut(Vector3(hx + side * 0.22, y, ladder_z), Vector3(hx + side * 0.22, ladder_top, ladder_z), 0.05, &"brass")
	var rung_y := y + 0.3
	while rung_y < ladder_top - 0.3:
		_b.box(Vector3(hx, rung_y, ladder_z), Vector3(0.44, 0.035, 0.035), &"brass", false)
		rung_y += 0.3
	_add_ladder(Vector3(hx, (y + ladder_top) * 0.5, ladder_z - LADDER_GRAB_DEPTH * 0.5), Vector3(0.7, ladder_top - y, LADDER_GRAB_DEPTH), Vector3.BACK)

	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.62)
	lamp.light_energy = 0.6
	lamp.omni_range = 4.0
	lamp.position = Vector3(0.0, hull_y - 0.2, zc)
	add_child(lamp)

	_add_station(TurretStation.make("ChinTurret", "the chin turret"), Transform3D(Basis.IDENTITY, Vector3(0.0, y, turret_z - 0.5)))


## True if the keel's `side` (x sign) is free of doors, ladders and floor hatches between z0 and
## z1, so bay contents can go there.
func keel_side_clear(z0: float, z1: float, side: float) -> bool:
	var ext := ShipDims.keel_extent()
	if z0 < ext.x + 1.0 or z1 > ext.y - 1.0:
		return false
	if z1 > _bay.x - 1.0 and z0 < _bay.y + 1.0:
		return false
	for hz: Vector2 in _hatches:
		if z1 > hz.x - 0.6 and z0 < hz.y + 0.6:
			return false
	for d: Vector3 in _side_doors + _shafts:
		if z1 > d.x - 0.6 and z0 < d.y + 0.6 and signf(d.z) == signf(side):
			return false
	return true


func _in_shaft(za: float, zb: float, side: float) -> bool:
	for d: Vector3 in _shafts:
		if za >= d.x - 0.001 and zb <= d.y + 0.001 and signf(d.z) == signf(side):
			return true
	return false


func _is_side_door(za: float, zb: float, side: float) -> bool:
	for d: Vector3 in _side_doors:
		if za >= d.x - 0.001 and zb <= d.y + 0.001 and signf(d.z) == signf(side):
			return true
	return false


## Centres of the two engine blocks in gondola i, inboard first (ship space).
func engine_blocks(i: int) -> Array[Vector3]:
	var c := gondola_centre(i)
	var side: float = (ENGINE_GONDOLAS[i] as Vector2).x
	var y := c.y - GONDOLA_HALF.y + ENGINE_BLOCK_SIZE.y * 0.5
	var zc := c.z + 2.0
	return [Vector3(c.x - side * 0.8, y, zc), Vector3(c.x + side * 0.8, y, zc)]


## Centre of engine gondola i (ship space).
func gondola_centre(i: int) -> Vector3:
	var g: Vector2 = ENGINE_GONDOLAS[i]
	var r := ShipDims.hull_radius(g.y)
	var theta := deg_to_rad(52.0)
	var attach := Vector3(g.x * r * cos(theta), ShipDims.AXIS_Y - r * sin(theta), g.y)
	return attach + Vector3(g.x * 2.0, -3.6, 0.0)


## Engine gondolas (DESIGN.md §5.2): a hollow room hung under the hull, reached from a door in
## the keel's side wall down an external catwalk. Engine controls forward, a gun at an open
## window in the outboard wall, and two engines aft of the door either side of a centre aisle.
func _build_engine_gondolas() -> void:
	var art_scene: PackedScene = null
	if ResourceLoader.exists(GONDOLA_MODEL_PATH):
		art_scene = load(GONDOLA_MODEL_PATH) as PackedScene
	var port_scene: PackedScene = null
	if art_scene != null and ResourceLoader.exists(GONDOLA_PORT_MODEL_PATH):
		port_scene = load(GONDOLA_PORT_MODEL_PATH) as PackedScene
	var rig_art: PackedScene = null
	if ResourceLoader.exists(RIGGING_MODEL_PATH):
		rig_art = load(RIGGING_MODEL_PATH) as PackedScene
	for idx: int in ENGINE_GONDOLAS.size():
		var g: Vector2 = ENGINE_GONDOLAS[idx]
		var side := g.x
		var z := g.y
		var r := ShipDims.hull_radius(z)
		var theta := deg_to_rad(52.0)
		var attach := Vector3(side * r * cos(theta), ShipDims.AXIS_Y - r * sin(theta), z)
		var c := gondola_centre(idx)
		var hw := GONDOLA_HALF.x
		var hh := GONDOLA_HALF.y
		var hl := GONDOLA_HALF.z
		var floor_y := c.y - hh
		var roof_y := c.y + hh
		# Struts up to the hull.
		_b.visuals = rig_art == null
		_b.strut(attach + Vector3(0.0, 0.0, -3.0), Vector3(c.x, roof_y, z - 3.0), 0.15, &"girder")
		_b.strut(attach + Vector3(0.0, 0.0, 3.0), Vector3(c.x, roof_y, z + 3.0), 0.15, &"girder")
		# With the model, the room's grey-box visuals go; its collision stays.
		_b.visuals = art_scene == null
		# Floor and roof.
		_b.box(Vector3(c.x, floor_y - 0.05, z), Vector3(2.0 * hw, 0.1, 2.0 * hl), &"plank")
		_b.box(Vector3(c.x, roof_y + 0.05, z), Vector3(2.0 * hw, 0.1, 2.0 * hl), &"gondola")
		# Outboard wall: solid to waist height, glass above, with an open window at the gun.
		var xo := c.x + side * hw
		var gz := z + GONDOLA_GUN_Z
		_b.box(Vector3(xo, floor_y + 0.5, z), Vector3(WALL, 1.0, 2.0 * hl), &"gondola")
		var w0 := gz - GONDOLA_WINDOW_HALF
		var w1 := gz + GONDOLA_WINDOW_HALF
		_glass_panel("EngineGondola_%d_glass" % idx, Vector3(xo, floor_y + 1.8, (z - hl + w0) * 0.5), Vector3(WALL * 0.5, 1.6, w0 - (z - hl)))
		_glass_panel("EngineGondola_%d_glass_aft" % idx, Vector3(xo, floor_y + 1.8, (w1 + z + hl) * 0.5), Vector3(WALL * 0.5, 1.6, z + hl - w1))
		_b.box(Vector3(xo, roof_y - 0.15, gz), Vector3(WALL, 0.3, w1 - w0), &"gondola")
		# Inboard wall with the catwalk door amidships.
		var xi := c.x - side * hw
		var door := GONDOLA_DOOR_HALF
		for sgn: float in [-1.0, 1.0]:
			_b.box(Vector3(xi, c.y, z + sgn * (door + hl) * 0.5), Vector3(WALL, 2.0 * hh, hl - door), &"gondola")
		_b.box(Vector3(xi, (floor_y + 2.3 + roof_y) * 0.5, z), Vector3(WALL, roof_y - floor_y - 2.3, 2.0 * door), &"gondola")
		# End walls.
		for sgn: float in [-1.0, 1.0]:
			_b.box(Vector3(c.x, c.y, z + sgn * hl), Vector3(2.0 * hw, 2.0 * hh, WALL), &"gondola")
		# Two engines either side of the centre aisle, on a shared gearbox at the aft wall.
		for e: Vector3 in engine_blocks(idx):
			_b.box(e, ENGINE_BLOCK_SIZE, &"gunmetal")
		_b.box(Vector3(c.x, floor_y + 0.35, z + hl - 0.3), Vector3(2.0 * hw - 0.2, 0.7, 0.4), &"gunmetal")
		# Pusher propeller aft.
		var prop := CylinderMesh.new()
		prop.top_radius = 2.3
		prop.bottom_radius = 2.3
		prop.height = 0.04
		prop.radial_segments = 24
		var prop_mi := _b.mesh(prop, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0.0, 0.0, hl + 0.6)), &"prop", "EngineGondola_%d_Prop" % idx)
		_b.visuals = true
		if art_scene != null:
			var own_port := side < 0.0 and port_scene != null
			var art := _add_art(port_scene if own_port else art_scene, "EngineGondola_%d_Art" % idx)
			var flip := 1.0 if own_port else side
			art.transform = Transform3D(Basis.from_scale(Vector3(flip, 1.0, 1.0)), c)
			_props.append(art.find_child("EngineGondola_prop", true, false) as Node3D)
			# The mirrored prop's blades are pitched the other way, so it turns the other way.
			_prop_axes.append(Vector3.FORWARD if own_port else Vector3.BACK)
		else:
			_props.append(prop_mi)
			_prop_axes.append(Vector3.UP) # the disc is a cylinder laid along z
		_prop_spin.append(0.0)
		# Catwalk from the keel door down to the gondola door, with hand rails.
		_b.visuals = rig_art == null
		var ends := catwalk_ends(idx)
		var a := ends[0]
		var b := ends[1]
		(layout["gondolas"] as Array).append({
			"side": side, "z": z, "centre": [c.x, c.y, c.z], "attach": [attach.x, attach.y, attach.z],
			"roof_y": roof_y, "floor_y": floor_y, "catwalk_a": [a.x, a.y, a.z], "catwalk_b": [b.x, b.y, b.z],
			"catwalk_half_width": CATWALK_HALF_WIDTH, "strut_dz": 3.0})
		var d := b - a
		var rot := GreyboxBuilder.basis_along(d)
		var mid := (a + b) * 0.5
		_b.box(mid + rot * Vector3(0.0, -0.03, 0.0), Vector3(2.0 * CATWALK_HALF_WIDTH, 0.06, d.length()), &"plank", true, rot)
		for sgn: float in [-1.0, 1.0]:
			var off := Vector3(0.0, 0.0, sgn * (CATWALK_HALF_WIDTH + 0.05))
			_b.box(mid + off + Vector3(0.0, 0.55, 0.0), Vector3(0.05, 1.0, d.length()), &"", true, rot)
			_b.strut(a + off + Vector3(0.0, 1.0, 0.0), b + off + Vector3(0.0, 1.0, 0.0), 0.05, &"gunmetal")
		_b.visuals = true
		# Stations: engine controls at the forward wall; the aft gun on the roof, facing aft.
		_add_station(EngineStation.make(idx), Transform3D(Basis.IDENTITY, Vector3(c.x, floor_y, z - hl + 0.3)))
		# The gun faces out of the window; its gunner stands in the aisle.
		var gun_xf := Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(c.x + side * (hw - 0.5), floor_y, gz))
		_add_station(TurretStation.make("GondolaGun_%d" % idx, "the gondola %d gun" % (idx + 1), GunData.window_gun()), gun_xf)
	if rig_art != null:
		_add_art(rig_art, "GondolaRiggingArt")


## Spin each propeller with its gondola's throttle (replicated, so clients see it too).
func _process(delta: float) -> void:
	var g := get_tree().get_first_node_in_group("game") as Game
	if g == null or g.ship_controller == null:
		return
	for i: int in _props.size():
		var target := g.ship_controller.engine_throttle(i) * PROP_REV_PER_S
		_prop_spin[i] = move_toward(_prop_spin[i], target, PROP_SPIN_RATE * PROP_REV_PER_S * delta)
		var p := _props[i]
		if p != null:
			p.rotate_object_local(_prop_axes[i], _prop_spin[i] * TAU * delta)


# --- Hull turrets: top, nose and tail (DESIGN.md §5.2) ---------------------------

func _build_hull_turrets() -> void:
	# Dorsal gun and observation point: on the hull's back at the forward end of the dorsal
	# catwalk, up a short ladder through the envelope.
	var zt := dorsal_gun_z
	var y_top := ShipDims.AXIS_Y + ShipDims.hull_radius(zt) + 0.1
	# Facing forward: you step off the catwalk onto the landing aft of it, climb looking towards
	# the gun, and step forward over the top onto the platform (art-polish-list.md item 14).
	_shaft_ladder(zt, ShipDims.dorsal_floor_y(zt), y_top, Vector3.FORWARD)
	_platform(Vector3(0.0, y_top, zt - 0.75), Vector2(1.3, 1.85), zt)
	_add_station(TurretStation.make("TopTurret", "the dorsal gun"), Transform3D(Basis.IDENTITY, Vector3(0.0, y_top, zt - 1.6)))
	# Nose and tail: a short ladder up from the end of the keel to a platform in the hull's tip.
	for end: float in [-1.0, 1.0]:
		var port := end_port(end)
		var zl := port.x
		var yk := ShipDims.keel_floor_y(zl)
		var yp := port.y
		var z_tip := port.z
		_shaft_ladder(zl, yk, yp, Vector3.FORWARD if end < 0.0 else Vector3.BACK)
		# Floor runs on past the ladder, so the guard behind it is clear of a climber.
		var z0 := zl - end * 0.9
		var zp := _end_platform_tip(end)
		_platform(Vector3(0.0, yp, (z0 + zp) * 0.5), Vector2(END_PLATFORM_HALF, absf(zp - z0) * 0.5), zl, true)
		_end_turret(end, zp)
		var turret_name := "NoseTurret" if end < 0.0 else "TailTurret"
		var basis := Basis.IDENTITY if end < 0.0 else Basis(Vector3.UP, PI)
		_add_station(TurretStation.make(turret_name, "the %s turret" % ("nose" if end < 0.0 else "tail"), GunData.dome_gun()), Transform3D(basis, Vector3(0.0, yp, z_tip)))


## The glazed dome at the nose (end -1) or tail (end 1): the platform's floor on into it, walls
## a little inside the glass as collision, and (grey-box) the glass with its frames and a rim.
func _end_turret(end: float, zp: float) -> void:
	var c := end_turret_centre(end)
	var yf := ShipDims.side_catwalk_y()
	var dy := yf - c.y
	var reach := sqrt(DOME_RADIUS * DOME_RADIUS - dy * dy) - 0.35
	var zf := c.z + end * reach
	var vis := _b.visuals
	_b.visuals = vis and _internals_art == null
	_floor_piece(-0.8, 0.8, minf(zp, zf), maxf(zp, zf), yf - 0.05)
	_b.visuals = vis
	for sx: float in [-END_PLATFORM_HALF, END_PLATFORM_HALF]:
		_b.box(Vector3(sx, yf + 1.0, (zp + zf) * 0.5), Vector3(0.05, 2.0, absf(zf - zp)), &"", true)
	_b.box(Vector3(0.0, yf + 1.0, zf), Vector3(2.0 * END_PLATFORM_HALF, 2.0, 0.05), &"", true)
	(layout["end_turrets"] as Array).append({"end": end, "c": [c.x, c.y, c.z], "r": DOME_RADIUS, "floor_y": yf, "zp": zp, "zf": zf})
	_b.visuals = vis and _internals_art == null
	var glass := SphereMesh.new()
	glass.radius = DOME_RADIUS
	glass.height = DOME_RADIUS
	glass.is_hemisphere = true
	# The hemisphere's dome points up +Y; turn it to point out along the ship.
	_b.mesh(glass, Transform3D(Basis(Vector3.RIGHT, end * PI * 0.5), c), &"glass", "EndTurret_%s_glass" % ("Nose" if end < 0.0 else "Tail"))
	var rim := TorusMesh.new()
	rim.inner_radius = DOME_RADIUS - 0.06
	rim.outer_radius = DOME_RADIUS + 0.08
	_b.mesh(rim, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), &"gunmetal")
	_b.visuals = vis


## A ladder beside the keel walkway at z, from the keel floor (y0) to a platform at y1.
## `facing` is the way a climber faces (towards the rungs); stepping off at the top moves that way.
func _shaft_ladder(z: float, y0: float, y1: float, facing: Vector3, side: float = SHAFT_SIDE) -> void:
	var x := side * SHAFT_X
	var rung_z := z + facing.z * 0.3
	var top := y1 + 1.0
	(layout["ladders"] as Array).append({"x": x, "z": z, "rung_z": rung_z, "y0": y0, "y1": y1, "top": top, "facing_z": facing.z})
	var vis := _b.visuals
	_b.visuals = vis and _internals_art == null
	for sgn: float in [-1.0, 1.0]:
		_b.strut(Vector3(x + sgn * 0.22, y0, rung_z), Vector3(x + sgn * 0.22, top, rung_z), 0.05, &"brass")
	var rung_y := y0 + 0.3
	while rung_y < top - 0.3:
		_b.box(Vector3(x, rung_y, rung_z), Vector3(0.44, 0.035, 0.035), &"brass", false)
		rung_y += 0.3
	_b.visuals = vis
	_add_ladder(Vector3(x, (y0 + top) * 0.5, z), Vector3(0.6, top - y0, 0.5), facing)


## A railed platform: floor top at centre.y, half extents (x, z), with a ladder hole at
## (SHAFT_X, hole_z) when hole_z falls inside it. `open_end` leaves the end away from the ladder
## unrailed (it opens into an end turret).
func _platform(centre: Vector3, half: Vector2, hole_z: float, open_end: bool = false) -> void:
	var x0 := centre.x - half.x
	var x1 := centre.x + half.x
	var z0 := centre.z - half.y
	var z1 := centre.z + half.y
	var y := centre.y - 0.05
	var hole := hole_z > z0 and hole_z < z1
	var open_z := 99999.0
	if open_end:
		open_z = z0 if absf(hole_z - z1) < absf(hole_z - z0) else z1
	# The end beside the ladder hole: an invisible guard only, no rail drawn (the ladder's there).
	var ladder_z := 99999.0
	if hole:
		ladder_z = z0 if absf(hole_z - z0) < absf(hole_z - z1) else z1
	(layout["platforms"] as Array).append({"x0": x0, "x1": x1, "z0": z0, "z1": z1, "y": centre.y, "hole": hole, "open_z": open_z, "ladder_z": ladder_z,
		"hole_x0": SHAFT_SIDE * SHAFT_X - 0.45, "hole_x1": SHAFT_SIDE * SHAFT_X + 0.45, "hole_z0": hole_z - 0.45, "hole_z1": hole_z + 0.45})
	var vis := _b.visuals
	_b.visuals = vis and _internals_art == null
	if hole_z > z0 and hole_z < z1:
		var hx0 := SHAFT_SIDE * SHAFT_X - 0.45
		var hx1 := SHAFT_SIDE * SHAFT_X + 0.45
		var hz0 := hole_z - 0.45
		var hz1 := hole_z + 0.45
		_floor_piece(x0, x1, z0, hz0, y)
		_floor_piece(x0, x1, hz1, z1, y)
		_floor_piece(x0, hx0, hz0, hz1, y)
		_floor_piece(hx1, x1, hz0, hz1, y)
	else:
		_floor_piece(x0, x1, z0, z1, y)
	# Rails: collision all round, drawn as a top bar.
	for sx: float in [x0, x1]:
		_b.box(Vector3(sx, centre.y + 0.5, centre.z), Vector3(0.05, 1.0, 2.0 * half.y), &"", true)
		_b.strut(Vector3(sx, centre.y + 1.0, z0), Vector3(sx, centre.y + 1.0, z1), 0.05, &"gunmetal")
	for sz: float in [z0, z1]:
		if sz == open_z:
			continue
		_b.box(Vector3(centre.x, centre.y + 0.5, sz), Vector3(2.0 * half.x, 1.0, 0.05), &"", true)
		if sz == ladder_z:
			continue
		_b.strut(Vector3(x0, centre.y + 1.0, sz), Vector3(x1, centre.y + 1.0, sz), 0.05, &"gunmetal")
	_b.visuals = vis


func _floor_piece(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	if x1 - x0 < 0.01 or z1 - z0 < 0.01:
		return
	_b.box(Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.1, z1 - z0), &"plank")


# --- Speaking tubes (DESIGN.md §4.4) ---------------------------------------------------

## Speaking tubes along the keel and on the dorsal catwalk: crew orders from anywhere along the
## ship. Each horn hangs on the port side; its user stands on the walkway facing it.
const KEEL_TUBE_Z := [-54.0, -1.5, 36.0, 71.0]
const DORSAL_TUBE_Z := -6.0


func _build_speaking_tubes() -> void:
	var face_port := Basis(Vector3.UP, PI * 0.5)
	for i: int in KEEL_TUBE_Z.size():
		var z: float = KEEL_TUBE_Z[i]
		_add_station(CommsStation.make_tube("Tube_Keel_%d" % (i + 1), "the keel speaking tube (%s)" % _tube_place(z)),
			Transform3D(face_port, Vector3(-0.5, ShipDims.keel_floor_y(z), z)))
	_add_station(CommsStation.make_tube("Tube_Dorsal", "the dorsal speaking tube"),
		Transform3D(face_port, Vector3(-0.5, ShipDims.dorsal_floor_y(DORSAL_TUBE_Z), DORSAL_TUBE_Z)))


static func _tube_place(z: float) -> String:
	if z < -30.0:
		return "forward"
	if z < 20.0:
		return "amidships"
	return "aft" if z < 50.0 else "far aft"


# --- Ring ladders and the dorsal catwalk (DESIGN.md §5.3) -------------------------

## A ladder at every frame ring inside the keel's length, except where it would clash with a
## hatch or an end ladder. It goes on the starboard side unless a starboard gondola door is there.
func _plan_ring_ladders(ext: Vector2) -> void:
	ring_ladders.clear()
	for i: int in ShipDims.FRAME_RINGS:
		var z := ShipDims.frame_z(i)
		if z < ext.x + 1.6 or z > ext.y - 1.6:
			continue
		var clash := false
		for hz: Vector2 in _hatches:
			if z > hz.x - 1.2 and z < hz.y + 1.2:
				clash = true
		if clash:
			continue
		var side := SHAFT_SIDE
		for d: Vector3 in _side_doors:
			if z > d.x - 1.2 and z < d.y + 1.2 and signf(d.z) == signf(side):
				side = -side
		for d: Vector3 in _side_doors:
			if z > d.x - 1.2 and z < d.y + 1.2 and signf(d.z) == signf(side):
				clash = true
		if not clash:
			ring_ladders.append(Vector2(z, side))


## The dorsal catwalk: a single narrow plank inside the envelope above the gas cells, the length
## of the keel (DESIGN.md §5.3). A handline on the port side; on starboard an invisible guard
## with gaps where the ring ladders come up beside the plank onto small landings (the dorsal
## gun's ladder starts from one too).
func _build_dorsal() -> void:
	var ext := ShipDims.keel_extent()
	var hw := ShipDims.DORSAL_HALF_WIDTH
	# The invisible guards stand a body's radius out from the plank's edges, so a walker's centre
	# can reach the edge (the plank is barely wider than a body).
	var guard_x := hw + PLAYER_RADIUS
	# Landings: (z0, z1, side). Guards are gapped from the ladder hole to the landing's end.
	var landings: Array[Vector3] = []
	var gaps: Array[Vector3] = []
	var zs: Array[float] = []
	var z := ext.x
	while z < ext.y:
		zs.append(z)
		z += BAY_LENGTH
	zs.append(ext.y)
	for rl: Vector2 in ring_ladders:
		_shaft_ladder(rl.x, ShipDims.keel_floor_y(rl.x), ShipDims.dorsal_floor_y(rl.x), Vector3.BACK, rl.y)
		landings.append(Vector3(rl.x + 0.45, rl.x + 1.2, rl.y))
		gaps.append(Vector3(rl.x - 0.45, rl.x + 1.2, rl.y))
	# The dorsal gun's ladder faces forward (rungs at dorsal_gun_z - 0.3): its landing runs aft
	# from under the rails, where the climber stands.
	landings.append(Vector3(dorsal_gun_z - 0.35, dorsal_gun_z + 1.2, SHAFT_SIDE))
	gaps.append(landings[landings.size() - 1])
	for l: Vector3 in gaps:
		zs.append(l.x)
		zs.append(l.y)
	for l: Vector3 in landings:
		zs.append(l.x)
	zs.sort()
	_b.visuals = _internals_art == null
	for i: int in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		if zb - za < 0.01:
			continue
		var a := Vector3(0.0, ShipDims.dorsal_floor_y(za), za)
		var b := Vector3(0.0, ShipDims.dorsal_floor_y(zb), zb)
		var c := (a + b) * 0.5
		var rot := GreyboxBuilder.basis_along(b - a)
		var seg := (b - a).length()
		_b.box(c + rot * Vector3(0.0, -0.03, 0.0), Vector3(2.0 * hw, 0.06, seg), &"plank", true, rot)
		var open := [false, false] # port, starboard guard gapped for a landing
		for l: Vector3 in gaps:
			if za >= l.x - 0.001 and zb <= l.y + 0.001:
				open[0 if l.z < 0.0 else 1] = true
		(layout["dorsal"] as Array).append({"za": za, "zb": zb, "ya": a.y, "yb": b.y, "hw": hw, "index": i, "open": open})
		for k: int in 2:
			if open[k]:
				continue
			var sx := -1.0 if k == 0 else 1.0
			_b.box(c + rot * Vector3(sx * guard_x, 0.5, 0.0), Vector3(0.05, 1.0, seg), &"", true, rot)
			if k == 0:
				_b.strut(a + Vector3(-hw, 1.0, 0.0), b + Vector3(-hw, 1.0, 0.0), 0.03, &"gunmetal")
		if i % KEEL_LAMP_EVERY == 0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.82, 0.55)
			lamp.light_energy = 1.0
			lamp.omni_range = 7.0
			lamp.position = c + Vector3(0.0, 1.6, 0.0)
			add_child(lamp)
			(layout["dorsal_lamps"] as Array).append([lamp.position.x, lamp.position.y, lamp.position.z])
	# The landings: floor from the plank's edge out past the ladder, guarded round the outside.
	for l: Vector3 in landings:
		var side := l.z
		var y := ShipDims.dorsal_floor_y((l.x + l.y) * 0.5)
		var xi := side * hw
		var xo := side * ShipDims.DORSAL_LANDING_X
		var cx := (xi + xo) * 0.5
		var w := absf(xo - xi)
		_b.box(Vector3(cx, y - 0.03, (l.x + l.y) * 0.5), Vector3(w, 0.06, l.y - l.x), &"plank", true)
		_b.box(Vector3(xo, y + 0.5, (l.x + l.y) * 0.5), Vector3(0.05, 1.0, l.y - l.x), &"", true)
		# The aft guard starts where the plank's own guard stands, clear of a walker on the plank.
		var ga := side * guard_x
		_b.box(Vector3((ga + xo) * 0.5, y + 0.5, l.y), Vector3(absf(xo - ga), 1.0, 0.05), &"", true)
		(layout["dorsal_landings"] as Array).append({"z0": l.x, "z1": l.y, "side": side, "y": y, "x_in": hw, "x_out": ShipDims.DORSAL_LANDING_X})
	# End stops.
	for end_z: float in [ext.x, ext.y]:
		var y := ShipDims.dorsal_floor_y(end_z)
		(layout["dorsal_ends"] as Array).append([end_z, y, hw])
		_b.box(Vector3(0.0, y + 0.5, end_z), Vector3(2.0 * guard_x, 1.0, 0.05), &"", true)
		_b.strut(Vector3(-hw, y + 1.0, end_z), Vector3(hw, y + 1.0, end_z), 0.03, &"gunmetal")
	_b.visuals = true


# --- Side catwalks (DESIGN.md §5.3) ----------------------------------------------------

## Half-width of the gap left in a cross-gangway where its ring ladder passes through.
const GANGWAY_LADDER_GAP := 0.4
## The player's and crew's capsule radius (Player, CrewBot), for walkways only a body wide.
const PLAYER_RADIUS := 0.3
const GANGWAY_HALF_WIDTH := 0.3

## Narrow catwalks along both flanks at mid-height, the outer edge against the envelope (just
## inside the frame rings) and no rail on the inside, over the drop beside the gas cells. A
## cross-gangway at every ring ladder spans the gap between the cells from flank to flank;
## crew step off the ladder onto it sideways.
func _build_side_catwalks() -> void:
	var ext := ShipDims.side_catwalk_extent(ring_ladders)
	if ext == Vector2.ZERO:
		return
	var y := ShipDims.side_catwalk_y()
	var hw := ShipDims.SIDE_CATWALK_HALF_WIDTH
	_b.visuals = _internals_art == null
	var zs: Array[float] = []
	var z := ext.x
	while z < ext.y:
		zs.append(z)
		z += BAY_LENGTH
	zs.append(ext.y)
	for rl: Vector2 in ring_ladders:
		zs.append(rl.x)
	zs.sort()
	for i: int in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		if zb - za < 0.01:
			continue
		for side: float in [-1.0, 1.0]:
			var a := Vector3(side * ShipDims.side_catwalk_x(za), y, za)
			var b := Vector3(side * ShipDims.side_catwalk_x(zb), y, zb)
			var c := (a + b) * 0.5
			var rot := GreyboxBuilder.basis_along(b - a)
			var seg := (b - a).length()
			_b.box(c + rot * Vector3(0.0, -0.03, 0.0), Vector3(2.0 * hw, 0.06, seg + 0.02), &"plank", true, rot)
			(layout["side_catwalks"] as Array).append({"side": side, "a": [a.x, a.y, a.z], "b": [b.x, b.y, b.z], "hw": hw, "index": i})
			# The envelope side: an invisible wall so nobody walks out through the fabric.
			_b.box(c + rot * Vector3(side * (hw + 0.03), 0.9, 0.0), Vector3(0.05, 1.8, seg), &"", true, rot)
			# Stringer under the outer edge and a bracket out to the frame.
			_b.strut(a + Vector3(side * hw, -0.08, 0.0), b + Vector3(side * hw, -0.08, 0.0), 0.08, &"girder")
			var r := ShipDims.hull_radius(za) - 0.3
			var dy := -1.2
			_b.strut(a + Vector3(-side * hw, -0.06, 0.0), Vector3(side * sqrt(maxf(r * r - pow(y + dy - ShipDims.AXIS_Y, 2.0), 0.0)), y + dy, za), 0.06, &"girder")
			if i % (KEEL_LAMP_EVERY * 2) == 0:
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(1.0, 0.82, 0.55)
				lamp.light_energy = 0.8
				lamp.omni_range = 6.0
				lamp.position = c + Vector3(-side * 0.3, 1.9, 0.0)
				add_child(lamp)
				(layout["side_lamps"] as Array).append([lamp.position.x, lamp.position.y, lamp.position.z, side])
	# Stops at the ends.
	for end_z: float in [ext.x, ext.y]:
		for side: float in [-1.0, 1.0]:
			(layout["side_ends"] as Array).append([side * ShipDims.side_catwalk_x(end_z), y, end_z, hw])
			_b.box(Vector3(side * ShipDims.side_catwalk_x(end_z), y + 0.5, end_z), Vector3(2.0 * hw, 1.0, 0.05), &"", true)
			_b.strut(Vector3(side * (ShipDims.side_catwalk_x(end_z) - hw), y + 1.0, end_z), Vector3(side * (ShipDims.side_catwalk_x(end_z) + hw), y + 1.0, end_z), 0.05, &"gunmetal")
	# Cross-gangways at the ring ladders, with a gap where the ladder passes.
	for rl: Vector2 in ring_ladders:
		var lx := rl.y * SHAFT_X
		var cx := ShipDims.side_catwalk_x(rl.x)
		for piece: Vector2 in [Vector2(-cx, lx - GANGWAY_LADDER_GAP), Vector2(lx + GANGWAY_LADDER_GAP, cx)]:
			var w := piece.y - piece.x
			if w <= 0.05:
				continue
			_b.box(Vector3((piece.x + piece.y) * 0.5, y - 0.03, rl.x), Vector3(w, 0.06, 2.0 * GANGWAY_HALF_WIDTH), &"plank", true)
			(layout["gangways"] as Array).append({"z": rl.x, "x0": piece.x, "x1": piece.y, "y": y, "hw": GANGWAY_HALF_WIDTH})
			for dz: float in [-GANGWAY_HALF_WIDTH, GANGWAY_HALF_WIDTH]:
				_b.strut(Vector3(piece.x, y - 0.08, rl.x + dz), Vector3(piece.y, y - 0.08, rl.x + dz), 0.06, &"girder")
	_b.visuals = true


# --- Bomb bay (DESIGN.md §7.5) --------------------------------------------------------

## Railings both sides of the catwalk where it crosses the bomb bay, right at the plank's
## edges. The racks stand just outside them, so crew squeeze through between the bombs.
func _bay_catwalk(c: Vector3, rot: Basis, seg: float) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * (PLANK_HALF_WIDTH + 0.02)
		_b.box(c + rot * Vector3(x, 0.55, 0.0), Vector3(0.05, 1.1, seg), &"", true, rot)
		for y: float in [0.55, 1.05]:
			_b.strut(c + rot * Vector3(x, y, -seg * 0.5), c + rot * Vector3(x, y, seg * 0.5), 0.04, &"brass")
		_b.strut(c + rot * Vector3(x, 0.0, -seg * 0.5), c + rot * Vector3(x, 1.05, -seg * 0.5), 0.05, &"girder")


func _build_bomb_bay() -> void:
	layout["bomb_bay"] = {"z": BombBay.BAY_Z, "floor_y": ShipDims.keel_floor_y(BombBay.BAY_Z),
		"door_half_z": BombBay.DOOR_HALF_Z, "door_half_x": BombBay.DOOR_HALF_X, "door_y": BombBay.DOOR_Y,
		"rack_z": BombBay.RACK_Z, "column_x": BombBay.COLUMN_X, "row_y": BombBay.ROW_Y, "stagger_y": BombBay.STAGGER_Y,
		"bomb_length": BombData.new().bomb_length, "bomb_radius": BombData.new().bomb_radius,
		"hull_radius": ShipDims.hull_radius(BombBay.BAY_Z), "axis_y": ShipDims.AXIS_Y}
	bomb_bay = BombBay.new()
	add_child(bomb_bay)
	var panel := BombReleaseStation.make()
	panel.bay = bomb_bay
	bomb_bay.station = panel
	_add_station(panel, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.5, ShipDims.keel_floor_y(BombBay.PANEL_Z), BombBay.PANEL_Z)))
	# The bombsight beside the release panel, forward of the doors on the port side of the catwalk.
	_add_station(BombsightStation.make(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.5, ShipDims.keel_floor_y(BombBay.SIGHT_Z), BombBay.SIGHT_Z)))


# --- Control car shell (streamlined) -------------------------------------------------------

## Half cross-section of the control car (starboard side), from the belly's centreline up the
## side to the roof edge: a flat belly, a big rounded lower edge, a straight side.
func _car_profile(f: float, with_roof: bool) -> PackedVector2Array:
	var w := CAR_HALF_WIDTH
	var yb := f - CAR_BELLY_DEPTH
	var r := CAR_LOWER_RADIUS
	var pts := PackedVector2Array([Vector2(0.0, yb), Vector2(w - r, yb)])
	for k: int in range(1, 9):
		var a := -PI * 0.5 + PI * 0.5 * float(k) / 8.0
		pts.append(Vector2(w - r + r * cos(a), yb + r + r * sin(a)))
	for y: float in [f + 1.0, f + 2.0, f + CAR_HEIGHT + WALL]:
		if y > pts[pts.size() - 1].y + 0.01:
			pts.append(Vector2(w, y))
	if with_roof:
		pts.append(Vector2(0.0, f + CAR_HEIGHT + WALL))
	return pts


## How much of the car's width is left at z: the nose is rounded in plan over CAR_NOSE_LENGTH.
func _car_width_scale(z: float, zf: float) -> float:
	var u := clampf((z - zf) / CAR_NOSE_LENGTH, 0.0, 1.0)
	return CAR_NOSE_TIP + (1.0 - CAR_NOSE_TIP) * sqrt(1.0 - (1.0 - u) * (1.0 - u))


## True where the shell is glass: the bridge all round except the belly; the forward roof;
## the window band in nav/comms.
func _car_glass(z: float, a: Vector2, b: Vector2, f: float, zp: float, roof: bool, glass_end: float) -> bool:
	if roof:
		return z < glass_end
	var ym := (a.y + b.y) * 0.5
	var flat_belly := absf(a.y - b.y) < 0.001 and ym < f
	if z < zp:
		return not flat_belly
	return ym > f + 1.0 and ym < f + 2.0


func _build_car_shell(f: float, zf: float, zp: float, zr: float, glass_end: float) -> void:
	var metal := SurfaceTool.new()
	var glass := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stations along the car: fine through the nose, then at the partition and roof glass edge.
	var zs: Array[float] = []
	for k: int in 9:
		zs.append(zf + CAR_NOSE_LENGTH * (1.0 - cos(PI * 0.5 * float(k) / 8.0)))
	for z: float in [glass_end, zp, zr]:
		if z > zs[zs.size() - 1] + 0.01:
			zs.append(z)
	zs.sort()
	for i: int in zs.size() - 1:
		var z0 := zs[i]
		var z1 := zs[i + 1]
		var s0 := _car_width_scale(z0, zf)
		var s1 := _car_width_scale(z1, zf)
		var zm := (z0 + z1) * 0.5
		var roof := zm < glass_end
		var prof := _car_profile(f, roof)
		for side: float in [-1.0, 1.0]:
			for j: int in prof.size() - 1:
				var a := prof[j]
				var b := prof[j + 1]
				var is_roof := roof and j == prof.size() - 2
				var st := glass if _car_glass(zm, a, b, f, zp, is_roof, glass_end) else metal
				var p00 := Vector3(side * a.x * s0, a.y, z0)
				var p01 := Vector3(side * a.x * s1, a.y, z1)
				var p10 := Vector3(side * b.x * s0, b.y, z0)
				var p11 := Vector3(side * b.x * s1, b.y, z1)
				_two_sided_quad(st, p00, p01, p11, p10)
	# The nose: a flat glazed face across the tip of the profile.
	var tip := _car_profile(f, true)
	var s := _car_width_scale(zf, zf)
	var centre := Vector3(0.0, (tip[0].y + tip[tip.size() - 1].y) * 0.5, zf)
	for side: float in [-1.0, 1.0]:
		for j: int in tip.size() - 1:
			var a := Vector3(side * tip[j].x * s, tip[j].y, zf)
			var b := Vector3(side * tip[j + 1].x * s, tip[j + 1].y, zf)
			_two_sided_tri(glass, centre, a, b)
	# The aft end: close the belly under the floor behind the rear wall.
	var aft := _car_profile(f, false)
	var ac := Vector3(0.0, f, zr)
	for side: float in [-1.0, 1.0]:
		for j: int in aft.size() - 1:
			if aft[j + 1].y > f + 0.01:
				break
			_two_sided_tri(metal, ac, Vector3(side * aft[j].x, aft[j].y, zr), Vector3(side * aft[j + 1].x, aft[j + 1].y, zr))
	_b.mesh(metal.commit(), Transform3D.IDENTITY, &"car_wall", "ControlCarShell")
	_b.mesh(glass.commit(), Transform3D.IDENTITY, &"glass", "Bridge_glass")

	# Brass mullions following the curve, about every metre along the bridge.
	var prof_side := _car_profile(f, false)
	var mz: Array[float] = [zf + 0.02, zf + CAR_NOSE_LENGTH * 0.5]
	var zq := zf + CAR_NOSE_LENGTH
	while zq <= zp + 0.01:
		mz.append(zq)
		zq += 1.0
	for zm2: float in mz:
		var sc := _car_width_scale(zm2, zf)
		for side: float in [-1.0, 1.0]:
			for j: int in range(1, prof_side.size() - 1):
				var a := prof_side[j]
				var b := prof_side[j + 1]
				_b.strut(Vector3(side * a.x * sc * 1.005, a.y, zm2), Vector3(side * b.x * sc * 1.005, b.y, zm2), 0.05, &"brass")

	# Collision: walls that follow the plan, a roof over the glazed part.
	var hgt := CAR_HEIGHT
	for i: int in zs.size() - 1:
		var z0 := zs[i]
		var z1 := zs[i + 1]
		for side: float in [-1.0, 1.0]:
			var a := Vector3(side * CAR_HALF_WIDTH * _car_width_scale(z0, zf), f + hgt * 0.5, z0)
			var b := Vector3(side * CAR_HALF_WIDTH * _car_width_scale(z1, zf), f + hgt * 0.5, z1)
			var d := b - a
			var rot := GreyboxBuilder.basis_along(d)
			_b.box((a + b) * 0.5 + rot * Vector3(side * WALL * 0.5, 0.0, 0.0), Vector3(WALL, hgt, d.length() + 0.05), &"", true, rot)
	_b.box(Vector3(0.0, f + hgt * 0.5, zf - WALL * 0.5), Vector3(2.0 * CAR_HALF_WIDTH * CAR_NOSE_TIP, hgt, WALL), &"", true)
	_b.box(Vector3(0.0, f + hgt + WALL * 0.5, (zf + glass_end) * 0.5), Vector3(2.0 * CAR_HALF_WIDTH, WALL, glass_end - zf), &"", true)


func _two_sided_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_two_sided_tri(st, a, b, c)
	_two_sided_tri(st, a, c, d)


## Both faces of a triangle, each with its own flat normal (the car is seen from inside and out).
func _two_sided_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-8:
		return
	n = n.normalized()
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)
	for v: Vector3 in [a, c, b]:
		st.set_normal(-n)
		st.add_vertex(v)
