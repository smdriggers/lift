class_name EngineStation
extends Station

## The engine controls in an engine gondola (DESIGN.md §5.2, §6.1). The telegraph repeater
## shows the bridge's ORDER (red pointer). The crew answer with the reply handle (W / S, one
## notch at a time); the gondola's engines then run to the acknowledged setting.
## A tachometer shows the gondola's throttle.

var index: int = 0
var _order_needle: Node3D
var _reply_handle: Node3D
var _tacho: Gauge


static func make(p_index: int) -> EngineStation:
	var s := EngineStation.new()
	s.index = p_index
	s.name = "Engine_%d" % p_index
	s.display_name = "the engine controls (gondola %d)" % (p_index + 1)
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.2, 0.0)
	interact_size = Vector3(0.9, 0.7, 0.4)
	stand_offset = Vector3(0.0, 0.0, 0.75)


func _build() -> void:
	if StationArt.available() and StationArt.mesh("EngineTel_body") != null:
		# Modelled repeater column, dial, bell, tachometer bracket and log (build_station_props.py).
		StationArt.add(self, "EngineTel_body")
		_order_needle = _pivot(Vector3(0.0, 1.3, 0.055))
		StationArt.add(_order_needle, "EngineTel_order")
		_reply_handle = _pivot(Vector3(0.0, 1.3, 0.08))
		StationArt.add(_reply_handle, "EngineTel_handle")
		_tacho = Gauge.make("RPM", 0.11)
		_tacho.position = Vector3(-0.38, 1.3, 0.0)
		add_child(_tacho)
		return
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var face := GreyboxBuilder.make_material(Color(0.92, 0.9, 0.82), 0.0, 0.6)
	var red := GreyboxBuilder.make_material(Color(0.75, 0.1, 0.08), 0.2, 0.5)
	var iron := GreyboxBuilder.make_material(Color(0.22, 0.23, 0.24), 0.8, 0.45)
	_add(_box(Vector3(0.25, 1.1, 0.25)), Vector3(0.0, 0.55, 0.0), Vector3.ZERO, brass)
	_add(_cyl(0.22, 0.08), Vector3(0.0, 1.3, 0.0), Vector3(PI * 0.5, 0.0, 0.0), brass)
	_add(_cyl(0.19, 0.01), Vector3(0.0, 1.3, 0.045), Vector3(PI * 0.5, 0.0, 0.0), face)
	_order_needle = _pivot(Vector3(0.0, 1.3, 0.055))
	_add_to(_order_needle, _box(Vector3(0.015, 0.16, 0.01)), Vector3(0.0, 0.08, 0.0), red)
	_reply_handle = _pivot(Vector3(0.0, 1.3, 0.08))
	_add_to(_reply_handle, _box(Vector3(0.035, 0.22, 0.035)), Vector3(0.0, 0.11, 0.0), brass)
	# Tachometer beside the repeater, port side (the gondola's engine board is to starboard).
	_add(_box(Vector3(0.3, 0.3, 0.05)), Vector3(-0.38, 1.3, -0.03), Vector3.ZERO, iron)
	_tacho = Gauge.make("RPM", 0.11)
	_tacho.position = Vector3(-0.38, 1.3, 0.0)
	add_child(_tacho)


func _pivot(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	return n


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	return m


func _add(m: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	_add_to(self, m, pos, mat, rot)


func _add_to(parent: Node3D, m: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)


## Dial angle for a telegraph setting: ASTERN at lower left round to FLANK at lower right.
static func setting_angle(setting: int) -> float:
	var n := EngineSim.SETTING_NAMES.size()
	return deg_to_rad(120.0) - deg_to_rad(240.0) * float(setting) / float(n - 1)


func _process(_delta: float) -> void:
	var g := game()
	if g == null or g.ship_controller == null:
		return
	var sc := g.ship_controller
	_order_needle.rotation.z = setting_angle(sc.ordered_setting(index))
	_reply_handle.rotation.z = setting_angle(sc.reply_setting(index))
	_tacho.set_fraction(absf(sc.engine_throttle(index)))


func local_input(event: InputEvent) -> bool:
	var g := game()
	if g == null:
		return false
	var reply := g.ship_controller.reply_setting(index)
	if event.is_action_pressed("move_forward"):
		submit(mini(reply + 1, EngineSim.SETTING_NAMES.size() - 1))
		return true
	if event.is_action_pressed("move_back"):
		submit(maxi(reply - 1, 0))
		return true
	return false


func _apply(v: Variant) -> void:
	var g := game()
	if g != null:
		g.ship_controller.set_engine_reply(index, int(v))


func hud_text() -> String:
	var g := game()
	if g == null:
		return ""
	var sc := g.ship_controller
	var order := sc.ordered_setting(index)
	var reply := sc.reply_setting(index)
	var state := "ANSWERED" if order == reply else "ORDER %s - answer it!" % EngineSim.setting_name(order)
	return "Gondola %d   bridge orders %s   reply %s   throttle %d%%   %s   [W/S move the reply handle]" % [
		index + 1, EngineSim.setting_name(order), EngineSim.setting_name(reply), int(sc.engine_throttle(index) * 100.0), state]
