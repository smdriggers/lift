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

const RING_SIDES := ShipDims.RING_SIDES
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
const GLASS_MATERIAL := preload("res://assets/materials/glass.tres")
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
## The ship's lamps and the light inside the hull (ShipLighting).
var lighting: ShipLighting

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


func _ready() -> void:
	_find_stations()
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
	lighting = $Lighting as ShipLighting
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
	# The tail fins and their control surfaces (ControlSurfaces), for build_fins.py.
	layout["fins"] = {"z0": ControlSurfaces.FIN_Z0, "tip_z0": ControlSurfaces.FIN_TIP_Z0,
		"z1": ControlSurfaces.FIN_Z1, "tip_r": ControlSurfaces.TIP_RADIUS,
		"surface_length": ControlSurfaces.SURFACE_LENGTH, "thickness": ControlSurfaces.THICKNESS,
		"root_inset": ControlSurfaces.ROOT_INSET, "hinge_r": ControlSurfaces.fin_offset()}
	_build_envelope()
	_build_frame_and_gas_cells()
	_build_keel()
	_build_engine_gondolas()
	_build_hull_turrets()
	_build_dorsal()
	_build_side_catwalks()
	_build_bomb_bay()
	_layout_lamps()


## The lamp fixtures for the Blender scripts (keel, dorsal and side catwalk lamps): where each
## hangs, read from the lamps in ship.tscn.
func _layout_lamps() -> void:
	for lamp: ShipLamp in lighting.lamps:
		var p := lamp.position
		match lamp.kind:
			"keel":
				(layout["keel_lamps"] as Array).append([p.x, p.y, p.z])
			"dorsal":
				(layout["dorsal_lamps"] as Array).append([p.x, p.y, p.z])
			"side":
				# Hung 0.3 m inboard of its catwalk's centre line, on the catwalk's side.
				(layout["side_lamps"] as Array).append([p.x, p.y, p.z, signf(p.x)])


## The stations are scenes placed in ship.tscn (scenes/stations/); index them by name.
func _find_stations() -> void:
	for c: Node in get_children():
		if c is Station:
			stations[String(c.name)] = c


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


# --- Hull ---------------------------------------------------------------------

func _build_envelope() -> void:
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
	# The cover's shape over the frame (BulletHoleGeometry.cover_radius; build_envelope.py builds
	# the same surface from these).
	layout["envelope"] = {"z_nose": z_nose, "z_tail": z_tail, "doors": door_list,
		"sag": BulletHoleGeometry.COVER_SAG, "facet_fade": BulletHoleGeometry.COVER_FACET_FADE,
		"max_radius": ShipDims.RADIUS}
	# The cover itself is Blender art (build_envelope.py reads the layout above), in ship.tscn.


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


func _build_frame_and_gas_cells() -> void:
	var rings: Array = []
	for i: int in ShipDims.FRAME_RINGS:
		rings.append([ShipDims.frame_z(i), ShipDims.hull_radius(ShipDims.frame_z(i)) - 0.25])
	layout["frame"] = {"sides": RING_SIDES, "rings": rings, "ring_girder": 0.22, "longitudinal": 0.16,
		"bay": [_bay.x, _bay.y], "bay_half_x": BombBay.DOOR_HALF_X, "axis_y": ShipDims.AXIS_Y}
	for i: int in ShipDims.FRAME_RINGS:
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


# --- Keel corridor ------------------------------------------------------------

func _build_keel() -> void:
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

	for i: int in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		if zb - za < 0.01:
			continue
		var a := Vector3(0.0, ShipDims.keel_floor_y(za), za)
		var b := Vector3(0.0, ShipDims.keel_floor_y(zb), zb)
		var is_hatch := false
		for hz: Vector2 in _hatches:
			if is_equal_approx(za, hz.x) and is_equal_approx(zb, hz.y):
				is_hatch = true
		var bay := za >= _bay.x - 0.001 and zb <= _bay.y + 0.001
		(layout["keel"] as Array).append({
			"za": za, "zb": zb, "ya": a.y, "yb": b.y, "hatch": is_hatch, "bomb_bay": bay, "index": i,
			"door": [_is_side_door(za, zb, -1.0), _is_side_door(za, zb, 1.0)],
			"shaft": [_in_shaft(za, zb, -1.0), _in_shaft(za, zb, 1.0)]})
	for end_z: float in [zs[0], zs[zs.size() - 1]]:
		var y := ShipDims.keel_floor_y(end_z)
		(layout["keel_ends"] as Array).append([end_z, y])


# --- Control car --------------------------------------------------------------


# --- Visual-only exterior parts (walkable from M3) ----------------------------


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
	for idx: int in ENGINE_GONDOLAS.size():
		var g: Vector2 = ENGINE_GONDOLAS[idx]
		var side := g.x
		var z := g.y
		var r := ShipDims.hull_radius(z)
		var theta := deg_to_rad(52.0)
		var attach := Vector3(side * r * cos(theta), ShipDims.AXIS_Y - r * sin(theta), z)
		var c := gondola_centre(idx)
		var floor_y := c.y - GONDOLA_HALF.y
		var roof_y := c.y + GONDOLA_HALF.y
		# The propeller (in the gondola's art) spins with the throttle.
		var art := get_node("EngineGondola_%d_Art" % idx) as Node3D
		_props.append(art.find_child("EngineGondola_prop", true, false) as Node3D)
		_prop_axes.append(Vector3.FORWARD if side < 0.0 else Vector3.BACK)
		_prop_spin.append(0.0)
		var ends := catwalk_ends(idx)
		var a := ends[0]
		var b := ends[1]
		(layout["gondolas"] as Array).append({
			"side": side, "z": z, "centre": [c.x, c.y, c.z], "attach": [attach.x, attach.y, attach.z],
			"roof_y": roof_y, "floor_y": floor_y, "catwalk_a": [a.x, a.y, a.z], "catwalk_b": [b.x, b.y, b.z],
			"catwalk_half_width": CATWALK_HALF_WIDTH, "strut_dz": 3.0})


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
	# Nose and tail: a short ladder up from the end of the keel to a platform in the hull's tip.
	for end: float in [-1.0, 1.0]:
		var port := end_port(end)
		var zl := port.x
		var yk := ShipDims.keel_floor_y(zl)
		var yp := port.y
		_shaft_ladder(zl, yk, yp, Vector3.FORWARD if end < 0.0 else Vector3.BACK)
		# Floor runs on past the ladder, so the guard behind it is clear of a climber.
		var z0 := zl - end * 0.9
		var zp := _end_platform_tip(end)
		_platform(Vector3(0.0, yp, (z0 + zp) * 0.5), Vector2(END_PLATFORM_HALF, absf(zp - z0) * 0.5), zl, true)
		_end_turret(end, zp)


## The glazed dome at the nose (end -1) or tail (end 1): where the platform's floor runs on into it.
func _end_turret(end: float, zp: float) -> void:
	var c := end_turret_centre(end)
	var yf := ShipDims.side_catwalk_y()
	var dy := yf - c.y
	var reach := sqrt(DOME_RADIUS * DOME_RADIUS - dy * dy) - 0.35
	var zf := c.z + end * reach
	(layout["end_turrets"] as Array).append({"end": end, "c": [c.x, c.y, c.z], "r": DOME_RADIUS, "floor_y": yf, "zp": zp, "zf": zf})


## A ladder beside the keel walkway at z, from the keel floor (y0) to a platform at y1.
## `facing` is the way a climber faces (towards the rungs); stepping off at the top moves that way.
func _shaft_ladder(z: float, y0: float, y1: float, facing: Vector3, side: float = SHAFT_SIDE) -> void:
	var x := side * SHAFT_X
	var rung_z := z + facing.z * 0.3
	var top := y1 + 1.0
	(layout["ladders"] as Array).append({"x": x, "z": z, "rung_z": rung_z, "y0": y0, "y1": y1, "top": top, "facing_z": facing.z})


## A railed platform: floor top at centre.y, half extents (x, z), with a ladder hole at
## (SHAFT_X, hole_z) when hole_z falls inside it. `open_end` leaves the end away from the ladder
## unrailed (it opens into an end turret).
func _platform(centre: Vector3, half: Vector2, hole_z: float, open_end: bool = false) -> void:
	var x0 := centre.x - half.x
	var x1 := centre.x + half.x
	var z0 := centre.z - half.y
	var z1 := centre.z + half.y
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
	for i: int in zs.size() - 1:
		var za := zs[i]
		var zb := zs[i + 1]
		if zb - za < 0.01:
			continue
		var a := Vector3(0.0, ShipDims.dorsal_floor_y(za), za)
		var b := Vector3(0.0, ShipDims.dorsal_floor_y(zb), zb)
		var open := [false, false] # port, starboard guard gapped for a landing
		for l: Vector3 in gaps:
			if za >= l.x - 0.001 and zb <= l.y + 0.001:
				open[0 if l.z < 0.0 else 1] = true
		(layout["dorsal"] as Array).append({"za": za, "zb": zb, "ya": a.y, "yb": b.y, "hw": hw, "index": i, "open": open})
	for l: Vector3 in landings:
		var side := l.z
		var y := ShipDims.dorsal_floor_y((l.x + l.y) * 0.5)
		(layout["dorsal_landings"] as Array).append({"z0": l.x, "z1": l.y, "side": side, "y": y, "x_in": hw, "x_out": ShipDims.DORSAL_LANDING_X})
	# End stops.
	for end_z: float in [ext.x, ext.y]:
		var y := ShipDims.dorsal_floor_y(end_z)
		(layout["dorsal_ends"] as Array).append([end_z, y, hw])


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
			(layout["side_catwalks"] as Array).append({"side": side, "a": [a.x, a.y, a.z], "b": [b.x, b.y, b.z], "hw": hw, "index": i})
	# Stops at the ends.
	for end_z: float in [ext.x, ext.y]:
		for side: float in [-1.0, 1.0]:
			(layout["side_ends"] as Array).append([side * ShipDims.side_catwalk_x(end_z), y, end_z, hw])
	# Cross-gangways at the ring ladders, with a gap where the ladder passes.
	for rl: Vector2 in ring_ladders:
		var lx := rl.y * SHAFT_X
		var cx := ShipDims.side_catwalk_x(rl.x)
		for piece: Vector2 in [Vector2(-cx, lx - GANGWAY_LADDER_GAP), Vector2(lx + GANGWAY_LADDER_GAP, cx)]:
			var w := piece.y - piece.x
			if w <= 0.05:
				continue
			(layout["gangways"] as Array).append({"z": rl.x, "x0": piece.x, "x1": piece.y, "y": y, "hw": GANGWAY_HALF_WIDTH})


func _build_bomb_bay() -> void:
	layout["bomb_bay"] = {"z": BombBay.BAY_Z, "floor_y": ShipDims.keel_floor_y(BombBay.BAY_Z),
		"door_half_z": BombBay.DOOR_HALF_Z, "door_half_x": BombBay.DOOR_HALF_X, "door_y": BombBay.DOOR_Y,
		"rack_z": BombBay.RACK_Z, "column_x": BombBay.COLUMN_X, "row_y": BombBay.ROW_Y, "stagger_y": BombBay.STAGGER_Y,
		"bomb_length": BombData.new().bomb_length, "bomb_radius": BombData.new().bomb_radius,
		"hull_radius": ShipDims.hull_radius(BombBay.BAY_Z), "axis_y": ShipDims.AXIS_Y}
	bomb_bay = $BombBay as BombBay
	var panel := stations["BombRelease"] as BombReleaseStation
	panel.bay = bomb_bay
	bomb_bay.station = panel
	# The bombsight beside the release panel, forward of the doors on the port side of the catwalk.


# --- Control car shell (streamlined) -------------------------------------------------------


