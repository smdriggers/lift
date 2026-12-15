class_name ProjectileManager
extends Node

## All rounds in flight, in WORLD space (IMPLEMENTATION.md §4.3). Rounds are lightweight records
## stepped each physics tick with swept hit tests, never rigid bodies.
## Every peer simulates every round (the shooter broadcasts each shot); only the host applies
## damage, so effects are local and cheap while outcomes stay authoritative.
## Tracers render as stretched boxes in one MultiMesh under the World node.

const TEAM_SHIP := 0
const TEAM_ENEMY := 1
const MAX_ROUNDS := 2048
const MAX_TRACERS := 512
const FOG_FLOOR_Y := 0.0


class Round:
	var pos: Vector3
	var vel: Vector3
	var age: float
	var life: float
	var drag: float
	var damage: float
	var team: int
	var shooter: int
	var tracer: bool


var game: Game
var _rounds: Array[Round] = []
var _tracers: MultiMesh
var _hull_t: float = 1.0
var _mount_t: float = 2.0
var _turrets: Array[TurretStation] = []
## Ship-space centres of the engine gondolas (half extents ShipGreybox.GONDOLA_HALF).
var _gondola_boxes: PackedVector3Array = PackedVector3Array()


func setup(p_game: Game) -> void:
	game = p_game
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	_tracers = MultiMesh.new()
	_tracers.transform_format = MultiMesh.TRANSFORM_3D
	_tracers.use_colors = true
	_tracers.mesh = box
	_tracers.instance_count = MAX_TRACERS
	_tracers.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Tracers"
	mmi.multimesh = _tracers
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16384.0
	game.world.add_child(mmi)


## Fire a round from this peer and broadcast it to everyone else.
func fire(pos: Vector3, vel: Vector3, team: int, tracer: bool, damage: float, drag: float, life: float) -> void:
	var shooter := multiplayer.get_unique_id()
	_spawn(pos, vel, team, shooter, tracer, damage, drag, life)
	_rpc_fire.rpc(pos, vel, team, shooter, tracer, damage, drag, life)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_fire(pos: Vector3, vel: Vector3, team: int, shooter: int, tracer: bool, damage: float, drag: float, life: float) -> void:
	_spawn(pos, vel, team, shooter, tracer, damage, drag, life)


func _spawn(pos: Vector3, vel: Vector3, team: int, shooter: int, tracer: bool, damage: float, drag: float, life: float) -> void:
	if _rounds.size() >= MAX_ROUNDS:
		return
	var r := Round.new()
	r.pos = pos
	r.vel = vel
	r.life = life
	r.drag = drag
	r.damage = damage
	r.team = team
	r.shooter = shooter
	r.tracer = tracer
	_rounds.append(r)


func count() -> int:
	return _rounds.size()


func _physics_process(delta: float) -> void:
	var server := multiplayer.is_server()
	var pose := game.ship_controller.display_pose
	var fighters := game.alive_fighters()
	var wind := game.ship_controller.net_wind
	var i := _rounds.size() - 1
	while i >= 0:
		var r := _rounds[i]
		var p0 := r.pos
		r.vel = Ballistics.step_velocity(r.vel, r.drag, delta, wind)
		r.pos += r.vel * delta
		r.age += delta
		var dead := r.age > r.life or r.pos.y < FOG_FLOOR_Y
		if not dead and r.team == TEAM_SHIP:
			for f: Fighter in fighters:
				var part := f.hit_test(p0, r.pos)
				if part >= 0:
					game.fx.spark(r.pos)
					if server:
						f.apply_hit(part, r.damage, r.shooter)
					dead = true
					break
		elif not dead and r.team == TEAM_ENEMY:
			var hit := _ship_hit(pose, p0, r.pos)
			var gondola := _gondola_hit(pose, p0, r.pos)
			var mount := _turret_hit(pose, p0, r.pos)
			var fin := game.control_surfaces.hit_test(ShipFrame.world_to_ship_point(pose, p0), ShipFrame.world_to_ship_point(pose, r.pos))
			var hull_t := _hull_t if hit != Vector3.INF else 2.0
			var gondola_t := gondola.y if gondola.x >= 0.0 else 2.0
			if fin.x >= 0.0 and fin.y <= hull_t and fin.y <= gondola_t and (mount == null or fin.y <= _mount_t):
				var fp := p0.lerp(r.pos, fin.y)
				game.fx.spark(fp)
				if server:
					game.control_surfaces.register_hit(int(fin.x))
					game.net_ship_hits += 1
				dead = true
			elif mount != null and _mount_t <= hull_t and _mount_t <= gondola_t:
				var mp := p0.lerp(r.pos, _mount_t)
				game.fx.spark(mp)
				if server:
					mount.register_hit()
					game.net_ship_hits += 1
				dead = true
			elif gondola.x >= 0.0 and gondola_t <= hull_t:
				var gp := p0.lerp(r.pos, gondola.y)
				game.fx.spark(gp)
				if server:
					game.register_gondola_hit(int(gondola.x), gp)
				dead = true
			elif hit != Vector3.INF:
				game.fx.spark(hit)
				if server:
					game.register_ship_hit(hit)
				dead = true
			else:
				var victim := _crew_hit(pose, p0, r.pos)
				if victim != null:
					game.fx.flash(ShipFrame.ship_to_world_point(pose, victim.position + Vector3(0.0, 1.0, 0.0)))
					if server:
						if victim is Player:
							(victim as Player).vitals.apply_damage(r.damage)
						else:
							(victim as CrewBot).apply_damage(r.damage)
					dead = true
		if dead:
			_rounds[i] = _rounds[_rounds.size() - 1]
			_rounds.pop_back()
		i -= 1


## The turret whose mount the segment hits first, or null. Sets _mount_t.
func _turret_hit(pose: Transform3D, a_world: Vector3, b_world: Vector3) -> TurretStation:
	if _turrets.is_empty():
		for s: Station in game.ship.stations.values():
			if s is TurretStation:
				_turrets.append(s)
	var a := ShipFrame.world_to_ship_point(pose, a_world)
	var b := ShipFrame.world_to_ship_point(pose, b_world)
	var best: TurretStation = null
	_mount_t = 2.0
	for t: TurretStation in _turrets:
		var u := Ballistics.segment_sphere_t(a, b, t.mount_centre(), t.gun.mount_hit_radius)
		if u >= 0.0 and u < _mount_t:
			_mount_t = u
			best = t
	return best


## Which engine gondola the segment hits first, and where along it: (index, t), or (-1, -1).
func _gondola_hit(pose: Transform3D, a_world: Vector3, b_world: Vector3) -> Vector2:
	if _gondola_boxes.is_empty():
		for i: int in ShipGreybox.ENGINE_GONDOLAS.size():
			_gondola_boxes.append(game.ship.gondola_centre(i))
	var a := ShipFrame.world_to_ship_point(pose, a_world)
	var b := ShipFrame.world_to_ship_point(pose, b_world)
	var best := Vector2(-1.0, -1.0)
	for i: int in _gondola_boxes.size():
		var t := Ballistics.segment_box_t(a, b, _gondola_boxes[i], ShipGreybox.GONDOLA_HALF)
		if t >= 0.0 and (best.x < 0.0 or t < best.y):
			best = Vector2(float(i), t)
	return best


## First point of the segment inside the hull or control car, or Vector3.INF. Sets _hull_t to
## how far along the segment that is.
func _ship_hit(pose: Transform3D, a_world: Vector3, b_world: Vector3) -> Vector3:
	var a := ShipFrame.world_to_ship_point(pose, a_world)
	var b := ShipFrame.world_to_ship_point(pose, b_world)
	# Cheap reject against the hull's bounding capsule.
	if absf(a.z) > ShipDims.LENGTH * 0.5 + 20.0 and absf(b.z) > ShipDims.LENGTH * 0.5 + 20.0 and signf(a.z) == signf(b.z):
		return Vector3.INF
	var steps := 6
	for s: int in range(1, steps + 1):
		var q := a.lerp(b, float(s) / float(steps))
		if _in_hull(q):
			# Close in on where it crossed the envelope (for the hole in the cover).
			var lo := float(s - 1) / float(steps)
			var hi := float(s) / float(steps)
			for k: int in 6:
				var mid := (lo + hi) * 0.5
				if _in_hull(a.lerp(b, mid)):
					hi = mid
				else:
					lo = mid
			_hull_t = hi
			return ShipFrame.ship_to_world_point(pose, a.lerp(b, hi))
	return Vector3.INF


static func _in_hull(q: Vector3) -> bool:
	return absf(q.z) < ShipDims.LENGTH * 0.5 and Vector2(q.x, q.y - ShipDims.AXIS_Y).length() < ShipDims.hull_radius(q.z)


## The first living crew member (player or AI) the segment passes through, or null. Crew inside
## the hull are covered by _ship_hit (the envelope stops the round first); this catches crew
## outside it: the control car, turrets and gondolas.
func _crew_hit(pose: Transform3D, a_world: Vector3, b_world: Vector3) -> Node3D:
	var a := ShipFrame.world_to_ship_point(pose, a_world)
	var b := ShipFrame.world_to_ship_point(pose, b_world)
	# Cheap reject: nobody is far outside the ship.
	var mid := (a + b) * 0.5
	if absf(mid.z) > ShipDims.LENGTH * 0.6 + a.distance_to(b) or absf(mid.x) > 40.0 + a.distance_to(b):
		return null
	for node: Node in game.players.get_children():
		var p := node as Player
		if p == null or p.is_dead():
			continue
		for c: Vector3 in p.hit_centres():
			if Ballistics.segment_hits_sphere(a, b, c, p.data.hit_radius):
				return p
	for bot: CrewBot in game.bots():
		for c: Vector3 in bot.hit_centres():
			if Ballistics.segment_hits_sphere(a, b, c, bot.data.hit_radius):
				return bot
	return null


func _process(_delta: float) -> void:
	var n := 0
	for r: Round in _rounds:
		if not r.tracer or n >= MAX_TRACERS:
			continue
		var length := clampf(r.vel.length() * 0.025, 2.0, 16.0)
		var dir := r.vel.normalized()
		var centre := r.pos - dir * (length * 0.5)
		# The ship's are yellow-white; the enemy's red-orange (kept low in green and blue so the
		# tonemapper doesn't wash them out to white) and a little fatter, to read against the sky.
		var ours := r.team == TEAM_SHIP
		var width := 0.12 if ours else 0.2
		var xf := Transform3D(GreyboxBuilder.basis_along(dir) * Basis.from_scale(Vector3(width, width, length)), centre)
		_tracers.set_instance_transform(n, xf)
		_tracers.set_instance_color(n, Color(5.0, 3.0, 1.0) if ours else Color(3.5, 0.25, 0.08))
		n += 1
	_tracers.visible_instance_count = n
