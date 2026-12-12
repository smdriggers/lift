@tool
class_name BulletHoles
extends Node3D

## Bullet holes in the envelope's outer cover (DESIGN.md §6.4, IMPLEMENTATION.md §15, bullet holes).
## Every round that hits the envelope leaves one, for the rest of the mission. They're cosmetic:
## the leak is the gas cell's hole (GasDamage), and patching a cell doesn't mend the cover.
## - From outside, each is a small dark dot on the cover.
## - From inside, each glows with the light outside it: the sun (or moon) where it faces it, and
##   the sky's fill light (SkyFill) nearest the way it faces.
## - A hole facing the sun lets in a thin beam, stopped by the first gas cell or walkway in its
##   way (worked out with a ray, not a shadow map), and the nearest few light the patch where
##   their beam lands with a small spotlight that casts no shadow.
## The beams re-aim as the ship turns and the sun moves. The host adds holes (add_hit) and sends
## them to every peer. Tune the look in assets/data/bullet_holes.tres; set preview_holes to
## scatter some in the editor (open ship_preview.tscn or a level).

const GLOW_SHADER := preload("res://assets/shaders/bullet_hole_glow.gdshader")
const OUTSIDE_SHADER := preload("res://assets/shaders/bullet_hole_outside.gdshader")
const BEAM_SHADER := preload("res://assets/shaders/bullet_hole_beam.gdshader")
## The glow round a hole is this many times the hole's size.
const GLOW_SCALE := 2.0
## The glow sits this far inside the cover, and the dark dot this far outside it.
const INSIDE_OFFSET := -0.03
const OUTSIDE_OFFSET := 0.012
## How often the spotlights are handed to the nearest holes, seconds.
const LIGHT_PICK_INTERVAL := 0.15
## The MultiMeshes are drawn whenever any of the ship is in view.
const SHIP_AABB := AABB(Vector3(-20.0, -6.0, -125.0), Vector3(40.0, 42.0, 250.0))
## Shortest beam drawn, metres.
const MIN_BEAM := 0.05

@export var data: BulletHoleData:
	set(v):
		if data != null and data.changed.is_connected(_on_data_changed):
			data.changed.disconnect(_on_data_changed)
		data = v
		if data != null:
			data.changed.connect(_on_data_changed)
		_on_data_changed()

## Editor only: scatter this many holes at random over the envelope, to tune the look.
@export_range(0, 3000) var preview_holes: int = 0:
	set(v):
		preview_holes = v
		if Engine.is_editor_hint() and _built:
			_scatter_preview()

var game: Game

## Replicated host -> clients: every hole, packed (BulletHoleGeometry.pack).
var net_holes: PackedByteArray = PackedByteArray():
	set(v):
		net_holes = v
		_read_net_holes()

# Each hole: (z, angle), the glow's point just inside the cover, the outward normal, and its beam
# (length 0 for none) and the direction it was aimed along.
var _holes: PackedVector2Array = PackedVector2Array()
var _inside: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _beam_len: PackedFloat32Array = PackedFloat32Array()
var _beam_dir: PackedVector3Array = PackedVector3Array()

var _glow_mm: MultiMesh
var _outside_mm: MultiMesh
var _beam_mm: MultiMesh
var _glow_mat: ShaderMaterial
var _outside_mat: ShaderMaterial
var _beam_mat: ShaderMaterial
var _lights: Array[SpotLight3D] = []
var _built: bool = false

var _sun: DirectionalLight3D
var _fill: SkyFill
var _search_timer: float = 0.0
var _light_timer: float = 0.0
# This frame's light, in ship space: where the sun's light travels, its colour and energy, and
# each fill light as [direction to it, colour * energy].
var _travel: Vector3 = Vector3.DOWN
var _sun_color: Color = Color.BLACK
var _sun_energy: float = 0.0
var _fills: Array = []
# What the beams are aimed and coloured for, a re-aim pass in progress (next hole, or -1), and the
# first hole that hasn't been aimed at all yet.
var _aimed: Vector3 = Vector3.ZERO
var _aimed_sig: Vector4 = Vector4.ZERO
var _pass_at: int = -1
var _pass_travel: Vector3 = Vector3.DOWN
var _pass_sig: Vector4 = Vector4.ZERO
var _fresh_from: int = 0


func _ready() -> void:
	if data == null:
		data = load(BulletHoleData.PATH) as BulletHoleData
	_build()
	if Engine.is_editor_hint():
		_scatter_preview()
		return
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:net_holes")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.delta_interval = data.sync_interval
	add_child(sync)


func setup(p_game: Game) -> void:
	game = p_game


## Host: a round hit the envelope at ship-space `pos`.
func add_hit(pos: Vector3) -> void:
	if not multiplayer.is_server() or _holes.size() >= data.max_holes:
		return
	var bytes := net_holes.duplicate()
	bytes.append_array(BulletHoleGeometry.pack(pos.z, BulletHoleGeometry.angle_of(pos)))
	net_holes = bytes


func count() -> int:
	return _holes.size()


## How many holes have a beam now.
func beam_count() -> int:
	var n := 0
	for l: float in _beam_len:
		if l > MIN_BEAM:
			n += 1
	return n


## How many spotlights are lit now.
func light_count() -> int:
	var n := 0
	for l: SpotLight3D in _lights:
		if l.visible:
			n += 1
	return n


# --- Holes ---------------------------------------------------------------------------------------

func _read_net_holes() -> void:
	var n := int(net_holes.size() / 4.0)
	if n < _holes.size():
		_clear()
	var cap := data.max_holes if data != null else n
	for i: int in range(_holes.size(), mini(n, cap)):
		_add(BulletHoleGeometry.unpack(net_holes, i))


func _add(h: Vector2) -> void:
	_holes.append(h)
	_inside.append(Vector3.ZERO)
	_normals.append(Vector3.UP)
	_beam_len.append(0.0)
	_beam_dir.append(Vector3.DOWN)
	if _built:
		_place(_holes.size() - 1)
		_set_counts()


func _clear() -> void:
	_holes.clear()
	_inside.clear()
	_normals.clear()
	_beam_len.clear()
	_beam_dir.clear()
	_fresh_from = 0
	_pass_at = -1
	if _built:
		_set_counts()


func _scatter_preview() -> void:
	if not Engine.is_editor_hint():
		return
	_clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for k: int in mini(preview_holes, data.max_holes):
		_add(Vector2(rng.randf_range(-ShipDims.LENGTH * 0.45, ShipDims.LENGTH * 0.45), rng.randf_range(-PI, PI)))


## Puts hole i's dot and glow on the cover (its beam is set by _aim).
func _place(i: int) -> void:
	var h := _holes[i]
	var n := BulletHoleGeometry.surface_normal(h.x, h.y)
	var p_in := BulletHoleGeometry.surface_point(h.x, h.y, INSIDE_OFFSET)
	_normals[i] = n
	_inside[i] = p_in
	var g := data.hole_size * GLOW_SCALE
	_glow_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(g, g, g)), p_in))
	var b := _basis_along(n)
	var s := data.hole_size
	_outside_mm.set_instance_transform(i, Transform3D(Basis(b.x * s, b.y * s, b.z * s),
		BulletHoleGeometry.surface_point(h.x, h.y, OUTSIDE_OFFSET)))
	_hide_beam(i)
	if i < _fresh_from:
		_fresh_from = i


## A basis whose z is `d` (unit).
static func _basis_along(d: Vector3) -> Basis:
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, d.cross(x), d)


func _hide_beam(i: int) -> void:
	_beam_len[i] = 0.0
	_beam_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _inside[i]))


# --- Drawing -------------------------------------------------------------------------------------

func _build() -> void:
	if _built or data == null:
		return
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_outside_mat = ShaderMaterial.new()
	_outside_mat.shader = OUTSIDE_SHADER
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_glow_mm = _multimesh("Glow", quad, _glow_mat, true)
	_outside_mm = _multimesh("Outside", quad, _outside_mat, false)
	_beam_mm = _multimesh("Beams", _tube(), _beam_mat, true)
	_built = true
	_on_data_changed()


func _multimesh(node_name: String, mesh: Mesh, mat: Material, coloured: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = coloured
	mm.use_custom_data = coloured
	mm.mesh = mesh
	mm.custom_aabb = SHIP_AABB
	var mi := MultiMeshInstance3D.new()
	mi.name = node_name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.custom_aabb = SHIP_AABB
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	return mm


## An open six-sided tube of radius 1 from y = 0 to y = 1.
static func _tube() -> ArrayMesh:
	var sides := 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for k: int in sides:
		var a := TAU * k / sides
		var d := Vector3(cos(a), 0.0, sin(a))
		verts.append(d)
		verts.append(d + Vector3.UP)
		normals.append(d)
		normals.append(d)
	for k: int in sides:
		var a0 := k * 2
		var a1 := ((k + 1) % sides) * 2
		idx.append_array(PackedInt32Array([a0, a1, a0 + 1, a1, a1 + 1, a0 + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _on_data_changed() -> void:
	if not _built or data == null:
		return
	_glow_mat.set_shader_parameter("min_angle", data.min_angle)
	_outside_mat.set_shader_parameter("min_angle", data.min_angle)
	_outside_mat.set_shader_parameter("hole_color", data.outside_color)
	_beam_mat.set_shader_parameter("min_angle", data.min_angle)
	_beam_mat.set_shader_parameter("fade_length", data.beam_fade_length)
	if _glow_mm.instance_count != data.max_holes:
		for mm: MultiMesh in [_glow_mm, _outside_mm, _beam_mm]:
			mm.visible_instance_count = 0
			mm.instance_count = data.max_holes
		if _holes.size() > data.max_holes:
			_holes.resize(data.max_holes)
			_inside.resize(data.max_holes)
			_normals.resize(data.max_holes)
			_beam_len.resize(data.max_holes)
			_beam_dir.resize(data.max_holes)
	for i: int in _holes.size():
		_place(i)
	_set_counts()
	# Re-aim and re-colour everything.
	_aimed = Vector3.ZERO
	_pass_at = -1
	_fresh_from = 0
	_light_timer = 0.0


func _set_counts() -> void:
	var n := mini(_holes.size(), _glow_mm.instance_count)
	_glow_mm.visible_instance_count = n
	_outside_mm.visible_instance_count = n
	_beam_mm.visible_instance_count = n


# --- Following the light -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _built or _holes.is_empty():
		return
	_read_light(delta)
	var sig := _signature()
	if _pass_at < 0 and _fresh_from >= _holes.size():
		var moved := _aimed == Vector3.ZERO or rad_to_deg(_aimed.angle_to(_travel)) > data.reaim_degrees
		var recolour := (sig - _aimed_sig).length() > 0.03 * maxf(_aimed_sig.length(), 0.05)
		if moved or recolour:
			_pass_at = 0
			_pass_travel = _travel
			_pass_sig = sig
	var budget := data.holes_per_frame
	# New holes first, aimed like the rest.
	while _fresh_from < _holes.size() and budget > 0:
		_aim(_fresh_from, _aimed if _aimed != Vector3.ZERO else _travel)
		_fresh_from += 1
		budget -= 1
	while _pass_at >= 0 and budget > 0:
		if _pass_at >= _holes.size():
			_aimed = _pass_travel
			_aimed_sig = _pass_sig
			_pass_at = -1
			break
		_aim(_pass_at, _pass_travel)
		_pass_at += 1
		budget -= 1


## The sun's and the fill lights' direction (in ship space), colour and energy this frame.
func _read_light(delta: float) -> void:
	_search_timer -= delta
	if (_sun == null or not is_instance_valid(_sun)) and _search_timer <= 0.0:
		_search_timer = 1.0
		_find_lights()
	var inv := global_basis.inverse()
	if _sun != null and is_instance_valid(_sun) and _sun.is_visible_in_tree():
		_travel = (inv * -_sun.global_basis.z).normalized()
		_sun_color = _sun.light_color
		_sun_energy = _sun.light_energy
	else:
		_sun_energy = 0.0
	_fills.clear()
	if _fill != null and is_instance_valid(_fill):
		for c: Node in _fill.get_children():
			var l := c as DirectionalLight3D
			if l != null and l.is_visible_in_tree():
				_fills.append([(inv * l.global_basis.z).normalized(), l.light_color * l.light_energy])


func _find_lights() -> void:
	var root: Node = null
	if game != null and game.world != null:
		_sun = game.world.sun
		_fill = game.world.get_node_or_null("SkyFill") as SkyFill
		return
	if Engine.is_editor_hint():
		root = get_tree().edited_scene_root
	if root != null:
		_sun = root.find_child("Sun", true, false) as DirectionalLight3D
		_fill = root.find_child("SkyFill", true, false) as SkyFill


## The light's colours, to tell when they've changed enough to re-colour the holes.
func _signature() -> Vector4:
	var s := Vector4(_sun_color.r, _sun_color.g, _sun_color.b, 0.0) * _sun_energy
	for f: Array in _fills:
		var c: Color = f[1]
		s.w += c.r + c.g + c.b
	return s


## The sky's light on a hole facing `n`: mostly the nearest fill light's.
func _sky_light(n: Vector3) -> Color:
	var sum := Color.BLACK
	var wsum := 0.0
	for f: Array in _fills:
		var w := pow(n.dot(f[0] as Vector3) * 0.5 + 0.5, 4.0)
		sum += (f[1] as Color) * w
		wsum += w
	return sum / wsum if wsum > 0.0 else Color.BLACK


## Colours hole i's glow and aims its beam along `travel`.
func _aim(i: int, travel: Vector3) -> void:
	var n := _normals[i]
	var facing := n.dot(-travel)
	var glow := _sky_light(n) * data.sky_glow + _sun_color * (_sun_energy * maxf(facing, 0.0) * data.sun_glow)
	var peak := maxf(glow.r, maxf(glow.g, glow.b))
	_glow_mm.set_instance_color(i, glow / peak if peak > 0.0 else Color.BLACK)
	_glow_mm.set_instance_custom_data(i, Color(n.x, n.y, n.z, peak))
	var reach := 0.0
	if facing > data.min_facing and _sun_energy > 0.001:
		reach = BulletHoleGeometry.beam_length(_inside[i], travel, data.max_beam_length)
		reach = _ray(_inside[i], travel, reach)
	if reach <= MIN_BEAM:
		_hide_beam(i)
		return
	_beam_len[i] = reach
	_beam_dir[i] = travel
	var b := _basis_along(travel)
	_beam_mm.set_instance_transform(i, Transform3D(Basis(b.x, travel * reach, b.y), _inside[i]))
	_beam_mm.set_instance_custom_data(i, Color(reach, data.beam_width, data.beam_intensity * _sun_energy, data.beam_spread))
	_beam_mm.set_instance_color(i, _sun_color)


## How far along a ray from `from` the first walkway, floor or ladder is, at most `reach`.
func _ray(from: Vector3, dir: Vector3, reach: float) -> float:
	if Engine.is_editor_hint() or reach <= MIN_BEAM:
		return reach
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(to_global(from), to_global(from + dir * reach), data.beam_collision_mask)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return reach
	return from.distance_to(to_local(hit["position"] as Vector3))


# --- Spotlights ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _built:
		return
	_light_timer -= delta
	if _light_timer > 0.0:
		return
	_light_timer = LIGHT_PICK_INTERVAL
	_pick_lights()


## Gives the spotlights to the sun-facing holes whose patch is nearest the camera.
func _pick_lights() -> void:
	var cam := _camera()
	var picks: Array[Vector2] = []
	if cam != null and _sun_energy > 0.001 and data.max_lights > 0:
		var eye := to_local(cam.global_position)
		for i: int in _beam_len.size():
			var l := _beam_len[i]
			if l <= MIN_BEAM:
				continue
			var d := eye.distance_to(_inside[i] + _beam_dir[i] * l)
			if d < data.light_distance:
				picks.append(Vector2(d, i))
		picks.sort()
	var used := mini(picks.size(), data.max_lights)
	while _lights.size() < used:
		var s := SpotLight3D.new()
		s.shadow_enabled = false
		s.light_specular = 0.3
		s.distance_fade_enabled = true
		s.light_cull_mask = ShipLighting.LAMP_MASK
		add_child(s, false, Node.INTERNAL_MODE_BACK)
		_lights.append(s)
	for k: int in _lights.size():
		var s := _lights[k]
		if k >= used:
			s.visible = false
			continue
		var i := int(picks[k].y)
		var dir := _beam_dir[i]
		s.position = _inside[i]
		s.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
		s.spot_range = _beam_len[i] * data.light_range_scale + 0.5
		s.spot_angle = data.spot_angle
		s.light_color = _sun_color
		s.light_energy = _sun_energy * data.light_energy
		s.distance_fade_begin = maxf(data.light_distance - data.light_fade, 0.0)
		s.distance_fade_length = data.light_fade
		s.visible = true


func _camera() -> Camera3D:
	if Engine.is_editor_hint():
		if not Engine.has_singleton(&"EditorInterface"):
			return null
		var ei: Object = Engine.get_singleton(&"EditorInterface")
		var vp := ei.call(&"get_editor_viewport_3d", 0) as SubViewport
		return vp.get_camera_3d() if vp != null else null
	return get_viewport().get_camera_3d()
