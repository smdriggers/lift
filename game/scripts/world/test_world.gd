class_name TestWorld
extends Node3D

## The root of a level scene (scenes/levels/, IMPLEMENTATION.md §15, levels), in WORLD space.
## The level's content is its nodes: the Sun, the WorldEnvironment, the FogFloor, its Islands with
## their BombTargets, and its fighter Waves. This script finds them and adds the clouds and
## lightning. Each frame this node takes the inverse of the ship's pose, so the world moves around
## the static ship interior (IMPLEMENTATION.md §3.1). Every peer loads the same level.

## The fog floor's height. The FogFloor node only shows it: the sim (sinking, bombs, rounds)
## uses this.
const FOG_FLOOR_Y := 0.0

## Fog density when the camera is deep inside the fog floor: nothing past about 50 m shows, but
## the instruments a few metres away stay readable (DESIGN.md §6.5: you fly by them in there).
const IN_FOG_DENSITY := 0.06
const IN_FOG_DEPTH := 12.0

var ship: ShipController
var environment: Environment
var _base_fog_density: float = -1.0
## Island tops for bombs to strike: (x, top y, z, radius), world space.
var island_tops: Array[Vector4] = []
## Target rings painted on island tops: (x, y, z, radius), world space.
var targets: Array[Vector4] = []
var _target_nodes: Array[BombTarget] = []
var sun: DirectionalLight3D
var clouds: CloudLayer
var lightning: LightningFx
var _cloud_base: float = 420.0
var _fog_floor_mat: StandardMaterial3D


func _ready() -> void:
	if _run_directly():
		return
	sun = $Sun as DirectionalLight3D
	environment = ($WorldEnvironment as WorldEnvironment).environment
	_fog_floor_mat = ($FogFloor as MeshInstance3D).material_override as StandardMaterial3D
	for n: Node in find_children("*", "Island", true, false):
		var island := n as Island
		var p := to_local(island.global_position)
		island_tops.append(Vector4(p.x, p.y, p.z, island.radius * island.scale.x))
	for n: Node in find_children("*", "BombTarget", true, false):
		var t := n as BombTarget
		var p := to_local(t.global_position)
		targets.append(Vector4(p.x, p.y, p.z, t.radius()))
		_target_nodes.append(t)
	clouds = CloudLayer.new()
	clouds.name = "Clouds"
	clouds.ship = ship
	add_child(clouds)
	lightning = LightningFx.new()
	lightning.name = "Lightning"
	lightning.world = self
	add_child(lightning)


func _process(_delta: float) -> void:
	if ship == null:
		return
	var pose := ship.display_pose
	transform = ShipFrame.world_root_transform(pose)
	if environment != null:
		environment.sky_rotation = pose.basis.inverse().get_euler()
		var cam := get_viewport().get_camera_3d()
		# Height fog thickens toward the fog floor; fog_height is in scene (ship) space. Godot's
		# height fog depends only on how far a surface is below fog_height, not on its distance
		# from the camera, so it never rises above the camera: otherwise flying low (or sinking
		# into the floor) washed out the room you're standing in. Distance fog does the closing
		# in below.
		var fog_top := (transform * Vector3(0.0, FOG_FLOOR_Y + 120.0, 0.0)).y
		if cam != null:
			fog_top = minf(fog_top, cam.global_position.y - 2.0)
		environment.fog_height = fog_top
		# Inside the fog floor the view closes in.
		if _base_fog_density < 0.0:
			_base_fog_density = environment.fog_density
		var depth := 0.0
		if cam != null:
			depth = FOG_FLOOR_Y - (pose * cam.global_position).y
		var k := clampf(depth / IN_FOG_DEPTH, 0.0, 1.0)
		environment.fog_density = lerpf(_base_fog_density, IN_FOG_DENSITY, k * k)


## Run on its own from the editor (Run Current Scene, F6), a level isn't a game yet: open the
## main scene, which starts a solo game in this level.
func _run_directly() -> bool:
	if get_parent() != get_tree().root or get_tree().current_scene != self:
		return false
	Game.direct_level = scene_file_path
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
	return true


## The level's fighter waves, in order (the children of its "Waves" node).
func waves() -> Array[FighterWave]:
	var out: Array[FighterWave] = []
	var holder := get_node_or_null("Waves")
	if holder != null:
		for c: Node in holder.get_children():
			if c is FighterWave:
				out.append(c as FighterWave)
	return out


## Blacken the rings that have been struck.
func show_struck(struck: PackedByteArray) -> void:
	for i: int in mini(struck.size(), _target_nodes.size()):
		_target_nodes[i].set_struck(struck[i] != 0)


## Lights the world for the hour and the weather: the sun (or moon), the sky shader, fog,
## exposure and how many clouds show. Directions are world space, and this node is the world.
func apply_sky(l: SkyLighting) -> void:
	SkyApply.apply(l, sun, environment, get_node_or_null("SkyFill") as SkyFill)
	if environment != null:
		_base_fog_density = l.fog_density
	if _fog_floor_mat != null:
		_fog_floor_mat.albedo_color = l.fog_floor_color
	if clouds != null:
		clouds.apply(l)
	_cloud_base = l.cloud_base


## A lightning strike at world (x, z) (Game relays these from the host).
func strike_lightning(x: float, z: float) -> void:
	if ship != null:
		lightning.strike(x, z, _cloud_base, ship.display_pose.origin)


## Lightning's flash, 0..1, on the sky and the clouds.
func set_flash(f: float) -> void:
	clouds.set_flash(f)
	if environment != null:
		var mat := environment.sky.sky_material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("flash", f)
