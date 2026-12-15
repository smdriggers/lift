class_name ControlSurfaceFx
extends Node3D

## What a damaged rudder or elevator looks like (DESIGN.md §8, IMPLEMENTATION.md §15). One of
## these sits under each fin's `Hinge_*` node, so everything on it swings with the surface:
##  - sound (health full): nothing added;
##  - damaged: a torn hole through the fabric for each hit it has taken (on both faces, at the same
##    deterministic spots on every peer), and loose rags of fabric streaming off the trailing edge,
##    more of them the worse it is;
##  - shot away (health 0): the fabric is gone and the bare framework (spar, ribs and trailing
##    member) shows, with every rag streaming from it.
## It only reads the surface's health fraction (ControlSurfaces replicates it), so repairing
## closes the holes again a step at a time.

const CHORD := 3.5          # the surface's chord, from the hinge back
const Z0 := 0.02            # where its fabric starts behind the hinge line (build_fins.py)
const HOLE_LIFT := 0.02     # holes sit this far off the skin
const RAGS := 8
const HOLE_SHADER := preload("res://assets/shaders/fabric_hole.gdshader")

static var _hole_mat: ShaderMaterial
static var _rag_mat: StandardMaterial3D
static var _frame_mat: StandardMaterial3D
static var _rag_mesh: ArrayMesh

var _dir: Vector3         # out along the fin, away from the hull axis
var _across: Vector3      # through the surface's thickness
var _lo: float            # the surface's root and tip, along _dir from the hinge node
var _hi: float
var _seed: int
var _max_hits: int
var _surface: MeshInstance3D
var _holes: MeshInstance3D
var _frame: Node3D
var _rags: Array[MeshInstance3D] = []
var _rag_basis: Array[Basis] = []
var _rag_phase: PackedFloat32Array = PackedFloat32Array()
var _rag_rate: PackedFloat32Array = PackedFloat32Array()
var _hits_shown: int = -1
var _state: int = -1      # 0 sound, 1 damaged, 2 shot away


## `hinge` is the fin's Hinge node, `dir` the fin's radial direction (ship space), `lo` and `hi`
## where the surface's root and tip lie along it from the hinge, `max_hits` how many hits shoot it
## away.
func setup(hinge: Node3D, dir: Vector3, lo: float, hi: float, seed_value: int, max_hits: int) -> void:
	_dir = dir
	_across = Vector3.RIGHT if absf(dir.y) > 0.5 else Vector3.UP
	_lo = lo
	_hi = hi
	_seed = seed_value
	_max_hits = maxi(max_hits, 1)
	name = "DamageFx"
	for c: Node in hinge.get_children():
		if c is MeshInstance3D:
			_surface = c as MeshInstance3D
			break
	hinge.add_child(self)
	_make_shared()
	_holes = MeshInstance3D.new()
	_holes.name = "Holes"
	_holes.material_override = _hole_mat
	_holes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_holes)
	_build_frame()
	_build_rags()
	update_state(1.0, 0.0)


static func _make_shared() -> void:
	if _hole_mat != null:
		return
	_hole_mat = ShaderMaterial.new()
	_hole_mat.shader = HOLE_SHADER
	_rag_mat = StandardMaterial3D.new()
	_rag_mat.albedo_color = Color(0.6, 0.6, 0.57)
	_rag_mat.roughness = 1.0
	_rag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color(0.46, 0.47, 0.5)
	_frame_mat.metallic = 0.6
	_frame_mat.roughness = 0.5
	# A ragged ribbon, 1 m long and 0.4 m wide at the root, hanging along +z from the origin.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	st.set_normal(Vector3.UP)
	var n := 5
	for j: int in n + 1:
		var t := float(j) / float(n)
		var w := 0.28 * (1.0 - 0.8 * t) * (1.0 + 0.25 * sin(t * 17.0))
		var kink := 0.05 * sin(t * 9.0)
		st.add_vertex(Vector3(-w + kink, 0.0, t))
		st.add_vertex(Vector3(w + kink, 0.0, t))
	_rag_mesh = st.commit()


## Half the surface's thickness at chord fraction u (the same section build_fins.py builds).
static func half_thickness(u: float) -> float:
	return 0.08 * sqrt(maxf(1.0 - u, 0.0)) * (1.0 - u) + 0.02 * u


func _point(s: float, u: float, side: float, lift: float) -> Vector3:
	return _dir * lerpf(_lo, _hi, s) + Vector3(0.0, 0.0, Z0 + CHORD * u) + _across * side * (half_thickness(u) + lift)


func _bar(a: Vector3, b: Vector3, thick: float) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(thick, thick, a.distance_to(b))
	mi.mesh = box
	mi.material_override = _frame_mat
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(d, up), (a + b) * 0.5)
	_frame.add_child(mi)


## The framework left when the fabric is gone: leading spar, trailing member, ribs and a brace.
func _build_frame() -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	_frame.visible = false
	add_child(_frame)
	_bar(_point(0.0, 0.0, 0.0, 0.0), _point(1.0, 0.0, 0.0, 0.0), 0.11)
	_bar(_point(0.0, 1.0, 0.0, 0.0), _point(1.0, 1.0, 0.0, 0.0), 0.07)
	for k: int in 6:
		var s := float(k) / 5.0
		_bar(_point(s, 0.0, 0.0, 0.0), _point(s, 1.0, 0.0, 0.0), 0.06)
	_bar(_point(0.2, 0.0, 0.0, 0.0), _point(0.4, 1.0, 0.0, 0.0), 0.045)
	_bar(_point(0.6, 1.0, 0.0, 0.0), _point(0.8, 0.0, 0.0, 0.0), 0.045)


## Loose rags of fabric on the trailing edge, each pivoting about the fin's radial axis so its
## tip streams to one side and the other.
func _build_rags() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7919
	var z := Vector3(0.0, 0.0, 1.0)
	var y := z.cross(_dir)
	for i: int in RAGS:
		var s := (float(i) + 0.5 + rng.randf_range(-0.3, 0.3)) / float(RAGS)
		var mi := MeshInstance3D.new()
		mi.mesh = _rag_mesh
		mi.material_override = _rag_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rag_len := rng.randf_range(0.8, 1.6)
		var b := Basis(_dir, y, z).scaled_local(Vector3(1.0, 1.0, rag_len))
		mi.position = _point(s, 1.0, 0.0, 0.0) + Vector3(0.0, 0.0, -0.03)
		mi.basis = b
		mi.visible = false
		add_child(mi)
		_rags.append(mi)
		_rag_basis.append(b)
		_rag_phase.append(rng.randf() * TAU)
		_rag_rate.append(rng.randf_range(7.0, 13.0))


func _rebuild_holes(count: int) -> void:
	if count <= 0:
		_holes.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := Vector3(0.0, 0.0, 1.0)
	for i: int in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed * 1009 + i * 31 + 7
		var s := rng.randf_range(0.08, 0.92)
		var u := rng.randf_range(0.1, 0.85)
		var size := rng.randf_range(0.55, 1.0) * 0.5
		var turn := rng.randf() * TAU
		var tag := rng.randf()
		var ax := _dir.rotated(_across, turn) * size
		var ay := z.rotated(_across, turn) * size
		for side: float in [1.0, -1.0]:
			var c := _point(s, u, side, HOLE_LIFT)
			var corners := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(_across * side)
				st.set_color(Color(tag, 0.0, 0.0))
				st.set_uv(uvs[k])
				st.add_vertex(corners[k])
	_holes.mesh = st.commit()


## health: the surface's health fraction (0 shot away, 1 sound); speed: the ship's air speed, which
## sets how hard the rags flutter.
func update_state(health: float, speed: float) -> void:
	var hits := clampi(ceili((1.0 - health) * float(_max_hits) - 0.001), 0, _max_hits)
	var state := 2 if health <= 0.0 else (1 if hits > 0 else 0)
	if state != _state:
		_state = state
		if _surface != null:
			_surface.visible = state != 2
		_holes.visible = state == 1
		_frame.visible = state == 2
	if hits != _hits_shown:
		_hits_shown = hits
		_rebuild_holes(hits if state == 1 else 0)
	if state == 0:
		for r: MeshInstance3D in _rags:
			r.visible = false
		return
	var shown := RAGS if state == 2 else clampi(roundi((1.0 - health) * 10.0), 1, RAGS)
	var amp := 0.15 + 0.55 * clampf(speed / 25.0, 0.0, 1.0)
	var t := Time.get_ticks_msec() * 0.001
	for i: int in _rags.size():
		_rags[i].visible = i < shown
		if i < shown:
			_rags[i].basis = _rag_basis[i] * Basis(Vector3.RIGHT, sin(t * _rag_rate[i] + _rag_phase[i]) * amp)
