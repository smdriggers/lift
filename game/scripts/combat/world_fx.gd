class_name WorldFx
extends Node

## Cheap particle puffs in WORLD space: smoke trails, sparks, muzzle flashes and explosions.
## Engine particle systems simulate in scene space, which here is ship space (the world moves
## around the ship), so puffs are simulated by hand and drawn as one MultiMesh under the World
## node. Purely cosmetic and local to each peer.

const MAX_PUFFS := 1500


class Puff:
	var pos: Vector3
	var vel: Vector3
	var age: float
	var life: float
	var size0: float
	var size1: float
	var color: Color
	## Steady upward pull, m/s² (hot smoke rising); 0 for most puffs.
	var lift: float


var _puffs: Array[Puff] = []
var _mm: MultiMesh


func setup(world: Node3D) -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 10
	sphere.rings = 5
	sphere.radius = 0.5
	sphere.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = sphere
	_mm.instance_count = MAX_PUFFS
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Fx"
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16384.0
	world.add_child(mmi)


func emit(pos: Vector3, vel: Vector3, life: float, size0: float, size1: float, color: Color, lift: float = 0.0) -> void:
	if _puffs.size() >= MAX_PUFFS:
		return
	var p := Puff.new()
	p.pos = pos
	p.vel = vel
	p.life = life
	p.size0 = size0
	p.size1 = size1
	p.color = color
	p.lift = lift
	_puffs.append(p)


func smoke(pos: Vector3, dark: bool = true) -> void:
	var c := Color(0.12, 0.11, 0.1, 0.65) if dark else Color(0.6, 0.6, 0.6, 0.5)
	emit(pos, Vector3(randf_range(-1, 1), randf_range(0.5, 2.0), randf_range(-1, 1)), 3.5, 1.2, 7.0, c)


func spark(pos: Vector3) -> void:
	emit(pos, Vector3.ZERO, 0.12, 0.6, 1.6, Color(4.0, 2.6, 1.0, 1.0))


func flash(pos: Vector3) -> void:
	emit(pos, Vector3.ZERO, 0.05, 0.5, 0.9, Color(6.0, 4.0, 1.5, 1.0))


func explosion(pos: Vector3) -> void:
	for i: int in 14:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 14.0
		emit(pos, v, randf_range(0.4, 0.9), 3.0, 9.0, Color(6.0, 2.5, 0.6, 1.0))
	for i: int in 10:
		var v := Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 6.0
		emit(pos, v, randf_range(2.5, 4.5), 4.0, 14.0, Color(0.1, 0.09, 0.08, 0.7))


## A bomb going off, made to read from a ship 400 m up: a white flash, a fireball, a ring of
## dust thrown out along the ground and a tall column of smoke that hangs for a quarter of a
## minute. In the fog floor it's a muffled glow and grey spray.
func bomb_burst(pos: Vector3, in_fog: bool = false) -> void:
	if not in_fog:
		emit(pos, Vector3.ZERO, 0.25, 30.0, 70.0, Color(8.0, 7.0, 5.0, 1.0))
	var fire := Color(6.0, 2.5, 0.6, 1.0) if not in_fog else Color(2.0, 1.2, 0.6, 0.8)
	for i: int in 24:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1)) * 30.0
		emit(pos, v, randf_range(0.8, 1.8), 8.0, 28.0, fire)
	var dust := Color(0.55, 0.48, 0.36, 0.7) if not in_fog else Color(0.75, 0.75, 0.75, 0.5)
	for i: int in 18:
		var a := TAU * float(i) / 18.0
		var v := Vector3(cos(a), 0.08, sin(a)) * randf_range(28.0, 40.0)
		emit(pos + Vector3(0.0, 2.0, 0.0), v, randf_range(3.0, 5.0), 6.0, 26.0, dust)
	var smoke_c := Color(0.1, 0.09, 0.08, 0.8) if not in_fog else Color(0.7, 0.7, 0.7, 0.5)
	for i: int in 22:
		var v := Vector3(randf_range(-1, 1) * 4.0, randf_range(4.0, 18.0), randf_range(-1, 1) * 4.0)
		emit(pos, v, randf_range(9.0, 15.0), 12.0, 55.0, smoke_c, randf_range(4.0, 8.0))


## One puff of a falling bomb's smoke trail: pale, drifting a little.
func bomb_trail(pos: Vector3, life: float) -> void:
	emit(pos, Vector3(randf_range(-0.4, 0.4), 0.3, randf_range(-0.4, 0.4)), life, 1.2, 6.0, Color(0.9, 0.9, 0.86, 0.6))


## A falling bomb's spotting flare: a bright point at its tail, renewed every physics tick.
func bomb_flare(pos: Vector3) -> void:
	emit(pos, Vector3.ZERO, 0.035, 1.6, 1.6, Color(6.0, 3.5, 1.2, 1.0))


func _process(delta: float) -> void:
	var i := _puffs.size() - 1
	while i >= 0:
		var p := _puffs[i]
		p.age += delta
		if p.age >= p.life:
			_puffs[i] = _puffs[_puffs.size() - 1]
			_puffs.pop_back()
		else:
			p.pos += p.vel * delta
			p.vel *= exp(-1.5 * delta)
			p.vel.y += p.lift * delta
		i -= 1
	var n := 0
	for p: Puff in _puffs:
		var k := p.age / p.life
		var s := lerpf(p.size0, p.size1, k)
		_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, s, s)), p.pos))
		var c := p.color
		c.a *= 1.0 - k
		_mm.set_instance_color(n, c)
		n += 1
	_mm.visible_instance_count = n


func count() -> int:
	return _puffs.size()
