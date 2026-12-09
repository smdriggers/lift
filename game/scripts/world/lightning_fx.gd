class_name LightningFx
extends Node3D

## What a lightning strike looks like (IMPLEMENTATION.md §15, lightning): a jagged bolt from the
## cloud down into the fog floor, flickering for a third of a second, lighting the clouds round
## it, the whole sky, and the ship through a light from the strike's direction. Lives in the
## world (TestWorld), so positions are world space. Strikes come from the host (Game).

## Flicker: (start s, end s, strength) pulses.
const PULSES := [Vector3(0.0, 0.06, 1.0), Vector3(0.09, 0.15, 0.7), Vector3(0.21, 0.34, 0.9)]
const DURATION := 0.6

var world: TestWorld
var _light: DirectionalLight3D
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _t: float = -1.0
## Debug: stay at the first flash's peak.
var hold: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_light = DirectionalLight3D.new()
	_light.name = "LightningLight"
	_light.light_color = Color(0.78, 0.84, 1.0)
	_light.light_energy = 0.0
	_light.shadow_enabled = true
	_light.visible = false
	add_child(_light)
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0)
	_bolt_mat.emission_enabled = true
	_bolt_mat.emission = Color(0.8, 0.86, 1.0)
	_bolt_mat.emission_energy_multiplier = 8.0
	_bolt_mat.disable_fog = true
	_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt = MeshInstance3D.new()
	_bolt.name = "Bolt"
	_bolt.material_override = _bolt_mat
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)


## A strike at world point (x, z) under a cloud whose base is at `top_y`; `eye` is where the
## ship is (world), so the bolt's ribbon faces it.
func strike(x: float, z: float, top_y: float, eye: Vector3) -> void:
	_rng.seed = hash(Vector2(x, z))
	var top := Vector3(x, top_y + 150.0, z)
	var bottom_y := TestWorld.FOG_FLOOR_Y
	_bolt.mesh = _build_bolt(top, bottom_y, eye)
	_bolt.visible = true
	var to_ship := (eye - Vector3(x, top_y * 0.6, z)).normalized()
	var up := Vector3.UP if absf(to_ship.y) < 0.99 else Vector3.FORWARD
	_light.basis = Basis.looking_at(to_ship, up)
	_light.visible = true
	_t = 0.0
	if world.clouds != null:
		world.clouds.flash_at(Vector3(x, top_y + 200.0, z))


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if hold:
		_t = 0.03
	var f := 0.0
	for p: Vector3 in PULSES:
		if _t >= p.x and _t < p.y:
			f = maxf(f, p.z)
		elif _t >= p.y:
			f = maxf(f, p.z * exp(-(_t - p.y) * 18.0) * 0.6)
	if _t > DURATION:
		f = 0.0
		_t = -1.0
		_light.visible = false
		_bolt.visible = false
	_light.light_energy = f * 1.1
	_bolt.visible = f > 0.25
	_bolt_mat.emission_energy_multiplier = 8.0 * f
	world.set_flash(f)


func _build_bolt(top: Vector3, bottom_y: float, eye: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := _zigzag(top, bottom_y, 26, 70.0)
	_ribbon(st, main, eye, 16.0)
	# A few branches off the main channel, thinner and fading out.
	for b: int in 4:
		var i := _rng.randi_range(3, main.size() - 6)
		var start := main[i]
		var end_y := start.y - _rng.randf_range(250.0, 600.0)
		var branch := _zigzag(start, maxf(end_y, bottom_y), 8, 60.0)
		_ribbon(st, branch, eye, 7.0)
	st.generate_normals()
	return st.commit()


func _zigzag(top: Vector3, bottom_y: float, n: int, wander: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var p := top
	pts.append(p)
	var drift := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * wander * 0.3
	for i: int in n:
		var y := lerpf(top.y, bottom_y, float(i + 1) / float(n))
		p = Vector3(p.x + drift.x + _rng.randf_range(-wander, wander), y, p.z + drift.y + _rng.randf_range(-wander, wander))
		pts.append(p)
	return pts


func _ribbon(st: SurfaceTool, pts: PackedVector3Array, eye: Vector3, width: float) -> void:
	for i: int in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var w := width * (1.0 - 0.5 * float(i) / float(pts.size()))
		var side := (b - a).cross(eye - a).normalized() * w * 0.5  # faces the ship
		st.add_vertex(a - side)
		st.add_vertex(a + side)
		st.add_vertex(b + side)
		st.add_vertex(a - side)
		st.add_vertex(b + side)
		st.add_vertex(b - side)
