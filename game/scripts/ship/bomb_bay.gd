class_name BombBay
extends Node3D

## The bomb bay amidships (DESIGN.md §7.5, refs/bomb-bay-sketch.png). Lives in ship space, its
## origin on the keel floor at the bay's centre.
## - The keel catwalk runs straight through, railed on both sides.
## - Four racks, two each side of the catwalk one behind the other, stand on the hull bottom
##   beside the keel. Each holds six bombs, two columns of three, horizontal and nose forward.
## - One pair of clamshell doors in the hull underside spans both racks and the catwalk, hinged
##   at their outer edges. Open, the catwalk crosses open sky.
## The release panel (BombReleaseStation) holds the racks' state; this node draws it, and on
## every peer flies the dropped bombs in WORLD space until they hit an island or the fog floor.

## Bomb, racks, doors and the opening's frame (blender/scripts/build_bomb_bay.py). Visual only:
## the racks' collision boxes stay. Without it the bay draws itself in boxes.
const MODEL_PATH := "res://assets/models/bomb_bay.glb"

const BAY_Z := -6.0
## Half-length of the door opening along the ship, and half-width across it.
const DOOR_HALF_Z := 2.1
## Matches the envelope's 7.5° panels at the hull bottom (12 m × sin 7.5°), so the hole is clean.
const DOOR_HALF_X := 1.57
## Hull bottom under the keel, relative to the keel floor.
const DOOR_Y := -ShipDims.KEEL_FLOOR_OFFSET
const DOOR_OPEN_ANGLE := deg_to_rad(95.0)
## Rack layout, bay space: rack centres along the ship, bomb columns out from the centreline,
## bomb rows up from the keel floor. The stack is staggered: the outer column sits half a row
## higher than the inner one, so the bombs nest. The racks crowd the catwalk: their inner
## uprights stand just behind its railings, leaving a squeeze about 0.7 m wide.
const RACK_Z := [-0.85, 0.85]
const COLUMN_X := [0.64, 0.92]
const ROW_Y := [0.2, 0.6, 1.0]
const STAGGER_Y := 0.2
## The release panel stands on the catwalk just forward of the doors.
const PANEL_Z := BAY_Z - DOOR_HALF_Z - 0.8
## The bombsight stands beside the release panel, just forward of it on the same side, so
## the aimer can reach the panel from the sight.
const SIGHT_Z := PANEL_Z - 0.8

class Falling:
	var pos: Vector3
	var vel: Vector3
	var age: float
	var node: Node3D


var station: BombReleaseStation
var data: BombData
## Bombs that have hit something, and those still falling (for tests and the debrief).
var impacts: int = 0
## Where the latest bomb struck, world space.
var last_impact: Vector3 = Vector3(INF, INF, INF)
var _bombs: Array[Node3D] = []
var _doors: Array[Node3D] = []
var _falling: Array[Falling] = []
var _mats: Dictionary = {}
## The model's parts by name, once loaded; the bomb mesh is shared by every bomb.
static var _model: PackedScene = null
var _parts: Dictionary = {} # String -> MeshInstance3D
var _fogless: Dictionary = {} # Material -> Material


func _init() -> void:
	name = "BombBay"
	data = BombData.new()


func _ready() -> void:
	position = Vector3(0.0, ShipDims.keel_floor_y(BAY_Z), BAY_Z)
	_mats["frame"] = GreyboxBuilder.make_material(Color(0.3, 0.31, 0.32), 0.8, 0.4)
	_mats["door"] = GreyboxBuilder.make_material(Color(0.5, 0.48, 0.42), 0.6, 0.6)
	_mats["bomb"] = GreyboxBuilder.make_material(Color(0.32, 0.36, 0.22), 0.3, 0.6)
	_mats["band"] = GreyboxBuilder.make_material(Color(0.85, 0.7, 0.15), 0.2, 0.6)
	_load_model()
	_build_racks()
	_build_doors()


func _load_model() -> void:
	if _model == null:
		if not ResourceLoader.exists(MODEL_PATH):
			return
		_model = load(MODEL_PATH) as PackedScene
	var art := _model.instantiate() as Node3D
	for node: Node in art.find_children("*", "MeshInstance3D", true, false):
		node.get_parent().remove_child(node)
		node.owner = null
		(node as MeshInstance3D).transform = Transform3D.IDENTITY
		_parts[String(node.name)] = node
	art.free()


func _exit_tree() -> void:
	for mi: MeshInstance3D in _parts.values():
		mi.free()
	_parts.clear()


## A copy of a model part (sharing its mesh). Inside the ship the materials skip the fog, like
## the rest of the ship's art; a falling bomb keeps them, out in the world.
func _part(part_name: String, in_ship: bool) -> MeshInstance3D:
	var src := _parts.get(part_name) as MeshInstance3D
	if src == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = src.mesh
	if in_ship:
		for i: int in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				if not _fogless.has(m):
					var c := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
					c.disable_fog = true
					_fogless[m] = c
				mi.set_surface_override_material(i, _fogless[m])
	return mi


static func slot_position(s: int) -> Vector3:
	var side := BombBaySim.side_of(s)
	var rack := BombBaySim.rack_of(s)
	var col := BombBaySim.col_of(s)
	return Vector3(side * float(COLUMN_X[col]), float(ROW_Y[BombBaySim.row_of(s)]) + STAGGER_Y * float(col), float(RACK_Z[rack % 2]))


## Ship-space position of slot s.
func slot_ship_position(s: int) -> Vector3:
	return position + slot_position(s)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: StringName, rot: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mats[mat]
	mi.transform = Transform3D(rot, pos)
	parent.add_child(mi)
	return mi


## A WW2-style general-purpose bomb lying along local -Z (nose forward): a cylindrical body,
## rounded nose, box-fin tail and a yellow band.
func make_bomb(in_ship: bool = true) -> Node3D:
	var root := Node3D.new()
	var art := _part("Bomb", in_ship)
	if art != null:
		root.add_child(art)
		return root
	var r := data.bomb_radius
	var body_len := data.bomb_length * 0.62
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r * 0.85
	cyl.height = body_len
	cyl.radial_segments = 12
	body.mesh = cyl
	body.material_override = _mats["bomb"]
	body.rotation.x = -PI * 0.5
	body.position.z = -data.bomb_length * 0.5 + r + body_len * 0.5
	root.add_child(body)
	var nose := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = r
	sph.height = r * 2.0
	sph.radial_segments = 12
	sph.rings = 6
	nose.mesh = sph
	nose.material_override = _mats["bomb"]
	nose.position.z = -data.bomb_length * 0.5 + r
	root.add_child(nose)
	var band := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = r * 1.02
	bcyl.bottom_radius = r * 1.02
	bcyl.height = 0.06
	bcyl.radial_segments = 12
	band.mesh = bcyl
	band.material_override = _mats["band"]
	band.rotation.x = -PI * 0.5
	band.position.z = -data.bomb_length * 0.5 + r * 1.6
	root.add_child(band)
	# Tail cone and box fins.
	var tail := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = r * 0.85
	tcyl.bottom_radius = r * 0.3
	tcyl.height = data.bomb_length * 0.22
	tcyl.radial_segments = 10
	tail.mesh = tcyl
	tail.material_override = _mats["bomb"]
	tail.rotation.x = -PI * 0.5
	tail.position.z = body.position.z + body_len * 0.5 + tcyl.height * 0.5
	root.add_child(tail)
	var fin_z := data.bomb_length * 0.5 - 0.1
	for k: int in 4:
		var a := PI * 0.5 * float(k)
		var off := Vector3(cos(a), sin(a), 0.0) * r * 0.9
		var fin := _box(root, Vector3(0.015, r * 1.8, 0.2) if k % 2 == 0 else Vector3(r * 1.8, 0.015, 0.2), off, &"band" if k == 0 else &"bomb")
		fin.position.z = fin_z
	return root


func _build_racks() -> void:
	var top := float(ROW_Y[ROW_Y.size() - 1]) + STAGGER_Y + 0.35
	for rack: int in data.racks:
		var side := -1.0 if rack < 2 else 1.0
		var zc: float = RACK_Z[rack % 2]
		var x0 := side * (float(COLUMN_X[0]) - 0.22)
		var x1 := side * (float(COLUMN_X[1]) + 0.22)
		# Four uprights from the hull bottom, cross bars at each row, and a hanger bar per bomb.
		# Solid to walk into: crew squeeze past, they don't step through.
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(absf(x1 - x0) + 0.06, top - DOOR_Y, 1.06)
		cs.shape = shape
		body.position = Vector3((x0 + x1) * 0.5, (top + DOOR_Y) * 0.5, zc)
		body.add_child(cs)
		add_child(body)
		if not _parts.is_empty():
			continue
		for x: float in [x0, x1]:
			for dz: float in [-0.5, 0.5]:
				_box(self, Vector3(0.06, top - DOOR_Y, 0.06), Vector3(x, (top + DOOR_Y) * 0.5, zc + dz), &"frame")
			_box(self, Vector3(0.05, 0.05, 1.06), Vector3(x, top, zc), &"frame")
		# A hanger bar over each bomb station, on a cross bar at its height.
		for row: int in ROW_Y.size():
			for col: int in 2:
				var y := float(ROW_Y[row]) + STAGGER_Y * float(col) + data.bomb_radius + 0.04
				var xc := side * float(COLUMN_X[col])
				var xo := x0 if col == 0 else x1
				for dz: float in [-0.5, 0.5]:
					_box(self, Vector3(absf(xo - xc) + 0.03, 0.04, 0.04), Vector3((xo + xc) * 0.5, y, zc + dz), &"frame")
				_box(self, Vector3(0.03, 0.03, 1.0), Vector3(xc, y, zc), &"frame")
	for part_name: String in ["Bay_racks", "Bay_frame"]:
		var art := _part(part_name, true)
		if art != null:
			add_child(art)
	for s: int in data.capacity():
		var b := make_bomb()
		b.position = slot_position(s)
		b.name = "Bomb_%02d" % s
		add_child(b)
		_bombs.append(b)


func _build_doors() -> void:
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "BayDoor_%s" % ("Port" if side < 0.0 else "Starboard")
		pivot.position = Vector3(side * DOOR_HALF_X, DOOR_Y, 0.0)
		add_child(pivot)
		_doors.append(pivot)
		var art := _part("Bay_door_port" if side < 0.0 else "Bay_door_stbd", true)
		if art != null:
			pivot.add_child(art)
			continue
		_box(pivot, Vector3(DOOR_HALF_X, 0.05, DOOR_HALF_Z * 2.0), Vector3(-side * DOOR_HALF_X * 0.5, 0.0, 0.0), &"door")
		# Stiffening ribs on the outer face.
		for k: int in 3:
			_box(pivot, Vector3(0.05, 0.06, DOOR_HALF_Z * 2.0), Vector3(-side * DOOR_HALF_X * (0.2 + 0.3 * k), -0.05, 0.0), &"frame")
		# A skirt from the hinge line up to the hull, which curves up beyond the flat doors.
		var hull_y := ShipDims.AXIS_Y - sqrt(maxf(pow(ShipDims.hull_radius(BAY_Z), 2.0) - DOOR_HALF_X * DOOR_HALF_X, 0.0)) - position.y
		var h := hull_y - DOOR_Y
		if h > 0.02:
			_box(self, Vector3(0.04, h, DOOR_HALF_Z * 2.0), Vector3(side * DOOR_HALF_X, DOOR_Y + h * 0.5, 0.0), &"door")
		# Fore and aft coaming of the opening.
		for end: float in [-1.0, 1.0]:
			_box(self, Vector3(DOOR_HALF_X, 0.08, 0.08), Vector3(side * DOOR_HALF_X * 0.5, DOOR_Y + 0.04, end * DOOR_HALF_Z), &"frame")


func _process(_delta: float) -> void:
	if station == null:
		return
	var d := station.door_position()
	_doors[0].rotation.z = -d * DOOR_OPEN_ANGLE
	_doors[1].rotation.z = d * DOOR_OPEN_ANGLE
	var loaded := station.net_loaded
	for s: int in _bombs.size():
		_bombs[s].visible = s < loaded.size() and loaded[s] != 0


# --- Falling bombs ------------------------------------------------------------------

## Host: slot s has let go. Every peer flies its own copy from the same start.
func drop(s: int) -> void:
	var g := _game()
	if g == null:
		return
	var sc := g.ship_controller
	var pose := sc.motion.get_transform() if is_multiplayer_authority() else sc.display_pose
	var pos := ShipFrame.ship_to_world_point(pose, slot_ship_position(s))
	_rpc_drop.rpc(s, pos, sc.net_velocity)


@rpc("authority", "call_local", "reliable")
func _rpc_drop(_s: int, pos: Vector3, vel: Vector3) -> void:
	var g := _game()
	if g == null:
		return
	var f := Falling.new()
	f.pos = pos
	f.vel = vel
	f.node = make_bomb(false)
	g.world.add_child(f.node)
	# Nose forward along the ship to begin with, then it tips to follow its velocity.
	f.node.transform = Transform3D(g.ship_controller.display_pose.basis, pos)
	_falling.append(f)


func falling_count() -> int:
	return _falling.size()


func _physics_process(dt: float) -> void:
	var g := _game()
	if g == null:
		return
	var i := _falling.size() - 1
	while i >= 0:
		var f := _falling[i]
		var a := f.pos
		f.vel = Ballistics.step_velocity(f.vel, data.drag, dt)
		f.pos += f.vel * dt
		f.age += dt
		var hit := _hit(g, a, f.pos)
		if hit.x != INF or f.age > data.fall_life:
			if hit.x != INF:
				impacts += 1
				last_impact = hit
				g.register_bomb_impact(hit)
				g.fx.bomb_burst(hit, hit.y <= TestWorld.FOG_FLOOR_Y + 0.5)
			f.node.queue_free()
			_falling[i] = _falling[_falling.size() - 1]
			_falling.pop_back()
		else:
			var dir := f.vel.normalized() if f.vel.length() > 1.0 else -f.node.transform.basis.z
			var want := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
			var rot := f.node.transform.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(dt * 1.5, 0.0, 1.0))
			f.node.transform = Transform3D(Basis(rot), f.pos)
		i -= 1


## Where the fall a->b first strikes an island top or the fog floor; x = INF for no hit.
func _hit(g: Game, a: Vector3, b: Vector3) -> Vector3:
	for top: Vector4 in g.world.island_tops:
		if a.y >= top.y and b.y < top.y:
			var t := (a.y - top.y) / (a.y - b.y)
			var p := a.lerp(b, t)
			if Vector2(p.x - top.x, p.z - top.z).length() <= top.w:
				return p
	if b.y <= TestWorld.FOG_FLOOR_Y:
		var t := (a.y - TestWorld.FOG_FLOOR_Y) / maxf(a.y - b.y, 1e-6)
		return a.lerp(b, clampf(t, 0.0, 1.0))
	return Vector3(INF, INF, INF)


func _game() -> Game:
	return get_tree().get_first_node_in_group("game") as Game if is_inside_tree() else null
