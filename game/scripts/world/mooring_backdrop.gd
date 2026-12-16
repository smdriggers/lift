@tool
class_name MooringBackdrop
extends Node3D

## The scene behind the inter-mission screen (DESIGN.md §9.2, IMPLEMENTATION.md §16): the ship
## riding at a mooring mast on a sky island, a camera slowly orbiting the mast, and a few friendly
## patrol planes circling. Visual only, in world space (no ShipController, nothing networked).
## scenes/menu/mooring.tscn: the island, Mast (mooring_tower.glb, build_mooring_tower.py) and
## Ship are nodes there; the sun, sky fill and environment are lit from hour, clouds and storm,
## in the editor too.

## Mast space: the ship's origin when she's moored. The yoke ( build_mooring_tower.py COUPLING_Y,
## YOKE_Z) holds her nose dome's rim (ShipGreybox.end_turret_centre(-1), z -117.1, on the hull
## axis ShipDims.AXIS_Y above her origin).
const SHIP_IN_MAST := Vector3(0.0, 38.5 - ShipDims.AXIS_Y, 4.2 + 117.1)

@export_range(0.0, 24.0, 0.05) var hour: float = 17.3:
	set(v):
		hour = v
		apply_sky()
@export_range(0.0, 1.0, 0.01) var clouds: float = 0.35:
	set(v):
		clouds = v
		apply_sky()
@export_range(0.0, 1.0, 0.01) var storm: float = 0.0:
	set(v):
		storm = v
		apply_sky()

@export_group("Camera")
## Seconds for the camera to go once round the mast.
@export var orbit_period: float = 300.0
## Horizontal distance from the orbit's centre (m).
@export var orbit_radius: float = 420.0
## Camera height over the orbit's centre (m); it rises and falls by orbit_bob over the orbit.
@export var orbit_height: float = 18.0
@export var orbit_bob: float = 14.0
## The orbit's centre, from the mast's foot: partway along the ship, a little over the island.
@export var orbit_centre: Vector3 = Vector3(0.0, 24.0, 115.0)
## Sideways shift of the view (m): negative puts the ship right of centre, clear of the menu.
@export var view_shift: float = -115.0
@export var fov: float = 50.0

@export_group("Ship")
## How far she swings either way about the mast as the wind shifts (degrees), and the seconds for
## one swing.
@export var swing_degrees: float = 5.0
@export var swing_period: float = 70.0
## Her gentle pitch and bob as she rides.
@export var pitch_degrees: float = 0.4
@export var bob_metres: float = 0.35

## Parts of the ship hidden here: inside the cover, out of sight from the orbit, and most of
## what it costs to draw (her interior lamps, keel, gas cells and frames).
@export var hidden_inside: PackedStringArray = ["KeelArt", "HullInternalsArt", "GasCellsArt", "BombBay", "Lighting"]

## The island's buildings that would stand up into the ship, hidden in play. (Hiding them with
## overrides in the scene works in the editor but not in an exported build.)
@export var hidden_on_island: PackedStringArray = ["Building_1", "Building_3"]

@export_group("Planes")
## The patrol planes, each on a circuit round the orbit's centre: (radius m, height over the
## mast's foot m, speed m/s, phase 0-1); a negative speed flies the other way round.
@export var planes: Array[Vector4] = [
	Vector4(310.0, 70.0, 52.0, 0.0),
	Vector4(310.0, 76.0, 52.0, 0.016),
	Vector4(540.0, 58.0, -48.0, 0.45),
]
@export var plane_paint: Color = Color(0.32, 0.35, 0.26)

## Real seconds the backdrop has run.
var time: float = 0.0
var _camera: Camera3D
var _mast: Node3D
var _head: Node3D
var _ship: Node3D
var _clouds: CloudLayer
var _plane_nodes: Array[Node3D] = []
var _props: Array[MeshInstance3D] = []
var _env: Environment


func _ready() -> void:
	_mast = get_node_or_null("Island/Mast") as Node3D
	_head = _mast.get_node_or_null("Mast_Head") as Node3D if _mast != null else null
	_ship = get_node_or_null("Ship") as Node3D
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and not Engine.is_editor_hint():
		# Its own copy: the levels share the file, and lighting this one mustn't change theirs.
		_env = we.environment.duplicate(true) as Environment
		we.environment = _env
	elif we != null:
		_env = we.environment
	if not Engine.is_editor_hint():
		for n: String in hidden_on_island:
			var building := get_node_or_null("Island/" + n) as Node3D
			if building != null:
				building.visible = false
		if _ship != null:
			for n: String in hidden_inside:
				var part := _ship.get_node_or_null(n) as Node3D
				if part != null:
					part.visible = false
		_camera = Camera3D.new()
		_camera.name = "OrbitCamera"
		_camera.fov = fov
		_camera.far = 30000.0
		_camera.current = true
		add_child(_camera)
		_clouds = CloudLayer.new()
		_clouds.name = "Clouds"
		add_child(_clouds)
		_clouds.set_scene_to_world(Transform3D.IDENTITY)
		for i: int in planes.size():
			var plane := Node3D.new()
			plane.name = "Plane_%d" % i
			add_child(plane)
			_props.append(Fighter.build_model(plane, plane_paint))
			_plane_nodes.append(plane)
	apply_sky()
	_place(0.0)


## Light the scene for hour, clouds and storm (SkyLighting), as the game lights a level.
func apply_sky() -> void:
	if not is_inside_tree():
		return
	var l := SkyLighting.evaluate(hour, clouds, storm, SkyData.ship())
	SkyApply.apply(l, get_node_or_null("Sun") as DirectionalLight3D, _env, get_node_or_null("SkyFill") as SkyFill)
	var floor_node := get_node_or_null("FogFloor") as MeshInstance3D
	if floor_node != null and floor_node.material_override is StandardMaterial3D:
		(floor_node.material_override as StandardMaterial3D).albedo_color = l.fog_floor_color
	if _env != null:
		# Height fog thickens towards the fog floor, as in a level (TestWorld).
		var fog_floor_y := floor_node.global_position.y if floor_node != null else 0.0
		_env.fog_height = fog_floor_y + 120.0
		_env.sky_rotation = Vector3.ZERO
	if _clouds != null:
		_clouds.apply(l)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	time += delta
	_place(time)


## Pose everything for `t` seconds in.
func _place(t: float) -> void:
	if _mast == null:
		return
	var foot := _mast.global_transform
	# The ship swings slowly about the mast, the head turning with her.
	var swing := deg_to_rad(swing_degrees) * (sin(TAU * t / swing_period) * 0.8 + sin(TAU * t / (swing_period * 2.7) + 1.3) * 0.2)
	if _head != null:
		_head.rotation.y = swing
	if _ship != null:
		var turn := Basis(Vector3.UP, swing)
		var ride := Basis(Vector3.RIGHT, deg_to_rad(pitch_degrees) * sin(TAU * t / 11.0))
		# Her nose stays in the yoke: pitch about the nose, then swing about the mast.
		var nose := Vector3(0.0, SHIP_IN_MAST.y + ShipDims.AXIS_Y, SHIP_IN_MAST.z - 117.1)
		var local := Transform3D(Basis.IDENTITY, nose) * Transform3D(ride, Vector3.ZERO) * Transform3D(Basis.IDENTITY, SHIP_IN_MAST - nose)
		local = Transform3D(turn, Vector3.ZERO) * local
		local.origin.y += bob_metres * sin(TAU * t / 9.0)
		_ship.global_transform = foot * local
	if _camera != null:
		var a := TAU * t / orbit_period + 2.3
		var centre := foot * orbit_centre
		var eye := centre + Vector3(cos(a) * orbit_radius, orbit_height + orbit_bob * sin(a * 2.0 + 0.4), sin(a) * orbit_radius)
		_camera.look_at_from_position(eye, centre, Vector3.UP)
		_camera.h_offset = view_shift
	for i: int in _plane_nodes.size():
		var p: Vector4 = planes[i]
		var r := p.x
		var speed := p.z
		var ang := TAU * p.w + t * speed / r
		var centre := foot * Vector3(orbit_centre.x, p.y, orbit_centre.z)
		var pos := centre + Vector3(cos(ang) * r, 6.0 * sin(t * 0.3 + float(i)), sin(ang) * r)
		# Flying along the circle: the tangent, banked into the turn.
		var fwd := Vector3(-sin(ang), 0.0, cos(ang)) * signf(speed)
		var bank := atan(speed * speed / (r * 9.81))
		var inward := Vector3(-cos(ang), 0.0, -sin(ang))
		var up := Vector3.UP * cos(bank) + inward * sin(bank)
		_plane_nodes[i].global_transform = Transform3D(Basis.looking_at(fwd, up), pos)
		_props[i].rotation.y += 0.7
