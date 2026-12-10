class_name BombsightStation
extends Station

## The bombsight beside the release panel, forward of the bomb bay (DESIGN.md §7.5). The aimer looks straight
## through a sight in the hull floor: an eyepiece view, black but for a round lens with
## graduated crosshairs. The sight swings so the crosshairs sit where a bomb let go now would
## land: on an island top under the ship if there is one, else on the fog floor.
## W drops one bomb, S a stick, Space works the bay doors. Releasing goes through the bomb
## release panel, so the same rules apply (doors fully open).

const SIGHT_FOV := 25.0
const LENS_SHADER := preload("res://assets/shaders/bombsight_lens.gdshader")
## Islands further than this from the ship (horizontally) aren't checked for the reticle, m.
const ISLAND_SEARCH := 2500.0

var _camera: Camera3D
var _lens: CanvasLayer
var _fall_time: float = -1.0
## Host, AI aimer: target index -> time (s) before it tries that ring again.
var _ai_wait: Dictionary = {}
## Host, AI aimer: whether a target ring was in range last tick. It works the door lever only
## when that changes, so a player at the release panel can still open or shut them.
var _ai_in_range: int = -1


static func make() -> BombsightStation:
	var s := BombsightStation.new()
	s.name = "Bombsight"
	s.display_name = "the bombsight"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.0, -0.05)
	interact_size = Vector3(0.5, 0.5, 0.4)
	stand_offset = Vector3(0.0, 0.0, 0.7)


func _build() -> void:
	var metal := GreyboxBuilder.make_material(Color(0.25, 0.27, 0.28), 0.8, 0.45)
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	# Modelled sight on its column (build_station_props.py); the grey-box below is the fallback.
	if StationArt.add(self, "Bombsight_body") != null:
		return
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.1, 0.9, 0.1)
	post.mesh = pm
	post.position = Vector3(0.0, 0.45, -0.1)
	post.material_override = metal
	add_child(post)
	# The sight head with its eyepiece, looking down through a tube in the floor.
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.22, 0.2, 0.3)
	head.mesh = hm
	head.position = Vector3(0.0, 0.95, -0.05)
	head.material_override = brass
	add_child(head)
	var tube := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.06
	tm.bottom_radius = 0.06
	tm.height = 1.4
	tube.mesh = tm
	tube.position = Vector3(0.0, 0.2, -0.05)
	tube.material_override = metal
	add_child(tube)


func _ready() -> void:
	super()
	# The sight's view: straight down from under the hull, forward at the top of the frame.
	_camera = Camera3D.new()
	_camera.name = "SightCamera"
	_camera.fov = SIGHT_FOV
	_camera.near = 0.5
	_camera.far = 20000.0
	add_child(_camera)
	var at := Vector3(position.x, position.y - ShipDims.KEEL_FLOOR_OFFSET - 0.3, position.z)
	_camera.transform = transform.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at)


func get_view_camera() -> Camera3D:
	return _camera


func _panel() -> BombReleaseStation:
	return game().ship.stations.get("BombRelease") as BombReleaseStation


func local_entered() -> void:
	# The eyepiece: black but for the round lens, with etched crosshairs (assets/shaders).
	_lens = CanvasLayer.new()
	_lens.name = "BombsightLens"
	_lens.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = LENS_SHADER
	rect.material = mat
	_lens.add_child(rect)
	add_child(_lens)


func local_exited() -> void:
	if _lens != null:
		_lens.queue_free()
		_lens = null


## World-space landing point of a bomb let go now, and its fall time; x = INF if none.
func predicted_landing(out_time: PackedFloat32Array = PackedFloat32Array()) -> Vector3:
	var g := game()
	var panel := _panel()
	if g == null or panel == null:
		return Vector3(INF, INF, INF)
	var sc := g.ship_controller
	var pose := sc.display_pose
	var s := panel.sim.next_slot() if is_multiplayer_authority() else _next_loaded(panel)
	var ship_pos := g.ship.bomb_bay.slot_ship_position(s) if s >= 0 else g.ship.bomb_bay.position
	var from := ShipFrame.ship_to_world_point(pose, ship_pos)
	var drag := panel.sim.data.drag
	# Island tops under the ship, highest first; the first one the bomb lands inside wins.
	var tops: Array[Vector4] = []
	for top: Vector4 in g.world.island_tops:
		if top.y < from.y and Vector2(top.x - from.x, top.z - from.z).length() < ISLAND_SEARCH + top.w:
			tops.append(top)
	tops.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y > b.y)
	for top: Vector4 in tops:
		var p := BombsightSim.predict_impact(from, sc.net_velocity, drag, top.y, out_time)
		if p.x != INF and Vector2(p.x - top.x, p.z - top.z).length() <= top.w:
			return p
	return BombsightSim.predict_impact(from, sc.net_velocity, drag, TestWorld.FOG_FLOOR_Y, out_time)


static func _next_loaded(panel: BombReleaseStation) -> int:
	for s: int in panel.sim.order:
		if s < panel.net_loaded.size() and panel.net_loaded[s] != 0:
			return s
	return -1


func _process(_delta: float) -> void:
	if _lens == null:
		return
	var t := PackedFloat32Array([0.0])
	var p := predicted_landing(t)
	_fall_time = t[0] if p.x != INF else -1.0
	# Swing the sight so the crosshairs sit on the landing point; forward stays at the top.
	var look := _camera.global_position + Vector3.DOWN
	if p.x != INF:
		look = game().ship_controller.display_pose.affine_inverse() * p
	if _camera.global_position.distance_to(look) > 0.01:
		_camera.look_at(look, Vector3.FORWARD)


# --- AI bomb aimer (host) -------------------------------------------------------------
# A bot at the sight opens the doors when an unstruck target ring comes into range and shuts
# them when none is left in range. It drops one bomb whenever the crosshairs sit on a ring, then waits for that
# bomb to land before trying the same ring again. Lining up is the bridge's job.

func _occupant_changed(previous: int, current: int) -> void:
	super(previous, current)
	_ai_in_range = -1
	_ai_wait.clear()


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority() or occupant >= 0:
		return
	var g := game()
	var panel := _panel()
	if g == null or panel == null:
		return
	var data := panel.sim.data
	for k: Variant in _ai_wait.keys():
		_ai_wait[k] = float(_ai_wait[k]) - delta
		if float(_ai_wait[k]) <= 0.0:
			_ai_wait.erase(k)
	var ship_pos := g.ship_controller.display_pose.origin
	var in_range := false
	for i: int in g.world.targets.size():
		var tg := g.world.targets[i]
		if i < g.net_targets_struck.size() and g.net_targets_struck[i] == 0 and Vector2(tg.x - ship_pos.x, tg.z - ship_pos.z).length() < data.aimer_open_range:
			in_range = true
	var want := 1 if in_range and panel.loaded_count() > 0 else 0
	if want != _ai_in_range:
		_ai_in_range = want
		panel.set_doors(want == 1)
	if not in_range or panel.door_position() < 0.999:
		return
	var t := PackedFloat32Array([0.0])
	var p := predicted_landing(t)
	if p.x == INF:
		return
	for i: int in g.world.targets.size():
		if _ai_wait.has(i) or (i < g.net_targets_struck.size() and g.net_targets_struck[i] != 0):
			continue
		var tg := g.world.targets[i]
		if absf(p.y - tg.y) < 2.0 and Vector2(p.x - tg.x, p.z - tg.z).length() <= tg.w * data.aimer_release_fraction:
			panel.release(1)
			_ai_wait[i] = t[0] + data.aimer_retry_after_fall
			return


func local_input(event: InputEvent) -> bool:
	if event.is_action_pressed("move_forward"):
		submit(1)
		return true
	if event.is_action_pressed("move_back"):
		submit(_panel().sim.data.stick_size)
		return true
	if event.is_action_pressed("jump"):
		submit(-1)
		return true
	return false


## Host: -1 works the door lever; n > 0 releases n bombs, through the release panel.
func _apply(v: Variant) -> void:
	var panel := _panel()
	if panel == null:
		return
	var n := int(v)
	if n < 0:
		panel.set_doors(not panel.net_doors_open)
	else:
		panel.release(n)


func hud_text() -> String:
	var panel := _panel()
	if panel == null:
		return ""
	var fall := "fall %.1f s" % _fall_time if _fall_time >= 0.0 else "no landing point"
	return "Bombsight  doors %s   bombs %d/%d   %s   [W drop one, S stick of %d, Space doors]\n%s" % [
		"OPEN" if panel.door_position() >= 0.999 else ("SHUT" if panel.door_position() <= 0.001 else "moving"),
		panel.loaded_count(), panel.sim.data.capacity(), fall, panel.sim.data.stick_size, game().ship_controller.buoyancy_text()]
