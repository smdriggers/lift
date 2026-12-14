class_name BombBay
extends Node3D

## The bomb bay amidships (DESIGN.md §7.5, refs/bomb-bay-sketch.png). Lives in ship space, its
## origin on the keel floor at the bay's centre.
## - The keel catwalk runs straight through, railed on both sides.
## - Four racks, two each side of the catwalk one behind the other, stand on the hull bottom
##   beside the keel. Each holds six bombs, two columns of three, horizontal and nose forward.
## - One pair of clamshell doors in the hull underside spans both racks and the catwalk, hinged
##   at their outer edges. Open, the catwalk crosses open sky.
## The release panel (BombReleaseStation) holds the racks' state; this node shows it, and on
## every peer flies the dropped bombs in WORLD space until they hit an island or the fog floor.
## Its parts are nodes in ship.tscn: the racks and frame (ArtParts from build_bomb_bay.py), a
## `Bomb_NN` per rack slot, the doors on their hinges (`BayDoor_Port`, `BayDoor_Starboard`) and
## the racks' colliders.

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
	## Time to the next trail puff.
	var trail_t: float


var station: BombReleaseStation
var data: BombData
## Bombs that have hit something, and those still falling (for tests and the debrief).
var impacts: int = 0
## Where the latest bomb struck, world space.
var last_impact: Vector3 = Vector3(INF, INF, INF)
var _bombs: Array[Node3D] = []
var _doors: Array[Node3D] = []
var _falling: Array[Falling] = []


func _init() -> void:
	data = BombData.new()


func _ready() -> void:
	for s: int in data.capacity():
		_bombs.append(get_node("Bomb_%02d" % s) as Node3D)
	_doors = [$BayDoor_Port as Node3D, $BayDoor_Starboard as Node3D]


static func slot_position(s: int) -> Vector3:
	var side := BombBaySim.side_of(s)
	var rack := BombBaySim.rack_of(s)
	var col := BombBaySim.col_of(s)
	return Vector3(side * float(COLUMN_X[col]), float(ROW_Y[BombBaySim.row_of(s)]) + STAGGER_Y * float(col), float(RACK_Z[rack % 2]))


## Ship-space position of slot s.
func slot_ship_position(s: int) -> Vector3:
	return position + slot_position(s)


## A bomb to drop, out in the world: a copy of a hanging one.
func make_bomb() -> Node3D:
	var b := _bombs[0].duplicate() as Node3D
	b.visible = true
	return b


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
	f.node = make_bomb()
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
	var wind := g.ship_controller.net_wind
	var i := _falling.size() - 1
	while i >= 0:
		var f := _falling[i]
		var a := f.pos
		f.vel = Ballistics.step_velocity(f.vel, data.drag, dt, wind)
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
			_trail(g, f, dt)
			var dir := f.vel.normalized() if f.vel.length() > 1.0 else -f.node.transform.basis.z
			var want := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
			var rot := f.node.transform.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(dt * 1.5, 0.0, 1.0))
			f.node.transform = Transform3D(Basis(rot), f.pos)
		i -= 1


## A falling bomb's smoke trail and tail flare, so the fall can be followed from the ship.
func _trail(g: Game, f: Falling, dt: float) -> void:
	var tail := f.pos - f.vel.normalized() * data.bomb_length * 0.6 if f.vel.length() > 1.0 else f.pos
	if data.tail_flare:
		g.fx.bomb_flare(tail)
	if data.trail_interval <= 0.0:
		return
	f.trail_t -= dt
	if f.trail_t <= 0.0:
		f.trail_t += data.trail_interval
		g.fx.bomb_trail(tail, data.trail_life)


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
